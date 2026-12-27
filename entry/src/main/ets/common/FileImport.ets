/**
 * 文件导入工具：调用系统文件选择器，读取 CSV / HTML 文本内容。
 * 用于「从 Chrome/Edge 导出的密码 CSV」「书签 HTML」一键导入，
 * 免去用户手动打开文件、复制粘贴的门槛。
 */
import { picker } from '@kit.CoreFileKit';
import { fileIo } from '@kit.CoreFileKit';
import common from '@ohos.app.ability.common';
import { util } from '@kit.ArkTS';
import { BusinessError } from '@kit.BasicServicesKit';
import { Bookmark, BookmarkNode } from '../model/BrowserModels';

/**
 * 从文件选择器返回的 uri 读取全部字节。
 * 关键：不能依赖 fileIo.statSync(fd).size —— Picker/DocumentViewPicker 返回的 uri
 * 用 openSync 打开后，statSync(fd).size 经常是 0 或异常，会导致「读到空串」「误判文件过大」。
 * 这里改为循环 readSync 直到 EOF（返回 0），用实际读取字节数拼接，稳定可靠。
 * @param uri 文件选择器返回的 uri
 * @param maxSize 上限字节数，超出返回 null（防误选超大文件卡死）
 */
function readUriToBuffer(uri: string, maxSize: number): ArrayBuffer | null {
  const CHUNK: number = 64 * 1024;
  let file: fileIo.File | undefined = undefined;
  try {
    file = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
    const blocks: ArrayBuffer[] = [];
    let total: number = 0;
    while (total < maxSize) {
      const buf: ArrayBuffer = new ArrayBuffer(CHUNK);
      // 关键修复：显式传 offset 累加读取。
      // 华为官方文档《访问应用文件》示例：option.offset = readSize; readSync(fd, buf, option)。
      // Picker 返回的 URI 上文件指针状态不可靠（statSync 常为 0，不传 offset 时
      // 某些系统版本不会推进指针，导致每轮都读开头 64KB → 内容错乱/只剩头部）。
      const n: number = fileIo.readSync(file.fd, buf, { offset: total });
      if (n <= 0) { break; }
      blocks.push(buf.slice(0, n));
      total += n;
    }
    if (total === 0) { return null; }
    const merged: ArrayBuffer = new ArrayBuffer(total);
    const view: Uint8Array = new Uint8Array(merged);
    let pos: number = 0;
    for (const b of blocks) {
      view.set(new Uint8Array(b), pos);
      pos += b.byteLength;
    }
    return merged;
  } catch (err) {
    const e: BusinessError = err as BusinessError;
    console.error(`[FileImport] readUriToBuffer failed: ${e.code} ${e.message}`);
    return null;
  } finally {
    if (file) {
      try { fileIo.closeSync(file.fd); } catch (err) { /* ignore */ }
    }
  }
}

/** 用 TextDecoder 解码字节，自动跳过 UTF-8 BOM */
function decodeUtf8(buf: ArrayBuffer): string {
  const decoder: util.TextDecoder = new util.TextDecoder('utf-8');
  let text: string = decoder.decodeToString(new Uint8Array(buf));
  if (text.length > 0 && text.charCodeAt(0) === 0xFEFF) {
    text = text.substring(1);
  }
  return text;
}

/**
 * 打开文件选择器，让用户挑选一个文本文件，返回其文本内容。
 * @param context UIAbility 上下文
 * @param suffixes 允许的扩展名，如 ['.csv', '.txt']
 * @param maxSize 最大字节数，超出拒读（默认 20MB，防止误选大文件卡死）
 * @returns 文件内容字符串；用户取消或出错时返回空串
 */
export async function pickTextFile(context: common.UIAbilityContext,
  suffixes: string[], maxSize: number): Promise<string> {
  try {
    const options: picker.DocumentSelectOptions = new picker.DocumentSelectOptions();
    options.maxSelectNumber = 1;
    options.fileSuffixFilters = suffixes;
    const docPicker: picker.DocumentViewPicker = new picker.DocumentViewPicker(context);
    const uris: Array<string> = await docPicker.select(options);
    if (uris.length === 0) { return ''; }
    const buf: ArrayBuffer | null = readUriToBuffer(uris[0], maxSize);
    if (!buf) { return ''; }
    return decodeUtf8(buf);
  } catch (err) {
    const e: BusinessError = err as BusinessError;
    console.error(`[FileImport] pickTextFile failed: ${e.code} ${e.message}`);
    return '';
  }
}

/**
 * 解析浏览器导出的书签 HTML（Netscape Bookmark 格式，Chrome/Edge/Firefox 通用）。
 * 典型结构：<DT><A HREF="https://..." ADD_DATE="...">标题</A>
 * 用正则提取所有 <A HREF=...>标题</A>，并做 HTML 实体反转义与去重。
 */
export function parseBookmarksHtml(html: string): Bookmark[] {
  const out: Bookmark[] = [];
  const seen: Set<string> = new Set<string>();
  // 匹配 <a ... href="..." ...>标题</a>，忽略大小写与换行
  const re: RegExp = /<a\s+[^>]*?href\s*=\s*["']([^"']+)["'][^>]*>([\s\S]*?)<\/a>/gi;
  let match: RegExpExecArray | null = re.exec(html);
  while (match !== null) {
    const url: string = decodeEntities(match[1]).trim();
    let title: string = decodeEntities(match[2].replace(/<[^>]*>/g, '')).trim();
    if (title.length === 0) { title = url; }
    if ((url.startsWith('http://') || url.startsWith('https://')) && !seen.has(url)) {
      seen.add(url);
      out.push({ title: title, url: url });
    }
    match = re.exec(html);
  }
  return out;
}

/**
 * 解析 Netscape 书签 HTML，保留文件夹层级（Chrome/Edge/Firefox 通用格式）。
 * 原 parseBookmarksHtml 用正则扫所有 <a>，把 <H3> 文件夹和 <DL> 嵌套全丢了，
 * 所以导入后层级塌陷成平铺列表。这里改用「标签 token 流 + 文件夹栈」还原结构：
 *   <H3>标题</H3>  → 压入一个新文件夹
 *   </DL>          → 弹出当前文件夹
 *   <A HREF=...>   → 挂到栈顶文件夹（没有栈则挂根）
 */
export function parseBookmarksTree(html: string): BookmarkNode[] {
  const roots: BookmarkNode[] = [];
  const stack: BookmarkNode[] = [];
  let seq: number = 0;
  // 依次识别三类标记：文件夹开始 <H3>、文件夹结束 </DL>、链接 <A HREF>
  const tokenRe: RegExp =
    /<h3\b[^>]*>([\s\S]*?)<\/h3>|<\/dl\s*>|<a\b[^>]*?href\s*=\s*["']([^"']+)["'][^>]*>([\s\S]*?)<\/a>/gi;
  let m: RegExpExecArray | null = tokenRe.exec(html);
  while (m !== null) {
    const token: string = m[0];
    if (token.toLowerCase().indexOf('<h3') === 0) {
      let name: string = decodeEntities((m[1] ?? '').replace(/<[^>]*>/g, '')).trim();
      if (name.length === 0) { name = '未命名文件夹'; }
      seq++;
      const folder: BookmarkNode = {
        id: 'f' + seq.toString() + '_' + Date.now().toString(),
        name: name, kind: 'folder', url: '', children: [], collapsed: false
      };
      if (stack.length > 0) {
        stack[stack.length - 1].children.push(folder);
      } else {
        roots.push(folder);
      }
      stack.push(folder);
    } else if (token.toLowerCase().indexOf('</dl') === 0) {
      if (stack.length > 0) { stack.pop(); }
    } else if (m[2] !== undefined && m[3] !== undefined) {
      const url: string = decodeEntities(m[2]).trim();
      let title: string = decodeEntities(m[3].replace(/<[^>]*>/g, '')).trim();
      if (title.length === 0) { title = url; }
      if (url.startsWith('http://') || url.startsWith('https://') || url.startsWith('file://')) {
        seq++;
        const link: BookmarkNode = {
          id: 'b' + seq.toString() + '_' + Date.now().toString(),
          name: title, kind: 'link', url: url, children: [], collapsed: false
        };
        if (stack.length > 0) {
          stack[stack.length - 1].children.push(link);
        } else {
          roots.push(link);
        }
      }
    }
    m = tokenRe.exec(html);
  }
  return roots;
}

/** 反转义常见 HTML 实体 */
function decodeEntities(s: string): string {
  return s
    .replace(/&amp;/gi, '&')
    .replace(/&lt;/gi, '<')
    .replace(/&gt;/gi, '>')
    .replace(/&quot;/gi, '"')
    .replace(/&apos;/gi, "'")
    .replace(/&#39;/gi, "'")
    .replace(/&nbsp;/gi, ' ');
}

/**
 * 检测 CSV 是否含中文表头/字段（粗略），供 UI 提示编码问题。
 * Chrome/Edge 导出密码 CSV 通常是 UTF-8 带 BOM，本模块已自动去 BOM。
 */
export function looksLikePasswordCsv(text: string): boolean {
  const firstLine: string = text.split(/\r?\n/)[0] ?? '';
  const lower: string = firstLine.toLowerCase();
  return lower.indexOf('url') >= 0 &&
    (lower.indexOf('username') >= 0 || lower.indexOf('password') >= 0 || firstLine.indexOf('网址') >= 0);
}

// ============ 本地文档选择 + 浏览器内只读预览 ============
// 背景：开鸿文件管理器无法“复制文件路径”贴进地址栏，
// 因此直接在 App 内调用系统文件选择器，把选中的文档复制进沙箱并生成可渲染预览。

/** 选择本地文档后的结果 */
export interface PickedDocument {
  previewUri: string;   // 供 Web 组件加载的沙箱 file:// URI
  originalUri: string;  // 文件选择器返回的原始 URI
  sandboxUri: string;   // 沙箱副本的 file:// URI
  name: string;         // 文件名
  ext: string;          // 小写扩展名（含点）
  kind: string;         // pdf / html / text
  size: number;         // 字节数
}

/** 支持选择的文档类型：PDF + HTML/MHTML + 常见文本。Word/Excel/PPT 内核无法渲染，已移除。 */
const LOCAL_DOC_SUFFIXES: string[] = [
  '.pdf', '.html', '.htm', '.mhtml', '.mht', '.txt', '.md', '.csv', '.json', '.xml', '.log'
];

/** 从文件 URI 提取文件名（兼容 URL 编码） */
function fileNameFromUri(uri: string): string {
  const clean: string = uri.split('?')[0].split('#')[0];
  const slash: number = clean.lastIndexOf('/');
  let name: string = slash >= 0 ? clean.substring(slash + 1) : 'document';
  try {
    name = decodeURIComponent(name);
  } catch (err) {
    // 保留原始名称
  }
  return name.length > 0 ? name : 'document';
}

/** 取小写扩展名 */
function extOf(name: string): string {
  const dot: number = name.lastIndexOf('.');
  return dot >= 0 ? name.substring(dot).toLowerCase() : '';
}

/** HTML 转义，防止文本内容破坏预览结构 */
function escapeHtml(s: string): string {
  return s
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

/** 把字节写入应用沙箱 cacheDir，返回可被 Web 组件加载的 file:// URI。
 *  文件名用纯 ASCII（仅保留扩展名）+ 递增计数，避免中文/空格导致 file:// URI 无效、PDF 空白。 */
let cacheSeq: number = 0;
function writeCacheFile(context: common.UIAbilityContext,
  prefix: string, name: string, data: ArrayBuffer): string {
  const ext: string = extOf(name);
  const safeExt: string = /^\.[a-z0-9]+$/.test(ext) ? ext : '';
  cacheSeq++;
  // 加一点随机后缀，避免同一毫秒内多次选择覆盖同一文件
  const rand: number = Math.floor(Math.random() * 100000);
  const fileName: string = 'kh_' + prefix + '_' + Date.now().toString() +
    '_' + cacheSeq.toString() + '_' + rand.toString() + safeExt;
  const path: string = context.cacheDir + '/' + fileName;
  const file: fileIo.File = fileIo.openSync(path,
    fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
  try {
    fileIo.writeSync(file.fd, data);
  } finally {
    fileIo.closeSync(file.fd);
  }
  return 'file://' + path;
}

/** 纯文本预览页：保留换行、等宽字体、顶部文件名 */
function buildTextPreviewHtml(name: string, text: string): string {
  return '<!doctype html><html><head><meta charset="utf-8">' +
    '<meta name="viewport" content="width=device-width,initial-scale=1">' +
    '<title>' + escapeHtml(name) + '</title>' +
    '<style>body{margin:0;background:#f7f7fa;color:#222;font:15px/1.7 sans-serif}' +
    '.hd{padding:12px 18px;background:#fff;border-bottom:1px solid #e5e5ea;' +
    'font-size:14px;color:#2964D6;position:sticky;top:0;z-index:9}' +
    'pre{margin:0;padding:18px;white-space:pre-wrap;word-break:break-word;' +
    'font:14px/1.7 Consolas,Monaco,monospace}</style></head><body>' +
    '<div class="hd">' + escapeHtml(name) + ' — 本地只读预览</div>' +
    '<pre>' + escapeHtml(text) + '</pre></body></html>';
}

/**
 * 调用系统文件选择器选择本地文档，生成浏览器内可只读预览的沙箱文件。
 * - PDF：复制到沙箱后由 ArkWeb 内置渲染器直接显示
 * - 文本类：包成带样式的 HTML 只读页
 * @returns 用户取消或读取失败时返回 null
 */
export async function pickLocalDocument(
  context: common.UIAbilityContext): Promise<PickedDocument | null> {
  try {
    const options: picker.DocumentSelectOptions = new picker.DocumentSelectOptions();
    options.maxSelectNumber = 1;
    options.fileSuffixFilters = LOCAL_DOC_SUFFIXES;
    const docPicker: picker.DocumentViewPicker = new picker.DocumentViewPicker(context);
    const uris: Array<string> = await docPicker.select(options);
    if (uris.length === 0) { return null; }

    const uri: string = uris[0];
    const name: string = fileNameFromUri(uri);
    const ext: string = extOf(name);
    // 循环读取到 EOF，不依赖 statSync(fd).size（Picker uri 上常为 0）
    const buf: ArrayBuffer | null = readUriToBuffer(uri, 100 * 1024 * 1024);
    if (!buf) { return null; }
    const size: number = buf.byteLength;

    let kind: string = 'text';
    let previewUri: string = '';
    let sandboxUri: string = '';

    if (ext === '.pdf') {
      kind = 'pdf';
      previewUri = writeCacheFile(context, 'pdf', name, buf);
      sandboxUri = previewUri;
    } else if (ext === '.html' || ext === '.htm' || ext === '.mhtml' || ext === '.mht') {
      // HTML/MHTML 必须原样交给 ArkWeb 渲染，绝不能当纯文本转义成 <pre> 源码预览
      kind = 'html';
      previewUri = writeCacheFile(context, 'view', name, buf);
      sandboxUri = previewUri;
    } else {
      // 文本类：包成带样式的 HTML 只读页
      kind = 'text';
      const text: string = decodeUtf8(buf);
      const encoded: Uint8Array = new util.TextEncoder().encodeInto(buildTextPreviewHtml(name, text));
      previewUri = writeCacheFile(context, 'txt', name + '.html', encoded.buffer as ArrayBuffer);
      sandboxUri = previewUri;
    }

    return {
      previewUri: previewUri,
      originalUri: uri,
      sandboxUri: sandboxUri,
      name: name,
      ext: ext,
      kind: kind,
      size: size
    };
  } catch (err) {
    const e: BusinessError = err as BusinessError;
    console.error(`[FileImport] pickLocalDocument failed: ${e.code} ${e.message}`);
    return null;
  }
}
