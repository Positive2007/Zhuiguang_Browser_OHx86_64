/**
 * 网站图标（favicon）缓存与持久化。
 *
 * 参照 Windows 浏览器书签栏：每个书签显示站点自己的图标，而不是统一的星号。
 * 策略：
 * 1) 优先用 Web 组件 onFaviconReceived 回调拿到的真实图标（PixelMap），编码 PNG 落盘；
 * 2) 没有真实图标时，回退到 https://<host>/favicon.ico 的 URL，交由 Image 组件加载；
 * 3) 落盘的图标存到 context.filesDir/favicons/<host 编码>.png，重启后仍可用。
 */
import common from '@ohos.app.ability.common';
import { fileIo } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { util } from '@kit.ArkTS';

/** host 编码为安全文件名 */
function safeHost(host: string): string {
  let out: string = '';
  for (let i: number = 0; i < host.length; i++) {
    const c: string = host.charAt(i);
    if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
        (c >= '0' && c <= '9') || c === '.' || c === '-' || c === '_') {
      out += c;
    } else {
      out += '_';
    }
  }
  return out.length > 120 ? out.slice(0, 120) : out;
}

/** 兜底的 favicon 网络地址（Image 组件可直接加载） */
export function faviconUrl(url: string): string {
  let host: string = '';
  try {
    const u: string = url.indexOf('//') >= 0 ? url.split('//')[1] : url;
    host = u.split('/')[0].split('?')[0].split('#')[0];
  } catch (_e) {
    return '';
  }
  if (host.length === 0) { return ''; }
  // 去掉端口
  const colon: number = host.indexOf(':');
  if (colon > 0) { host = host.slice(0, colon); }
  return 'https://' + host + '/favicon.ico';
}

/**
 * 把 Web 回调拿到的 favicon PixelMap 持久化到沙箱，返回可直接给 Image 用的 file:// uri。
 * 失败时返回空串（调用方回退到 faviconUrl）。
 */
export async function saveFaviconPixelMap(
  context: common.UIAbilityContext, host: string, pixelMap: image.PixelMap): Promise<string> {
  try {
    const dir: string = context.filesDir + '/favicons';
    try {
      if (!fileIo.accessSync(dir)) { fileIo.mkdirSync(dir); }
    } catch (_e) {
      fileIo.mkdirSync(dir);
    }
    const path: string = dir + '/' + safeHost(host) + '.png';
    const packer: image.ImagePacker = image.createImagePacker();
    const option: image.PackingOption = { format: 'image/png', quality: 100 };
    const buf: ArrayBuffer = await packer.packToData(pixelMap, option);
    packer.release();
    try { fileIo.unlinkSync(path); } catch (_e) { /* 不存在 */ }
    const out: fileIo.File = fileIo.openSync(path, fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY);
    fileIo.writeSync(out.fd, buf);
    fileIo.closeSync(out);
    return 'file://' + path;
  } catch (_e) {
    return '';
  }
}

/** 已持久化的 favicon 路径（存在返回 file:// uri，否则空串） */
export function savedFaviconPath(context: common.UIAbilityContext, host: string): string {
  try {
    const path: string = context.filesDir + '/favicons/' + safeHost(host) + '.png';
    return fileIo.accessSync(path) ? 'file://' + path : '';
  } catch (_e) {
    return '';
  }
}

/**
 * 对齐 Chromium components/ntp_tiles/icon_cache_impl.cc 的取图优先级：
 * apple-touch-icon / touch icon（kTouchIcon）优先，其次 link[rel=icon] 的大尺寸图标，
 * 最后才用网页默认 favicon（kFavicon）。相对地址在页面内用 new URL 解析后返回绝对 URL。
 * 返回 JSON 字符串（ArkWeb runJavaScript 的返回值需经 parseJsObject 多层解包）。
 */
export const LARGE_ICON_PROBE_JS: string = '(function(){' +
  'function abs(u){try{return new URL(u,location.href).href;}catch(e){return "";}}' +
  'function sz(el){var s=(el.getAttribute("sizes")||"").toLowerCase();' +
  'var m=s.match(/(\\d+)x(\\d+)/);return m?Math.min(+m[1],+m[2]):0;}' +
  'var best=null,bs=-1,szBest=0;' +
  'var ls=document.querySelectorAll("link[rel]");' +
  'for(var i=0;i<ls.length;i++){' +
  'var el=ls[i],rel=(el.getAttribute("rel")||"").toLowerCase();' +
  'if(rel.indexOf("icon")<0)continue;' +
  'var href=abs(el.getAttribute("href")||"");' +
  'if(!/^https?:\\/\\//i.test(href))continue;' +
  'var s=sz(el),score=0;' +
  'if(rel.indexOf("apple-touch-icon")>=0)score=1000+s;' +
  'else if(s>=128)score=900+s;' +
  'else if(s>=96)score=800+s;' +
  'else if(s>=64)score=700+s;' +
  'else score=s;' +
  'if(score>bs){bs=score;best=href;szBest=s>0?s:(score>=1000?152:(score>=700?128:s));}' +
  '}' +
  'return best?JSON.stringify({url:best,size:szBest,large:bs>=700}):"{}";' +
  '})()';
