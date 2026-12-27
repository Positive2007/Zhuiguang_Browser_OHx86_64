import { http } from '@kit.NetworkKit';
import { BusinessError } from '@kit.BasicServicesKit';

/**
 * 三种真实翻译服务：
 * - Edge：POST https://edge.microsoft.com/translate/translatetext?from=en&to=zh-Hans
 *   body ["text"]，须带浏览器 UA。实测 HTTP 200，返回正确译文且多行保持行对齐。
 * - GLM-4-Flash：智谱官方 OpenAI 兼容接口，需填自己的 API Key。
 * - MyMemory：GET https://api.mymemory.translated.net/get?q=&langpair=en|zh-CN
 *   实测 HTTP 200，单次 q ≤ 500 字符，不支持 auto。
 * 必应翻译接口实测不可用（401 ShowCaptcha），已按用户要求删除。
 */
export type TranslationProvider = 'edge' | 'mymemory' | 'glm' | 'local';

interface GlmMessage {
  role: string;
  content: string;
}
interface GlmChatRequest {
  model: string;
  messages: GlmMessage[];
  temperature: number;
  top_p: number;
  max_tokens: number;
}

const EDGE_ENDPOINT: string = 'https://edge.microsoft.com/translate/translatetext';
const MYMEMORY_ENDPOINT: string = 'https://api.mymemory.translated.net/get';
// 智谱 GLM：沉浸式翻译扩展里 zhipu 服务用的官方 OpenAI 兼容接口，model=glm-4-flash。
// 免费共享额度由扩展服务端代发，第三方应用无法复用；此处用用户自己的智谱 API Key 直连。
const GLM_ENDPOINT: string = 'https://open.bigmodel.cn/api/paas/v4/chat/completions';
const EDGE_UA: string = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/141.0.0.0 Safari/537.36 Edg/141.0.0.0';
const MAX_CHUNK: number = 450;

export const TRANSLATION_PROVIDERS: string[] = ['Edge 翻译（推荐）', 'GLM-4-Flash（智谱）', 'MyMemory', '离线英译中（无需联网）'];
export const TRANSLATION_PROVIDER_KEYS: TranslationProvider[] = ['edge', 'glm', 'mymemory', 'local'];

/**
 * 离线引擎由页面侧注册：ArkTS 调起隐藏引擎 Web 里的 Bergamot Worker。
 * 这样上层 markTextNodes/applyTranslations 的采集与回填逻辑完全复用。
 */
type LocalTranslator = (text: string) => Promise<string>;
let localTranslator: LocalTranslator | undefined = undefined;

export function setLocalTranslator(fn: LocalTranslator): void {
  localTranslator = fn;
}

/** 各服务使用的语言码不同，统一从这里映射 */
export function providerLangCode(code: string, provider: TranslationProvider): string {
  if (code === 'auto') { return 'auto'; }
  if (provider === 'local') { return code; }
  if (provider === 'mymemory') { return code === 'zh-CN' ? 'zh-CN' : code; }
  // Edge 使用 zh-Hans
  return code === 'zh-CN' ? 'zh-Hans' : code;
}

/** 自动检测（字符特征判断）：三个服务都建议显式源语言 */
export function detectSourceLanguage(text: string): string {
  if (/[\u3040-\u30ff]/.test(text)) { return 'ja'; }
  if (/[\uac00-\ud7af]/.test(text)) { return 'ko'; }
  if (/[\u4e00-\u9fff]/.test(text)) { return 'zh-CN'; }
  if (/[\u0400-\u04ff]/.test(text)) { return 'ru'; }
  if (/[\u0600-\u06ff]/.test(text)) { return 'ar'; }
  if (/[\u0590-\u05ff]/.test(text)) { return 'he'; }
  if (/[\u0370-\u03ff]/.test(text)) { return 'el'; }
  if (/[\u0e00-\u0e7f]/.test(text)) { return 'th'; }
  return detectLatinLanguage(text);
}

/**
 * 按文本节点识别语言：整页翻译时用来只翻译目标语种，
 * 避免把中文/俄语/阿拉伯语节点喂给英译中模型产生乱码。
 * 拉丁字母语言用高频词打分，短文本默认英语。
 */
export function detectNodeLanguage(text: string): string {
  if (text.trim().length < 2) { return ''; }
  return detectSourceLanguage(text);
}

// 英文高频词必须覆盖 in/on/of/to/no 等跨语种共用短词。
// 旧表只有 the/and/is...，导致 "…injured in Beirut…" 命中 it 的 in、
// "Tariffs serve no one's interests" 命中 es 的 no，
// 被整页翻译的「只翻 en」过滤器整句跳过（v2.66.4 修复）。
const EN_STOPWORDS: string[] = ['the', 'and', 'is', 'this', 'that', 'for', 'with', 'are', 'was', 'you', 'your',
  'from', 'not', 'have', 'in', 'on', 'of', 'to', 'a', 'an', 'at', 'by', 'no', 'one', 'we', 'our', 'it', 'its',
  'as', 'be', 'been', 'were', 'has', 'had', 'or', 'but', 'their', 'there', 'what', 'which', 'who', 'how',
  'more', 'most', 'some', 'such', 'will', 'can'];

function stopwordsOf(lang: string): string[] {
  switch (lang) {
    case 'fr': return ['le', 'la', 'les', 'des', 'du', 'et', 'est', 'une', 'un', 'pour', 'avec', 'dans', 'sur', 'ce', 'cette'];
    case 'de': return ['der', 'die', 'das', 'und', 'ist', 'ein', 'eine', 'für', 'mit', 'auf', 'im', 'den', 'dem', 'nicht'];
    case 'es': return ['el', 'los', 'las', 'de', 'y', 'es', 'un', 'una', 'para', 'con', 'en', 'por', 'que', 'no'];
    case 'it': return ['il', 'gli', 'di', 'e', 'è', 'un', 'una', 'per', 'con', 'in', 'che', 'non', 'sono'];
    case 'pt': return ['os', 'as', 'de', 'e', 'é', 'um', 'uma', 'para', 'com', 'em', 'que', 'não', 'do', 'da'];
    default: return EN_STOPWORDS;
  }
}

function detectLatinLanguage(text: string): string {
  const words: string[] = text.toLowerCase().match(/[a-z\u00c0-\u00ff]+/g) ?? [];
  if (words.length < 3) { return 'en'; }
  const keys: string[] = ['en', 'fr', 'de', 'es', 'it', 'pt'];
  const scores: number[] = [];
  for (const lang of keys) {
    const list: string[] = stopwordsOf(lang);
    let hits: number = 0;
    for (const w of words) {
      if (list.indexOf(w) >= 0) { hits += 1; }
    }
    scores.push(hits / words.length);
  }
  let best: number = 0;
  for (let i: number = 1; i < scores.length; i++) {
    if (scores[i] > scores[best]) { best = i; }
  }
  // 英文是默认语种：其他语种必须「得分≥0.20 且高出英文≥0.05」才采纳，
  // 防止一两个跨语种共用短词把整句英文判成意/西/法而被跳过。
  if (best > 0 && (scores[best] < 0.20 || scores[best] - scores[0] < 0.05)) { best = 0; }
  return keys[best];
}

/** 把长文本按段落/字符切成 ≤450 字符的请求块 */
export function splitForTranslation(text: string): string[] {
  const chunks: string[] = [];
  const paragraphs: string[] = text.split(/\n+/);
  for (const para of paragraphs) {
    const p: string = para.trim();
    if (p.length === 0) { continue; }
    if (p.length <= MAX_CHUNK) {
      chunks.push(p);
      continue;
    }
    let rest: string = p;
    while (rest.length > MAX_CHUNK) {
      let cut: number = MAX_CHUNK;
      const windowText: string = rest.substring(0, MAX_CHUNK + 1);
      const lastStop: number = Math.max(windowText.lastIndexOf('。'), windowText.lastIndexOf('！'),
        windowText.lastIndexOf('？'), windowText.lastIndexOf('. '), windowText.lastIndexOf('; '));
      if (lastStop > MAX_CHUNK / 2) { cut = lastStop + 1; }
      chunks.push(rest.substring(0, cut).trim());
      rest = rest.substring(cut).trim();
    }
    if (rest.length > 0) { chunks.push(rest); }
  }
  return chunks;
}

/** Edge 免鉴权翻译接口 */
async function translateByEdge(text: string, from: string, to: string): Promise<string> {
  let url: string = EDGE_ENDPOINT + '?to=' + encodeURIComponent(to);
  if (from.length > 0 && from !== 'auto') {
    url += '&from=' + encodeURIComponent(from);
  }
  const request: http.HttpRequest = http.createHttp();
  try {
    const response: http.HttpResponse = await request.request(url, {
      method: http.RequestMethod.POST,
      header: {
        'Content-Type': 'application/json',
        'User-Agent': EDGE_UA,
        'accept': '*/*'
      },
      extraData: JSON.stringify([text]),
      connectTimeout: 12000,
      readTimeout: 12000
    });
    const body: string = String(response.result ?? '');
    if (response.responseCode !== 200) {
      throw new Error('HTTP ' + response.responseCode.toString() + ' ' + body.substring(0, 80));
    }
    const arr: Object[] = JSON.parse(body) as Object[];
    if (arr.length === 0) { throw new Error('接口返回空数组'); }
    const first: Record<string, Object> = arr[0] as Record<string, Object>;
    const translations: Object[] = first['translations'] as Object[];
    if (!translations || translations.length === 0) { throw new Error('接口返回空译文'); }
    const item: Record<string, Object> = translations[0] as Record<string, Object>;
    const result: string = String(item['text'] ?? '').trim();
    if (result.length === 0) { throw new Error('接口返回空译文'); }
    return result;
  } finally {
    request.destroy();
  }
}

/** MyMemory 免费接口 */
async function translateByMyMemory(text: string, from: string, to: string): Promise<string> {
  const url: string = MYMEMORY_ENDPOINT + '?q=' + encodeURIComponent(text) +
    '&langpair=' + encodeURIComponent(from + '|' + to);
  const request: http.HttpRequest = http.createHttp();
  try {
    const response: http.HttpResponse = await request.request(url, {
      method: http.RequestMethod.GET,
      connectTimeout: 15000,
      readTimeout: 15000
    });
    const body: string = String(response.result ?? '');
    if (response.responseCode !== 200) {
      throw new Error('MyMemory HTTP ' + response.responseCode.toString());
    }
    const root: Record<string, Object> = JSON.parse(body) as Record<string, Object>;
    const status: number = Number(root['responseStatus']);
    if (status !== 200) {
      throw new Error(String(root['responseDetails'] ?? '接口拒绝请求'));
    }
    const data: Record<string, Object> = root['responseData'] as Record<string, Object>;
    const result: string = String(data['translatedText'] ?? '').trim();
    if (result.length === 0) { throw new Error('接口返回空译文'); }
    return result;
  } finally {
    request.destroy();
  }
}

/** 智谱 GLM-4-Flash：OpenAI 兼容 chat/completions，需用户自己的 API Key */
async function translateByGlm(text: string, from: string, to: string, apiKey: string): Promise<string> {
  if (apiKey.trim().length === 0) {
    throw new Error('请先在翻译弹窗填入智谱 API Key（open.bigmodel.cn 申请，glm-4-flash 免费）');
  }
  const langLine: string = 'Translate the following text to ' + to + '. Output only the translation, line by line, keeping the same number of lines.\n\n';
  const content: string = langLine + text;
  // 复刻沉浸式翻译扩展的 bodyConfigs: temperature 0.01 / top_p 0.1 / max_tokens 2048
  const msg: GlmMessage = { role: 'user', content: content };
  const messages: GlmMessage[] = [msg];
  const bodyObj: GlmChatRequest = {
    model: 'glm-4-flash',
    messages: messages,
    temperature: 0.01,
    top_p: 0.1,
    max_tokens: 2048
  };
  const request: http.HttpRequest = http.createHttp();
  try {
    const response: http.HttpResponse = await request.request(GLM_ENDPOINT, {
      method: http.RequestMethod.POST,
      header: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ' + apiKey.trim(),
        'User-Agent': EDGE_UA
      },
      extraData: JSON.stringify(bodyObj),
      connectTimeout: 20000,
      readTimeout: 20000
    });
    const body: string = String(response.result ?? '');
    if (response.responseCode !== 200) {
      throw new Error('GLM HTTP ' + response.responseCode.toString() + ' ' + body.substring(0, 120));
    }
    const root: Record<string, Object> = JSON.parse(body) as Record<string, Object>;
    const choices: Object[] = root['choices'] as Object[];
    if (!choices || choices.length === 0) { throw new Error('GLM 返回空 choices'); }
    const choice: Record<string, Object> = choices[0] as Record<string, Object>;
    const message: Record<string, Object> = choice['message'] as Record<string, Object>;
    const result: string = String(message['content'] ?? '').trim();
    if (result.length === 0) { throw new Error('GLM 返回空译文'); }
    return result;
  } finally {
    request.destroy();
  }
}

/** 按所选服务翻译一段文本 */
export async function translateChunk(text: string, from: string, to: string,
  provider: TranslationProvider, apiKey: string = ''): Promise<string> {
  if (text.length === 0) { return ''; }
  try {
    if (provider === 'local') {
      if (!localTranslator) { throw new Error('离线语言包尚未就绪，请先在设置页下载'); }
      const localResult: string = await localTranslator(text);
      // 引擎偶发返回空串时保留原文，避免 applyTranslationsScript 的 if(map[k]) 漏回填。
      return localResult.trim().length > 0 ? localResult : text;
    }
    if (provider === 'edge') { return await translateByEdge(text, from, to); }
    if (provider === 'glm') { return await translateByGlm(text, from, to, apiKey); }
    return await translateByMyMemory(text, from, to);
  } catch (err) {
    const e: BusinessError = err as BusinessError;
    const message: string = e && e.message ? e.message : JSON.stringify(err);
    throw new Error('翻译失败：' + message);
  }
}

/** 整段翻译：自动分块、逐块调用 */
export async function translateFullText(text: string, from: string, to: string,
  provider: TranslationProvider, apiKey: string = ''): Promise<string> {
  const chunks: string[] = splitForTranslation(text);
  if (chunks.length === 0) { return ''; }
  const translated: string[] = [];
  for (const chunk of chunks) {
    translated.push(await translateChunk(chunk, from, to, provider, apiKey));
  }
  return translated.join('\n');
}

/**
 * 给网页文本节点打标记。
 * 必须返回 JS 对象而非 JSON.stringify 字符串，否则 ArkWeb 二次序列化会让
 * JSON.parse 一次只得到字符串，整页翻译显示「已翻译 0 处文本」。
 */
export function markTextNodesScript(): string {
  return `(function(){
    var old = document.querySelectorAll('[data-kh-tr-id]');
    for (var o = 0; o < old.length; o++) { old[o].removeAttribute('data-kh-tr-id'); }
    var walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT, {
      acceptNode: function (n) {
        var p = n.parentElement;
        if (!p) { return NodeFilter.FILTER_REJECT; }
        var tag = p.tagName;
        if (tag === 'SCRIPT' || tag === 'STYLE' || tag === 'NOSCRIPT' || tag === 'TEXTAREA' ||
            p.isContentEditable || p.getAttribute('data-kh-find')) { return NodeFilter.FILTER_REJECT; }
        var v = n.nodeValue || '';
        if (v.trim().length < 2) { return NodeFilter.FILTER_REJECT; }
        return NodeFilter.FILTER_ACCEPT;
      }
    });
    var nodes = [];
    // 旧上限 260 会让长页面后半段完全不翻译；提到 1200 覆盖新闻首页这类长列表。
    while (walker.nextNode() && nodes.length < 1200) { nodes.push(walker.currentNode); }
    var out = {};
    window.__khTrOriginal = out;
    for (var i = 0; i < nodes.length; i++) {
      var node = nodes[i];
      var text = node.nodeValue || '';
      var span = document.createElement('span');
      span.setAttribute('data-kh-tr-id', String(i));
      span.textContent = text;
      node.parentNode.replaceChild(span, node);
      out[String(i)] = text;
    }
    return out;
  })();`;
}

/** 把译文映射写回网页文本节点 */
export function applyTranslationsScript(encoded: string): string {
  return `(function(){
    var map = JSON.parse(decodeURIComponent("${encoded}"));
    var els = document.querySelectorAll('[data-kh-tr-id]');
    for (var i = 0; i < els.length; i++) {
      var k = els[i].getAttribute('data-kh-tr-id');
      if (map[k]) { els[i].textContent = map[k]; }
    }
    return String(els.length);
  })();`;
}

/** 恢复网页原文 */
export function restoreTranslationScript(): string {
  return `(function(){
    var map = window.__khTrOriginal || {};
    var els = document.querySelectorAll('[data-kh-tr-id]');
    for (var i = 0; i < els.length; i++) {
      var k = els[i].getAttribute('data-kh-tr-id');
      if (map[k] !== undefined) { els[i].textContent = map[k]; }
      els[i].removeAttribute('data-kh-tr-id');
    }
    return String(els.length);
  })();`;
}
