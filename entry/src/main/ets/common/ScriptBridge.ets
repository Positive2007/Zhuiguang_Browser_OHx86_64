/**
 * 用户脚本 -> ArkTS 的 GM API 桥。
 *
 * 注册为 window.khGMBridge 后，页面里的 GM_xmlhttpRequest / GM_download 等
 * 通过 registerJavaScriptProxy 调到这里。这里用应用侧 HTTP（不受网页 CSP/同源限制），
 * 再用 Promise 把结果返回给页面 shim。
 */
import { http } from '@kit.NetworkKit';
import { util } from '@kit.ArkTS';
import { pasteboard } from '@kit.BasicServicesKit';
import promptAction from '@ohos.promptAction';
import webview from '@ohos.web.webview';
import common from '@ohos.app.ability.common';
import { BusinessError } from '@kit.BasicServicesKit';
import { exportBytesToPublic } from './DataExport';

const TAG: string = 'ScriptBridge';

interface XhrResult {
  id: string;
  status: number;
  statusText: string;
  finalUrl: string;
  responseHeaders: string;
  responseText: string;
  responseBase64: string;
  contentType: string;
  error?: string;
}

interface SimpleResult {
  id?: string;
  status?: number;
  ok?: boolean;
  error?: string;
  path?: string;
  name?: string;
}

interface CookieItem {
  name: string;
  value: string;
  domain: string;
  path: string;
  secure: boolean;
  httpOnly: boolean;
  session: boolean;
}

function str(v: Object | undefined): string {
  if (v === undefined || v === null) { return ''; }
  const s: string = String(v);
  return s === 'undefined' || s === 'null' ? '' : s;
}

function errText(e: Object): string {
  const err: BusinessError = e as BusinessError;
  return err && err.message ? err.message : String(e);
}

export interface ScriptInstalledResult {
  installed: boolean;
  version: string;
}

export class ScriptBridge {
  private context: common.UIAbilityContext | undefined = undefined;
  private openTabFn: ((url: string, referer: string) => void) | null = null;
  private requests: Map<string, http.HttpRequest> = new Map<string, http.HttpRequest>();
  /** 供 window.external.Scriptcat.isInstalled 查询本浏览器已装脚本 */
  scriptLookup: ((name: string, namespace: string) => ScriptInstalledResult) | null = null;

  bind(context: common.UIAbilityContext, openTab: (url: string, referer: string) => void): void {
    this.context = context;
    this.openTabFn = openTab;
  }

  /** 同步方法至少保留一个，registerJavaScriptProxy 要求 methodList 非空 */
  ping(): string {
    return 'ok';
  }

  abort(_tabId: number, id: string): void {
    const req: http.HttpRequest | undefined = this.requests.get(id);
    if (req !== undefined) {
      try { req.destroy(); } catch (e) { /* ignore */ }
      this.requests.delete(id);
    }
  }

  /** 页面侧 GM_xmlhttpRequest 的真正实现，返回 JSON 字符串 */
  async xhr(_tabId: number, raw: string): Promise<string> {
    let id: string = '';
    let url: string = '';
    try {
      const root: Record<string, Object> = JSON.parse(raw) as Record<string, Object>;
      id = str(root['id']);
      const d: Record<string, Object> = root['details'] as Record<string, Object>;
      url = str(d['url']);
      const bad: SimpleResult = { id: id, error: 'empty url' };
      if (url.length === 0) { return JSON.stringify(bad); }
      let method: http.RequestMethod = http.RequestMethod.GET;
      const m: string = str(d['method']).toUpperCase();
      if (m === 'POST') { method = http.RequestMethod.POST; }
      else if (m === 'PUT') { method = http.RequestMethod.PUT; }
      else if (m === 'DELETE') { method = http.RequestMethod.DELETE; }
      else if (m === 'HEAD') { method = http.RequestMethod.HEAD; }
      else if (m === 'PATCH') { method = http.RequestMethod.PATCH; }
      else if (m === 'OPTIONS') { method = http.RequestMethod.OPTIONS; }

      const headers: Record<string, string> = {};
      const hRaw: Object | undefined = d['headers'];
      if (hRaw !== undefined && hRaw !== null) {
        const hs: Record<string, Object> = hRaw as Record<string, Object>;
        const keys: string[] = Object.keys(hs);
        for (const k of keys) { headers[k] = str(hs[k]); }
      }
      const extraRaw: Object | undefined = d['data'];
      let extraData: string | Object | ArrayBuffer | undefined = undefined;
      if (extraRaw !== undefined && extraRaw !== null && typeof extraRaw === 'string') {
        extraData = extraRaw as string;
      }
      const rt: string = str(d['responseType']);
      const opt: http.HttpRequestOptions = {
        method: method,
        header: headers,
        expectDataType: rt === 'arraybuffer' || rt === 'blob'
          ? http.HttpDataType.ARRAY_BUFFER : http.HttpDataType.STRING,
        usingCache: false,
        priority: 1,
        connectTimeout: 15000,
        readTimeout: 30000
      };
      if (extraData !== undefined) { opt.extraData = extraData; }
      const req: http.HttpRequest = http.createHttp();
      this.requests.set(id, req);
      const resp: http.HttpResponse = await req.request(url, opt);
      this.requests.delete(id);
      const out: XhrResult = {
        id: id,
        status: resp.responseCode,
        statusText: '',
        finalUrl: url,
        responseHeaders: JSON.stringify(resp.header),
        responseText: '',
        responseBase64: '',
        contentType: ''
      };
      const hd: Record<string, Object> = resp.header as Record<string, Object>;
      const lower: string[] = Object.keys(hd);
      for (const k of lower) {
        if (k.toLowerCase() === 'content-type') { out.contentType = str(hd[k]); }
      }
      if (resp.result instanceof ArrayBuffer) {
        const bytes: Uint8Array = new Uint8Array(resp.result as ArrayBuffer);
        const b64: util.Base64Helper = new util.Base64Helper();
        out.responseBase64 = b64.encodeToStringSync(bytes);
        // 文本类二进制响应也给出 UTF-8 文本，兼容脚本直接读 responseText 的写法
        try {
          const td: util.TextDecoder = new util.TextDecoder();
          out.responseText = td.decodeToString(bytes);
        } catch (e) { out.responseText = ''; }
      } else {
        out.responseText = str(resp.result as Object);
      }
      req.destroy();
      return JSON.stringify(out);
    } catch (e) {
      this.requests.delete(id);
      console.error(`[${TAG}] xhr failed ${url}: ${errText(e as Object)}`);
      const failed: SimpleResult = { id: id, error: errText(e as Object), status: 0 };
      return JSON.stringify(failed);
    }
  }

  /** GM_download：应用侧下载字节并弹出保存位置（大文件受内存上限保护） */
  async download(_tabId: number, raw: string): Promise<string> {
    let url: string = '';
    let name: string = 'download.bin';
    try {
      const d: Record<string, Object> = JSON.parse(raw) as Record<string, Object>;
      url = str(d['url']);
      if (str(d['name']).length > 0) { name = str(d['name']); }
      const bad: SimpleResult = { ok: false, error: 'empty url' };
      if (url.length === 0) { return JSON.stringify(bad); }
      if (this.context === undefined) {
        const noCtx: SimpleResult = { ok: false, error: 'no context' };
        return JSON.stringify(noCtx);
      }
      const safe: string = name.replace(/[\\/:*?"<>|]/g, '_');
      const req: http.HttpRequest = http.createHttp();
      const resp: http.HttpResponse = await req.request(url, {
        method: http.RequestMethod.GET,
        expectDataType: http.HttpDataType.ARRAY_BUFFER,
        connectTimeout: 15000,
        readTimeout: 60000
      });
      req.destroy();
      if (resp.responseCode >= 400 || !(resp.result instanceof ArrayBuffer)) {
        const httpFail: SimpleResult = { ok: false, error: 'HTTP ' + resp.responseCode.toString() };
        return JSON.stringify(httpFail);
      }
      const bytes: Uint8Array = new Uint8Array(resp.result as ArrayBuffer);
      if (bytes.byteLength > 80 * 1024 * 1024) {
        const tooBig: SimpleResult = { ok: false, error: 'file too large (>80MB)' };
        return JSON.stringify(tooBig);
      }
      const res = await exportBytesToPublic(this.context as common.UIAbilityContext, safe, bytes);
      const out: SimpleResult = { ok: res.ok, path: res.path, error: res.error, name: safe };
      return JSON.stringify(out);
    } catch (e) {
      console.error(`[${TAG}] download failed ${url}: ${errText(e as Object)}`);
      const failed: SimpleResult = { ok: false, error: errText(e as Object) };
      return JSON.stringify(failed);
    }
  }

  openInTab(_tabId: number, url: string, referer?: string): void {
    if (this.openTabFn !== null && url.length > 0) { this.openTabFn(url, referer ?? ''); }
  }

  notify(_tabId: number, title: string, text: string): void {
    const msg: string = title.length > 0 ? (title + '：' + text) : text;
    promptAction.showToast({ message: msg, duration: 2000 });
  }

  clipboard(_tabId: number, text: string): void {
    try {
      const data: pasteboard.PasteData = pasteboard.createData('text/plain', text);
      pasteboard.getSystemPasteboard().setData(data, () => {});
    } catch (e) {
      console.warn(`[${TAG}] clipboard failed: ${errText(e as Object)}`);
    }
  }

  /** GM_cookie：WebCookieManager 只有按 URL 取/设整段 cookie 的能力，做等价适配 */
  async cookie(_tabId: number, raw: string): Promise<string> {
    try {
      const root: Record<string, Object> = JSON.parse(raw) as Record<string, Object>;
      const action: string = str(root['action']);
      const d: Record<string, Object> = root['details'] as Record<string, Object>;
      const url: string = str(d['url']);
      if (url.length === 0) { return '[]'; }
      if (action === 'set') {
        const name: string = str(d['name']);
        const value: string = str(d['value']);
        if (name.length > 0) {
          webview.WebCookieManager.setCookie(url, name + '=' + value + '; Path=/');
        }
        return '[]';
      }
      if (action === 'delete') {
        const name: string = str(d['name']);
        if (name.length > 0) {
          webview.WebCookieManager.setCookie(url, name + '=; Path=/; Max-Age=0');
        }
        return '[]';
      }
      const rawCookie: string = webview.WebCookieManager.getCookie(url);
      const out: Object[] = [];
      const parts: string[] = rawCookie.split(';');
      const wanted: string = str(d['name']);
      for (const part of parts) {
        const idx: number = part.indexOf('=');
        if (idx <= 0) { continue; }
        const k: string = part.substring(0, idx).trim();
        if (wanted.length > 0 && k !== wanted) { continue; }
        const c: CookieItem = {
          name: k, value: part.substring(idx + 1).trim(), domain: '', path: '/',
          secure: false, httpOnly: false, session: true
        };
        out.push(c);
      }
      return JSON.stringify(out);
    } catch (e) {
      console.warn(`[${TAG}] cookie failed: ${errText(e as Object)}`);
      return '[]';
    }
  }

  /** 脚本猫/油猴站点检测协议：window.external.Scriptcat.isInstalled(name, namespace, cb) */
  async scriptInstalled(_tabId: number, name: string, namespace: string): Promise<string> {
    try {
      if (this.scriptLookup) {
        return JSON.stringify(this.scriptLookup(str(name), str(namespace)));
      }
    } catch (e) {
      console.warn(`[${TAG}] scriptInstalled failed: ${errText(e as Object)}`);
    }
    return JSON.stringify({ installed: false, version: '' } as ScriptInstalledResult);
  }

  /** 供 Index 在 Web 组件创建/关闭时成对注册与解绑 */
  static proxyMethods(): string[] {
    return ['ping', 'abort'];
  }

  static asyncMethods(): string[] {
    return ['xhr', 'download', 'openInTab', 'notify', 'clipboard', 'cookie', 'scriptInstalled'];
  }
}
