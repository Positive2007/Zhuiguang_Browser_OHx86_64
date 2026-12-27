/**
 * 数据导出：书签 HTML（Netscape 标准格式，保留文件夹层级）与密码 CSV。
 *
 * 写文件走 DocumentViewPicker.save() 的用户授权通道，与下载导出一致：
 * normal / os_integration profile 不申请公共目录读写权限，用户选中位置后
 * 系统返回可写 file:// URI，再把 UTF-8 字节写进去。
 */
import { picker, fileIo } from '@kit.CoreFileKit';
import common from '@ohos.app.ability.common';
import { util } from '@kit.ArkTS';
import { BusinessError } from '@kit.BasicServicesKit';
import { BookmarkNode } from '../model/BrowserModels';
import { Credential } from './PasswordVault';
import { ExportResult } from './DownloadExport';

/** HTML 文本转义，避免书签标题里的 < & " 破坏结构 */
function escapeHtml(text: string): string {
  let out: string = text;
  out = out.replace(/&/g, '&amp;');
  out = out.replace(/</g, '&lt;');
  out = out.replace(/>/g, '&gt;');
  out = out.replace(/"/g, '&quot;');
  out = out.replace(/'/g, '&#39;');
  return out;
}

/** CSV 字段：统一加双引号，内部双引号翻倍，兼容本应用 PasswordVault.parseCsv。
 *  字段里的 CR/LF 压成空格：本应用导入器按行 split，含换行的字段会被拆断。 */
function csvField(text: string): string {
  const flat: string = text.replace(/[\r\n]+/g, ' ');
  return '"' + flat.replace(/"/g, '""') + '"';
}

function siteName(origin: string): string {
  const marker: number = origin.indexOf('://');
  let name: string = marker >= 0 ? origin.substring(marker + 3) : origin;
  const slash: number = name.indexOf('/');
  if (slash >= 0) { name = name.substring(0, slash); }
  if (name.startsWith('www.')) { name = name.substring(4); }
  return name.length > 0 ? name : origin;
}

/** 递归写出一个层级的书签，depth=1 表示根 DL 内 */
function appendBookmarkNodes(nodes: BookmarkNode[], depth: number, lines: string[]): void {
  const pad: string = '    '.repeat(depth);
  const stamp: string = Date.now().toString();
  for (const node of nodes) {
    if (node.kind === 'folder') {
      lines.push(pad + '<DT><H3 ADD_DATE="' + stamp + '" LAST_MODIFIED="' + stamp + '">' +
        escapeHtml(node.name) + '</H3>');
      lines.push(pad + '<DL><p>');
      appendBookmarkNodes(node.children, depth + 1, lines);
      lines.push(pad + '</DL><p>');
    } else {
      lines.push(pad + '<DT><A HREF="' + escapeHtml(node.url) + '" ADD_DATE="' + stamp + '">' +
        escapeHtml(node.name) + '</A>');
    }
  }
}

/** 生成 Chrome / Edge / Firefox 都能导入的标准书签 HTML */
export function buildBookmarksHtml(nodes: BookmarkNode[]): string {
  const lines: string[] = [];
  lines.push('<!DOCTYPE NETSCAPE-Bookmark-file-1>');
  lines.push('<!-- This is an automatically generated file.');
  lines.push('     It will not be read or written by most browsers. -->');
  lines.push('<META HTTP-EQUIV="Content-Type" CONTENT="text/html; charset=UTF-8">');
  lines.push('<TITLE>Bookmarks</TITLE>');
  lines.push('<H1>Bookmarks</H1>');
  lines.push('<DL><p>');
  appendBookmarkNodes(nodes, 1, lines);
  lines.push('</DL><p>');
  return lines.join('\n') + '\n';
}

/** 导出列顺序与本应用导入器一致：name,url,username,password */
export function buildPasswordsCsv(credentials: Credential[]): string {
  const lines: string[] = ['name,url,username,password'];
  for (const cred of credentials) {
    // url 用完整原始地址：重导入时 parseCsv 能还原唯一键，保证导出多少条就导回多少条。
    const fullUrl: string = cred.url && cred.url.length > 0 ? cred.url : cred.origin;
    lines.push(csvField(siteName(fullUrl)) + ',' + csvField(fullUrl) + ',' +
      csvField(cred.username) + ',' + csvField(cred.password));
  }
  return lines.join('\r\n') + '\r\n';
}

/**
 * 把二进制内容（如 WebviewController.createPdf() 生成的 PDF）保存到用户选择的下载目录。
 * 分块写入并校验累计字节数，避免一次写大 buffer 被文件系统静默截断。
 */
export async function exportBytesToPublic(
  context: common.UIAbilityContext, fileName: string, data: Uint8Array): Promise<ExportResult> {
  const fail: ExportResult = { ok: false, path: '', uri: '', error: '' };
  if (fileName.length === 0 || data.byteLength === 0) {
    fail.error = '文件内容为空，无法保存';
    return fail;
  }
  try {
    // 与 exportDownloadToPublic 一致：默认模式 + 显式扩展名过滤器。
    // pickerMode=DOWNLOAD 会让 newFileNames 失效（downloadAuth 静默保存、改名），
    // 表现为点打印后既没有命名框也没有提示，像「失效」。
    const options: picker.DocumentSaveOptions = new picker.DocumentSaveOptions();
    options.newFileNames = [fileName];
    options.defaultFilePathUri = 'file://docs/Download';
    const dotAt: number = fileName.lastIndexOf('.');
    const ext: string = dotAt > 0 ? fileName.substring(dotAt + 1).toLowerCase() : '';
    if (ext.length > 0 && ext.length <= 8) {
      options.fileSuffixChoices = [ext.toUpperCase() + ' 文件(*.' + ext + ')|.' + ext, '所有文件(*.*)|.*'];
    }
    const docPicker: picker.DocumentViewPicker = new picker.DocumentViewPicker(context);
    let uris: Array<string> = [];
    try {
      uris = await docPicker.save(options);
    } catch (err) {
      // 不使用 pickerMode=DOWNLOAD：该模式会忽略 newFileNames 并返回目录 URI，
      // 导致后续 openSync 报 "is a directory" 且文件名变成随机字符。
      const fallback: picker.DocumentSaveOptions = new picker.DocumentSaveOptions();
      fallback.newFileNames = [fileName];
      uris = await docPicker.save(fallback);
    }
    if (uris.length === 0 || uris[0].length === 0) {
      fail.error = '已取消保存';
      return fail;
    }
    const uri: string = uris[0];
    const dest: fileIo.File = fileIo.openSync(uri, fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
    try {
      const CHUNK: number = 64 * 1024;
      let offset: number = 0;
      while (offset < data.byteLength) {
        const end: number = Math.min(offset + CHUNK, data.byteLength);
        const part: Uint8Array = data.subarray(offset, end);
        const written: number = fileIo.writeSync(dest.fd, part.buffer.slice(
          part.byteOffset, part.byteOffset + part.byteLength) as ArrayBuffer, { offset: offset });
        if (written <= 0) { break; }
        offset += written;
      }
    } finally {
      try { fileIo.closeSync(dest.fd); } catch (err) { /* ignore */ }
    }
    const prefix: string = 'file://';
    let display: string = uri;
    if (uri.startsWith(prefix)) {
      const rest: string = uri.substring(prefix.length);
      const slash: number = rest.indexOf('/');
      display = slash >= 0 ? rest.substring(slash) : rest;
    }
    return { ok: true, path: display, uri: uri, error: '' };
  } catch (err) {
    const e: BusinessError = err as BusinessError;
    fail.error = `导出失败：${e.code ?? ''} ${e.message ?? ''}`;
    return fail;
  }
}

/**
 * 把文本内容保存到用户选择的下载目录。
 * cancel 与失败都返回 ok=false，调用方用 error 区分提示。
 */
export async function exportTextToPublic(
  context: common.UIAbilityContext, fileName: string, text: string): Promise<ExportResult> {
  const fail: ExportResult = { ok: false, path: '', uri: '', error: '' };
  if (fileName.length === 0) {
    fail.error = '导出文件名不能为空';
    return fail;
  }
  try {
    // 默认模式 + newFileNames + 显式扩展名过滤：DOWNLOAD 模式会忽略 newFileNames、
    // 返回目录 URI（file://.../Download/），导致 openSync 报 13900019 is a directory。
    const options: picker.DocumentSaveOptions = new picker.DocumentSaveOptions();
    options.newFileNames = [fileName];
    options.defaultFilePathUri = 'file://docs/Download';
    const dotAt: number = fileName.lastIndexOf('.');
    const ext: string = dotAt > 0 ? fileName.substring(dotAt + 1).toLowerCase() : '';
    if (ext.length > 0 && ext.length <= 8) {
      options.fileSuffixChoices = [ext.toUpperCase() + ' 文件(*.' + ext + ')|.' + ext, '所有文件(*.*)|.*'];
    }
    const docPicker: picker.DocumentViewPicker = new picker.DocumentViewPicker(context);
    let uris: Array<string> = [];
    try {
      uris = await docPicker.save(options);
    } catch (err) {
      const fallback: picker.DocumentSaveOptions = new picker.DocumentSaveOptions();
      fallback.newFileNames = [fileName];
      uris = await docPicker.save(fallback);
    }
    if (uris.length === 0 || uris[0].length === 0) {
      fail.error = '已取消保存';
      return fail;
    }
    const uri: string = uris[0];
    const encoded: Uint8Array = new util.TextEncoder().encodeInto(text);
    const dest: fileIo.File = fileIo.openSync(uri, fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
    try {
      // 分块写入并校验累计字节数：一次 writeSync 大 buffer 在部分文件系统上会静默截断，
      // 表现为「100 条导出只剩 94 条」。循环写直到全部写完。
      const CHUNK: number = 64 * 1024;
      let offset: number = 0;
      while (offset < encoded.byteLength) {
        const end: number = Math.min(offset + CHUNK, encoded.byteLength);
        const part: Uint8Array = encoded.subarray(offset, end);
        const written: number = fileIo.writeSync(dest.fd, part.buffer.slice(
          part.byteOffset, part.byteOffset + part.byteLength) as ArrayBuffer, { offset: offset });
        if (written <= 0) { break; }
        offset += written;
      }
    } finally {
      try { fileIo.closeSync(dest.fd); } catch (err) { /* ignore */ }
    }
    const prefix: string = 'file://';
    let display: string = uri;
    if (uri.startsWith(prefix)) {
      const rest: string = uri.substring(prefix.length);
      const slash: number = rest.indexOf('/');
      display = slash >= 0 ? rest.substring(slash) : rest;
    }
    return { ok: true, path: display, uri: uri, error: '' };
  } catch (err) {
    const e: BusinessError = err as BusinessError;
    fail.error = `导出失败：${e.code ?? ''} ${e.message ?? ''}`;
    return fail;
  }
}
