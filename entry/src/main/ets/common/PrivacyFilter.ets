/**
 * 隐私过滤器：基于域名的追踪器拦截，思路借鉴 ungoogled-chromium / uBlock 的
 * 轻量实现。因为无法改动 ArkWeb 内核，只能在应用层用 Web 组件的
 * onInterceptRequest 回调拦截子资源请求。
 */
// WebResourceResponse 为 ArkUI 全局声明类型，无需 import。

// 精确/后缀匹配的追踪域名（覆盖主流广告与统计 JS）
const TRACKER_DOMAINS: string[] = [
  // Google 分析/广告
  'google-analytics.com', 'googletagmanager.com', 'googlesyndication.com',
  'googleadservices.com', 'doubleclick.net', 'google.com/pagead',
  'analytics.google.com', 'adservice.google.com',
  // Meta
  'connect.facebook.net', 'facebook.com/tr', 'pixel.quantserve.com',
  // 国内统计与广告
  'hm.baidu.com', 'baidu.com/hm.gif', 'tongji.baidu.com',
  'cnzz.com', 'umeng.com', 'umengcloud.com', 'qq.com/mstat',
  'beacon.qq.com', 'ping.qq.com', 'sentry.cn', 'talkingdata.com',
  'getclicky.com', 'matomo.cloud',
  // 通用追踪
  'hotjar.com', 'segment.io', 'mixpanel.com', 'amplitude.com',
  'newrelic.com', 'nr-data.net', 'sentry.io', 'fullstory.com',
  'scorecardresearch.com', 'quantserve.com', 'taboola.com', 'outbrain.com',
  'crashlytics.com', 'firebaseio.com'
];

/** 用户自定义规则（内存缓存，来自持久化存储） */
let CUSTOM_RULES: string[] = [];

export function setCustomRules(rules: string[]): void {
  CUSTOM_RULES = rules.slice();
}

/**
 * 判断自定义规则是否命中。
 * 支持：||domain^ 域名规则、plain-domain 子串规则、关键字（含 ## 的忽略，属元素隐藏）。
 */
function matchesCustomRule(lower: string, rule: string): boolean {
  const r: string = rule.trim().toLowerCase();
  if (r.length === 0 || r.startsWith('!') || r.indexOf('##') >= 0) {
    return false;
  }
  if (r.startsWith('||') && r.endsWith('^')) {
    // 域名边界规则：||example.com^
    const domain: string = r.substring(2, r.length - 1);
    if (domain.length === 0) { return false; }
    const idx: number = lower.indexOf('://');
    const afterScheme: string = idx >= 0 ? lower.substring(idx + 3) : lower;
    const hostPart: string = afterScheme.split('/')[0].split('?')[0];
    return hostPart === domain || hostPart.endsWith('.' + domain);
  }
  if (r.startsWith('||')) {
    const domain: string = r.substring(2);
    return lower.indexOf(domain) >= 0;
  }
  // 普通子串规则
  return lower.indexOf(r) >= 0;
}

/**
 * 判断 URL 是否应被拦截。
 * 只拦截子资源（脚本/图片/XHR），主页本身不会命中，因为列表里都是追踪域名。
 */
export function shouldBlock(url: string): boolean {
  const lower: string = url.toLowerCase();
  for (const domain of TRACKER_DOMAINS) {
    if (lower.indexOf(domain) !== -1) {
      return true;
    }
  }
  for (const rule of CUSTOM_RULES) {
    if (matchesCustomRule(lower, rule)) {
      return true;
    }
  }
  return false;
}

/** 阻断响应：返回 204 No Content，空 body */
export function blockedResponse(): WebResourceResponse {
  const resp: WebResourceResponse = new WebResourceResponse();
  resp.setResponseCode(204);
  resp.setReasonMessage('No Content');
  resp.setResponseData('');
  return resp;
}
