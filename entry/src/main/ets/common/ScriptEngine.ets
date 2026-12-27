/**
 * 脚本注入引擎 + chrome.* 兼容层 + CRX 转换器。
 *
 * 职责：
 * 1) polyfillScript(): 生成一段 JS，在页面里模拟 chrome.storage / chrome.i18n /
 *    chrome.runtime 的常用子集，让大量 content script 类扩展无需改写即可运行。
 * 2) wrapScript(): 把用户脚本包成 IIFE，注入时不污染全局、异常不外泄。
 * 3) parseCrx(): 解析 CRX/ZIP 包里的 manifest.json 与 content_scripts，
 *    转成一条 UserScript —— 这是"CRX 一键转脚本"的核心（在应用内完成，无需 PC 工具）。
 *
 * 注意：ArkTS 禁用 new URL()、Object.assign、eval 等；所有 URL 解析走字符串处理。
 */

/**
 * chrome.* 兼容层。用 localStorage 模拟 chrome.storage.local，
 * 用内存 Map 模拟 runtime 消息总线，i18n 直接回退 key。
 * 这段 JS 在每条用户脚本之前注入一次（可开关）。
 */
export function polyfillScript(): string {
  return [
    '(function(){',
    'if(window.__ohosChromePolyfill){return;}window.__ohosChromePolyfill=true;',
    'var c=window.chrome||(window.chrome={});',
    'var mem={};',
    // storage.local：映射到 localStorage，键加前缀隔离
    'var sl={',
    'get:function(keys,cb){var out={};',
    '  if(keys===null||keys===undefined){for(var i=0;i<localStorage.length;i++){var k=localStorage.key(i);if(k.indexOf("cxp_")===0){out[k.substring(4)]=JSON.parse(localStorage.getItem(k));}}}',
    '  else if(typeof keys==="string"){var v=localStorage.getItem("cxp_"+keys);out[keys]=v?JSON.parse(v):undefined;}',
    '  else if(Array.isArray(keys)){for(var j=0;j<keys.length;j++){var vv=localStorage.getItem("cxp_"+keys[j]);out[keys[j]]=vv?JSON.parse(vv):undefined;}}',
    '  if(typeof cb==="function")cb(out);return Promise.resolve(out);},',
    'set:function(obj,cb){for(var k in obj){localStorage.setItem("cxp_"+k,JSON.stringify(obj[k]));}if(typeof cb==="function")cb();return Promise.resolve();},',
    'remove:function(keys,cb){var arr=Array.isArray(keys)?keys:[keys];for(var i=0;i<arr.length;i++)localStorage.removeItem("cxp_"+arr[i]);if(typeof cb==="function")cb();return Promise.resolve();},',
    'clear:function(cb){var del=[];for(var i=0;i<localStorage.length;i++){var k=localStorage.key(i);if(k.indexOf("cxp_")===0)del.push(k);}for(var j=0;j<del.length;j++)localStorage.removeItem(del[j]);if(cb)cb();return Promise.resolve();}',
    '};',
    'c.storage=c.storage||{};c.storage.local=c.storage.local||sl;',
    'c.storage.sync=c.storage.sync||sl;',
    // runtime：消息总线 + 版本信息
    'var listeners=[];',
    'c.runtime=c.runtime||{};',
    'c.runtime.id=c.runtime.id||"ohos-userscript-host";',
    'c.runtime.getURL=function(p){return p;};',
    'c.runtime.getManifest=function(){return {version:"1.0"};};',
    'c.runtime.sendMessage=function(msg,cb){for(var i=0;i<listeners.length;i++){try{listeners[i](msg,{id:c.runtime.id},function(){});}catch(e){}}if(typeof cb==="function")cb(undefined);return Promise.resolve();};',
    'c.runtime.onMessage=c.runtime.onMessage||{addListener:function(fn){if(typeof fn==="function")listeners.push(fn);},removeListener:function(fn){var i=listeners.indexOf(fn);if(i>=0)listeners.splice(i,1);}};',
    'c.runtime.lastError=undefined;',
    // i18n：回退到 key 本身
    'c.i18n=c.i18n||{};',
    'c.i18n.getMessage=function(key){return key;};',
    // extension：给依赖 chrome.extension 的老脚本兜底
    'c.extension=c.extension||{};',
    'c.extension.sendMessage=function(msg,cb){if(typeof cb==="function")cb(undefined);};',
    '})();'
  ].join('\n');
}

/**
 * 把一段脚本包成 IIFE，隔离作用域、吞掉异常。
 * gmLike=true 时额外注入 GM_addStyle / GM_setValue / GM_getValue 三个常用油猴 API 的替身。
 */
export function wrapScript(code: string, gmLike: boolean): string {
  let gm: string = '';
  if (gmLike) {
    gm = [
      'var GM_addStyle=function(css){var s=document.createElement("style");s.textContent=css;(document.head||document.documentElement).appendChild(s);return s;};',
      'var GM_setValue=function(k,v){localStorage.setItem("gm_"+k,JSON.stringify(v));};',
      'var GM_getValue=function(k,d){var x=localStorage.getItem("gm_"+k);return x?JSON.parse(x):d;};',
      'var GM_deleteValue=function(k){localStorage.removeItem("gm_"+k);};',
      'var GM_log=function(m){console.log("[userscript]",m);};'
    ].join('');
  }
  return '(function(){try{' + gm + '\n' + code + '\n}catch(e){console.error("[userscript]",e&&e.message?e.message:e);}})();';
}

/** 从 manifest 的 matches/host 中取第一个可用匹配串，失败回退 * */
function firstMatch(matches: string[] | undefined): string {
  if (matches && matches.length > 0) {
    const parts: string[] = [];
    for (const m of matches) {
      // 把 Chrome 风格 *://*.example.com/* 简化成 *.example.com
      let s: string = m.replace('*://', '').replace('http://', '').replace('https://', '');
      const star: number = s.indexOf('/');
      if (star >= 0) { s = s.substring(0, star); }
      if (s.length > 0) { parts.push(s); }
    }
    if (parts.length > 0) { return parts.join(','); }
  }
  return '*';
}

/** 提取 manifest.content_scripts[].js / .css 的绝对路径列表 */
function collectFiles(scripts: object[] | undefined, field: string): string[] {
  const out: string[] = [];
  if (!scripts) { return out; }
  for (const cs of scripts) {
    const obj = cs as Record<string, object>;
    const raw = obj[field] as object[];
    if (Array.isArray(raw)) {
      for (const item of raw) {
        const f: string = String(item);
        if (f.length > 0 && out.indexOf(f) < 0) { out.push(f); }
      }
    }
  }
  return out;
}

/**
 * 解析 CRX 包里的 manifest.json 文本，提取可转部分，返回转换报告。
 * 说明：CRX 是 ZIP 格式，本函数接收"解压后的 manifest.json 文本 + 各文件文本"，
 * 由上层 UI 负责解压（使用 zlib / 系统文件选择），这里只做纯文本转换逻辑，便于测试。
 */
export interface CrxConvertResult {
  ok: boolean;
  name: string;
  description: string;
  match: string;
  code: string;
  warnings: string;
}

export function convertManifest(manifestText: string, fileMap: Map<string, string>): CrxConvertResult {
  const warn: string[] = [];
  let name: string = '导入的扩展';
  let description: string = '';
  let matchPattern: string = '*';
  const codeParts: string[] = [];

  try {
    const manifest = JSON.parse(manifestText) as Record<string, object>;
    if (typeof manifest['name'] === 'string') { name = manifest['name'] as string; }
    if (typeof manifest['description'] === 'string') { description = manifest['description'] as string; }

    const csRaw = manifest['content_scripts'];
    const contentScripts: object[] = Array.isArray(csRaw) ? csRaw as object[] : [];

    if (contentScripts.length === 0) {
      warn.push('该扩展没有 content_scripts，主体可能是后台页或 popup，无法自动转换。');
    } else {
      const matches: string[] = [];
      for (const cs of contentScripts) {
        const obj = cs as Record<string, object>;
        const raw = obj['matches'] as object[];
        if (Array.isArray(raw)) {
          for (const m of raw) {
            const mh: string = String(m);
            if (mh.length > 0) { matches.push(mh); }
          }
        }
      }
      matchPattern = firstMatch(matches.length > 0 ? matches : undefined);

      // 注入 CSS 转成 GM_addStyle 风格
      const cssFiles: string[] = collectFiles(contentScripts, 'css');
      for (const f of cssFiles) {
        const css: string | undefined = fileMap.get(f);
        if (css !== undefined) {
          codeParts.push('(function(){var s=document.createElement("style");s.textContent=' +
            JSON.stringify(css) + ';(document.head||document.documentElement).appendChild(s);})();');
        } else {
          warn.push('缺少文件：' + f + '（CSS 未转换）');
        }
      }

      // 注入 JS 直接拼接
      const jsFiles: string[] = collectFiles(contentScripts, 'js');
      for (const f of jsFiles) {
        const js: string | undefined = fileMap.get(f);
        if (js !== undefined) {
          codeParts.push('(function(){' + js + '})();');
        } else {
          warn.push('缺少文件：' + f + '（脚本未转换）');
        }
      }
    }

    // 检查后台 / 权限，给出明确提示
    if (manifest['background'] !== undefined) {
      warn.push('含后台脚本(background)：ArkWeb 无扩展后台进程，相关功能不会生效。');
    }
    const perms = manifest['permissions'];
    if (Array.isArray(perms) && perms.length > 0) {
      const permStr: string = perms.join(',');
      if (permStr.indexOf('webRequest') >= 0 || permStr.indexOf('debugger') >= 0 ||
          permStr.indexOf('tabs') >= 0 || permStr.indexOf('cookies') >= 0) {
        warn.push('使用了 webRequest/tabs/cookies 等扩展专属权限，这些 API 无法 polyfill，相关功能不可用。');
      }
    }
    if (manifest['action'] !== undefined || manifest['browser_action'] !== undefined) {
      warn.push('含 popup 界面：未转换，可在应用内用脚本方式重写。');
    }
  } catch (err) {
    return {
      ok: false,
      name: name,
      description: description,
      match: matchPattern,
      code: '',
      warnings: 'manifest.json 解析失败，请确认选择的是有效的扩展包。'
    };
  }

  return {
    ok: codeParts.length > 0,
    name: name,
    description: description,
    match: matchPattern,
    code: codeParts.join('\n'),
    warnings: warn.join('\n')
  };
}

/**
 * 扩展商店页面识别结果。
 */
export interface StoreExtInfo {
  recognized: boolean;
  platform: string;   // edge / chrome / unknown
  extId: string;      // 扩展 ID（Edge 32 位字母 / Chrome 32 位字母）
  crxUrl: string;     // 官方 CRX 下载直链（可复制到 PC 下载后用转换流程）
  assessment: string; // 诚实的能力评估
}

/**
 * 识别 Edge / Chrome 扩展商店详情页，提取扩展 ID 并生成官方 CRX 下载直链。
 *
 * 为什么不是"一键安装"：本应用基于 ArkWeb，没有 Chromium 扩展运行时
 * （无 background service worker / webRequest / declarativeNetRequest）。
 * 观星浏览器能装扩展是因为它把整个 CEF(Chromium) 内核编进了 HAP，
 * 那是 C++ 原生工程，不是 ArkWeb 外壳能补的。这里提供的是边界内真实可用的能力：
 * 识别商店页 → 拿到扩展 ID → 官方 CRX 直链 → 引导转成 content script。
 *
 * 支持输入：
 *  - Edge: https://microsoftedge.microsoft.com/addons/detail/<slug>/<id>
 *  - Chrome: https://chromewebstore.google.com/detail/<slug>/<id>?...
 *  - 直接粘贴 32 位小写字母的扩展 ID
 */
export function detectExtensionStore(input: string): StoreExtInfo {
  const raw: string = input.trim();
  const lower: string = raw.toLowerCase();
  let platform: string = 'unknown';
  let extId: string = '';

  // Edge 商店：路径形如 /addons/detail/<slug>/<32位id>
  if (lower.indexOf('microsoftedge.microsoft.com/addons/detail') >= 0 ||
      lower.indexOf('edge.microsoft.com/addons') >= 0) {
    platform = 'edge';
    extId = extractExtId(raw);
  } else if (lower.indexOf('chromewebstore.google.com/detail') >= 0 ||
             lower.indexOf('chrome.google.com/webstore/detail') >= 0) {
    platform = 'chrome';
    extId = extractExtId(raw);
  } else if (/^[a-p]{32}$/.test(lower)) {
    // 直接粘贴的扩展 ID：Edge 商店 ID 字符集为 a-p
    platform = 'edge';
    extId = lower;
  }

  if (extId.length === 0) {
    return {
      recognized: false, platform: 'unknown', extId: '', crxUrl: '',
      assessment: '未识别到扩展商店详情页或扩展 ID。请打开 Edge/Chrome 扩展商店的某个扩展详情页，或直接粘贴 32 位扩展 ID。'
    };
  }

  // 与观星 BrowserExtensionStore.storeCrxDownloadUrl 完全一致：
  // x 参数必须是「id=<ID>&installsource=ondemand&uc」整体 URL 编码后的一串，
  // 即 x=id%3D<ID>%26installsource%3Dondemand%26uc。
  // 关键教训：写成未编码的 x=id=<ID>&installsource=ondemand&uc 会让 Edge 服务返回 HTTP 500。
  // 实测：未编码版恒 500；编码版 HTTP 200 + 1.7MB CRX（篡改猴 ID iikmkjmpaadaobahmlepeloendndfphd）。
  const crxVersion: string = '131.0.0.0';
  const encodedQuery: string = 'id%3D' + extId + '%26installsource%3Dondemand%26uc';
  const crxUrl: string = platform === 'chrome'
    ? 'https://clients2.google.com/service/update2/crx?response=redirect&prodversion=' + crxVersion +
      '&acceptformat=crx3&x=' + encodedQuery
    : 'https://edge.microsoft.com/extensionwebstorebase/v1/crx?response=redirect&prodversion=' + crxVersion +
      '&acceptformat=crx3&x=' + encodedQuery;

  const assessment: string =
    '已识别 ' + (platform === 'chrome' ? 'Chrome' : 'Edge') + ' 扩展，ID：' + extId + '。\n' +
    '本应用已内嵌真实 x86_64 CEF 内核，可在「CEF 扩展」面板点「安装到浏览器」：' +
    '内核会从上方官方 CRX 直链下载并按 ID 安装，随后弹出权限确认。\n' +
    '边界说明：内核二进制里写明"扩展运行仍在适配中"，因此部分依赖后台 service worker、' +
    'webRequest 拦截、代理的扩展可能无法完整运行；纯 content_scripts 兼容性最好。';

  return { recognized: true, platform: platform, extId: extId, crxUrl: crxUrl, assessment: assessment };
}

/** 从商店详情页 URL 里提取 32 位扩展 ID（大小写字母/数字，Edge 为 a-p） */
function extractExtId(url: string): string {
  // 去掉查询串和锚点
  let path: string = url.split('?')[0].split('#')[0];
  // 按 / 切分，取最后一段；Chrome 的 id 通常是最后一段，Edge 同理
  const segs: string[] = path.split('/').filter((s: string) => s.length > 0);
  for (let i: number = segs.length - 1; i >= 0; i--) {
    const seg: string = segs[i];
    if (/^[a-pA-P0-9]{32}$/.test(seg)) {
      return seg.toLowerCase();
    }
  }
  return '';
}
