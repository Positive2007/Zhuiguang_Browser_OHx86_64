/**
 * 内置资源嗅探与带 Referer 下载（v2.82.12）
 *
 * 设计原则：
 * 1. 内核零常驻开销：嗅探只在用户主动打开「资源嗅探」面板期间通过 onInterceptRequest
 *    做纯字符串后缀判断，不创建 WebResourceResponse、不复制全量请求头、不触发 @State 重绘。
 * 2. 直链优先：m3u8 / mp4 / mp3 / 图片等可下载直链；blob: / data: 无法在原生层下载，直接忽略。
 * 3. 稳定下载：使用 @ohos.net.http 的 requestInStream 流式写盘（不整包占用内存），
 *    自动带上来源页 Referer 与 UA，失败自动重试一次。
 */

import { http } from '@kit.NetworkKit';
import { fileIo } from '@kit.CoreFileKit';
import { BusinessError } from '@kit.BasicServicesKit';

export interface SniffResource {
  url: string;
  kind: string;   // image / video / audio / m3u8 / doc
  referer: string;
  userAgent: string;
}

export interface SniffDownloadResult {
  ok: boolean;
  error: string;
}

const IMAGE_SUFFIXES: string[] = [
  '.jpg', '.jpeg', '.png', '.webp', '.gif', '.bmp', '.avif', '.svg'
];
const VIDEO_SUFFIXES: string[] = [
  '.mp4', '.m4v', '.webm', '.mkv', '.flv', '.ts', '.mov', '.avi'
];
const AUDIO_SUFFIXES: string[] = [
  '.mp3', '.m4a', '.aac', '.wav', '.ogg', '.flac', '.opus'
];
const DOC_SUFFIXES: string[] = [
  '.pdf', '.doc', '.docx', '.xls', '.xlsx', '.ppt', '.pptx', '.zip'
];

/** 快速后缀分类：只截掉查询串后做小集合 endsWith，绝不跑正则，适合在 onInterceptRequest 热路径调用 */
export function sniffKindOfUrl(url: string): string {
  if (url.length < 10 || url.startsWith('data:') || url.startsWith('blob:')) { return ''; }
  let end: number = url.length;
  const q: number = url.indexOf('?', 8);
  const h: number = url.indexOf('#', 8);
  if (q >= 0 && q < end) { end = q; }
  if (h >= 0 && h < end) { end = h; }
  const path: string = url.substring(0, end).toLowerCase();
  if (path.endsWith('.m3u8')) { return 'm3u8'; }
  for (const s of IMAGE_SUFFIXES) { if (path.endsWith(s)) { return 'image'; } }
  for (const s of VIDEO_SUFFIXES) { if (path.endsWith(s)) { return 'video'; } }
  for (const s of AUDIO_SUFFIXES) { if (path.endsWith(s)) { return 'audio'; } }
  for (const s of DOC_SUFFIXES) { if (path.endsWith(s)) { return 'doc'; } }
  return '';
}

/** 一次性 DOM + performance 资源扫描，返回 JSON 字符串数组（由 parseJsArray 解包） */
export const SNIFF_DOM_JS: string =
  '(function(){' +
  'var out=[],seen={},max=160;' +
  'function add(u){if(!u||typeof u!=="string")return;' +
  '  u=u.trim();if(u.indexOf("http")!==0&&u.indexOf("//")!==0)return;' +
  '  if(u.indexOf("data:")===0||u.indexOf("blob:")===0)return;' +
  '  if(!seen[u]&&out.length<max){seen[u]=1;out.push(u);}}' +
  'try{var els=document.querySelectorAll("img,video,audio,source,a[href]");' +
  'for(var i=0;i<els.length&&out.length<max;i++){var e=els[i];' +
  '  add(e.currentSrc);add(e.src);add(e.getAttribute&&e.getAttribute("srcset"));' +
  '  if(e.tagName==="IMG"&&window.getComputedStyle){' +
  '    var bg=window.getComputedStyle(e).backgroundImage;' +
  '    if(bg&&bg.indexOf("url(")>=0){var m=bg.match(/url\\(["\']?([^"\')]+)["\']?\\)/);if(m)add(m[1]);}}' +
  '  if(e.tagName==="A"){add(e.getAttribute("href"));}' +
  '  if(e.getAttribute){var ds=e.getAttribute("data-src");if(ds)add(ds);}}' +
  '}catch(err){}' +
  'try{var rs=performance.getEntriesByType("resource");' +
  'for(var j=0;j<rs.length&&out.length<max;j++){add(rs[j].name);}}catch(err){}' +
  'return JSON.stringify(out);' +
  '})()';

/** 从嗅探 URL 推导可读文件名，保留真实扩展名（含 .m3u8） */
export function sniffFileName(url: string, kind: string): string {
  let path: string = url;
  const q: number = path.indexOf('?');
  if (q >= 0) { path = path.substring(0, q); }
  const h: number = path.indexOf('#');
  if (h >= 0) { path = path.substring(0, h); }
  const slash: number = path.lastIndexOf('/');
  let name: string = slash >= 0 ? path.substring(slash + 1) : path;
  try { name = decodeURIComponent(name); } catch (e) { /* 保留原样 */ }
  const dot: number = name.lastIndexOf('.');
  const ext: string = dot > 0 && name.length - dot <= 9 ? name.substring(dot + 1).toLowerCase() : '';
  const fallbackExt: string = kind === 'm3u8' ? 'm3u8' :
    (kind === 'image' ? 'jpg' : (kind === 'video' ? 'mp4' : (kind === 'audio' ? 'mp3' : 'bin')));
  const stem: string = dot > 0 ? name.substring(0, dot) : name;
  const safeStem: string = stem.replace(/[\\/:*?"<>|\s]+/g, '_').substring(0, 80);
  const safeExt: string = /^[a-z0-9]{1,8}$/.test(ext) ? ext : fallbackExt;
  return (safeStem.length > 0 ? safeStem : 'resource_' + Date.now().toString()) + '.' + safeExt;
}

/**
 * 流式带 Referer 下载到沙箱路径；失败自动重试一次。
 * requestInStream 按块回调 dataReceive，逐块异步落盘，不把整文件读进内存。
 */
export async function downloadWithReferer(
  url: string, destPath: string, referer: string, userAgent: string): Promise<SniffDownloadResult> {
  if (!url.startsWith('http://') && !url.startsWith('https://')) {
    return { ok: false, error: '仅支持 http/https 直链' };
  }
  const header: Record<string, string> = {};
  if (referer.length > 0) { header['Referer'] = referer; }
  if (userAgent.length > 0) { header['User-Agent'] = userAgent; }
  let lastError: string = '';
  for (let attempt: number = 0; attempt < 2; attempt++) {
    let fd: number = -1;
    let req: http.HttpRequest | undefined = undefined;
    let writeChain: Promise<void> = Promise.resolve();
    let offset: number = 0;
    let failed: boolean = false;
    try {
      fd = fileIo.openSync(destPath,
        fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC).fd;
      req = http.createHttp();
      req.on('dataReceive', (chunk: ArrayBuffer) => {
        if (failed || chunk.byteLength <= 0) { return; }
        const pos: number = offset;
        offset += chunk.byteLength;
        writeChain = writeChain.then(async () => {
          if (failed) { return; }
          await fileIo.write(fd, chunk, { offset: pos });
        }).catch(() => {
          failed = true;
        });
      });
      const code: number = await req.requestInStream(url, {
        method: http.RequestMethod.GET,
        header: header,
        connectTimeout: 10000,
        readTimeout: 30000
      });
      await writeChain;
      if (code >= 400) {
        lastError = 'HTTP ' + code.toString();
        failed = true;
      }
      if (!failed && offset > 0) {
        return { ok: true, error: '' };
      }
      lastError = lastError.length > 0 ? lastError : '空响应';
    } catch (err) {
      const e: BusinessError = err as BusinessError;
      lastError = String(e?.message ?? JSON.stringify(err));
      failed = true;
    } finally {
      if (req) { try { req.destroy(); } catch (e) { /* ignore */ } }
      if (fd >= 0) { try { fileIo.closeSync(fd); } catch (e) { /* ignore */ } }
    }
    try { if (fileIo.accessSync(destPath)) { fileIo.unlinkSync(destPath); } } catch (e) { /* ignore */ }
  }
  return { ok: false, error: lastError };
}
