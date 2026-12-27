/**
 * 用户脚本引擎（无 CEF 版）。
 *
 * 目标：在 ArkWeb 的 runJavaScript 环境里，让常见油猴/脚本猫脚本尽量按原样运行。
 * 本模块只负责三件事：
 * 1) 解析 ==UserScript== 头（match/include/exclude/grant/require/connect/run-at）
 * 2) 生成 GM_* 兼容层的页面 JS（桥接由 ScriptBridge 提供）
 * 3) URL 匹配，支持 * 通配路径与 /正则/ 形式的 @include
 */
import { UserScript, urlHost } from '../model/BrowserModels';

interface ScriptInfoRoot {
  script: ScriptInfoPayload;
  scriptHandler: string;
  version: string;
  scriptHandlerName: string;
  sandboxMode: string;
}

interface ScriptInfoPayload {
  id: string;
  name: string;
  description: string;
  version: string;
  namespace: string;
  author: string;
  matches: string;
  excludes: string;
  grants: string;
  requires: string;
  runAt: string;
  scriptHandler: string;
  scriptMetaStr: string;
}

export interface ScriptHeader {
  name: string;
  description: string;
  matches: string[];
  excludes: string[];
  grants: string[];
  requires: string[];
  connects: string[];
  runAt: string;
  meta: string;
  namespace: string;
  version: string;
  updateUrl: string;
  downloadUrl: string;
}

/** 从脚本源码提取 UserScript 头。没有头的纯 JS 也能导入，默认全站匹配。 */
export function parseScriptHeader(code: string): ScriptHeader {
  const h: ScriptHeader = {
    name: '', description: '', matches: [], excludes: [], grants: [],
    requires: [], connects: [], runAt: 'document-end', meta: '',
    namespace: '', version: '', updateUrl: '', downloadUrl: ''
  };
  const lines: string[] = code.split('\n');
  let inHeader: boolean = false;
  const metaLines: string[] = [];
  for (let i = 0; i < lines.length && i < 400; i++) {
    const line: string = lines[i].trim();
    if (line.indexOf('==UserScript==') >= 0 && line.indexOf('/==/UserScript==') < 0) {
      inHeader = true;
      metaLines.push(line);
      continue;
    }
    if (!inHeader) { continue; }
    if (line.indexOf('==/UserScript==') >= 0) {
      metaLines.push(line);
      break;
    }
    metaLines.push(line);
    const at: number = line.indexOf('@');
    if (at < 0 || line.charAt(0) !== '/') { continue; }
    const rest: string = line.substring(at + 1);
    const sp: number = rest.indexOf(' ');
    const key: string = (sp < 0 ? rest : rest.substring(0, sp)).toLowerCase();
    const val: string = (sp < 0 ? '' : rest.substring(sp + 1)).trim();
    if (val.length === 0) { continue; }
    if (key === 'name' && h.name.length === 0) { h.name = val; }
    else if (key === 'namespace' && h.namespace.length === 0) { h.namespace = val; }
    else if (key === 'version' && h.version.length === 0) { h.version = val; }
    else if (key === 'description' && h.description.length === 0) { h.description = val; }
    else if (key === 'match' || key === 'include') { h.matches.push(val); }
    else if (key === 'exclude') { h.excludes.push(val); }
    else if (key === 'grant') { h.grants.push(val); }
    else if (key === 'require') { h.requires.push(val); }
    else if (key === 'connect') { h.connects.push(val); }
    else if (key === 'run-at') { h.runAt = val; }
    else if (key === 'updateurl' && h.updateUrl.length === 0) { h.updateUrl = val; }
    else if (key === 'downloadurl' && h.downloadUrl.length === 0) { h.downloadUrl = val; }
  }
  h.meta = metaLines.join('\n');
  if (h.matches.length === 0) { h.matches.push('*://*/*'); }
  return h;
}

/**
 * 按数字段比较脚本版本（v2.0.10 > v2.0.3），避免字符串比较误判。
 * 返回 1 表示 a > b，-1 表示 a < b，0 表示相等。
 */
export function compareScriptVersions(a: string, b: string): number {
  const left: string = (a ?? '').trim().replace(/^v/i, '');
  const right: string = (b ?? '').trim().replace(/^v/i, '');
  if (left === right) { return 0; }
  const la: string[] = left.split(/[.+-]/);
  const lb: string[] = right.split(/[.+-]/);
  const n: number = Math.max(la.length, lb.length);
  for (let i = 0; i < n; i++) {
    const xa: string = i < la.length ? la[i] : '0';
    const xb: string = i < lb.length ? lb[i] : '0';
    const na: number = Number(xa);
    const nb: number = Number(xb);
    if (!isNaN(na) && !isNaN(nb)) {
      if (na !== nb) { return na > nb ? 1 : -1; }
    } else if (xa !== xb) {
      return xa > xb ? 1 : -1;
    }
  }
  return 0;
}

/** 由源码构造可持久化的脚本条目。保留代码原文，元数据单列字段便于快速匹配。 */
export function scriptFromCode(code: string, id: string, sourceUrl: string = ''): UserScript {
  const h: ScriptHeader = parseScriptHeader(code);
  return {
    id: id,
    name: h.name.length > 0 ? h.name : '未命名脚本',
    description: h.description,
    match: h.matches.join(','),
    code: code,
    enabled: true,
    runAt: h.runAt,
    exclude: h.excludes.join(','),
    grants: h.grants.join(','),
    requires: h.requires.join(','),
    connects: h.connects.join(','),
    meta: h.meta,
    namespace: h.namespace,
    version: h.version,
    sourceUrl: sourceUrl.length > 0 ? sourceUrl : h.downloadUrl,
    updateUrl: h.updateUrl,
    downloadUrl: h.downloadUrl,
    lastCheckAt: 0
  } as UserScript;
}

function wildcardToRegExp(pattern: string): RegExp | null {
  let p: string = pattern.trim();
  if (p.length === 0) { return null; }
  if (p === '*' || p === '<all_urls>' || p === '*://*/*' || p === '*://*') {
    return new RegExp('^(https?|file)://', 'i');
  }
  // 正则式 @include /.../flags
  if (p.charAt(0) === '/' && p.length > 2) {
    const last: number = p.lastIndexOf('/');
    if (last > 0) {
      try { return new RegExp(p.substring(1, last), p.substring(last + 1)); } catch (e) { return null; }
    }
  }
  // 通配路径：把 * 变成 .*，其余正则字符转义
  let out: string = '^';
  for (let i = 0; i < p.length; i++) {
    const ch: string = p.charAt(i);
    if (ch === '*') { out += '.*'; }
    else if ('.+?^${}()|[]\\'.indexOf(ch) >= 0) { out += '\\' + ch; }
    else { out += ch; }
  }
  // *://host/path 里的 :// 保持原样，末尾无 / 时允许子路径
  out += '$';
  try { return new RegExp(out, 'i'); } catch (e) { return null; }
}

function onePatternMatches(pattern: string, url: string): boolean {
  const p: string = pattern.trim();
  if (p.length === 0) { return false; }
  if (p === '*' || p === '<all_urls>') { return true; }
  const re: RegExp | null = wildcardToRegExp(p);
  if (re !== null && re.test(url)) { return true; }
  // 简写域名：github.com 匹配 github.com 与 *.github.com
  if (p.indexOf('://') < 0 && p.indexOf('/') < 0 && p.indexOf('*') < 0) {
    const host: string = urlHost(url);
    return host === p || host.endsWith('.' + p);
  }
  return false;
}

/** 脚本是否应在该 URL 注入。排除规则优先。 */
export function scriptMatchesUrl(script: UserScript, url: string): boolean {
  const excludes: string[] = (script.exclude !== undefined ? script.exclude : '').split(',');
  for (const x of excludes) {
    if (onePatternMatches(x, url)) { return false; }
  }
  const matches: string[] = script.match.split(',');
  for (const m of matches) {
    if (onePatternMatches(m, url)) { return true; }
  }
  return false;
}

/** GM_info.script 的 JSON，供页面 shim 直接内联。 */
export function scriptInfoJson(script: UserScript): string {
  const obj: ScriptInfoPayload = {
    id: script.id,
    name: script.name,
    description: script.description,
    version: '1.0',
    namespace: 'kaihong-userscript',
    author: 'local',
    matches: script.match,
    excludes: script.exclude !== undefined ? script.exclude : '',
    grants: script.grants !== undefined ? script.grants : '',
    requires: script.requires !== undefined ? script.requires : '',
    runAt: script.runAt,
    scriptHandler: 'KaihongBrowser',
    scriptMetaStr: script.meta !== undefined ? script.meta : ''
  };
  const root: ScriptInfoRoot = {
    script: obj,
    scriptHandler: 'KaihongBrowser',
    scriptHandlerName: 'KaihongBrowser',
    version: '2.14.0',
    sandboxMode: 'raw'
  };
  return JSON.stringify(root);
}

/**
 * 生成脚本外壳：GM API 全部在这个 IIFE 内定义，脚本之间不互相污染。
 * tabId 让页面侧知道该调用哪个 Web 实例的桥。
 */
export function wrapScriptWithBridge(code: string, script: UserScript, tabId: number): string {
  const info: string = scriptInfoJson(script);
  const ranKey: string = JSON.stringify(script.id + '_' + tabId.toString());
  const head: string[] = [
    '(function(){',
    'window.__khRan=window.__khRan||{};if(window.__khRan[' + ranKey + '])return;window.__khRan[' + ranKey + ']=1;',
    'var unsafeWindow=window;',
    'var GM_info=' + info + ';',
    'var GM_log=function(m){console.log("[userscript]",m);};',
    'var GM_addStyle=function(css){var s=document.createElement("style");s.textContent=css;(document.head||document.documentElement).appendChild(s);return s;};',
    'var GM_addElement=function(tag,attrs){var e=document.createElement(tag);if(attrs&&typeof attrs==="object"){for(var k in attrs){if(k==="textContent")e.textContent=attrs[k];else e.setAttribute(k,attrs[k]);}}(document.head||document.body||document.documentElement).appendChild(e);return e;};',
    'var GM_getValue=function(k,d){try{var v=localStorage.getItem("gm_' + script.id + '_"+k);return v===null?d:JSON.parse(v);}catch(e){return d;}};',
    'var GM_setValue=function(k,v){try{localStorage.setItem("gm_' + script.id + '_"+k,JSON.stringify(v));}catch(e){}};',
    'var GM_deleteValue=function(k){try{localStorage.removeItem("gm_' + script.id + '_"+k);}catch(e){}};',
    'var GM_listValues=function(){var a=[];var p="gm_' + script.id + '_";try{for(var i=0;i<localStorage.length;i++){var k=localStorage.key(i);if(k.indexOf(p)===0)a.push(k.substring(p.length));}}catch(e){}return a;};',
    'var GM_getValues=function(keys){var o={};var arr=Array.isArray(keys)?keys:(keys&&Object.keys?Object.keys(keys):GM_listValues());for(var i=0;i<arr.length;i++){var v=GM_getValue(arr[i]);if(v!==undefined)o[arr[i]]=v;}return o;};',
    'var GM_setValues=function(obj){for(var k in obj)GM_setValue(k,obj[k]);};',
    'var GM_deleteValues=function(arr){for(var i=0;i<arr.length;i++)GM_deleteValue(arr[i]);};',
    'var __khBridge=window.khGMBridge;',
    'var __khCmd=[];',
    'var GM_registerMenuCommand=function(label,fn){__khCmd.push({label:label,fn:fn});return __khCmd.length-1;};',
    'var GM_unregisterMenuCommand=function(id){if(__khCmd[id])__khCmd[id]=null;};',
    'var GM_setClipboard=function(text){if(__khBridge&&__khBridge.clipboard)__khBridge.clipboard(' + tabId.toString() + ',String(text));};',
    'var GM_notification=function(detail,title){var t=typeof detail==="string"?detail:(detail&&detail.text)||"";var h=typeof title==="string"?title:(detail&&detail.title)||"脚本通知";if(__khBridge&&__khBridge.notify)__khBridge.notify(' + tabId.toString() + ',h,t);};',
    'var GM_openInTab=function(url){if(__khBridge&&__khBridge.openInTab)__khBridge.openInTab(' + tabId.toString() + ',String(url));return {close:function(){}};};',
    'var GM_cookie=function(action,details,cb){if(__khBridge&&__khBridge.cookie){__khBridge.cookie(' + tabId.toString() + ',JSON.stringify({action:action,details:details||{}})).then(function(r){try{cb(JSON.parse(r),undefined);}catch(e){cb([],e);}}).catch(function(e){cb([],e);});}else{cb([],"bridge unavailable");}};',
    'var GM_xmlhttpRequest=function(d){var id="x"+Date.now()+Math.random().toString(36).slice(2);',
    '  var cbs={onload:d.onload,onerror:d.onerror,ontimeout:d.ontimeout,onabort:d.onabort,onprogress:d.onprogress,onreadystatechange:d.onreadystatechange,onloadstart:d.onloadstart,onloadend:d.onloadend};',
    '  window.__khXhrCbs=window.__khXhrCbs||{};window.__khXhrCbs[id]=cbs;',
    '  if(cbs.onloadstart)try{cbs.onloadstart({});}catch(e){}',
    '  if(!__khBridge||!__khBridge.xhr){if(cbs.onerror)try{cbs.onerror("bridge unavailable");}catch(e){}return {abort:function(){}};}',
    '  __khBridge.xhr(' + tabId.toString() + ',JSON.stringify({id:id,details:d})).then(function(raw){',
    '    var r;try{r=JSON.parse(raw);}catch(e){r={error:String(e)};}',
    '    var res={readyState:4,status:r.status||0,statusText:r.statusText||"",responseText:r.responseText||"",finalUrl:r.finalUrl||"",responseHeaders:r.responseHeaders||""};',
    '    if(r.responseBase64){try{var bin=atob(r.responseBase64);var arr=new Uint8Array(bin.length);for(var i=0;i<bin.length;i++)arr[i]=bin.charCodeAt(i);res.response=arr.buffer;if(d.responseType==="blob")res.response=new Blob([arr],{type:r.contentType||"application/octet-stream"});}catch(e){}}',
    '    else {res.response=res.responseText;if(d.responseType==="json"){try{res.response=JSON.parse(res.responseText);}catch(e){}}}',
    '    if(r.error){if(cbs.onerror)try{cbs.onerror(r.error);}catch(e){}}',
    '    else if(r.status>=400){if(cbs.onerror)try{cbs.onerror(res);}catch(e){}}',
    '    else if(cbs.onload)try{cbs.onload(res);}catch(e){}',
    '    if(cbs.onreadystatechange)try{cbs.onreadystatechange(res);}catch(e){}',
    '    if(cbs.onloadend)try{cbs.onloadend(res);}catch(e){}',
    '    delete window.__khXhrCbs[id];',
    '  }).catch(function(e){if(cbs.onerror)try{cbs.onerror(String(e));}catch(e2){}});',
    '  return {abort:function(){if(__khBridge&&__khBridge.abort)__khBridge.abort(' + tabId.toString() + ',id);}};',
    '};',
    'var GM_download=function(d,name){var o=(typeof d==="string")?{url:d,name:name}:d;if(!__khBridge||!__khBridge.download){if(o.onerror)o.onerror("bridge unavailable");return {abort:function(){}};}',
    '  __khBridge.download(' + tabId.toString() + ',JSON.stringify(o)).then(function(raw){var r;try{r=JSON.parse(raw);}catch(e){r={error:String(e)};}if(r.ok){if(o.onload)o.onload(r);}else if(o.onerror)o.onerror(r);}).catch(function(e){if(o.onerror)o.onerror(String(e));});return {abort:function(){}};};',
    // 让在页面 end 注入的脚本仍能收到 DOMContentLoaded / load 回调
    '(function(){var add=EventTarget.prototype.addEventListener;EventTarget.prototype.addEventListener=function(t,f,o){',
    '  if((t==="DOMContentLoaded"||t==="load")&&document.readyState!=="loading"&&typeof f==="function"){',
    '    try{f.call(this,{type:t,target:this,currentTarget:this});}catch(e){}return;}',
    '  return add.call(this,t,f,o);};})();',
    // 菜单命令做成页面内的小浮层，所有脚本共用，点开即可执行对应回调
    'window.__khMenuCommands=window.__khMenuCommands||[];',
    '(function(){for(var i=0;i<__khCmd.length;i++){if(__khCmd[i])window.__khMenuCommands.push(__khCmd[i]);}})();',
    '(function(){if(!window.__khMenuCommands.length||document.getElementById("kh-gm-menu"))return;',
    '  var b=document.createElement("button");b.id="kh-gm-menu";b.textContent="脚本菜单";',
    '  b.style.cssText="position:fixed;right:8px;bottom:8px;z-index:2147483000;font:12px sans-serif;padding:4px 8px;border-radius:6px;border:1px solid #888;background:#fff;color:#222;cursor:pointer";',
    '  var box=document.createElement("div");box.style.cssText="position:fixed;right:8px;bottom:38px;z-index:2147483000;display:none;background:#fff;border:1px solid #888;border-radius:6px;padding:4px;min-width:120px;max-height:60vh;overflow:auto";',
    '  var render=function(){box.innerHTML="";for(var i=0;i<window.__khMenuCommands.length;i++){(function(c){if(!c)return;var it=document.createElement("div");it.textContent=c.label;it.style.cssText="font:12px sans-serif;padding:4px 6px;cursor:pointer";it.onclick=function(){try{c.fn();}catch(e){}box.style.display="none";};box.appendChild(it);})(window.__khMenuCommands[i]);}};',
    '  b.onclick=function(){render();box.style.display=box.style.display==="none"?"block":"none";};',
    '  var mount=function(){if(document.body){document.body.appendChild(b);document.body.appendChild(box);}else setTimeout(mount,100);};mount();})();',
    // 脚本猫/Tampermonkey 的 GM.* 新式写法也一并支持
    'var GM={xmlhttpRequest:GM_xmlhttpRequest,download:GM_download,openInTab:GM_openInTab,',
    '  notification:GM_notification,setClipboard:GM_setClipboard,registerMenuCommand:GM_registerMenuCommand,',
    '  unregisterMenuCommand:GM_unregisterMenuCommand,cookie:GM_cookie,addStyle:GM_addStyle,addElement:GM_addElement,',
    '  getValue:GM_getValue,setValue:GM_setValue,deleteValue:GM_deleteValue,listValues:GM_listValues,',
    '  getValues:GM_getValues,setValues:GM_setValues,deleteValues:GM_deleteValues,log:GM_log,info:GM_info};',
    'try{'
  ];
  return head.join('\n') + '\n' + code + '\n}catch(e){console.error("[userscript]'+ script.name + '",e&&e.message?e.message:e);}})();';
}
