/**
 * uBlock 规则引擎（内置、默认启用）。
 *
 * 规则数据来自 uBlock Origin 官方 CRX 自带的 EasyList / EasyPrivacy /
 * uBO filters / UrlHaus 列表，由 tools/build_ublock_assets.py 预编译成
 * rawfile/ublock/{net.txt,cosmetic.txt,psl.txt,stats.json}。
 *
 * 网络层走 Web.onInterceptRequest，元素隐藏走 CSS 注入；这两条都是浏览器
 * 内核级能力，不是"启用了一个脚本"的摆设。
 *
 * 明确不支持：需要改写响应体的 $csp/$redirect/$rewrite/$header/$removeparam、
 * 程序化选择器（:has-text/:xpath/+js scriptlets）、主文档拦截。
 * 这些规则在预编译阶段被跳过，计数可在设置页看到。
 */
import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';

interface NetRule {
  kind: string;
  neg: boolean;
  pattern: string;
  domainInc: string[];
  domainExc: string[];
  typeInc: number;
  typeExc: number;
  third: number;
  important: boolean;
  regex: RegExp;
}

const TYPE_SCRIPT: number = 1;
const TYPE_CSS: number = 2;
const TYPE_IMAGE: number = 4;
const TYPE_FONT: number = 8;
const TYPE_XHR: number = 16;
const TYPE_SUBFRAME: number = 32;
const TYPE_OBJECT: number = 128;
const TYPE_MEDIA: number = 64;
const TYPE_PING: number = 256;
const TYPE_OTHER: number = 512;
const TYPE_WORKER: number = 1024;

const blockHosts: Set<string> = new Set<string>();
const exceptHosts: Set<string> = new Set<string>();
const hostRules: Map<string, NetRule[]> = new Map<string, NetRule[]>();
const regexRules: NetRule[] = [];
const psl: Set<string> = new Set<string>();
const cssMap: Map<string, string> = new Map<string, string>();
const cssCache: Map<string, string> = new Map<string, string>();

// P0-2：子串规则按首次出现的关键词建立倒排索引，避免每个请求线性扫全部子串规则。
const subIndex: Map<string, NetRule[]> = new Map<string, NetRule[]>();
const subNoToken: NetRule[] = [];
// 决策缓存：同一 (URL, 发起页, 资源位) 组合只计算一次。有限容量，防止无界增长。
const decisionCache: Map<string, boolean> = new Map<string, boolean>();
const DECISION_CACHE_MAX: number = 4096;
const DECISION_CACHE_SIZE_HALF: number = 2048;

let engineReady: boolean = false;
let statsLine: string = '广告过滤规则尚未加载';
// CSS 规则按需解析：首次真正打开网页时才解析，避免启动时占用 UI 线程。
let cssReady: boolean = false;
let cssRawText: string = '';

function yieldFrame(): Promise<void> {
  return new Promise<void>((resolve) => {
    setTimeout(() => { resolve(); }, 0);
  });
}

function typeBit(resourceType: number): number {
  switch (resourceType) {
    case 1: return TYPE_SUBFRAME;
    case 2: return TYPE_CSS;
    case 3: return TYPE_SCRIPT;
    case 4: return TYPE_IMAGE;
    case 5: return TYPE_FONT;
    case 6: return TYPE_OTHER;
    case 7: return TYPE_OBJECT;
    case 8: return TYPE_MEDIA;
    case 9:
    case 10:
    case 11:
    case 15:
    case 19:
    case 20: return TYPE_WORKER;
    case 12: return TYPE_IMAGE;
    case 13: return TYPE_XHR;
    case 14: return TYPE_PING;
    default: return TYPE_OTHER;
  }
}

/**
 * ArkUI 的 WebResourceRequest 没有 getRequestResourceType()，这里按 URL 推断类型位。
 * 主文档（URL 与发起页相同）返回 0，调用方应跳过拦截以免白屏。
 */
export function uboGuessBit(url: string, frameUrl: string): number {
  if (url === frameUrl) { return 0; }
  const clean: string = url.toLowerCase().split('?')[0].split('#')[0];
  if (clean.endsWith('.js') || clean.endsWith('.mjs') || clean.indexOf('/js/') >= 0) {
    return TYPE_SCRIPT;
  }
  if (clean.endsWith('.css')) { return TYPE_CSS; }
  if (clean.endsWith('.png') || clean.endsWith('.jpg') || clean.endsWith('.jpeg') ||
      clean.endsWith('.gif') || clean.endsWith('.webp') || clean.endsWith('.svg') ||
      clean.endsWith('.ico') || clean.endsWith('.avif')) {
    return TYPE_IMAGE;
  }
  if (clean.endsWith('.woff') || clean.endsWith('.woff2') || clean.endsWith('.ttf') ||
      clean.endsWith('.eot') || clean.endsWith('.otf')) {
    return TYPE_FONT;
  }
  if (clean.endsWith('.mp4') || clean.endsWith('.webm') || clean.endsWith('.mp3') ||
      clean.endsWith('.m4a') || clean.endsWith('.flv')) {
    return TYPE_MEDIA;
  }
  if (clean.indexOf('/api/') >= 0 || clean.endsWith('.json') || clean.endsWith('.php') ||
      clean.endsWith('.ashx') || clean.endsWith('.do') || clean.endsWith('.cgi')) {
    return TYPE_XHR;
  }
  return TYPE_OTHER;
}

function hostOf(url: string): string {
  let rest: string = url;
  const scheme: number = rest.indexOf('://');
  if (scheme >= 0) {
    rest = rest.substring(scheme + 3);
  }
  const end: number = rest.search(/[/?#]/);
  if (end >= 0) { rest = rest.substring(0, end); }
  const at: number = rest.lastIndexOf('@');
  if (at >= 0) { rest = rest.substring(at + 1); }
  const colon: number = rest.lastIndexOf(':');
  if (colon > rest.lastIndexOf(']')) { rest = rest.substring(0, colon); }
  return rest.toLowerCase();
}

function pathOf(url: string): string {
  const scheme: number = url.indexOf('://');
  const start: number = scheme >= 0 ? url.indexOf('/', scheme + 3) : url.indexOf('/');
  if (start < 0) { return ''; }
  const hash: number = url.indexOf('#', start);
  const end: number = hash >= 0 ? hash : url.length;
  // 去掉开头的 '/'，让 ||host/path 形式的规则能直接按前缀比较；保留查询串。
  return url.substring(start + 1, end);
}

function hostMatches(host: string, pattern: string): boolean {
  if (pattern.length === 0) { return false; }
  if (pattern.startsWith('*.')) {
    const core: string = pattern.substring(2);
    return host === core || host.endsWith('.' + core);
  }
  if (pattern.endsWith('.*')) {
    const core: string = pattern.substring(0, pattern.length - 2);
    return host.indexOf(core) >= 0;
  }
  return host === pattern || host.endsWith('.' + pattern);
}

function hostSuffixes(host: string): string[] {
  const labels: string[] = host.split('.');
  const out: string[] = [];
  for (let i: number = 0; i < labels.length; i++) {
    out.push(labels.slice(i).join('.'));
  }
  return out;
}

function registrable(host: string): string {
  const labels: string[] = host.split('.');
  if (labels.length <= 2) { return host; }
  for (let i: number = 1; i < labels.length; i++) {
    const suffix: string = labels.slice(i).join('.');
    if (psl.has(suffix)) {
      return labels.slice(i - 1).join('.');
    }
  }
  return labels.slice(labels.length - 2).join('.');
}

function isThirdParty(host: string, frameHost: string): boolean {
  if (frameHost.length === 0 || frameHost === host) { return true; }
  return registrable(host) !== registrable(frameHost);
}

function appendRule(map: Map<string, NetRule[]>, key: string, rule: NetRule): void {
  let list: NetRule[] | undefined = map.get(key);
  if (!list) {
    list = [];
    map.set(key, list);
  }
  list.push(rule);
}

function isAlphaNum(code: number): boolean {
  return (code >= 97 && code <= 122) || (code >= 48 && code <= 57);
}

/**
 * 取 pattern 中第一个连续 4 个 [a-z0-9] 的窗口作为倒排索引 key。
 * 若 pattern 是某 URL 的子串，则这个窗口一定在该 URL 中出现，
 * 因此用同一方法从 URL 提取窗口来查索引不会漏掉任何匹配。
 */
function firstGram(s: string): string {
  const n: number = s.length;
  for (let i: number = 0; i + 3 < n; i++) {
    if (isAlphaNum(s.charCodeAt(i)) && isAlphaNum(s.charCodeAt(i + 1)) &&
        isAlphaNum(s.charCodeAt(i + 2)) && isAlphaNum(s.charCodeAt(i + 3))) {
      return s.substring(i, i + 4);
    }
  }
  return '';
}

/** 从 URL 中提取所有连续 4 个 [a-z0-9] 的窗口，去重后作为索引查询 key。 */
function urlGrams(url: string): string[] {
  const out: string[] = [];
  const seen: Set<string> = new Set<string>();
  for (let i: number = 0; i + 3 < url.length; i++) {
    if (isAlphaNum(url.charCodeAt(i)) && isAlphaNum(url.charCodeAt(i + 1)) &&
        isAlphaNum(url.charCodeAt(i + 2)) && isAlphaNum(url.charCodeAt(i + 3))) {
      const gram: string = url.substring(i, i + 4);
      if (!seen.has(gram)) {
        seen.add(gram);
        out.push(gram);
      }
    }
  }
  return out;
}

function decode(bytes: Uint8Array): string {
  return new util.TextDecoder('utf-8').decodeToString(bytes);
}

function parseRule(fields: string[]): NetRule {
  const inc: string[] = fields[3].length > 0 ? fields[3].split('|') : [];
  const exc: string[] = fields[4].length > 0 ? fields[4].split('|') : [];
  const kind: string = fields[0];
  let re: RegExp = new RegExp('');
  if (kind === 'R') {
    try {
      re = new RegExp(fields[2], 'i');
    } catch (e) {
      re = new RegExp('(?!)');
    }
  }
  const rule: NetRule = {
    kind: kind,
    neg: fields[1] === '1',
    pattern: fields[2],
    domainInc: inc,
    domainExc: exc,
    typeInc: Number(fields[5]),
    typeExc: Number(fields[6]),
    third: Number(fields[7]),
    important: fields[8] === '1',
    regex: re
  };
  return rule;
}

function addNetLine(line: string): void {
  if (line.length === 0) { return; }
  const f: string[] = line.split('\t');
  if (f.length < 9) { return; }
  const rule: NetRule = parseRule(f);
  if (rule.kind === 'H') {
    const unconditional: boolean = rule.typeInc === 0 && rule.typeExc === 0 &&
      rule.domainInc.length === 0 && rule.domainExc.length === 0 &&
      rule.third === 0 && !rule.important;
    if (unconditional) {
      if (rule.neg) { exceptHosts.add(rule.pattern); }
      else { blockHosts.add(rule.pattern); }
      return;
    }
    appendRule(hostRules, 'H:' + rule.pattern, rule);
    return;
  }
  if (rule.kind === 'P') {
    const slash: number = rule.pattern.indexOf('/');
    const host: string = slash >= 0 ? rule.pattern.substring(0, slash) : rule.pattern;
    appendRule(hostRules, 'P:' + host, rule);
    return;
  }
  if (rule.kind === 'R') {
    regexRules.push(rule);
    return;
  }
  // 子串规则：有可用 4-gram 的进倒排索引，没有的（纯符号/过短）留线性兜底。
  const gram: string = firstGram(rule.pattern);
  if (gram.length === 4) {
    appendRule(subIndex, gram, rule);
  } else {
    subNoToken.push(rule);
  }
}

/**
 * 加载内置规则。重复调用只会执行一次，返回设置页要显示的统计。
 *
 * 启动优化（P0-1）：
 * - 9.6 万条无条件 host 规则单独成 hosts.txt，直接 split → Set，不再逐条 parseRule 造对象；
 * - 条件规则按 4000 行一批解析，每批之间 yield 一次 UI 线程，避免首屏卡死；
 * - 元素隐藏 CSS 只读取文本、延迟到首次打开网页时才解析（见 uboCosmeticCss）。
 */
export async function initUBlock(ctx: common.UIAbilityContext): Promise<string> {
  if (engineReady) { return statsLine; }
  try {
    const rm = ctx.resourceManager;
    // 并行读取五份资源；ArkTS 不支持数组解构，逐个取出。
    const loaded: Uint8Array[] = await Promise.all([
      rm.getRawFileContent('ublock/hosts.txt'),
      rm.getRawFileContent('ublock/net.txt'),
      rm.getRawFileContent('ublock/psl.txt'),
      rm.getRawFileContent('ublock/cosmetic.txt'),
      rm.getRawFileContent('ublock/stats.json')
    ]);
    const hostText: Uint8Array = loaded[0];
    const netText: Uint8Array = loaded[1];
    const pslText: Uint8Array = loaded[2];
    const cssText: Uint8Array = loaded[3];
    const statsText: Uint8Array = loaded[4];

    // 后缀表：直接构造 Set，一次到位。
    for (const line of decode(pslText).split('\n')) {
      if (line.length > 0) { psl.add(line); }
    }

    // 无条件 host 规则：格式为 "<0|1>host"，0=拦截 1=例外。
    const hostLines: string[] = decode(hostText).split('\n');
    for (let i: number = 0; i < hostLines.length; i++) {
      const line: string = hostLines[i];
      if (line.length > 1) {
        if (line.charAt(0) === '1') { exceptHosts.add(line.substring(1)); }
        else { blockHosts.add(line.substring(1)); }
      }
      if (i > 0 && i % 16000 === 0) { await yieldFrame(); }
    }

    // 条件规则：分帧解析，单批不超过 4000 行。
    const netLines: string[] = decode(netText).split('\n');
    for (let i: number = 0; i < netLines.length; i++) {
      addNetLine(netLines[i]);
      if (i > 0 && i % 4000 === 0) { await yieldFrame(); }
    }

    // CSS 只暂存原始文本，真正解析推迟到第一次 uboCosmeticCss() 调用。
    cssRawText = decode(cssText);

    const record: Record<string, string | number> =
      JSON.parse(decode(statsText)) as Record<string, string | number>;
    statsLine = 'uBlock Origin 规则已内置：网络 ' + String(record['net']) + ' 条（host 快速表 ' +
      String(record['host_rules']) + '、条件规则 ' + String(record['conditional_net']) +
      '）、元素隐藏 ' + String(record['cosmetic']) + ' 条（按需解析）；不支持而跳过 ' +
      String(record['skipped_net']) + ' 条。';
    engineReady = true;
  } catch (e) {
    statsLine = 'uBlock 规则加载失败：' + String(e);
  }
  return statsLine;
}

export function uboStats(): string {
  return statsLine;
}

function ruleMatches(rule: NetRule, url: string, host: string, frameHost: string,
  bit: number, third: boolean, path: string): boolean {
  if (rule.typeInc > 0 && (rule.typeInc & bit) === 0) { return false; }
  if (rule.typeExc > 0 && (rule.typeExc & bit) !== 0) { return false; }
  if (rule.third === 1 && !third) { return false; }
  if (rule.third === 2 && third) { return false; }
  if (rule.domainInc.length > 0) {
    let found: boolean = false;
    for (const d of rule.domainInc) {
      if (hostMatches(frameHost, d)) { found = true; break; }
    }
    if (!found) { return false; }
  }
  for (const d of rule.domainExc) {
    if (hostMatches(frameHost, d)) { return false; }
  }
  if (rule.kind === 'H') {
    return hostMatches(host, rule.pattern);
  }
  if (rule.kind === 'P') {
    const slash: number = rule.pattern.indexOf('/');
    if (slash < 0) { return false; }
    const ruleHost: string = rule.pattern.substring(0, slash);
    const rulePath: string = rule.pattern.substring(slash + 1);
    if (rulePath.endsWith('*')) {
      return hostMatches(host, ruleHost) && path.indexOf(rulePath.substring(0, rulePath.length - 1)) === 0;
    }
    return hostMatches(host, ruleHost) && path.indexOf(rulePath) === 0;
  }
  if (rule.kind === 'R') {
    return rule.regex.test(url);
  }
  return url.indexOf(rule.pattern) >= 0;
}

/** 兼容入口：传 WebResourceType 枚举值。 */
export function uboShouldBlock(url: string, frameUrl: string, resourceType: number): boolean {
  return uboShouldBlockBits(url, frameUrl, typeBit(resourceType));
}

/**
 * 判断请求是否应被 uBO 规则拦截。
 * bit 为本引擎的资源类型位（TYPE_SCRIPT / TYPE_IMAGE / ...）。
 * ArkUI 组件回调的 WebResourceRequest 不提供 getRequestResourceType()，
 * 所以调用方按 URL 推断后直接传位掩码。
 */
export function uboShouldBlockBits(url: string, frameUrl: string, bit: number): boolean {
  if (!engineReady) { return false; }
  if (bit <= 0) { return false; }
  const lower: string = url.toLowerCase();
  const host: string = hostOf(lower);
  if (host.length === 0) { return false; }
  const frameHost: string = hostOf(frameUrl.toLowerCase());

  // 决策缓存：同一 URL + 发起页 + 资源位只算一次。
  const cacheKey: string = bit + '|' + frameHost + '|' + lower;
  const cached: boolean | undefined = decisionCache.get(cacheKey);
  if (cached !== undefined) { return cached; }

  const third: boolean = isThirdParty(host, frameHost);
  const path: string = pathOf(lower);

  let blocked: boolean = false;
  let blockedImportant: boolean = false;
  let excepted: boolean = false;
  let exceptedImportant: boolean = false;

  const suffixes: string[] = hostSuffixes(host);
  for (const suffix of suffixes) {
    if (exceptHosts.has(suffix)) { excepted = true; }
    if (blockHosts.has(suffix)) { blocked = true; }
    const hostList: NetRule[] | undefined = hostRules.get('H:' + suffix);
    if (hostList) {
      for (const rule of hostList) {
        if (!ruleMatches(rule, lower, host, frameHost, bit, third, path)) { continue; }
        if (rule.neg) {
          excepted = true;
          if (rule.important) { exceptedImportant = true; }
        } else {
          blocked = true;
          if (rule.important) { blockedImportant = true; }
        }
      }
    }
    const pathList: NetRule[] | undefined = hostRules.get('P:' + suffix);
    if (pathList) {
      for (const rule of pathList) {
        if (!ruleMatches(rule, lower, host, frameHost, bit, third, path)) { continue; }
        if (rule.neg) {
          excepted = true;
          if (rule.important) { exceptedImportant = true; }
        } else {
          blocked = true;
          if (rule.important) { blockedImportant = true; }
        }
      }
    }
  }
  // P0-2：只检查 URL 里实际出现的 4-gram 对应的子串规则，避免全表线性扫。
  const grams: string[] = urlGrams(lower);
  const checked: Set<NetRule> = new Set<NetRule>();
  for (const gram of grams) {
    const list: NetRule[] | undefined = subIndex.get(gram);
    if (!list) { continue; }
    for (const rule of list) {
      if (checked.has(rule)) { continue; }
      checked.add(rule);
      if (!ruleMatches(rule, lower, host, frameHost, bit, third, path)) { continue; }
      if (rule.neg) {
        excepted = true;
        if (rule.important) { exceptedImportant = true; }
      } else {
        blocked = true;
        if (rule.important) { blockedImportant = true; }
      }
    }
  }
  // 无锚点的短规则只能线性兜底（数量很少）。
  for (const rule of subNoToken) {
    if (!ruleMatches(rule, lower, host, frameHost, bit, third, path)) { continue; }
    if (rule.neg) {
      excepted = true;
      if (rule.important) { exceptedImportant = true; }
    } else {
      blocked = true;
      if (rule.important) { blockedImportant = true; }
    }
  }
  for (const rule of regexRules) {
    if (!ruleMatches(rule, lower, host, frameHost, bit, third, path)) { continue; }
    if (rule.neg) {
      excepted = true;
      if (rule.important) { exceptedImportant = true; }
    } else {
      blocked = true;
      if (rule.important) { blockedImportant = true; }
    }
  }
  let result: boolean = false;
  if (!blocked) {
    result = false;
  } else if (!excepted) {
    result = true;
  } else if (blockedImportant && !exceptedImportant) {
    result = true;
  } else {
    result = false;
  }
  // 有限容量 LRU：满了就丢掉最早的一半，避免无界增长。
  if (decisionCache.size >= DECISION_CACHE_MAX) {
    let drop: number = DECISION_CACHE_SIZE_HALF;
    for (const key of decisionCache.keys()) {
      decisionCache.delete(key);
      drop--;
      if (drop <= 0) { break; }
    }
  }
  decisionCache.set(cacheKey, result);
  return result;
}

/** 首次调用时才把 CSS 文本解析进 Map，之后仅查表。 */
function ensureCssParsed(): void {
  if (cssReady) { return; }
  cssReady = true;
  for (const line of cssRawText.split('\n')) {
    if (line.length === 0) { continue; }
    const tab: number = line.indexOf('\t');
    if (tab <= 0) { continue; }
    const domain: string = line.substring(0, tab);
    const css: string = line.substring(tab + 1);
    const old: string | undefined = cssMap.get(domain);
    cssMap.set(domain, old === undefined ? css : old + css);
  }
  cssRawText = '';
}

/** 取当前站点命中的元素隐藏 CSS；同一 host 结果会缓存。 */
export function uboCosmeticCss(url: string): string {
  if (!engineReady) { return ''; }
  ensureCssParsed();
  const host: string = hostOf(url.toLowerCase());
  if (host.length === 0) { return ''; }
  const cached: string | undefined = cssCache.get(host);
  if (cached !== undefined) { return cached; }
  let css: string = '';
  for (const suffix of hostSuffixes(host)) {
    const part: string | undefined = cssMap.get(suffix);
    if (part !== undefined) { css += part; }
  }
  cssCache.set(host, css);
  return css;
}
