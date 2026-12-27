/**
 * 浏览器数据模型定义。
 * OpenHarmony API 23 (ArkTS) 要求类字段显式声明类型，故单独成文件。
 */
import webview from '@ohos.web.webview';

export interface Bookmark {
  title: string;
  url: string;
}

/**
 * 树形书签节点：兼容 Chrome/Edge 导出的文件夹层级。
 * kind = 'folder' 时 children 有效、url 为空；kind = 'link' 时 url 有效。
 */
export interface BookmarkNode {
  id: string;
  name: string;
  kind: string;          // 'folder' | 'link'
  url: string;
  children: BookmarkNode[];
  collapsed: boolean;    // UI 折叠状态（不持久化也可，这里随树一起存）
  /** 站点图标：落盘后的 file:// uri 或 https://host/favicon.ico；空串时 UI 回退到通用图标 */
  favicon?: string;
}

/** 递归统计一棵书签树里的链接数 */
export function countBookmarkLinks(nodes: BookmarkNode[]): number {
  let n: number = 0;
  for (const node of nodes) {
    if (node.kind === 'link') {
      n++;
    } else {
      n += countBookmarkLinks(node.children);
    }
  }
  return n;
}

/** 展平书签树为扁平列表（书签栏/查找用） */
export function flattenBookmarks(nodes: BookmarkNode[]): Bookmark[] {
  const out: Bookmark[] = [];
  collectLinks(nodes, out);
  return out;
}

function collectLinks(list: BookmarkNode[], out: Bookmark[]): void {
  for (const node of list) {
    if (node.kind === 'link') {
      out.push({ title: node.name, url: node.url });
    } else {
      collectLinks(node.children, out);
    }
  }
}

export interface HistoryEntry {
  title: string;
  url: string;
  timestamp: number;
  /** Chromium URLRow::visit_count 等价：累计访问次数，用于 Omnibox 频率打分 */
  visitCount?: number;
  /** Chromium URLRow::typed_count 等价：用户亲手在地址栏输入该 URL 的次数 */
  typedCount?: number;
}

/** 下载记录 */
export interface DownloadRecord {
  url: string;
  fileName: string;
  mimeType: string;
  timestamp: number;
  /** 实际落盘路径（应用沙箱 Download 目录），旧记录可能没有 */
  localPath?: string;
  /** 已导出到用户可见目录后的路径（文件管理器可找到） */
  publicPath?: string;
  /** 导出后的文档 URI，用于调用系统应用打开 */
  publicUri?: string;
  /** 完成 / 下载中 / 失败 */
  status?: string;
  /** 字节数，-1 表示未知 */
  size?: number;
  /** 嗅探下载时记录来源页 Referer，失败重试仍带上 */
  referer?: string;
}

/** 内存态活跃下载（进行中，不落盘；完成后写入 DownloadRecord 历史） */
export interface ActiveDownload {
  /** WebDownloadItem.getGuid() */
  guid: string;
  fileName: string;
  url: string;
  /** -1 表示总大小未知 */
  percent: number;
  received: number;
  total: number;
  /** 字节/秒 */
  speed: number;
  /** 准备中 / 下载中 / 已暂停 / 已完成 / 失败 */
  status: string;
  /** 暂停/继续按钮状态，由 WebDownloadItem.getState() 派生 */
  paused: boolean;
}

/** 站点权限/信息 */
export interface SiteInfo {
  host: string;
  scheme: string;
  secure: boolean;
  title: string;
}

/** Edge 式非密码表单记忆条目：按站点 + 字段名记录用户填过的文本 */
export interface FormSuggestion {
  origin: string;
  field: string;
  value: string;
}

export interface TabItem {
  id: number;
  title: string;
  url: string;       // 地址栏显示的当前地址
  initUrl: string;   // Web 组件 src，仅创建标签时确定，避免导航时被重复加载
  home: boolean;     // 是否为起始页标签
  controller: webview.WebviewController;
  /** 内部功能页标识（settings/extensions/bookmarks/history/downloads/passwords/scripts/tools），空串表示网页 */
  feature: string;
  /** 标签静音：网页内所有音视频元素静音 */
  muted?: boolean;
  /** 标签固定：缩小宽度且不显示关闭按钮（仿 Chrome 固定标签） */
  pinned?: boolean;
  /** 站点图标：onFaviconReceived 落盘后的 file:// uri；空串表示尚未拿到真实图标 */
  favicon?: string;
  /** 加载失败信息（已格式化的原因+错误码）；空串表示无错误 */
  errorInfo?: string;
  /** 从网页链接新开标签时的来源 URL：用于 loadUrl 时补 Referer，避免站点校验 Referer Error */
  referer?: string;
  /** v2.60：拆分视图配对标签 id。拆分关系属于「这一对标签」，不属于全局；
   *  切到别的标签时默认不拆分，只有该标签自己也参与过拆分才显示双窗格。 */
  splitWithId?: number;
}

/** Ctrl+Shift+T 恢复误关标签时保存的最小快照 */
export interface ClosedTab {
  url: string;
  title: string;
  home: boolean;
  feature: string;
}

/** 内部功能页标题映射：ArkTS 不允许无类型对象字面量，改用函数 switch */
export function featureTitle(name: string): string {
  switch (name) {
    case 'settings': return '设置';
    case 'bookmarks': return '书签管理器';
    case 'history': return '历史记录';
    case 'downloads': return '下载管理';
    case 'passwords': return '密码管理';
    case 'tools': return '工具箱';
    case 'changelog': return '更新日志';
    case 'devtools': return '开发者工具';
    default: return '';
  }
}

/** 是否合法功能页名 */
export function isFeature(name: string): boolean {
  return featureTitle(name).length > 0;
}

/** 由功能名得到 about: 伪 URL（例如 settings -> about:settings） */
export function featureUrl(name: string): string {
  return 'about:' + name;
}

/** 判断 URL 是否为内部功能页，返回功能名；不是则返回空串 */
export function featureFromUrl(url: string): string {
  if (!url.startsWith('about:')) { return ''; }
  const name: string = url.substring('about:'.length).toLowerCase();
  // 已取消独立脚本管理页，旧 about:scripts / about:extensions 统一落到设置页
  if (name === 'scripts' || name === 'extensions') { return 'settings'; }
  return isFeature(name) ? name : '';
}

/**
 * 自定义工具栏按钮的预置顺序（对齐 Chromium customize_toolbar 的 pinned_actions 列表）。
 * v2.80.1：与用户原有工具栏保持一致（保留「脚本管理器」，不擅自加入「书签菜单」），
 * 新增可选按钮排在后面，避免升级后改变用户既有按钮集合。
 */
export const DEFAULT_TOOLBAR_BUTTONS: string[] = [
  'forward', 'home', 'split', 'restore',
  'folder', 'find', 'bookmarkPanel', 'downloads', 'history', 'scriptManager',
  'incognito', 'passwordManager', 'bookmarksMenu', 'settings', 'clearData',
  'translate', 'qr', 'reader', 'print', 'devtools', 'source', 'mute'
];

export interface BrowserSettings {
  searchEngine: string;      // 搜索引擎模板，{q} 为占位符（右键搜索等全局入口）
  omniboxSearchEngine: string; // 地址栏独立搜索引擎模板（Chromium 地址栏引擎选择）
  homeSearchEngine: string;    // 起始页搜索框独立搜索引擎模板
  colorSchemeMode: string;   // Chromium 外观模式：light / dark / system（浅色/深色/设备）
  blockTrackers: boolean;    // 拦截追踪域名
  doNotTrack: boolean;       // 发送 DNT 请求头
  safeBrowsingWarning: boolean; // 可执行/安装文件下载前风险提示（对齐 Chrome 危险下载确认）
  javascriptEnabled: boolean;
  darkMode: boolean;         // 强制网页暗色
  incognito: boolean;        // 无痕模式（当前会话）
  imageAccess: boolean;      // 是否加载图片（省流量/隐私）
  textZoom: number;          // 网页文字缩放百分比，默认 100
  homePage: string;          // 主页 URL，空表示用内置起始页
  homeIsNewTabPage: boolean; // Chromium homepage_is_newtabpage：主页设为新标签页
  showHomeButton: boolean;   // Chromium browser.show_home_button：显示主页按钮
  startupMode: string;       // 新标签页行为：newtab / restore / custom
  bookmarkBarMode: string;   // 收藏夹栏：always 总是 / newtab 仅新标签页 / never 从不
  customScript: string;      // 用户脚本（页面加载完成后注入），扩展的轻量替代
  openLinksInNewTab: boolean; // 网页内点击链接默认在新标签页打开
  toolbarButtons: string[];  // 自定义工具栏已启用的按钮 ID（顺序即显示顺序）
  toolbarConfigVersion?: number; // 自定义工具栏配置已迁移标记（1=已按用户原有按钮初始化）
  verticalTabs: boolean;     // 垂直标签页布局
  foldedVerticalTabs: boolean; // 垂直标签页折叠为仅图标
  tabSearchButton: boolean;  // 显示「标签搜索」按钮
  tabSearchSort: string;     // 标签搜索排序：recent / alpha / url
  tabCloseActivation: string; // 关闭标签后激活：adjacent（Chrome 默认）/ recent（最近使用）
  doubleClickCloseTab: boolean; // 双击标签关闭
  rightClickCloseTab: boolean;  // 右键点击标签关闭
  middleClickCloseTab: boolean; // 中键点击标签关闭
  wheelSwitchTab: boolean;      // 标签栏滚轮切换标签
  hoverSelectTab: boolean;      // 悬停标签即激活
  tabHoverCard: boolean;        // 悬停标签显示预览卡片
  newTabAfterCurrent: boolean;  // 新标签在当前标签右侧打开；false=末尾
  lastTabBehavior: string;      // 关闭最后一个标签：newtab / keep
  omniboxOpenMode: string;      // 地址栏输入网址打开方式：current / newtab
  bookmarkOpenMode: string;     // 书签打开方式：current / newtab
  homeOpenMode: string;         // 主页链接打开方式：current / newtab
  popupOpenMode: string;        // 网页弹窗打开方式：newtab / current
  largeBookmarkWarn: boolean;   // 打开大量书签时提示
  largeBookmarkThreshold: number; // 提示阈值
  memorySaver: boolean;      // 省内存模式：自动冻结非活动网页
  memorySaverMinutes: number; // 冻结阈值：5 / 15 / 30 分钟
  githubAccelerate: boolean;  // GitHub 加速：本地代理只加速 GitHub 域名
  userAgentMode: string;      // UA 预设：desktop / edge / firefox / mobile / custom / default
  customUserAgent: string;    // 自定义 UA（userAgentMode=custom 时生效）；空=用预设
  autoTranslatePrompt: boolean; // 检测到英文网页时自动弹出翻译卡片
  themeColor: string;         // 标题栏/标签栏主题色（#RRGGBB，Chromium kColorSysHeader）
  defaultDownloadDirUri?: string; // 用户指定的默认下载目录 URI（file://docs/...）；空=系统默认下载目录
  thirdPartyCookiesBlocked: boolean; // Chrome 默认屏蔽第三方 Cookie（PageInfo → Cookie 和网站数据）
  alwaysShowFullUrls: boolean; // Chrome 地址栏「总是显示完整网址」（默认关闭，聚焦编辑仍显示完整网址）
}

export const DEFAULT_SETTINGS: BrowserSettings = {
  searchEngine: 'https://www.bing.com/search?q={q}',
  omniboxSearchEngine: 'https://www.bing.com/search?q={q}',
  homeSearchEngine: 'https://www.bing.com/search?q={q}',
  colorSchemeMode: 'light',
  blockTrackers: true,
  doNotTrack: true,
  safeBrowsingWarning: true,
  javascriptEnabled: true,
  darkMode: false,
  incognito: false,
  imageAccess: true,
  textZoom: 100,
  homePage: '',
  homeIsNewTabPage: true,
  showHomeButton: true,
  startupMode: 'newtab',
  bookmarkBarMode: 'newtab',
  customScript: '',
  openLinksInNewTab: true,
  toolbarButtons: DEFAULT_TOOLBAR_BUTTONS.slice(),
  verticalTabs: false,
  foldedVerticalTabs: false,
  tabSearchButton: true,
  tabSearchSort: 'recent',
  tabCloseActivation: 'adjacent',
  doubleClickCloseTab: false,
  rightClickCloseTab: false,
  middleClickCloseTab: false,
  wheelSwitchTab: true,
  hoverSelectTab: false,
  tabHoverCard: true,
  newTabAfterCurrent: true,
  lastTabBehavior: 'newtab',
  omniboxOpenMode: 'current',
  bookmarkOpenMode: 'current',
  homeOpenMode: 'current',
  popupOpenMode: 'newtab',
  largeBookmarkWarn: true,
  largeBookmarkThreshold: 5,
  memorySaver: false,
  memorySaverMinutes: 15,
  githubAccelerate: false,
  userAgentMode: 'desktop',
  customUserAgent: '',
  autoTranslatePrompt: true,
  themeColor: '#C2E7FF',      // Chromium CR23 默认 kColorSysHeader
  defaultDownloadDirUri: '',  // 空=系统默认下载目录（file://docs/Download）
  thirdPartyCookiesBlocked: true, // 对齐 Chrome 默认屏蔽第三方 Cookie
  alwaysShowFullUrls: false       // 对齐 Chrome omnibox.always_show_full_urls 默认关闭
};

/**
 * UA 预设表。治本（v2.52）：不再虚报内核版本。
 * 真机实测 getDefaultUserAgent() 为
 *   Mozilla/5.0 (Phone; OpenHarmony 6.1) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/132.0.0.0 Safari/537.36 ArkWeb/6.1.0.35
 * 之前把版本写死成 Chrome/140 来躲网易 CDN，属于虚报高内核，会导致特性检测错配、
 * Client Hints 与 UA 字符串矛盾、JS 指纹穿帮。默认改为：取引擎真实 UA，只把
 * "(Phone; OpenHarmony 6.1)" 形态段换成桌面形态 "(Windows NT 10.0; Win64; x64)"，
 * 内核版本（Chrome/132）与 ArkWeb 标识如实保留 —— 形态是桌面（不跳移动站）、版本如实。
 * 优先级：setCustomUserAgent 设置的值 > 引擎默认；只有形态层被改写，不碰版本。
 */
interface UaPresetMap {
  edge: string;
  firefox: string;
  mobile: string;
  default: string;
}

export const UA_PRESETS: UaPresetMap = {
  edge: 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/132.0.0.0 Safari/537.36 Edg/132.0.0.0',
  firefox: 'Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:141.0) Gecko/20100101 Firefox/141.0',
  mobile: 'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/132.0.0.0 Mobile Safari/537.36',
  default: ''
};

/**
 * 取引擎真实 UA，只把括号内的形态段从 "(Phone; OpenHarmony 6.1)" 换成桌面 Windows 形态，
 * 保留真实的 WebKit/Chrome 版本号与 ArkWeb 标识，绝不虚报内核版本。
 * 返回空串表示读取失败（此时不覆盖，用引擎默认）。
 */
export function realDesktopUserAgent(): string {
  let raw: string = '';
  try {
    raw = webview.WebviewController.getDefaultUserAgent();
  } catch (e) {
    return '';
  }
  if (raw.length === 0) { return ''; }
  const open: number = raw.indexOf('(');
  const close: number = raw.indexOf(')');
  if (open < 0 || close <= open) { return raw; }
  const head: string = raw.substring(0, open + 1);
  const tail: string = raw.substring(close);
  return head + 'Windows NT 10.0; Win64; x64' + tail;
}

/** UA 预设的中文显示名，供设置页下拉使用（顺序与值一一对应） */
export const UA_PRESET_LABELS: string[] = ['桌面（真实内核）', 'Edge', 'Firefox', '移动设备', '系统默认'];
export const UA_PRESET_VALUES: string[] = ['desktop', 'edge', 'firefox', 'mobile', 'default'];

/** 根据设置解析出最终要应用的 UA 字符串；desktop 走真实派生，default 返回空串不覆盖 */
export function resolveUserAgent(settings: BrowserSettings): string {
  const mode: string = settings.userAgentMode;
  if (mode === 'custom') { return settings.customUserAgent.trim(); }
  if (mode === 'edge') { return UA_PRESETS.edge; }
  if (mode === 'firefox') { return UA_PRESETS.firefox; }
  if (mode === 'mobile') { return UA_PRESETS.mobile; }
  if (mode === 'default') { return UA_PRESETS.default; }
  return realDesktopUserAgent();
}

/**
 * 自定义工具栏配置迁移（v2.80.1）：v2.77.0~v2.80.0 曾把默认按钮表写入旧用户配置，
 * 导致「脚本管理器」被关闭、凭空多出「书签菜单」。此处一次性恢复用户原有工具栏按钮，
 * 不对已经手动调整过（带 toolbarConfigVersion）的配置做任何改动。
 */
function migrateToolbarButtons(parsed: BrowserSettings): string[] {
  if (parsed.toolbarConfigVersion !== undefined) {
    return parsed.toolbarButtons !== undefined
      ? parsed.toolbarButtons.slice() : DEFAULT_TOOLBAR_BUTTONS.slice();
  }
  const cur: string[] = parsed.toolbarButtons !== undefined ? parsed.toolbarButtons.slice() : [];
  if (cur.indexOf('bookmarksMenu') >= 0 && cur.indexOf('scriptManager') < 0) {
    return ['forward', 'home', 'split', 'restore', 'folder', 'find',
      'bookmarkPanel', 'downloads', 'history', 'scriptManager'];
  }
  return cur.length > 0 ? cur : DEFAULT_TOOLBAR_BUTTONS.slice();
}

/** 用默认值补齐缺失字段（向前兼容），避免使用受限的 Object.assign */
export function mergeSettings(parsed: BrowserSettings): BrowserSettings {
  const d: BrowserSettings = DEFAULT_SETTINGS;
  const out: BrowserSettings = {
    searchEngine: parsed.searchEngine !== undefined ? parsed.searchEngine : d.searchEngine,
    omniboxSearchEngine: parsed.omniboxSearchEngine !== undefined ? parsed.omniboxSearchEngine :
      (parsed.searchEngine !== undefined ? parsed.searchEngine : d.omniboxSearchEngine),
    homeSearchEngine: parsed.homeSearchEngine !== undefined ? parsed.homeSearchEngine :
      (parsed.searchEngine !== undefined ? parsed.searchEngine : d.homeSearchEngine),
    colorSchemeMode: parsed.colorSchemeMode !== undefined ? parsed.colorSchemeMode : d.colorSchemeMode,
    blockTrackers: parsed.blockTrackers !== undefined ? parsed.blockTrackers : d.blockTrackers,
    doNotTrack: parsed.doNotTrack !== undefined ? parsed.doNotTrack : d.doNotTrack,
    safeBrowsingWarning: parsed.safeBrowsingWarning !== undefined ? parsed.safeBrowsingWarning : d.safeBrowsingWarning,
    javascriptEnabled: parsed.javascriptEnabled !== undefined ? parsed.javascriptEnabled : d.javascriptEnabled,
    darkMode: parsed.darkMode !== undefined ? parsed.darkMode : d.darkMode,
    incognito: parsed.incognito !== undefined ? parsed.incognito : d.incognito,
    imageAccess: parsed.imageAccess !== undefined ? parsed.imageAccess : d.imageAccess,
    textZoom: parsed.textZoom !== undefined ? parsed.textZoom : d.textZoom,
    homePage: parsed.homePage !== undefined ? parsed.homePage : d.homePage,
    homeIsNewTabPage: parsed.homeIsNewTabPage !== undefined ? parsed.homeIsNewTabPage : d.homeIsNewTabPage,
    showHomeButton: parsed.showHomeButton !== undefined ? parsed.showHomeButton : d.showHomeButton,
    startupMode: parsed.startupMode !== undefined ? parsed.startupMode : d.startupMode,
    bookmarkBarMode: parsed.bookmarkBarMode !== undefined ? parsed.bookmarkBarMode : d.bookmarkBarMode,
    customScript: parsed.customScript !== undefined ? parsed.customScript : d.customScript,
    openLinksInNewTab: parsed.openLinksInNewTab !== undefined ? parsed.openLinksInNewTab : d.openLinksInNewTab,
    toolbarButtons: migrateToolbarButtons(parsed),
    toolbarConfigVersion: 1,
    verticalTabs: parsed.verticalTabs !== undefined ? parsed.verticalTabs : d.verticalTabs,
    foldedVerticalTabs: parsed.foldedVerticalTabs !== undefined ? parsed.foldedVerticalTabs : d.foldedVerticalTabs,
    tabSearchButton: parsed.tabSearchButton !== undefined ? parsed.tabSearchButton : d.tabSearchButton,
    tabSearchSort: parsed.tabSearchSort !== undefined ? parsed.tabSearchSort : d.tabSearchSort,
    tabCloseActivation: parsed.tabCloseActivation !== undefined ? parsed.tabCloseActivation : d.tabCloseActivation,
    doubleClickCloseTab: parsed.doubleClickCloseTab !== undefined ? parsed.doubleClickCloseTab : d.doubleClickCloseTab,
    rightClickCloseTab: parsed.rightClickCloseTab !== undefined ? parsed.rightClickCloseTab : d.rightClickCloseTab,
    middleClickCloseTab: parsed.middleClickCloseTab !== undefined ? parsed.middleClickCloseTab : d.middleClickCloseTab,
    wheelSwitchTab: parsed.wheelSwitchTab !== undefined ? parsed.wheelSwitchTab : d.wheelSwitchTab,
    hoverSelectTab: parsed.hoverSelectTab !== undefined ? parsed.hoverSelectTab : d.hoverSelectTab,
    tabHoverCard: parsed.tabHoverCard !== undefined ? parsed.tabHoverCard : d.tabHoverCard,
    newTabAfterCurrent: parsed.newTabAfterCurrent !== undefined ? parsed.newTabAfterCurrent : d.newTabAfterCurrent,
    lastTabBehavior: parsed.lastTabBehavior !== undefined ? parsed.lastTabBehavior : d.lastTabBehavior,
    omniboxOpenMode: parsed.omniboxOpenMode !== undefined ? parsed.omniboxOpenMode : d.omniboxOpenMode,
    bookmarkOpenMode: parsed.bookmarkOpenMode !== undefined ? parsed.bookmarkOpenMode : d.bookmarkOpenMode,
    homeOpenMode: parsed.homeOpenMode !== undefined ? parsed.homeOpenMode : d.homeOpenMode,
    popupOpenMode: parsed.popupOpenMode !== undefined ? parsed.popupOpenMode : d.popupOpenMode,
    largeBookmarkWarn: parsed.largeBookmarkWarn !== undefined ? parsed.largeBookmarkWarn : d.largeBookmarkWarn,
    largeBookmarkThreshold: parsed.largeBookmarkThreshold !== undefined ? parsed.largeBookmarkThreshold : d.largeBookmarkThreshold,
    memorySaver: parsed.memorySaver !== undefined ? parsed.memorySaver : d.memorySaver,
    memorySaverMinutes: parsed.memorySaverMinutes !== undefined ? parsed.memorySaverMinutes : d.memorySaverMinutes,
    githubAccelerate: parsed.githubAccelerate !== undefined ? parsed.githubAccelerate : d.githubAccelerate,
    userAgentMode: parsed.userAgentMode !== undefined ? parsed.userAgentMode : d.userAgentMode,
    customUserAgent: parsed.customUserAgent !== undefined ? parsed.customUserAgent : d.customUserAgent,
    autoTranslatePrompt: parsed.autoTranslatePrompt !== undefined ? parsed.autoTranslatePrompt : d.autoTranslatePrompt,
    themeColor: parsed.themeColor !== undefined ? parsed.themeColor : d.themeColor,
    defaultDownloadDirUri: parsed.defaultDownloadDirUri !== undefined ? parsed.defaultDownloadDirUri : d.defaultDownloadDirUri,
    thirdPartyCookiesBlocked: parsed.thirdPartyCookiesBlocked !== undefined ?
      parsed.thirdPartyCookiesBlocked : d.thirdPartyCookiesBlocked,
    alwaysShowFullUrls: parsed.alwaysShowFullUrls !== undefined ?
      parsed.alwaysShowFullUrls : d.alwaysShowFullUrls
  };
  return out;
}

export interface SearchEngine {
  name: string;
  template: string;
}

export const SEARCH_ENGINES: SearchEngine[] = [
  { name: '必应', template: 'https://www.bing.com/search?q={q}' },
  { name: '百度', template: 'https://www.baidu.com/s?wd={q}' },
  { name: '谷歌', template: 'https://www.google.com/search?q={q}' },
  { name: '搜狗', template: 'https://www.sogou.com/web?query={q}' },
  { name: '360', template: 'https://www.so.com/s?q={q}' },
  { name: 'DuckDuckGo', template: 'https://duckduckgo.com/?q={q}' }
];

export interface QuickSite {
  name: string;
  url: string;
  color: string;
}

export const QUICK_SITES: QuickSite[] = [
  { name: '百度', url: 'https://www.baidu.com', color: '#2932E1' },
  { name: '知乎', url: 'https://www.zhihu.com', color: '#0066FF' },
  { name: '微博', url: 'https://weibo.com', color: '#E6162D' },
  { name: 'B站', url: 'https://www.bilibili.com', color: '#FB7299' },
  { name: '网易', url: 'https://www.163.com', color: '#D32A2A' },
  { name: '腾讯网', url: 'https://www.qq.com', color: '#12B7F5' },
  { name: 'GitHub', url: 'https://github.com', color: '#24292F' },
  { name: 'MDN', url: 'https://developer.mozilla.org/zh-CN/', color: '#000000' }
];

/** 判断输入是 URL 还是搜索词，返回最终 URL */
export function resolveInput(input: string, searchTemplate: string): string {
  const trimmed: string = input.trim();
  if (trimmed.length === 0) {
    return '';
  }
  // 已经是完整 URL
  if (trimmed.startsWith('http://') || trimmed.startsWith('https://') ||
      trimmed.startsWith('file://') || trimmed.startsWith('about:') ||
      trimmed.startsWith('khpack://')) {
    return trimmed;
  }
  // 含域名特征（形如 xxx.com / xxx.cn / ip），补 https
  const hasSchemeLike: boolean = /^[^\s]+\.[^\s]{2,}(\/|$|\?|#)/.test(trimmed) ||
                                  /^localhost(:\d+)?(\/|$)/.test(trimmed);
  if (hasSchemeLike) {
    return 'https://' + trimmed;
  }
  // 否则作为搜索词
  const query: string = encodeURIComponent(trimmed);
  return searchTemplate.replace('{q}', query);
}

/**
 * 纯字符串提取 URL 的 origin（协议+主机+端口），避免依赖 ArkTS 受限的 URL 全局类。
 * 例：https://www.example.com:8080/a?b=1 -> https://www.example.com:8080
 */
export function urlOrigin(url: string): string {
  const schemeEnd: number = url.indexOf('://');
  if (schemeEnd < 0) {
    return '';
  }
  const scheme: string = url.substring(0, schemeEnd);
  if (scheme !== 'http' && scheme !== 'https') {
    return '';
  }
  const rest: string = url.substring(schemeEnd + 3);
  const slash: number = rest.indexOf('/');
  let authority: string = slash >= 0 ? rest.substring(0, slash) : rest;
  if (authority.length === 0) {
    return '';
  }
  // Chromium 的 origin 序列化：主机小写、省略默认端口，
  // 否则 ArkWeb 权限回调与站点设置页的键会不一致导致「允许/拒绝」不生效。
  authority = authority.toLowerCase();
  if (scheme === 'https' && authority.endsWith(':443')) {
    authority = authority.substring(0, authority.length - 4);
  } else if (scheme === 'http' && authority.endsWith(':80')) {
    authority = authority.substring(0, authority.length - 3);
  }
  return scheme + '://' + authority;
}

/** 从 URL 提取主机名（去掉协议、端口、路径、www.） */
export function urlHost(url: string): string {
  const origin: string = urlOrigin(url);
  if (origin.length === 0) {
    return '';
  }
  const noScheme: string = origin.substring(origin.indexOf('://') + 3);
  const hostPort: string = noScheme.split('/')[0];
  const colon: number = hostPort.lastIndexOf(':');
  let host: string = colon >= 0 ? hostPort.substring(0, colon) : hostPort;
  if (host.startsWith('www.')) {
    host = host.substring(4);
  }
  return host;
}

/** 从 URL 提取友好标题（无标题时的兜底） */
export function titleFromUrl(url: string): string {
  if (!url || url.startsWith('about:')) {
    return '新标签页';
  }
  const host: string = urlHost(url);
  return host.length > 0 ? host : url;
}

// ============ 用户脚本管理器 ============

/**
 * 一条用户脚本。等价于油猴脚本的轻量模型：
 * - match: 域名匹配串，逗号分隔；支持 * 通配所有站点、*.example.com、example.com
 * - runAt: document_end（默认，onPageEnd 注入）或 document_start（尽力而为，onPageBegin 注入）
 * - code: 纯 JS 函数体，注入时包进 IIFE 执行
 */
export interface UserScript {
  id: string;
  name: string;
  description: string;
  match: string;
  code: string;
  enabled: boolean;
  runAt: string;
  exclude?: string;
  grants?: string;
  requires?: string;
  connects?: string;
  meta?: string;
  namespace?: string; // @namespace，用于脚本猫/油猴同名同命名空间覆盖更新
  version?: string;   // @version，用于 isInstalled 版本回报（更新/重装提示）
  sourceUrl?: string; // 安装来源 .user.js 直链，用于自动更新重拉
  updateUrl?: string; // @updateURL（油猴标准更新元数据）
  downloadUrl?: string; // @downloadURL（油猴标准下载元数据）
  lastCheckAt?: number; // 上次自动检查更新的时间戳
}

/** 内置脚本集合项（含初始 code，用于一键添加） */
export interface BuiltinScript {
  name: string;
  description: string;
  match: string;
  code: string;
}

/**
 * 全局媒体倍速脚本：注入一个悬浮控制条，控制页面内所有 video/audio 的播放速度。
 * 用数组拼接避免复杂转义；JS 内部统一用双引号字符串。
 * 每 1 秒扫描新出现的媒体元素（兼容 SPA / 懒加载），对动态插入的视频也生效。
 */
const MEDIA_SPEED_SCRIPT: string = [
  '(function(){',
  'if (window.__khSpeedReady) { return; }',
  'window.__khSpeedReady = true;',
  'var rate = 1;',
  'var userClosed = false;',
  // 位置记忆：同一站点下次打开仍在用户拖到的地方，不再固定压住页面右上角的输入框。
  'var savedPos = null;',
  'try { savedPos = JSON.parse(localStorage.getItem("khSpeedPos") || "null"); } catch (e) {}',
  'var sx = savedPos && typeof savedPos.x === "number" ? savedPos.x : Math.max(8, window.innerWidth - 190);',
  'var sy = savedPos && typeof savedPos.y === "number" ? savedPos.y : 110;',
  'var box = document.createElement("div");',
  'box.style.cssText = "position:fixed;left:" + sx + "px;top:" + sy + "px;z-index:2147483647;background:rgba(28,28,32,.92);color:#fff;border-radius:10px;padding:10px;font:12px/1.4 sans-serif;box-shadow:0 2px 14px rgba(0,0,0,.4);width:170px;user-select:none;display:none;";',
  'var title = document.createElement("div");',
  'title.textContent = "▶ 视频倍速";',
  'title.title = "按住标题栏拖动可移动，位置会被记住";',
  'title.style.cssText = "font-weight:bold;margin-bottom:8px;text-align:center;cursor:move;padding:2px 0;border-bottom:1px solid #555;";',
  'box.appendChild(title);',
  'var rates = [0.25,0.5,0.75,1,1.25,1.5,2,3,4];',
  'var btns = [];',
  'var row = document.createElement("div");',
  'rates.forEach(function(r){',
  '  var b = document.createElement("button");',
  '  b.textContent = r + "x";',
  '  b.style.cssText = "margin:2px;padding:4px 6px;font-size:11px;cursor:pointer;border:0;border-radius:4px;background:#45454b;color:#fff;";',
  '  if (r === 1) { b.style.background = "#2964D6"; }',
  '  b.onclick = function(e){',
  '    e.stopPropagation();',
  '    apply(r);',
  '    btns.forEach(function(x){ x.style.background = "#45454b"; });',
  '    b.style.background = "#2964D6";',
  '  };',
  '  btns.push(b);',
  '  row.appendChild(b);',
  '});',
  'box.appendChild(row);',
  'var close = document.createElement("div");',
  'close.textContent = "关闭";',
  'close.style.cssText = "text-align:center;color:#aaa;font-size:10px;margin-top:8px;cursor:pointer;";',
  'close.onclick = function(e){ e.stopPropagation(); userClosed = true; box.style.display = "none"; };',
  'box.appendChild(close);',
  'document.documentElement.appendChild(box);',
  // 标题栏作为拖拽手柄：按钮区不参与拖动，鼠标释放后写入 localStorage。
  'var dragging = false;',
  'var dragX = 0;',
  'var dragY = 0;',
  'title.addEventListener("mousedown", function(e){',
  '  e.preventDefault(); e.stopPropagation();',
  '  dragging = true;',
  '  dragX = e.clientX - parseInt(box.style.left, 10);',
  '  dragY = e.clientY - parseInt(box.style.top, 10);',
  '});',
  'window.addEventListener("mousemove", function(e){',
  '  if (!dragging) { return; }',
  '  var nx = Math.max(0, Math.min(window.innerWidth - box.offsetWidth, e.clientX - dragX));',
  '  var ny = Math.max(0, Math.min(window.innerHeight - box.offsetHeight, e.clientY - dragY));',
  '  box.style.left = nx + "px";',
  '  box.style.top = ny + "px";',
  '});',
  'window.addEventListener("mouseup", function(){',
  '  if (!dragging) { return; }',
  '  dragging = false;',
  '  try { localStorage.setItem("khSpeedPos", JSON.stringify({ x: parseInt(box.style.left, 10), y: parseInt(box.style.top, 10) })); } catch (e) {}',
  '});',
  'function keepPitch(m){',
  '  try { m.preservesPitch = true; } catch (e) {}',
  '  try { m.webkitPreservesPitch = true; } catch (e) {}',
  '  try { m.mozPreservesPitch = true; } catch (e) {}',
  '  try { m.msPreservesPitch = true; } catch (e) {}',
  '}',
  'function videos(){ try { return document.querySelectorAll("video"); } catch (e) { return []; } }',
  'function medias(){ try { return document.querySelectorAll("video,audio"); } catch (e) { return []; } }',
  // 资源嗅探兜底：有些站点先发视频资源请求，video 元素稍后才插入 DOM。
  'function sniffVideo(){',
  '  if (videos().length > 0) { return true; }',
  '  try {',
  '    var es = (window.performance && performance.getEntriesByType("resource")) || [];',
  '    for (var i = 0; i < es.length; i++) {',
  '      var u = es[i].name || "";',
  '      if (/\\.(mp4|m3u8|webm|ogv|ogg|flv)(\\?|$)/i.test(u)) { return true; }',
  '    }',
  '  } catch (e) {}',
  '  return false;',
  '}',
  'function apply(r){',
  '  rate = r;',
  '  var ms = medias();',
  '  for (var i = 0; i < ms.length; i++) {',
  '    try { keepPitch(ms[i]); ms[i].playbackRate = r; } catch (e) {}',
  '  }',
  '}',
  'function sync(){',
  '  var found = sniffVideo();',
  '  if (!found) { box.style.display = "none"; return; }',
  '  if (!userClosed) { box.style.display = "block"; }',
  '  var ms = medias();',
  '  for (var i = 0; i < ms.length; i++) {',
  '    keepPitch(ms[i]);',
  '    try { if (Math.abs(ms[i].playbackRate - rate) > 0.01) { ms[i].playbackRate = rate; } } catch (e) {}',
  '  }',
  '}',
  'apply(1);',
  'sync();',
  'setInterval(sync, 1000);',
  'document.addEventListener("play", sync, true);',
  '})();'
].join('\n');

/**
 * 内置脚本库。只做纯前端、无副作用的实用增强，避免依赖 chrome.* 或外网。
 */
export const BUILTIN_SCRIPTS: BuiltinScript[] = [
  {
    name: '强制深色阅读',
    description: '用 CSS filter 反转页面颜色，夜间阅读更护眼（对图片影响较小）',
    match: '*',
    code: 'var s=document.createElement("style");' +
      's.textContent="html{filter:invert(0.88) hue-rotate(180deg)!important}"' +
      '+(document.body?"body{background:#fff!important}":"");' +
      'document.documentElement.appendChild(s);'
  },
  {
    name: '恢复右键菜单与文本选择',
    description: '去除网页对右键和复制的禁用（部分站点仍会拦截）',
    match: '*',
    code: 'document.oncontextmenu=null;document.onselectstart=null;' +
      'document.oncopy=null;document.addEventListener("contextmenu",function(e){e.stopPropagation();},true);'
  },
  {
    name: '去掉密码明文类型提示',
    description: '演示脚本：把页面所有密码框的 placeholder 清空（可自行改造）',
    match: '*',
    code: 'document.querySelectorAll("input[type=password]").forEach(function(i){i.placeholder="";});'
  },
  {
    name: '🌠 视频倍速',
    description: '仅当页面存在视频（DOM 或视频资源请求）时才显示控制条；可拖动标题栏移动位置并记忆；0.25x~4x 变速且保持原音调',
    match: '*',
    code: MEDIA_SPEED_SCRIPT
  }
];

/** 生成脚本唯一 id（毫秒时间戳 + 随机后缀，避免 Object.assign 等受限 API） */
export function newScriptId(): string {
  const rand: number = Math.floor(Math.random() * 100000);
  return 's' + Date.now().toString() + '_' + rand.toString();
}

/**
 * 判断脚本的 match 串是否匹配给定 URL。
 * 逗号分隔多个模式；* 匹配全部；*.example.com 匹配主域及子域；example.com 匹配含该串的主机。
 */
export function scriptMatches(match: string, url: string): boolean {
  const host: string = urlHost(url);
  const patterns: string[] = match.split(',');
  for (const raw of patterns) {
    const p: string = raw.trim();
    if (p.length === 0) { continue; }
    if (p === '*' || p === '<all_urls>') { return true; }
    if (p.startsWith('*.')) {
      const base: string = p.substring(2);
      if (host === base || host.endsWith('.' + base)) { return true; }
    } else if (host === p || host.endsWith('.' + p)) {
      return true;
    }
  }
  return false;
}
