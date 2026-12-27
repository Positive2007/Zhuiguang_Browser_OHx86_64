/**
 * 观星式 ArkWeb 扩展注入层。
 *
 * 复刻观星 BrowserNativeExtensions 的做法（modules_disasm.txt 69878+ / 265346+）：
 * - 数据源：libgxcefprobe.so.extensionSnapshotAsync() 的 JSON，观星快照里每个扩展含
 *   contentScripts[{matches, excludes, code, css, runAt, nativeOnly}]、id、name、version 等。
 * - 注入方式：WebviewController.runJavaScript(script)，在普通 ArkWeb 网页里装一个
 *   window.chrome API 兼容层（runtime.id/getURL/sendMessage/onMessage、storage.local），
 *   再按 matches 匹配 URL 注入 css 与 content script code。
 * - 边界：需要真 MV3 background worker / native messaging 的扩展（nativeOnly）走 CEF 内核，
 *   ArkWeb 注入层跳过它们，不伪造能力。
 *
 * 这保证"安装的扩展在每一个网页内启用生效"：每当页面 onPageEnd 都重新注入，
 * 并按 injectionKey 去重，避免同一页重复执行 content script。
 */
import webview from '@ohos.web.webview';

const TAG: string = 'NativeExtInjector';

/** 与观星 NativeContentScript 对齐 */
interface NativeContentScript {
  matches: string[];
  excludes: string[];
  code: string;
  css: string;
  runAt: string;
  nativeOnly: boolean;
}

/** 与观星 NativeExtensionSnapshot 里注入相关的字段对齐（只取需要的） */
export interface NativeExtension {
  id: string;
  name: string;
  version: string;
  enabled: boolean;
  contentScripts: NativeContentScript[];
}

/** 每个标签页记录已注入的 key，避免同页重复执行（用 tabId 做键，避免持有 controller 引用） */
const injectedKeys: Map<number, Set<string>> = new Map<number, Set<string>>();

function str(v: Object | undefined): string {
  if (v === undefined || v === null) { return ''; }
  const s: string = String(v);
  return s === 'undefined' || s === 'null' ? '' : s;
}

function boolOf(v: Object | undefined): boolean {
  if (v === undefined || v === null) { return false; }
  if (typeof v === 'boolean') { return v === true; }
  if (typeof v === 'number') { return (v as number) > 0; }
  return String(v) === 'true';
}

function strArray(v: Object | undefined): string[] {
  const out: string[] = [];
  if (v === undefined || v === null || !Array.isArray(v)) { return out; }
  const arr: Object[] = v as Object[];
  for (const item of arr) {
    const s: string = str(item);
    if (s.length > 0) { out.push(s); }
  }
  return out;
}

/** 把 match pattern（<all_urls> / *://* / 域名通配）转成匹配判定，复刻观星 nativeExtensionMatchesUrl */
export function matchPattern(pattern: string, url: string): boolean {
  if (pattern.length === 0) { return false; }
  if (pattern === '<all_urls>' || pattern === '*://*/*' || pattern === '*://*') { return true; }
  // file:// / about: / chrome-extension:// 页面默认不匹配，观星也要求 ^https?://
  const low: string = url.toLowerCase();
  if (low.indexOf('http://') !== 0 && low.indexOf('https://') !== 0) { return false; }
  const p: string = pattern.trim();
  let schemeOk: boolean = false;
  let rest: string = p;
  if (p.indexOf('*://') === 0) {
    schemeOk = true;
    rest = p.substring(4);
  } else if (p.indexOf('http://') === 0 || p.indexOf('https://') === 0) {
    const split: number = p.indexOf('://');
    const sch: string = p.substring(0, split);
    schemeOk = low.indexOf(sch + '://') === 0;
    rest = p.substring(split + 3);
  } else {
    schemeOk = true;
  }
  if (!schemeOk) { return false; }
  rest = rest.replace(/^\*\./, '').replace(/\/\*$/, '');
  if (rest.length === 0 || rest === '*') { return true; }
  const hostPart: string = rest.split('/')[0];
  const after: string = low.substring(low.indexOf('://') + 3);
  const host: string = after.split('/')[0].split(':')[0];
  const target: string = hostPart.toLowerCase();
  if (target.indexOf('*') >= 0) {
    const parts: string[] = target.split('*');
    let cursor: number = 0;
    for (const seg of parts) {
      if (seg.length === 0) { continue; }
      const at: number = host.indexOf(seg, cursor);
      if (at < 0) { return false; }
      cursor = at + seg.length;
    }
    return true;
  }
  return host === target || host.endsWith('.' + target);
}

/** JSON 转义成可安全嵌入 JS 字符串的字面量 */
function jsString(s: string): string {
  return JSON.stringify(s);
}

/** 生成观星式 window.chrome API 兼容层脚本（复刻 nativeExtensionRuntimeScript 的 shim） */
function buildChromeShim(extId: string): string {
  const idLit: string = jsString(extId);
  return '(function(){try{' +
    'var c=window.chrome||(window.chrome={});' +
    'c.runtime=c.runtime||{};' +
    'c.runtime.id=' + idLit + ';' +
    'c.runtime.getURL=function(p){return "chrome-extension://"+' + idLit + '+"/"+(p||"").replace(/^\\//,"");};' +
    'c.runtime.getManifest=c.runtime.getManifest||function(){return {id:' + idLit + '};};' +
    'if(!c.runtime.sendMessage)c.runtime.sendMessage=function(m,cb){' +
    '  try{var e=new CustomEvent("__gx_ext_message__",{detail:m});window.dispatchEvent(e);' +
    '  if(typeof cb==="function")cb(undefined);}catch(err){}' +
    '  return Promise.resolve(undefined);};' +
    'if(!c.runtime.onMessage)c.runtime.onMessage={addListener:function(f){' +
    '  window.addEventListener("__gx_ext_message__",function(e){try{f(e.detail,{},function(){});}catch(err){}});}};' +
    'if(!c.runtime.onMessageExternal)c.runtime.onMessageExternal=c.runtime.onMessage;' +
    'c.storage=c.storage||{};' +
    'if(!c.storage.local)c.storage.local={get:function(k,cb){var r={};try{' +
    '  var raw=localStorage.getItem("__gx_ext_storage_"+' + idLit + ');if(raw)r=JSON.parse(raw||"{}");' +
    '  }catch(err){}var out={};if(typeof k==="string"){if(k in r)out[k]=r[k];}' +
    '  else if(k&&k.length!==undefined){for(var i=0;i<k.length;i++)if(k[i] in r)out[k[i]]=r[k[i]];}' +
    '  else {for(var p in r)out[p]=r[p];}' +
    '  if(typeof cb==="function")cb(out);return Promise.resolve(out);},' +
    'set:function(obj,cb){try{var raw=localStorage.getItem("__gx_ext_storage_"+' + idLit + ');' +
    '  var r=raw?JSON.parse(raw):{};for(var p in obj)r[p]=obj[p];' +
    '  localStorage.setItem("__gx_ext_storage_"+' + idLit + ',JSON.stringify(r));}catch(err){}' +
    '  if(typeof cb==="function")cb();},' +
    'remove:function(k,cb){try{var raw=localStorage.getItem("__gx_ext_storage_"+' + idLit + ');' +
    '  var r=raw?JSON.parse(raw):{};var ks=(k&&k.length!==undefined)?k:[k];' +
    '  for(var i=0;i<ks.length;i++)delete r[ks[i]];' +
    '  localStorage.setItem("__gx_ext_storage_"+' + idLit + ',JSON.stringify(r));}catch(err){}' +
    '  if(typeof cb==="function")cb();}};' +
    'if(!c.storage.sync)c.storage.sync=c.storage.local;' +
    'if(!c.i18n)c.i18n={getMessage:function(k){return k||"";}};' +
    '}catch(e){console.warn("[gx-ext-shim]",e);}})();';
}

/** 把 css 包成注入页面的 style 标签脚本 */
function buildCssInject(css: string, key: string): string {
  if (css.length === 0) { return ''; }
  return '(function(){try{if(document.getElementById(' + jsString(key) + '))return;' +
    'var s=document.createElement("style");s.id=' + jsString(key) + ';' +
    's.setAttribute("data-gx-extension","1");s.textContent=' + jsString(css) + ';' +
    '(document.head||document.documentElement).appendChild(s);}catch(e){}})();';
}

/** content script code 用 try/catch 包起来，单个扩展报错不影响页面与其它扩展 */
function buildCodeInject(code: string, extName: string): string {
  if (code.length === 0) { return ''; }
  return '(function(){try{' + code + '}catch(e){console.error(' +
    jsString('[观星扩展兼容]' + extName) + ',e);}})();';
}

/**
 * 解析 CEF 扩展快照 JSON。兼容数组或 {extensions:[...]} 两种形态。
 * 只做只读解析，不执行任何扩展代码。
 */
export function parseSnapshot(snapshotText: string): NativeExtension[] {
  const out: NativeExtension[] = [];
  if (snapshotText.length < 2) { return out; }
  try {
    const parsed: Object = JSON.parse(snapshotText) as Object;
    let arr: Object[] = [];
    if (Array.isArray(parsed)) {
      arr = parsed as Object[];
    } else {
      const obj: Record<string, Object> = parsed as Record<string, Object>;
      const list: Object | undefined = obj['extensions'] ?? obj['items'] ?? obj['data'];
      if (list !== undefined && Array.isArray(list)) { arr = list as Object[]; }
    }
    for (const raw of arr) {
      const item: Record<string, Object> = raw as Record<string, Object>;
      const ext: NativeExtension = {
        id: str(item['id']),
        name: str(item['name']),
        version: str(item['version']),
        enabled: item['enabled'] === undefined ? true : boolOf(item['enabled']),
        contentScripts: []
      };
      const csRaw: Object | undefined = item['contentScripts'];
      if (csRaw !== undefined && Array.isArray(csRaw)) {
        for (const cel of csRaw as Object[]) {
          const c: Record<string, Object> = cel as Record<string, Object>;
          ext.contentScripts.push({
            matches: strArray(c['matches']),
            excludes: strArray(c['excludes']),
            code: str(c['code']),
            css: str(c['css']),
            runAt: str(c['runAt']),
            nativeOnly: boolOf(c['nativeOnly'])
          });
        }
      }
      out.push(ext);
    }
  } catch (e) {
    console.warn(`[${TAG}] parseSnapshot failed: ${String(e)}`);
  }
  return out;
}

/** 判断某扩展是否有适用于该 URL 的 content script（排除 nativeOnly） */
export function scriptsForUrl(ext: NativeExtension, url: string): NativeContentScript[] {
  const result: NativeContentScript[] = [];
  for (const cs of ext.contentScripts) {
    if (cs.nativeOnly) { continue; }
    let hit: boolean = false;
    for (const m of cs.matches) {
      if (matchPattern(m, url)) { hit = true; break; }
    }
    if (!hit) { continue; }
    let excluded: boolean = false;
    for (const x of cs.excludes) {
      if (matchPattern(x, url)) { excluded = true; break; }
    }
    if (excluded) { continue; }
    result.push(cs);
  }
  return result;
}

/**
 * 把一个扩展的兼容层 + content script 注入到指定网页。
 * tabId 用于去重；返回本次注入的脚本条数（0 表示无脚本可注入）。
 */
export async function injectExtensionIntoPage(
  controller: webview.WebviewController, tabId: number, ext: NativeExtension,
  url: string): Promise<number> {
  if (!ext.enabled) { return 0; }
  const scripts: NativeContentScript[] = scriptsForUrl(ext, url);
  if (scripts.length === 0) { return 0; }

  const key: string = ext.id + '|' + url;
  let set: Set<string> | undefined = injectedKeys.get(tabId);
  if (set === undefined) {
    set = new Set<string>();
    injectedKeys.set(tabId, set);
  }
  if (set.has(key)) { return 0; }
  set.add(key);

  // 1) chrome API 兼容层
  const shim: string = buildChromeShim(ext.id);
  try { await controller.runJavaScript(shim); } catch (e) {
    console.warn(`[${TAG}] shim inject failed: ${String(e)}`);
    return 0;
  }
  // 2) 每个 content script 的 CSS + JS
  let count: number = 0;
  for (let i: number = 0; i < scripts.length; i++) {
    const cs: NativeContentScript = scripts[i];
    const cssScript: string = buildCssInject(cs.css, 'gx-ext-' + ext.id + '-' + i.toString());
    if (cssScript.length > 0) {
      try { await controller.runJavaScript(cssScript); count++; } catch (_e) { /* 单条失败继续 */ }
    }
    const codeScript: string = buildCodeInject(cs.code, ext.name.length > 0 ? ext.name : ext.id);
    if (codeScript.length > 0) {
      try { await controller.runJavaScript(codeScript); count++; } catch (_e) { /* 单条失败继续 */ }
    }
  }
  return count;
}

/**
 * 页面加载完成后调用：解析快照 → 对每个启用扩展注入到该页。
 * snapshotText 由调用方从 extensionSnapshotAsync() 获取后传入，避免重复 IO。
 * 返回注入统计描述，供 UI 显示"已在本页生效 N 条脚本"。
 */
export async function injectAllExtensions(
  controller: webview.WebviewController, tabId: number, url: string,
  snapshotText: string): Promise<string> {
  if (url.indexOf('http://') !== 0 && url.indexOf('https://') !== 0) { return ''; }
  const exts: NativeExtension[] = parseSnapshot(snapshotText);
  let total: number = 0;
  const names: string[] = [];
  for (const ext of exts) {
    const n: number = await injectExtensionIntoPage(controller, tabId, ext, url);
    if (n > 0) {
      total += n;
      names.push(ext.name.length > 0 ? ext.name : ext.id);
    }
  }
  if (total === 0) { return ''; }
  return '本页已注入 ' + total.toString() + ' 条扩展脚本（' + names.join('、') + '）';
}
