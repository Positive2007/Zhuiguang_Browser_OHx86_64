/**
 * 阅读模式 / 翻译 / 二维码 / 页面统计 工具集。
 * 全部为纯字符串处理 + JS 注入脚本生成，不依赖受限 API（无 new URL / any）。
 */

/** 阅读模式：注入 CSS 隐藏干扰元素、放大正文字号、限制阅读宽度 */
export function readerModeScript(enable: boolean): string {
  if (!enable) {
    return '(function(){var e=document.getElementById("__kh_reader_style");if(e)e.remove();})();';
  }
  return '(function(){' +
    'var old=document.getElementById("__kh_reader_style");if(old)old.remove();' +
    'var s=document.createElement("style");s.id="__kh_reader_style";' +
    's.textContent=' +
    '"body{background:#faf9f6!important;color:#2b2b2b!important;line-height:1.9!important;' +
    'font-family:Georgia,serif!important;font-size:18px!important;max-width:780px!important;' +
    'margin:40px auto!important;padding:0 20px!important}"' +
    '+"img{max-width:100%!important;height:auto!important}"' +
    '+"nav,header,footer,aside,#comments,.comment,.sidebar,.related,.ads,.ad,' +
    '[class*=ad-],[id*=ad-],[class*=sidebar],[class*=nav-]{display:none!important}"' +
    '+"p{font-size:1.05em!important;margin:1em 0!important}";' +
    'document.head.appendChild(s);' +
    '})();';
}

/** 提取正文文本脚本：把结果写入 window.__khArticleText 供 ArkTS 读取 */
export function extractArticleScript(): string {
  return '(function(){' +
    'var nodes=document.querySelectorAll("article,main,[role=main],.content,#content,.post,.article");' +
    'var best="",bestLen=0;' +
    'for(var i=0;i<nodes.length;i++){var t=(nodes[i].innerText||"").trim();' +
    'if(t.length>bestLen){bestLen=t.length;best=t;}}' +
    'if(bestLen<200){best=(document.body&&document.body.innerText)||"";}' +
    'window.__khArticleText=best.substring(0,20000);' +
    'return window.__khArticleText.length;' +
    '})();';
}

/** 页面统计脚本：字数、链接数、图片数、标题 */
export function pageStatsScript(): string {
  return '(function(){' +
    'var txt=(document.body&&document.body.innerText)||"";' +
    'window.__khStats=JSON.stringify({' +
    'chars:txt.length,' +
    'words:txt.trim().split(/\\s+/).length,' +
    'links:document.querySelectorAll("a").length,' +
    'images:document.images.length,' +
    'title:document.title' +
    '});' +
    'return window.__khStats;' +
    '})();';
}

/** Google 翻译整页跳转 URL（免 API Key，最稳妥的整页翻译方案） */
export function translatePageUrl(url: string, targetLang: string): string {
  const sl: string = 'auto';
  const encoded: string = encodeURIComponent(url);
  return 'https://translate.google.com/translate?sl=' + sl + '&tl=' + targetLang + '&u=' + encoded;
}

/** 划词翻译跳转 URL */
export function translateTextUrl(text: string, targetLang: string): string {
  return 'https://translate.google.com/?sl=auto&tl=' + targetLang + '&text=' + encodeURIComponent(text) + '&op=translate';
}

/** 二维码在线生成 API URL（qrserver 免费服务） */
export function qrCodeUrl(content: string): string {
  return 'https://api.qrserver.com/v1/create-qr-code/?size=300x300&data=' + encodeURIComponent(content);
}

/** 文档扩展名：只保留 PDF。Word/Excel/PPT 内核无法渲染，已弃用。 */
const DOC_EXTS: string[] = ['.pdf'];

/**
 * 判断 URL 是否指向 PDF 文档（去掉查询串后看扩展名）。
 */
export function isDocumentUrl(url: string): boolean {
  let clean: string = url.split('?')[0].split('#')[0].toLowerCase();
  for (const ext of DOC_EXTS) {
    if (clean.endsWith(ext)) { return true; }
  }
  return false;
}

/**
 * PDF 直链无需包装：ArkWeb 内置 PDF 渲染器可直接显示。
 * 旧实现用 Google Docs Viewer，需联网且在国内常不可达；这里直接返回原 URL。
 */
export function docViewerUrl(url: string): string {
  return url;
}

/** 文档类型中文名（只支持 PDF） */
export function docTypeName(_url: string): string {
  return 'PDF';
}

/** 常见翻译目标语言 */
export const TRANSLATE_LANGS: string[] = [
  'zh-CN', 'en', 'ja', 'ko', 'fr', 'de', 'es', 'ru'
];

/** 语言代码转中文显示名 */
export function langName(code: string): string {
  if (code === 'zh-CN') { return '简体中文'; }
  if (code === 'en') { return '英语'; }
  if (code === 'ja') { return '日语'; }
  if (code === 'ko') { return '韩语'; }
  if (code === 'fr') { return '法语'; }
  if (code === 'de') { return '德语'; }
  if (code === 'es') { return '西班牙语'; }
  if (code === 'ru') { return '俄语'; }
  return code;
}

/** CSS 字符串转义（打印页眉页脚的标题/网址可能含引号或反斜杠） */
function cssEscapeText(s: string): string {
  return s.replace(/\\/g, '\\\\').replace(/"/g, '\\"').replace(/\r?\n/g, ' ');
}

/**
 * 打印期样式注入脚本（用于 Ctrl+P / 打印为 PDF 友好打印）。
 * 页眉和页脚走 Chromium 131+ 的 @page 边距框，逐页重复并输出真实页码；
 * 打印完成后由 cleanupInjectedScript() 移除，不污染后续页面 DOM（尤其不能影响 createPdf）。
 */
export function printStyleScript(
  grayscale: boolean = false,
  headerFooter: boolean = false,
  title: string = '',
  url: string = '',
  date: string = ''
): string {
  const filter: string = grayscale
    ? 'html,body{-webkit-filter:grayscale(1)!important;filter:grayscale(1)!important}' : '';
  const margin: string = headerFooter
    ? '@page{' +
      '@top-left{content:"' + cssEscapeText(title) + '";font:8pt sans-serif;color:#666}' +
      '@top-right{content:"' + cssEscapeText(date) + '";font:8pt sans-serif;color:#666}' +
      '@bottom-left{content:"' + cssEscapeText(url) + '";font:8pt sans-serif;color:#666}' +
      '@bottom-right{content:"第 " counter(page) " / " counter(pages) " 页";font:8pt sans-serif;color:#666}' +
      '}'
    : '';
  const css: string = margin +
    '@media print{nav,header,footer,aside,.ad{display:none!important}body{font-size:12pt}' +
    filter + '}';
  return '(function(){' +
    'var old=document.getElementById("__kh_print_style");if(old)old.remove();' +
    'var s=document.createElement("style");s.id="__kh_print_style";' +
    's.textContent=' + JSON.stringify(css) + ';' +
    'document.head.appendChild(s);' +
    '})();';
}

/** 强制恢复原始页面（移除所有本应用注入的样式辅助节点） */
export function cleanupInjectedScript(): string {
  return '(function(){' +
    '["__kh_reader_style","__kh_print_style"].forEach(function(id){' +
    'var e=document.getElementById(id);if(e)e.remove();});' +
    '})();';
}
