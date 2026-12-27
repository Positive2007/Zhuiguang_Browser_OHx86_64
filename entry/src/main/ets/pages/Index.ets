import webview from '@ohos.web.webview';
import window from '@ohos.window';
import hilog from '@ohos.hilog';
// 以下类型均为 ArkUI/OpenHarmony 全局声明，无需 import：
// WebResourceResponse, WebResourceRequest, OnInterceptRequestEvent, WebDarkMode,
// OnConsoleEvent, ConsoleMessage, MessageLevel,
// WebContextMenuResult, WebContextMenuParam, OnContextMenuShowEvent,
// OnPermissionRequestEvent, PermissionRequest, FullScreenEnterEvent, FullScreenExitHandler,
// KeyEvent, KeyType, ModifierKey
import promptAction from '@ohos.promptAction';
import { http } from '@kit.NetworkKit';
import connection from '@ohos.net.connection';
import common from '@ohos.app.ability.common';
import ConfigurationConstant from '@ohos.app.ability.ConfigurationConstant';
import Want from '@ohos.app.ability.Want';
import wantConstant from '@ohos.ability.wantConstant';
import bundleManager from '@ohos.bundle.bundleManager';
import { KeyCode } from '@kit.InputKit';
import { userAuth } from '@kit.UserAuthenticationKit';
import cryptoFramework from '@ohos.security.cryptoFramework';
import { unifiedDataChannel, uniformTypeDescriptor } from '@kit.ArkData';
import udc from '@ohos.data.unifiedDataChannel';
import { pasteboard, BusinessError } from '@kit.BasicServicesKit';
import { backgroundTaskManager } from '@kit.BackgroundTasksKit';
import wantAgent, { WantAgent } from '@ohos.app.ability.wantAgent';
import { fileIo, fileUri, picker } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import {
  TabItem, ClosedTab, Bookmark, BookmarkNode, HistoryEntry, BrowserSettings, QuickSite, SearchEngine,
  UserScript, BuiltinScript, DownloadRecord, ActiveDownload, SiteInfo, FormSuggestion,
  resolveInput, titleFromUrl, urlOrigin, urlHost, QUICK_SITES, SEARCH_ENGINES,
  BUILTIN_SCRIPTS, newScriptId, scriptMatches, countBookmarkLinks,
  featureTitle, isFeature, featureUrl, featureFromUrl, mergeSettings,
  resolveUserAgent, UA_PRESETS, UA_PRESET_LABELS, UA_PRESET_VALUES,
  DEFAULT_TOOLBAR_BUTTONS
} from '../model/BrowserModels';
import { Ico } from '../common/IconFont';
import { Ui, THEME_PRESETS, ThemePreset, BrowserTheme, ChromePalette, InnerPalette,
  chromePalette, innerPalette, resolveBrowserTheme } from '../common/UiToken';
import { BrowserStore } from '../common/BrowserStore';
import { CHANGELOG, ChangeEntry } from '../common/ChangelogData';
import { PasswordVault, Credential } from '../common/PasswordVault';
import { PasswordSaveProxy } from '../common/PasswordSaveProxy';
import { shouldBlock, blockedResponse, setCustomRules } from '../common/PrivacyFilter';
import { initUBlock, uboShouldBlockBits, uboGuessBit, uboCosmeticCss, uboStats } from '../common/UBlockEngine';
import { ScriptStore } from '../common/ScriptStore';
import { CrxConvertResult, polyfillScript, wrapScript, convertManifest,
  detectExtensionStore, StoreExtInfo } from '../common/ScriptEngine';
import {
  readerModeScript, extractArticleScript, pageStatsScript, translatePageUrl,
  translateTextUrl, qrCodeUrl, TRANSLATE_LANGS, langName, printStyleScript, cleanupInjectedScript,
  isDocumentUrl, docViewerUrl
} from '../common/ReaderTools';
import { pickTextFile, parseBookmarksHtml, parseBookmarksTree, looksLikePasswordCsv,
  pickLocalDocument, PickedDocument } from '../common/FileImport';
import { ScriptBridge, ScriptInstalledResult } from '../common/ScriptBridge';
import { compareScriptVersions, parseScriptHeader, ScriptHeader, scriptFromCode,
  scriptMatchesUrl, wrapScriptWithBridge } from '../common/UserScriptEngine';
import { SniffResource, SniffDownloadResult, SNIFF_DOM_JS, sniffKindOfUrl, sniffFileName,
  downloadWithReferer } from '../common/ResourceSniffer';
import { CefKernelStatus, CrxDownloadResult, probeKernel, openPreview as cefOpenPreview,
  navigateEmbedded as cefNavigate, openExtensionManager as cefOpenManager,
  closeEmbedded as cefClose, extensionSnapshot as cefApiSnapshot,
  installStatus as cefInstallStatus, installCrx as cefInstall,
  installCrxWithRetry as cefInstallRetry, statusCodeOf as cefStatusCode,
  ensureExtensionService as cefEnsureService,
  setExtensionEnabled as cefApiSetEnabled, setDeveloperMode as cefDevMode,
  uninstall as cefUninstall, grantPermissions as cefGrant,
  pickCrxToSandbox, extensionIdFromStoreLink, downloadCrxFromStore as cefDownloadCrx
} from '../common/CefExtensionBridge';
import { CrxManifestInfo, parseCrxManifestFile } from '../common/CrxManifestReader';
import { injectAllExtensions } from '../common/NativeExtensionInjector';
import { ExportResult, exportDownloadToPublic, exportDownloadToDir,
  persistDirPermission, activateDirPermission } from '../common/DownloadExport';
import { buildBookmarksHtml, buildPasswordsCsv, exportTextToPublic, exportBytesToPublic } from '../common/DataExport';
import { handleWebFileSelector, cleanupStaleUploadCopies } from '../common/WebUploadBridge';
import { GitHubAccelerator } from '../common/GitHubAccelerator';
import { faviconUrl, saveFaviconPixelMap, savedFaviconPath, LARGE_ICON_PROBE_JS } from '../common/FaviconStore';
import { SiteIconInfo } from '../common/BrowserStore';
import { image } from '@kit.ImageKit';
import { componentSnapshot } from '@kit.ArkUI';
import print from '@ohos.print';
import { subsetPdfPages } from '../common/PdfPageTool';
import { detectSourceLanguage, detectNodeLanguage, translateFullText, translateChunk, markTextNodesScript,
  applyTranslationsScript, restoreTranslationScript, providerLangCode, TRANSLATION_PROVIDERS,
  TRANSLATION_PROVIDER_KEYS, TranslationProvider, setLocalTranslator } from '../common/TranslationService';
import { findEngineScript, findMarkScript, findNextScript, findClearScript } from '../common/FindInPage';
import { OfflineTranslationPack, MtPackProgress } from '../common/OfflineTranslationPack';

/** @Builder 多参数按值传递不随 @State 刷新；设置页行组件统一用单参数对象字面量按引用传递。 */
interface SettingToggleParams { label: string; sub: string; checked: boolean; onChange: (v: boolean) => void; keys: string; }
interface SettingActionParams { label: string; sub: string; action: string; onClick: () => void; danger: boolean; keys: string; }
interface SettingChoiceParams { label: string; sub: string; options: string[]; current: string; onPick: (v: string) => void; keys: string; }
interface SettingButtonsParams { label: string; sub: string; buttons: string[]; onPick: (index: number) => void; keys: string; }
interface SettingTextParams { label: string; sub: string; value: string; placeholder: string; onChange: (v: string) => void; onSubmit: () => void; keys: string; }
interface SettingSliderParams { label: string; sub: string; value: number; onChange: (v: number, mode: SliderChangeMode) => void; keys: string; }

/** 下载管理页统一操作按钮参数（保证所有按钮悬停渲染一致） */
interface DownloadActionChipParams {
  label: string;
  hoverKey: string;
  accent: boolean;
  danger: boolean;
  onTap: () => void;
}

/** 网页侧按键回调：Web 组件吞掉硬件按键时，由页面 keydown 经 JS Proxy 兜底。 */
type WebKeyCallback = (key: string, ctrl: boolean, shift: boolean, alt: boolean) => boolean;

class WebKeyProxy {
  private callback: WebKeyCallback = (_k: string, _c: boolean, _s: boolean, _a: boolean) => false;

  setHandler(cb: WebKeyCallback): void {
    this.callback = cb;
  }

  handle(key: string, ctrl: boolean, shift: boolean, alt: boolean): boolean {
    return this.callback(key, ctrl, shift, alt);
  }
}

/**
 * 网页侧全屏状态回调。
 * 部分 x86 ArkWeb 构建上 onFullScreenEnter 不回调，但网页的 fullscreenchange
 * 是标准 DOM 事件、一定触发，所以用它做第二通道，避免"点了全屏没反应"。
 */
type WebFullscreenCallback = (active: boolean) => void;

class WebFullscreenProxy {
  private callback: WebFullscreenCallback = (_active: boolean) => {};

  setHandler(cb: WebFullscreenCallback): void {
    this.callback = cb;
  }

  notify(active: boolean): void {
    this.callback(active);
  }
}

/**
 * 离线翻译引擎桥：把 rawfile 里的运行时字节和沙箱里的语言包字节交给隐藏引擎页，
 * 并接收 Worker 译文回执。ArkWeb 的 fetch 不支持自定义 scheme，只能走 JS Proxy。
 */
type MtAckCallback = (id: number, text: string, ok: boolean) => void;

class MtEngineBridge {
  private ctx: common.Context | undefined = undefined;
  private pack: OfflineTranslationPack | undefined = undefined;
  private ack: MtAckCallback | undefined = undefined;

  bind(ctx: common.Context, pack: OfflineTranslationPack, ack: MtAckCallback): void {
    this.ctx = ctx;
    this.pack = pack;
    this.ack = ack;
  }

  getRawBase64(name: string): string {
    if (!this.ctx || name.indexOf('/') >= 0 || name.indexOf('..') >= 0) { return ''; }
    try {
      const bytes: Uint8Array = this.ctx.resourceManager.getRawFileContentSync('mt/' + name);
      const helper: util.Base64Helper = new util.Base64Helper();
      return helper.encodeToStringSync(bytes);
    } catch (e) { return ''; }
  }

  getPackBase64(name: string): string {
    if (!this.pack) { return ''; }
    return this.pack.readBase64(name);
  }

  onResult(id: number, text: string, ok: boolean): void {
    if (this.ack) { this.ack(id, text, ok); }
  }
}

interface MtPendingRequest {
  resolve: (value: string) => void;
  reject: (err: Error) => void;
  timer: number;
}

const DOMAIN: number = 0x2B00;
const TAG: string = 'Index';
// 后台音频长时任务诊断日志：真机复现最小化无声时可直接 hilog -x -e BGAudio 抓取。
const LOG_DOMAIN: number = 0x2B00;
const BG_TAG: string = 'BGAudio';
const HOME_URL: string = 'about:blank';
// UA 已在 BrowserModels.ets 的 UA_PRESETS 中集中管理并开放到设置页。
// 历史坑（勿回退到写死具体版本）：曾经把桌面 UA 写死成 Chrome/131，网易 CDN
// （static.ws.126.net）恰好只拒绝该版本，整页 CSS/JS/图片 403 → 裸文本列表。
// 实测 114/120/126/130/133/136/140 均 200，唯独 131 被拦。写死任何单一版本
// 都可能被某站点黑名单命中，故改为可切换预设 + 自定义，默认 Chrome/140。

interface CefExtItem {
  id: string;
  name: string;
  version: string;
  enabled: boolean;
}

interface PendingExtInstall {
  id: string;
  name: string;
  version: string;
  permissions: string[];
  hostPermissions: string[];
  token: string;
  detail: string;
}

/** 书签栏文件夹下拉里的一行：保留原节点才能显示 favicon */
interface BookmarkBarRow {
  node: BookmarkNode;
  depth: number;
}

/** 书签管理页左侧文件夹树的一行 */
interface BmFolderRow {
  node: BookmarkNode;
  depth: number;
  path: number[];   // 该文件夹的完整索引路径，点击后直接设为 bmFolderPath
}

interface SnapshotRecord {
  id?: string;
  name?: string;
  version?: string;
  enabled?: boolean | string;
  /** 观星内核在扩展需要确认权限时写这两个字段 */
  permissionConsentRequired?: boolean | string;
  permissionConsentToken?: string;
}

/** 地址栏联想项：kind 决定图标与副标题，value 是回车后要导航的内容。 */
interface SuggestionItem {
  kind: string;   // best / history / bookmark / search / builtin
  title: string;
  detail: string;
  value: string;
  /** Chrome 式内联补全：原始输入长度（用于 setTextSelection 与搜索行文案） */
  typed: string;
  /** 输入框内补全后显示的文本 */
  display: string;
  /** 命中字符数：行内加粗用 */
  matched: number;
  /** 内联补全的起始下标，-1 表示不高亮后缀 */
  inlineFrom: number;
}

/** 一次联想的产出：候选列表 + Chrome 式内联补全文本。 */
interface OmniboxCandidates {
  items: SuggestionItem[];
  inlineText: string;
  inlineFrom: number;
}

/** 历史打分中间结构（ArkTS 不允许无类型对象字面量） */
interface ScoredHistory {
  entry: HistoryEntry;
  score: number;
}

/** 地址栏候选合并态：同一 URL 的书签与历史信号合并后再打分 */
interface MergedOmniboxEntry {
  entry: HistoryEntry;
  bookmarked: boolean;
}

/** 开发者工具：一条网页控制台日志 */
interface DevConsoleLog {
  time: string;
  level: string;   // debug / info / log / warn / error
  message: string;
  source: string;
  line: number;
  tabId: number;
}

/** PC 分栏式设置页的左侧分类元数据 */
interface SettingsSection {
  id: string;
  name: string;
  icon: string;
  sub: string;
  keys: string;
}

/** 任务管理器中的一行：一个标签对应一行，内存为网页自报的 JS 堆估算值（KB）。 */
interface TaskMgrRow {
  id: number;
  title: string;
  detail: string;
  type: string;
  status: string;
  memoryKb: number;
  active: boolean;
  muted: boolean;
  frozen: boolean;
  loading: boolean;
}

/** 注入填充脚本用的精简凭据对（ArkTS 不允许内联对象字面量类型） */
interface CredentialPair {
  u: string;
  p: string;
}

/** v2.58 历史记录页：按日期分组后的一组（label 如「今天」「昨天」「12 月 18 日」） */
interface HistoryGroup {
  label: string;
  items: HistoryEntry[];
}

/** v2.58 历史记录右键菜单的操作目标：url+timestamp 才能唯一确定一条 */
interface HistoryCtxTarget {
  url: string;
  timestamp: number;
}

/** 脚本自动更新候选（远端版本高于本地版本） */
interface ScriptUpdateCandidate {
  current: UserScript;
  code: string;
  header: ScriptHeader;
  version: string;
}

/** 站点内容设置定义（对齐 Chromium content_settings_registry.cc 的默认值与可选档位） */
interface SiteContentDef {
  key: string;
  label: string;
  sub: string;
  def: string;    // allow / ask / block
  three: boolean; // true = 允许/询问/屏蔽；false = 允许/屏蔽
  keys: string;
}

const SITE_CONTENT_DEFS: SiteContentDef[] = [
  { key: 'geolocation', label: '位置信息', sub: '允许网站获取设备位置', def: 'ask', three: true,
    keys: '位置 定位 地理 站点设置' },
  { key: 'camera', label: '摄像头', sub: '允许网站使用摄像头', def: 'ask', three: true,
    keys: '摄像头 相机 站点设置' },
  { key: 'microphone', label: '麦克风', sub: '允许网站使用麦克风', def: 'ask', three: true,
    keys: '麦克风 录音 站点设置' },
  { key: 'sensors', label: '移动传感器', sub: '允许网站读取加速度计等传感器', def: 'ask', three: true,
    keys: '传感器 移动 站点设置' },
  { key: 'midi', label: 'MIDI 设备控制', sub: '允许网站访问 MIDI 设备', def: 'ask', three: true,
    keys: 'MIDI 设备 站点设置' },
  { key: 'notifications', label: '通知', sub: '允许网站发送系统通知', def: 'ask', three: true,
    keys: '通知 站点设置' },
  { key: 'javascript', label: 'JavaScript', sub: '允许网站运行脚本；屏蔽后页面交互可能受限', def: 'allow', three: false,
    keys: 'JavaScript 脚本 站点设置' },
  { key: 'images', label: '图片', sub: '允许网站加载图片', def: 'allow', three: false,
    keys: '图片 站点设置' },
  { key: 'popups', label: '弹出式窗口和重定向', sub: '允许网站自动打开新窗口或跳转', def: 'block', three: false,
    keys: '弹窗 弹出窗口 重定向 站点设置' },
  { key: 'sound', label: '声音', sub: '自动播放有声内容的策略', def: 'allow', three: false,
    keys: '声音 自动播放 站点设置' },
  { key: 'autoDownload', label: '自动下载项', sub: '网站短时间内连续触发多个下载时的策略', def: 'ask', three: true,
    keys: '自动下载 多个文件 站点设置' },
  { key: 'insecureContent', label: '不安全内容', sub: 'HTTPS 页面中的 HTTP 子资源；默认屏蔽', def: 'block', three: false,
    keys: '不安全内容 混合内容 HTTP 站点设置' },
  { key: 'clipboard', label: '剪贴板', sub: '网站读取或写入剪贴板时的策略', def: 'ask', three: true,
    keys: '剪贴板 站点设置' },
  { key: 'translate', label: '自动翻译提示', sub: '检测到外文网页时提示翻译；屏蔽则永不翻译该站点', def: 'allow', three: false,
    keys: '翻译 自动翻译 站点设置' }
];

/** 站点设置行 Builder 参数（ArkTS 严格对象字面量要求显式接口） */
interface SiteSettingRowParams {
  def: SiteContentDef;
  origin: string;
}

function siteContentDef(key: string): SiteContentDef | undefined {
  return SITE_CONTENT_DEFS.find((d: SiteContentDef) => d.key === key);
}

const SETTINGS_SECTIONS: SettingsSection[] = [
  { id: 'general', name: '常规', icon: Ico.home, sub: '启动行为、主页按钮和常用入口。',
    keys: '常规 启动 新标签页 恢复上次 指定网址 主页 起始页 收藏夹栏 总是显示 仅新标签页 从不 浏览器标识 UA 自定义' },
  { id: 'search', name: '搜索引擎', icon: Ico.search, sub: '地址栏输入关键词时使用哪个搜索引擎。',
    keys: '搜索引擎 默认引擎 必应 百度 谷歌 搜狗 360 DuckDuckGo 地址栏 搜索建议' },
  { id: 'privacy', name: '隐私安全与密码管理', icon: Ico.shield, sub: '隐私保护、站点权限、密码管理器与凭据填充。',
    keys: '隐私 安全 密码 自动填充 密码管理器 系统 导入 保存 拦截追踪器 DNT 请勿追踪 无痕 广告拦截 规则 保存规则 Cookie 清除 站点权限 传感器 摄像头 麦克风 只询问一次' },
  { id: 'sites', name: '站点设置', icon: Ico.globe, sub: '按 Chrome 三档（允许/询问/屏蔽）管理每个网站的位置、摄像头、通知与自动下载等权限。',
    keys: '站点设置 网站 权限 允许 询问 屏蔽 JavaScript 脚本 图片 弹窗 通知 声音 自动下载 定位 摄像头 麦克风 Cookie 按站点' },
  { id: 'appearance', name: '外观与显示', icon: Ico.wallpaper, sub: '网页显示、字体大小、图片与强制暗色。',
    keys: '外观 显示 JavaScript 加载图片 暗色 网页文字大小 缩放 字体' },
  { id: 'tabs', name: '标签页', icon: Ico.tabList, sub: '标签栏布局、标签搜索与标签行为。',
    keys: '标签 标签页 标签栏 标签搜索 垂直标签页 关闭标签 双击 右键 滚轮 悬停 预览 最近使用' },
  { id: 'opening', name: '书签与打开行为', icon: Ico.bookmark, sub: '书签、地址栏、链接与弹窗的打开方式。',
    keys: '书签 打开行为 新标签 当前标签 弹出窗口 大量书签 提示 阈值 地址栏 主页 链接' },
  { id: 'translation', name: '翻译与下载', icon: Ico.globe, sub: '翻译服务、离线语言包与下载内容管理。',
    keys: '翻译 服务 Edge GLM MyMemory 离线翻译 语言包 英译中 自动翻译 提示 英文网页 语言 下载 下载管理 上传 沙箱 副本 清理' },
  { id: 'data', name: '数据与脚本', icon: Ico.swap, sub: '书签与密码导入导出、脚本管理及本地数据清理。',
    keys: '导入 导出 HTML CSV 书签 密码 清除 历史 Cookie 文件夹 层级 导出文件 脚本 扩展 注入 chrome 兼容层 CRX 内核 脚本管理' },
  { id: 'about', name: '关于浏览器', icon: Ico.info, sub: '版本、内核、更新日志与能力边界说明。',
    keys: '关于 版本 内核 ArkWeb Chromium 说明 更新日志 新增 改进' }
];

/** B站在移动/桌面域名间反复横跳：把移动主机统一替换成桌面主机，避免循环重定向。 */
function normalizeMobileUrl(url: string): string {
  if (url.length === 0) { return url; }
  const lower: string = url.toLowerCase();
  // 只匹配协议后的主机名部分，避免误伤路径里的同名字符串
  const mIdx: number = lower.indexOf('://m.bilibili.com');
  if (mIdx >= 0 && mIdx < 12) {
    return url.substring(0, mIdx + 3) + 'www.bilibili.com' + url.substring(mIdx + 17);
  }
  return url;
}

// Chromium blink::kPresetBrowserZoomFactors（百分比），与 Chrome 缩放气泡档位一致。
const CHROME_ZOOM_PRESETS: number[] = [25, 33, 50, 67, 75, 80, 90, 100, 110, 125, 150, 175, 200, 250, 300, 400, 500];

/** 自定义工具栏按钮目录：分组与项对齐 Chromium customize_chrome/customize_toolbar */
interface ToolbarButtonDef {
  id: string;
  label: string;
  icon: string;
  group: string;
}

/** 打印预览分段选项：单参数对象字面量按引用传递，保证 @State 变更即时刷新 */
interface PrintChoiceParams {
  label: string;
  options: string[];
  current: string;
  onPick: (v: string) => void;
}

/** 纸张尺寸（英寸，对齐 Chromium printing::PrintSettings 预设表） */
interface PrintPaperDef {
  name: string;
  w: number;
  h: number;
}

const PRINT_PAPERS: PrintPaperDef[] = [
  { name: 'A4', w: 8.27, h: 11.69 },
  { name: 'Letter', w: 8.5, h: 11 },
  { name: 'Legal', w: 8.5, h: 14 },
  { name: 'Tabloid', w: 11, h: 17 },
  { name: 'Ledger', w: 17, h: 11 },
  { name: 'A3', w: 11.69, h: 16.54 },
  { name: 'A5', w: 5.83, h: 8.27 },
  { name: 'B4 (JIS)', w: 10.12, h: 14.33 },
  { name: 'B5 (JIS)', w: 7.17, h: 10.12 },
  { name: '信封 #10', w: 9.5, h: 4.125 },
  { name: '信封 DL', w: 8.66, h: 4.33 },
  { name: 'C5 信封', w: 6.38, h: 9 },
  { name: 'C6 信封', w: 4.49, h: 6.38 },
  { name: '信封 Monarch', w: 7.5, h: 3.875 },
  { name: 'C4 信封', w: 9.05, h: 12.8 },
  { name: '日本明信片', w: 3.94, h: 5.83 },
  { name: '自定义', w: 0, h: 0 }
];

/** 打印下拉选择器（Chrome 风格字段 + 可滚动选项列表） */
interface PrintSelectParams {
  label: string;
  value: string;
  expanded: boolean;
  options: string[];
  onToggle: () => void;
  onPick: (v: string) => void;
}

const TOOLBAR_BUTTON_GROUPS: string[] = ['工具栏', '您的追光', '工具和动作'];
const TOOLBAR_BUTTON_DEFS: ToolbarButtonDef[] = [
  { id: 'forward', label: '前进', icon: Ico.forward, group: '工具栏' },
  { id: 'home', label: '首页', icon: Ico.home, group: '工具栏' },
  { id: 'split', label: '在拆分视图中打开', icon: Ico.split, group: '工具栏' },
  { id: 'restore', label: '恢复（重新打开已关闭标签）', icon: Ico.restore, group: '工具栏' },
  { id: 'bookmarksMenu', label: '书签菜单', icon: Ico.bookmark, group: '工具栏' },
  { id: 'incognito', label: '打开新的无痕式窗口', icon: Ico.mIncognito, group: '工具栏' },
  { id: 'passwordManager', label: '密码管理器', icon: Ico.mKey, group: '您的追光' },
  { id: 'bookmarkPanel', label: '书签面板', icon: Ico.starOn, group: '您的追光' },
  { id: 'downloads', label: '下载内容', icon: Ico.download, group: '您的追光' },
  { id: 'history', label: '历史记录', icon: Ico.history, group: '您的追光' },
  { id: 'settings', label: '设置', icon: Ico.settings, group: '您的追光' },
  { id: 'clearData', label: '清除浏览数据', icon: Ico.mClear, group: '您的追光' },
  { id: 'folder', label: '打开本地文档', icon: Ico.folder, group: '工具和动作' },
  { id: 'find', label: '在网页内查找', icon: Ico.search, group: '工具和动作' },
  { id: 'translate', label: '翻译', icon: Ico.globe, group: '工具和动作' },
  { id: 'qr', label: '为此页面创建二维码', icon: Ico.grid, group: '工具和动作' },
  { id: 'reader', label: '阅读模式', icon: Ico.mReader, group: '工具和动作' },
  { id: 'print', label: '打印', icon: Ico.print, group: '工具和动作' },
  { id: 'devtools', label: '开发者工具', icon: Ico.code, group: '工具和动作' },
  { id: 'source', label: '查看网页源代码', icon: Ico.mCode, group: '工具和动作' },
  { id: 'mute', label: '静音此标签', icon: Ico.mute, group: '工具和动作' },
  { id: 'scriptManager', label: '脚本管理器', icon: Ico.script, group: '工具和动作' },
  { id: 'mediaSniffer', label: '资源嗅探', icon: Ico.wallpaper, group: '工具和动作' },
];

@Entry
@Component
struct Index {
  @State tabs: TabItem[] = [];
  // 已关闭标签的 Web 保留池：ArkWeb 在 ForEach 中析构 Web 组件会偶发
  // 让整个应用进程崩溃。关闭时只移到隐藏池，不立即销毁组件树里的 Web。
  @State retiredTabs: TabItem[] = [];
  // Ctrl+Shift+T 恢复误关标签用的轻量快照（与 retiredTabs 的 Web 保留池不同）
  @State recentlyClosed: ClosedTab[] = [];
  // 站点权限记忆：key = origin + '|' + 资源类型，value = 是否允许（旧版持久化兼容）
  private sitePermissions: Map<string, boolean> = new Map<string, boolean>();
  // 站点内容设置（对齐 Chromium ContentSetting 三档）：key = origin + '|' + 设置项，value = allow/ask/block
  private siteContentSettings: Map<string, string> = new Map<string, string>();
  @State sitePermissionCount: number = 0;
  // 地址栏左侧「站点信息」快速管理气泡（对齐 Chromium PageInfo）
  @State siteInfoBubbleVisible: boolean = false;
  @State siteInfoCookieVisible: boolean = false;
  @State siteDataManageVisible: boolean = false;
  @State siteDataOrigins: string[] = [];
  // Chrome 式「删除浏览数据」对话框状态
  @State clearDataDialogVisible: boolean = false;
  @State clearRangeIndex: number = 1;
  @State clearHistoryChecked: boolean = true;
  @State clearCookiesChecked: boolean = true;
  @State clearCacheChecked: boolean = true;
  @State clearDownloadsChecked: boolean = false;
  @State clearPasswordsChecked: boolean = false;
  @State clearFormDataChecked: boolean = false;
  @State clearSiteSettingsChecked: boolean = false;
  @State clearDataMoreExpanded: boolean = false;
  // 最近访问的网页 URL（打开设置等功能页时站点设置以此为当前站点）
  @State lastWebUrl: string = '';
  // 自动下载拦截：同一来源短时多次下载按 Chromium DownloadRequestLimiter 询问
  private autoDownloadOrigins: Map<string, number> = new Map<string, number>();
  @State autoDownloadPromptUrl: string = '';
  // 非密码表单数据记忆（Edge 式表单自动填充，如「暗号」/邀请码/令牌）
  @State formSuggestions: FormSuggestion[] = [];
  @State formSuggestionVisible: boolean = false;
  private neverSavePasswordOrigins: Set<string> = new Set<string>();
  // 按域名记住的网页缩放百分比（Ctrl+/- 调整后记忆，切回该站点自动恢复）
  private zoomByHost: Map<string, number> = new Map<string, number>();
  @State activeTabId: number = -1;
  @State addressInput: string = '';
  @State progress: number = 100;
  @State loading: boolean = false;
  @State canGoBack: boolean = false;
  @State canGoForward: boolean = false;
  @State settings: BrowserSettings = {
    searchEngine: 'https://www.bing.com/search?q={q}',
    omniboxSearchEngine: 'https://www.bing.com/search?q={q}',
    homeSearchEngine: 'https://www.bing.com/search?q={q}',
    colorSchemeMode: 'light',
    blockTrackers: true,
    safeBrowsingWarning: true,
    doNotTrack: true,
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
    toolbarConfigVersion: 1,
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
    themeColor: '#C2E7FF',
    thirdPartyCookiesBlocked: true,
    alwaysShowFullUrls: false
  };
  @State themeHexInput: string = '#C2E7FF';
  /** 系统深浅色（外观模式选「设备」时跟随系统，对齐 Chromium ColorSchemeMode.kSystem） */
  @State systemColorModeDark: boolean = false;
  /** Chromium 外观模式：浅色 / 深色 / 设备（kLight / kDark / kSystem） */
  private isDarkAppearance(): boolean {
    return this.settings.colorSchemeMode === 'dark' ||
      (this.settings.colorSchemeMode === 'system' && this.systemColorModeDark);
  }
  /** 浏览器外壳动态色板（随浅色/深色/设备模式切换） */
  private chromeUi(): ChromePalette {
    return chromePalette(this.isDarkAppearance());
  }
  /** 内部页面动态色板（设置/书签/历史/下载/密码/脚本等，对齐 Chrome 深色设置页） */
  private innerUi(): InnerPalette {
    return innerPalette(this.isDarkAppearance());
  }
  /** Chromium 外观模式映射到 ArkWeb 的 prefers-color-scheme（对齐 WebDarkMode） */
  private webDarkMode(): WebDarkMode {
    if (this.settings.darkMode || this.settings.colorSchemeMode === 'dark') { return WebDarkMode.On; }
    if (this.settings.colorSchemeMode === 'system') { return WebDarkMode.Auto; }
    return WebDarkMode.Off;
  }
  /** Chromium 主题色角色表：标题栏/非活动标签用 frame，活动标签与工具栏共用 toolbar。 */
  private uiTheme(): BrowserTheme {
    return resolveBrowserTheme(this.settings.themeColor, this.incognitoWindow, this.isDarkAppearance());
  }
  @State customToolbarOpen: boolean = false;
  /** 常规 → 浏览器标识（UA）：折叠防误触，点击「自定义 ›」展开 */
  @State uaOpen: boolean = false;
  /** 数据与脚本 → 脚本管理：折叠防误触，参照自定义工具栏展开 */
  @State scriptManagerOpen: boolean = false;
  /** 内置脚本库「添加」与脚本区展开/收起悬停渲染（胶囊蓝底白字） */
  @State scriptAddHover: string = '';
  /** 设置页折叠卡片的「自定义 › / 管理 › / 收起」悬停渲染 */
  @State settingsFoldHover: string = '';
  /** 地址栏 / 起始页搜索引擎切换胶囊的悬停态 */
  @State engineChipHover: string = '';
  /** 自定义工具栏 ↑↓ 悬停态：'id|u' / 'id|d'，仅用于圆形胶囊高亮渲染 */
  @State tbMoveHover: string = '';
  /** Chrome 风格打印预览面板状态：纸张/边距/缩放/页眉页脚/页码范围全部落实到 createPdf */
  @State printOpen: boolean = false;
  @State printBusy: boolean = false;
  @State printPaper: string = 'A4';
  @State printCustomW: number = 210;    // 自定义纸张宽（mm）
  @State printCustomH: number = 297;    // 自定义纸张高（mm）
  @State printLayout: string = 'portrait';
  @State printColor: string = 'color';
  @State printMargin: string = 'default';
  @State printMarginTop: number = 10;
  @State printMarginBottom: number = 10;
  @State printMarginLeft: number = 10;
  @State printMarginRight: number = 10;
  @State printScaleMode: string = 'default'; // default / fit / custom
  @State printScale: number = 100;
  @State printFitScale: number = 100;
  @State printBackground: boolean = true;
  @State printHeaderFooter: boolean = true;
  @State printPageMode: string = 'all';      // all / custom
  @State printPageRange: string = '1';
  @State printDestination: string = 'pdf';   // pdf / system
  @State printDropdown: string = '';
  @State printPageHint: string = '全部页面';
  /** 打印预览顶栏「全部页面 / ×」与下拉选项的悬停态，用于圆形/行底色渲染 */
  @State printHeaderHover: string = '';
  @State printOptionHover: string = '';
  /** 打印预览真实网页快照：webPageSnapshot（网页）/ componentSnapshot（起始页与功能页） */
  @State printPreviewMap: image.PixelMap | undefined = undefined;
  private printSnapSeq: number = 0;
  private printPreviewTimer: number = -1;
  /** 上一次已下发的 UA，用于判断设置变更是否需要重新导航已打开网页 */
  private lastAppliedUa: string = '__init__';
  @State tabSearchOpen: boolean = false;
  @State tabSearchQuery: string = '';
  private tabLastClickId: number = -1;
  private tabLastClickAt: number = 0;
  private tabScrollLastX: number = 0;
  private tabWheelAt: number = 0;
  private tabWheelLastTs: number = 0;
  /** 当前轴手势（BEGIN → UPDATE* → END）的累计值与状态，按「一格 = 一个滚轮步」计数 */
  private tabWheelGestureActive: boolean = false;
  private tabWheelGestureSum: number = 0;
  private tabWheelGestureAt: number = 0;
  private tabWheelGestureEvents: number = 0;
  private tabWheelGestureSwitched: number = 0;
  /** 自适应单格轴值：由真实一次滚轮的轴值学习，兼容不同鼠标驱动与系统步长设置 */
  private tabWheelNotchUnit: number = 0;
  // 工具栏/菜单/地址栏放大镜共用的实时缩放百分比（对齐 Chrome ZoomController::GetZoomPercent）。
  // ArkWeb API23 无 HostZoomMap 读取接口，Ctrl+滚轮原生缩放由页面侧 window.visualViewport.scale
  // 动态轮询读取（与下载进度动态读取同理），保证任何缩放来源都能反映真实比例并一键还原。
  @State zoomPercent: number = 100;
  @State zoomBubbleVisible: boolean = false;
  private zoomWatchTimer: number = -1;
  private zoomReading: boolean = false;
  /** Ctrl+滚轮缩放节流（90ms，避免一次手势连跳数档） */
  private ctrlWheelZoomAt: number = 0;
  /** Chrome ZoomBubbleView：缩放气泡 2.2 秒后自动收起 */
  private zoomBubbleTimer: number = -1;
  /** 非主动缩放的大幅跳变二次确认，过滤页面切换瞬间的异常倍率（如先闪 500%） */
  private zoomCandidatePct: number = -1;
  private zoomCandidateAt: number = 0;
  /** 自定义主菜单行悬停态，保证缩放 −/+ 可连续点击而不关闭菜单 */
  @State toolsMenuHover: string = '';
  /** 下载管理页操作按钮的悬停态键（记录时间戳 + 动作名） */
  @State dlBtnHover: string = '';
  @State dlActHover: string = '';
  private pendingZoomPct: number = -1;
  // 地址栏两次点击语义：首次聚焦全选网址，已聚焦再点按落点定位光标。
  private omniFocusAt: number = 0;
  private omniSelectAllPending: boolean = false;
  private omniForceSelectAll: boolean = false;
  private omniClickSeen: boolean = false;
  // 标签悬停预览卡片：延迟 350ms 出现，避免鼠标划过时闪烁。
  @State hoverPreviewTabId: number = -1;
  @State hoverPreviewReady: boolean = false;
  private hoverPreviewTimer: number = -1;
  // v2.44：卡片锚到「当前悬停标签」的真实屏幕 x/y（onAreaChange 采 globalPosition），
  // 不再写死 x:14（那是第一个标签的位置，指向任何标签都落在第一个下面）。
  private tabAreaRects: Map<number, number[]> = new Map<number, number[]>(); // [x, y, w, h] 屏幕坐标
  @State previewCardX: number = 14;
  @State previewCardY: number = 47;
  // Chromium TabRendererData.thumbnail 等价：每个标签最近一帧真实缩略图缓存。
  // 对齐 ThumbnailTabHelper：在 onPageEnd、切走标签前、功能页可见时抓取并缓存，
  // 悬停卡片直接读缓存，不再等 hover 时才抓图造成「正在生成页面预览…」延迟。
  private tabThumbnails: Map<number, image.PixelMap> = new Map<number, image.PixelMap>();
  private tabThumbSeq: Map<number, number> = new Map<number, number>();
  @State previewPixelMap: image.PixelMap | undefined = undefined;
  private previewSnapshotId: number = 0;
  private tabMiddleCloseAt: number = 0;
  // 拆分视图（v2.60 Chrome 语义）：拆分是「两个已有标签」的关系，不新建 Web。
  // splitPartnerId 指向当前标签的配对标签；切换标签时按各标签自己的 splitWithId 恢复，
  // 第三个标签默认单窗格，除非它和第四个标签做过拆分。
  @State splitActive: boolean = false;
  @State splitPartnerId: number = -1;                    // 配对标签 id（-1=未配对/正在选页）
  @State splitTitle: string = '';
  // v2.59 Chrome 式拆分：焦点侧决定地址栏/导航/右键菜单作用于哪一窗格；
  // 上下布局、反转视图、打开链接默认落右侧、同步滚动均对齐图五菜单。
  @State splitFocus: string = 'right';                   // 'left' | 'right'
  @State splitVertical: boolean = false;                 // false=左右分栏，true=上下分栏
  @State splitReversed: boolean = false;                 // true=拆分窗格在上方/左侧
  @State splitOpenLinksInRight: boolean = true;          // 图五「在右侧标签中打开链接」勾选态
  @State splitSyncScroll: boolean = false;               // 图五「同步滚动」
  @State splitPickerVisible: boolean = false;            // 点拆分按钮后右侧的「选择已打开网页」面板
  @State splitMiniTitle: string = '';                    // 选择器里 hover 的标题
  @State tabCloseHoverId: number = -1;                   // 标签关闭按钮 hover（v2.59）
  @State tabHoverId: number = -1;                        // 标签整体 hover（Chromium 40% 混合）

  // 无痕窗口标记：由各自窗口的 LocalStorage 传入，实例间互不污染。
  // 用 @LocalStorageProp 只读即可，不写回，避免设置页的全局无痕偏好被串改。
  @LocalStorageProp('khIncognito') incognitoWindow: boolean = false;
  // 外部 Want（文件管理器打开 PDF/HTML、外部应用传入链接）经 EntryAbility.onNewWant 写入，
  // 运行时复用已有窗口时不会重新执行 aboutToAppear，用 @StorageProp + @Watch 实时接住并开新标签页。
  @StorageProp('wantUrl') @Watch('onWantUrlChanged') wantUrlSignal: string = '';
  // 面板状态：none / bookmarks / history / settings / find
  @State panel: string = 'none';
  @State bookmarks: Bookmark[] = [];
  @State bookmarkTree: BookmarkNode[] = [];   // 树形书签（保留文件夹层级）
  // 书签树版本号：深层节点属性原地修改 ArkUI 观测不到，写入后必须 ++ 并整体替换数组，
  // 才能强制书签栏/管理器 ForEach 重建，做到编辑即时生效（否则要重启才显示）。
  @State bmRevision: number = 0;
  @State barPopIndex: number = -1;            // 书签栏当前展开的文件夹序号
  @State bmFolderPath: number[] = [];         // 当前打开的书签文件夹：各层在 children 中的下标
  @State bmNewFolderName: string = '';
  @State bmEditId: string = '';
  @State bmEditName: string = '';
  @State bmEditUrl: string = '';
  @State bmShowEditor: boolean = false;
  @State bmShowMovePicker: boolean = false;  // 「移动到文件夹」选择框
  @State bmMoveNodeId: string = '';          // 待移动节点 id
  @State bmDragId: string = '';              // 拖拽中的节点 id
  @State bmDropTargetId: string = '';        // 拖拽悬停目标 id（文件夹=移入，链接=排到其前）
  @State bmMoveHover: string = '';           // 管理器 ↑↓ 按钮悬停态（对齐自定义工具栏）
  @State bmRowHoverId: string = '';          // 管理器条目悬停底色
  @State bmStarLongPressed: boolean = false; // 星标长按已打开书签管理器，忽略随后的 onClick
  @State bmSelectMode: boolean = false;      // 书签管理器批量选择模式
  @State bmSelectedIds: string[] = [];       // 批量选中的节点 id
  @State bmShowSavePicker: boolean = false;  // 收藏时选择保存位置
  // 书签管理器右键剪切/复制/粘贴（图二 Chrome 菜单）
  @State bmClipboardNodeId: string = '';
  @State bmClipboardIsCut: boolean = false;
  private bmClipboardSeq: number = 0;
  // 管理器文件夹双击展开：用时间戳识别双击，不依赖 ArkUI 未公开的 onDoubleClick。
  private bmFolderLastClickId: string = '';
  private bmFolderLastClickTime: number = 0;
  @State bmSaveTargetId: string = '__root__';
  @State bmPendingTitle: string = '';
  @State bmPendingUrl: string = '';
  @State bmPendingFavicon: string = '';
  // 通用「新建文件夹」弹窗：书签栏空白处右键 / 收藏弹窗内新建都复用它。
  @State bmShowFolderCreatePicker: boolean = false;
  @State bmFolderCreateTargetId: string = '__root__';
  @State bmFolderCreateName: string = '';
  @State bmFolderCreateForSave: boolean = false;
  // 最大化窗口下的标签拖拽排序（还原态仍归窗口拖动，不启用标签拖拽）
  @State tabDragId: number = -1;
  @State tabDropIndex: number = -1;
  @State tabDropMarker: number = -1;       // Chrome 四分区：指示线贴在哪个标签
  @State tabDropMarkerAfter: boolean = false; // 指示线在该标签之后
  @State bmBarDropTargetId: string = '';     // 书签栏拖拽高亮
  @State bmBarInsertIndex: number = -1;      // 书签栏插入位置（-1 无），渲染蓝色定位线（含"全部书签"占位：0=最前，1..n=各书签前，n+1=末尾）
  // 垂直列表（书签栏文件夹下拉 / 书签管理器）插入线：记"目标行 id + 前/后"，不受展平下标变化影响
  @State bmPopupDropRowId: string = '';      // 下拉内插入目标行 id（''=无）
  @State bmPopupDropAfter: boolean = false;  // true=插到目标行之后
  @State bmMgrDropRowId: string = '';        // 管理器列表插入目标行 id（''=无）
  @State bmMgrDropAfter: boolean = false;    // true=插到目标行之后
  @State bmHoverExpandId: string = '';       // 拖拽悬停超过 1s 的文件夹，自动展开
  private bmHoverTimer: number = -1;
  @State bmCtxNodeId: string = '';           // 右键菜单作用的书签节点 id
  @State bmCtxMenuVisible: boolean = false;  // 书签栏右键菜单
  @State bmCtxMenuX: number = 0;
  @State bmCtxMenuY: number = 0;
  @State historyList: HistoryEntry[] = [];
  // v2.58 历史记录页：搜索过滤、按日期/按网站分组、多选删除、右键菜单目标
  @State historyQuery: string = '';
  @State historyGroupMode: string = 'date';   // date / site
  @State historySelectedUrls: string[] = [];   // 勾选待删除的 url（历史按 url 去重，url 即唯一键）
  @State historySelecting: boolean = false;    // 是否处于多选模式
  @State historyHoverKey: string = '';         // 悬停的「× 删除 / ⋯ 菜单」按钮标识，用于圆形底色渲染
  @State historyCtxTarget: HistoryCtxTarget = { url: '', timestamp: 0 };
  // 起始页快捷方式（可编辑）
  @State quickSites: QuickSite[] = [];
  @State qsEditIndex: number = -1;   // -1 新增，>=0 编辑
  @State qsEditName: string = '';
  @State qsEditUrl: string = '';
  @State qsShowEditor: boolean = false;
  @State qsHoverIndex: number = -1;
  @State qsMenuIndex: number = -1;   // 快捷方式菜单的操作目标，hover 移出后仍保留

  // PC 分栏式设置页
  @State settingsSection: string = 'general';
  @State settingSearch: string = '';

  // 窗口控制按钮（与标签栏同一行，右侧固定）
  @State isWindowMaximized: boolean = false;
  @State windowBtnHover: string = '';
  @State tabBarWidth: number = 1280;
  @State tabScrollX: number = 0;
  private tabScroller: Scroller = new Scroller();

  // 省内存模式：记录每个标签最后处于活动态的时间；定时器把超时未活动的标签标记为冻结，
  // 切回该标签时重新 loadUrl 加载（ArkWeb 无法在不销毁组件的前提下真正挂起渲染进程）。
  private tabLastActive: Map<number, number> = new Map<number, number>();
  private frozenTabIds: Set<number> = new Set<number>();
  private memSaverTimer: number = -1;

  // v2.46 精准保活：只让「当前标签」+「真正在播放媒体的后台标签」保持 Visible，
  // 其余后台标签回 Hidden（避免全部 Visible 的多路渲染/解码抢占导致操作卡顿）。
  // 播放状态由 ArkWeb 内核 getMediaPlaybackState() 直接报，不依赖 JS 注入。
  @State mediaPlayingIds: number[] = [];
  private mediaWatchTimer: number = -1;
  private mediaWatchFast: boolean = false;
  // v2.72.3：AUDIO_PLAYBACK 长时任务只在「窗口不可见 + 有媒体在播」时申请。
  // 前台播放不申请（避免前台弹「正在运行音视频播放任务」通知）；最小化才申请保活。
  // 2in1/PC 最小化窗口不触发 Ability.onBackground，改由 windowStatusChange 驱动。
  private bgAudioTaskActive: boolean = false;
  private bgAudioTaskApplying: boolean = false;
  // 窗口是否处于最小化：最小化期间冻结媒体轮询，防止读不到 PLAYING 误撤保活。
  private windowMinimized: boolean = false;

  // 任务管理器：按内存占用排序，每 3 秒刷新一次网页自报的 JS 堆大小。
  @State taskMgrRows: TaskMgrRow[] = [];
  @State taskMgrSort: string = 'memory';
  @State taskMgrBusy: boolean = false;
  private taskMgrTimer: number = -1;

  private mainWindow: window.Window | undefined = undefined;
  private lastWindowStatus: window.WindowStatusType = window.WindowStatusType.UNDEFINED;

  // 还原态窗口拖动（逆向观星 v1.5.5 同款）：Down 只标记是否点在标题栏空白处，
  // Move 时才调 startMoving()，由窗口管理器接管跟手拖动。
  // 前提：窗口以自由窗口(FLOATING)启动——module.json5 已声明 supportWindowMode 含 floating。
  private stripDragging: boolean = false;
  // startMoving 失败只提示一次，避免拖动过程中反复弹 Toast。
  private dragErrorShown: boolean = false;

  // 网页真实全屏：官方机制是「视频只铺满 Web 组件区域」，沉浸式全屏必须由应用
  // 隐藏标签栏/地址栏/书签栏，让 Web 铺满整个窗口；同时保留 ArkWeb 的退出句柄给 Esc。
  private fullscreenExitHandler: FullScreenExitHandler | undefined = undefined;
  @State webFullScreenActive: boolean = false;
  // 记录进入网页全屏前的真实窗口模式：MAXIMIZE 与 FULL_SCREEN 在 PC 上外观不同，
  // 不能只靠自绘按钮的 isWindowMaximized 布尔值，否则用户点系统最大化键后会判断错。
  private preFullscreenStatus: window.WindowStatusType = window.WindowStatusType.FLOATING;

  // 页面侧快捷键/全屏兜底与标签加载状态
  private webKeyProxy: WebKeyProxy = new WebKeyProxy();
  private webFullscreenProxy: WebFullscreenProxy = new WebFullscreenProxy();
  private loadedTabIds: number[] = [];
  /** v2.71：已由 onControllerAttached 完成首次导航的标签。
   *  Web 的 src 必须留空，否则页面脚本会在 setCustomUserAgent 生效前就读到引擎默认 UA，
   *  靠 UA 判断 PC/移动版的站点（如校园网门户）会加载 mobile.js，出现登录按钮缺失。
   *  该数组保证 attached 回调重复触发时不会重复 loadUrl。 */
  private attachedNavTabs: number[] = [];
  /** v2.67.1：本次应用进程生命周期内是否已做过首屏自愈重载。
   *  x86 ArkWeb 首次冷启动时渲染进程/surface 尚未就绪，首个网页虽已完成 DOM 加载
   *  （onPageEnd 触发）却合成不出画面（黑屏），且该会话后续导航同样黑屏；关闭应用
   *  重开后内核已热即恢复正常。用一个实例字段保证只自愈一次——Index 组件每次重建
   *  （进程重启）自动重置。 */
  private coldStartReloadDone: boolean = false;
  /** v2.40：标签页导航链上最近一次自动填充所用的凭据 origin。
   *  分步登录（cn.bing.com 填账号 → login.live.com 填密码）域名变化，
   *  第二步 queryByOrigin(login.live.com) 查不到 cn.bing.com 存的密码，用这个回退。 */
  private tabFillOrigin: Map<number, string> = new Map<number, string>();
  private pendingBatchUrls: string[] = [];
  private batchOpening: boolean = false;
  private batchTotal: number = 0;
  // 批量开标签用代次令牌隔离：新批次开始或批次结束后，旧定时器一律失效。
  private batchRunId: number = 0;
  private batchFallbackTimer: number = -1;
  // 同一 host 的 favicon 一次会话只落盘一次，避免每页回调都重复写文件。
  private faviconSavedHosts: Set<string> = new Set<string>();
  /** 已落盘 favicon 的最大像素尺寸：更大图标到达时允许覆盖，失败后也允许重试 */
  private faviconLastSize: Map<string, number> = new Map<string, number>();
  /** 打开页面时图标重探节流：同一 host 8 秒内不重复发请求，避免缩放/切标签时抢占资源 */
  private lastIconProbeAt: Map<string, number> = new Map<string, number>();
  // 每个标签的导航代次：onPageBegin 自增，用于丢弃跨站导航后旧页面迟到的 favicon 回调，
  // 避免把百度等上一站图标按新站 host 落盘（表现为 GitHub 快捷方式显示百度图标）。
  private tabNavSeq: Map<number, number> = new Map<number, number>();
  // 从书签导航时暂存「书签标题 + 书签图标」。hao123 书签指向 www.hao123.com，会被 302
  // 到推广页 pos.baidu.com，该页回传的 title/favicon 都是百度的，会把标签染成百度。
  // 在 onPageEnd（推广跳转稳定点）用书签元数据修正一次，然后清除，避免影响后续站内导航。
  /** 标签图标：优先本次回调落盘的真实图标，其次历史落盘文件，最后站点 favicon.ico。 */
  /** 内部功能页在标签栏/预览卡片中的功能图标（替代无意义的蓝点） */
  private featureGlyph(name: string): string {
    switch (name) {
      case 'settings': return Ico.settings;
      case 'passwords': return Ico.mKey;
      case 'bookmarks': return Ico.bookmark;
      case 'history': return Ico.history;
      case 'downloads': return Ico.download;
      case 'scripts': return Ico.script;
      case 'extensions': return Ico.mPuzzle;
      case 'tools': return Ico.mTools;
      case 'changelog': return Ico.info;
      case 'devtools': return Ico.code;
      default: return Ico.activeDot;
    }
  }

  private tabIconSrc(tab: TabItem): string {
    if (tab.home || tab.feature.length > 0) { return ''; }
    if (tab.favicon !== undefined && tab.favicon.length > 0) { return tab.favicon; }
    const host: string = urlHost(tab.url);
    if (host.length === 0 || !this.context) { return ''; }
    const saved: string = savedFaviconPath(this.context, host);
    return saved.length > 0 ? saved : faviconUrl(tab.url);
  }

  /**
   * 收到网页 favicon 后回填到对应标签。
   * 注意必须替换整个 TabItem 并重新赋值 tabs 数组，ArkUI 才能观测到图标变化；
   * 直接改对象属性在垂直标签折叠态下不会重绘，表现仍是「只有一个圆点」。
   */
  private async captureTabFavicon(tabId: number, pageUrl: string, pixel: image.PixelMap): Promise<void> {
    const host: string = urlHost(pageUrl);
    if (host.length === 0 || !this.context) { return; }
    // 先读真实像素尺寸：只有已落盘且尺寸不小于新图时才跳过重写，
    // 否则覆盖旧文件（含上次落盘失败后的重试、以及站点换用更大图标的情形）。
    let pxSize: number = 0;
    try {
      const meta: image.ImageInfo = await pixel.getImageInfo();
      pxSize = Math.min(meta.size.width, meta.size.height);
    } catch (_e) { /* 平台不支持时按小图标处理 */ }
    const oldSize: number = this.faviconLastSize.get(host) ?? 0;
    const existing: string = savedFaviconPath(this.context, host);
    let uri: string = '';
    let rewritten: boolean = false;
    if (this.faviconSavedHosts.has(host) && existing.length > 0 && oldSize >= pxSize) {
      uri = existing;
    } else {
      uri = await saveFaviconPixelMap(this.context, host, pixel);
      if (uri.length > 0) {
        this.faviconSavedHosts.add(host);
        this.faviconLastSize.set(host, pxSize);
        rewritten = true;
      }
    }
    if (uri.length === 0) { uri = savedFaviconPath(this.context, host); }
    if (uri.length === 0) { return; }
    // 仅在真正写入新文件或解除历史失败记录时递增 iconRevision，避免每次 favicon 回调都刷新整页图标
    const hadFailed: boolean = this.failedIconUrls.has(uri) || this.faviconFailedHosts.indexOf(host) >= 0;
    if (hadFailed) {
      this.failedIconUrls.delete(uri);
      this.faviconFailedHosts = this.faviconFailedHosts.filter((h: string) => h !== host);
    }
    if (rewritten || hadFailed) { this.iconRevision += 1; }
    hilog.info(0x2B00, 'SiteIcon', 'host=%{public}s pxSize=%{public}d saved=%{public}d',
      host, pxSize, uri.length > 0 ? 1 : 0);
    if (pxSize > 0) {
      this.rememberSiteIcon(host, { url: uri, size: pxSize, large: pxSize >= 96 });
    }
    // v2.49：await 落盘期间用户可能已把同一标签导航到别的站点。写入前必须复核
    // 当前标签的 host 仍等于回调 host，否则 A 站的图标会被异步写回 B 站标签，
    // 表现就是「先开 A 再点 B，图标还是 A 的」。
    const idx: number = this.tabs.findIndex((t: TabItem) => t.id === tabId);
    if (idx < 0) { return; }
    const old: TabItem = this.tabs[idx];
    if (urlHost(old.url) !== host) { return; }
    if (old.favicon === uri) { return; }
    const next: TabItem = {
      id: old.id, title: old.title, url: old.url, initUrl: old.initUrl,
      home: old.home, controller: old.controller, feature: old.feature,
      muted: old.muted, pinned: old.pinned, favicon: uri,
      errorInfo: old.errorInfo, referer: old.referer, splitWithId: old.splitWithId
    };
    const copy: TabItem[] = this.tabs.slice();
    copy[idx] = next;
    this.tabs = copy;
  }

  /**
   * v2.49：导航到新地址时清掉上一站的图标。
   * favicon 回调是异步的，若不清空，B 站还没回调前标签一直挂着 A 站图标；
   * 若 B 站没有 favicon 则永远挂着 A 的。整体替换 TabItem 才会重绘。
   */
  private clearTabFavicon(tabId: number, newUrl: string): void {
    const idx: number = this.tabs.findIndex((t: TabItem) => t.id === tabId);
    if (idx < 0) { return; }
    const old: TabItem = this.tabs[idx];
    const oldHost: string = urlHost(old.url);
    const newHost: string = urlHost(newUrl);
    if (oldHost === newHost) { return; }
    if (!old.favicon || old.favicon.length === 0) { return; }
    const next: TabItem = {
      id: old.id, title: old.title, url: old.url, initUrl: old.initUrl,
      home: old.home, controller: old.controller, feature: old.feature,
      muted: old.muted, pinned: old.pinned, favicon: '',
      errorInfo: old.errorInfo, referer: old.referer, splitWithId: old.splitWithId
    };
    const copy: TabItem[] = this.tabs.slice();
    copy[idx] = next;
    this.tabs = copy;
  }

  // 应用版本号：运行时从 bundleManager 读取，避免"关于"页硬编码后每次发版都漏同步。
  @State appVersion: string = '2.39.2';

  // 页内查找
  @State findText: string = '';
  @State findMatches: number = 0;
  @State findCurrent: number = 0;
  private findEngineReady: boolean = false;

  // 右上角 Chrome 式工具箱菜单
  @State toolsMenuVisible: boolean = false;
  @State toolsMoreExpanded: boolean = false;

  // 右上角翻译弹窗（Edge / GLM / MyMemory 三种真实接口，可切换实测）
  @State translateProviderIndex: number = 0;
  @State glmApiKey: string = '';
  @State translatePopupVisible: boolean = false;
  @State translateBusy: boolean = false;
  @State translateError: string = '';
  @State translateResult: string = '';
  @State translateFromIndex: number = 0;
  @State translateToIndex: number = 2;
  private readonly translateLangCodes: string[] = ['auto', 'en', 'zh-CN', 'ja', 'ko', 'fr', 'de', 'es', 'ru'];
  private readonly translateLangNames: string[] = [
    '自动检测', '英语', '中文（简体）', '日语', '韩语', '法语', '德语', '西班牙语', '俄语'
  ];
  // 地址栏联想（v2.75：按 Chromium Omnibox 规则重写）
  @State showSuggestions: boolean = false;
  @State suggestions: SuggestionItem[] = [];
  @State suggestIndex: number = -1;   // 方向键高亮项，-1 表示默认项（Chrome 第 0 行）
  // 用户真正敲进去的前缀；addressInput 可能已被内联补全，两者必须分开。
  private omniTyped: string = '';
  private omniProgrammaticText: string = '';
  /** 程序回写 addressInput 的一次性标记：区分「程序回写」与「用户删除后恰好同值」，避免删除被误忽略 */
  private omniProgrammaticPending: boolean = false;
  /** 删除键后仅跳过紧随其后的这一次内联补齐（对齐 Chrome 删除即清空补全），后续输入照常补齐 */
  private omniSkipInlineOnce: boolean = false;
  /** 聚焦全选态：与 omniSelectAllPending 不同，onClick 只停重试不清全选态，首次敲字仍应内联补齐 */
  private omniSelectedAll: boolean = false;
  private readonly omniController: TextInputController = new TextInputController();
  private omniBlurTimer: number = -1;
  // setTextSelection 会让 TextInput 产生一次伪 blur；必须忽略，否则联想框刚出现就被收起。
  private omniSelecting: boolean = false;
  // 导航时给 TextInput.text 赋值也会触发 onChange；没有焦点判定，联想框就会一直挂着。
  @State addressFocused: boolean = false;
  @State omniboxHover: boolean = false;
  // 起始页搜索框：纯文本输入，仅回车按 homeQuery 搜索，不计算候选、不复用地址栏状态
  @State homeQuery: string = '';
  @State homeSuggestions: SuggestionItem[] = [];
  @State homeSuggestIndex: number = -1;
  @State homeFocused: boolean = false;
  private readonly homeController: TextInputController = new TextInputController();
  @State navBtnHover: string = '';
  @State omniBtnHover: string = '';
  // 开发者工具：控制台日志（按标签隔离，上限 300 条）与 JS 执行输入
  @State devLogs: DevConsoleLog[] = [];
  @State devLogTabId: number = -1;
  @State devJsInput: string = '';
  @State devJsOutput: string = '';
  @State devInfoLines: string[] = [];    // 采集到的网站信息（"键|值"）
  @State devNetworkLines: string[] = []; // PerformanceResourceTiming 资源列表
  @State devDomLines: string[] = [];     // DOM 结构摘要
  @State devStorageLines: string[] = []; // localStorage / sessionStorage 键值
  @State devTab: string = 'info';        // 开发者工具顶部切换：info / elements / network / storage
  @State devTabHover: string = '';       // 切换按钮悬停反馈
  private devTargetTabId: number = -1;   // 打开开发者工具前的网页标签，JS/Cookie 针对它
  // 当前域名（地址栏安全提示用）
  @State currentOrigin: string = '';
  // 地址栏星标收藏态：未收藏=黑色空心（starOff），已收藏=黄色实心（starOn）
  @State currentBookmarked: boolean = false;
  // 顶栏（标签栏那一行）高度：46 在高分屏上太矮，统一加高到 56
  private readonly tabBarHeight: number = 56;

  // 右键上下文菜单
  @State ctxVisible: boolean = false;
  @State ctxX: number = 0;
  @State ctxY: number = 0;
  @State ctxMenuX: number = 0;
  @State ctxMenuY: number = 0;
  @State webAreaWidth: number = 1280;
  @State webAreaHeight: number = 720;
  @State webAreaTop: number = 0;   // Web 区顶部相对窗口的 Y，菜单浮层提到根层级后靠它定位
  @State ctxLinkUrl: string = '';
  @State ctxImageUrl: string = '';
  @State ctxSelection: string = '';
  @State ctxHasLink: boolean = false;
  @State ctxHasImage: boolean = false;
  @State ctxHasSelection: boolean = false;
  @State ctxEditable: boolean = false;
  @State ctxEngineMenu: boolean = false;  // 「使用其他搜索引擎」子菜单
  // 工具栏悬停提示（鼠标移到按钮上显示功能名）
  @State hoverTip: string = '';
  @State pageSource: string = '';

  // 密码管理器
  @State credentials: Credential[] = [];
  @State csvInput: string = '';
  @State pwdReloadKey: number = 0;
  @State revealedPwdKey: string = '';   // 当前点击「查看」而显示明文的条目 key，空串表示全部隐藏
  /** 通过系统身份认证的截止时间（毫秒）；60 秒内再次查看不再重复弹验证 */
  private pwdVerifiedUntil: number = 0;
  @State autoFillEnabled: boolean = true;   // 网页加载后自动填充已保存的账号密码
  // 密码编辑：editingPwdOriginal 保存改前快照，确保改站点/账号也能定位旧记录
  @State editingPwd: boolean = false;
  private editingPwdOriginal: Credential | undefined = undefined;
  @State editOrigin: string = '';
  @State editUrl: string = '';
  @State editUsername: string = '';
  @State editPassword: string = '';
  @State editShowPwd: boolean = false;
  @State uboStatsText: string = '';         // 内置 uBlock 规则统计（设置页展示）

  // 用户脚本管理器
  @State scripts: UserScript[] = [];
  @State scriptPolyfill: boolean = true;
  @State editingScript: boolean = false;
  @State editId: string = '';
  @State editName: string = '';
  @State editMatch: string = '*';
  @State editCode: string = '';
  @State editEnabled: boolean = true;
  @State scriptImportText: string = '';
  @State scriptWarning: string = '';
  @State scriptUpdateAvailable: number = 0;
  // 防止同一个 .user.js 链接在 onLoadIntercept 中重复弹安装确认
  private scriptInstallPromptUrl: string = '';
  private scriptUpdateTimer: number = -1;
  private scriptUpdateChecking: boolean = false;
  @State showBuiltins: boolean = false;
  @State showStoreHelper: boolean = false;
  @State storeInput: string = '';
  @State storeResult: StoreExtInfo | null = null;

  // CEF 内核 / MV3 扩展（真实 Chromium 内核，不是脚本模拟）
  @State cefStatus: CefKernelStatus = {
    available: false, probe: '', pageUrl: '', pageTitle: '', previewWindowId: -1
  };
  @State cefExtensionId: string = '';
  @State cefSnapshot: string = '[]';
  @State cefMessage: string = '';
  @State cefDeveloperMode: boolean = false;
  // 观星式扩展注入状态：服务是否已启动 + 最近一页实际注入的脚本数
  @State cefServiceReady: boolean = false;
  @State cefInjectStatus: string = '';

  // 工具栏拼图弹出的扩展面板：完全按浏览器自身扩展面板复刻，
  // 主按钮从当前商店详情页安装，不再要求用户手工粘贴链接。
  @State extPopupVisible: boolean = false;
  // 内置资源嗅探：仅面板打开期间采集，平时零开销；不主动弹窗提醒资源存在/不存在
  @State sniffPanelVisible: boolean = false;
  @State sniffFilter: string = 'all';
  @State sniffList: SniffResource[] = [];
  @State sniffBusy: boolean = false;
  private sniffAll: SniffResource[] = [];
  private sniffSeen: Set<string> = new Set<string>();
  @State extPopupTab: string = 'edge';
  @State extItems: CefExtItem[] = [];
  @State pendingExt: PendingExtInstall | null = null;
  @State extInstallBusy: boolean = false;
  // 观星式商店安装横条：叠在 Web 上方的原生 ArkUI 组件（gx-extension-store-bar）
  @State storeBarUrl: string = '';
  @State storeBarMessage: string = '';
  private scriptStore: ScriptStore = new ScriptStore();

  // 新增功能：下载 / 阅读 / 翻译 / 站点信息 / 自定义规则
  @State downloads: DownloadRecord[] = [];
  // v2.41：进行中的下载（内存态，实时进度）。完成后移入 downloads 历史。
  @State activeDownloads: ActiveDownload[] = [];
  @State downloadPopupVisible: boolean = false;
  @State readerModeOn: boolean = false;
  @State articleText: string = '';
  @State pageStats: string = '';
  @State translateLang: string = 'zh-CN';
  @State customRulesText: string = '';
  @State qrContent: string = '';
  @State docInput: string = '';
  @State siteInfo: SiteInfo = { host: '', scheme: '', secure: false, title: '' };

  // v2.42：GitHub 加速组件（本地代理，只加速 GitHub 域名）
  private gitHubAccel: GitHubAccelerator = new GitHubAccelerator();
  @State ghAccelStatus: string = '未启用';

  // 右键菜单句柄
  private ctxResult: WebContextMenuResult | undefined = undefined;
  private uiCtx: UIContext = this.getUIContext();

  private store: BrowserStore = new BrowserStore();
  private vault: PasswordVault = new PasswordVault();
  private nextTabId: number = 1;
  /** 从起始页直接点进网页的标签 id：按 id 记录，不受 onPageBegin 等整体替换 TabItem 影响 */
  private homeOriginTabIds: Set<number> = new Set<number>();
  private context: common.UIAbilityContext | undefined = undefined;
  // WebDownloadItem.guid -> 我们指定的沙箱落盘路径
  private downloadPaths: Map<string, string> = new Map<string, string>();
  // v2.41：活跃下载项引用，onDownloadUpdated 只带 guid，需要回头读进度时用
  private downloadItems: Map<string, webview.WebDownloadItem> = new Map<string, webview.WebDownloadItem>();
  // v2.43：用户主动取消的 guid，抑制随后的 onDownloadFailed 误报
  private canceledDownloads: Set<string> = new Set<string>();
  private safeBrowsingApproved: Set<string> = new Set<string>();
  private lastDownloadUiUpdate: number = 0;
  private downloadDelegateReady: boolean = false;
  // v2.41.1：onDownloadUpdated 在部分环境不触发/极稀疏，用定时器直接读 item 实时进度兜底
  private downloadPollTimer: number = -1;
  private lastDownloadUiAt: number = 0;
  private saveProxy: PasswordSaveProxy = new PasswordSaveProxy();
  // 离线翻译：隐藏引擎 Web + 沙箱语言包（首次下载后永久保留）
  private mtPack: OfflineTranslationPack = new OfflineTranslationPack();
  private mtEngineBridge: MtEngineBridge = new MtEngineBridge();
  private mtEngineController: webview.WebviewController = new webview.WebviewController();
  private mtPending: Map<number, MtPendingRequest> = new Map<number, MtPendingRequest>();
  private mtNextRequestId: number = 1;
  @State mtPackInstalled: boolean = false;
  @State mtPackDownloading: boolean = false;
  @State mtPackProgress: string = '';
  // 自动提示翻译：同一 host 本次会话只弹一次，避免反复打扰
  private autoTranslatePromptedHosts: Set<string> = new Set<string>();
  private scriptBridge: ScriptBridge = new ScriptBridge();
  private scriptRequireCache: Map<string, string> = new Map<string, string>();

  /**
   * 后台启动观星同款 CEF 扩展服务并加载扩展快照。
   *
   * 只有内核探测成功后才启动，避免在无 CEF 环境的设备上报一堆错。
   * 服务起来后刷新快照，之后每个网页 onPageEnd 都会用该快照注入扩展脚本。
   * 全部异常兜底，不影响浏览器主功能。
   */
  private async bootstrapCefExtensions(ctx: common.UIAbilityContext): Promise<void> {
    try {
      this.cefStatus = await probeKernel();
      if (!this.cefStatus.available) {
        console.info(`[${TAG}] CEF kernel not available, skip extension bootstrap`);
        return;
      }
      cefDevMode(true);
      this.cefDeveloperMode = true;
      const svcId: number = await cefEnsureService(ctx);
      this.cefServiceReady = svcId > 0;
      this.cefSnapshot = await cefApiSnapshot();
      console.info(`[${TAG}] extension bootstrap done, serviceId ${svcId}, snapshot length ${this.cefSnapshot.length}`);
    } catch (e) {
      console.warn(`[${TAG}] extension bootstrap failed: ${String(e)}`);
    }
  }

  /** 获取主窗口并订阅状态，供标签栏右侧的 Windows 式三键使用 */
  private async initWindowControls(): Promise<void> {
    try {
      if (!this.context) { return; }
      const win: window.Window = await window.getLastWindow(this.context);
      this.mainWindow = win;
      try {
        const status: window.WindowStatusType = win.getWindowStatus();
        this.lastWindowStatus = status;
        this.isWindowMaximized = status === window.WindowStatusType.MAXIMIZE ||
          status === window.WindowStatusType.FULL_SCREEN;
      } catch (e) {
        this.isWindowMaximized = false;
      }
      win.on('windowStatusChange', (status: window.WindowStatusType) => {
        const prev: window.WindowStatusType = this.lastWindowStatus;
        this.lastWindowStatus = status;
        this.isWindowMaximized = status === window.WindowStatusType.MAXIMIZE ||
          status === window.WindowStatusType.FULL_SCREEN;

        // v2.72.3：后台音频长时任务真正由「窗口可见状态」驱动。
        // 2in1/PC 上最小化窗口不会触发 Ability.onBackground，只有窗口状态变化可靠。
        // - 最小化：仅当此刻确有网页在播（mediaPlayingIds 非空）才申请。此时窗口已不可见，
        //   系统通知只进通知栏、不再以前台横幅打扰，且媒体不会被后台冻结。
        // - 还原：取消长时任务，通知随之撤销；前台播放本就不需要保活。
        // - 关窗/切最小化前先冻结媒体轮询，避免 getMediaPlaybackState 读到非 PLAYING
        //   把 mediaPlayingIds 清空，反过来让最小化时误判「没有播放」。
        if (status === window.WindowStatusType.MINIMIZE) {
          this.windowMinimized = true;
          hilog.info(LOG_DOMAIN, BG_TAG, `MINIMIZE prev=${prev} playing=[${this.mediaPlayingIds.join(',')}] active=${this.bgAudioTaskActive}`);
          void this.syncBackgroundAudioTask(this.mediaPlayingIds.length > 0);
        } else if (prev === window.WindowStatusType.MINIMIZE) {
          // 从最小化还原（FLOATING/MAXIMIZE 等）
          this.windowMinimized = false;
          hilog.info(LOG_DOMAIN, BG_TAG, `RESTORE status=${status} active=${this.bgAudioTaskActive}`);
          void this.syncBackgroundAudioTask(false);
        } else {
          hilog.info(LOG_DOMAIN, BG_TAG, `WINDOW ${prev} -> ${status} minimized=${this.windowMinimized} playing=[${this.mediaPlayingIds.join(',')}]`);
        }

        // 窗口状态切换（最小化还原、缩放/最大化切换）会让窗口管理器重建 decor，
        // 系统标题栏三键会再次冒出来。只在「状态稳定后」补关 decor。
        // 注意：这里绝不能再调 setWindowLayoutFullScreen——它会在状态切换中途
        // 再次重建 decor，并把 MAXIMIZE/FLOATING 拽回去，表现就是自绘 maximize
        // 按钮点了没反应。启动时的 layout 已经足够，这里只做 decor 收尾。
        // 视频全屏时不要插手，那套链序由 enterWebFullscreen 独占。
        if (this.webFullScreenActive) { return; }
        if (status === window.WindowStatusType.MINIMIZE ||
            status === window.WindowStatusType.UNDEFINED) { return; }
        // 只有从最小化还原、或 FLOATING/MAXIMIZE 互切之后才需要收尾。
        if (prev === window.WindowStatusType.MINIMIZE ||
            prev === window.WindowStatusType.FLOATING ||
            prev === window.WindowStatusType.MAXIMIZE ||
            prev === window.WindowStatusType.FULL_SCREEN) {
          void this.rehideSystemDecor();
        }
      });
    } catch (e) {
      console.warn(`[${TAG}] init window controls failed: ${String(e)}`);
    }
  }

  /**
   * 最小化还原 / 缩放切换后，窗口管理器会重建系统 decor，
   * 表现是系统标题栏三键和自绘三键叠成两套：
   * - 最小化还原：系统三键变成悬停浮出（鼠标上移才出现）；
   * - 缩小再放大：系统三键固定在自绘三键上方。
   * 这里只补关 decor，绝不再调 setWindowLayoutFullScreen：
   * 后者会在状态切换中途再重建一次 decor，还会把 MAXIMIZE/FLOATING
   * 拽回去，导致自绘最大化按钮点了没反应。启动时的 layout 已常开，
   * 状态切换不会清掉它，所以单独关 decor 就够。
   * 延迟一帧是给窗口管理器的状态切换留时间，太早调用会被它的重建覆盖。
   */
  private async rehideSystemDecor(): Promise<void> {
    const win: window.Window | undefined = this.mainWindow;
    if (!win) { return; }
    await new Promise<void>((resolve) => setTimeout(resolve, 140));
    if (this.webFullScreenActive) { return; }
    try {
      // 不碰 setWindowSystemBarEnable：常态要保留任务栏，只在视频全屏才整条链序隐藏。
      // 也不做第二次补关：每次 decor 调用都可能让窗口管理器重建标题栏，
      // 在状态切换期间反复调用正是 v2.28 把窗口锁死的根因。
      await win.setWindowDecorVisible(false);
    } catch (e) { /* 部分设备不支持 */ }
  }

  private minimizeWindow(): void {
    try {
      if (this.mainWindow) { this.mainWindow.minimize(); }
    } catch (e) {
      promptAction.showToast({ message: '当前系统不支持窗口最小化', duration: 1200 });
    }
  }

  private async toggleMaximizeWindow(): Promise<void> {
    const win: window.Window | undefined = this.mainWindow;
    if (!win) { return; }
    try {
      // 以窗口管理器报告的「真实状态」为准，不用上次回调留下的布尔值。
      // 之前状态回调里的 decor 重建可能漏掉事件，布尔值一旦错位，
      // 就会出现「窗口已经是最大化，但按钮还去调 maximize()」的假死。
      const status: window.WindowStatusType = win.getWindowStatus();
      const maximized: boolean = status === window.WindowStatusType.MAXIMIZE ||
        status === window.WindowStatusType.FULL_SCREEN;
      if (maximized) {
        await win.recover();
        this.isWindowMaximized = false;
      } else {
        await win.maximize();
        this.isWindowMaximized = true;
      }
    } catch (e) {
      // 老设备 getWindowStatus 不可用时退回布尔值，仍保证按钮可用。
      try {
        if (this.isWindowMaximized) {
          await win.recover();
          this.isWindowMaximized = false;
        } else {
          await win.maximize();
          this.isWindowMaximized = true;
        }
      } catch (e2) {
        promptAction.showToast({ message: '当前系统不支持窗口最大化', duration: 1200 });
      }
    }
  }

  /**
   * ArkWeb 报告网页进入全屏。
   * 内核只把视频铺满 Web 组件区域；真正的沉浸式全屏要做三件事：
   * 1) 隐藏浏览器自己的工具栏（见 build 的 webFullScreenActive）；
   * 2) 把 PC 窗口从 MAXIMIZE 切到 FULL_SCREEN（标题栏/任务栏消失），并禁止悬停浮出；
   * 3) 记住内核退出句柄，供 Esc 调用。
   * 网页自身（B站/YouTube 等）本来就有退出按钮，走 document.exitFullscreen()，
   * 会回调 onFullScreenExit，所以这里不再另造一个退出控件。
   */
  private async enterWebFullscreen(handler: FullScreenExitHandler | undefined): Promise<void> {
    if (handler) { this.fullscreenExitHandler = handler; }
    // 内核 onFullScreenEnter 与网页 fullscreenchange 会在同一次全屏里各来一遍，
    // 重入会把窗口链序再跑一次，导致 decor 被重建、标题栏冒出来。
    if (this.webFullScreenActive) { return; }
    this.webFullScreenActive = true;
    this.toolsMenuVisible = false;
    this.extPopupVisible = false;
    this.sniffPanelVisible = false;
    this.translatePopupVisible = false;
    this.ctxVisible = false;
    this.panel = 'none';
    const win: window.Window | undefined = this.mainWindow;
    if (!win) { return; }
    try {
      this.preFullscreenStatus = win.getWindowStatus();
    } catch (e) {
      this.preFullscreenStatus = window.WindowStatusType.FLOATING;
    }

    // 第 0 步：窗口模式先切换。maximize/recover 会重建 decor，
    // 所以它们必须排在隐藏 decor 之前。
    if (this.preFullscreenStatus === window.WindowStatusType.MAXIMIZE) {
      try { await win.recover(); } catch (e) { /* ignore */ }
    }
    try {
      await win.maximize(window.MaximizePresentation.ENTER_IMMERSIVE_DISABLE_TITLE_AND_DOCK_HOVER);
    } catch (e) {
      try { await win.maximize(); } catch (e2) { /* ignore */ }
    }

    // 下面三步是其他开发者在 x86 实测出来的严格链序，顺序不能换：
    // 1) 布局铺到系统栏下方；2) 唯一能压住底部任务栏；3) 唯一能隐藏标题栏。
    // 1、2 都会重建 decor，因此 setWindowDecorVisible(false) 必须最后调用。
    try { await win.setWindowLayoutFullScreen(true); } catch (e) { /* ignore */ }
    try { await win.setWindowSystemBarEnable([]); } catch (e) { /* ignore */ }
    try { await win.setSpecificSystemBarEnabled('status', false); } catch (e) { /* ignore */ }
    try { await win.setTitleAndDockHoverShown(false, false); } catch (e) { /* ignore */ }
    try { await win.setWindowDecorVisible(false); } catch (e) { /* 部分设备不支持 */ }
    this.isWindowMaximized = true;
  }

  /**
   * 网页侧 fullscreenchange 第二通道。
   * 内核 onFullScreenEnter 在部分 x86 构建上不到达，只有这条通道能触发 UI 隐藏。
   */
  private handleWebFullscreenChange(active: boolean): void {
    if (active) {
      if (this.webFullScreenActive) { return; }
      this.enterWebFullscreen(this.fullscreenExitHandler);
      return;
    }
    if (this.webFullScreenActive) {
      this.fullscreenExitHandler = undefined;
      this.restoreWindowAfterFullscreen();
    }
  }

  /** 没有内核退出句柄时，用标准 DOM API 让网页自己退出全屏。 */
  private exitFullscreenFromPage(): void {
    const tab: TabItem | undefined = this.activeTab();
    if (!tab || tab.home || tab.feature.length > 0) { return; }
    const js: string = '(function(){try{if(document.exitFullscreen){document.exitFullscreen();}' +
      'else if(document.webkitExitFullscreen){document.webkitExitFullscreen();}}catch(e){}})()';
    try { tab.controller.runJavaScript(js).catch(() => {}); } catch (e) { /* ignore */ }
  }

  /** Esc 主动退出：先让网页退出全屏，再恢复浏览器 UI 与窗口状态。 */
  private exitWebFullscreen(): void {
    const h: FullScreenExitHandler | undefined = this.fullscreenExitHandler;
    this.fullscreenExitHandler = undefined;
    this.webFullScreenActive = false;
    if (h) {
      try { h.exitFullScreen(); } catch (e) { /* ignore */ }
    } else {
      this.exitFullscreenFromPage();
    }
    this.restoreWindowAfterFullscreen();
  }

  private async restoreWindowAfterFullscreen(): Promise<void> {
    this.webFullScreenActive = false;
    const win: window.Window | undefined = this.mainWindow;
    if (!win) { return; }
    const pre: window.WindowStatusType = this.preFullscreenStatus;

    // 先关掉沉浸式布局，恢复标准可缩放窗口。这一步会重建 decor，
    // 所以 setWindowDecorVisible(false) 必须留到最后，否则标题栏会冒出来。
    try { await win.setWindowLayoutFullScreen(false); } catch (e) { /* ignore */ }
    // 再恢复系统栏，它们同样会重建 decor。
    const bars: Array<'status' | 'navigation'> = ['status', 'navigation'];
    try { await win.setWindowSystemBarEnable(bars); } catch (e) { /* ignore */ }
    try { await win.setSpecificSystemBarEnabled('status', true); } catch (e) { /* ignore */ }
    try { await win.setTitleAndDockHoverShown(true, true); } catch (e) { /* ignore */ }

    // 关键修复：无条件先 recover()，把窗口从 ENTER_IMMERSIVE 进入的 FULL_SCREEN
    // 拉回普通窗口。之前 pre===FULL_SCREEN 时什么都不做，而启动时开了 layout
    // full screen，getWindowStatus() 很可能报告 FULL_SCREEN，于是退出视频全屏后
    // 窗口永久卡死在 FULL_SCREEN：没有拖拽缩放手柄、最小化/最大化全部失效。
    // recover() 在 FLOATING/MAXIMIZE 下调用通常无害，出错直接忽略。
    try { await win.recover(); } catch (e) { /* ignore */ }

    if (pre === window.WindowStatusType.MAXIMIZE) {
      // 用户原本是系统最大化：回到带任务栏的普通最大化，不是沉浸式。
      try {
        await win.maximize(window.MaximizePresentation.EXIT_IMMERSIVE);
      } catch (e) {
        try { await win.maximize(); } catch (e2) { /* ignore */ }
      }
      this.isWindowMaximized = true;
    } else {
      // FLOATING / FULL_SCREEN / UNDEFINED：recover 之后就是普通浮动窗口。
      this.isWindowMaximized = false;
    }
    // 浏览器一直是自绘标题条（标签页 + 三键），前面几步重建过 decor，
    // 所以退出全屏后必须最后再把系统标题栏关掉，绝不能让它冒出来。
    try { await win.setWindowDecorVisible(false); } catch (e) { /* ignore */ }
  }

  private closeWindow(): void {
    try {
      if (this.context) {
        this.context.terminateSelf();
      } else if (this.mainWindow) {
        this.mainWindow.destroy();
      }
    } catch (e) {
      promptAction.showToast({ message: '当前系统不支持关闭窗口', duration: 1200 });
    }
  }

  /**
   * 新窗口 / 无痕窗口：EntryAbility 已配置 multiton。
   * 必须带 FLAG_ABILITY_NEW_MISSION 为每个窗口建独立任务栈，
   * 否则新实例复用当前 mission，旧窗口会被系统回收（表现为「打开新窗口后原窗口消失」）。
   */
  private async startNewWindow(incognito: boolean, url?: string): Promise<void> {
    if (!this.context) { return; }
    const want: Want = {
      deviceId: '',
      bundleName: 'com.positive2007.browser',
      abilityName: 'EntryAbility',
      moduleName: 'entry',
      flags: wantConstant.Flags.FLAG_ABILITY_NEW_MISSION,
      // specified 启动模式：唯一 key 让系统创建独立窗口，不与 'main' 主窗口互相复用。
      parameters: {
        'khIncognito': incognito,
        'khWindowKey': 'win_' + Date.now().toString() + '_' + this.nextTabId.toString()
      }
    };
    // want.uri 会被 EntryAbility 写进 wantUrl，新窗启动时自动导航到该地址。
    if (url && url.length > 0) { want.uri = url; }
    // v2.43：借鉴 Chromium 158 AppWindowAdapter.createWindow 的 StartOptions 思路，
    // 新窗口相对当前窗口错开 32vp，避免完全重叠导致用户以为"没打开"。
    let left: number = 40;
    let top: number = 40;
    let width: number = 1100;
    let height: number = 720;
    try {
      const prop: window.WindowProperties | undefined = this.mainWindow?.getWindowProperties();
      if (prop) {
        left = this.uiCtx.px2vp(prop.windowRect.left) + 32;
        top = this.uiCtx.px2vp(prop.windowRect.top) + 32;
        width = this.uiCtx.px2vp(prop.windowRect.width);
        height = this.uiCtx.px2vp(prop.windowRect.height);
      }
    } catch (e) { /* 取不到窗口属性时用默认尺寸 */ }
    try {
      await this.context.startAbility(want, {
        windowLeft: left, windowTop: top, windowWidth: width, windowHeight: height
      });
      promptAction.showToast({ message: incognito ? '已打开新的无痕窗口' : '已打开新的窗口', duration: 1200 });
    } catch (err) {
      promptAction.showToast({ message: '打开新窗口失败：' + JSON.stringify(err), duration: 2000 });
    }
  }

  /** 在指定网址打开新窗口（标签右键「在新窗口打开」） */
  private startNewWindowWithUrl(url: string, incognito: boolean): void {
    this.startNewWindow(incognito, url);
  }

  /** 破坏性清空操作的统一二次确认（对齐 Chrome 删除浏览数据确认框） */
  private confirmDestructive(title: string, message: string, onConfirm: () => void): void {
    promptAction.showDialog({
      title: title,
      message: message,
      buttons: [
        { text: '确认', color: '#D32F2F' },
        { text: '取消', color: '#8A8A8E' }
      ]
    }, (err: BusinessError, data: promptAction.ShowDialogSuccessResponse) => {
      if (err || data.index !== 0) { return; }
      onConfirm();
    });
  }

  /** 删除浏览数据（原生菜单「删除浏览数据」/快捷键统一入口）：打开 Chrome 式可勾选对话框 */
  private clearBrowsingData(): void {
    this.closeAllOverlays();
    this.clearDataDialogVisible = true;
  }

  private clearRangeCutoff(): number {
    const now: number = Date.now();
    if (this.clearRangeIndex === 0) { return now - 15 * 60 * 1000; }
    if (this.clearRangeIndex === 1) { return now - 60 * 60 * 1000; }
    if (this.clearRangeIndex === 2) { return now - 24 * 60 * 60 * 1000; }
    if (this.clearRangeIndex === 3) { return now - 7 * 24 * 60 * 60 * 1000; }
    return 0;
  }

  private clearRangeLabel(): string {
    if (this.clearRangeIndex === 0) { return '过去 15 分钟'; }
    if (this.clearRangeIndex === 1) { return '过去 1 小时'; }
    if (this.clearRangeIndex === 2) { return '过去 24 小时'; }
    if (this.clearRangeIndex === 3) { return '过去 7 天'; }
    return '全部时间';
  }

  /** 按勾选类型与时间范围执行清理；Cookie 与缓存受 ArkWeb 接口限制按全量清理 */
  private async executeClearBrowsingData(): Promise<void> {
    const cutoff: number = this.clearRangeCutoff();
    const done: string[] = [];
    if (this.clearHistoryChecked) {
      const kept: HistoryEntry[] = this.historyList.filter((h: HistoryEntry) => h.timestamp < cutoff);
      await this.store.saveHistory(kept);
      this.historyList = kept;
      done.push('浏览记录');
    }
    if (this.clearCookiesChecked) {
      try {
        webview.WebCookieManager.clearAllCookiesSync(false);
        done.push('Cookie');
      } catch (e) { /* 系统限制时忽略 */ }
    }
    if (this.clearCacheChecked) {
      try {
        webview.WebviewController.removeAllCache(true);
        done.push('缓存');
      } catch (e) { /* 系统限制时忽略 */ }
    }
    if (this.clearDownloadsChecked) {
      const kept: DownloadRecord[] = this.downloads.filter((d: DownloadRecord) => d.timestamp < cutoff);
      await this.store.saveDownloads(kept);
      this.downloads = kept;
      done.push('下载记录');
    }
    if (this.clearPasswordsChecked) {
      const all: Credential[] = await this.vault.listAll();
      for (const c of all) { await this.vault.remove(c); }
      this.refreshCredentials();
      done.push('密码');
    }
    if (this.clearFormDataChecked) {
      this.formSuggestions = [];
      await this.store.clearFormSuggestions();
      done.push('表单数据');
    }
    if (this.clearSiteSettingsChecked) {
      this.sitePermissions.clear();
      this.siteContentSettings.clear();
      this.sitePermissionCount = 0;
      await this.store.clearSitePermissions();
      await this.store.clearSiteContentSettings();
      done.push('站点设置');
    }
    this.clearDataDialogVisible = false;
    promptAction.showToast({
      message: done.length > 0 ? '已删除：' + done.join('、') : '未选择要删除的数据',
      duration: 2200
    });
  }

  /** 工具箱菜单统一动作：全部接真实功能 */
  private onToolsMenuAction(action: string): void {
    if (action === 'more') {
      this.toolsMoreExpanded = !this.toolsMoreExpanded;
      return;
    }
    // 缩放/全屏是可连续点击的即时操作：执行后保持工具菜单打开，用户不必每次重新点开工具栏。
    const keepMenuOpen: boolean =
      action === 'zoomin' || action === 'zoomout' || action === 'zoomreset' || action === 'fullscreen';
    if (!keepMenuOpen) { this.toolsMenuVisible = false; }
    this.toolsMoreExpanded = false;
    switch (action) {
      case 'newtab': this.addTab(HOME_URL, true); break;
      case 'newwindow': this.startNewWindow(false); break;
      case 'incognito': this.startNewWindow(true); break;
      case 'passwords': this.openFeatureTab('passwords'); break;
      case 'history': this.openHistory(); break;
      case 'downloads': this.openDownloads(); break;
      case 'bookmarks': this.openFeatureTab('bookmarks'); break;
      case 'extensions': this.openScripts(); break;
      case 'clear': this.clearBrowsingData(); break;
      case 'zoomin': this.adjustZoom(10); break;
      case 'zoomout': this.adjustZoom(-10); break;
      case 'zoomreset': this.adjustZoom(0, true); break;
      case 'fullscreen': this.toggleMaximizeWindow(); break;
      case 'print': this.printPage(); break;
      case 'find': this.openFindBar(); break;
      case 'source': this.ctxViewSource(); break;
      case 'reader': this.toggleReaderMode(); break;
      case 'extract': this.extractArticle(); break;
      case 'stats': this.showPageStats(); break;
      case 'siteinfo': this.showSiteInfo(); break;
      case 'doc': this.openLocalDocument(); break;
      case 'taskmgr': this.openTaskManager(); break;
      case 'split': this.toggleSplitCurrent(); break;
      case 'devtools': this.openFeatureTab('devtools'); break;
      case 'settings': this.openFeatureTab('settings'); break;
      case 'changelog': this.openFeatureTab('changelog'); break;
      case 'about':
        this.settingsSection = 'about';
        this.openFeatureTab('settings');
        break;
      case 'exit': this.closeWindow(); break;
      default: break;
    }
  }

  // ---------- 生命周期 ----------
  aboutToDisappear(): void {
    // v2.72：窗口/组件销毁时取消长时任务，避免后台播放通知残留。
    this.clearBackgroundAudioTask();
    if (this.zoomWatchTimer >= 0) { clearInterval(this.zoomWatchTimer); this.zoomWatchTimer = -1; }
    if (this.zoomBubbleTimer >= 0) { clearTimeout(this.zoomBubbleTimer); this.zoomBubbleTimer = -1; }
    if (this.scriptUpdateTimer >= 0) { clearInterval(this.scriptUpdateTimer); this.scriptUpdateTimer = -1; }
  }

  aboutToAppear(): void {
    // v2.47：首个 Web 组件创建前初始化 ArkWeb 内核，消除首次开网页的内核冷启动。
    // 静态 API，必须在 UI 线程、且在任何 Web 组件加载前调用才生效；放最前面。
    try { webview.WebviewController.initializeWebEngine(); } catch (e) { /* 平台不支持时静默 */ }
    // 整页绘制必须在任意 Web 组件初始化前开启，供 webPageSnapshot 抓取真实网页缩略图与打印预览。
    try { webview.WebviewController.enableWholeWebPageDrawing(); } catch (e) { /* 平台不支持时静默 */ }
    // 无痕标记来自本窗口独立的 LocalStorage，不再读全局 AppStorage。
    const incognitoWindow: boolean = this.incognitoWindow;
    const ctx: common.Context = getContext(this) as common.Context;
    if (ctx) {
      this.context = ctx as common.UIAbilityContext;
      // 设备外观模式跟随系统深浅色（ConfigurationConstant.ColorMode）
      try {
        this.systemColorModeDark = this.context.config.colorMode ===
          ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
      } catch (e) { this.systemColorModeDark = false; }
      // 读取真实版本号供"关于"页显示，读不到就保留默认值（不致命）。
      try {
        const info: bundleManager.BundleInfo =
          bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_WITH_APPLICATION);
        if (info && info.versionName && info.versionName.length > 0) {
          this.appVersion = info.versionName;
        }
      } catch (e) { /* 保持默认版本号 */ }
      this.initWindowControls();
      // 启动时兜底清理上次上传残留的过期沙箱副本（不会触碰公共目录原文件）
      cleanupStaleUploadCopies(this.context);
      // v2.14.0：已彻底移除 CEF，不再启动内核探测/dlopen（安装包因此从 246MB 降到个位数 MB）
      this.webKeyProxy.setHandler((key: string, ctrl: boolean, shift: boolean, alt: boolean) =>
        this.handleShortcut(key, ctrl, shift, alt));
      this.webFullscreenProxy.setHandler((active: boolean) =>
        this.handleWebFullscreenChange(active));
      this.scriptBridge.bind(this.context as common.UIAbilityContext, (url: string, referer: string) => {
        this.addTab(url, false, referer);
      });
      // v2.46：启动精准保活的媒体状态监听（每 600ms 采一次内核播放状态）。
      this.startMediaWatch();
      // 启动真实缩放比例动态读取（Ctrl+滚轮等内核原生缩放）
      this.startZoomWatch();
      this.store.init(ctx).then(async () => {
        // 内置 uBlock 规则后台加载，不阻塞首屏；默认由 settings.blockTrackers 控制开关。
        initUBlock(this.context as common.UIAbilityContext).then((s: string) => {
          this.uboStatsText = s;
        });
        this.settings = await this.store.getSettings();
        // 覆盖安装升级时，旧版本保存的默认目录 URI 授权可能已失效；
        // 启动时激活一次，失败则清空，避免下载完成后写过期 URI 引发异常。
        const savedDir: string = this.settings.defaultDownloadDirUri ?? '';
        if (savedDir.length > 0) {
          const ok: boolean = await activateDirPermission(savedDir);
          if (!ok) {
            this.settings.defaultDownloadDirUri = '';
            void this.store.saveSettings(this.settings);
          }
        }
        this.lastAppliedUa = this.currentUserAgent();
        this.themeHexInput = this.settings.themeColor;
        // v2.42：若上次开启了 GitHub 加速，启动时自动拉起本地代理并应用代理覆盖规则。
        // 放在 store.init 之后、settings 就绪即启用；不阻塞首屏其余内容。
        if (this.settings.githubAccelerate) { this.enableGitHubAccel(); }
        // textZoom 是独立的基础字号设置，不驱动整页缩放；zoomPercent 由页面真实比例动态同步。
        this.zoomPercent = 100;
        // 无痕窗口只在当前实例生效，不把标记写回全局偏好
        if (incognitoWindow) { this.settings.incognito = true; }
        this.bookmarks = await this.store.getBookmarks();
        this.bookmarkTree = await this.store.getBookmarkTree();
        this.quickSites = await this.store.getQuickSites();
        await this.purgeCrossSiteIcons();
        // 对齐 Chromium IconCacherImpl：对缺少大图标的快捷站通用探测一次高清图标。
        this.probeQuickSiteIcons();
        // 书签图标不在冷启动常驻探测：只在导入书签后按需补齐一次，其余靠打开站点时即时补齐。
        this.historyList = await this.store.getHistory();
        // v2.71.2：站点权限决定跨启动保留，网站不必每次重新询问。
        this.sitePermissions = await this.store.getSitePermissions();
        this.siteContentSettings = await this.store.getSiteContentSettings();
        // 迁移 v2.82.4 及以前的布尔站点开关/设备权限到新的三档内容设置
        this.sitePermissions.forEach((allow: boolean, k: string) => {
          const bar: number = k.indexOf('|');
          if (bar <= 0) { return; }
          const origin: string = k.substring(0, bar);
          const rest: string = k.substring(bar + 1);
          const key: string = rest.startsWith('site:')
            ? rest.substring(5) : this.permissionKeyForResource(rest);
          const migrated: string = origin + '|' + key;
          if (siteContentDef(key) !== undefined && !this.siteContentSettings.has(migrated)) {
            this.siteContentSettings.set(migrated, allow ? 'allow' : 'block');
          }
        });
        this.sitePermissionCount = this.sitePermissions.size + this.siteContentSettings.size;
        await this.vault.init(ctx);   // 密码保险箱兜底存储（偏好数据）
        // v2.57：启动后必须加载一次凭据列表。此前只有进入「密码管理器」功能标签才 listAll()，
        // 设置页「已保存密码 N 条」读到的是初始空数组，永远显示 0 条（但密码面板里能编辑）。
        this.credentials = await this.vault.listAll();
        this.saveProxy.onSave = (u: string, p: string, o: string) => {
          this.offerSavePassword(u, p, o);
        };
        this.saveProxy.onFormSubmit = (o: string, fieldsJson: string) => {
          this.recordFormSuggestions(o, fieldsJson);
        };
        this.saveProxy.getForms = (o: string) => {
          const out: FormSuggestion[] = this.formSuggestions.filter((f: FormSuggestion) => f.origin === o);
          return JSON.stringify(out);
        };
        this.formSuggestions = await this.store.getFormSuggestions();
        this.neverSavePasswordOrigins = new Set<string>(await this.store.getNeverSavePasswordOrigins());
        await this.scriptStore.init(ctx);
        this.scripts = await this.scriptStore.list();
        this.scriptPolyfill = await this.scriptStore.isPolyfillEnabled();
        // 脚本猫/油猴站点通过 window.external.Scriptcat.isInstalled 判断是否已装扩展
        this.scriptBridge.scriptLookup = (name: string, ns: string): ScriptInstalledResult => {
          for (const s of this.scripts) {
            if (s.name !== name) { continue; }
            const sNs: string = s.namespace ?? '';
            if (ns.length > 0 && sNs !== ns) { continue; }
            return { installed: true, version: s.version ?? '' };
          }
          return { installed: false, version: '' };
        };
        // 脚本自动更新：冷启动延迟 6 秒静默检查一次，之后每 6 小时检查一次
        setTimeout(() => { void this.checkScriptUpdates(false); }, 6000);
        if (this.scriptUpdateTimer >= 0) { clearInterval(this.scriptUpdateTimer); }
        this.scriptUpdateTimer = setInterval(() => {
          void this.checkScriptUpdates(false);
        }, 6 * 60 * 60 * 1000);
        // 加载下载记录与自定义拦截规则
        this.downloads = await this.store.getDownloads();
        const rules: string[] = await this.store.getCustomRules();
        this.customRulesText = rules.join('\n');
        setCustomRules(rules);
        // 根据起始页模式恢复会话（先清掉外层建立的默认起始页标签）
        if (this.settings.startupMode === 'restore') {
          const saved: string[] = await this.store.getSession();
          if (saved.length > 0) {
            this.tabs = [];
            // 逐个加载，避免多个隐藏 Web 同时初始化导致整排白屏。
            this.openUrlsInSequence(saved);
            return;
          }
        } else if (this.settings.startupMode === 'custom' && !this.settings.homeIsNewTabPage &&
          this.settings.homePage.length > 0) {
          const only: TabItem | undefined = this.tabs[0];
          if (only) {
            // 同样必须整体替换数组 + 新 controller，否则 Web 组件不会创建
            const newId: number = this.nextTabId++;
            const homeTab: TabItem = {
              id: newId,
              title: titleFromUrl(this.settings.homePage),
              url: this.settings.homePage,
              initUrl: this.settings.homePage,
              home: false,
              controller: new webview.WebviewController(),
              feature: ''
            };
            this.tabs = [homeTab];
            this.activeTabId = newId;
            this.addressInput = this.settings.homePage;
          }
        }
      });
    }
    this.addTab(HOME_URL, true);
    // 首屏渲染完成后预抓当前标签缩略图（Chromium 式预缓存）。
    setTimeout(() => {
      const cur: TabItem | undefined = this.activeTab();
      if (cur) { this.captureTabThumbnail(cur); }
    }, 600);

    // 处理外部 scheme 拉起（如点击链接打开）
    const wantUrl: string = AppStorage.get<string>('wantUrl') ?? '';
    if (wantUrl.length > 0) {
      this.consumeWantUrl(wantUrl, true);
    }
  }

  /** 外部 Want 到达：与 Chrome 一致，始终在当前窗口的新标签页打开 */
  private onWantUrlChanged(): void {
    if (this.wantUrlSignal.length > 0) {
      this.consumeWantUrl(this.wantUrlSignal, false);
    }
  }

  /** 内部 about: 地址统一分发；旧 about:scripts / about:extensions 落到设置页并展开脚本管理 */
  private openFeatureFromUrl(url: string): boolean {
    const lower: string = url.trim().toLowerCase();
    if (lower === 'about:scripts' || lower === 'about:extensions') {
      this.openScripts();
      return true;
    }
    const feature: string = featureFromUrl(url);
    if (feature.length > 0) {
      this.openFeatureTab(feature);
      return true;
    }
    return false;
  }

  private consumeWantUrl(url: string, initial: boolean): void {
    hilog.info(0x2B00, 'Index', 'consumeWantUrl=%{public}s initial=%{public}s', url, String(initial));
    if (url.length === 0) { return; }
    AppStorage.set<string>('wantUrl', '');
    const open = async (): Promise<void> => {
      if (url.startsWith('file://')) {
        // 文件管理器/选择器传入的 file://docs/... 虚拟文档 URI 不能交给 ArkWeb 直载；
        // 统一先复制进本应用沙箱，再以官方格式 file://<绝对路径> 新标签打开。
        // 只有已经是 file:/// 绝对路径且确实存在的沙箱文件才直接加载。
        let target: string = '';
        if (url.startsWith('file://docs/') || !url.startsWith('file:///')) {
          const storedName: string = AppStorage.get<string>('wantFileName') ?? '';
          const name: string = storedName.length > 0 ? storedName : this.fileNameFromUrl(url);
          const copied: string = await this.importUriToSandbox(url, name);
          if (copied.length === 0) {
            promptAction.showToast({ message: '无法读取该文件，请重试', duration: 2200 });
            return;
          }
          target = 'file://' + copied;
        } else {
          // file:/// 绝对路径（外部 -U 或系统文件管理器直传）：直接交给 ArkWeb，
          // 不用 fileIo.accessSync 提前拦，因为访问授权域与内核读取域可能不同。
          target = url;
        }
        // 防止 any 空 file:// 落到 Web 导致地址栏只剩 file:// 且页面空白
        if (target.length <= 'file:///'.length) {
          promptAction.showToast({ message: '无法读取该文件，请重试', duration: 2200 });
          return;
        }
        this.addTab(target, false);
        return;
      }
      // v2.67.1：外部以 -U about:settings 等拉起时，about: 内部页必须走功能页分发，
      // 不能当普通 URL 交给 Web 组件（会白屏）。与地址栏 submitAddress 的判断一致。
      if (!this.openFeatureFromUrl(url)) {
        // Chrome 规范：外部打开的文件/链接不覆盖当前标签，一律新标签页。
        this.addTab(url, false);
      }
    };
    // 冷启动时 Web 组件尚未 attach，等首帧标签建好再开；运行时复用窗口立即开。
    if (initial) {
      setTimeout(() => { void open(); }, 300);
    } else {
      void open();
    }
  }

  /** 把外部/公共 file:// URI 复制进本应用沙箱，返回可用 fileUri.getUriFromPath 的路径 */
  private async importUriToSandbox(uri: string, name: string): Promise<string> {
    const ctx: common.UIAbilityContext | undefined = this.context;
    if (!ctx) { return ''; }
    const dir: string = ctx.filesDir + '/Download';
    try { fileIo.mkdirSync(dir); } catch (_e) { /* 目录已存在 */ }
    const clean: string = name.replace(/[\\/:*?"<>|]/g, '_');
    const extM: RegExpExecArray | null = /\.([A-Za-z0-9]{1,8})$/.exec(clean);
    const suffix: string = extM ? '.' + extM[1].toLowerCase() : '';
    const dst: string = dir + '/khview_' + Date.now() + suffix;
    let src: fileIo.File | undefined = undefined;
    let out: fileIo.File | undefined = undefined;
    let srcPath: string = uri;
    try {
      // file://docs/... 是文档 URI，先转成沙箱可访问路径；某些版本也允许直接 openSync(uri)
      const fu: fileUri.FileUri = new fileUri.FileUri(uri);
      if (fu.path && fu.path.length > 0) { srcPath = fu.path; }
    } catch (e) { /* 保留原始 uri */ }
    try {
      // 文件管理器可能把目录 URI 当 viewData 传进来：目录内容不是网页，
      // 必须提前拒绝，否则 ArkWeb 会把它渲染成「/ 的索引」目录列表。
      let isDir: boolean = false;
      try { isDir = fileIo.statSync(srcPath).isDirectory(); } catch (e) { /* 虚拟 URI 不支持 stat */ }
      if (isDir) { return ''; }
      try { src = fileIo.openSync(srcPath, fileIo.OpenMode.READ_ONLY); } catch (e) {
        if (srcPath !== uri) {
          try { isDir = fileIo.statSync(uri).isDirectory(); } catch (e2) { /* ignore */ }
          if (isDir) { return ''; }
          src = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
        } else { throw new Error('openSync failed: ' + String(e)); }
      }
      out = fileIo.openSync(dst, fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC);
      const buf: ArrayBuffer = new ArrayBuffer(64 * 1024);
      let total: number = 0;
      while (true) {
        const n: number = fileIo.readSync(src.fd, buf, { offset: total });
        if (n <= 0) { break; }
        fileIo.writeSync(out.fd, buf.slice(0, n));
        total += n;
      }
      if (total <= 0) { return ''; }
      return dst;
    } catch (err) {
      return '';
    } finally {
      if (src) { try { fileIo.closeSync(src.fd); } catch (e) { /* ignore */ } }
      if (out) { try { fileIo.closeSync(out.fd); } catch (e) { /* ignore */ } }
    }
  }

  // Web 资源生命周期：ArkWeb 明确要求 registerJavaScriptProxy 必须与
  // deleteJavaScriptProxy 配对使用。标签关闭时如果残留代理对象，Web 组件销毁
  // 瞬间会让整个应用进程崩溃（表现为点历史条目再关标签后浏览器直接退出、数据丢失）。
  private proxyRegisteredTabs: number[] = [];

  // ===== 离线翻译引擎（正式）=====
  // khpack:// 只服务于隐藏引擎页：把 rawfile/mt/ 下的运行时字节喂给 Web Worker。
  // 语言包本体走 JS Proxy 从沙箱读取，不随 HAP 分发。
  private mtSchemeRegisteredTabs: number[] = [];

  /** 把 rawfile/mt/<file> 注册为 khpack://mt/<file> 的数据源 */
  private attachMtScheme(controller: webview.WebviewController, tabId: number): void {
    if (this.mtSchemeRegisteredTabs.indexOf(tabId) >= 0) { return; }
    const ctx: common.Context = getContext(this) as common.Context;
    const handler: webview.WebSchemeHandler = new webview.WebSchemeHandler();
    handler.onRequestStart((request: webview.WebSchemeHandlerRequest,
      resourceHandler: webview.WebResourceHandler): boolean => {
      let url: string = '';
      try { url = request.getRequestUrl(); } catch (e) { return false; }
      // 只处理 khpack://mt/...，映射到 rawfile/mt/
      const prefix: string = 'khpack://mt/';
      if (!url.startsWith(prefix)) { return false; }
      let rel: string = url.substring(prefix.length);
      const q: number = rel.indexOf('?');
      if (q >= 0) { rel = rel.substring(0, q); }
      if (rel.length === 0 || rel.indexOf('..') >= 0) {
        try { resourceHandler.didFinish(); } catch (e) { /* ignore */ }
        return true;
      }
      try {
        const bytes: Uint8Array = ctx.resourceManager.getRawFileContentSync('mt/' + rel);
        const buf: ArrayBuffer = bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength) as ArrayBuffer;
        const resp: webview.WebSchemeHandlerResponse = new webview.WebSchemeHandlerResponse();
        resp.setStatus(200);
        resp.setMimeType(rel.endsWith('.wasm') ? 'application/wasm' :
          (rel.endsWith('.js') ? 'application/javascript' : 'text/html'));
        resp.setHeaderByName('Access-Control-Allow-Origin', '*', true);
        resourceHandler.didReceiveResponse(resp);
        resourceHandler.didReceiveResponseBody(buf);
        resourceHandler.didFinish();
      } catch (e) {
        try { resourceHandler.didFinish(); } catch (e2) { /* ignore */ }
      }
      return true;
    });
    try { controller.setWebSchemeHandler('khpack', handler); } catch (e) { /* ignore */ }
    this.mtSchemeRegisteredTabs.push(tabId);
  }

  /** 隐藏引擎 Web 的控制器就绪：绑桥 → 注册 scheme → 加载引擎页 */
  private initMtEngine(controller: webview.WebviewController): void {
    const ctx: common.Context = getContext(this) as common.Context;
    this.mtPack.setContext(ctx);
    this.mtEngineBridge.bind(ctx, this.mtPack, (id: number, text: string, ok: boolean) => {
      const p: MtPendingRequest | undefined = this.mtPending.get(id);
      if (!p) { return; }
      this.mtPending.delete(id);
      clearTimeout(p.timer);
      if (ok) { p.resolve(text); } else { p.reject(new Error(text.length > 0 ? text : '离线翻译失败')); }
    });
    setLocalTranslator((text: string) => this.translateByLocalEngine(text));
    this.mtPackInstalled = this.mtPack.isInstalled();
    try {
      controller.registerJavaScriptProxy(this.mtEngineBridge, 'khMTEngine',
        ['getRawBase64', 'getPackBase64', 'onResult']);
      this.attachMtScheme(controller, -1);
      controller.loadUrl('khpack://mt/engine.html');
    } catch (err) {
      console.error(`[mt] init engine failed: ${JSON.stringify(err)}`);
    }
  }

  /** 调隐藏引擎页做一次本地推理；模型首次加载较慢，超时放宽到 3 分钟 */
  private translateByLocalEngine(text: string): Promise<string> {
    return new Promise<string>((resolve: (v: string) => void, reject: (e: Error) => void) => {
      if (!this.mtPackInstalled) {
        reject(new Error('离线语言包尚未安装，请到设置页下载英译中语言包'));
        return;
      }
      const id: number = this.mtNextRequestId;
      this.mtNextRequestId += 1;
      const timer: number = setTimeout(() => {
        if (this.mtPending.has(id)) { this.mtPending.delete(id); }
        reject(new Error('离线翻译超时，请重试'));
      }, 180000);
      this.mtPending.set(id, { resolve: resolve, reject: reject, timer: timer });
      const js: string = 'window.__khMtTranslate(' + id.toString() + ',' + JSON.stringify(text) + ')';
      this.mtEngineController.runJavaScript(js).catch((err: Object) => {
        const p: MtPendingRequest | undefined = this.mtPending.get(id);
        if (p) {
          this.mtPending.delete(id);
          clearTimeout(p.timer);
          p.reject(new Error('引擎调用失败：' + JSON.stringify(err)));
        }
      });
    });
  }

  /** 设置页：下载/断点续传英译中语言包 */
  private async downloadMtPack(): Promise<void> {
    if (this.mtPackDownloading) { return; }
    this.mtPackDownloading = true;
    this.mtPackProgress = '准备下载…';
    try {
      await this.mtPack.download((p: MtPackProgress) => {
        this.mtPackProgress = (p.done / 1048576).toFixed(1) + ' / ' +
          (p.total / 1048576).toFixed(1) + ' MB · ' + p.fileName;
      });
      this.mtPackInstalled = this.mtPack.isInstalled();
      this.mtPackProgress = '已安装 · ' + (this.mtPack.installedBytes() / 1048576).toFixed(1) + ' MB';
      promptAction.showToast({ message: '英译中语言包已安装，可离线翻译', duration: 2000 });
    } catch (err) {
      const e: BusinessError = err as BusinessError;
      this.mtPackProgress = '下载失败：' + (e && e.message ? e.message : JSON.stringify(err));
      promptAction.showToast({ message: '语言包下载失败', duration: 2500 });
    } finally {
      this.mtPackDownloading = false;
    }
  }

  /** 设置页：删除语言包，释放沙箱空间 */
  private async removeMtPack(): Promise<void> {
    await this.mtPack.remove();
    this.mtPackInstalled = this.mtPack.isInstalled();
    this.mtPackProgress = '已删除，可重新下载';
  }

  /** 关闭/替换标签前解绑原生对象，避免 Web 组件销毁时的 native 竞态崩溃 */
  private unbindWebResources(tab: TabItem | undefined): void {
    if (!tab || tab.feature.length > 0 || tab.home) { return; }
    try {
      tab.controller.deleteJavaScriptRegister('khPwdBridge');
    } catch (_e) {
      // 控制器未 attach 或代理已删除，均属正常情况
    }
    try {
      tab.controller.deleteJavaScriptRegister('khGMBridge');
    } catch (_e) {
      // 同上
    }
    try {
      tab.controller.deleteJavaScriptRegister('khKeyBridge');
    } catch (_e) {
      // 同上
    }
    const idx: number = this.proxyRegisteredTabs.indexOf(tab.id);
    if (idx >= 0) { this.proxyRegisteredTabs.splice(idx, 1); }
    const mti: number = this.mtSchemeRegisteredTabs.indexOf(tab.id);
    if (mti >= 0) { this.mtSchemeRegisteredTabs.splice(mti, 1); }
    const li: number = this.loadedTabIds.indexOf(tab.id);
    if (li >= 0) { this.loadedTabIds.splice(li, 1); }
    const ni: number = this.attachedNavTabs.indexOf(tab.id);
    if (ni >= 0) { this.attachedNavTabs.splice(ni, 1); }
    this.tabFillOrigin.delete(tab.id);
  }

  // ---------- 当前标签 ----------
  private activeTab(): TabItem | undefined {
    return this.tabs.find((t: TabItem) => t.id === this.activeTabId);
  }

  private activeController(): webview.WebviewController | undefined {
    const tab: TabItem | undefined = this.activeTab();
    return tab ? tab.controller : undefined;
  }

  /**
   * 标签可见性（v2.44 重写）：切标签后视频/音频要继续播放。
   *
   * 实测根因：ArkWeb 的 Visibility.Hidden 并非「留在渲染树里」，而是会向内核发 onInactive/
   * 页面 visibilitychange(hidden)，内核随即挂起媒体管线——这正是 B 站/视频站切标签后停播、
   * 且 AVSession+AUDIO_PLAYBACK 长时任务也救不回来的原因（长时任务只保后台进程，不保被
   * onInactive 的 Web 媒体）。参考的 Chromium158 是原生 C++ 内核、每个标签是内核级 tab，
   * 切标签只是换 XComponent surface，媒体天然不中断，纯 ArkWeb 没有同款机制，无法照搬。
   *
   * 正解：所有未关闭的网页标签一律 Visibility.Visible（不 Hidden、不 None），媒体永不挂起；
   * 「只显示当前标签」改由 Stack 内 zIndex 实现——活动标签 zIndex=100 盖在上面，其余仍在
   * 渲染树里、但被完全遮住。退休标签才用 None 从树移除并停播。
   */
  private tabVisibility(tab: TabItem): Visibility {
    if (!this.tabs.some((t: TabItem) => t.id === tab.id)) { return Visibility.None; }
    // v2.46 精准保活：当前标签 + 真正有音视频在播的后台标签保持 Visible（媒体不挂起）；
    // 其余后台标签回 Hidden，只在树里占位、不参与渲染/解码，消除多路并发造成的卡顿。
    if (tab.id === this.activeTabId) { return Visibility.Visible; }
    if (this.mediaPlayingIds.indexOf(tab.id) >= 0) { return Visibility.Visible; }
    return Visibility.Hidden;
  }

  /**
   * v2.46：定时扫描各标签的媒体播放状态。用 ArkWeb 内核 getMediaPlaybackState()
   * （API12+，PLAYING=1）直接读，比 JS 注入回报更可靠、无注入开销。
   * 数组内容变化才整体替换 @State（深层比较），避免每 600ms 无谓重绘。
   */
  private refreshMediaPlayingTabs(): void {
    // v2.72.3：窗口最小化（或正在切走）后，内核 getMediaPlaybackState() 可能读到非 PLAYING，
    // 此时绝不能把 mediaPlayingIds 清空，否则 windowStatusChange(MINIMIZE) 会因为
    // 「没有播放」而拒绝申请长时任务、或轮询触发 cancel 把已申请的保活撤掉——表现为
    // 最小化后没声音。冻结扫描即可：保活申请/取消完全交给窗口可见状态决定。
    if (this.windowMinimized) { return; }
    const playing: number[] = [];
    for (const t of this.tabs) {
      if (t.home || t.feature.length > 0) { continue; }
      try {
        if (t.controller.getMediaPlaybackState() === webview.MediaPlaybackState.PLAYING) {
          playing.push(t.id);
        }
      } catch (e) { /* controller 未 attach：静默跳过 */ }
    }
    const changed: boolean = playing.length !== this.mediaPlayingIds.length ||
      playing.some((id: number) => this.mediaPlayingIds.indexOf(id) < 0);
    this.setMediaWatchInterval(playing.length > 0);
    if (changed) {
      this.mediaPlayingIds = playing;
      hilog.info(LOG_DOMAIN, BG_TAG, `MEDIA playing=[${playing.join(',')}] minimized=${this.windowMinimized}`);
      // v2.72.3：长时任务的申请/取消不再由播放轮询驱动，改由窗口可见状态驱动
      // （见 initWindowControls 的 windowStatusChange）。原因：前台播放时申请会在前台
      // 弹通知；最小化后再靠轮询判断又会误判取消。只有「窗口不可见 + 有媒体在播」
      // 才是真正需要保活的时刻，此时申请通知只进通知栏、不以前台横幅打扰。
    }
  }

  /**
   * v2.72：按「是否有网页真正在播放音视频」申请/取消 AUDIO_PLAYBACK 长时任务。
   * 系统规则是申请成功即弹通知栏横幅，所以只在真的需要后台播放时才申请；
   * 这样打开浏览器（无播放）不会弹通知，播放视频/音乐时保活依然有效。
   * 用 applying 标志防止异步申请期间被 600ms 轮询重复触发。
   */
  private async syncBackgroundAudioTask(shouldRun: boolean): Promise<void> {
    const ctx: common.UIAbilityContext | undefined = this.context;
    if (!ctx) { return; }
    if (shouldRun) {
      if (this.bgAudioTaskActive || this.bgAudioTaskApplying) {
        hilog.info(LOG_DOMAIN, BG_TAG, `START skipped active=${this.bgAudioTaskActive} applying=${this.bgAudioTaskApplying}`);
        return;
      }
      this.bgAudioTaskApplying = true;
      hilog.info(LOG_DOMAIN, BG_TAG, 'START AUDIO_PLAYBACK begin');
      try {
        const want: Want = { bundleName: 'com.positive2007.browser', abilityName: 'EntryAbility' };
        const agentInfo: wantAgent.WantAgentInfo = {
          wants: [want],
          operationType: wantAgent.OperationType.START_ABILITY,
          requestCode: 0
        };
        const agent: WantAgent = await wantAgent.getWantAgent(agentInfo);
        await backgroundTaskManager.startBackgroundRunning(ctx,
          backgroundTaskManager.BackgroundMode.AUDIO_PLAYBACK, agent);
        this.bgAudioTaskActive = true;
        hilog.info(LOG_DOMAIN, BG_TAG, 'START AUDIO_PLAYBACK success');
      } catch (e) {
        this.bgAudioTaskActive = false;
        hilog.error(LOG_DOMAIN, BG_TAG, `START failed code=${(e as BusinessError).code} ${JSON.stringify(e)}`);
      } finally {
        this.bgAudioTaskApplying = false;
      }
    } else {
      if (!this.bgAudioTaskActive) {
        hilog.info(LOG_DOMAIN, BG_TAG, 'STOP skipped, not active');
        return;
      }
      try {
        await backgroundTaskManager.stopBackgroundRunning(ctx);
        hilog.info(LOG_DOMAIN, BG_TAG, 'STOP AUDIO_PLAYBACK success');
      } catch (e) {
        hilog.warn(LOG_DOMAIN, BG_TAG, `STOP failed code=${(e as BusinessError).code} ${JSON.stringify(e)}`);
      }
      this.bgAudioTaskActive = false;
    }
  }

  /** 组件销毁时兜底取消长时任务，避免通知残留。 */
  private clearBackgroundAudioTask(): void {
    if (!this.bgAudioTaskActive) { return; }
    const ctx: common.UIAbilityContext | undefined = this.context;
    if (ctx) {
      try { backgroundTaskManager.stopBackgroundRunning(ctx).catch(() => {}); } catch (e) { /* ignore */ }
    }
    this.bgAudioTaskActive = false;
  }

  /** 自适应轮询间隔：空闲 3s 一次，检测到有媒体播放时切回 600ms，净降低常驻 IPC 开销 */
  private setMediaWatchInterval(fast: boolean): void {
    if (this.mediaWatchTimer < 0 || this.mediaWatchFast === fast) { return; }
    clearInterval(this.mediaWatchTimer);
    this.mediaWatchFast = fast;
    this.mediaWatchTimer = setInterval(() => { this.refreshMediaPlayingTabs(); }, fast ? 600 : 3000);
  }

  private startMediaWatch(): void {
    this.refreshMediaPlayingTabs();
    if (this.mediaWatchTimer < 0) {
      this.mediaWatchTimer = setInterval(() => { this.refreshMediaPlayingTabs(); }, 3000);
      this.mediaWatchFast = false;
    }
  }

  /** 标签层叠顺序：活动标签盖在最上层，后台标签仍 Visible 但被遮住、媒体继续播放。 */
  private tabZIndex(tab: TabItem): number {
    if (!this.tabs.some((t: TabItem) => t.id === tab.id)) { return 0; }
    return tab.id === this.activeTabId ? 100 : 1;
  }

  // ---------- 加载失败原因判定 ----------
  /**
   * 把 ArkWeb 错误码翻译成用户看得懂的原因，并区分「网站本身问题」和「设备无网络」。
   * 返回 [标题, 原因说明, 错误码文本]，供 errorPage() 显示。
   */
  private describeLoadError(code: number, raw: string): string[] {
    let online: boolean = true;
    try { online = connection.hasDefaultNetSync(); } catch (e) { online = true; }
    const detail: string = raw && raw.length > 0 ? raw : '';
    // 断网优先：只有确实没有默认网络才说「未联网」，避免把 DNS/网站故障误报成网络问题。
    if (!online) {
      return ['设备未连接到网络', '请先检查 Wi-Fi / 以太网连接后重试。', 'INTERNET_DISCONNECTED'];
    }
    if (code === -105 || code === -106 || (code <= -800 && code >= -820)) {
      return ['无法解析该网站的域名',
        '域名不存在或 DNS 解析失败，多半是网址拼写有误或域名已失效，不是本机网络故障。',
        detail.length > 0 ? detail : 'DNS_PROBE_FINISHED_NXDOMAIN'];
    }
    if (code === -102) {
      return ['网站拒绝连接', '目标服务器主动拒绝了本次连接，稍后再试或换个网络。',
        detail.length > 0 ? detail : 'ERR_CONNECTION_REFUSED'];
    }
    if (code === -118 || code === -109 || code === -130 || code === -1) {
      return ['连接网站超时', '网站长时间没有响应，可能服务器繁忙或网络链路不通。',
        detail.length > 0 ? detail : 'ERR_CONNECTION_TIMED_OUT'];
    }
    if (code === -101 || code === -107 || code === -110 || code === -113) {
      return ['网站连接中断', '与服务器的连接在传输中中断，请重试。',
        detail.length > 0 ? detail : 'ERR_CONNECTION_ABORTED'];
    }
    if (code === -201 || code === -202 || code === -203 || code === -204 || code === -207) {
      return ['网站安全证书不可信', '该站点的 HTTPS 证书无效或已过期，继续访问存在风险。',
        detail.length > 0 ? detail : 'ERR_CERT_INVALID'];
    }
    if (code !== 0) {
      return ['网页加载失败', detail.length > 0 ? detail : '网站未能正确返回页面，稍后重试。',
        detail.length > 0 && detail !== 'net::ERR_FAILED' ? detail : 'ERR_FAILED (' + code.toString() + ')'];
    }
    return ['网页加载失败', '网站未能正确返回页面，稍后重试。', 'ERR_FAILED'];
  }

  /** 写入/清除某个标签的加载错误（整体替换标签才会重绘，同 favicon 的处理方式）。 */
  private setTabError(tabId: number, info: string): void {
    const idx: number = this.tabs.findIndex((t: TabItem) => t.id === tabId);
    if (idx < 0) { return; }
    const old: TabItem = this.tabs[idx];
    const copy: TabItem[] = this.tabs.slice();
    copy[idx] = {
      id: old.id, title: old.title, url: old.url, initUrl: old.initUrl, home: old.home,
      controller: old.controller, feature: old.feature, muted: old.muted, pinned: old.pinned,
      favicon: old.favicon, errorInfo: info, referer: old.referer, splitWithId: old.splitWithId
    };
    this.tabs = copy;
  }

  // ---------- 加载进度：按标签独立记录 ----------
  // 旧实现只有一份全局 loading/progress：A 标签开始加载后切到 B 或起始页，
  // A 的 onPageEnd 会因为「不是当前标签」被直接丢弃，进度条就永久挂在 B 上，
  // 看起来就像「后一个标签的加载映射到了前一个标签」。现在每个 id 各存一份，
  // 全局状态只作为当前标签的投影，切标签时重新投影一次。
  private tabLoadingState: Map<number, boolean> = new Map<number, boolean>();
  private tabProgressState: Map<number, number> = new Map<number, number>();

  private syncLoadingFromTab(id?: number): void {
    const target: number = id !== undefined ? id : this.activeTabId;
    const isLoading: boolean = this.tabLoadingState.get(target) === true;
    const saved: number | undefined = this.tabProgressState.get(target);
    this.loading = isLoading;
    this.progress = saved !== undefined ? saved : (isLoading ? 0 : 100);
  }

  private markTabLoading(id: number, value: boolean): void {
    this.tabLoadingState.set(id, value);
    const old: number = this.tabProgressState.get(id) ?? 0;
    this.tabProgressState.set(id, value ? Math.min(old, 99) : 100);
    if (id === this.activeTabId) { this.syncLoadingFromTab(id); }
  }

  private markTabProgress(id: number, value: number): void {
    this.tabProgressState.set(id, value);
    if (id === this.activeTabId) { this.syncLoadingFromTab(id); }
  }

  private dropTabLoading(id: number): void {
    this.tabLoadingState.delete(id);
    this.tabProgressState.delete(id);
    if (id === this.activeTabId) { this.syncLoadingFromTab(id); }
  }

  /** 地址栏联想只在用户真正输入内容时出现；切换/导航后必须清空，不能残留上一页的历史。 */
  private clearSuggestions(): void {
    if (this.omniBlurTimer >= 0) { clearTimeout(this.omniBlurTimer); this.omniBlurTimer = -1; }
    this.showSuggestions = false;
    this.suggestions = [];
    this.suggestIndex = -1;
    this.omniTyped = '';
    this.omniProgrammaticText = '';
  }

  /** 全选地址栏文本；omniSelecting 忽略 setTextSelection 带来的伪 blur */
  private selectAllOmniNow(): void {
    this.omniSelecting = true;
    try {
      this.omniController.setTextSelection(0, this.addressInput.length);
    } catch (e) { /* 平台不支持时静默 */ }
    this.omniSelecting = false;
  }

  /**
   * Chromium omnibox.always_show_full_urls：
   * 关闭时未聚焦的地址栏省略 scheme 与 www. 前缀及末尾斜杠；
   * 开启或聚焦编辑时显示完整网址。只影响显示，addressInput 始终保存真实 URL。
   */
  private addressDisplayText(): string {
    const raw: string = this.addressInput;
    if (raw.length === 0 || this.addressFocused || this.settings.alwaysShowFullUrls) { return raw; }
    let v: string = raw.replace(/^https?:\/\//i, '').replace(/^www\./i, '');
    if (v.endsWith('/') && v.indexOf('/') === v.length - 1) { v = v.substring(0, v.length - 1); }
    return v;
  }

  /** 当前标签的规范网址（起始页/功能页为空），供地址栏 Esc 还原与 Ctrl+L 聚焦使用 */
  private currentAddressUrl(): string {
    const tab: TabItem | undefined = this.activeTab();
    return (tab && !tab.home && tab.feature.length === 0) ? tab.url : '';
  }

  /** Chrome Ctrl+L：显示当前页真实网址、聚焦地址栏并全选，不再只弹提示 */
  private focusOmniboxChrome(): void {
    this.panel = 'none';
    this.closeAllOverlays();
    this.addressInput = this.currentAddressUrl();
    this.omniTyped = '';
    this.omniProgrammaticText = '';
    this.omniClickSeen = false;
    this.omniForceSelectAll = true;
    focusControl.requestFocus('omniInput');
    this.addressFocused = true;
    if (this.addressInput.length > 0) {
      this.omniSelectAllPending = true;
      this.selectAllOmniNow();
      const delays: number[] = [60, 160, 300];
      for (const d of delays) {
        setTimeout(() => {
          if (!this.omniSelectAllPending || !this.addressFocused) { return; }
          this.selectAllOmniNow();
        }, d);
      }
    }
  }

  private clearHomeSuggestions(): void {
    this.homeSuggestions = [];
    this.homeSuggestIndex = -1;
  }

  // ---------- 标签管理 ----------
  private addTab(url: string, home: boolean, referer: string = ''): void {
    const id: number = this.nextTabId++;
    const controller: webview.WebviewController = new webview.WebviewController();
    const finalUrl: string = url.length > 0 ? url : HOME_URL;
    const tab: TabItem = {
      id: id,
      title: home ? '起始页' : titleFromUrl(finalUrl),
      url: home ? '' : finalUrl,
      initUrl: finalUrl,
      home: home,
      controller: controller,
      feature: '',
      referer: referer
    };
    // 新建标签的位置：当前标签后（Chrome 默认）或标签栏末尾。
    const nextTabs: TabItem[] = this.tabs.slice();
    const activeIdx: number = nextTabs.findIndex((t: TabItem) => t.id === this.activeTabId);
    const insertAt: number = (this.settings.newTabAfterCurrent && activeIdx >= 0)
      ? activeIdx + 1 : nextTabs.length;
    nextTabs.splice(insertAt, 0, tab);
    this.tabs = nextTabs;
    this.activeTabId = id;
    this.syncSplitFromActive();
    this.addressInput = tab.url;
    this.panel = 'none';
    this.clearSuggestions();
    this.syncLoadingFromTab(id);
    // 标签一多，滚动区必须跟到新建/激活的那个，否则末尾标签根本够不着。
    setTimeout(() => { this.scrollActiveTabIntoView(); }, 60);
  }

  /** 批量打开：一次只创建一个可见 Web，等它加载完成再开下一个。 */
  private openUrlsInSequence(urls: string[]): void {
    if (urls.length === 0) { return; }
    // 上一批未结束又点了新的一批：直接作废旧批次及其兜底定时器。
    if (this.batchFallbackTimer >= 0) {
      clearTimeout(this.batchFallbackTimer);
      this.batchFallbackTimer = -1;
    }
    this.batchRunId++;
    const runId: number = this.batchRunId;
    this.batchTotal = urls.length;
    this.batchOpening = true;
    this.pendingBatchUrls = urls.slice(1);
    this.addTab(urls[0], false);
    // 页面若因网络/证书错误不触发 onPageEnd，6 秒后兜底继续，避免整批卡死。
    const firstId: number = this.activeTabId;
    this.batchFallbackTimer = setTimeout(() => {
      this.batchFallbackTimer = -1;
      if (this.batchOpening && this.batchRunId === runId && this.activeTabId === firstId) {
        this.continueBatchOpening(runId);
      }
    }, 6000);
  }

  private continueBatchOpening(runId?: number): void {
    const currentRun: number = runId !== undefined ? runId : this.batchRunId;
    if (!this.batchOpening || this.batchRunId !== currentRun ||
        this.pendingBatchUrls.length === 0) { return; }
    // onPageEnd 已到达，取消本步的超时兜底，避免稍后重复推进。
    if (this.batchFallbackTimer >= 0) {
      clearTimeout(this.batchFallbackTimer);
      this.batchFallbackTimer = -1;
    }
    const next: string | undefined = this.pendingBatchUrls.shift();
    if (next === undefined || next.length === 0) { return; }
    setTimeout(() => {
      if (!this.batchOpening || this.batchRunId !== currentRun) { return; }
      this.addTab(next, false);
      if (this.pendingBatchUrls.length === 0) {
        this.batchOpening = false;
        promptAction.showToast({ message: `已打开 ${this.batchTotal} 个标签`, duration: 1600 });
      } else {
        const id: number = this.activeTabId;
        this.batchFallbackTimer = setTimeout(() => {
          this.batchFallbackTimer = -1;
          if (this.batchOpening && this.batchRunId === currentRun && this.activeTabId === id) {
            this.continueBatchOpening(currentRun);
          }
        }, 6000);
      }
    }, 120);
  }

  /** 把关闭的标签放进隐藏池；池满后才解绑并真正释放最老的一个 */
  private retireTab(tab: TabItem | undefined): void {
    if (!tab) { return; }
    this.homeOriginTabIds.delete(tab.id);
    this.dropTabLoading(tab.id);
    const pool: TabItem[] = [...this.retiredTabs, tab];
    // 隐藏池里每个 Web 都持有独立渲染进程；8 个在低内存机器上偏重，缩到 4 个。
    if (pool.length > 4) {
      const evicted: TabItem | undefined = pool.shift();
      this.unbindWebResources(evicted);
    }
    this.retiredTabs = pool;
  }

  private closeTab(id: number): void {
    const closing: TabItem | undefined = this.tabs.find((t: TabItem) => t.id === id);
    if (!closing) { return; }
    this.releaseTabThumbnail(id);
    // v2.60：关闭参与拆分的标签时，双向解除关系；配对标签照常留在标签栏。
    this.unlinkSplit(id);
    // 记录可恢复快照（Ctrl+Shift+T）。固定页/起始页没有实际网址，不记录。
    if (closing.feature.length === 0 && closing.url.length > 0 && !closing.home) {
      const snapshot: ClosedTab = {
        url: closing.url, title: closing.title, home: false, feature: ''
      };
      this.recentlyClosed = [...this.recentlyClosed, snapshot].slice(-30);
    }
    // 绝不在这里销毁 Web 组件：ArkWeb 析构与页面回调的竞态会让整个进程崩溃。
    // 先从可见标签数组移除并切走 active，再把 Web 原样放进隐藏保留池。
    if (this.tabs.length <= 1) {
      const only: TabItem | undefined = this.tabs[0];
      if (only) {
        const newId: number = this.nextTabId++;
        const keepBlank: boolean = this.settings.lastTabBehavior === 'keep';
        const homeTab: TabItem = {
          id: newId,
          title: keepBlank ? '空白页' : '起始页',
          url: keepBlank ? 'about:blank' : '',
          initUrl: keepBlank ? 'about:blank' : HOME_URL,
          home: !keepBlank,
          controller: new webview.WebviewController(),
          feature: ''
        };
        this.activeTabId = newId;
        this.tabs = [homeTab];
        this.addressInput = '';
        this.syncSplitFromActive();
        if (!only.home && only.feature.length === 0) { this.retireTab(only); }
      }
      this.persistSession();
      return;
    }
    const closingIdx: number = this.tabs.findIndex((t: TabItem) => t.id === id);
    const remaining: TabItem[] = this.tabs.filter((t: TabItem) => t.id !== id);
    if (this.activeTabId === id && remaining.length > 0) {
      // Chrome TabStripModel::GetNextExpandedActiveTab：先向右找邻居，再向左找；
      // 若选择「最近使用」，则按 MRU 顺序取第一个仍存在的标签。
      let next: TabItem | undefined = undefined;
      if (this.settings.tabCloseActivation === 'recent') {
        const mru: TabItem[] = remaining.slice().sort((a: TabItem, b: TabItem) =>
          (this.tabLastActive.get(b.id) ?? 0) - (this.tabLastActive.get(a.id) ?? 0));
        next = mru[0];
      }
      if (!next) {
        const right: TabItem | undefined = this.tabs.slice(closingIdx + 1).find(
          (t: TabItem) => remaining.some((r: TabItem) => r.id === t.id));
        const left: TabItem | undefined = this.tabs.slice(0, closingIdx).reverse().find(
          (t: TabItem) => remaining.some((r: TabItem) => r.id === t.id));
        next = right ?? left ?? remaining[0];
      }
      this.activeTabId = next.id;
      this.syncAddressFromActive();
    }
    this.tabs = remaining;
    this.syncSplitFromActive();
    this.retireTab(closing);
    this.persistSession();
  }

  private syncAddressFromActive(): void {
    const tab: TabItem | undefined = this.activeTab();
    this.addressInput = tab ? tab.url : '';
    this.clearSuggestions();
    this.syncLoadingFromTab();
  }

  /** 保存当前所有非起始页标签 URL，供“恢复上次会话”使用 */
  private persistSession(): void {
    if (this.settings.startupMode !== 'restore') { return; }
    const urls: string[] = [];
    for (const t of this.tabs) {
      // 本地文档位于沙箱缓存，重启后可能失效，不写入会话恢复列表
      if (!t.home && t.feature.length === 0 && t.url.length > 0 && t.url !== HOME_URL &&
          !t.url.startsWith('file://')) {
        urls.push(t.url);
      }
    }
    this.store.saveSession(urls);
  }

  /** @require 依赖：应用侧下载并缓存一次，避免网页 CSP 与跨域限制 */
  private async ensureRequire(codeUrl: string): Promise<string> {
    const cached: string | undefined = this.scriptRequireCache.get(codeUrl);
    if (cached !== undefined) { return cached; }
    if (codeUrl.startsWith('data:')) {
      const comma: number = codeUrl.indexOf(',');
      if (comma < 0) { return ''; }
      const raw: string = codeUrl.substring(comma + 1);
      let text: string = raw;
      try { text = decodeURIComponent(raw); } catch (e) { text = raw; }
      this.scriptRequireCache.set(codeUrl, text);
      return text;
    }
    try {
      const req: http.HttpRequest = http.createHttp();
      const resp: http.HttpResponse = await req.request(codeUrl, {
        method: http.RequestMethod.GET,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 10000,
        readTimeout: 15000
      });
      req.destroy();
      if (resp.responseCode >= 400) { return ''; }
      const text: string = String(resp.result);
      if (text.length > 0 && text.length <= 4 * 1024 * 1024) {
        this.scriptRequireCache.set(codeUrl, text);
        return text;
      }
    } catch (e) {
      console.warn(`[scripts] require failed: ${codeUrl}`);
    }
    return '';
  }

  /**
   * 用户脚本 + 浏览器通用钩子。earlyOnly 用于 document-start：
   * onPageBegin 先注入早脚本，onPageEnd 再注入全部脚本；重复注入由 shim 内的 ran 标记挡住。
   */
  private async injectUserScript(onlyTab?: TabItem, onlyController?: webview.WebviewController,
    earlyOnly: boolean = false): Promise<void> {
    const c: webview.WebviewController | undefined = onlyController ?? this.activeController();
    const tab: TabItem | undefined = onlyTab ?? this.activeTab();
    if (!c || !tab || tab.home || tab.feature.length > 0) { return; }
    const url: string = tab.url;

    // 浏览器自身钩子（Esc/F5 兜底、视频倍速兜底），必须在脚本之前就绪。
    try { await c.runJavaScript(this.browserHooksScript()); } catch (e) { /* ignore */ }

    // uBO 元素隐藏规则：网络层拦截由 onInterceptRequest 完成，这里补 CSS 隐藏。
    if (this.settings.blockTrackers) {
      const css: string = uboCosmeticCss(tab.url);
      if (css.length > 0) {
        try { await c.runJavaScript(this.uboStyleScript(css)); } catch (e) { /* ignore */ }
      }
    }

    if (this.scriptPolyfill) {
      try { await c.runJavaScript(polyfillScript()); } catch (e) { /* ignore */ }
    }
    if (!earlyOnly) {
      const legacy: string = this.settings.customScript.trim();
      if (legacy.length > 0) {
        try { await c.runJavaScript(wrapScript(legacy, true)); } catch (e) { /* ignore */ }
      }
    }

    for (const s of this.scripts) {
      if (!s.enabled) { continue; }
      if (earlyOnly && String(s.runAt) !== 'document-start') { continue; }
      if (!scriptMatchesUrl(s, url)) { continue; }
      const reqs: string[] = (s.requires !== undefined ? s.requires : '').split(',');
      for (const u of reqs) {
        if (u.trim().length === 0) { continue; }
        const dep: string = await this.ensureRequire(u.trim());
        if (dep.length === 0) { continue; }
        try { await c.runJavaScript(dep); } catch (e) { /* 单个依赖失败不阻断脚本 */ }
      }
      try { await c.runJavaScript(wrapScriptWithBridge(s.code, s, tab.id)); } catch (e) { /* ignore */ }
    }
  }

  /** 从本地文件安装 .user.js：自动解析头、创建条目并立即启用 */
  private async installScriptFromFile(): Promise<void> {
    const ctx: common.UIAbilityContext | undefined = this.context;
    if (!ctx) { return; }
    const code: string = await pickTextFile(ctx as common.UIAbilityContext,
      ['.user.js', '.js'], 8 * 1024 * 1024);
    if (code.length === 0) {
      promptAction.showToast({ message: '未选择脚本或读取失败', duration: 1800 });
      return;
    }
    const s: UserScript = scriptFromCode(code, newScriptId());
    await this.scriptStore.add(s);
    await this.refreshScripts();
    this.scriptWarning = `已安装并启用：${s.name} · 匹配 ${s.match}`;
    promptAction.showToast({ message: '脚本已安装并启用', duration: 1800 });
  }

  /** 从网址安装：粘贴 .user.js 直链，点击后下载、解析并启用 */
  private async installScriptFromUrl(): Promise<void> {
    const link: string = this.scriptImportText.trim();
    if (!link.startsWith('http://') && !link.startsWith('https://')) {
      this.scriptWarning = '请先在输入框粘贴 http/https 开头的 .user.js 直链。';
      return;
    }
    try {
      const req: http.HttpRequest = http.createHttp();
      const resp: http.HttpResponse = await req.request(link, {
        method: http.RequestMethod.GET,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 10000,
        readTimeout: 15000
      });
      req.destroy();
      if (resp.responseCode >= 400 || String(resp.result).length === 0) {
        this.scriptWarning = '下载失败：HTTP ' + resp.responseCode.toString();
        return;
      }
      const code: string = String(resp.result);
      const s: UserScript = scriptFromCode(code, newScriptId(), link);
      await this.scriptStore.add(s);
      await this.refreshScripts();
      this.scriptImportText = '';
      this.scriptWarning = `已安装并启用：${s.name} · 匹配 ${s.match}`;
      promptAction.showToast({ message: '脚本已安装并启用', duration: 1800 });
    } catch (e) {
      this.scriptWarning = '下载失败：' + String(e);
    }
  }

  /**
   * 识别通用用户脚本安装直链：脚本猫 /scripts/code/<id>/<name>.user.js、
   * GreasyFork /scripts/<id>-<slug>.user.js、油猴中文网、GitHub raw/*.user.js 等。
   */
  private isUserScriptInstallUrl(url: string): boolean {
    if (!url.startsWith('http://') && !url.startsWith('https://')) { return false; }
    const clean: string = url.split('?')[0].split('#')[0];
    return clean.toLowerCase().endsWith('.user.js');
  }

  /** 接管 .user.js 主帧导航：拉源码 → 展示权限确认 → 安装或覆盖更新，不再显示一页源码 */
  private async installScriptFromLink(url: string, tabId: number): Promise<void> {
    if (this.scriptInstallPromptUrl === url) { return; }
    this.scriptInstallPromptUrl = url;
    const closeTempTab = (): void => {
      const live: TabItem | undefined = this.tabs.find((t: TabItem) => t.id === tabId);
      if (live && live.url === url) { this.closeTab(tabId); }
    };
    const clearGuard = (): void => { this.scriptInstallPromptUrl = ''; };
    try {
      const req: http.HttpRequest = http.createHttp();
      const resp: http.HttpResponse = await req.request(url, {
        method: http.RequestMethod.GET,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 12000,
        readTimeout: 18000
      });
      req.destroy();
      if (resp.responseCode >= 400 || String(resp.result).length === 0) {
        promptAction.showToast({ message: '脚本下载失败：HTTP ' + resp.responseCode.toString(), duration: 2200 });
        clearGuard();
        closeTempTab();
        return;
      }
      const fresh: UserScript = scriptFromCode(String(resp.result), newScriptId(), url);
      let existing: UserScript | undefined = undefined;
      for (const s of this.scripts) {
        if (s.name !== fresh.name) { continue; }
        if ((s.namespace ?? '') === (fresh.namespace ?? '')) { existing = s; break; }
      }
      const note: string[] = [
        fresh.name + (fresh.version ? ' v' + fresh.version : ''),
        '匹配：' + fresh.match
      ];
      if ((fresh.grants ?? '').length > 0) { note.push('权限：' + fresh.grants); }
      if ((fresh.connects ?? '').length > 0) { note.push('跨域：' + fresh.connects); }
      if (existing) { note.push('已安装同名脚本，确认后覆盖更新。'); }
      promptAction.showDialog({
        title: existing ? '更新用户脚本' : '安装用户脚本',
        message: note.join('\n'),
        buttons: [
          { text: existing ? '更新并启用' : '安装并启用', color: '#2964D6' },
          { text: '取消', color: '#8A8A8E' }
        ]
      }, (err: BusinessError, data: promptAction.ShowDialogSuccessResponse) => {
        clearGuard();
        closeTempTab();
        if (err || data.index !== 0) { return; }
        const next: UserScript = {
          id: existing ? existing.id : fresh.id,
          name: fresh.name,
          description: fresh.description,
          match: fresh.match,
          code: fresh.code,
          enabled: true,
          runAt: fresh.runAt,
          exclude: fresh.exclude,
          grants: fresh.grants,
          requires: fresh.requires,
          connects: fresh.connects,
          meta: fresh.meta,
          namespace: fresh.namespace,
          version: fresh.version,
          sourceUrl: existing ? (existing.sourceUrl ?? url) : fresh.sourceUrl,
          updateUrl: fresh.updateUrl,
          downloadUrl: fresh.downloadUrl,
          lastCheckAt: Date.now()
        };
        const done = (): void => {
          void this.refreshScripts();
          this.scriptWarning = `已安装并启用：${next.name} · 匹配 ${next.match}`;
          promptAction.showToast({
            message: existing ? '脚本已更新并启用，刷新网页生效' : '脚本已安装并启用，刷新网页生效',
            duration: 1800
          });
        };
        if (existing) {
          void this.scriptStore.update(next).then(done);
        } else {
          void this.scriptStore.add(next).then(done);
        }
      });
    } catch (e) {
      clearGuard();
      closeTempTab();
      this.scriptWarning = '脚本下载失败：' + String(e);
      promptAction.showToast({ message: '脚本下载失败，请检查网络或直链', duration: 2200 });
    }
  }

  /** 拉取远端脚本原文；失败返回空串，不抛异常 interrupt 检查循环 */
  private async fetchRemoteScriptText(url: string): Promise<string> {
    if (!url.startsWith('http://') && !url.startsWith('https://')) { return ''; }
    try {
      const req: http.HttpRequest = http.createHttp();
      const resp: http.HttpResponse = await req.request(url, {
        method: http.RequestMethod.GET,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 8000,
        readTimeout: 12000
      });
      req.destroy();
      if (resp.responseCode >= 400) { return ''; }
      return String(resp.result);
    } catch (e) {
      return '';
    }
  }

  private scriptCheckUrl(s: UserScript): string {
    if (s.downloadUrl && s.downloadUrl.length > 0) { return s.downloadUrl; }
    if (s.updateUrl && s.updateUrl.length > 0) { return s.updateUrl; }
    return s.sourceUrl ?? '';
  }

  private scriptWithCheckTime(s: UserScript, now: number): UserScript {
    return {
      id: s.id, name: s.name, description: s.description, match: s.match, code: s.code,
      enabled: s.enabled, runAt: s.runAt, exclude: s.exclude, grants: s.grants,
      requires: s.requires, connects: s.connects, meta: s.meta,
      namespace: s.namespace, version: s.version, sourceUrl: s.sourceUrl,
      updateUrl: s.updateUrl, downloadUrl: s.downloadUrl, lastCheckAt: now
    };
  }

  /**
   * 脚本自动更新（对齐油猴/脚本猫 @updateURL/@downloadURL + 来源直链重拉）：
   * 冷启动 6 秒后与每 6 小时静默检查一次；仅发现更高 @version 时提示确认覆盖，
   * 绝不静默执行远端代码。返回可更新数量用于脚本管理器角标。
   */
  private async checkScriptUpdates(manual: boolean): Promise<void> {
    if (this.scriptUpdateChecking) { return; }
    const now: number = Date.now();
    const candidates: UserScript[] = [];
    for (const s of this.scripts) {
      if (!s.enabled) { continue; }
      const url: string = this.scriptCheckUrl(s);
      if (url.length === 0 || (!url.startsWith('http://') && !url.startsWith('https://'))) { continue; }
      if (!manual && now - (s.lastCheckAt ?? 0) < 6 * 60 * 60 * 1000) { continue; }
      candidates.push(s);
    }
    if (candidates.length === 0) {
      if (manual) { promptAction.showToast({ message: '没有可检查更新的在线脚本', duration: 1800 }); }
      return;
    }
    this.scriptUpdateChecking = true;
    const updates: ScriptUpdateCandidate[] = [];
    try {
      for (const s of candidates) {
        let checkUrl: string = this.scriptCheckUrl(s);
        let text: string = await this.fetchRemoteScriptText(checkUrl);
        if (text.length === 0) { continue; }
        // @updateURL 可能返回含 downloadURL 的更新元数据 JSON
        if (text.indexOf('==UserScript==') < 0) {
          try {
            const meta: Record<string, Object> = JSON.parse(text) as Record<string, Object>;
            const dl: string = String(meta['downloadURL'] ?? '');
            if (dl.startsWith('http://') || dl.startsWith('https://')) {
              checkUrl = dl;
              text = await this.fetchRemoteScriptText(dl);
            }
          } catch (e) { /* 非脚本也非元数据，跳过 */ }
        }
        if (text.indexOf('==UserScript==') < 0) { continue; }
        const h: ScriptHeader = parseScriptHeader(text);
        if (h.version.length > 0 && compareScriptVersions(h.version, s.version ?? '') > 0) {
          updates.push({ current: s, code: text, header: h, version: h.version });
        }
      }
      for (const s of candidates) {
        await this.scriptStore.update(this.scriptWithCheckTime(s, now));
      }
      await this.refreshScripts();
      this.scriptUpdateAvailable = updates.length;
      if (updates.length === 0) {
        if (manual) { promptAction.showToast({ message: '所有脚本均为最新版本', duration: 1800 }); }
        return;
      }
      const lines: string[] = updates.map((u: ScriptUpdateCandidate) =>
        u.header.name + '  ' + (u.current.version ?? '?') + ' → ' + u.version);
      promptAction.showDialog({
        title: '发现脚本更新',
        message: lines.join('\n') + '\n\n确认后覆盖更新并保留启用状态。',
        buttons: [
          { text: '更新全部', color: '#2964D6' },
          { text: '暂不更新', color: '#8A8A8E' }
        ]
      }, (err: BusinessError, data: promptAction.ShowDialogSuccessResponse) => {
        if (err || data.index !== 0) { return; }
        void this.applyScriptUpdates(updates, now);
      });
    } finally {
      this.scriptUpdateChecking = false;
    }
  }

  private async applyScriptUpdates(updates: ScriptUpdateCandidate[], now: number): Promise<void> {
    for (const u of updates) {
      const s: UserScript = u.current;
      const h: ScriptHeader = u.header;
      const next: UserScript = {
        id: s.id, name: h.name, description: h.description,
        match: h.matches.join(','), code: u.code, enabled: s.enabled,
        runAt: h.runAt, exclude: h.excludes.join(','), grants: h.grants.join(','),
        requires: h.requires.join(','), connects: h.connects.join(','), meta: h.meta,
        namespace: h.namespace, version: h.version, sourceUrl: s.sourceUrl,
        updateUrl: h.updateUrl, downloadUrl: h.downloadUrl, lastCheckAt: now
      };
      await this.scriptStore.update(next);
    }
    await this.refreshScripts();
    this.scriptUpdateAvailable = 0;
    promptAction.showToast({
      message: '已更新 ' + updates.length.toString() + ' 个脚本，刷新网页生效', duration: 2200
    });
  }

  // ---------- 导航 ----------
  private navigate(input: string): void {
    const trimmed: string = input.trim();
    if (trimmed.length === 0) {
      return;
    }
    // v2.43：mailto:/tel:/自定义 scheme 不进搜索框、不塞给 WebView，直接交系统。
    if (this.externalSchemeOf(trimmed).length > 0 && this.openExternalProtocol(trimmed)) {
      return;
    }
    let finalUrl: string = resolveInput(trimmed, this.settings.searchEngine);
    if (finalUrl.length === 0) {
      return;
    }
    // 地址栏直接输入 about:settings 等，等同点击工具栏功能按钮
    if (this.openFeatureFromUrl(finalUrl)) {
      return;
    }
    finalUrl = normalizeMobileUrl(finalUrl);
    // PDF 直链无需 Google Docs Viewer（那个服务在国内常不可达），直接交给 ArkWeb 内置 PDF 渲染
    this.navigateTo(finalUrl);
  }

  // 导航去重：地址栏回车的 onKeyEvent 与 onSubmit 会对同一地址各触发一次，
  // 不去重就会出现「加载两遍 / 白屏 / 卡一下」。同一 URL 在 500ms 内只真正导航一次。
  private lastNavUrl: string = '';
  private lastNavTime: number = 0;

  private navigateTo(url: string, favHint: string = '', bookmarkName: string = ''): void {
    const now: number = Date.now();
    if (url === this.lastNavUrl && now - this.lastNavTime < 500) {
      return;
    }
    this.lastNavUrl = url;
    this.lastNavTime = now;
    const tab: TabItem | undefined = this.activeTab();
    if (!tab) {
      return;
    }
    const idx: number = this.tabs.findIndex((t: TabItem) => t.id === tab.id);
    if (idx < 0) {
      return;
    }
    if (tab.home || tab.feature.length > 0) {
      // 起始页 / 内部功能页 → 网页：这类标签没有绑定的 Web 组件，controller 从未 attach。
      // ArkUI 对数组元素「原地改属性」观测不到，必须整体替换数组并换 id + 新 controller，
      // 才能强制销毁旧视图、真正创建 Web 组件（用 src 首次加载），否则会抛 17100001。
      const newId: number = this.nextTabId++;
      const next: TabItem = {
        id: newId,
        title: titleFromUrl(url),
        url: url,
        initUrl: url,
        home: false,
        controller: new webview.WebviewController(),
        feature: ''
      };
      this.homeOriginTabIds.add(newId);
      const copy: TabItem[] = this.tabs.slice();
      copy[idx] = next;
      this.tabs = copy;
      this.activeTabId = newId;
      this.syncSplitFromActive();
    } else {
      // 网页 → 网页：Web 组件已存在且 controller 已绑定，用 loadUrl 导航。
      // 这里刻意不改 initUrl（src），避免 src 变化触发 Web 组件重建造成双重加载。
      // 关键：必须整体替换 TabItem 并清空 favicon —— 不能原地改 tab.url。
      // 若原地改 url，onPageBegin 里的 clearTabFavicon 比较时 old.url 已是新地址，
      // oldHost===newHost 直接 return，上一站图标残留。
      // 从书签导航时用书签名+书签图标初始化，页面回传的真实标题/favicon 随后覆盖；
      // ForEach key 已包含 title/favicon，变化时强制重绘，不会再停在上一站。
      const isBookmark: boolean = bookmarkName.length > 0;
      const initTitle: string = isBookmark ? bookmarkName : titleFromUrl(url);
      const initFav: string = isBookmark && favHint.startsWith('file://') ? favHint : '';
      const fresh: TabItem = {
        id: tab.id, title: initTitle, url: url, initUrl: tab.initUrl,
        home: false, controller: tab.controller, feature: tab.feature,
        muted: tab.muted, pinned: tab.pinned, favicon: initFav,
        errorInfo: '', referer: tab.referer
      };
      const navCopy: TabItem[] = this.tabs.slice();
      navCopy[idx] = fresh;
      this.tabs = navCopy;
      try {
        tab.controller.loadUrl(url);
      } catch (err) {
        promptAction.showToast({ message: `打开失败：${JSON.stringify(err)}`, duration: 2000 });
      }
    }
    this.addressInput = url;
    if (url.startsWith('http://') || url.startsWith('https://') || url.startsWith('file://')) {
      this.lastWebUrl = url;
    }
    this.panel = 'none';
    this.clearSuggestions();
    this.syncLoadingFromTab(this.activeTabId);
    // 应用该域名记忆的网页缩放（无记忆则 100）
    this.applyZoomForUrl(url);
    this.refreshBookmarkState();
    // 从书签导航：只有本地真实落盘过（file:// uri）的书签图标才作为临时占位；
    // 页面真实 favicon 到点后由 captureTabFavicon 覆盖。
    // 绝不用 faviconUrl() 猜出来的网络 URL 占位——hao123 指向 pos.baidu.com，
    // 猜出来的是百度图标，会把标签染成百度色且再也等不到真实图标覆盖。
    if (favHint.startsWith('file://')) {
      this.applyBookmarkFavicon(this.activeTabId, favHint);
    }
    // 记住这次是书签导航：页面加载完成后用书签标题+图标修正一次（推广跳转页会回传百度元数据）。
  }

  /** 把书签图标写入标签作为临时占位，不锁定；页面 favicon 回调随后会覆盖。 */
  private applyBookmarkFavicon(tabId: number, fav: string): void {
    const i: number = this.tabs.findIndex((t: TabItem) => t.id === tabId);
    if (i < 0) { return; }
    const old: TabItem = this.tabs[i];
    const next: TabItem = {
      id: old.id, title: old.title, url: old.url, initUrl: old.initUrl,
      home: old.home, controller: old.controller, feature: old.feature,
      muted: old.muted, pinned: old.pinned, favicon: fav,
      errorInfo: old.errorInfo, referer: old.referer, splitWithId: old.splitWithId
    };
    const copy: TabItem[] = this.tabs.slice();
    copy[i] = next;
    this.tabs = copy;
  }

  /**
   * 空心星挖空层用的颜色 = 星标按钮此刻透出的底色。
   * 用双层实心星挖空做空心时，内层必须和按钮背景同色，否则会看到一圈脏边。
   */
  private starCutoutColor(): string {
    if (this.omniBtnHover === 'star') { return this.chromeUi().BG_HOVER; }
    if (this.addressFocused) { return this.chromeUi().SURFACE; }
    return this.chromeUi().BG;
  }

  /** Web 回调闭包持有的是创建时的旧 TabItem，原地改 title 观测不到；按 id 实时替换数组元素。 */
  private setTabTitle(tabId: number, title: string): void {
    if (title.length === 0) { return; }
    const i: number = this.tabs.findIndex((t: TabItem) => t.id === tabId);
    if (i < 0) { return; }
    const old: TabItem = this.tabs[i];
    if (old.title === title) { return; }
    const next: TabItem = {
      id: old.id, title: title, url: old.url, initUrl: old.initUrl,
      home: old.home, controller: old.controller, feature: old.feature,
      muted: old.muted, pinned: old.pinned, favicon: old.favicon,
      errorInfo: old.errorInfo, referer: old.referer, splitWithId: old.splitWithId
    };
    const copy: TabItem[] = this.tabs.slice();
    copy[i] = next;
    this.tabs = copy;
    // 真实标题晚于 onPageEnd 到达时回填历史：否则历史里存的是 URL 派生的临时名，
    // 地址栏联想候选就只显示网址、看不到「百度一下，你就知道」这类站点真实名称。
    if (!old.home && old.feature.length === 0 && old.url.length > 0 &&
        old.url !== title) {
      const urls: string[] = [old.url];
      if (old.initUrl.length > 0 && old.initUrl !== old.url) { urls.push(old.initUrl); }
      Promise.all(urls.map((u: string) => this.store.updateHistoryTitle(u, title)))
        .then(() => { return this.store.getHistory(); })
        .then((list: HistoryEntry[]) => {
          this.historyList = list;
        }).catch(() => {});
    }
    if (tabId === this.splitPartnerId) { this.splitTitle = title; }
  }

  /** 开发者工具：记录网页 console 日志，按标签隔离，最多 300 条 */
  private recordDevLog(tabId: number, msg: ConsoleMessage): void {
    const levelNum: number = msg.getMessageLevel();
    const levels: string[] = ['debug', 'error', 'info', 'log', 'warn'];
    const level: string = levelNum >= 0 && levelNum < levels.length
      ? levels[levelNum] : 'log';
    const now: Date = new Date();
    const time: string = now.getHours().toString().padStart(2, '0') + ':' +
      now.getMinutes().toString().padStart(2, '0') + ':' +
      now.getSeconds().toString().padStart(2, '0');
    const entry: DevConsoleLog = {
      time: time, level: level, message: msg.getMessage(),
      source: msg.getSourceId(), line: msg.getLineNumber(), tabId: tabId
    };
    const next: DevConsoleLog[] = [...this.devLogs, entry];
    this.devLogs = next.length > 300 ? next.slice(next.length - 300) : next;
  }

  private devTargetTab(): TabItem | undefined {
    return this.tabs.find((t: TabItem) => t.id === this.devTargetTabId &&
      !t.home && t.feature.length === 0);
  }

  private devActiveTitle(): string {
    const t: TabItem | undefined = this.devTargetTab();
    return t ? t.title : '（请先打开一个网页标签，再从工具菜单进入开发者工具）';
  }

  private devActiveUrl(): string {
    const t: TabItem | undefined = this.devTargetTab();
    return t ? t.url : '—';
  }

  private devUserAgent(): string {
    return resolveUserAgent(this.settings);
  }

  private devCookieSummary(): string {
    const t: TabItem | undefined = this.devTargetTab();
    if (!t || t.url.length === 0 || t.url.startsWith('about:')) { return '—'; }
    try {
      const raw: string = webview.WebCookieManager.getCookie(t.url);
      if (raw.length === 0) { return '无 Cookie'; }
      const count: number = raw.split(';').filter((s: string) => s.trim().length > 0).length;
      return count.toString() + ' 项：' + raw.substring(0, 80) + (raw.length > 80 ? '…' : '');
    } catch (e) {
      return '读取失败';
    }
  }

  private devVisibleLogs(): DevConsoleLog[] {
    const t: TabItem | undefined = this.activeTab();
    if (!t || t.feature !== 'devtools') { return this.devLogs; }
    // 只显示网页标签的日志（开发者工具页自身不产生日志），按时间倒序便于看最新。
    return this.devLogs.slice().reverse();
  }

  private devLevelColor(level: string): string {
    if (level === 'error') { return '#D93025'; }
    if (level === 'warn') { return '#F9AB00'; }
    if (level === 'info') { return '#1A73E8'; }
    return '#5F6368';
  }

  /** 开发者工具：从目标网页采集一组基础信息，逐项展示 */
  private devCollectInfo(): void {
    const tab: TabItem | undefined = this.devTargetTab();
    if (!tab) { this.devInfoLines = ['请先打开一个网页标签，再从工具菜单进入开发者工具']; return; }
    const c: webview.WebviewController | undefined = tab.controller;
    if (!c) { return; }
    const js: string = '(function(){var o={};' +
      'o.title=document.title;o.url=location.href;o.charset=document.characterSet;' +
      'o.ua=navigator.userAgent;' +
      'o.lang=document.documentElement.lang||"(未声明)";o.ready=document.readyState;' +
      'o.nodes=document.getElementsByTagName("*").length;o.links=document.links.length;' +
      'o.images=document.images.length;o.scripts=document.scripts.length;' +
      'o.styles=document.styleSheets.length;o.forms=document.forms.length;' +
      'o.viewport=innerWidth+" × "+innerHeight;o.screen=screen.width+" × "+screen.height;' +
      'o.dpr=String(devicePixelRatio);o.cookies=document.cookie?document.cookie.split(";").length:0;' +
      'try{o.local=Object.keys(localStorage).length;}catch(e){o.local="受限";}' +
      'try{o.session=Object.keys(sessionStorage).length;}catch(e){o.session="受限";}' +
      'var nav=performance.getEntriesByType("navigation")[0];' +
      'o.load=nav?Math.round(nav.loadEventEnd)+" ms":"—";' +
      'o.domready=nav?Math.round(nav.domContentLoadedEventEnd)+" ms":"—";' +
      'o.resources=performance.getEntriesByType("resource").length;' +
      'return JSON.stringify(o);})()';
    try {
      c.runJavaScript(js).then((raw: string) => {
        // ArkWeb 对字符串返回值会再做一层或多层 JSON 序列化，必须反复解包到 object。
        const obj: Record<string, Object> = this.parseJsObject(raw);
        const labels: string[] = ['标题', '网址', '字符编码', '用户代理', '页面语言', '文档状态',
          'DOM 节点', '链接', '图片', '脚本', '样式表', '表单', '视口', '屏幕',
          '像素比', 'Cookie 项', '本地存储项', '会话存储项', '页面加载', 'DOM 就绪', '资源请求'];
        const keys: string[] = ['title', 'url', 'charset', 'ua', 'lang', 'ready', 'nodes', 'links',
          'images', 'scripts', 'styles', 'forms', 'viewport', 'screen', 'dpr', 'cookies',
          'local', 'session', 'load', 'domready', 'resources'];
        const lines: string[] = [];
        for (let i = 0; i < keys.length; i++) {
          const v: string = obj[keys[i]] === undefined ? '—' : String(obj[keys[i]]);
          lines.push(labels[i] + '|' + v);
        }
        this.devInfoLines = lines;
      }).catch(() => { this.devInfoLines = ['采集失败：无法读取页面信息']; });
      // Network：页面侧 PerformanceResourceTiming（真实请求类型、耗时、传输大小）
      const netJs: string =
        '(function(){try{var a=performance.getEntriesByType("resource")||[];var o=[];' +
        'for(var i=0;i<a.length&&i<60;i++){var e=a[i];o.push((e.initiatorType||"other")+"|"+' +
        'String(e.name||"").slice(0,140)+"|"+Math.round(e.duration)+" ms|"+' +
        'Math.round((e.transferSize||0)/1024)+" KB");}return JSON.stringify(o);}catch(e){return "[]";}})()';
      c.runJavaScript(netJs).then((raw: string) => {
        const arr: Object[] = this.parseJsArray(raw);
        const out: string[] = [];
        for (const item of arr) { out.push(String(item)); }
        this.devNetworkLines = out;
      }).catch(() => { this.devNetworkLines = []; });
      // Elements：DOM 结构摘要（跳过 script/style，最多 80 个节点）
      const domJs: string =
        '(function(){try{var a=document.getElementsByTagName("*");var o=[];' +
        'for(var i=0;i<a.length&&o.length<80;i++){var el=a[i];' +
        'if(el.tagName==="SCRIPT"||el.tagName==="STYLE")continue;' +
        'var id=el.id?("#"+el.id):"";var cl=(typeof el.className==="string"&&el.className.trim())?' +
        '("."+el.className.trim().split(/\\s+/).slice(0,2).join(".")):"";' +
        'o.push(el.tagName.toLowerCase()+id+cl);}return JSON.stringify(o);}catch(e){return "[]";}})()';
      c.runJavaScript(domJs).then((raw: string) => {
        const arr: Object[] = this.parseJsArray(raw);
        const out: string[] = [];
        for (const item of arr) { out.push(String(item)); }
        this.devDomLines = out;
      }).catch(() => { this.devDomLines = []; });
      // Application：localStorage / sessionStorage
      const stJs: string =
        '(function(){try{var o=[];var ls=Object.keys(localStorage);' +
        'for(var i=0;i<ls.length&&i<25;i++){o.push("localStorage|"+ls[i]+"|"+String(localStorage.getItem(ls[i])).slice(0,120));}' +
        'var ss=Object.keys(sessionStorage);' +
        'for(var j=0;j<ss.length&&j<15;j++){o.push("sessionStorage|"+ss[j]+"|"+String(sessionStorage.getItem(ss[j])).slice(0,120));}' +
        'return JSON.stringify(o);}catch(e){return "[]";}})()';
      c.runJavaScript(stJs).then((raw: string) => {
        const arr: Object[] = this.parseJsArray(raw);
        const out: string[] = [];
        for (const item of arr) { out.push(String(item)); }
        this.devStorageLines = out;
      }).catch(() => { this.devStorageLines = []; });
    } catch (e) {
      this.devInfoLines = ['采集失败：目标标签尚未加载完成'];
    }
  }

  /** 开发者工具：在指定网页执行一段 JS，把返回值/错误显示出来 */
  private devRunJs(): void {
    const tab: TabItem | undefined = this.devTargetTab();
    if (!tab || this.devJsInput.trim().length === 0) {
      this.devJsOutput = '请先打开网页标签，再从工具菜单进入开发者工具，并输入有效的表达式';
      return;
    }
    const c: webview.WebviewController | undefined = tab.controller;
    if (!c) { this.devJsOutput = '当前页没有可用的 Web 控制器'; return; }
    try {
      c.runJavaScript(this.devJsInput).then((r: string) => {
        this.devJsOutput = r === undefined || r === null ? '(无返回值)' : r;
      }).catch((e: BusinessError) => {
        this.devJsOutput = '执行失败：' + (e.message ?? JSON.stringify(e));
      });
    } catch (e) {
      this.devJsOutput = '执行失败：目标标签尚未加载完成';
    }
  }

  /** 从起始页直接点进的网页在 Web 历史栈为空时，同一标签恢复为起始页（旧 Web 移入保留池，不析构） */
  private backToHomeTab(old: TabItem): void {
    const idx: number = this.tabs.findIndex((t: TabItem) => t.id === old.id);
    if (idx < 0) { return; }
    this.homeOriginTabIds.delete(old.id);
    this.retireTab(old);
    const newId: number = this.nextTabId++;
    const homeTab: TabItem = {
      id: newId, title: '起始页', url: '', initUrl: HOME_URL,
      home: true, controller: new webview.WebviewController(), feature: ''
    };
    const copy: TabItem[] = this.tabs.slice();
    copy[idx] = homeTab;
    this.tabs = copy;
    this.activeTabId = newId;
    this.addressInput = '';
    this.syncSplitFromActive();
    this.clearHomeSuggestions();
    this.syncLoadingFromTab(newId);
    this.canGoBack = false;
    this.canGoForward = false;
    this.persistSession();
  }

  private goBack(): void {
    // v2.59：拆分态焦点在右时，后退作用于右侧窗格
    const c: webview.WebviewController | undefined =
      (this.splitActive && this.splitFocus === 'right') ? this.splitController() : this.activeController();
    if (c) {
      let hasWebHistory: boolean = false;
      try { hasWebHistory = c.accessBackward(); } catch (err) { /* ignore */ }
      const active: TabItem | undefined = this.activeTab();
      if (!hasWebHistory && active && this.homeOriginTabIds.has(active.id)) {
        this.homeOriginTabIds.delete(active.id);
        this.backToHomeTab(active);
        return;
      }
      try { c.backward(); } catch (err) { /* ignore */ }
      setTimeout(() => { this.refreshNavButtons(); }, 120);
    }
  }

  private goForward(): void {
    const c: webview.WebviewController | undefined =
      (this.splitActive && this.splitFocus === 'right') ? this.splitController() : this.activeController();
    if (c) {
      try { c.forward(); } catch (err) { /* ignore */ }
      setTimeout(() => { this.refreshNavButtons(); }, 120);
    }
  }

  /** 刷新地址栏星标收藏态：当前页是否已收藏决定空心/实心 + 颜色 */
  private async refreshBookmarkState(): Promise<void> {
    const tab: TabItem | undefined = this.activeTab();
    if (!tab || tab.url.length === 0 || tab.feature.length > 0 || tab.home) {
      this.currentBookmarked = false;
      return;
    }
    try {
      this.currentBookmarked = await this.store.isBookmarked(tab.url);
    } catch (err) {
      this.currentBookmarked = false;
    }
  }

  /** 统一刷新前进/后退按钮可用态：切标签、导航结束、返回/前进后都要调用。 */
  private refreshNavButtons(): void {
    const c: webview.WebviewController | undefined =
      (this.splitActive && this.splitFocus === 'right') ? this.splitController() : this.activeController();
    if (!c) {
      this.canGoBack = false;
      this.canGoForward = false;
      return;
    }
    try {
      const active: TabItem | undefined = this.activeTab();
      this.canGoBack = c.accessBackward() || (active !== undefined && this.homeOriginTabIds.has(active.id));
      this.canGoForward = c.accessForward();
    } catch (err) {
      this.canGoBack = false;
      this.canGoForward = false;
    }
  }

  // ---------- 标签页右键菜单操作 ----------
  /** 关闭除指定标签外的所有标签（固定标签保留，仿 Chrome） */
  private closeOtherTabs(id: number): void {
    const keep: TabItem[] = this.tabs.filter((t: TabItem) => t.id === id || t.pinned === true);
    if (keep.length === this.tabs.length) { return; }
    const removed: TabItem[] = this.tabs.filter((t: TabItem) => t.id !== id && t.pinned !== true);
    for (const t of removed) { this.unlinkSplit(t.id); this.retireTab(t); }
    this.tabs = keep;
    this.activeTabId = id;
    this.syncAddressFromActive();
    this.syncSplitFromActive();
    this.scrollActiveTabIntoView();
    this.persistSession();
  }

  /** 关闭指定标签右侧的所有标签 */
  private closeTabsToRight(id: number): void {
    const idx: number = this.tabs.findIndex((t: TabItem) => t.id === id);
    if (idx < 0) { return; }
    const removed: TabItem[] = this.tabs.slice(idx + 1);
    if (removed.length === 0) { return; }
    for (const t of removed) { this.unlinkSplit(t.id); this.retireTab(t); }
    this.tabs = this.tabs.slice(0, idx + 1);
    if (this.tabs.findIndex((t: TabItem) => t.id === this.activeTabId) < 0) {
      this.activeTabId = id;
      this.syncAddressFromActive();
    }
    this.syncSplitFromActive();
    this.persistSession();
  }

  /** 切换标签静音：用 JS 把网页内所有音视频元素静音/恢复 */
  private toggleTabMute(id: number): void {
    const tab: TabItem | undefined = this.tabs.find((t: TabItem) => t.id === id);
    if (!tab || tab.home || tab.feature.length > 0) { return; }
    const next: boolean = tab.muted !== true;
    tab.muted = next;
    const js: string = next
      ? '(function(){var m=document.querySelectorAll("video,audio");for(var i=0;i<m.length;i++){m[i].muted=true;m[i].setAttribute("data-kh-muted","1");m[i].addEventListener("play",function(){this.muted=true;});}})();'
      : '(function(){var m=document.querySelectorAll("video,audio[data-kh-muted]");for(var i=0;i<m.length;i++){m[i].muted=false;m[i].removeAttribute("data-kh-muted");}})();';
    try { tab.controller.runJavaScript(js).catch(() => {}); } catch (e) { /* ignore */ }
    promptAction.showToast({ message: next ? '已静音此标签' : '已取消静音', duration: 1200 });
  }

  /** 固定/取消固定标签：固定后缩小显示且不显示关闭按钮 */
  private toggleTabPin(id: number): void {
    const tab: TabItem | undefined = this.tabs.find((t: TabItem) => t.id === id);
    if (!tab) { return; }
    tab.pinned = tab.pinned !== true;
    promptAction.showToast({ message: tab.pinned ? '已固定标签' : '已取消固定', duration: 1200 });
  }

  /** 复制标签网址 */
  private copyTabUrl(id: number): void {
    const tab: TabItem | undefined = this.tabs.find((t: TabItem) => t.id === id);
    if (!tab) { return; }
    const link: string = tab.url.length > 0 ? tab.url : tab.initUrl;
    if (link.length > 0 && !tab.home) { this.copyText(link); }
  }

  /** 在新窗口打开标签网址 */
  private openTabInNewWindow(id: number): void {
    const tab: TabItem | undefined = this.tabs.find((t: TabItem) => t.id === id);
    if (!tab) { return; }
    const link: string = tab.url.length > 0 ? tab.url : tab.initUrl;
    if (link.length === 0 || tab.home) { return; }
    this.startNewWindowWithUrl(link, this.incognitoWindow);
  }

  /** 当前标签的域名，用于按站点记忆缩放 */
  private currentHost(): string {
    const tab: TabItem | undefined = this.activeTab();
    if (!tab || tab.home || tab.feature.length > 0) { return ''; }
    return urlHost(tab.url);
  }

  /** 解析 runJavaScript 返回的缩放值：ArkWeb 会做一层或多层 JSON 序列化 */
  private parseZoomScale(raw: string): number {
    let cur: string = raw;
    for (let i: number = 0; i < 4; i++) {
      const t: string = cur.trim();
      if (t.length === 0) { return -1; }
      const direct: number = Number(t);
      if (!isNaN(direct) && isFinite(direct)) { return direct; }
      try {
        const parsed: Object = JSON.parse(cur) as Object;
        if (typeof parsed === 'number') { return parsed as number; }
        if (typeof parsed === 'string') { cur = parsed as string; continue; }
        return -1;
      } catch (e) {
        return -1;
      }
    }
    return -1;
  }

  /**
   * 统一提交缩放百分比：过滤页面切换瞬间 visualViewport.scale 偶发的异常大倍率
   * （例如先报 5.0 被 clamp 成 500%，随后又回到真实值）。非用户主动触发的大幅跳变
   * 必须连续两次读数稳定（间隔 ≥180ms）才采纳；主动 +/-/Ctrl+滚轮 走 allowJump=true。
   */
  private commitZoomPercent(pct: number, allowJump: boolean = false): number {
    const clamped: number = Math.max(25, Math.min(500, Math.round(pct)));
    if (clamped === this.zoomPercent) {
      this.zoomCandidatePct = -1;
      return this.zoomPercent;
    }
    const now: number = Date.now();
    if (Math.abs(clamped - this.zoomPercent) > 40 && !allowJump) {
      if (this.zoomCandidatePct === clamped && now - this.zoomCandidateAt >= 180) {
        this.zoomCandidatePct = -1;
      } else {
        this.zoomCandidatePct = clamped;
        this.zoomCandidateAt = now;
        return this.zoomPercent;
      }
    }
    this.zoomCandidatePct = -1;
    this.zoomPercent = clamped;
    if (this.pendingZoomPct < 0) {
      const host: string = this.currentHost();
      if (host.length > 0) { this.zoomByHost.set(host, clamped); }
    }
    return clamped;
  }

  /**
   * 对齐 Chrome ZoomController::GetZoomPercent：读取页面真实缩放。
   * ArkWeb 官方明确「网页内容宽度会限制缩小比例」，zoom(<1) 会被内核最小
   * page scale 卡在 1.0（表现为工具显示 90% 但画面仍是 100%）。
   * 因此统一由应用以 CSS 根元素 zoom 接管（等价于 Chrome 的 layout zoom，
   * 双向 25%~500% 均真实生效），并从 getComputedStyle(html).zoom 读回真值。
   */
  private syncZoomFromController(c: webview.WebviewController): Promise<number> {
    const js: string =
      '(function(){try{var z=parseFloat(getComputedStyle(document.body||document.documentElement).zoom||"1");' +
      'var v=(window.visualViewport?window.visualViewport.scale:1);' +
      'return String((isFinite(z)&&z>0?z:1)*v);}catch(e){return "1";}})()';
    try {
      return c.runJavaScript(js).then((raw: string) => {
        const factor: number = this.parseZoomScale(raw);
        if (factor <= 0 || !isFinite(factor)) { return this.zoomPercent; }
        return this.commitZoomPercent(factor * 100, this.pendingZoomPct >= 0);
      }).catch(() => this.zoomPercent);
    } catch (e) {
      return Promise.resolve(this.zoomPercent);
    }
  }

  /** 动态读取当前活动网页的真实缩放（工具栏/菜单/放大镜共用同一数据源） */
  private syncZoomFromPage(): Promise<number> {
    const tab: TabItem | undefined = this.activeTab();
    if (!tab || tab.home || tab.feature.length > 0) { return Promise.resolve(100); }
    const c: webview.WebviewController | undefined = this.activeController();
    if (!c) { return Promise.resolve(this.zoomPercent); }
    return this.syncZoomFromController(c);
  }

  /** 对齐 Chrome ZoomBubbleView：缩放时弹出，2.2 秒无变化自动收起 */
  private showZoomBubble(): void {
    if (this.zoomBubbleTimer >= 0) {
      clearTimeout(this.zoomBubbleTimer);
      this.zoomBubbleTimer = -1;
    }
    this.zoomBubbleVisible = true;
    this.zoomBubbleTimer = setTimeout(() => {
      this.zoomBubbleVisible = false;
      this.zoomBubbleTimer = -1;
    }, 2200);
  }

  /** 与媒体状态/下载进度同样的动态轮询：任何缩放来源（含 Ctrl+滚轮）都能被感知 */
  private startZoomWatch(): void {
    if (this.zoomWatchTimer < 0) {
      this.zoomWatchTimer = setInterval(() => {
        if (this.zoomReading) { return; }
        this.zoomReading = true;
        this.syncZoomFromPage().then(() => { this.zoomReading = false; })
          .catch(() => { this.zoomReading = false; });
      }, 350);
    }
  }

  private scheduleZoomSync(delay: number): void {
    setTimeout(() => { this.syncZoomFromPage(); }, delay);
  }

  /** Chromium PageZoom::Zoom 的预设档位步进（允许从任意非预设值进入下一档） */
  private nextZoomPreset(currentPct: number, direction: number): number {
    const presets: number[] = CHROME_ZOOM_PRESETS;
    if (direction < 0) {
      for (let i: number = presets.length - 1; i >= 0; i--) {
        if (presets[i] <= currentPct - 1) { return presets[i]; }
      }
      return presets[0];
    }
    for (let i: number = 0; i < presets.length; i++) {
      if (presets[i] >= currentPct + 1) { return presets[i]; }
    }
    return presets[presets.length - 1];
  }

  /** 对单个内核写入真实 CSS 根缩放（含 localStorage 记忆，页面重载时首帧即恢复） */
  private applyCssZoomTo(c: webview.WebviewController | undefined, pct: number): void {
    if (!c) { return; }
    const factor: number = Math.max(0.25, Math.min(5, pct / 100));
    const js: string =
      '(function(){try{var z=' + factor.toFixed(4) + ';' +
      'document.documentElement.style.setProperty("zoom",String(z),"important");' +
      'if(document.body)document.body.style.setProperty("zoom",String(z),"important");' +
      'try{localStorage.setItem("__khZoomPct","' + Math.round(pct) + '");}catch(e){}}catch(e){}})()';
    try { c.runJavaScript(js); } catch (e) { /* 页面尚未 attach */ }
  }

  /** 应用真实缩放：CSS 根 zoom 双向生效，不受 ArkWeb min page scale 限制 */
  private applyPageZoom(targetPct: number, currentPct: number): void {
    if (Math.abs(targetPct - currentPct) < 1) { return; }
    this.applyCssZoomTo(this.activeController(), targetPct);
    this.applyCssZoomTo(this.splitController(), targetPct);
  }

  /** 工具栏 +/-、Ctrl+/-、Ctrl+滚轮、缩放气泡统一入口 */
  private adjustZoom(delta: number, reset: boolean = false): void {
    // 以应用维护的当前档位为基准：异步 syncZoomFromPage 在连续缩放时可能读回旧值，
    // 导致缩小被算成错误相对倍率（表现为值变动但页面没缩小，甚至弹回）。
    const current: number = this.zoomPercent;
    const target: number = reset ? 100 : this.nextZoomPreset(current, delta);
    this.zoomCandidatePct = -1;
    if (Math.abs(target - current) >= 1) {
      this.applyPageZoom(target, current);
      this.zoomPercent = target;
      const host: string = this.currentHost();
      if (host.length > 0) { this.zoomByHost.set(host, target); }
    }
    this.scheduleZoomSync(300);
    this.showZoomBubble();
  }

  /** 切站/切标签时记下该域名记忆的缩放，页面就绪后按真实值应用 */
  private applyZoomForUrl(url: string): void {
    const host: string = urlHost(url);
    const remembered: number | undefined = host.length > 0 ? this.zoomByHost.get(host) : undefined;
    this.pendingZoomPct = remembered ?? 100;
  }

  /** 页面加载完成或激活已有标签后应用记忆缩放（pendingZoomPct 由 applyZoomForUrl 设置） */
  private applyPendingZoom(tab: TabItem, c: webview.WebviewController): void {
    const target: number = this.pendingZoomPct;
    this.pendingZoomPct = -1;
    if (target < 0 || tab.id !== this.activeTabId || tab.home || tab.feature.length > 0) { return; }
    this.applyCssZoomTo(c, target);
    setTimeout(() => { this.syncZoomFromController(c); }, 180);
  }

  /** Ctrl+Tab / Ctrl+Shift+Tab 在标签间循环切换 */
  private switchTabByOffset(offset: number): void {
    if (this.tabs.length <= 1) { return; }
    const idx: number = this.tabs.findIndex((t: TabItem) => t.id === this.activeTabId);
    if (idx < 0) { return; }
    const next: number = (idx + offset + this.tabs.length) % this.tabs.length;
    this.activateTab(this.tabs[next].id);
  }

  /** 恢复最近关闭的标签（Ctrl+Shift+T） */
  private restoreLastTab(): void {
    const snap: ClosedTab | undefined = this.recentlyClosed.pop();
    if (!snap) {
      promptAction.showToast({ message: '没有可恢复的标签', duration: 1200 });
      return;
    }
    this.recentlyClosed = this.recentlyClosed.slice();
    this.addTab(snap.url, snap.home);
    promptAction.showToast({ message: '已恢复标签', duration: 1200 });
  }

  private refresh(): void {
    // v2.59：拆分态焦点在右时只刷新右侧窗格
    if (this.splitActive && this.splitFocus === 'right') {
      const peer: TabItem | undefined = this.partnerTab();
      if (peer) {
        const rc: webview.WebviewController = peer.controller;
        const rt: string = peer.url.length > 0 ? peer.url : peer.initUrl;
        try { rc.refresh(); } catch (e) { try { if (rt.length > 0) { rc.loadUrl(rt); } } catch (e2) { /* ignore */ } }
        return;
      }
    }
    const tab: TabItem | undefined = this.activeTab();
    if (!tab || tab.feature.length > 0 || tab.home) { return; }
    const c: webview.WebviewController = tab.controller;
    const target: string = tab.url.length > 0 ? tab.url : tab.initUrl;
    this.markTabLoading(tab.id, true);
    try {
      c.refresh();
    } catch (err) {
      // 控制器尚未 attach 时 refresh() 会抛 17100001，退回显式 loadUrl。
      try { if (target.length > 0) { c.loadUrl(target); } } catch (e) { /* ignore */ }
    }
    // 隐藏标签切回来后如果仍未完成加载，补一次导航，避免白屏一直挂着。
    setTimeout(() => {
      if (tab.id === this.activeTabId && this.loadedTabIds.indexOf(tab.id) < 0 && target.length > 0) {
        try { c.loadUrl(target); } catch (e) { /* ignore */ }
      }
    }, 700);
  }

  private stopLoading(): void {
    const c: webview.WebviewController | undefined =
      (this.splitActive && this.splitFocus === 'right') ? this.splitController() : this.activeController();
    if (c) {
      try { c.stop(); } catch (err) { /* ignore */ }
    }
    // stop() 不保证触发 onPageEnd，显式收回当前标签的进度条，避免一直转圈。
    this.markTabLoading(this.activeTabId, false);
  }

  // ---------- 书签 / 历史 ----------
  /**
   * 收藏当前页。
   * 旧实现只写扁平索引 bookmarks，不写树 bookmarkTree；而书签栏和书签管理器都读树，
   * 所以用户点★后「收藏夹里看不到」。现在同时写树并落到主文件夹（找不到就放根目录）。
   */
  private async toggleBookmark(): Promise<void> {
    const tab: TabItem | undefined = this.activeTab();
    if (!tab || tab.url.length === 0 || tab.feature.length > 0 || tab.home) {
      promptAction.showToast({ message: '当前页面无法收藏', duration: 1500 });
      return;
    }
    const exists: boolean = await this.store.isBookmarked(tab.url);
    if (exists) {
      await this.store.removeBookmark(tab.url);
      this.bmRemoveByUrl(tab.url, this.bookmarkTree);
      await this.store.saveBookmarkTree(this.bookmarkTree);
      this.bookmarks = await this.store.getBookmarks();
      this.currentBookmarked = false;
      promptAction.showToast({ message: '已取消收藏', duration: 1500 });
    } else {
      // 不再静默塞进默认文件夹：先让用户选「全部书签」或指定文件夹。
      const host: string = urlHost(tab.url);
      const ctx: common.UIAbilityContext | undefined = this.context;
      this.bmPendingTitle = tab.title.length > 0 ? tab.title : titleFromUrl(tab.url);
      this.bmPendingUrl = tab.url;
      this.bmPendingFavicon = ctx && host.length > 0 ? savedFaviconPath(ctx, host) : '';
      this.bmSaveTargetId = '__root__';
      this.bmShowSavePicker = true;
    }
  }

  /** 按用户选中的文件夹落盘新收藏（弹窗里的名称/网址允许直接改） */
  private async bmConfirmSave(): Promise<void> {
    const name: string = this.bmPendingTitle.trim();
    const originalUrl: string = this.bmPendingUrl;
    const url: string = this.bmPendingUrl.trim();
    if (name.length === 0) {
      promptAction.showToast({ message: '请输入书签名称', duration: 1400 });
      return;
    }
    if (url.length === 0) {
      promptAction.showToast({ message: '请输入书签网址', duration: 1400 });
      return;
    }
    if (url !== originalUrl) { this.bmPendingFavicon = ''; }
    const node: BookmarkNode = {
      id: 'bm_' + Date.now().toString(),
      name: name,
      kind: 'link', url: url, children: [], collapsed: false
    };
    if (this.bmPendingFavicon.length > 0) { node.favicon = this.bmPendingFavicon; }
    let targetList: BookmarkNode[] = this.bookmarkTree;
    let destName: string = '全部书签';
    if (this.bmSaveTargetId !== '__root__') {
      const folder: BookmarkNode | undefined = this.bmFind(this.bmSaveTargetId, this.bookmarkTree);
      if (folder && folder.kind === 'folder') {
        targetList = folder.children;
        destName = folder.name;
      }
    }
    targetList.push(node);
    await this.store.saveBookmarkTree(this.bookmarkTree);
    this.bookmarks = await this.store.getBookmarks();
    this.bmShowSavePicker = false;
    this.bmPendingTitle = '';
    this.bmPendingUrl = '';
    this.currentBookmarked = true;
    promptAction.showToast({ message: `已收藏到「${destName}」`, duration: 1800 });
  }

  /** 按 URL 从书签树删除（取消收藏时用） */
  private bmRemoveByUrl(url: string, nodes: BookmarkNode[]): void {
    for (let i: number = nodes.length - 1; i >= 0; i--) {
      const node: BookmarkNode = nodes[i];
      if (node.kind === 'link' && node.url === url) {
        nodes.splice(i, 1);
      } else if (node.kind === 'folder') {
        this.bmRemoveByUrl(url, node.children);
      }
    }
  }

  private lastTypedNav: boolean = false;

  private async recordHistory(url: string, title: string): Promise<void> {
    if (this.settings.incognito || url.length === 0 || url.startsWith('about:')) {
      return;
    }
    const typed: boolean = this.lastTypedNav;
    this.lastTypedNav = false;
    await this.store.addHistory({ title: title, url: url, timestamp: Date.now() }, typed);
    this.historyList = await this.store.getHistory();
  }

  /** 打开一个内部功能标签。对齐 Chromium：指向 chrome://settings 等内部页面时
   *  一律以新前台标签打开（Browser::OpenURL + NEW_FOREGROUND_TAB），不会去复用
   *  之前已打开的同名内部标签；地址栏显示 about:xxx，标签标题显示中文名。
   *  v2.78.0 前会 findIndex 复用旧标签并 activateTab，与 Chrome 行为不符，已移除。 */
  private async openFeatureTab(name: string): Promise<void> {
    if (!isFeature(name)) { return; }
    // 开发者工具以独立标签打开，记录打开前的网页标签，JS 执行与 Cookie 针对它。
    if (name === 'devtools') {
      const before: TabItem | undefined = this.activeTab();
      this.devTargetTabId = before && !before.home && before.feature.length === 0
        ? before.id : -1;
    }
    const id: number = this.nextTabId++;
    const featureTab: TabItem = {
      id: id,
      title: featureTitle(name),
      url: featureUrl(name),
      initUrl: HOME_URL,
      home: false,
      controller: new webview.WebviewController(),
      feature: name
    };
    // 与 Chrome / addTab 一致：内部页也插在当前标签右侧（或末尾），不复用旧标签。
    const nextTabs: TabItem[] = this.tabs.slice();
    const activeIdx: number = nextTabs.findIndex((t: TabItem) => t.id === this.activeTabId);
    const insertAt: number = (this.settings.newTabAfterCurrent && activeIdx >= 0)
      ? activeIdx + 1 : nextTabs.length;
    nextTabs.splice(insertAt, 0, featureTab);
    this.tabs = nextTabs;
    this.activeTabId = id;
    this.syncSplitFromActive();
    this.addressInput = featureTab.url;
    this.panel = 'none';
    this.extPopupVisible = false;
    this.clearSuggestions();
    // 功能页没有 Web 回调，若不重置，上一个网页的进度条会残留在这里。
    this.syncLoadingFromTab(id);
    setTimeout(() => { this.scrollActiveTabIntoView(); }, 60);
    await this.prepareFeatureData(name);
    if (name === 'devtools') { this.devCollectInfo(); }
    // 功能页渲染完成后抓取真实组件快照，悬停卡片反映真实内容而非假骨架。
    setTimeout(() => {
      const cur: TabItem | undefined = this.activeTab();
      if (cur && cur.feature === name) { this.captureTabThumbnail(cur); }
    }, 350);
    this.persistSession();
  }

  /** 切换标签：同步地址栏，关闭浮层，并按需刷新功能页数据 */
  private activateTab(id: number, fromWheel: boolean = false): void {
    const tab: TabItem | undefined = this.tabs.find((t: TabItem) => t.id === id);
    if (!tab) { return; }
    // v2.46：切换前先采一次当前标签的媒体状态——此刻它仍 Visible、内核状态真实。
    // 若等隐藏后再采，onInactive 挂起媒体会得到 PAUSED、误判为「没在播」而停播。
    this.refreshMediaPlayingTabs();
    // 手动点击切标签后重置滚轮手势状态；滚轮自身触发的切换保留手势状态，
    // 让同一次 BEGIN/UPDATE/END 只计一格。两种情况都必须保留 tabWheelAt 节流，
    // 否则连续切换会互相清零节流时间，出现「连滚很多下突然快速跳一串」。
    if (!fromWheel) {
      this.tabWheelGestureActive = false;
      this.tabWheelGestureSum = 0;
      this.tabWheelGestureEvents = 0;
      this.tabWheelGestureSwitched = 0;
    }
    // Chromium ThumbnailTabHelper：趁即将离开的标签仍 Visible，抓取最近一帧缓存，
    // 悬停卡片直接展示，不必等 hover 时才启动快照。
    const leavingTab: TabItem | undefined = this.activeTab();
    if (leavingTab && leavingTab.id !== id) { this.captureTabThumbnail(leavingTab); }
    // 切到开发者工具标签时，把刚离开的网页标签设为采集目标。
    if (tab.feature === 'devtools') {
      const leaving: TabItem | undefined = this.activeTab();
      if (leaving && !leaving.home && leaving.feature.length === 0) {
        this.devTargetTabId = leaving.id;
      }
    }
    this.activeTabId = tab.id;
    // 记住最近访问的网页地址：打开设置等功能页时，站点设置仍需知道「刚才那个网站」
    if (!tab.home && tab.feature.length === 0 && tab.url.length > 0) {
      this.lastWebUrl = tab.url;
    }
    if (this.isPdfTab(tab)) { this.schedulePdfThumbnail(tab); }
    // v2.60：拆分关系按标签走。切到没拆过的标签自动单窗格；切回拆过的标签恢复双窗格。
    this.syncSplitFromActive();
    // 省内存模式：切回被冻结的标签 → 重新加载内容。
    if (this.frozenTabIds.has(tab.id) && !tab.home && tab.feature.length === 0 && tab.url.length > 0) {
      this.frozenTabIds.delete(tab.id);
      const reloadUrl: string = tab.url;
      setTimeout(() => {
        try {
          const c: webview.WebviewController | undefined = this.tabs.find(
            (t: TabItem) => t.id === id)?.controller;
          c?.loadUrl(reloadUrl);
        } catch (e) { /* ignore */ }
      }, 60);
    }
    this.tabLastActive.set(tab.id, Date.now());
    this.addressInput = tab.url;
    this.panel = 'none';
    this.extPopupVisible = false;
    this.ctxVisible = false;
    this.clearSuggestions();
    this.zoomBubbleVisible = false;
    this.syncLoadingFromTab(tab.id);
    this.refreshNavButtons();
    this.refreshBookmarkState();
    if (tab.feature.length > 0) {
      this.prepareFeatureData(tab.feature);
      if (tab.feature === 'devtools') {
        setTimeout(() => { this.devCollectInfo(); }, 60);
      }
    } else if (!tab.home && tab.url.length > 0) {
      // 切回该站点时恢复它记忆的缩放级别
      this.applyZoomForUrl(tab.url);
      this.applyPendingZoom(tab, tab.controller);
    }
    setTimeout(() => { this.scrollActiveTabIntoView(); }, 50);
    // 新激活标签（尤其起始页/内部功能页）渲染完成后补抓一次真实缩略图。
    setTimeout(() => {
      const cur: TabItem | undefined = this.tabs.find((t: TabItem) => t.id === id);
      if (cur && cur.id === this.activeTabId) { this.captureTabThumbnail(cur); }
    }, 280);
    // 批量打开时前面的标签在隐藏状态下可能没完成加载，切回来补一次。
    if (!tab.home && tab.feature.length === 0 && tab.url.length > 0 &&
        this.loadedTabIds.indexOf(tab.id) < 0) {
      setTimeout(() => {
        if (tab.id === this.activeTabId && this.loadedTabIds.indexOf(tab.id) < 0) {
          try { tab.controller.loadUrl(tab.url); } catch (e) { /* ignore */ }
        }
      }, 90);
    }
  }

  /** 功能标签打开/激活时加载最新数据 */
  private async prepareFeatureData(name: string): Promise<void> {
    if (name === 'bookmarks') {
      this.bookmarks = await this.store.getBookmarks();
      this.bookmarkTree = await this.store.getBookmarkTree();
    } else if (name === 'history') {
      this.historyList = await this.store.getHistory();
    } else if (name === 'downloads') {
      await this.refreshDownloads();
    } else if (name === 'scripts') {
      this.scripts = await this.scriptStore.list();
      this.scriptPolyfill = await this.scriptStore.isPolyfillEnabled();
    } else if (name === 'passwords') {
      await this.refreshCredentials();
    } else if (name === 'settings') {
      await this.refreshCredentials();
      await this.refreshScripts();
      this.scriptPolyfill = await this.scriptStore.isPolyfillEnabled();
    } else if (name === 'extensions') {
      this.cefRefreshStatus();
      this.cefRefreshSnapshot();
    }
  }

  /** 兼容旧调用（快捷键等）：统一改为打开功能标签 */
  private async openPanel(name: string): Promise<void> {
    await this.openFeatureTab(name);
  }

  /** 工具栏/快捷键统一入口：打开历史记录独立标签，进入时自动刷新列表 */
  private async openHistory(): Promise<void> {
    await this.openFeatureTab('history');
  }

  private clearHistory(): void {
    this.confirmDestructive('清空历史记录',
      '将删除全部浏览历史，此操作不可撤销。确定继续吗？', () => {
      this.doClearHistory();
    });
  }

  private async doClearHistory(): Promise<void> {
    await this.store.clearHistory();
    this.historyList = [];
    promptAction.showToast({ message: '历史已清空', duration: 1500 });
  }

  // ---------- v2.58 历史记录页：按日期/网站分组、搜索、多选删除 ----------

  /** 历史列表按当前搜索词与分组模式过滤后返回；分组逻辑在 build 之外完成，避免 @Builder 内 const。 */
  private filteredHistory(): HistoryEntry[] {
    const q: string = this.historyQuery.trim().toLowerCase();
    if (q.length === 0) { return this.historyList; }
    return this.historyList.filter((h: HistoryEntry) =>
      h.title.toLowerCase().indexOf(q) >= 0 || h.url.toLowerCase().indexOf(q) >= 0);
  }

  /** 把历史条目按日期（今天/昨天/具体日期）或网站域名分组。 */
  private groupHistory(items: HistoryEntry[]): HistoryGroup[] {
    const groups: HistoryGroup[] = [];
    if (this.historyGroupMode === 'site') {
      // 按网站：域名 → 条目，出现顺序即首次访问顺序（historyList 本身按时间倒序）。
      for (const h of items) {
        const host: string = urlHost(h.url);
        let g: HistoryGroup | undefined = groups.find((x: HistoryGroup) => x.label === host);
        if (!g) {
          g = { label: host, items: [] };
          groups.push(g);
        }
        g.items.push(h);
      }
      return groups;
    }
    // 按日期：今天 / 昨天 / YYYY 年 M 月 D 日
    const now: Date = new Date();
    const todayStart: number = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime();
    const yesterdayStart: number = todayStart - 86400000;
    for (const h of items) {
      const dayStart: number = new Date(h.timestamp).setHours(0, 0, 0, 0);
      let label: string;
      if (dayStart === todayStart) {
        label = '今天';
      } else if (dayStart === yesterdayStart) {
        label = '昨天';
      } else {
        const d: Date = new Date(h.timestamp);
        label = d.getFullYear().toString() + ' 年 ' + (d.getMonth() + 1).toString() + ' 月 ' +
          d.getDate().toString() + ' 日';
      }
      let g: HistoryGroup | undefined = groups.find((x: HistoryGroup) => x.label === label);
      if (!g) {
        g = { label: label, items: [] };
        groups.push(g);
      }
      g.items.push(h);
    }
    return groups;
  }

  /** 历史条目的 HH:mm 时间 */
  private historyTime(ts: number): string {
    const d: Date = new Date(ts);
    const hh: string = (d.getHours() < 10 ? '0' : '') + d.getHours().toString();
    const mm: string = (d.getMinutes() < 10 ? '0' : '') + d.getMinutes().toString();
    return hh + ':' + mm;
  }

  /** 当前域名下所有已记录历史（用于「按网站筛选」下拉） */
  private historyHosts(): string[] {
    const hosts: string[] = [];
    for (const h of this.historyList) {
      const host: string = urlHost(h.url);
      if (host.length > 0 && hosts.indexOf(host) < 0) { hosts.push(host); }
    }
    return hosts;
  }

  private historyDeleting: boolean = false;

  private async historyDeleteUrls(urls: string[]): Promise<void> {
    // 防重入：多选/单条删除连续触发时，避免并发读写 preferences 把 UI 线程卡死。
    if (urls.length === 0 || this.historyDeleting) { return; }
    this.historyDeleting = true;
    try {
      await this.store.deleteHistoryUrls(urls);
      this.historyList = await this.store.getHistory();
      const removed: string[] = urls.slice();
      this.historySelectedUrls = this.historySelectedUrls.filter((u: string) => removed.indexOf(u) < 0);
      this.historySelecting = false;
      promptAction.showToast({ message: '已删除 ' + removed.length.toString() + ' 条历史记录', duration: 1400 });
    } finally {
      this.historyDeleting = false;
    }
  }

  private historyToggleSelected(url: string): void {
    const idx: number = this.historySelectedUrls.indexOf(url);
    const next: string[] = this.historySelectedUrls.slice();
    if (idx >= 0) { next.splice(idx, 1); } else { next.push(url); }
    this.historySelectedUrls = next;
  }

  /** 右键菜单动作：新标签打开 */
  private historyCtxOpenNewTab(): void {
    const t: HistoryCtxTarget = this.historyCtxTarget;
    if (t.url.length > 0) { this.addTab(t.url, false); }
  }

  /** 右键菜单动作：拆分视图打开（对齐 Chrome「在拆分视图中打开链接」） */
  private historyCtxOpenSplit(): void {
    const t: HistoryCtxTarget = this.historyCtxTarget;
    this.openSplitWith(t.url);
  }

  /** 右键菜单动作：复制链接地址 */
  private historyCtxCopyLink(): void {
    const t: HistoryCtxTarget = this.historyCtxTarget;
    if (t.url.length > 0) { this.copyText(t.url); }
  }

  /** 右键菜单动作：新标签打开（与上面同语义，独立入口便于文案） */
  private historyCtxOpenTab(): void {
    this.historyCtxOpenNewTab();
  }

  /** 右键菜单动作：删除这一条 */
  private async historyCtxDeleteOne(): Promise<void> {
    const t: HistoryCtxTarget = this.historyCtxTarget;
    await this.historyDeleteUrls([t.url]);
  }

  // ---------- 页内查找（真实黄底高亮） ----------
  /**
   * 起始页/功能标签没有挂载 Web 组件，其 controller 从未 attach。
   * 对它调 runJavaScript 会同步抛 17100001（.catch 抓不到同步异常）导致整个应用闪退——
   * 这正是"点右上角查找按钮就崩溃"的根因。查找只针对真实网页标签。
   */
  private findableController(): webview.WebviewController | undefined {
    const tab: TabItem | undefined = this.activeTab();
    if (!tab || tab.home || tab.feature.length > 0) { return undefined; }
    return tab.controller;
  }

  /** 安全注入：同步 try 兜住未 attach 的控制器，异步 catch 兜住脚本错误。 */
  private safeRunJs(c: webview.WebviewController, script: string,
    onResult?: (r: string) => void): void {
    try {
      const p: Promise<string> = c.runJavaScript(script) as Promise<string>;
      if (onResult) {
        p.then((r: string) => { onResult(r); }).catch(() => {});
      } else {
        p.catch(() => {});
      }
    } catch (e) {
      this.findEngineReady = false;
      this.findMatches = 0;
      this.findCurrent = 0;
    }
  }

  private openFindBar(): void {
    this.panel = 'find';
    this.findText = '';
    this.findMatches = 0;
    this.findCurrent = 0;
    this.findEngineReady = false;
    const c: webview.WebviewController | undefined = this.findableController();
    if (!c) {
      promptAction.showToast({ message: '请先打开一个网页再使用页内查找', duration: 1600 });
      return;
    }
    this.safeRunJs(c, findEngineScript(), (r: string) => {
      this.findEngineReady = r.indexOf('ready') >= 0;
    });
  }

  private closeFindBar(): void {
    const c: webview.WebviewController | undefined = this.findableController();
    if (c && this.findEngineReady) {
      this.safeRunJs(c, findClearScript());
    }
    this.findEngineReady = false;
    this.findText = '';
    this.findMatches = 0;
    this.panel = 'none';
  }

  private parseFindResult(raw: string): void {
    try {
      const obj: Record<string, Object> = JSON.parse(raw) as Record<string, Object>;
      this.findMatches = Number(obj['count'] ?? 0);
      this.findCurrent = Number(obj['current'] ?? -1) + 1;
    } catch (err) {
      this.findMatches = 0;
      this.findCurrent = 0;
    }
  }

  private doFind(): void {
    const c: webview.WebviewController | undefined = this.findableController();
    if (!c || !this.findEngineReady || this.findText.length === 0) {
      this.findMatches = 0;
      this.findCurrent = 0;
      return;
    }
    this.safeRunJs(c, findMarkScript(JSON.stringify(this.findText)), (result: string) => {
      this.parseFindResult(result);
    });
  }

  private findNext(delta: number): void {
    const c: webview.WebviewController | undefined = this.findableController();
    if (!c || !this.findEngineReady || this.findText.length === 0) { return; }
    this.safeRunJs(c, findNextScript(delta), (r: string) => { this.parseFindResult(r); });
  }

  private escapeJs(s: string): string {
    return s.replace(/\\/g, '\\\\').replace(/"/g, '\\"').replace(/\n/g, '');
  }

  // ---------- 地址栏联想 ----------
  /**
   * 从拖入地址栏的 DragEvent 中提取 URL。
   * ArkWeb 拖链接时按 H5 标准带 text/uri-list / text/plain / text/html，
   * UDMF 侧分别表现为 HYPERLINK（有 url 字段）与 PLAIN_TEXT（textContent）。
   * 只要拿到 http(s) 地址即可，其余（纯文本、HTML 片段）忽略。
   */
  private urlFromDrag(event: DragEvent): string {
    try {
      const data: udc.UnifiedData = event.getData();
      if (!data) { return ''; }
      const records: udc.UnifiedRecord[] = data.getRecords();
      for (let i = 0; i < records.length; i++) {
        const rec: udc.UnifiedRecord = records[i];
        const type: string = rec.getType();
        if (type === uniformTypeDescriptor.UniformDataType.HYPERLINK) {
          const link: unifiedDataChannel.Hyperlink = rec as unifiedDataChannel.Hyperlink;
          if (link.url && /^https?:\/\//i.test(link.url.trim())) { return link.url.trim(); }
        } else if (type === uniformTypeDescriptor.UniformDataType.PLAIN_TEXT) {
          const text: unifiedDataChannel.PlainText = rec as unifiedDataChannel.PlainText;
          const v: string = (text.textContent ?? '').trim();
          if (/^https?:\/\//i.test(v)) { return v; }
        }
      }
    } catch (e) { /* 拖拽数据格式不支持时静默忽略 */ }
    return '';
  }

  /**
   * v2.43：借鉴 Chromium 158 的 ExternalProtocolAdapter。
   * 只把非浏览器内部协议（mailto/tel/自定义 scheme）交给系统，避免 WebView 白屏。
   */
  private externalSchemeOf(url: string): string {
    const sep: number = url.indexOf(':');
    if (sep <= 0) { return ''; }
    const scheme: string = url.substring(0, sep).toLowerCase();
    const internal: string[] = ['http', 'https', 'about', 'data', 'blob', 'javascript',
      'file', 'ws', 'wss', 'ftp', 'view-source', 'chrome-extension', 'moz-extension', 'khpack'];
    if (internal.indexOf(scheme) >= 0) { return ''; }
    if (!/^[a-z][a-z0-9+.-]*$/.test(scheme)) { return ''; }
    return scheme;
  }

  /** 用 Want(viewData) 甩给系统；失败时按 Chromium 做法尝试 market_referrer 跳应用市场。 */
  private openExternalProtocol(url: string): boolean {
    const ctx: common.UIAbilityContext | undefined = this.context;
    if (this.externalSchemeOf(url).length === 0 || !ctx) { return false; }
    ctx.startAbility({ action: 'ohos.want.action.viewData', uri: url }).catch(() => {
      let referrer: string = '';
      const hashAt: number = url.indexOf('#');
      if (hashAt >= 0) {
        const payload = url.substring(hashAt + 1).match(/want;(.*?);end/);
        if (payload && payload[1]) {
          const pairs: string[] = payload[1].split(';');
          for (let i = 0; i < pairs.length; i++) {
            if (pairs[i].startsWith('S.market_referrer=')) {
              try {
                const decoded: string = decodeURIComponent(
                  pairs[i].substring('S.market_referrer='.length));
                if (decoded.startsWith('store://')) { referrer = decoded; }
              } catch (e) { /* 忽略非法 referrer */ }
              break;
            }
          }
        }
      }
      if (referrer.length > 0) {
        ctx.startAbility({ action: 'ohos.want.action.viewData', uri: referrer })
          .catch(() => {
            promptAction.showToast({ message: '没有应用可以打开此链接', duration: 1800 });
          });
      } else {
        promptAction.showToast({ message: '没有应用可以打开此链接', duration: 1800 });
      }
    });
    return true;
  }

  /**
   * v2.43：借鉴 Chromium 158 的 DragDropAdapter，接收系统拖入的文件。
   * ArkWeb 没有内核级拖放桥接，这里做可落地的部分：文件落在网页区 → 新标签打开。
   */
  private handleDroppedFiles(event: DragEvent): void {
    try {
      const data: udc.UnifiedData = event.getData();
      if (!data) { return; }
      const records: udc.UnifiedRecord[] = data.getRecords();
      let opened: number = 0;
      for (let i = 0; i < records.length; i++) {
        const rec: udc.UnifiedRecord = records[i];
        const type: string = rec.getType();
        if (type === uniformTypeDescriptor.UniformDataType.FILE_URI ||
          type === uniformTypeDescriptor.UniformDataType.FILE) {
          const fileRec: unifiedDataChannel.File = rec as unifiedDataChannel.File;
          const uri: string = fileRec.uri ?? '';
          if (uri.length === 0) { continue; }
          const target: string = uri.startsWith('file://') ? uri : 'file://' + uri;
          this.addTab(target, false);
          opened++;
        }
      }
      if (opened > 0) {
        promptAction.showToast({ message: '已在新标签打开 ' + opened.toString() + ' 个文件', duration: 1500 });
      }
    } catch (e) { /* 拖入数据不是文件时静默忽略 */ }
  }

  /** 地址栏输入时生成历史 / 书签建议，全部来自本地真实数据。 */
  // v2.47 预加载：地址栏联想 DNS 预连接 + 悬停预取，均带去重节流避免每次键入都发请求。
  private lastPreconnectUrl: string = '';
  private lastPreconnectTime: number = 0;
  private omniInlineSeq: number = 0;
  private homeInlineSeq: number = 0;
  private lastPrefetchUrl: string = '';
  private lastPrefetchTime: number = 0;

  /** v2.47：联想命中网址时预解析 DNS + 预连接（静态 API，不依赖 controller）。 */
  private preconnectForSuggestions(hits: SuggestionItem[]): void {
    let target: string = '';
    for (const s of hits) {
      if (s.kind !== 'search' && s.value.indexOf('http') === 0) { target = s.value; break; }
    }
    if (target.length === 0 || target === this.lastPreconnectUrl) { return; }
    const now: number = Date.now();
    if (now - this.lastPreconnectTime < 1500) { return; }
    this.lastPreconnectUrl = target;
    this.lastPreconnectTime = now;
    try { webview.WebviewController.prepareForPageLoad(target, true, 2); } catch (e) { /* 平台不支持时静默 */ }
  }

  /**
   * 对齐 Chromium 的推测性预连接（Speculative Preconnect）：
   * 页面加载完成后提前与当前站点及含 <input type=file> 表单的 action 源建立 TCP/TLS 连接，
   * 用户点上传时直接复用已握手连接，避免上传前才做 DNS+TCP+TLS 造成明显慢于 Chrome。
   */
  private preconnectOrigins: Set<string> = new Set<string>();
  private preconnectOrigin(raw: string, sockets: number): void {
    const m: RegExpExecArray | null = /^(https?:\/\/[^/?#]+)/i.exec(raw.trim());
    if (!m) { return; }
    const origin: string = m[1].toLowerCase() + '/';
    if (this.preconnectOrigins.has(origin)) { return; }
    this.preconnectOrigins.add(origin);
    if (this.preconnectOrigins.size > 40) { this.preconnectOrigins.clear(); }
    try { webview.WebviewController.prepareForPageLoad(origin, true, sockets); } catch (e) { /* 平台不支持 */ }
  }

  private preconnectForPage(tab: TabItem, c: webview.WebviewController): void {
    if (tab.home || tab.feature.length > 0 || tab.url.length === 0) { return; }
    this.preconnectOrigin(tab.url, 4);
    const js: string =
      '(function(){try{var a=[];var fs=document.forms||[];for(var i=0;i<fs.length&&i<10;i++){' +
      'var f=fs[i];if(!f||!f.action)continue;' +
      'if(f.querySelector&&f.querySelector("input[type=file]"))a.push(String(f.action));' +
      '}return a.slice(0,4).join("\\n");}catch(e){return "";}})()';
    try {
      c.runJavaScript(js).then((raw: string) => {
        const acts: string[] = raw.split('\n');
        for (const a of acts) { this.preconnectOrigin(a, 4); }
      }).catch(() => {});
    } catch (e) { /* 页面尚未 attach */ }
  }

  /** v2.47：悬停联想项时预取页面资源（不执行 JS、不渲染），点击后首屏更快。 */
  private prefetchSuggestion(s: SuggestionItem): void {
    if (s.kind === 'search' || s.value.indexOf('http') !== 0) { return; }
    const now: number = Date.now();
    if (s.value === this.lastPrefetchUrl && now - this.lastPrefetchTime < 5000) { return; }
    const tab: TabItem | undefined = this.activeTab();
    if (!tab || tab.home || tab.feature.length > 0) { return; }
    this.lastPrefetchUrl = s.value;
    this.lastPrefetchTime = now;
    try { tab.controller.prefetchPage(s.value); } catch (e) { /* controller 未 attach 时静默 */ }
  }

  /** Chrome Omnibox 的地址展示形式：去掉默认 https 与末尾斜杠，about: 保持原样。 */
  private omniDisplayUrl(url: string): string {
    if (url.startsWith('about:')) { return url; }
    let v: string = url;
    if (v.toLowerCase().startsWith('https://')) { v = v.substring(8); }
    else if (v.toLowerCase().startsWith('http://')) { v = v.substring(7); }
    if (v.length > 1 && v.endsWith('/')) { v = v.substring(0, v.length - 1); }
    // Chrome 的 FormatUrl 默认省略 www.，内联补全也因此能从 "ch" 补到 "chat.deepseek.com"。
    if (v.toLowerCase().startsWith('www.')) { v = v.substring(4); }
    return v;
  }

  /**
   * Chromium ScoredHistoryMatch::GetRecencyScore 的衰减表：
   * 0~4 天 1.00，5~14 天 0.70~1.00，15~31 天 0.50~0.70，
   * 32~90 天 0.30~0.50，91~365 天 0.10~0.30。
   */
  private chromeRecencyScore(daysAgo: number): number {
    if (daysAgo <= 4) { return 1.0; }
    if (daysAgo <= 14) { return (70 + (14 - daysAgo) * 30 / 10) / 100; }
    if (daysAgo <= 31) { return (50 + (31 - daysAgo) * 20 / 17) / 100; }
    if (daysAgo <= 90) { return (30 + (90 - daysAgo) * 20 / 59) / 100; }
    return Math.max(0.1, (10 + (365 - daysAgo) * 10 / 275) / 100);
  }

  /**
   * 逐项对齐 Chromium components/omnibox/browser/scored_history_match.cc：
   * 1) GetTopicalityScore：同一 term 只取最高匹配区，不重复累加——
   *    host 词边界 +10、host 词中 +2、path 词边界 +8、CGI 查询 +5、title 前 10 词词边界 +8；
   *    TLD 与 scheme 默认不计分；term_score→topicality：0.1*s (s<10)，否则 1+2.25*log10(0.1*s)。
   * 2) GetFrequency：typed visit 权重 20、普通 visit 权重 1（书签 max(value, bookmark_value_=1)），
   *    最多计 10 次，乘以 recency 后按 visits.size() * summed / 10 归一化。
   *    本工程只存最后访问时间，故用最后一次访问的 recency 近似逐次 recency。
   * 3) GetFinalRelevancyScore：intermediate=topicality×frequency 分段线性映射到 [0,1399]。
   * 4) HUP-like 保底（HistoryURLProvider：kScoreForBestInlineableResult=1413 /
   *    kBaseScoreForNonInlineableResult=900）：仅 can_inline_ 时生效，
   *    promote_to_inline = typed_count>1 || (IsHostOnly() && typed_count==1)。
   * 分值与 Chromium 同量纲，直接和 BookmarkProvider 的 1200 档位比较。
   */
  private historyMatchScore(url: string, title: string, timestamp: number, kw: string,
    visitCount: number = 0, typedCount: number = 0, bookmarked: boolean = false,
    canInline: boolean = false): number {
    if (kw.length === 0) { return 0; }
    const u: string = url.toLowerCase();
    const t: string = title.toLowerCase();
    const h: string = urlHost(url).toLowerCase().replace(/^www\./, '');
    const pathIdx: number = u.indexOf('/', u.indexOf('://') + 3);
    const qIdx: number = u.search(/[?#]/);
    const lastDot: number = h.lastIndexOf('.');
    // GetTopicalityScore：每个 term 只记一次，取最高分区
    let termScore: number = 0;
    const hIdx: number = h.indexOf(kw);
    if (hIdx === 0 && (h.length === kw.length || h.charAt(kw.length) === '.')) {
      termScore = 10; // host 起始词边界
    } else if (hIdx > 0 && h.charAt(hIdx - 1) === '.' &&
        (hIdx + kw.length === h.length || h.charAt(hIdx + kw.length) === '.')) {
      termScore = 10; // 子域词边界
    } else if (hIdx > 0 && (lastDot < 0 || hIdx + kw.length < lastDot)) {
      termScore = 2; // host 词中（TLD 段默认不计分）
    }
    const uIdx: number = u.indexOf(kw);
    if (uIdx >= 0) {
      if (qIdx > 0 && uIdx > qIdx) { termScore = Math.max(termScore, 5); }
      else if (pathIdx > 0 && uIdx > pathIdx) { termScore = Math.max(termScore, 8); }
    }
    // Chromium title 匹配必须词边界且只算前 10 词；中文标题按起始/分隔符为边界
    const tIdx: number = t.indexOf(kw);
    if (tIdx >= 0 && (tIdx === 0 || /[\s\-_|·:：/]/.test(t.charAt(tIdx - 1)))) {
      termScore = Math.max(termScore, 8);
    }
    if (termScore === 0) { return 0; }
    const capped: number = Math.min(termScore, 29);
    const topicality: number = capped < 10 ? 0.1 * capped : 1 + 2.25 * Math.log10(0.1 * capped);

    const days: number = Math.max(0, Math.floor((Date.now() - timestamp) / 86400000));
    const recency: number = this.chromeRecencyScore(days);
    const n: number = Math.min(10, Math.max(1, visitCount));
    const typedN: number = Math.min(n, Math.max(0, typedCount));
    const perVisit: number = bookmarked ? 1 : 1; // bookmark_value_ 默认 1，typed visit 仍取 20
    const summed: number = (typedN * 20 + (n - typedN) * perVisit) * recency;
    const frequency: number = visitCount * summed / 10;

    const intermediate: number = topicality * frequency;
    let score: number;
    if (intermediate <= 1) {
      score = 400 + (600 - 400) / 1.5 * intermediate;
    } else if (intermediate <= 12) {
      score = 600 + (1300 - 600) / (12 - 1.5) * (intermediate - 1.5);
    } else {
      score = Math.min(1399, 1300 + (1399 - 1300) / (20 - 12) * (intermediate - 12));
    }
    if (canInline) {
      const hostOnly: boolean = (pathIdx < 0 || pathIdx === u.length - 1) && qIdx < 0;
      const promote: boolean = typedCount > 1 || (hostOnly && typedCount === 1);
      score = Math.max(score, promote ? 1413 : 900 + (hostOnly ? 1 : 0));
    }
    return Math.round(score);
  }

  /**
   * 联想候选标题只显示历史里真实保存的页面标题；
   * 没有真实标题（旧记录只有域名派生名）时如实显示网址，不做站点名猜测。
   */
  private omniTitle(storedTitle: string, url: string, display: string): string {
    if (storedTitle.length === 0 || storedTitle === display ||
        storedTitle === titleFromUrl(url) || storedTitle === url) {
      return display;
    }
    return storedTitle;
  }

  private omniItem(kind: string, title: string, detail: string, value: string,
    typed: string, display: string, matched: number, inlineFrom: number): SuggestionItem {
    return { kind: kind, title: title, detail: detail, value: value, typed: typed,
      display: display, matched: matched, inlineFrom: inlineFrom };
  }

  /** Chrome BuiltinProvider：输入 scheme 前缀即列出内置页，about: 继续按名字前缀过滤。 */
  private builtinCandidates(typed: string): SuggestionItem[] {
    const low: string = typed.toLowerCase();
    const names: string[] = ['history', 'settings', 'bookmarks', 'changelog'];
    const labels: string[] = ['历史记录', '设置', '书签管理器', '更新日志'];
    const result: SuggestionItem[] = [];
    const schemePrefix: boolean = 'about:'.startsWith(low);
    const namePart: string = low.startsWith('about:') ? low.substring('about:'.length) : low;
    for (let i = 0; i < names.length; i++) {
      // Chrome 除了 scheme 前缀（ch → chrome://）还会按内置页名字前缀给候选；
      // 本项目 scheme 是 about:，所以用名字前缀补上，否则输入 ch 永远看不到内置页。
      if (!schemePrefix && !(namePart.length > 0 && names[i].startsWith(namePart))) { continue; }
      const url: string = 'about:' + names[i];
      result.push(this.omniItem('builtin', labels[i], url, url, typed, url, typed.length, -1));
    }
    return result;
  }

  /**
   * 对齐 Chromium AutocompleteResult::SortAndCull + FindTopMatch：
   * 第 0 行是 relevance 最高且可默认的导航项；搜索行紧随其后（用用户真正敲下的前缀）；
   * 历史/书签按打分递减；scheme 前缀时再补内置页；按目标 URL 去重，总数上限 8。
   */
  private buildOmniboxCandidates(typedInput: string): OmniboxCandidates {
    const typed: string = typedInput.trim();
    const kw: string = typed.toLowerCase();
    const items: SuggestionItem[] = [];
    const seen: Set<string> = new Set<string>();
    let inlineText: string = typed;
    let inlineFrom: number = -1;
    if (typed.length === 0) {
      return { items: items, inlineText: inlineText, inlineFrom: inlineFrom };
    }

    const hasScheme: boolean = /^https?:\/\//i.test(typed) || typed.startsWith('about:') ||
      typed.startsWith('file://');
    const looksUrl: boolean = hasScheme ||
      (/^[^\s]+\.[^\s]{2,}(\/|$|\?|#)/.test(typed) || /^localhost(:\d+)?(\/|$)/.test(typed));

    // Chromium InMemoryURLIndex：同一 URL 合并书签与历史信号，绝不伪造 visitCount/typedCount。
    const bookmarkUrls: Set<string> = new Set<string>();
    const merged: Map<string, MergedOmniboxEntry> = new Map<string, MergedOmniboxEntry>();
    for (const b of this.bookmarks) {
      bookmarkUrls.add(b.url);
      const item: MergedOmniboxEntry = {
        entry: { title: b.title, url: b.url, timestamp: Date.now(),
          visitCount: 0, typedCount: 0 }, bookmarked: true
      };
      merged.set(b.url, item);
    }
    for (const h of this.historyList) {
      const prev: MergedOmniboxEntry | undefined = merged.get(h.url);
      const item: MergedOmniboxEntry = {
        entry: { title: prev && prev.entry.title.length > 0 ? prev.entry.title : h.title,
          url: h.url, timestamp: h.timestamp, visitCount: h.visitCount ?? 1,
          typedCount: h.typedCount ?? 0 },
        bookmarked: prev ? prev.bookmarked : false
      };
      merged.set(h.url, item);
    }
    const scored: ScoredHistory[] = [];
    merged.forEach((rec: MergedOmniboxEntry, url: string) => {
      const e: HistoryEntry = rec.entry;
      const display: string = this.omniDisplayUrl(url);
      const host: string = urlHost(url).toLowerCase().replace(/^www\./, '');
      // can_inline_：输入是展示 URL 的连续前缀且命中 host 前缀
      const canInline: boolean = display.toLowerCase().startsWith(kw) &&
        (host === kw || host.startsWith(kw));
      const base: number = this.historyMatchScore(url, e.title, e.timestamp, kw,
        e.visitCount ?? 0, e.typedCount ?? 0, rec.bookmarked, canInline);
      // Chromium BookmarkProvider：书签最低 1200 档，仍低于可内联历史的 1413 与高频历史的 1399
      const score: number = rec.bookmarked ? Math.max(base, 1200) : base;
      if (score > 0) { scored.push({ entry: e, score: score }); }
    });
    // Chromium MatchScoreGreater 平局顺序：typed_count>0 → visit_count → last_visit → URL 稳定序
    scored.sort((a: ScoredHistory, b: ScoredHistory) => {
      if (a.score !== b.score) { return b.score - a.score; }
      const at: number = a.entry.typedCount ?? 0;
      const bt: number = b.entry.typedCount ?? 0;
      if ((at > 0) !== (bt > 0)) { return at > 0 ? -1 : 1; }
      if (at !== bt) { return bt - at; }
      const av: number = a.entry.visitCount ?? 1;
      const bv: number = b.entry.visitCount ?? 1;
      if (av !== bv) { return bv - av; }
      if (a.entry.timestamp !== b.entry.timestamp) {
        return b.entry.timestamp - a.entry.timestamp;
      }
      return a.entry.url < b.entry.url ? -1 : (a.entry.url > b.entry.url ? 1 : 0);
    });

    // 默认项：访问过的 URL-what-you-typed 优先，其次输入本身就是网址。
    if (scored.length > 0) {
      const best: HistoryEntry = scored[0].entry;
      const display: string = this.omniDisplayUrl(best.url);
      const matchLen: number = display.toLowerCase().startsWith(kw) ? kw.length : 0;
      if (!hasScheme && matchLen > 0 && display.length > matchLen) {
        inlineText = display;
        inlineFrom = matchLen;
      }
      items.push(this.omniItem('best', this.omniTitle(best.title, best.url, display),
        display, best.url, typed, display, matchLen, inlineFrom));
      seen.add(best.url);
    } else if (looksUrl) {
      const url: string = resolveInput(typed, this.omniEngineTemplate());
      const display: string = this.omniDisplayUrl(url);
      items.push(this.omniItem('best', typed, '转到 ' + url, url, typed, display, 0, -1));
      seen.add(url);
    }

    // 搜索行：Chrome 用「未补全的原始前缀」，所以截图里是「a - 百度 搜索」而不是整段网址。
    // 即使输入已像域名（chat.deepseek.com）也要保留这一行，但默认项仍是第 0 行网址。
    if (!hasScheme) {
      const engine: SearchEngine | undefined = SEARCH_ENGINES.find(
        (e: SearchEngine) => e.template === this.omniEngineTemplate());
      const engineName: string = engine ? engine.name : '搜索';
      items.push(this.omniItem('search', typed, '用 ' + engineName + ' 搜索',
        '__search__' + typed, typed, typed, typed.length, -1));
    }

    for (const s of scored) {
      if (items.length >= 6) { break; }
      if (seen.has(s.entry.url)) { continue; }
      seen.add(s.entry.url);
      const display: string = this.omniDisplayUrl(s.entry.url);
      const kind: string = bookmarkUrls.has(s.entry.url) ? 'bookmark' : 'history';
      items.push(this.omniItem(kind, this.omniTitle(s.entry.title, s.entry.url, display),
        display, s.entry.url, typed, display, 0, -1));
    }
    for (const b of this.bookmarks) {
      if (items.length >= 7) { break; }
      if (seen.has(b.url)) { continue; }
      const score: number = this.historyMatchScore(b.url, b.title, Date.now(), kw, 0, 0, true);
      if (score === 0) { continue; }
      seen.add(b.url);
      const display: string = this.omniDisplayUrl(b.url);
      items.push(this.omniItem('bookmark', this.omniTitle(b.title, b.url, display),
        display, b.url, typed, display, 0, -1));
    }
    for (const bi of this.builtinCandidates(typed)) {
      if (items.length >= 8) { break; }
      if (seen.has(bi.value)) { continue; }
      seen.add(bi.value);
      items.push(bi);
    }
    // About 页后缀不能选：避免把 about:histor 补全成 about:history 后回车跳错页。
    if (inlineFrom >= 0 && items.length > 0 && items[0].kind === 'best' &&
        items[0].value.startsWith('about:')) {
      inlineText = typed;
      inlineFrom = -1;
    }
    this.omniDistinguish(items);
    return { items: items, inlineText: inlineText, inlineFrom: inlineFrom };
  }

  /** 同一站点多条历史标题相同时，附加路径或查询词，让用户能分辨具体是哪一页。 */
  private omniDistinguish(items: SuggestionItem[]): void {
    const counts: Map<string, number> = new Map<string, number>();
    for (const it of items) {
      if (it.kind === 'search' || it.kind === 'builtin') { continue; }
      counts.set(it.title, (counts.get(it.title) ?? 0) + 1);
    }
    for (const it of items) {
      if (it.kind === 'search' || it.kind === 'builtin') { continue; }
      if ((counts.get(it.title) ?? 0) < 2) { continue; }
      const suffix: string = this.omniUrlSuffix(it.value);
      if (suffix.length > 0 && it.title.indexOf(suffix) < 0) {
        it.title = it.title + ' · ' + suffix;
      }
    }
  }

  /** 取 URL 中主机之后最有辨识度的路径或检索词。 */
  private omniUrlSuffix(url: string): string {
    const noScheme: string = url.replace(/^https?:\/\//i, '').replace(/^www\./i, '');
    const idx: number = noScheme.search(/[/?#]/);
    if (idx < 0) { return ''; }
    let tail: string = noScheme.substring(idx + 1);
    if (tail.length === 0) { return ''; }
    try { tail = decodeURIComponent(tail); } catch (e) { /* 保留原始编码 */ }
    tail = tail.replace(/\+/g, ' ').replace(/\s+/g, ' ').trim();
    return tail.length > 36 ? tail.substring(0, 36) + '…' : tail;
  }

  /** Chrome 内联补全：把后缀选中，用户继续输入即覆盖后缀；代次校验防止迟到的选区覆盖新输入光标。 */
  private applyInlineSelection(controller: TextInputController, from: number, to: number,
    seq: number = -1): void {
    this.omniSelecting = true;
    setTimeout(() => {
      if (seq >= 0 && seq !== this.omniInlineSeq) { this.omniSelecting = false; return; }
      try { controller.setTextSelection(from, to); } catch (e) { /* 平台不支持时静默 */ }
      this.omniSelecting = false;
    }, 40);
  }

  /** 程序性回写 addressInput：仅在值真变化时置一次性标记，避免误吞用户删除触发的 onChange */
  private setOmniTextProgrammatically(v: string): void {
    if (this.addressInput !== v) { this.omniProgrammaticPending = true; }
    this.addressInput = v;
  }

  /** 地址栏输入即联想；程序回写地址不会触发，因为 onChange 里先消耗一次性 programmaticPending。 */
  private updateSuggestions(input: string): void {
    this.omniTyped = input;
    // 一次性跳过标记必须在任何退出分支（含清空输入）消费，否则会残留到下一次输入导致首字不补齐。
    const skipInline: boolean = this.omniSkipInlineOnce;
    this.omniSkipInlineOnce = false;
    this.zoomBubbleVisible = false;
    // 只有用户真正在地址栏里操作时才联想。页面加载回写地址、切换标签、
    // 程序导航都会改 TextInput.text 并触发 onChange，此前因此把下拉永远挂在页面上。
    if (!this.addressFocused) {
      this.clearSuggestions();
      return;
    }
    if (input.trim().length === 0) {
      this.setOmniTextProgrammatically('');
      this.clearSuggestions();
      return;
    }
    const got: OmniboxCandidates = this.buildOmniboxCandidates(input);
    this.suggestions = got.items;
    this.showSuggestions = got.items.length > 0;
    this.suggestIndex = -1;
    if (got.inlineFrom >= 0 && !skipInline) {
      // 先同步用户真实输入，再下一帧写入内联补全：
      // 若 addressInput 已等于 got.inlineText（如 b→bi 都补到 bilibili.com），
      // 直接赋同值不会触发 ArkUI TextInput 内部文本刷新，地址栏会停在裸输入 "bi"。
      const seq: number = ++this.omniInlineSeq;
      this.omniProgrammaticText = input;
      this.setOmniTextProgrammatically(input);
      setTimeout(() => {
        if (seq !== this.omniInlineSeq || !this.addressFocused) { return; }
        this.omniProgrammaticText = got.inlineText;
        this.setOmniTextProgrammatically(got.inlineText);
        this.applyInlineSelection(this.omniController, got.inlineFrom, got.inlineText.length, seq);
      }, 16);
    } else {
      this.omniInlineSeq++;
      this.setOmniTextProgrammatically(input);
      this.omniProgrammaticText = input;
    }
    // v2.47：联想出真实网址时预解析 DNS + 预连接（内建去重节流）。
    if (this.showSuggestions) { this.preconnectForSuggestions(got.items); }
  }

  /** 应用一条联想项：搜索引擎项走默认引擎，其余直接导航。 */
  /** 地址栏提交：按「输入网址打开方式」决定当前标签或新标签 */
  private navigateFromOmnibox(raw: string): void {
    if (this.settings.omniboxOpenMode !== 'newtab') {
      this.navigate(raw);
      return;
    }
    const trimmed: string = raw.trim();
    if (trimmed.length === 0) { return; }
    if (this.externalSchemeOf(trimmed).length > 0 && this.openExternalProtocol(trimmed)) { return; }
    const finalUrl: string = resolveInput(trimmed, this.omniEngineTemplate());
    if (finalUrl.length === 0) { return; }
    if (this.openFeatureFromUrl(finalUrl)) {
      return;
    }
    this.addTab(normalizeMobileUrl(finalUrl), false);
  }

  private applySuggestion(s: SuggestionItem): void {
    if (this.omniBlurTimer >= 0) { clearTimeout(this.omniBlurTimer); this.omniBlurTimer = -1; }
    this.showSuggestions = false;
    this.suggestIndex = -1;
    this.addressInput = s.kind === 'search' ? s.typed : s.display;
    this.omniTyped = s.typed;
    if (s.kind === 'search' && s.value.startsWith('__search__')) {
      const text: string = s.value.substring('__search__'.length);
      const url: string = this.searchWith(this.omniEngineTemplate(), text);
      if (this.settings.omniboxOpenMode === 'newtab') { this.addTab(url, false); }
      else { this.navigateTo(url); }
      return;
    }
    this.lastTypedNav = true;
    this.navigateFromOmnibox(s.value);
  }

  /**
   * 地址栏键盘：Chrome 未按方向键时第 0 行就是默认项，回车直接应用它；
   * Tab 只接受内联补全不导航；Esc 撤销补全回到原始输入。
   */
  /**
   * 地址栏回车（Chrome Omnibox）：已输入完整 http(s) 网址时直接导航到该网址，
   * 不受可能残留的候选第 0 行影响；否则应用默认候选或当前文本。
   */
  private submitAddressOmnibox(): void {
    const raw: string = this.addressInput.trim();
    if (/^https?:\/\/[^\s]+$/i.test(raw)) {
      this.showSuggestions = false;
      this.lastTypedNav = true;
      this.navigateFromOmnibox(raw);
      return;
    }
    if (this.showSuggestions && this.suggestions.length > 0) {
      const idx: number = this.suggestIndex >= 0 && this.suggestIndex < this.suggestions.length
        ? this.suggestIndex : 0;
      this.applySuggestion(this.suggestions[idx]);
    } else {
      this.showSuggestions = false;
      this.lastTypedNav = true;
      this.navigateFromOmnibox(this.addressInput);
    }
  }

  private handleAddressKey(event: KeyEvent): boolean {
    if (event.type !== KeyType.Down) { return false; }
    const code: number = event.keyCode;
    // Chrome：地址栏聚焦时按 Esc 恢复当前网页真实网址并退出地址栏焦点（即使没有下拉建议）。
    // 实测 ArkUI 派发的 keyCode 为 Android 数值（回车 66 / 退格 67 / Esc 4），
    // 与 ArkTS KeyCode 枚举（2054 / 2055 / 2070）不一致，必须两套都兼容。
    if ((code === KeyCode.KEYCODE_ESCAPE || code === 4) && this.addressFocused) {
      this.addressInput = this.currentAddressUrl();
      this.omniTyped = '';
      this.omniSelectAllPending = false;
      this.omniForceSelectAll = false;
      this.clearSuggestions();
      try { this.uiCtx.getFocusController().clearFocus(); } catch (e) { /* ignore */ }
      return true;
    }
    // 用户按删除/退格：对齐 Chrome「删除即清空内联补齐」，取消挂起补齐并跳过紧随其后的这次补齐。
    // 返回 false 让 TextInput 执行原生删除。
    if (code === KeyCode.KEYCODE_DEL || code === KeyCode.KEYCODE_FORWARD_DEL ||
        code === 67 || code === 112 || code === 14) {
      this.omniInlineSeq++;
      this.omniSelectAllPending = false;
      this.omniProgrammaticPending = false;
      this.omniSkipInlineOnce = true;
      return false;
    }
    if (!this.showSuggestions || this.suggestions.length === 0) { return false; }
    this.omniSelectAllPending = false;
    if (code === KeyCode.KEYCODE_DPAD_DOWN || code === 20) {
      this.suggestIndex = (this.suggestIndex + 1) % this.suggestions.length;
      return true;
    }
    if (code === KeyCode.KEYCODE_DPAD_UP || code === 19) {
      this.suggestIndex = this.suggestIndex <= 0
        ? this.suggestions.length - 1 : this.suggestIndex - 1;
      return true;
    }
    if (code === KeyCode.KEYCODE_ENTER || code === 66) {
      this.submitAddressOmnibox();
      return true;
    }
    if (code === KeyCode.KEYCODE_TAB || code === 61) {
      const chosen: SuggestionItem = this.suggestions[this.suggestIndex >= 0 ? this.suggestIndex : 0];
      this.addressInput = chosen.display;
      this.showSuggestions = false;
      this.suggestIndex = -1;
      return true;
    }
    return false;
  }

  // ---------- 起始页搜索框：纯文本输入，仅回车按输入内容搜索 ----------
  /** 只在文本真变化时同步 homeQuery，同值不写 @State，避免点击框内时把光标弹到末尾 */
  private updateHomeQuery(input: string): void {
    if (this.homeQuery !== input) { this.homeQuery = input; }
  }

  /** 起始页回车提交：只按输入框里用户实际看到的文本搜索/导航，不依赖任何候选 */
  private submitHomeSearch(): void {
    const q: string = this.homeQuery.trim();
    if (q.length === 0) { return; }
    this.navigate(resolveInput(q, this.homeEngineTemplate()));
  }

  private handleHomeKey(event: KeyEvent): boolean {
    if (!this.homeFocused || event.type !== KeyType.Down) { return false; }
    const code: number = event.keyCode;
    // ArkUI 实际派发 66 / 23，ArkTS KeyCode 枚举为 2054 / 2016，必须同时兼容两套键码。
    if (code === KeyCode.KEYCODE_ENTER || code === 66 ||
        code === KeyCode.KEYCODE_DPAD_CENTER || code === 23) {
      this.submitHomeSearch();
      return true;
    }
    return false;
  }

  // ---------- 省内存模式 ----------
  private memorySaverLabel(): string {
    const m: number = this.settings.memorySaverMinutes;
    return m === 5 ? '5 分钟' : (m === 30 ? '30 分钟' : '15 分钟');
  }

  private setMemorySaver(on: boolean): void {
    this.settings.memorySaver = on;
    this.applySettings();
    if (this.memSaverTimer >= 0) {
      clearInterval(this.memSaverTimer);
      this.memSaverTimer = -1;
    }
    if (on) {
      // 记录当前基线，之后每 30 秒扫描一次超时标签。
      const now: number = Date.now();
      for (const t of this.tabs) { this.tabLastActive.set(t.id, now); }
      this.tabLastActive.set(this.activeTabId, now);
      this.memSaverTimer = setInterval(() => { this.scanFrozenTabs(); }, 30000);
      promptAction.showToast({
        message: '省内存模式已开启：' + this.memorySaverLabel() + '未活动即冻结', duration: 1800
      });
    } else {
      this.frozenTabIds.clear();
      promptAction.showToast({ message: '省内存模式已关闭', duration: 1400 });
    }
  }

  /** 扫描非活动标签，超过阈值则标记冻结（切回时重新加载） */
  private scanFrozenTabs(): void {
    if (!this.settings.memorySaver) { return; }
    const now: number = Date.now();
    const thresholdMs: number = this.settings.memorySaverMinutes * 60 * 1000;
    for (const t of this.tabs) {
      if (t.id === this.activeTabId || t.home || t.feature.length > 0) { continue; }
      if (this.frozenTabIds.has(t.id)) { continue; }
      const last: number = this.tabLastActive.get(t.id) ?? now;
      if (now - last >= thresholdMs) {
        this.frozenTabIds.add(t.id);
      }
    }
  }

  // ---------- 任务管理器 ----------
  private taskMgrMemoryText(kb: number): string {
    if (kb <= 0) { return '不可用'; }
    return kb >= 1024 ? (kb / 1024).toFixed(1) + ' MB' : kb.toString() + ' KB';
  }

  /**
   * 读取每个标签网页自报的 JS 堆大小。ArkWeb 不向应用暴露逐标签进程内存，
   * 因此这里只展示 performance.memory（Chromium 内核支持时可用），取不到就明确写"不可用"，
   * 不用估算值冒充真实内存。
   */
  private async refreshTaskManager(): Promise<void> {
    if (this.taskMgrBusy) { return; }
    this.taskMgrBusy = true;
    const rows: TaskMgrRow[] = [];
    for (const tab of this.tabs) {
      let memoryKb: number = 0;
      const frozen: boolean = this.frozenTabIds.has(tab.id);
      if (!tab.home && tab.feature.length === 0 && tab.url.length > 0 && !frozen) {
        try {
          const raw: string = await tab.controller.runJavaScript(
            '(function(){try{var p=window.performance;var m=p&&p.memory&&p.memory.usedJSHeapSize;' +
            'return m?String(Math.round(m/1024)):"0";}catch(e){return "0";}})()');
          const parsed: number = Number(raw.replace(/[^0-9.]/g, ''));
          if (Number.isFinite(parsed) && parsed > 0) { memoryKb = Math.round(parsed); }
        } catch (e) { memoryKb = 0; }
      }
      const active: boolean = tab.id === this.activeTabId;
      const loading: boolean = this.tabLoadingState.get(tab.id) === true;
      let status: string = '运行中';
      if (frozen) { status = '已冻结'; }
      else if (loading) { status = '加载中'; }
      else if (active) { status = '活动'; }
      const kind: string = tab.feature.length > 0 ? '功能页' : (tab.home ? '起始页' : '网页');
      const detail: string = tab.feature.length > 0 ? featureTitle(tab.feature)
        : (tab.url.length > 0 ? urlHost(tab.url) : '本地起始页');
      rows.push({
        id: tab.id, title: tab.title.length > 0 ? tab.title : detail, detail: detail,
        type: kind, status: status, memoryKb: memoryKb, active: active,
        muted: tab.muted === true, frozen: frozen, loading: loading
      });
    }
    if (this.taskMgrSort === 'memory') {
      rows.sort((a: TaskMgrRow, b: TaskMgrRow) => b.memoryKb - a.memoryKb);
    } else if (this.taskMgrSort === 'name') {
      rows.sort((a: TaskMgrRow, b: TaskMgrRow) => a.title.localeCompare(b.title));
    } else {
      rows.sort((a: TaskMgrRow, b: TaskMgrRow) => a.id - b.id);
    }
    this.taskMgrRows = rows;
    this.taskMgrBusy = false;
  }

  private openTaskManager(): void {
    this.panel = 'taskmgr';
    this.toolsMenuVisible = false;
    this.toolsMoreExpanded = false;
    if (this.ctxVisible) { this.closeCtxMenu(); }
    this.refreshTaskManager();
    if (this.taskMgrTimer >= 0) { clearInterval(this.taskMgrTimer); }
    this.taskMgrTimer = setInterval(() => {
      if (this.panel === 'taskmgr') {
        this.refreshTaskManager();
      } else {
        clearInterval(this.taskMgrTimer);
        this.taskMgrTimer = -1;
      }
    }, 3000);
  }

  private taskMgrSwitch(id: number): void {
    this.activateTab(id);
    this.refreshTaskManager();
  }

  private taskMgrReload(id: number): void {
    const tab: TabItem | undefined = this.tabs.find((t: TabItem) => t.id === id);
    if (!tab || tab.home || tab.feature.length > 0 || tab.url.length === 0) { return; }
    this.frozenTabIds.delete(id);
    try { tab.controller.loadUrl(tab.url); } catch (e) { /* ignore */ }
    this.refreshTaskManager();
  }

  /** 手动冻结/解冻：冻结后切回标签会重新加载，和省内存模式共用同一套标记。 */
  private taskMgrFreeze(id: number): void {
    const tab: TabItem | undefined = this.tabs.find((t: TabItem) => t.id === id);
    if (!tab || tab.home || tab.feature.length > 0) { return; }
    if (id === this.activeTabId) {
      promptAction.showToast({ message: '当前标签不能冻结', duration: 1200 });
      return;
    }
    if (this.frozenTabIds.has(id)) {
      this.frozenTabIds.delete(id);
      if (tab.url.length > 0) {
        try { tab.controller.loadUrl(tab.url); } catch (e) { /* ignore */ }
      }
      promptAction.showToast({ message: '已解冻并重新加载', duration: 1200 });
    } else {
      this.frozenTabIds.add(id);
      promptAction.showToast({ message: '已冻结，切回时重新加载', duration: 1200 });
    }
    this.refreshTaskManager();
  }

  private taskMgrEnd(id: number): void {
    this.closeTab(id);
    this.refreshTaskManager();
  }

  // ---------- 导航增强 ----------
  /** 判断新 URL 是否只是当前页的锚点/查询跳转（这类应在当前标签处理，不开新标签） */
  private isSamePageAnchor(url: string, current: string): boolean {
    if (url.length === 0 || current.length === 0) { return false; }
    const stripHash = (s: string): string => {
      const i: number = s.indexOf('#');
      return i >= 0 ? s.substring(0, i) : s;
    };
    return stripHash(url) === stripHash(current) && url.indexOf('#') >= 0;
  }

  private goHome(): void {
    // Chromium homepage_is_newtabpage：主页设为新标签页时，无论是否保存过自定义网址，
    // ⌂ 都回到内置起始页；只有切换到「自定义网址」才导航到 homePage。
    if (!this.settings.homeIsNewTabPage && this.settings.homePage.length > 0) {
      if (this.settings.homeOpenMode === 'newtab') {
        this.addTab(this.settings.homePage, false);
      } else {
        this.navigateTo(this.settings.homePage);
      }
      return;
    }
    const tab: TabItem | undefined = this.activeTab();
    if (!tab) { return; }
    const idx: number = this.tabs.findIndex((t: TabItem) => t.id === tab.id);
    if (idx < 0) { return; }
    if (tab.home && tab.feature.length === 0) {
      // 已经是起始页：只清空地址栏，不再重建（避免无谓的 Web 析构）。
      this.addressInput = '';
      this.panel = 'none';
      return;
    }
    // 根因：旧实现只原地改 tab.home=true 再 loadUrl('about:blank')。
    // ArkUI 对数组元素原地改属性观测不到渲染分支（if tab.home / else webView）的切换，
    // 于是仍走 webView 分支并把页面加载成空白页——表现就是「点主页回到初始空白页」。
    // 正解与 navigateTo 的「起始页→网页」对称：整体替换数组元素、换 id + 新 controller，
    // 强制销毁旧 Web 视图并让渲染分支切到 homePage()。旧 Web 放进隐藏保留池，不直接析构。
    const newId: number = this.nextTabId++;
    const homeTab: TabItem = {
      id: newId,
      title: '起始页',
      url: '',
      initUrl: HOME_URL,
      home: true,
      controller: new webview.WebviewController(),
      feature: ''
    };
    const copy: TabItem[] = this.tabs.slice();
    copy[idx] = homeTab;
    this.tabs = copy;
    this.activeTabId = newId;
    this.unlinkSplit(tab.id);
    this.syncSplitFromActive();
    this.retireTab(tab);
    this.addressInput = '';
    this.panel = 'none';
    this.clearSuggestions();
    promptAction.showToast({ message: '已回到起始页；可在设置里指定主页网址', duration: 1600 });
  }

  private setHomeFromCurrentTab(): void {
    const tab: TabItem | undefined = this.activeTab();
    if (!tab || tab.home || tab.url.length === 0 || tab.url.startsWith('about:')) {
      promptAction.showToast({ message: '请先打开一个网页再设为首页', duration: 1600 });
      return;
    }
    this.settings.homePage = tab.url;
    this.settings.homeIsNewTabPage = false;
    this.applySettings();
    promptAction.showToast({ message: '已设为主页：' + tab.url, duration: 1800 });
  }

  /** 自定义工具栏：按钮是否已启用（对齐 Chromium toolbar.pinned_actions） */
  private tbHas(id: string): boolean {
    return this.settings.toolbarButtons.indexOf(id) >= 0;
  }

  /** 切换工具栏按钮，按启用顺序追加或移除；顺序即工具栏显示顺序。 */
  private tbToggle(id: string, on: boolean): void {
    const cur: string[] = this.settings.toolbarButtons.slice();
    const idx: number = cur.indexOf(id);
    if (on && idx < 0) { cur.push(id); }
    else if (!on && idx >= 0) { cur.splice(idx, 1); }
    this.settings.toolbarButtons = cur;
    if (id === 'home') { this.settings.showHomeButton = on; }
    this.applySettings();
  }

  /** 将工具栏按钮上移/下移一位，对齐「拖动按钮可重新排列顺序」。 */
  private tbMove(id: string, delta: number): void {
    const cur: string[] = this.settings.toolbarButtons.slice();
    const idx: number = cur.indexOf(id);
    const to: number = idx + delta;
    if (idx < 0 || to < 0 || to >= cur.length) { return; }
    const item: string = cur.splice(idx, 1)[0];
    cur.splice(to, 0, item);
    this.settings.toolbarButtons = cur;
    this.applySettings();
  }

  private tbReset(): void {
    this.settings.toolbarButtons = DEFAULT_TOOLBAR_BUTTONS.slice();
    this.settings.toolbarConfigVersion = 1;
    this.settings.showHomeButton = true;
    this.applySettings();
    promptAction.showToast({ message: '工具栏已恢复默认设置', duration: 1400 });
  }

  private static readonly TB_NAV_IDS: string[] = ['forward', 'home', 'split', 'restore'];

  /** 地址栏左侧导航区按钮：完全按 toolbarButtons 顺序，刷新固定在「前进」之后（Chrome 标准）。 */
  private toolbarNavIds(): string[] {
    const out: string[] = [];
    for (const id of this.settings.toolbarButtons) {
      if (Index.TB_NAV_IDS.indexOf(id) < 0) { continue; }
      out.push(id);
      if (id === 'forward') { out.push('refresh'); }
    }
    if (out.indexOf('refresh') < 0) { out.unshift('refresh'); }
    return out;
  }

  /** 地址栏右侧动作区按钮：完全按 toolbarButtons 顺序渲染，开关与 ↑↓ 顺序即时落实。 */
  private toolbarActionIds(): string[] {
    const out: string[] = [];
    for (const id of this.settings.toolbarButtons) {
      if (Index.TB_NAV_IDS.indexOf(id) >= 0) { continue; }
      // 翻译与二维码固定在胶囊地址栏内渲染（由 tbHas 控制显隐），此处不再重复生成。
      if (id === 'translate' || id === 'qr') { continue; }
      if (TOOLBAR_BUTTON_DEFS.some((d: ToolbarButtonDef) => d.id === id)) { out.push(id); }
    }
    return out;
  }

  /** 工具栏按钮字形、尺寸与颜色：统一表，保证自定义按钮与原生按钮视觉一致。 */
  private tbIcon(id: string): string {
    const def: ToolbarButtonDef | undefined = TOOLBAR_BUTTON_DEFS.find(
      (d: ToolbarButtonDef) => d.id === id);
    if (def) { return def.icon; }
    if (id === 'refresh') { return this.loading ? Ico.close : Ico.refresh; }
    return Ico.grid;
  }

  private tbSize(id: string): number {
    return id === 'home' ? 21 : (id === 'downloads' ? 16 : 17);
  }

  private tbColor(id: string): string {
    if (id === 'bookmarksMenu' || id === 'bookmarkPanel') { return '#E6A700'; }
    if (id === 'folder' || id === 'find') { return '#2964D6'; }
    if (id === 'split') { return this.splitActive ? this.chromeUi().ACCENT : this.chromeUi().TEXT_2; }
    if (id === 'forward') { return this.canGoForward ? '#202124' : '#9AA0A6'; }
    if (id === 'downloads' && this.activeDownloads.length > 0) { return this.chromeUi().ACCENT; }
    return this.chromeUi().TEXT_2;
  }

  private tbTip(id: string): string {
    switch (id) {
      case 'forward': return '前进';
      case 'refresh': return this.loading ? '停止加载' : '刷新';
      case 'home': return '主页';
      case 'split': return this.splitActive ? '退出拆分视图' : '拆分视图';
      case 'restore': return '恢复（Ctrl+Shift+T）';
      case 'folder': return '打开本地文档（PDF/文本）';
      case 'find': return '在网页内查找';
      case 'bookmarksMenu': return '书签菜单';
      case 'bookmarkPanel': return '收藏夹（Ctrl+B）';
      case 'downloads': return '下载管理（Ctrl+J）';
      case 'history': return '历史记录（Ctrl+H）';
      case 'scriptManager': return '脚本管理器';
      case 'mediaSniffer': return '资源嗅探';
      case 'incognito': return '打开新的无痕式窗口';
      case 'passwordManager': return '密码管理器';
      case 'settings': return '设置';
      case 'clearData': return '清除浏览数据';
      case 'translate': return '翻译';
      case 'qr': return '为此页面创建二维码';
      case 'reader': return '阅读模式';
      case 'print': return '打印';
      case 'devtools': return '开发者工具';
      case 'source': return '查看网页源代码';
      case 'mute': return '静音此标签';
      default: return '';
    }
  }

  /**
   * 标签栏鼠标滚轮切换（ArkUI onAxisEvent，API17+，对齐 Chromium TabStripRegionView::OnMouseWheel）：
   * 滚轮向下（朝用户方向，ArkUI 上报负垂直轴值）切下一个标签，向上切上一个。
   * 轴事件默认不冒泡，命中子组件后主动调 propagation() 让父级也有机会接管，由 180ms 节流去重。
   */
  /**
   * 标题栏任意子节点收到轴事件就地处理，不依赖冒泡能否到达根容器。
   * ArkUI 轴事件默认不冒泡，Scroll/Button 等内置组件还可能消费事件；因此每个
   * 标题栏可命中组件都挂本方法。event.timestamp（纳秒）唯一标识同一次物理事件，
   * 冒泡经过多层监听器时只处理一次，不会重复切换。
   */
  private forwardTabWheel(event: AxisEvent): void {
    try { event.propagation(); } catch (e) { /* 某些平台合成事件不带 propagation */ }
    this.handleTabWheel(event);
  }

  /**
   * 对齐 Chromium TabStrip::OnMouseWheel（WM_MOUSEWHEEL → IsCursorInTabStripZone →
   * SelectPreviousTab / SelectNextTab，TabStripModel 在首尾循环）：
   * 光标位于顶部标题栏任意位置（标签、空白、按钮）均可滚轮切标签，且首尾循环。
   *
   * ArkUI 事件模型（API 17+）：鼠标滚轮产生 BEGIN → UPDATE* → END 轴事件序列；
   * getVerticalAxisValue() 为底层 MMI 原始轴值（单位随驱动/系统滚轮步长而变，
   * 不能写死 vp 阈值）。因此改为「按轴手势计格」：每个新的 BEGIN 即一个物理滚轮步，
   * 直接切一格，并从真实轴值自适应学习单格基准，供连续滚动切分，配合最小间隔防连发。
   * 同时 Scroll 关闭 enableScrollInteraction，杜绝标签栏自身随滚轮水平位移（循环时「顶一下」）。
   */
  private wheelStepTab(dir: number, minGapMs: number): boolean {
    const n: number = this.tabs.length;
    if (n < 2) { return false; }
    const now: number = Date.now();
    if (now - this.tabWheelAt < minGapMs) { return false; }
    const cur: number = this.tabs.findIndex((t: TabItem) => t.id === this.activeTabId);
    if (cur < 0) { return false; }
    this.tabWheelAt = now;
    this.activateTab(this.tabs[(cur + dir + n) % n].id, true);
    return true;
  }

  private handleTabWheel(event: AxisEvent): void {
    const ts: number = event.timestamp;
    if (ts === this.tabWheelLastTs) { return; }
    this.tabWheelLastTs = ts;
    try { event.propagation(); } catch (e) { /* ignore */ }
    if (!this.settings.wheelSwitchTab || this.tabs.length < 2) {
      this.tabWheelGestureActive = false;
      this.tabWheelGestureSum = 0;
      this.tabWheelGestureSwitched = 0;
      return;
    }
    const vRaw: number = event.getVerticalAxisValue();
    const hRaw: number = event.getHorizontalAxisValue();
    let v: number = Math.abs(vRaw) >= Math.abs(hRaw) ? vRaw : hRaw;
    try {
      if (event.hasAxis(AxisType.VERTICAL_AXIS) && vRaw !== 0) { v = vRaw; }
    } catch (e) { /* 平台不支持 hasAxis 时回退到轴值比较 */ }
    const now: number = Date.now();
    // 官方 AxisEvent.scrollStep 仅鼠标滚轮有效（GetScrollRows）；触控板为 0/undefined。
    const isMouse: boolean = event.scrollStep !== undefined && event.scrollStep > 0;

    if (event.action === AxisAction.END || event.action === AxisAction.CANCEL) {
      // BEGIN 轴值为 0、真实增量只在 UPDATE 上报且未达单格阈值时，手势结束补切一格，
      // 保证「滚一下 = 切一格」；已切过的手势直接收尾，杜绝残余增量二次切换。
      if (this.tabWheelGestureActive && event.action === AxisAction.END &&
          isMouse && this.tabWheelGestureSwitched === 0 &&
          Math.abs(this.tabWheelGestureSum) > 0.001) {
        if (this.tabWheelNotchUnit === 0) {
          this.tabWheelNotchUnit = Math.max(0.05, Math.min(60, Math.abs(this.tabWheelGestureSum)));
        }
        this.wheelStepTab(this.tabWheelGestureSum < 0 ? 1 : -1, 60);
      }
      this.tabWheelGestureActive = false;
      this.tabWheelGestureSum = 0;
      this.tabWheelGestureEvents = 0;
      this.tabWheelGestureSwitched = 0;
      return;
    }
    if (Math.abs(v) < 0.001) { return; }
    // ArkUI 向前（向上）为正，向后（向下）为负；Chrome 向下切下一个 → 负轴值 +1，首尾循环。
    const dir: number = v < 0 ? 1 : -1;

    if (event.action === AxisAction.BEGIN || !this.tabWheelGestureActive ||
        now - this.tabWheelGestureAt > 180) {
      this.tabWheelGestureActive = true;
      this.tabWheelGestureAt = now;
      this.tabWheelGestureSum = v;
      this.tabWheelGestureEvents = 1;
      this.tabWheelGestureSwitched = 0;
      if (isMouse) {
        const mag: number = Math.abs(v);
        if (this.tabWheelNotchUnit === 0) {
          this.tabWheelNotchUnit = Math.max(0.05, Math.min(60, mag));
        } else if (mag >= 0.05 && mag <= 60) {
          this.tabWheelNotchUnit = this.tabWheelNotchUnit * 0.8 + mag * 0.2;
        }
        if (this.wheelStepTab(dir, 60)) { this.tabWheelGestureSwitched = 1; }
      }
      return;
    }

    this.tabWheelGestureEvents++;
    this.tabWheelGestureSum += v;
    // 单次短手势（同一个滚轮步的 BEGIN/UPDATE/END）最多切一格，防止重复轴值或
    // 累计上报造成「滚一下连跳多格」；仅长时间连续滚动才按单格基准继续切分。
    const duration: number = now - this.tabWheelGestureAt;
    if (isMouse && duration < 150 && this.tabWheelGestureEvents <= 6) { return; }
    const unit: number = isMouse
      ? (this.tabWheelNotchUnit > 0 ? this.tabWheelNotchUnit : 0.6)
      : 3.0;
    if (Math.abs(this.tabWheelGestureSum) >= unit) {
      const sumDir: number = this.tabWheelGestureSum < 0 ? 1 : -1;
      if (this.wheelStepTab(sumDir, isMouse ? 90 : 120)) { this.tabWheelGestureSwitched++; }
      this.tabWheelGestureSum = 0;
    }
  }

  /** 工具栏按钮统一动作分发（自定义工具栏中列出的全部按钮均有真实行为定义） */
  private tbAction(id: string): void {
    switch (id) {
      case 'refresh':
        if (this.loading) { this.stopLoading(); } else { this.refresh(); }
        break;
      case 'home': this.goHome(); break;
      case 'forward': this.goForward(); break;
      case 'split': this.toggleSplitCurrent(); break;
      case 'restore': this.restoreLastTab(); break;
      case 'bookmarksMenu': this.openFeatureTab('bookmarks'); break;
      case 'incognito': this.startNewWindow(true); break;
      case 'passwordManager': this.openFeatureTab('passwords'); break;
      case 'bookmarkPanel': this.openFeatureTab('bookmarks'); break;
      case 'downloads': {
        this.extPopupVisible = false;
        this.toolsMenuVisible = false;
        if (this.activeDownloads.length > 0) {
          this.downloadPopupVisible = !this.downloadPopupVisible;
        } else {
          this.openDownloads();
        }
        break;
      }
      case 'history': this.openHistory(); break;
      case 'settings': this.openFeatureTab('settings'); break;
      case 'clearData': this.clearBrowsingData(); break;
      case 'folder': this.openLocalDocument(); break;
      case 'find': this.openFindBar(); break;
      case 'translate': this.ctxTranslatePage(); break;
      case 'qr': this.ctxQRPage(); break;
      case 'reader': this.toggleReaderMode(); break;
      case 'print': this.printPage(); break;
      case 'devtools': this.openFeatureTab('devtools'); break;
      case 'source': this.ctxViewSource(); break;
      case 'mute': this.toggleTabMute(this.activeTabId); break;
      case 'scriptManager': this.toggleScriptPopup(); break;
      case 'mediaSniffer': this.toggleSniffPanel(); break;
      case 'passwordFill': this.requestSystemAutoFill(); break;
      default: break;
    }
  }

  private applySettings(): void {
    // 整体替换对象，强制 Web 的 darkMode / textZoomRatio 等属性绑定重新求值；
    // 原地改字段时 ArkUI 对 @State 对象的深层改动不保证刷新（暗色开关曾因此无效）。
    this.settings = mergeSettings(this.settings);
    this.store.saveSettings(this.settings);
    // UA 属于 Web 控制器属性，改设置后必须立刻推送到已挂载的 Web，否则要重启才生效。
    this.applyUserAgentToAll();
  }

  /** 解析当前生效的 UA（预设/自定义），空串表示用内核默认 */
  private currentUserAgent(): string {
    return resolveUserAgent(this.settings);
  }

  /** 把 UA 应用到单个已 attach 的控制器；系统默认模式下不覆盖（内核 UA 含 Mobile，由用户自行承担）。 */
  private applyUserAgent(controller: webview.WebviewController): void {
    const ua: string = this.currentUserAgent();
    if (ua.length === 0) { return; }
    try { controller.setCustomUserAgent(ua); } catch (e) { /* 未 attach 或设置失败不影响加载 */ }
  }

  /**
   * UA 设置变更后推送到所有已挂载的 Web（主标签 + 拆分视图）。
   * v2.80.1：ArkWeb 的 setCustomUserAgent 只影响「新导航」，对已加载 document 的
   * navigator.userAgent 无效，refresh() 也可能沿用旧 UA；因此 UA 真正变化时，
   * 先下发给控制器再对已打开的网页标签执行 loadUrl 重新导航，立即落实，无需重启浏览器。
   */
  private applyUserAgentToAll(): void {
    const ua: string = this.currentUserAgent();
    const changed: boolean = ua !== this.lastAppliedUa;
    this.lastAppliedUa = ua;
    for (const tab of this.tabs) {
      try { tab.controller.setCustomUserAgent(ua); } catch (e) { continue; }
      if (!changed || tab.home || tab.feature.length > 0 || tab.url.length === 0 ||
        tab.url.indexOf('about:') === 0) { continue; }
      try { tab.controller.loadUrl(tab.url); } catch (e) { /* 未 attach 或加载中跳过 */ }
    }
    const split: webview.WebviewController | undefined = this.splitController();
    if (split) {
      try { split.setCustomUserAgent(ua); } catch (e) { /* ignore */ }
    }
  }

  // ---------- v2.42 GitHub 加速（本地代理 + ArkWeb 代理覆盖） ----------

  /** GitHub 加速域名白名单：enableReverseBypass(true) 下只有这些域名走本地代理 */
  private static readonly GH_BYPASS_RULES: string[] = [
    'github.com', '*.github.com', '*.githubusercontent.com', '*.githubassets.com',
    '*.github.io', '*.github.dev', '*.githubapp.com', 'githubstatus.com',
    '*.githack.com', 'gist.github.com'
  ];

  /** 开启 GitHub 加速：启动本地代理，并让 ArkWeb 只对 GitHub 域名走代理 */
  private async enableGitHubAccel(): Promise<void> {
    this.ghAccelStatus = '启动中…';
    const ok: boolean = await this.gitHubAccel.start();
    if (!ok) {
      this.ghAccelStatus = '启动失败（端口被占用）';
      promptAction.showToast({ message: 'GitHub 加速启动失败，请重试', duration: 2000 });
      return;
    }
    try {
      const cfg: webview.ProxyConfig = new webview.ProxyConfig();
      cfg.insertProxyRule('http://127.0.0.1:' + this.gitHubAccel.getPort().toString());
      for (const rule of Index.GH_BYPASS_RULES) { cfg.insertBypassRule(rule); }
      // reverse=true：只有 bypass 列表里的域名走代理，其余直连（只加速 GitHub，合规）
      cfg.enableReverseBypass(true);
      webview.ProxyController.applyProxyOverride(cfg, () => {
        this.ghAccelStatus = '已启用 · ' + this.gitHubAccel.stats();
        console.info('[GitHubAccel] proxy override applied');
      });
    } catch (err) {
      const e = err as BusinessError;
      this.ghAccelStatus = '代理规则设置失败';
      console.error(`${TAG} applyProxyOverride failed: ${e.code} ${JSON.stringify(err)}`);
    }
  }

  /** 关闭 GitHub 加速：移除代理覆盖并停掉本地代理 */
  private async disableGitHubAccel(): Promise<void> {
    try {
      webview.ProxyController.removeProxyOverride(() => {});
    } catch (e) { /* ignore */ }
    await this.gitHubAccel.stop();
    this.ghAccelStatus = '未启用';
  }

  /** 设置开关回调：写盘 + 联动代理服务 */
  private setGitHubAccel(on: boolean): void {
    this.settings.githubAccelerate = on;
    this.applySettings();
    if (on) {
      this.enableGitHubAccel();
      promptAction.showToast({ message: 'GitHub 加速已开启，仅加速 GitHub 域名', duration: 1800 });
    } else {
      this.disableGitHubAccel();
      promptAction.showToast({ message: 'GitHub 加速已关闭', duration: 1400 });
    }
  }

  /** 收藏夹栏显示策略：always 总是 / newtab 仅起始页 / never 从不 */
  private shouldShowBookmarkBar(): boolean {
    const mode: string = this.settings.bookmarkBarMode;
    if (mode === 'never') { return false; }
    if (mode === 'always') { return true; }
    // newtab：仅当前标签是起始页时显示
    const tab: TabItem | undefined = this.activeTab();
    return tab ? tab.home : false;
  }

  private setSearchEngine(name: string): void {
    const engine: SearchEngine | undefined = SEARCH_ENGINES.find((e: SearchEngine) => e.name === name);
    if (engine) {
      this.settings.searchEngine = engine.template;
      this.applySettings();
      promptAction.showToast({ message: `默认搜索引擎：${name}`, duration: 1200 });
    }
  }

  private clearCookiesAndCache(): void {
    this.confirmDestructive('清除 Cookie',
      '将退出所有站点的登录状态并清除全部 Cookie，此操作不可撤销。确定继续吗？', () => {
      this.doClearCookiesAndCache();
    });
  }

  private async doClearCookiesAndCache(): Promise<void> {
    try {
      webview.WebCookieManager.clearAllCookiesSync(false);
      promptAction.showToast({ message: 'Cookie 已清除', duration: 1500 });
    } catch (err) {
      promptAction.showToast({ message: '清除失败（系统限制）', duration: 1500 });
    }
  }

  // ---------- 桌面键盘快捷键 ----------
  private keyFromCode(code: number): string {
    switch (code) {
      case KeyCode.KEYCODE_ESCAPE: return 'escape';
      case KeyCode.KEYCODE_F5: return 'f5';
      case KeyCode.KEYCODE_F12: return 'f12';
      case KeyCode.KEYCODE_N: return 'n';
      case KeyCode.KEYCODE_T: return 't';
      case KeyCode.KEYCODE_W: return 'w';
      case KeyCode.KEYCODE_R: return 'r';
      case KeyCode.KEYCODE_L: return 'l';
      case KeyCode.KEYCODE_F: return 'f';
      case KeyCode.KEYCODE_H: return 'h';
      case KeyCode.KEYCODE_B: return 'b';
      case KeyCode.KEYCODE_D: return 'd';
      case KeyCode.KEYCODE_J: return 'j';
      case KeyCode.KEYCODE_I: return 'i';
      case KeyCode.KEYCODE_U: return 'u';
      case KeyCode.KEYCODE_P: return 'p';
      case KeyCode.KEYCODE_HOME: return 'home';
      case KeyCode.KEYCODE_TAB: return 'tab';
      case KeyCode.KEYCODE_DPAD_LEFT: return 'left';
      case KeyCode.KEYCODE_DPAD_RIGHT: return 'right';
      case KeyCode.KEYCODE_0: return '0';
      case KeyCode.KEYCODE_1: return '1';
      case KeyCode.KEYCODE_2: return '2';
      case KeyCode.KEYCODE_3: return '3';
      case KeyCode.KEYCODE_4: return '4';
      case KeyCode.KEYCODE_5: return '5';
      case KeyCode.KEYCODE_6: return '6';
      case KeyCode.KEYCODE_7: return '7';
      case KeyCode.KEYCODE_8: return '8';
      case KeyCode.KEYCODE_9: return '9';
      case KeyCode.KEYCODE_PLUS:
      case KeyCode.KEYCODE_EQUALS: return '+';
      case KeyCode.KEYCODE_MINUS: return '-';
      case KeyCode.KEYCODE_FORWARD_DEL:
      case KeyCode.KEYCODE_DEL: return 'delete';
      default: return '';
    }
  }

  private handleKeyEvent(event: KeyEvent): boolean {
    if (event.type !== KeyType.Down) {
      return false;
    }
    const ctrl: boolean = event.getModifierKeyState?.(['Ctrl']) ?? false;
    const shift: boolean = event.getModifierKeyState?.(['Shift']) ?? false;
    const alt: boolean = event.getModifierKeyState?.(['Alt']) ?? false;
    return this.handleShortcut(this.keyFromCode(event.keyCode), ctrl, shift, alt);
  }

  /** 页面 keydown 兜底：Web 组件吞掉 F5/Esc/Ctrl 组合时由 JS Proxy 调到这里。 */
  private handleWebKey(key: string, ctrl: boolean, shift: boolean, alt: boolean): boolean {
    return this.handleShortcut(key, ctrl, shift, alt);
  }

  /**
   * 统一关闭所有浮层：Esc 与点击外部共用。
   * 按视觉层级从最内层到最外层依次关闭，一次只关一层，符合 Chrome 的逐级退出手感。
   * 返回 true 表示这次确实关掉了某个浮层。
   */
  private closeAllOverlays(): boolean {
    if (this.printOpen) { this.printOpen = false; return true; }
    if (this.clearDataDialogVisible) { this.clearDataDialogVisible = false; return true; }
    if (this.qsShowEditor) { this.qsShowEditor = false; return true; }
    if (this.bmShowEditor) { this.bmShowEditor = false; return true; }
    if (this.bmShowMovePicker) { this.bmShowMovePicker = false; return true; }
    if (this.bmShowSavePicker) { this.bmShowSavePicker = false; return true; }
    if (this.showSuggestions) { this.showSuggestions = false; this.suggestIndex = -1; return true; }
    if (this.ctxVisible) { this.closeCtxMenu(); return true; }
    if (this.bmCtxMenuVisible) { this.bmCtxMenuVisible = false; return true; }
    if (this.barPopIndex >= 0) { this.barPopIndex = -1; return true; }
    if (this.qsMenuIndex >= 0) { this.qsMenuIndex = -1; return true; }
    if (this.toolsMenuVisible) { this.toolsMenuVisible = false; this.toolsMoreExpanded = false; return true; }
    if (this.translatePopupVisible) { this.translatePopupVisible = false; return true; }
    if (this.siteInfoBubbleVisible) { this.closeSiteInfoBubble(); return true; }
    if (this.formSuggestionVisible) { this.formSuggestionVisible = false; return true; }
    if (this.sniffPanelVisible) { this.sniffPanelVisible = false; return true; }
    if (this.extPopupVisible) { this.extPopupVisible = false; return true; }
    if (this.panel === 'taskmgr') {
      if (this.taskMgrTimer >= 0) { clearInterval(this.taskMgrTimer); this.taskMgrTimer = -1; }
      this.panel = 'none';
      return true;
    }
    if (this.panel !== 'none') { this.panel = 'none'; return true; }
    return false;
  }

  private handleShortcut(rawKey: string, ctrl: boolean, shift: boolean, alt: boolean): boolean {
    const key: string = rawKey.toLowerCase();
    // Alt+← / Alt+→：前进后退（Chrome 习惯），不依赖 Ctrl
    if (alt && !ctrl && (key === 'left' || key === 'right')) {
      if (key === 'left') { this.goBack(); } else { this.goForward(); }
      return true;
    }
    // Chrome：Alt+Home 回到主页（Ctrl+Home 在 Chrome 是滚动到页首，见下方说明）
    if (alt && !ctrl && !shift && key === 'home') {
      this.goHome();
      return true;
    }
    // Chrome F12：打开开发者工具
    if (!ctrl && !alt && !shift && key === 'f12') {
      this.openFeatureTab('devtools');
      return true;
    }
    // Shift+Esc：Chrome 式任务管理器。必须放在普通 Esc 之前，否则会被当成"关闭浮层"。
    if (shift && !ctrl && !alt && (key === 'escape' || key === 'esc')) {
      if (this.panel === 'taskmgr') {
        if (this.taskMgrTimer >= 0) { clearInterval(this.taskMgrTimer); this.taskMgrTimer = -1; }
        this.panel = 'none';
      } else {
        this.openTaskManager();
      }
      return true;
    }
    if (key === 'escape' || key === 'esc') {
      if (this.webFullScreenActive || this.fullscreenExitHandler) {
        this.exitWebFullscreen();
        return true;
      }
      if (this.closeAllOverlays()) { return true; }
      // Chrome：没有浮层可关且页面仍在加载时，Esc 停止加载。
      if (this.loading) { this.stopLoading(); return true; }
      return false;
    }
    // F5 刷新当前网页（浏览器习惯，和 Ctrl+R 等价）
    if (key === 'f5') {
      this.refresh();
      return true;
    }
    // Alt+Shift+R：在阅读模式下打开（Chrome 习惯）
    if (alt && shift && !ctrl && key === 'r') {
      this.toggleReaderMode();
      return true;
    }
    if (!ctrl) {
      return false;
    }
    // Chrome：地址栏剪切等同删除，清空内联补齐，避免剪掉的内容被历史候选补回。
    // 返回 false 让系统执行原生剪切，不消费快捷键。
    if (key === 'x') {
      if (this.addressFocused) { this.omniSkipInlineOnce = true; }
      return false;
    }
    if (shift) {
      if (key === 'n') { // Ctrl+Shift+N 无痕窗口
        this.startNewWindow(true);
        return true;
      }
      if (key === 't') { // Ctrl+Shift+T 恢复最近关闭的标签
        this.restoreLastTab();
        return true;
      }
      if (key === 'tab') { // Ctrl+Shift+Tab 切换到上一个标签
        this.switchTabByOffset(-1);
        return true;
      }
      if (key === 'delete' || key === 'backspace') { // Ctrl+Shift+Del 删除浏览数据
        this.clearBrowsingData();
        return true;
      }
      if (key === 'a') { // Chrome Ctrl+Shift+A：标签搜索
        this.tabSearchOpen = true;
        return true;
      }
      if (key === 'd') { // Chrome Ctrl+Shift+D：将所有标签加入书签
        void this.bookmarkAllTabs();
        return true;
      }
      if (key === 'm') { // Chrome Ctrl+Shift+M：静音/取消静音当前标签
        this.toggleTabMute(this.activeTabId);
        return true;
      }
      if (key === 's') { // Chrome Ctrl+Shift+S：另存为
        void this.ctxSaveAs();
        return true;
      }
      if (key === 'o') { // Chrome Ctrl+Shift+O：书签管理器
        this.openPanel('bookmarks');
        return true;
      }
      if (key === 'b') { // Chrome Ctrl+Shift+B：显示/隐藏书签栏
        this.settings.bookmarkBarMode = this.settings.bookmarkBarMode === 'always' ? 'never' : 'always';
        this.applySettings();
        return true;
      }
      if (key === 'i' || key === 'j') { // Chrome Ctrl+Shift+I / Ctrl+Shift+J：开发者工具
        this.openFeatureTab('devtools');
        return true;
      }
    }
    if (key === 'tab') { // Ctrl+Tab 切换到下一个标签
      this.switchTabByOffset(1);
      return true;
    }
    switch (key) {
      case 'n': this.startNewWindow(false); return true;
      case 't': this.addTab(HOME_URL, true); return true;
      case 'w': this.closeTab(this.activeTabId); return true;
      case 'r': this.refresh(); return true;
      case 'l': this.focusOmniboxChrome(); return true;
      case 'f': this.openFindBar(); return true;
      case 'h': this.openHistory(); return true;
      case 'b': this.openPanel('bookmarks'); return true;
      case 'd': this.toggleBookmark(); return true;
      case 'home': this.goHome(); return true;
      case '0': this.adjustZoom(0, true); return true;
      case '+':
      case '=': this.adjustZoom(10); return true;
      case '-': this.adjustZoom(-10); return true;
      case 'j': this.openDownloads(); return true;
      case 'i': this.showSiteInfo(); return true;
      case 'u': this.ctxViewSource(); return true;
      case 'p': this.printPage(); return true;
      case 's': void this.ctxSaveAs(); return true;
      default:
        // Ctrl+1 ~ Ctrl+8 切换对应标签，Ctrl+9 切换最后一个标签（Chrome 行为）
        if (key.length === 1 && key >= '1' && key <= '9') {
          const idx: number = key === '9' ? this.tabs.length - 1 : Number(key) - 1;
          if (idx >= 0 && idx < this.tabs.length) {
            this.activateTab(this.tabs[idx].id);
            return true;
          }
        }
        return false;
    }
  }

  /** 把 uBO 元素隐藏规则作为 style 注入；标记保证一个文档只装一次。 */
  private uboStyleScript(css: string): string {
    const literal: string = JSON.stringify(css);
    return '(function(){var css=' + literal + ';' +
      'var f=function(){if(window.__khUboStyleDone)return;window.__khUboStyleDone=1;' +
      'var s=document.createElement("style");s.textContent=css;' +
      '(document.head||document.documentElement).appendChild(s);};' +
      'if(document.documentElement){f();}else{' +
      'document.addEventListener("DOMContentLoaded",f,true);setTimeout(f,300);}})();';
  }

  /** v2.71：桌面 UA 下让 window.orientation 与桌面 Chrome 一致（undefined）。
   *  老站点常用 window.orientation===0/180 判竖屏、===±90 判横屏来选模板；
   *  ArkWeb 恒返回 0，于是校园网门户这类站点在 PC 上错加载 mobile.js，
   *  表现为登录卡片居中放大、登录按钮被挤到视口外。只在非 mobile UA 下屏蔽，
   *  用户主动切移动 UA 时仍保留移动端行为。 */
  /**
   * 脚本猫 / 油猴站点检测协议（不打包扩展，也不接 CEF）：
   * scriptcat.org 前端读取 window.external.Scriptcat || window.external.Tampermonkey
   * 的 isInstalled(name, namespace, callback)；未注入则弹「先安装脚本猫扩展」引导。
   * 这里在 document-start 注入等价 shim，使商店页识别追光已具备脚本安装能力，
   * 点击「安装脚本」直接打开 .user.js，再由 onLoadIntercept 接管安装流程。
   */
  private userScriptManagerShimJs(): string {
    return '(function(){try{' +
      'if(window.__khUserscriptManagerShim)return;window.__khUserscriptManagerShim=true;' +
      'var ext=window.external;if(!ext||typeof ext!=="object"){ext=window.external={};}' +
      'var api={' +
      '  version:"1.5.2",' +
      '  isInstalled:function(name,ns,cb){' +
      '    var done=function(r){try{if(typeof cb==="function")cb(r);}catch(e){}};' +
      '    var parse=function(raw){' +
      '      if(raw&&typeof raw==="object")return raw;' +
      '      try{var v=JSON.parse(raw);return typeof v==="string"?JSON.parse(v):v;}' +
      '      catch(e){return {installed:false,version:""};}' +
      '    };' +
      '    try{var b=window.khGMBridge;' +
      '      if(b&&typeof b.scriptInstalled==="function"){' +
      '        b.scriptInstalled(0,String(name||""),String(ns||"")).then(function(raw){' +
      '          done(parse(raw));' +
      '        }).catch(function(){done({installed:false,version:""});});' +
      '      }else{done({installed:false,version:""});}' +
      '    }catch(e){done({installed:false,version:""});}' +
      '  }' +
      '};' +
      'if(!ext.Scriptcat)ext.Scriptcat=api;' +
      'if(!ext.Tampermonkey)ext.Tampermonkey=api;' +
      '}catch(e){}})();';
  }

  private desktopCompatScripts(): Array<ScriptItem> {
    // 文档起点恢复应用接管的 CSS 根缩放，避免页面重载时先按 100% 绘制再跳变。
    const zoomJs: string =
      '(function(){try{var z=(Number(localStorage.getItem("__khZoomPct"))||100)/100;' +
      'z=Math.max(0.25,Math.min(5,z));' +
      'function a(){try{document.documentElement.style.setProperty("zoom",String(z),"important");' +
      'if(document.body)document.body.style.setProperty("zoom",String(z),"important");}catch(e){}}' +
      'a();document.addEventListener("DOMContentLoaded",a,{once:true});}catch(e){}})();';
    const out: Array<ScriptItem> = [
      { script: zoomJs, scriptRules: ['*'] },
      { script: this.formFillScript(), scriptRules: ['*'] }
    ];
    if (this.scriptPolyfill) {
      out.push({ script: this.userScriptManagerShimJs(), scriptRules: ['*'] });
    }
    if (this.settings.userAgentMode === 'mobile') { return out; }
    const js: string =
      '(function(){try{if(typeof window.orientation!=="undefined"){' +
      'try{Object.defineProperty(window,"orientation",{value:undefined,configurable:true});}' +
      'catch(e){try{window.orientation=undefined;}catch(e2){}}' +
      '}}catch(e){}})();';
    out.push({ script: js, scriptRules: ['*'] });
    return out;
  }

  /**
   * Edge 式非密码表单记忆（「暗号」/2FA/邀请码等文本字段）：
   * - 只记住，绝不自动填充——2FA 类验证码自动填旧值会直接导致验证失败；
   * - 点击/聚焦输入框时弹出已记住的值供选择，用户点选后才填入；
   * - 登录表单（含 password 框）完全跳过，避免与密码管理器重复。
   */
  private formFillScript(): string {
    return '(function(){' +
      'if(window.__khFormMem)return;window.__khFormMem=1;' +
      'function vis(n){var r=n.getBoundingClientRect();return r.width>0&&r.height>0;}' +
      'function isText(n){var t=(n.type||"text").toLowerCase();' +
      'return t!=="password"&&t!=="hidden"&&t!=="submit"&&t!=="button"&&t!=="checkbox"&&t!=="radio"&&t!=="file";}' +
      'function keyOf(n){return (n.name||n.id||n.getAttribute("placeholder")||n.getAttribute("aria-label")||"").trim();}' +
      'function fields(scope){' +
      'var form=scope&&scope.closest?scope.closest("form"):null;' +
      'if(form&&form.querySelector("input[type=password]"))return [];' +
      'var nodes=[].slice.call((form||scope||document).querySelectorAll("input,textarea"));' +
      'var out=[];' +
      'for(var i=0;i<nodes.length;i++){var n=nodes[i];' +
      'if(!isText(n)||n.disabled||n.readOnly||!vis(n))continue;' +
      'var v=(n.value||"").trim();if(v.length===0||v.length>200)continue;' +
      'var k=keyOf(n);if(k.length===0||k.length>80)continue;' +
      'out.push({field:k,value:v});}' +
      'return out;}' +
      'function report(arr){try{if(arr.length>0&&window.khPwdBridge&&window.khPwdBridge.formSubmit)' +
      'window.khPwdBridge.formSubmit(location.origin,JSON.stringify(arr));}catch(e){}}' +
      'function saved(){try{if(!window.khPwdBridge||!window.khPwdBridge.formsFor)return [];' +
      'var a=JSON.parse(window.khPwdBridge.formsFor(location.origin)||"[]");return Array.isArray(a)?a:[];}catch(e){return [];}}' +
      'function fire(n){try{n.dispatchEvent(new Event("input",{bubbles:true}));' +
      'n.dispatchEvent(new Event("change",{bubbles:true}));}catch(e){}}' +
      'function closeMenu(){var old=document.getElementById("__khFormMenu");if(old&&old.parentNode)old.parentNode.removeChild(old);}' +
      'function showMenu(n){' +
      'closeMenu();' +
      'if(n.disabled||n.readOnly||(n.value||"").length>0||!vis(n))return;' +
      'var k=keyOf(n);if(k.length===0)return;' +
      'var data=saved(),vals=[],seen={};' +
      'for(var i=data.length-1;i>=0;i--){if(data[i].field===k&&!seen[data[i].value]){' +
      'seen[data[i].value]=1;vals.push(data[i].value);}}' +
      'if(vals.length===0)return;' +
      'var box=document.createElement("div");box.id="__khFormMenu";' +
      'var r=n.getBoundingClientRect();' +
      'var dark=window.matchMedia&&window.matchMedia("(prefers-color-scheme: dark)").matches;' +
      'box.style.cssText="position:fixed;z-index:2147483647;min-width:" + Math.max(160,r.width) + "px;" +' +
      '"max-width:360px;max-height:200px;overflow:auto;margin-top:2px;border-radius:8px;" +' +
      '"border:1px solid " + (dark?"#3C4043":"#DADCE0") + ";background:" + (dark?"#292A2D":"#FFFFFF") + ";" +' +
      '"box-shadow:0 6px 20px rgba(0,0,0,.22);font:13px/1.4 sans-serif;color:" + (dark?"#E8EAED":"#202124") + ";";' +
      'box.style.left=Math.min(r.left,window.innerWidth-370)+"px";' +
      'box.style.top=Math.min(r.bottom+2,window.innerHeight-210)+"px";' +
      'var title=document.createElement("div");title.textContent="已记住的内容（点击填入）";' +
      'title.style.cssText="padding:5px 10px;font-size:11px;opacity:.65;border-bottom:1px solid " + (dark?"#3C4043":"#EEE") + ";";' +
      'box.appendChild(title);' +
      'for(var j=0;j<vals.length;j++){(function(v){' +
      'var item=document.createElement("div");item.textContent=v;' +
      'item.style.cssText="padding:7px 10px;cursor:pointer;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;";' +
      'item.onmouseenter=function(){this.style.background=dark?"#3C4043":"#E8F0FE";};' +
      'item.onmouseleave=function(){this.style.background="transparent";};' +
      'item.onmousedown=function(e){e.preventDefault();n.value=v;fire(n);closeMenu();};' +
      'box.appendChild(item);' +
      '})(vals[j]);}' +
      '(document.body||document.documentElement).appendChild(box);}' +
      'document.addEventListener("submit",function(e){report(fields(e.target));},true);' +
      'document.addEventListener("click",function(e){' +
      'if(e.target&&e.target.id==="__khFormMenu"){e.stopPropagation();return;}' +
      'closeMenu();' +
      'var inp=e.target&&e.target.closest?e.target.closest("input,textarea"):null;' +
      'if(inp&&isText(inp)){showMenu(inp);return;}' +
      'var b=e.target&&e.target.closest?e.target.closest("button,input[type=submit],a.btn"):null;' +
      'if(!b)return;var txt=((b.textContent||b.value||"").trim());' +
      'if(!/提交|确认|验证|兑换|领取|激活|确定|绑定|Submit|Confirm/i.test(txt))return;' +
      'setTimeout(function(){report(fields(document));},80);' +
      '},true);' +
      'document.addEventListener("focusin",function(e){if(e.target&&isText(e.target))showMenu(e.target);},true);' +
      'document.addEventListener("keydown",function(e){if(e.key==="Escape")closeMenu();},true);' +
      '})();';
  }

  /** 页面侧通用钩子：键盘兜底 + 视频倍速兜底（同源 iframe 也能覆盖）。 */
  private browserHooksScript(): string {
    return [
      '(function(){',
      'window.__khLinksNewTab=' + (this.settings.openLinksInNewTab ? 'true' : 'false') + ';',
      'window.__khPopupOpenMode=' + (this.settings.popupOpenMode === 'current' ? '"current"' : '"newtab"') + ';',
      'if(window.__khBrowserHooks)return;window.__khBrowserHooks=1;',
      // v2.40 修正：绝不再全局劫持普通 <a> 点击。Chrome/Edge 只对网页明确写了
      // target="_blank" 的链接才新标签打开；普通链接走内核原生导航，Referer 自动带、
      // 站点自己的 JS（百度登录弹层、sh315 Referer 校验）完整执行。旧版在捕获阶段
      // stopPropagation 所有链接，掐断站点 JS 又丢了 Referer，是两次 bug 的共同根因。
      // 登录/SSO/验证码类 URL 一律交还页面 JS，即使带 target=_blank 也不接管。
      'document.addEventListener("click",function(e){' +
      '  if(!window.__khLinksNewTab)return;' +
      '  if(e.defaultPrevented||e.button!==0||e.ctrlKey||e.metaKey||e.shiftKey||e.altKey)return;' +
      '  var n=e.target;while(n&&n.tagName!=="A")n=n.parentNode;' +
      '  if(!n||!n.href)return;' +
      '  var href=n.href;var t=(n.getAttribute("target")||"").toLowerCase();' +
      '  if(t!=="_blank")return;' +
      '  if(n.hasAttribute("download"))return;' +
      '  if(!/^https?:/i.test(href))return;' +
      '  if(/(^|[\\/])(passport|login|signin|sign-in|sso|auth|oauth|account|accounts|security|verify|captcha)([.\\/?#]|$)/i.test(href)' +
      '     || /[?&#\\/](login|signin|sso|auth|oauth|passport)(=|&|\\/|$|\\?)/i.test(href))return;' +
      '  var b=window.khGMBridge;if(!b||!b.openInTab)return;' +
      '  e.preventDefault();e.stopPropagation();' +
      '  try{b.openInTab(0,href,location.href);}catch(err){}' +
      '},true);',
      // Chrome：target="_blank" 的表单提交同样在新标签打开。ArkWeb 内核会在当前 Web 组件里
      // 直接导航，B站搜索框等站点用 form target=_blank 提交时会覆盖当前页面，必须显式接管。
      'document.addEventListener("submit",function(e){' +
      '  if(!window.__khLinksNewTab)return;' +
      '  var f=e.target;if(!f||f.tagName!=="FORM")return;' +
      '  var t=(f.getAttribute("target")||"").toLowerCase();if(t!=="_blank")return;' +
      '  var b=window.khGMBridge;if(!b||!b.openInTab)return;' +
      '  var m=(f.getAttribute("method")||"get").toLowerCase();if(m!=="get")return;' +
      '  var raw=String(f.action||"");if(!raw)raw=String(f.getAttribute("action")||"");' +
      '  var href=raw;try{href=new URL(raw,location.href).href;}catch(err){}' +
      '  if(!/^https?:/i.test(href))return;' +
      '  if(/[?&#\\/](login|signin|sso|auth|oauth|passport)(=|&|\\/|$|\\?)/i.test(href))return;' +
      '  var q=[];var es=f.elements;for(var i=0;i<es.length;i++){var el=es[i];' +
      '    if(!el.name||el.disabled)continue;' +
      '    if(el.type==="checkbox"||el.type==="radio"){if(!el.checked)continue;}' +
      '    if(el.type==="submit"||el.type==="button"||el.type==="reset"||el.type==="image")continue;' +
      '    q.push(encodeURIComponent(el.name)+"="+encodeURIComponent(el.value||""));}' +
      '  if(q.length>0)href+=(href.indexOf("?")>=0?"&":"?")+q.join("&");' +
      '  e.preventDefault();e.stopPropagation();' +
      '  try{b.openInTab(0,href,location.href);}catch(err){}' +
      '},true);',
      // Chrome：window.open(url, '_blank') 默认新标签；ArkWeb 内核在当前 Web 导航，一并接管。
      '(function(){var orig=window.open;window.open=function(u,t,f){' +
      '  if(window.__khLinksNewTab&&typeof u==="string"&&u.length>0&&' +
      '     (!f||String(f).length===0)&&(!t||t==="_blank"||t==="new")){' +
      '    var href=u;try{href=new URL(u,location.href).href;}catch(err){}' +
      '    if(/^https?:/i.test(href)&&' +
      '       !/[?&#\\/](login|signin|sso|auth|oauth|passport)(=|&|\\/|$|\\?)/i.test(href)){' +
      '      if(window.__khPopupOpenMode==="current"){location.href=href;return null;}' +
      '      var b=window.khGMBridge;if(b&&b.openInTab){try{b.openInTab(0,href,location.href);return null;}catch(err){}}}' +
      '  }' +
      '  return orig.apply(window,arguments);};})();',
      // Ctrl+滚轮缩放完全交还 ArkWeb 内核原生处理（Web.zoomAccess(true) 已开启）。
      // v2.38 曾在此劫持 wheel 转成伪按键走 textZoomRatio，那是「文字缩放」不是整页缩放，
      // 破坏了原本好好的 Ctrl+鼠标滚轮网页缩放——已删除，不要再恢复这段劫持。
      'document.addEventListener("keydown",function(e){',
      '  var b=window.khKeyBridge;if(!b||!b.handle)return;',
      '  var k=e.key||"";var handled=b.handle(k,!!(e.ctrlKey||e.metaKey),!!e.shiftKey,!!e.altKey);',
      '  if(handled){e.preventDefault();e.stopPropagation();}',
      '},true);',
      // 标准 DOM 全屏事件：即使内核 onFullScreenEnter 不到达也能让浏览器 UI 让位。
      // 独立标记 + 重试：本脚本也会在 document-start 注入，那时 document 可能还没准备好。
      'var khFsInstall=function(){',
      '  if(window.__khFsHook)return true;var d=document;if(!d||!d.addEventListener)return false;',
      '  var notify=function(force){var b=window.khFullscreenBridge;if(!b||!b.notify)return;',
      '    var on=(force===undefined)?!!(d.fullscreenElement||d.webkitFullscreenElement||d.mozFullScreenElement):!!force;',
      '    b.notify(on);};',
      '  d.addEventListener("fullscreenchange",function(){notify();},true);',
      '  d.addEventListener("webkitfullscreenchange",function(){notify();},true);',
      '  d.addEventListener("mozfullscreenchange",function(){notify();},true);',
      '  d.addEventListener("webkitbeginfullscreen",function(){notify(true);},true);',
      '  d.addEventListener("webkitendfullscreen",function(){notify(false);},true);',
      '  window.__khFsHook=1;return true;};',
      'if(!khFsInstall()){setTimeout(khFsInstall,0);setTimeout(khFsInstall,300);}',
      'var allVideos=function(){var out=[];var walk=function(d){try{var vs=d.querySelectorAll("video");for(var i=0;i<vs.length;i++)out.push(vs[i]);var fs=d.querySelectorAll("iframe");for(var j=0;j<fs.length;j++){try{if(fs[j].contentDocument)walk(fs[j].contentDocument);}catch(e){}}}catch(e){}};walk(document);return out;};',
      // WebKit/Chromium 的 preservesPitch 默认为 true；站点脚本可能改成 false，这里显式恢复，避免倍速变调。
      'var keepPitch=function(v){try{v.preservesPitch=true;}catch(e){}try{v.webkitPreservesPitch=true;}catch(e){}try{v.mozPreservesPitch=true;}catch(e){}};',
      'window.__khSetVideoSpeed=function(r){r=parseFloat(r);if(!(r>0))return;window.__khSpeed=r;try{localStorage.setItem("kh_video_speed",String(r));}catch(e){}var vs=allVideos();for(var i=0;i<vs.length;i++){try{keepPitch(vs[i]);vs[i].playbackRate=r;}catch(e){}}};',
      'var saved=0;try{saved=parseFloat(localStorage.getItem("kh_video_speed")||"0")||0;}catch(e){}',
      // 倍速不再常驻 setInterval：有视频时按事件驱动并做 400ms 节流；
      // 没有视频时只做有限次重试，之后靠 play/timeupdate 事件唤醒。
      'if(saved>0){window.__khSpeed=saved;var tries=0,last=0;var apply=function(force){var now=Date.now();if(!force&&now-last<400)return;last=now;var vs=allVideos();for(var i=0;i<vs.length;i++){try{keepPitch(vs[i]);if(Math.abs(vs[i].playbackRate-saved)>0.01)vs[i].playbackRate=saved;}catch(e){}}if(vs.length===0&&tries<12){tries++;setTimeout(function(){apply(true);},700);}};apply(true);document.addEventListener("play",function(){apply(true);},true);document.addEventListener("timeupdate",function(){apply(false);},true);}',
      'document.addEventListener("click",function(e){var t=e.target;if(!t||!t.textContent)return;var s=String(t.textContent).trim();if(s.charAt(s.length-1)!=="x"&&s.charAt(s.length-1)!=="X")return;var r=parseFloat(s);if(r>=0.25&&r<=16)setTimeout(function(){window.__khSetVideoSpeed(r);},60);},true);',
      '})();'
    ].join('\n');
  }

  // ---------- 右键上下文菜单 ----------
  private closeCtxMenu(): void {
    this.ctxVisible = false;
    this.ctxResult?.closeContextMenu();
    this.ctxResult = undefined;
  }

  private copyText(text: string): void {
    const data: pasteboard.PasteData = pasteboard.createData('text/plain', text);
    pasteboard.getSystemPasteboard().setData(data, (error) => {
      if (!error) {
        promptAction.showToast({ message: '已复制到剪贴板', duration: 1200 });
      }
    });
  }

  /** v2.59：统一右键菜单处理，主 Web 与拆分 Web 共用；side 指定菜单作用于哪一侧。 */
  private handleContextMenu(event: OnContextMenuShowEvent, side: string): boolean {
    if (!event) { return false; }
    if (this.splitActive) { this.splitFocus = side; }
    this.ctxResult = event.result;
    const p: WebContextMenuParam = event.param;
    const filtered: string = p.getLinkUrl();
    const raw: string = p.getUnfilteredLinkUrl();
    this.ctxLinkUrl = filtered.length > 0 ? filtered : raw;
    this.ctxImageUrl = p.existsImageContents() ? p.getSourceUrl() : '';
    if (this.ctxLinkUrl.length === 0 && this.ctxImageUrl.length > 0) {
      this.ctxLinkUrl = this.ctxImageUrl;
    }
    this.ctxSelection = p.getSelectionText();
    this.ctxHasLink = this.ctxLinkUrl.length > 0;
    this.ctxHasImage = p.existsImageContents();
    this.ctxHasSelection = this.ctxSelection.length > 0;
    this.ctxEditable = p.isEditable();
    this.ctxEngineMenu = false;
    this.ctxX = this.uiCtx.px2vp(p.x());
    this.ctxY = this.uiCtx.px2vp(p.y());
    const menuW: number = 230;
    const menuH: number = 400;
    // v2.59 修复：右键菜单浮层定位在整个 Web 覆盖层，但 p.x()/p.y() 是相对「被点的那个 Web」
    // 的坐标。拆分后右窗格的 p.x() 只有半区宽，必须补上窗格起始偏移，否则菜单跑到左侧。
    // 偏移取窗格的真实屏幕位置（受反转/上下布局影响），不是 side 名称本身。
    let paneX: number = 0;
    let paneY: number = 0;
    if (this.splitActive) {
      if (this.splitVertical) {
        // 上下布局：right(splitPane) 未反转在下半、反转在上半
        const rightPaneInLower: boolean = !this.splitReversed;
        const paneInLower: boolean = side === 'right' ? rightPaneInLower : !rightPaneInLower;
        if (paneInLower) { paneY = this.webAreaHeight / 2; }
      } else {
        // 左右布局：right(splitPane) 未反转在右半、反转在左半
        const rightPaneInRight: boolean = !this.splitReversed;
        const paneInRight: boolean = side === 'right' ? rightPaneInRight : !rightPaneInRight;
        if (paneInRight) { paneX = this.webAreaWidth / 2; }
      }
    }
    this.ctxMenuX = Math.max(0, Math.min(this.ctxX + paneX, this.webAreaWidth - menuW));
    this.ctxMenuY = Math.max(0, Math.min(this.ctxY + paneY, this.webAreaHeight - menuH));
    this.ctxVisible = true;
    return true;
  }

  private ctxOpenInNewTab(): void {
    const url: string = this.ctxLinkUrl;
    this.closeCtxMenu();
    if (url.length === 0) { return; }
    // v2.60：拆分层只导航已有窗格，不再新建 Web 组件。
    if (this.splitActive && this.splitOpenLinksInRight) {
      this.openSplitWith(url);
    } else {
      this.addTab(url, false);
    }
  }

  /** 当前标签的配对标签。永远从 tabs 实时取，避免整体替换数组后指针过期。 */
  private partnerTab(): TabItem | undefined {
    const act: TabItem | undefined = this.activeTab();
    if (!act || act.splitWithId === undefined || act.splitWithId < 0) { return undefined; }
    return this.tabs.find((t: TabItem) => t.id === act.splitWithId);
  }

  /** 双向解除拆分关系；只改关系字段，绝不碰 Web/controller。 */
  private unlinkSplit(id: number): boolean {
    const tab: TabItem | undefined = this.tabs.find((t: TabItem) => t.id === id);
    if (!tab || tab.splitWithId === undefined) { return false; }
    const peerId: number = tab.splitWithId;
    tab.splitWithId = undefined;
    const peer: TabItem | undefined = this.tabs.find((t: TabItem) => t.id === peerId);
    if (peer) { peer.splitWithId = undefined; }
    return true;
  }

  /** 切换标签后，按该标签自己的拆分关系恢复 UI（第三个标签默认单窗格）。 */
  private syncSplitFromActive(): void {
    const peer: TabItem | undefined = this.partnerTab();
    this.splitPartnerId = peer ? peer.id : -1;
    this.splitActive = peer !== undefined;
    this.splitPickerVisible = false;
    this.splitFocus = 'left';   // 切到一对拆分标签时，默认焦点在当前（主）标签
    this.splitTitle = peer ? (peer.title.length > 0 ? peer.title : titleFromUrl(peer.url)) : '';
    this.splitMiniTitle = '';
  }

  /** 标签在当前布局里的逻辑侧：''=不参与，left=主标签，right=配对标签 */
  private splitRole(id: number): string {
    if (!this.splitActive) { return ''; }
    const act: TabItem | undefined = this.activeTab();
    if (!act) { return ''; }
    if (id === act.id) { return 'left'; }
    if (id === this.splitPartnerId) { return 'right'; }
    return '';
  }

  /** 窗格几何：拆分只改变已有 Web 所在 Stack 的尺寸/位置，不创建/销毁 Web。 */
  private paneWidthFor(tab: TabItem): number {
    if (!this.splitActive || this.splitRole(tab.id) === '') { return this.webAreaWidth; }
    return this.splitVertical ? this.webAreaWidth : this.webAreaWidth / 2;
  }

  private paneHeightFor(tab: TabItem): number {
    if (!this.splitActive || this.splitRole(tab.id) === '') { return this.webAreaHeight; }
    return this.splitVertical ? this.webAreaHeight / 2 : this.webAreaHeight;
  }

  private paneXFor(tab: TabItem): number {
    if (!this.splitActive || this.splitVertical) { return 0; }
    const role: string = this.splitRole(tab.id);
    if (role === '') { return 0; }
    const partnerOnRight: boolean = !this.splitReversed;
    const onRight: boolean = role === 'right' ? partnerOnRight : !partnerOnRight;
    return onRight ? this.webAreaWidth / 2 : 0;
  }

  private paneYFor(tab: TabItem): number {
    if (!this.splitActive || !this.splitVertical) { return 0; }
    const role: string = this.splitRole(tab.id);
    if (role === '') { return 0; }
    const partnerBelow: boolean = !this.splitReversed;
    const below: boolean = role === 'right' ? partnerBelow : !partnerBelow;
    return below ? this.webAreaHeight / 2 : 0;
  }

  private paneVisibility(tab: TabItem): Visibility {
    if (!this.tabs.some((t: TabItem) => t.id === tab.id)) { return Visibility.None; }
    if (!this.splitActive) { return this.tabVisibility(tab); }
    return this.splitRole(tab.id) === '' ? Visibility.Hidden : Visibility.Visible;
  }

  private paneZIndex(tab: TabItem): number {
    if (!this.tabs.some((t: TabItem) => t.id === tab.id)) { return 0; }
    // v2.68：非拆分态必须走 tabZIndex（活动标签=100、后台=1）。
    // 之前非拆分态也用 splitRole 判断：splitRole 在非拆分态恒为 ''，于是所有标签
    // zIndex 都是 1，切标签只靠 ForEach 绘制顺序——正在播放视频的后台标签因
    // tabVisibility() 保持 Visible，绘制在活动标签之后就会盖住它，表现就是
    // 「点其他标签却还是显示新华网画面」。拆分态仍按逻辑侧分层。
    if (!this.splitActive) { return this.tabZIndex(tab); }
    return this.splitRole(tab.id) !== '' ? 100 : 1;
  }

  /** 在右侧窗格打开链接：已有配对则直接导航它；否则新建标签并与当前标签配对。 */
  private openSplitWith(url: string): void {
    if (url.length === 0 || url === HOME_URL) {
      promptAction.showToast({ message: '请先打开网页再拆分', duration: 1400 });
      return;
    }
    const owner: TabItem | undefined = this.activeTab();
    if (!owner) { return; }
    const peer: TabItem | undefined = this.partnerTab();
    if (peer) {
      peer.url = url;
      peer.title = titleFromUrl(url);
      this.splitTitle = peer.title;
      this.addressInput = url;
      this.splitFocus = 'right';
      try { peer.controller.loadUrl(url); } catch (e) { /* 未 attach 时由 src 兜底 */ }
      return;
    }
    this.addTab(url, false);
    const created: TabItem | undefined = this.activeTab();
    if (!created || created.id === owner.id) { return; }
    owner.splitWithId = created.id;
    created.splitWithId = owner.id;
    this.activeTabId = owner.id;
    this.addressInput = owner.url;
    this.tabs = this.tabs.slice();
    this.splitPartnerId = created.id;
    this.splitTitle = titleFromUrl(url);
    this.splitActive = true;
    this.splitPickerVisible = false;
    this.splitFocus = 'right';
  }

  /** 标签右键「在拆分视图中打开」：直接复用那个标签的 Web，不新建。 */
  private startSplitView(tab: TabItem): void {
    this.chooseSplitTab(tab);
  }

  private ctxOpenInSplit(): void {
    const url: string = this.ctxLinkUrl;
    this.closeCtxMenu();
    this.openSplitWith(url);
  }

  /**
   * Chrome 式入口：点拆分按钮把当前页缩到一侧，另一侧显示标签选择器。
   * 已在拆分态则只解除这一对的关系，不做任何页面导航。
   */
  private toggleSplitCurrent(): void {
    if (this.splitActive) {
      this.closeSplitView();
      return;
    }
    const act: TabItem | undefined = this.activeTab();
    if (!act || act.home || act.feature.length > 0) {
      promptAction.showToast({ message: '请先打开网页再拆分', duration: 1400 });
      return;
    }
    this.splitActive = true;    // 主布局分栏：当前页在左半，右半是选择器
    this.splitPickerVisible = true;
    this.splitPartnerId = -1;
    this.splitFocus = 'left';
  }

  /** 从选择器挑一个已打开标签进入右窗格：只建立关系 + 改布局，原 Web 原样保留。 */
  private chooseSplitTab(tab: TabItem): void {
    const url: string = tab.url.length > 0 ? tab.url : tab.initUrl;
    if (url.length === 0 || url === HOME_URL || tab.home || tab.feature.length > 0) {
      promptAction.showToast({ message: '该标签页无可拆分的网页', duration: 1200 });
      return;
    }
    const act: TabItem | undefined = this.activeTab();
    if (!act || act.id === tab.id) {
      promptAction.showToast({ message: '不能和自己拆分', duration: 1200 });
      return;
    }
    this.unlinkSplit(act.id);
    this.unlinkSplit(tab.id);
    act.splitWithId = tab.id;
    tab.splitWithId = act.id;
    this.tabs = this.tabs.slice();
    this.splitPartnerId = tab.id;
    this.splitTitle = tab.title.length > 0 ? tab.title : titleFromUrl(url);
    this.splitPickerVisible = false;
    this.splitActive = true;
    this.splitFocus = 'right';
  }

  /** 只清拆分关系；配对标签仍是普通标签，页面不重新加载。 */
  private closeSplitView(): void {
    if (!this.splitActive && !this.splitPickerVisible) { return; }
    const act: TabItem | undefined = this.activeTab();
    if (act && this.unlinkSplit(act.id)) { this.tabs = this.tabs.slice(); }
    this.splitPartnerId = -1;
    this.splitTitle = '';
    this.splitActive = false;
    this.splitPickerVisible = false;
    this.splitFocus = 'right';
    this.splitMiniTitle = '';
  }

  /** 关闭左侧视图 = 右侧网页变主标签（仅换 activeTabId，不新建 Web） */
  private closeSplitLeft(): void {
    const peer: TabItem | undefined = this.partnerTab();
    if (peer) {
      this.activeTabId = peer.id;
      this.addressInput = peer.url;
    }
    this.closeSplitView();
  }

  /** 关闭右侧视图 = 退出拆分，左侧主标签保持不变 */
  private closeSplitRight(): void {
    this.closeSplitView();
  }

  /** 反转视图：左右（或上下）两窗格互换位置 */
  private reverseSplit(): void {
    this.splitReversed = !this.splitReversed;
  }

  /** 切换上下 / 左右布局 */
  private toggleSplitVertical(): void {
    this.splitVertical = !this.splitVertical;
  }

  /** 点击某一侧 → 焦点切到该侧（left=当前标签，right=配对标签） */
  private focusSplit(side: string): void {
    if (!this.splitActive) { return; }
    this.splitFocus = side;
    const tab: TabItem | undefined = side === 'right' ? this.partnerTab() : this.activeTab();
    if (tab) { this.addressInput = tab.url; }
  }

  /** 当前焦点标签（拆分时按 splitFocus，否则主标签） */
  private focusedTab(): TabItem | undefined {
    if (this.splitActive && this.splitFocus === 'right') {
      const peer: TabItem | undefined = this.partnerTab();
      if (peer) { return peer; }
    }
    return this.activeTab();
  }

  /** 当前焦点 controller：右键菜单/导航都作用于它 */
  private focusedController(): webview.WebviewController | undefined {
    const tab: TabItem | undefined = this.focusedTab();
    return tab ? tab.controller : undefined;
  }

  private splitController(): webview.WebviewController | undefined {
    const peer: TabItem | undefined = this.partnerTab();
    return peer ? peer.controller : undefined;
  }

  private splitGoBack(): void {
    try { this.splitController()?.backward(); } catch (e) { /* 尚未加载 */ }
  }

  private splitGoForward(): void {
    try { this.splitController()?.forward(); } catch (e) { /* 尚未加载 */ }
  }

  private splitRefresh(): void {
    try { this.splitController()?.refresh(); } catch (e) { /* 尚未加载 */ }
  }

  private ctxOpenInCurrentTab(): void {
    const url: string = this.ctxLinkUrl;
    this.closeCtxMenu();
    if (url.length > 0) { this.navigateTo(url); }
  }

  private ctxSearchSelection(): void {
    const text: string = this.ctxSelection.trim();
    this.closeCtxMenu();
    if (text.length === 0) { return; }
    const engine: string = this.settings.searchEngine;
    // Chrome：右键「使用默认引擎搜索」在新标签页打开结果，保留当前页面。
    this.addTab(engine.replace('{q}', encodeURIComponent(text)), false);
  }

  private ctxCopyLink(): void {
    const url: string = this.ctxLinkUrl;
    this.closeCtxMenu();
    if (url.length > 0) {
      this.copyText(url);
    }
  }

  private ctxCopyImage(): void {
    const r: WebContextMenuResult | undefined = this.ctxResult;
    this.closeCtxMenu();
    r?.copyImage();
  }

  private ctxCopyImageUrl(): void {
    const url: string = this.ctxImageUrl;
    this.closeCtxMenu();
    if (url.length > 0) {
      this.copyText(url);
    }
  }

  private ctxAction(action: string): void {
    const r: WebContextMenuResult | undefined = this.ctxResult;
    this.closeCtxMenu();
    if (!r) { return; }
    if (action === 'copy') { r.copy(); }
    else if (action === 'cut') { r.cut(); }
    else if (action === 'paste') { r.paste(); }
    else if (action === 'selectAll') { r.selectAll(); }
  }

  private ctxViewSource(): void {
    const c: webview.WebviewController | undefined = this.findableController();
    this.closeCtxMenu();
    if (!c) {
      promptAction.showToast({ message: '请先打开一个网页再查看源代码', duration: 1600 });
      return;
    }
    this.safeRunJs(c, 'document.documentElement.outerHTML', (data: string) => {
      this.pageSource = data;
      this.panel = 'source';
    });
  }

  /** 右键「使用 <引擎> 搜索」：可指定引擎模板，选中文字为空时退回地址栏输入 */
  private ctxSearchWithEngine(template: string, name: string): void {
    const text: string = this.ctxSelection.trim();
    this.closeCtxMenu();
    if (text.length === 0) { return; }
    // Chrome：右键切换引擎搜索同样在新标签页打开结果。
    this.addTab(template.replace('{q}', encodeURIComponent(text)), false);
    promptAction.showToast({ message: `使用${name}搜索`, duration: 1200 });
  }

  /** 打开「使用其他搜索引擎」子菜单 */
  private ctxShowEngineMenu(): void {
    this.ctxEngineMenu = true;
  }

  /** 复制指向突出显示内容的链接：取选中文本所在 <a> 的 href，无链接则复制选中文本 */
  private ctxCopySelectionLink(): void {
    const sel: string = this.ctxSelection.trim();
    this.closeCtxMenu();
    if (sel.length === 0) { return; }
    const c: webview.WebviewController | undefined = this.activeController();
    if (!c) { this.copyText(sel); return; }
    // 从选区向上找最近的 <a href>；找不到就退化为复制选中文字本身。
    const js: string =
      '(function(){var s=window.getSelection();if(!s||s.rangeCount===0)return "";' +
      'var n=s.anchorNode;while(n&&n.nodeType!==1)n=n.parentNode;' +
      'while(n){if(n.tagName&&n.tagName.toLowerCase()==="a"&&n.href)return n.href;' +
      'n=n.parentNode;}return "";})()';
    c.runJavaScript(js).then((r: string) => {
      const href: string = (r || '').trim();
      this.copyText(href.length > 0 ? href : sel);
    }).catch(() => { this.copyText(sel); });
  }

  /**
   * 另存为：把当前页 HTML 存成用户可见的离线网页。
   * 先落应用沙箱，再拉起系统 DocumentViewPicker.save() 让用户命名并选择保存位置，
   * 最后复制到用户目录并回写下载记录；绝不只写沙箱却提示"已保存"（用户目录里找不到）。
   */
  private async ctxSaveAs(): Promise<void> {
    const tab: TabItem | undefined = this.activeTab();
    this.closeCtxMenu();
    if (!tab || tab.home || tab.feature.length > 0) {
      promptAction.showToast({ message: '当前页无法另存', duration: 1400 });
      return;
    }
    const ctx: common.UIAbilityContext | undefined = this.context;
    const c: webview.WebviewController | undefined = tab.controller;
    if (!ctx || !c) { return; }
    // 先启动资源内联采集（样式 + 已加载图片转 data URI），再轮询读取 window.__khOfflineHtml。
    // 关键：ArkWeb runJavaScript 对字符串返回值会再包一层 JSON 引号，必须 parseJsString 解包，
    // 否则写进 .html 的不是 HTML 而是带 \" 转义的源码文本（华为浏览器打开只见字符）。
    let collected: string = '';
    try { c.runJavaScript(this.completeOfflineCollector()).catch(() => {}); } catch (e) { /* ignore */ }
    for (let i: number = 0; i < 40; i++) {
      await new Promise<void>((resolve: () => void) => { setTimeout(resolve, 250); });
      try {
        const raw: string = await c.runJavaScript('String(window.__khOfflineHtml||"")');
        collected = this.parseJsString(raw);
      } catch (e) { /* 页面可能尚未 attach */ }
      if (collected.length > 200) { break; }
    }
    if (collected.length <= 200) {
      try {
        const raw: string = await c.runJavaScript('document.documentElement.outerHTML');
        collected = this.parseJsString(raw);
      } catch (e) {
        promptAction.showToast({ message: '无法读取页面内容', duration: 1500 });
        return;
      }
    }
    if (collected.length <= 0 || collected.charAt(0) !== '<') {
      promptAction.showToast({ message: '无法读取完整页面内容', duration: 1500 });
      return;
    }
    let path: string = '';
    try {
      const dir: string = ctx.filesDir + '/Download';
      // 13900015 = File exists：目录已存在时 mkdirSync 会抛错，必须先判存在再创建。
      try {
        if (!fileIo.accessSync(dir)) { fileIo.mkdirSync(dir, true); }
      } catch (e) { /* 并发创建时目录可能刚被别的流程建好 */ }
      const name: string = this.fileNameFromUrl(tab.url).replace(/[^A-Za-z0-9._-]/g, '_') || 'page';
      path = dir + '/' + Date.now().toString() + '_' + name + '.html';
      const f = fileIo.openSync(path, fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY);
      fileIo.writeSync(f.fd, collected);
      fileIo.closeSync(f);
      let size: number = collected.length;
      try { size = fileIo.statSync(path).size; } catch (e) { /* 用字符长度兜底 */ }
      const rec: DownloadRecord = {
        url: tab.url, fileName: name + '.html', mimeType: 'text/html',
        timestamp: Date.now(), localPath: path, status: '已完成', size: size
      };
      // 先写下载记录再导出到公共目录：即使系统选择器取消，下载管理里也能看到沙箱副本
      // 并可用「保存到下载目录」继续导出，不会出现「文件存了但下载管理里找不到」。
      await this.store.addDownload(rec);
      await this.refreshDownloads();
      const result: ExportResult = await exportDownloadToPublic(ctx, path, rec.fileName);
      if (!result.ok) {
        promptAction.showToast({
          message: result.error.length > 0 ? result.error : '未保存到下载目录（已保留在应用下载记录）',
          duration: 2600
        });
        return;
      }
      const savedName: string = this.fileNameFromPath(result.path);
      rec.fileName = savedName.length > 0 ? savedName : rec.fileName;
      rec.publicPath = result.path;
      rec.publicUri = result.uri;
      rec.status = '已完成 · 已保存到下载目录';
      const list: DownloadRecord[] = await this.store.getDownloads();
      const found: number = list.findIndex((d: DownloadRecord) =>
        d.url === rec.url && d.timestamp === rec.timestamp);
      if (found >= 0) { list[found] = rec; } else { list.unshift(rec); }
      await this.store.saveDownloads(list);
      await this.refreshDownloads();
      promptAction.showToast({ message: '已保存完整离线网页：' + rec.fileName, duration: 2600 });
    } catch (e) {
      promptAction.showToast({ message: '另存失败：' + JSON.stringify(e), duration: 2000 });
    }
  }

  /** 检查：显示页面统计信息（字数/词数/链接/图片，轻量开发者信息） */
  private ctxInspect(): void {
    this.closeCtxMenu();
    this.showPageStats();
  }

  /** 为当前页创建二维码：在浏览器内打开二维码图片页 */
  private ctxQRPage(): void {
    const tab: TabItem | undefined = this.activeTab();
    this.closeCtxMenu();
    if (!tab || tab.home || tab.feature.length > 0) { return; }
    this.navigateTo(qrCodeUrl(tab.url));
  }

  /** 翻译整页：按当前目标语言生成翻译跳转 */
  private ctxTranslatePage(): void {
    const tab: TabItem | undefined = this.activeTab();
    this.closeCtxMenu();
    if (!tab || tab.home || tab.feature.length > 0 || tab.url.length === 0) {
      promptAction.showToast({ message: '当前页无法翻译', duration: 1400 });
      return;
    }
    this.navigateTo(translatePageUrl(tab.url, this.translateToCode()));
  }

  // ---------- 下载管理 ----------
  /**
   * v2.68：识别「页面自动发起的媒体/静态资源请求」。
   * 视频站点（如新华网）播放时会对 3g.xinhuanet.com 之类的接口发起资源请求，
   * 内核偶尔按 Content-Type 把它当成下载，触发 onBeforeDownload → 弹下载气泡 +
   * onDownloadFailed toast「下载失败」，实际并非用户要下载的文件。这类请求静默取消。
   */
  private isPageMediaRequest(item: webview.WebDownloadItem): boolean {
    const mt: string = item.getMimeType();
    const mime: string = (mt.length > 0 ? mt : '').toLowerCase();
    const u: string = item.getUrl();
    const url: string = (u.length > 0 ? u : '').toLowerCase();
    const sf: string = item.getSuggestedFileName();
    const name: string = (sf.length > 0 ? sf : '').toLowerCase();
    if (mime.startsWith('video/') || mime.startsWith('audio/') || mime.startsWith('image/') ||
        mime.startsWith('text/') || mime.indexOf('javascript') >= 0 || mime.indexOf('json') >= 0 ||
        mime.indexOf('xml') >= 0 || mime.indexOf('mpegurl') >= 0 || mime.indexOf('mp4') >= 0) {
      return true;
    }
    const mediaExt: string[] = ['.m3u8', '.mp4', '.ts', '.flv', '.webm', '.mkv', '.mp3', '.m4a',
      '.aac', '.wav', '.ogg', '.jpg', '.jpeg', '.png', '.gif', '.webp', '.ico', '.css', '.js',
      '.json', '.xml', '.svg'];
    for (const ext of mediaExt) {
      if (url.indexOf(ext) >= 0 || name.endsWith(ext)) { return true; }
    }
    return false;
  }

  /** 可执行/安装类文件扩展名（Chrome DownloadItem::IsDangerous 的同级风险分类） */
  private isExecutableDownload(name: string): boolean {
    const lower: string = name.toLowerCase();
    const exts: string[] = ['.exe', '.msi', '.bat', '.cmd', '.com', '.scr', '.ps1', '.vbs',
      '.deb', '.rpm', '.appimage', '.apk', '.dmg', '.pkg', '.jar', '.sh', '.run', '.msix', '.appx'];
    for (const e of exts) {
      if (lower.endsWith(e)) { return true; }
    }
    return false;
  }

  /** 覆盖安装遗留的零字节残文件可直接复用；有效同名文件换名，异常文件也换名 */
  private shouldRenameDownloadPath(path: string): boolean {
    try {
      if (!fileIo.accessSync(path)) { return false; }
      const st: fileIo.Stat = fileIo.statSync(path);
      return st.size > 0;
    } catch (err) {
      return true;
    }
  }

  /**
   * 真实的 ArkWeb 下载委托：在 onBeforeDownload 里指定沙箱落盘路径，
   * 这样下载记录才有真实 localPath，"打开"才能打开文件而不是重复请求同一个 URL。
   */
  private attachDownloadDelegate(controller: webview.WebviewController): void {
    try {
      const delegate: webview.WebDownloadDelegate = new webview.WebDownloadDelegate();
      delegate.onBeforeDownload((item: webview.WebDownloadItem) => {
        // 页面自动的媒体/静态资源请求：静默取消，不弹气泡不报失败。
        if (this.isPageMediaRequest(item)) {
          this.canceledDownloads.add(item.getGuid());
          try { item.cancel(); } catch (e) { /* ignore */ }
          return;
        }
        const suggested: string = item.getSuggestedFileName();
        const preferred: string = this.preferredDownloadName(item.getUrl(), suggested);
        // 只替换路径非法字符，不再把中文名整体换成下划线（脚本名常含中文）
        const name: string = preferred.replace(/[\\/:*?"<>|]/g, '_');
        const dir: string = this.context ? this.context.filesDir + '/Download' : '';
        if (dir.length === 0) { return; }
        try { fileIo.mkdirSync(dir); } catch (_e) { /* 目录已存在 */ }
        // 沙箱内也保留真实文件名；同名时仅在扩展名前加 _1/_2，绝不用时间戳前缀冒充文件名。
        let path: string = dir + '/' + name;
        let seq: number = 1;
        // 覆盖安装后沙箱可能残留旧版本的半截/零字节同名文件，遇到后换名避免写坏或权限异常
        while (this.shouldRenameDownloadPath(path)) {
          const dot: number = name.lastIndexOf('.');
          const stem: string = dot > 0 ? name.substring(0, dot) : name;
          const ext: string = dot > 0 ? name.substring(dot) : '';
          path = dir + '/' + stem + '_' + seq.toString() + ext;
          seq++;
          if (seq > 999) { item.cancel(); return; }
        }
        this.downloadPaths.set(item.getGuid(), path);
        // v2.41：下载刚发起就登记到活跃列表，UI 立刻显示"正在下载"，不再等到下载完。
        this.downloadItems.set(item.getGuid(), item);
        // v2.43：刚发起时大小必然未知，percent 用 -1 表示"未知"，绝不拿 0 冒充真实进度。
        this.upsertActiveDownload({
          guid: item.getGuid(), fileName: preferred, url: item.getUrl(),
          percent: -1, received: 0,
          total: -1, speed: 0, status: '准备中', paused: false
        });
        // v2.41.1：下载一发起就自动弹出气泡，并启动轮询实时刷新进度
        this.downloadPopupVisible = true;
        this.startDownloadPolling();
        try { item.start(path); } catch (err) { console.error(`[download] start failed: ${JSON.stringify(err)}`); }
        // 自动下载项策略（对齐 Chromium AUTOMATIC_DOWNLOADS = ASK，不默认允许）：
        // 同一站点 10 秒内连续第 2 次及以上下载时按站点设置询问/屏蔽/放行。
        const dlOrigin: string = urlOrigin(item.getUrl());
        const dlNow: number = Date.now();
        const dlLast: number = this.autoDownloadOrigins.get(dlOrigin) ?? 0;
        const dlRepeated: boolean = dlOrigin.length > 0 && dlLast > 0 && dlNow - dlLast < 10000;
        if (dlOrigin.length > 0) { this.autoDownloadOrigins.set(dlOrigin, dlNow); }
        const autoState: string = this.siteContentState(item.getUrl(), 'autoDownload', 'ask');
        const checkDanger = (): void => {
          // 安全浏览（对齐 Chrome 危险下载确认）：可执行/安装类文件下载前二次确认。
          // 先暂停下载并弹窗，用户「保留」后恢复，「放弃」则取消，避免静默落地可执行文件。
          if (!this.settings.safeBrowsingWarning || !this.isExecutableDownload(preferred) ||
              this.safeBrowsingApproved.has(item.getUrl())) {
            return;
          }
          try { item.pause(); } catch (e) { /* ignore */ }
          promptAction.showDialog({
            title: '此文件可能有害',
            message: '「' + preferred + '」是可执行程序或安装包，来自 ' + urlHost(item.getUrl()) +
              '。除非你确认来源可信，否则建议不要下载。',
            buttons: [
              { text: '保留', color: '#2964D6' },
              { text: '放弃', color: '#D32F2F' },
              { text: '关闭此类提示', color: '#8A8A8E' }
            ]
          }, (err: BusinessError, data: promptAction.ShowDialogSuccessResponse) => {
            if (err) { return; }
            if (data.index === 2) {
              // 关闭此类提示：关闭安全浏览下载提醒（可在设置 → 隐私安全中重新开启）
              this.settings.safeBrowsingWarning = false;
              this.applySettings();
              this.safeBrowsingApproved.add(item.getUrl());
              try { item.resume(); } catch (e) { /* ignore */ }
              promptAction.showToast({ message: '已关闭安装包下载提醒，可在隐私设置中重新开启', duration: 2600 });
            } else if (data.index === 0) {
              this.safeBrowsingApproved.add(item.getUrl());
              try { item.resume(); } catch (e) { /* ignore */ }
            } else {
              this.canceledDownloads.add(item.getGuid());
              try { item.cancel(); } catch (e) { /* ignore */ }
            }
          });
        };
        if (dlRepeated && autoState === 'block') {
          this.canceledDownloads.add(item.getGuid());
          try { item.cancel(); } catch (e) { /* ignore */ }
          promptAction.showToast({ message: '已按站点设置屏蔽自动下载：' + dlOrigin, duration: 2200 });
        } else if (dlRepeated && autoState === 'ask') {
          try { item.pause(); } catch (e) { /* ignore */ }
          promptAction.showDialog({
            title: '允许自动下载多个文件？',
            message: dlOrigin + ' 正在短时间内连续下载文件。',
            buttons: [
              { text: '允许', color: '#2964D6' },
              { text: '禁止', color: '#D32F2F' },
              { text: '仅本次', color: '#8A8A8E' }
            ]
          }, (err: BusinessError, data: promptAction.ShowDialogSuccessResponse) => {
            if (err) { return; }
            if (data.index === 0) {
              this.siteContentSettings.set(dlOrigin + '|autoDownload', 'allow');
              this.persistSitePermissions();
              try { item.resume(); } catch (e) { /* ignore */ }
              checkDanger();
            } else if (data.index === 1) {
              this.siteContentSettings.set(dlOrigin + '|autoDownload', 'block');
              this.persistSitePermissions();
              this.canceledDownloads.add(item.getGuid());
              try { item.cancel(); } catch (e) { /* ignore */ }
            } else {
              // ASK：只拒绝本次，不写盘，下次仍询问
              this.canceledDownloads.add(item.getGuid());
              try { item.cancel(); } catch (e) { /* ignore */ }
            }
          });
        } else {
          checkDanger();
        }
      });
      // v2.41：ArkWeb 原生进度回调（API 11+）。getPercentComplete 为 -1 表示总大小未知。
      // v2.41.1：真实刷新靠 startDownloadPolling 轮询兜底，这里也保留原生回调。
      delegate.onDownloadUpdated((item: webview.WebDownloadItem) => {
        // v2.43：回调带的是最新 item，覆盖 map 里的旧引用；轮询永远读最新快照。
        this.downloadItems.set(item.getGuid(), item);
        this.updateActiveDownload(item, false);
      });
      delegate.onDownloadFinish((item: webview.WebDownloadItem) => {
        const path: string = this.downloadPaths.get(item.getGuid()) ?? '';
        const name: string = this.preferredDownloadName(item.getUrl(), item.getSuggestedFileName());
        this.downloadPaths.delete(item.getGuid());
        this.removeActiveDownload(item.getGuid());
        const rec: DownloadRecord = {
          url: item.getUrl(), fileName: name, mimeType: item.getMimeType() || this.mimeFromFileName(name),
          timestamp: Date.now(), localPath: path, status: '已完成', size: item.getTotalBytes()
        };
        // 沙箱目录文件管理器看不到。下载完成后导出到用户目录并回写 publicPath/publicUri；
        // 由 exportDownloadRecord 统一落库一次，避免重复记录。
        this.exportDownloadRecord(rec);
      });
      delegate.onDownloadFailed((item: webview.WebDownloadItem) => {
        const guid: string = item.getGuid();
        this.downloadPaths.delete(guid);
        this.removeActiveDownload(guid);
        if (this.canceledDownloads.has(guid)) {
          this.canceledDownloads.delete(guid);
          return;
        }
        // 落一条失败记录，下载管理页出现「重试」按钮，并保留来源页 Referer
        const failedName: string = this.preferredDownloadName(item.getUrl(), item.getSuggestedFileName());
        const failedDir: string = this.context ? this.context.filesDir + '/Download' : '';
        const failedRec: DownloadRecord = {
          url: item.getUrl(), fileName: failedName,
          mimeType: item.getMimeType() || this.mimeFromFileName(failedName),
          timestamp: Date.now(),
          localPath: failedDir.length > 0 ? failedDir + '/' + failedName.replace(/[\\/:*?"<>|]/g, '_') : '',
          status: '下载失败', size: item.getTotalBytes(), referer: item.getReferrerUrl()
        };
        void this.store.addDownload(failedRec).then(() => { void this.refreshDownloads(); });
        promptAction.showToast({ message: '下载失败：' + item.getUrl(), duration: 2000 });
      });
      controller.setDownloadDelegate(delegate);
      this.downloadDelegateReady = true;
    } catch (err) {
      console.error(`[download] delegate setup failed: ${JSON.stringify(err)}`);
    }
  }

  /** 新增/替换一条活跃下载；@State 数组必须整体替换才能触发 UI 重绘 */
  private upsertActiveDownload(active: ActiveDownload): void {
    const rest: ActiveDownload[] = this.activeDownloads.filter(
      (a: ActiveDownload) => a.guid !== active.guid);
    rest.unshift(active);
    this.activeDownloads = rest;
  }

  /**
   * 更新一条活跃下载进度。v2.43 重写：
   * - 绝不编造百分比，总大小未知就是 -1，UI 显示"大小未知 + 已收字节"；
   * - 百分比只取内核真值或 received/total 真算，且单调不倒退；
   * - 暂停状态以 WebDownloadItem.getState() 为准，不用猜测。
   */
  private updateActiveDownload(item: webview.WebDownloadItem, force: boolean = false): void {
    const guid: string = item.getGuid();
    const idx: number = this.activeDownloads.findIndex((a: ActiveDownload) => a.guid === guid);
    if (idx < 0) { return; }
    const prev: ActiveDownload = this.activeDownloads[idx];
    const received: number = Math.max(0, item.getReceivedBytes());
    const total: number = item.getTotalBytes();
    let pct: number = item.getPercentComplete();
    if (total > 0) {
      // 内核百分比不可信或缺失时，用真实字节算；两者取较大者，避免旧快照把进度打回 0。
      const byBytes: number = Math.floor(received * 100 / total);
      pct = Math.max(pct < 0 ? 0 : pct, byBytes);
    } else {
      pct = -1;
    }
    pct = Math.min(100, Math.max(0, pct));
    if (prev.percent > pct && prev.percent >= 0) { pct = prev.percent; }
    const paused: boolean = item.getState() === webview.WebDownloadState.PAUSED;
    const speed: number = paused ? 0 : Math.max(0, item.getCurrentSpeed());
    const status: string = paused ? '已暂停' : (pct >= 100 ? '已完成' : '下载中');
    // 下载期间限制 @State 重绘频率：整页重建会占用 UI 线程，拖慢内核下载/上传回调与渲染。
    if (!force) {
      const now: number = Date.now();
      if (status === prev.status &&
          Math.abs(pct - prev.percent) < 1 &&
          Math.abs(received - prev.received) < 4096 &&
          now - this.lastDownloadUiAt < 400) { return; }
      this.lastDownloadUiAt = now;
    }
    const next: ActiveDownload = {
      guid: guid, fileName: prev.fileName, url: prev.url,
      percent: pct, received: received, total: total,
      speed: speed, status: status, paused: paused
    };
    const arr: ActiveDownload[] = this.activeDownloads.slice();
    arr[idx] = next;
    this.activeDownloads = arr;
  }

  /** 暂停/继续切换：状态直接取自内核，失败时提示真实错误而不是静默。 */
  private toggleDownloadPause(guid: string): void {
    const item: webview.WebDownloadItem | undefined = this.downloadItems.get(guid);
    if (!item) { return; }
    const wasPaused: boolean = item.getState() === webview.WebDownloadState.PAUSED;
    try {
      if (wasPaused) { item.resume(); } else { item.pause(); }
      const idx: number = this.activeDownloads.findIndex((a: ActiveDownload) => a.guid === guid);
      if (idx >= 0) {
        const arr: ActiveDownload[] = this.activeDownloads.slice();
        const prev: ActiveDownload = arr[idx];
        arr[idx] = {
          guid: prev.guid, fileName: prev.fileName, url: prev.url, percent: prev.percent,
          received: prev.received, total: prev.total, speed: wasPaused ? prev.speed : 0,
          status: wasPaused ? '下载中' : '已暂停', paused: !wasPaused
        };
        this.activeDownloads = arr;
      }
      promptAction.showToast({ message: wasPaused ? '已继续下载' : '已暂停下载', duration: 1200 });
    } catch (err) {
      promptAction.showToast({ message: '操作失败：' + JSON.stringify(err), duration: 1800 });
    }
  }

  /** 取消下载：同时清理半成品文件与内存态，避免残留占用。 */
  private cancelDownload(guid: string): void {
    this.canceledDownloads.add(guid);
    const item: webview.WebDownloadItem | undefined = this.downloadItems.get(guid);
    if (item) {
      try { item.cancel(); } catch (err) { console.error(`[download] cancel failed: ${JSON.stringify(err)}`); }
    }
    const path: string | undefined = this.downloadPaths.get(guid);
    if (path) {
      try { fileIo.unlinkSync(path); } catch (err) { /* 文件可能尚未创建 */ }
    }
    this.downloadPaths.delete(guid);
    this.removeActiveDownload(guid);
    promptAction.showToast({ message: '已取消下载', duration: 1200 });
  }

  /** 未知大小时不显示假的百分比，改显示"大小未知"，避免真真假假。 */
  private downloadPercentText(a: ActiveDownload): string {
    if (a.paused) { return '已暂停'; }
    if (a.total <= 0) { return '大小未知'; }
    return a.percent.toString() + '%';
  }

  private downloadSpeedText(a: ActiveDownload): string {
    if (a.paused || a.speed <= 0) { return ''; }
    return this.formatDownloadBytes(a.speed) + '/s';
  }

  /** v2.41.1：轮询 downloadItems 实时进度，绕开 onDownloadUpdated 不触发的问题 */
  private startDownloadPolling(): void {
    if (this.downloadPollTimer >= 0) { return; }
    this.downloadPollTimer = setInterval(() => {
      if (this.activeDownloads.length === 0) {
        this.stopDownloadPolling();
        return;
      }
      this.downloadItems.forEach((item: webview.WebDownloadItem) => {
        try { this.updateActiveDownload(item, false); } catch (e) { /* 下载项可能已失效 */ }
      });
    }, 500);
  }

  private stopDownloadPolling(): void {
    if (this.downloadPollTimer >= 0) {
      clearInterval(this.downloadPollTimer);
      this.downloadPollTimer = -1;
    }
  }

  private removeActiveDownload(guid: string): void {
    this.downloadItems.delete(guid);
    this.activeDownloads = this.activeDownloads.filter((a: ActiveDownload) => a.guid !== guid);
    if (this.activeDownloads.length === 0) {
      this.stopDownloadPolling();
      // 保存窗在 finish 里会弹出，气泡留着会盖住；延迟关闭让进度条的 100% 能被看到
      setTimeout(() => { this.downloadPopupVisible = false; }, 1200);
    }
  }

  private formatDownloadBytes(bytes: number): string {
    if (bytes < 0) { return '未知'; }
    if (bytes < 1024) { return bytes.toString() + ' B'; }
    if (bytes < 1024 * 1024) { return (bytes / 1024).toFixed(1) + ' KB'; }
    if (bytes < 1024 * 1024 * 1024) { return (bytes / 1024 / 1024).toFixed(1) + ' MB'; }
    return (bytes / 1024 / 1024 / 1024).toFixed(2) + ' GB';
  }

  private activeDownloadPercent(a: ActiveDownload): number {
    return a.percent < 0 ? 0 : a.percent;
  }

  private async refreshDownloads(): Promise<void> {
    this.downloads = await this.store.getDownloads();
  }

  private async openDownloads(): Promise<void> {
    await this.openFeatureTab('downloads');
  }

  /** 兼容老路径：没有委托时只记录 URL，并明确标注没有本地文件 */
  private recordDownload(url: string): void {
    const fileName: string = this.fileNameFromUrl(url);
    const rec: DownloadRecord = {
      url: url, fileName: fileName, mimeType: this.mimeFromFileName(fileName),
      timestamp: Date.now(), status: '仅记录（未提供本地路径）'
    };
    this.store.addDownload(rec).then(() => { this.refreshDownloads(); });
  }

  /** 用户可读的默认下载路径 */
  private downloadDirLabel(): string {
    const uri: string = this.settings.defaultDownloadDirUri ?? '';
    if (uri.length === 0) { return '系统默认下载目录（Download）'; }
    const clean: string = uri.startsWith('file://docs/') ? uri.substring('file://docs/'.length) : uri;
    try { return decodeURIComponent(clean); } catch (err) { return clean; }
  }

  /** 通过系统文件选择器设置默认下载目录（遵循平台用户授权规范，不越权直写公共目录） */
  private async chooseDefaultDownloadDir(): Promise<void> {
    const ctx: common.UIAbilityContext | undefined = this.context;
    if (!ctx) { return; }
    if (!canIUse('SystemCapability.FileManagement.UserFileService.FolderSelection')) {
      promptAction.showToast({ message: '当前设备不支持选择文件夹', duration: 2000 });
      return;
    }
    try {
      const opts: picker.DocumentSelectOptions = new picker.DocumentSelectOptions();
      opts.selectMode = picker.DocumentSelectMode.FOLDER;
      opts.maxSelectNumber = 1;
      const uris: string[] = await new picker.DocumentViewPicker(ctx).select(opts);
      if (uris.length === 0 || uris[0].length === 0) { return; }
      this.settings.defaultDownloadDirUri = uris[0];
      this.applySettings();
      const persisted: boolean = await persistDirPermission(uris[0]);
      promptAction.showToast({
        message: persisted ? '默认下载路径已更新，后续下载自动保存' : '默认下载路径已更新（每次下载需确认授权）',
        duration: 2200
      });
    } catch (err) {
      const e: BusinessError = err as BusinessError;
      promptAction.showToast({
        message: '选择目录失败：' + (e.message ?? String(e.code ?? '')), duration: 2400
      });
    }
  }

  private resetDefaultDownloadDir(): void {
    this.settings.defaultDownloadDirUri = '';
    this.applySettings();
    promptAction.showToast({ message: '已恢复系统默认下载目录', duration: 1600 });
  }

  /** 把沙箱下载文件导出到用户可见的下载目录，并回写记录 */
  private async exportDownloadRecord(rec: DownloadRecord): Promise<void> {
    const ctx: common.UIAbilityContext | undefined = this.context;
    if (!ctx || !rec.localPath) {
      promptAction.showToast({ message: '文件尚未落盘，无法导出', duration: 2000 });
      return;
    }
    const defaultDirUri: string = this.settings.defaultDownloadDirUri ?? '';
    let result: ExportResult;
    if (defaultDirUri.length > 0) {
      // 已设置默认目录：静默直接写入已授权目录，不再弹出保存位置选择器
      result = await exportDownloadToDir(rec.localPath, rec.fileName, defaultDirUri);
      if (!result.ok) {
        // 授权失效时退回一次系统选择器，让用户重新授权，而不是静默丢文件
        result = await exportDownloadToPublic(ctx, rec.localPath, rec.fileName, defaultDirUri);
      }
    } else {
      result = await exportDownloadToPublic(ctx, rec.localPath, rec.fileName, '');
    }
    if (!result.ok) {
      await this.store.addDownload(rec);
      await this.refreshDownloads();
      promptAction.showToast({
        message: result.error.length > 0 ? result.error : '未保存到下载目录',
        duration: 2600
      });
      return;
    }
    // 以 picker 实际保存的文件名为准；若系统返回随机字符名则保留真实建议名。
    const savedName: string = this.fileNameFromPath(result.path);
    const looksRandom: boolean = /^[0-9a-f]{16,}(\.[a-z0-9]{1,8})?$/i.test(savedName);
    rec.fileName = (savedName.length > 0 && !looksRandom) ? savedName : rec.fileName;
    rec.publicPath = result.path;
    rec.publicUri = result.uri;
    rec.status = '已完成 · 已保存到下载目录';
    await this.store.addDownload(rec);
    await this.refreshDownloads();
    promptAction.showToast({ message: '已保存到下载目录：' + rec.fileName, duration: 2600 });
  }

  /** 下载文件的 UTD 类型（PDF / HTML / MHTML 统一走 HarmonyOS 官方 FileOpen 规范） */
  private fileOpenUtd(rec: DownloadRecord): string {
    const lower: string = rec.fileName.toLowerCase();
    if (lower.endsWith('.mhtml') || lower.endsWith('.mht') ||
      rec.mimeType === 'application/x-mimearchive') {
      return 'general.web-archive';
    }
    if (rec.mimeType === 'text/html' || lower.endsWith('.html') || lower.endsWith('.htm')) {
      return 'general.html';
    }
    if (rec.mimeType === 'application/pdf' || lower.endsWith('.pdf')) {
      return 'com.adobe.pdf';
    }
    return rec.mimeType.indexOf('/') > 0 ? rec.mimeType : 'general.file';
  }

  /** 沙箱副本补回真实扩展名：部分下载无扩展名，ArkWeb 无法据此识别 HTML/MHTML/PDF */
  private sandboxOpenPath(rec: DownloadRecord): string {
    const ctx: common.UIAbilityContext | undefined = this.context;
    const src: string = rec.localPath ?? '';
    if (!ctx || src.length === 0) { return ''; }
    const m: RegExpExecArray | null = /\.([A-Za-z0-9]{1,8})$/.exec(rec.fileName);
    if (!m) { return src; }
    const ext: string = m[1].toLowerCase();
    if (src.toLowerCase().endsWith('.' + ext)) { return src; }
    const dir: string = ctx.filesDir + '/Download';
    const dst: string = dir + '/khview_' + Date.now() + '.' + ext;
    try {
      // 目录已存在时 mkdirSync 抛 EEXIST，绝不能因此放弃补扩展名而直接返回无扩展名源文件
      try { fileIo.mkdirSync(dir); } catch (e) { /* 目录已存在 */ }
      // 沙箱到沙箱直接 copyFileSync，避免手抄缓冲区/offset 在旧记录上失败
      fileIo.copyFileSync(src, dst);
      return dst;
    } catch (err) {
      const be: BusinessError = err as BusinessError;
      hilog.warn(0x2B00, 'Index', 'sandboxOpenPath copy failed: %{public}s',
        String(be.code ?? '') + ' ' + String(be.message ?? ''));
      return src;
    }
  }

  /** 打开已下载文件：HTML/MHTML/PDF 由追光直接在新标签打开；其余类型弹出系统打开方式 */
  private openDownloadedFile(rec: DownloadRecord): void {
    const utd: string = this.fileOpenUtd(rec);
    const path: string = rec.localPath ?? '';
    const webViewable: boolean =
      utd === 'general.html' || utd === 'general.web-archive' || utd === 'com.adobe.pdf';
    if (webViewable && path.length > 0) {
      try {
        if (!fileIo.accessSync(path)) {
          promptAction.showToast({ message: '文件已不存在，请重新下载', duration: 2500 });
          return;
        }
        const viewPath: string = this.sandboxOpenPath(rec);
        // ArkWeb 官方本地页面格式：'file://' + Context.filesDir + '/xxx.html'
        // （fileUri.getUriFromPath 的 file://<bundle>/... 形式会被内核判为 invalidFileUrl）
        this.addTab(viewPath.startsWith('/') ? 'file://' + viewPath : viewPath, false);
        return;
      } catch (err) {
        promptAction.showToast({ message: '无法打开该文件，请检查文件是否存在', duration: 2200 });
        return;
      }
    }
    // 平台「打开方式」选择面板不可用：仅保留浏览器内 HTML/MHTML/PDF 打开能力
    promptAction.showToast({
      message: '当前系统不支持打开此文件类型，请先「保存到下载目录」后用其他应用打开',
      duration: 2600
    });
  }

  private fileNameFromUrl(url: string): string {
    const clean: string = url.split('?')[0].split('#')[0];
    const slash: number = clean.lastIndexOf('/');
    let name: string = slash >= 0 ? clean.substring(slash + 1) : clean;
    if (name.length === 0) { name = 'download'; }
    try { name = decodeURIComponent(name); } catch (err) { /* 保留原名 */ }
    return name;
  }

  /**
   * 获取真实文件名：优先采用 WebDownloadItem.getSuggestedFileName()
   * （来自服务器 Content-Disposition: filename=...），仅在空值、泛化占位名或
   * 随机字符名时回退 URL 末段；保留中文名，不再被 sanitize 成下划线。
   */
  private preferredDownloadName(url: string, suggested: string): string {
    const rawSuggested: string = (suggested ?? '').trim();
    let decodedSuggested: string = rawSuggested;
    try { decodedSuggested = decodeURIComponent(rawSuggested); } catch (err) { /* 保留原名 */ }
    decodedSuggested = decodedSuggested.replace(/[\\/:*?"<>|]/g, '_');
    const fromUrl: string = this.fileNameFromUrl(url);
    const generic: string[] = ['download', 'downloads', 'file', 'blob', 'index', 'index.html', 'download.dat'];
    const isRandom = (s: string): boolean => /^[0-9a-f]{16,}(\.[a-z0-9]{1,8})?$/i.test(s);
    const isReal = (s: string): boolean =>
      s.length > 0 && generic.indexOf(s.toLowerCase()) < 0 && !isRandom(s);
    // 服务器把 .user.js 按 text/plain 返回时 suggested 会变成 .txt；URL 末段扩展名更具体时以 URL 为准。
    const urlHasExt: boolean = /\.[A-Za-z0-9]{1,8}$/.test(fromUrl);
    const suggestedGenericExt: boolean = /\.(txt|dat|tmp|bin)$/i.test(decodedSuggested);
    if (urlHasExt && (!isReal(decodedSuggested) || suggestedGenericExt)) { return fromUrl; }
    if (isReal(decodedSuggested)) { return decodedSuggested; }
    if (isReal(fromUrl)) { return fromUrl; }
    return decodedSuggested.length > 0 ? decodedSuggested : fromUrl;
  }

  /** 从 picker 返回的路径提取用户实际保存的文件名（用于 toast 和历史记录） */
  private fileNameFromPath(path: string): string {
    const slash: number = path.lastIndexOf('/');
    const name: string = slash >= 0 ? path.substring(slash + 1) : path;
    try { return decodeURIComponent(name); } catch (err) { return name; }
  }

  private mimeFromFileName(name: string): string {
    const lower: string = name.toLowerCase();
    if (lower.endsWith('.pdf')) { return 'PDF 文档'; }
    if (lower.endsWith('.zip') || lower.endsWith('.rar') || lower.endsWith('.7z')) { return '压缩包'; }
    if (lower.endsWith('.mp4') || lower.endsWith('.mkv') || lower.endsWith('.avi')) { return '视频'; }
    if (lower.endsWith('.mp3') || lower.endsWith('.wav') || lower.endsWith('.flac')) { return '音频'; }
    if (lower.endsWith('.png') || lower.endsWith('.jpg') || lower.endsWith('.jpeg') || lower.endsWith('.gif')) { return '图片'; }
    if (lower.endsWith('.apk') || lower.endsWith('.hap')) { return '安装包'; }
    return '文件';
  }

  private clearDownloads(): void {
    if (this.downloads.length === 0) {
      promptAction.showToast({ message: '没有下载记录', duration: 1200 });
      return;
    }
    this.confirmDestructive('清空下载记录',
      '将删除全部 ' + this.downloads.length + ' 条下载记录（不会删除已保存的文件），此操作不可撤销。确定继续吗？',
      () => { this.doClearDownloads(); });
  }

  private async doClearDownloads(): Promise<void> {
    await this.store.clearDownloads();
    this.downloads = [];
    promptAction.showToast({ message: '下载记录已清空', duration: 1500 });
  }

  /** 删除单条下载记录（同样二次确认，避免误点） */
  private deleteDownloadRecord(rec: DownloadRecord): void {
    this.confirmDestructive('删除下载记录',
      '将从列表中移除「' + rec.fileName + '」的记录（不会删除已保存的文件）。确定继续吗？', () => {
      this.store.removeDownload(rec.url, rec.timestamp).then(() => { return this.refreshDownloads(); });
    });
  }

  // ---------- 阅读模式 / 工具 ----------
  private toggleReaderMode(): void {
    // 起始页/功能页没有挂载 Web，controller 未 attach；直接 runJavaScript 会同步抛 17100001 闪退。
    const c: webview.WebviewController | undefined = this.findableController();
    if (!c) {
      promptAction.showToast({ message: '请先打开一个网页再使用阅读模式', duration: 1600 });
      return;
    }
    this.readerModeOn = !this.readerModeOn;
    this.safeRunJs(c, readerModeScript(this.readerModeOn));
    promptAction.showToast({ message: this.readerModeOn ? '阅读模式已开启' : '阅读模式已关闭', duration: 1500 });
  }

  private extractArticle(): void {
    const c: webview.WebviewController | undefined = this.findableController();
    if (!c) {
      promptAction.showToast({ message: '请先打开一个网页再提取正文', duration: 1600 });
      return;
    }
    this.panel = 'reader';
    this.safeRunJs(c, extractArticleScript(), () => {
      this.safeRunJs(c, 'window.__khArticleText||""', (text: string) => {
        this.articleText = text.length > 0 ? text : '（未能提取正文，此页面可能无 article/main 结构）';
      });
    });
  }

  private showPageStats(): void {
    const c: webview.WebviewController | undefined = this.findableController();
    if (!c) {
      promptAction.showToast({ message: '请先打开一个网页再统计字数', duration: 1600 });
      return;
    }
    this.safeRunJs(c, pageStatsScript(), (r: string) => {
      try {
        const obj: Record<string, object> = JSON.parse(r) as Record<string, object>;
        this.pageStats = '字数 ' + String(obj['chars']) + ' · 词数 ' + String(obj['words']) +
          ' · 链接 ' + String(obj['links']) + ' · 图片 ' + String(obj['images']);
        promptAction.showToast({ message: this.pageStats, duration: 3000 });
      } catch (err) {
        promptAction.showToast({ message: '统计失败', duration: 1500 });
      }
    });
  }

  private translateFromCode(): string {
    const code: string = this.translateLangCodes[this.translateFromIndex];
    return code === 'auto' ? 'en' : code;
  }

  private translateToCode(): string {
    return this.translateLangCodes[this.translateToIndex];
  }

  private currentProvider(): TranslationProvider {
    return TRANSLATION_PROVIDER_KEYS[this.translateProviderIndex];
  }

  /** 把 UI 语言码映射到当前服务的真实语言码 */
  private providerFrom(): string {
    const raw: string = this.translateFromCode();
    return raw === 'auto' ? 'auto' : providerLangCode(raw, this.currentProvider());
  }

  private providerTo(): string {
    return providerLangCode(this.translateToCode(), this.currentProvider());
  }

  /**
   * 解包 runJavaScript 返回的字符串。ArkWeb 对字符串返回值会再包一层/多层 JSON 引号，
   * 若直接写入 .html 文件，文件内容会变成带引号与 \" 转义的源码文本（浏览器只显示源代码）。
   */
  private parseJsString(raw: string): string {
    let cur: string = raw;
    for (let i: number = 0; i < 4; i++) {
      try {
        const parsed: Object = JSON.parse(cur) as Object;
        if (typeof parsed === 'string') {
          cur = parsed as string;
          continue;
        }
        break;
      } catch (err) {
        break;
      }
    }
    return cur;
  }

  /**
   * 对齐 Chromium SavePackage「网页，全部」：把当前页样式表与已显示图片内联为 data URI，
   * 生成一个独立可离线打开的完整 HTML（Chrome 保存为 HTML + _files 目录，OpenHarmony
   * DocumentViewPicker.save 只返回单文件 URI，故采用等价的单文件内联方案）。
   * 结果放在 window.__khOfflineHtml，由 ctxSaveAs 轮询读取。
   */
  private completeOfflineCollector(): string {
    return [
      '(function(){',
      'window.__khOfflineHtml="";',
      'function abs(u){try{return new URL(u,location.href).href;}catch(e){return "";}}',
      'function toData(u){return new Promise(function(resolve){',
      '  try{fetch(u,{credentials:"include"}).then(function(r){return r.blob();}).then(function(b){',
      '    var fr=new FileReader();fr.onload=function(){resolve(fr.result||"");};',
      '    fr.onerror=function(){resolve("");};fr.readAsDataURL(b);',
      '  }).catch(function(){resolve("");});}catch(e){resolve("");}',
      '});}',
      'var cssTexts=[];',
      'try{for(var i=0;i<document.styleSheets.length;i++){',
      '  try{var rules=document.styleSheets[i].cssRules;var s="";',
      '  for(var j=0;j<rules.length;j++){s+=rules[j].cssText+"\\n";}',
      '  if(s.length>0)cssTexts.push(s);}catch(e){}',
      '}}catch(e){}',
      'var jobs=[];var imgs=document.querySelectorAll("img");var dataUris=[];',
      'for(var k=0;k<imgs.length&&k<80;k++){',
      '  var src=imgs[k].getAttribute("src");if(!src)continue;',
      '  var a=abs(src);if(!/^https?:/i.test(a))continue;',
      '  (function(u,idx){jobs.push(toData(u).then(function(d){if(d&&d.indexOf("data:")===0)dataUris[idx]=d;}));})(a,k);',
      '}',
      'Promise.all(jobs).catch(function(){}).then(function(){',
      '  var html=document.documentElement.outerHTML;',
      '  // 只替换采集到的 HTML 字符串，绝不修改当前页面 DOM 的 img.src：',
      '  // 否则页面被塞入几十 MB data URI，随后「打印为 PDF」的 createPdf 会失败。',
      '  for(var m=0;m<dataUris.length;m++){',
      '    var d=dataUris[m];if(!d)continue;',
      '    var orig=imgs[m]&&imgs[m].getAttribute("src");if(!orig)continue;',
      '    var needle="src=\\""+orig+"\\"";var pos=html.indexOf(needle);',
      '    if(pos>=0)html=html.substring(0,pos)+"src=\\""+d+"\\""+html.substring(pos+needle.length);',
      '  }',
      '  var base="<base href=\\""+location.href.replace(/"/g,"&quot;")+"\\">";',
      '  var h=html.toLowerCase().indexOf("<head");var e=html.toLowerCase().indexOf(">",h);',
      '  if(h>=0&&e>h)html=html.substring(0,e+1)+base+html.substring(e+1);else html=base+html;',
      '  if(cssTexts.length>0){',
      '    var style="<style data-kh-offline=\\"1\\">"+cssTexts.join("\\n")+"</style>";',
      '    var hi=html.toLowerCase().indexOf("</head>");',
      '    if(hi>=0)html=html.substring(0,hi)+style+html.substring(hi);',
      '  }',
      '  window.__khOfflineHtml=html;',
      '});',
      '})();'
    ].join('\n');
  }

  /**
   * 健壮解析 runJavaScript 返回的 JSON 对象。
   * ArkWeb 对返回值可能做一层或多层 JSON 序列化（带外层引号），
   * 反复 parse 直到拿到真正的 object，避免「已翻译 0 处文本」。
   */
  private parseJsObject(raw: string): Record<string, Object> {
    let cur: string = raw;
    for (let i: number = 0; i < 4; i++) {
      try {
        const parsed: Object = JSON.parse(cur) as Object;
        if (typeof parsed === 'string') {
          cur = parsed as string;
          continue;
        }
        if (parsed !== null && typeof parsed === 'object') {
          return parsed as Record<string, Object>;
        }
        return {};
      } catch (err) {
        return {};
      }
    }
    return {};
  }

  /** ArkWeb runJavaScript 对 JSON 字符串可能多层序列化，解包到字符串数组 */
  private parseJsArray(raw: string): Object[] {
    let cur: string = raw;
    for (let i: number = 0; i < 4; i++) {
      try {
        const parsed: Object = JSON.parse(cur) as Object;
        if (typeof parsed === 'string') { cur = parsed as string; continue; }
        if (Array.isArray(parsed)) { return parsed as Object[]; }
        return [];
      } catch (err) {
        return [];
      }
    }
    return [];
  }

  /**
   * 页面加载完成后抽样正文：以拉丁字母为主且不含中文/西里尔/阿拉伯文字时，
   * 自动弹出翻译卡片。同一站点本次会话只提示一次，用户可在设置里关闭。
   */
  private async maybeAutoTranslatePrompt(tab: TabItem, c: webview.WebviewController, url: string): Promise<void> {
    if (!this.settings.autoTranslatePrompt || tab.id !== this.activeTabId || this.translatePopupVisible) { return; }
    if (tab.home || tab.feature.length > 0 || !url.startsWith('http')) { return; }
    if (!this.siteAllows(url, 'translate', true)) { return; }
    const host: string = urlHost(url);
    if (host.length === 0 || this.autoTranslatePromptedHosts.has(host)) { return; }
    try {
      const encoded: string = await c.runJavaScript(
        '(function(){var t=(document.body&&document.body.innerText||"").slice(0,3000);return encodeURIComponent(t);})()');
      const text: string = decodeURIComponent(String(encoded ?? ''));
      if (text.length < 80) { return; }
      let latin: number = 0;
      let other: number = 0;
      for (let i = 0; i < text.length; i++) {
        const code: number = text.charCodeAt(i);
        if ((code >= 65 && code <= 90) || (code >= 97 && code <= 122)) {
          latin += 1;
        } else if ((code >= 0x4e00 && code <= 0x9fff) || (code >= 0x3040 && code <= 0x30ff) ||
          (code >= 0xac00 && code <= 0xd7af) || (code >= 0x400 && code <= 0x4ff) ||
          (code >= 0x600 && code <= 0x6ff)) {
          other += 1;
        }
      }
      if (other > 0 || latin < text.length * 0.45) { return; }
      this.autoTranslatePromptedHosts.add(host);
      // 已识别为英文网页：直接把「英语 → 中文（简体）」填进翻译卡片，让检测价值可见
      this.translateFromIndex = 1;
      this.translateToIndex = 2;
      this.translatePopupVisible = true;
      promptAction.showToast({ message: '检测到英文网页，可一键翻译', duration: 1800 });
    } catch (e) {
      // 起始页/特殊页面没有可执行的 Web，静默跳过
    }
  }

  /** 整页翻译：标记网页文本节点 → 从页面取原文 → 调真实接口 → 写回网页 */
  private async runTranslatePage(): Promise<void> {
    const tab: TabItem | undefined = this.activeTab();
    const c: webview.WebviewController | undefined = this.activeController();
    if (!tab || !c || tab.home || tab.feature.length > 0 || tab.url.startsWith('about:')) {
      promptAction.showToast({ message: '请先打开一个网页', duration: 1500 });
      return;
    }
    if (this.translateBusy) { return; }
    this.translateBusy = true;
    this.translateError = '';
    this.translateResult = '';
    try {
      const marked: string = await c.runJavaScript(markTextNodesScript());
      const nodes: Record<string, Object> = this.parseJsObject(marked);
      const allKeys: string[] = Object.keys(nodes);
      if (allKeys.length === 0) { throw new Error('页面没有可翻译的文本'); }
      const provider: TranslationProvider = this.currentProvider();
      const sourceCode: string = this.translateLangCodes[this.translateFromIndex];
      // 离线引擎只支持英译中；其他服务在显式指定源语言时也只翻译该语种节点。
      // 这样中文/俄语/阿拉伯语节点原样保留，不会被喂进模型产生乱码。
      const wanted: string = provider === 'local' ? 'en' : (sourceCode === 'auto' ? '' : sourceCode);
      const keys: string[] = [];
      let skipped: number = 0;
      for (const k of allKeys) {
        const raw: string = String(nodes[k] ?? '').trim();
        if (raw.length < 2) { continue; }
        if (wanted.length > 0 && detectNodeLanguage(raw) !== wanted) { skipped += 1; continue; }
        keys.push(k);
      }
      if (keys.length === 0) {
        throw new Error(wanted.length > 0 ? '页面没有检测到可翻译的 ' + wanted + ' 文本' : '页面没有可翻译的文本');
      }
      let from: string = this.providerFrom();
      if (sourceCode === 'auto') {
        from = providerLangCode(detectSourceLanguage(String(nodes[keys[0]] ?? '')), provider);
      }
      const to: string = this.providerTo();
      const translated: Record<string, string> = {};
      // 把多个短文本节点合并到一次请求（换行分隔，接口实测保留换行），大幅减少请求数。
      // Edge 新接口单次可吃更长文本，用 900 字符一批进一步减少往返次数。
      const batchMax: number = provider === 'edge' ? 900 : (provider === 'glm' ? 220 : 450);
      let batch: string[][] = [];
      let batchLen: number = 0;
      for (const key of keys) {
        const original: string = String(nodes[key] ?? '').trim();
        if (original.length < 2) { continue; }
        if (original.length > batchMax) {
          if (batch.length > 0) {
            await this.applyTranslationBatch(batch, translated, from, to, provider);
            batch = [];
            batchLen = 0;
          }
          try {
            translated[key] = await translateFullText(original, from, to, provider, this.glmApiKey);
          } catch (e) {
            // 单个长节点失败不中断整页，保留原文继续其余节点
          }
          continue;
        }
        const add: number = batch.length === 0 ? original.length : original.length + 1;
        if (batchLen + add > batchMax && batch.length > 0) {
          await this.applyTranslationBatch(batch, translated, from, to, provider);
          batch = [];
          batchLen = 0;
        }
        batch.push([key, original]);
        batchLen += batch.length === 1 ? original.length : original.length + 1;
      }
      if (batch.length > 0) {
        await this.applyTranslationBatch(batch, translated, from, to, provider);
      }
      const encoded: string = encodeURIComponent(JSON.stringify(translated));
      await c.runJavaScript(applyTranslationsScript(encoded));
      this.translateResult = '已翻译 ' + Object.keys(translated).length.toString() + ' 处文本 · ' +
        TRANSLATION_PROVIDERS[this.translateProviderIndex] +
        (skipped > 0 ? '（跳过 ' + skipped.toString() + ' 处其他语言）' : '');
      promptAction.showToast({ message: this.translateResult, duration: 1800 });
    } catch (err) {
      this.translateError = err instanceof Error ? err.message : JSON.stringify(err);
      promptAction.showToast({ message: this.translateError, duration: 2500 });
    } finally {
      this.translateBusy = false;
    }
  }

  /** 批量翻译一批短文本节点；译文行数对不上时逐个回退，避免错配 */
  private async applyTranslationBatch(batch: string[][], out: Record<string, string>,
    from: string, to: string, provider: TranslationProvider): Promise<void> {
    if (batch.length === 0) { return; }
    const joined: string = batch.map((e: string[]) => e[1]).join('\n');
    try {
      const result: string = await translateChunk(joined, from, to, provider, this.glmApiKey);
      const lines: string[] = result.split('\n');
      if (lines.length === batch.length) {
        for (let i: number = 0; i < batch.length; i++) {
          out[batch[i][0]] = lines[i].trim();
        }
        return;
      }
    } catch (err) {
      // 批量失败时仍尝试逐个翻译，保证局部失败不影响整页
    }
    for (const entry of batch) {
      try {
        out[entry[0]] = await translateFullText(entry[1], from, to, provider, this.glmApiKey);
      } catch (e) {
        // 个别节点翻译失败时保留原文，不让一处失败拖垮整页其余译文
      }
    }
  }

  /** 划词翻译：结果直接显示在弹窗里，不跳走当前网页 */
  private async runTranslateSelection(): Promise<void> {
    const c: webview.WebviewController | undefined = this.activeController();
    if (!c) { return; }
    if (this.translateBusy) { return; }
    this.translateBusy = true;
    this.translateError = '';
    try {
      const sel: string = await c.runJavaScript('(window.getSelection()&&window.getSelection().toString())||""');
      const text: string = sel.trim();
      if (text.length === 0) { throw new Error('请先在网页中选中文字'); }
      if (this.currentProvider() === 'local' && detectNodeLanguage(text) !== 'en') {
        throw new Error('离线引擎当前只支持英译中，请选英文文本或切换在线服务');
      }
      let from: string = this.providerFrom();
      if (this.translateLangCodes[this.translateFromIndex] === 'auto') {
        from = providerLangCode(detectSourceLanguage(text), this.currentProvider());
      }
      // 用 translateFullText 自动分块：划词长文本不再被 450 字符截断（v2.66.4）
      this.translateResult = await translateFullText(text, from,
        this.providerTo(), this.currentProvider(), this.glmApiKey);
    } catch (err) {
      this.translateError = err instanceof Error ? err.message : JSON.stringify(err);
      this.translateResult = '';
    } finally {
      this.translateBusy = false;
    }
  }

  private restorePageTranslation(): void {
    const c: webview.WebviewController | undefined = this.activeController();
    if (!c) { return; }
    c.runJavaScript(restoreTranslationScript()).then(() => {
      this.translateResult = '已恢复网页原文';
    }).catch(() => {
      promptAction.showToast({ message: '恢复失败，请刷新页面', duration: 1500 });
    });
  }

  /** 只读打开在线 PDF：ArkWeb 内置渲染器直接显示，无需联网第三方服务 */
  private openDoc(urlInput: string): void {
    let url: string = urlInput.trim();
    if (url.length === 0) {
      promptAction.showToast({ message: '请输入 PDF 网址（.pdf）', duration: 1800 });
      return;
    }
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'https://' + url;
    }
    this.navigateTo(docViewerUrl(url));
  }

  /**
   * 选择本地文档并在浏览器内只读打开。
   * 解决开鸿文件管理器无法复制文件路径、无法把本地文档拖进地址栏的问题：
   * 直接调用系统文件选择器 → 复制到沙箱 → 生成可渲染预览。
   */
  private async openLocalDocument(): Promise<void> {
    if (!this.context) {
      promptAction.showToast({ message: '页面尚未就绪，请稍后再试', duration: 1500 });
      return;
    }
    promptAction.showToast({ message: '正在读取所选文档…', duration: 1200 });
    const doc: PickedDocument | null = await pickLocalDocument(this.context);
    if (!doc) {
      promptAction.showToast({
        message: '未选择文件，或文件过大/读取失败（上限 100MB）', duration: 2400
      });
      return;
    }
    this.navigateTo(doc.previewUri);
    const tab: TabItem | undefined = this.activeTab();
    if (tab) {
      tab.title = doc.name;
      this.addressInput = doc.name;
    }
    if (doc.kind === 'pdf') {
      promptAction.showToast({ message: '已打开本地 PDF（浏览器内只读渲染）', duration: 1800 });
    } else if (doc.kind === 'html') {
      promptAction.showToast({ message: '已打开本地网页（浏览器内渲染）', duration: 1800 });
    } else {
      promptAction.showToast({ message: '已打开本地文档（只读预览）', duration: 1800 });
    }
  }


  /** 预览当前网页里的文档链接：若当前是文档直链则包装，否则提示 */
  private previewCurrentAsDoc(): void {
    const tab: TabItem | undefined = this.activeTab();
    let url: string = (tab && !tab.home) ? tab.url : this.addressInput;
    if (isDocumentUrl(url)) {
      this.openDoc(url);
      return;
    }
    // 当前不是文档直链：把地址填进输入框，让用户确认
    this.docInput = url;
    promptAction.showToast({ message: '当前页不是 PDF 直链，请在下方输入 .pdf 网址', duration: 2000 });
  }

  private openQrForCurrent(): void {
    const tab: TabItem | undefined = this.activeTab();
    const target: string = (tab && !tab.home) ? tab.url : this.addressInput;
    if (target.length === 0 || target.startsWith('about:')) {
      promptAction.showToast({ message: '暂无可生成二维码的网址', duration: 1500 });
      return;
    }
    this.qrContent = target;
    this.navigateTo(qrCodeUrl(target));
  }

  /** 采集当前网页的安全信息，供站点信息气泡与站点信息面板共用 */
  private syncSiteInfo(): boolean {
    const tab: TabItem | undefined = this.activeTab();
    if (!tab || tab.home || tab.feature.length > 0 || tab.url.length === 0) {
      return false;
    }
    const url: string = tab.url;
    const schemeEnd: number = url.indexOf('://');
    const scheme: string = schemeEnd >= 0 ? url.substring(0, schemeEnd) : '';
    this.siteInfo = {
      host: urlHost(url),
      scheme: scheme,
      secure: scheme === 'https',
      title: tab.title
    };
    return true;
  }

  private showSiteInfo(): void {
    if (!this.syncSiteInfo()) {
      promptAction.showToast({ message: '请先打开一个网页', duration: 1500 });
      return;
    }
    this.siteInfoBubbleVisible = false;
    this.panel = 'siteinfo';
  }

  /** 从地址栏左侧快速管理跳转当前网站的站点设置（对齐 Chrome PageInfo → 网站设置） */
  private openSiteSettingsForCurrent(): void {
    this.siteInfoBubbleVisible = false;
    if (this.currentSiteUrl().length === 0) {
      promptAction.showToast({ message: '请先打开一个网页', duration: 1500 });
      return;
    }
    this.settingsSection = 'sites';
    this.openFeatureTab('settings');
  }

  /** 清除当前站点的 Cookie 与本地网站数据（ArkWeb WebStorage.deleteOrigin） */
  private clearCurrentSiteData(): void {
    const origin: string = urlOrigin(this.currentSiteUrl());
    if (origin.length === 0) { return; }
    promptAction.showDialog({
      title: '删除网站数据',
      message: '删除 ' + origin + ' 的 Cookie 与本地存储数据？此操作不可撤销。',
      buttons: [
        { text: '删除', color: '#D32F2F' },
        { text: '取消', color: '#8A8A8E' }
      ]
    }, (err: BusinessError, data: promptAction.ShowDialogSuccessResponse) => {
      if (err || data.index !== 0) { return; }
      try { webview.WebStorage.deleteOrigin(origin); } catch (e) { /* ignore */ }
      promptAction.showToast({ message: '已删除 ' + origin + ' 的网站数据', duration: 1800 });
    });
  }

  /** 关闭地址栏站点信息气泡及其子页（Chrome PageInfo → Cookie 和网站数据） */
  private closeSiteInfoBubble(): void {
    this.siteInfoBubbleVisible = false;
    this.siteInfoCookieVisible = false;
    this.siteDataManageVisible = false;
  }

  /** 仅展开 Cookie 和网站数据子页，绝不在此处直接删除数据 */
  private openSiteInfoCookiePage(): void {
    this.siteInfoCookieVisible = true;
    this.siteDataManageVisible = false;
    this.syncSiteDataOrigins();
  }

  /** 读取 ArkWeb 真实留存站点数据数量（对齐 Chrome「管理设备端网站数据 / 已允许 N 个网站」） */
  private syncSiteDataOrigins(): void {
    try {
      webview.WebStorage.getOrigins().then((origins: webview.WebStorageOrigin[]) => {
        const out: string[] = [];
        for (const o of origins) {
          if (o && o.origin.length > 0) { out.push(o.origin); }
        }
        this.siteDataOrigins = out.sort();
      }).catch(() => { this.siteDataOrigins = []; });
    } catch (err) {
      this.siteDataOrigins = [];
    }
  }

  private removeSiteDataOrigin(origin: string): void {
    try { webview.WebStorage.deleteOrigin(origin); } catch (e) { /* ignore */ }
    this.syncSiteDataOrigins();
    promptAction.showToast({ message: '已删除 ' + origin + ' 的网站数据', duration: 1600 });
  }

  private clearAllSiteDataOrigins(): void {
    this.confirmDestructive('删除设备端网站数据',
      '将清除全部 ' + this.siteDataOrigins.length + ' 个网站的 Cookie 与本地存储数据，此操作不可撤销。确定继续吗？',
      () => {
        try { webview.WebStorage.deleteAllData(); } catch (e) { /* ignore */ }
        this.syncSiteDataOrigins();
        promptAction.showToast({ message: '已清除设备端网站数据', duration: 1600 });
      });
  }

  private async saveCustomRules(): Promise<void> {
    const rules: string[] = this.customRulesText.split('\n').map((s: string) => s.trim()).filter((s: string) => s.length > 0);
    await this.store.saveCustomRules(rules);
    setCustomRules(rules);
    promptAction.showToast({ message: `已保存 ${rules.length} 条规则`, duration: 1500 });
  }

  /** 当前纸张宽高（英寸，已按纵向/横向交换） */
  private printPaperSize(): number[] {
    let w: number = 8.27;
    let h: number = 11.69;
    const def: PrintPaperDef | undefined = PRINT_PAPERS.find((p: PrintPaperDef) => p.name === this.printPaper);
    if (def && def.w > 0 && def.h > 0) {
      w = def.w;
      h = def.h;
    } else if (this.printPaper === '自定义') {
      w = Math.max(50, Math.min(600, this.printCustomW)) / 25.4;
      h = Math.max(50, Math.min(600, this.printCustomH)) / 25.4;
    }
    if (this.printLayout === 'landscape') { const t: number = w; w = h; h = t; }
    return [w, h];
  }

  /** 四边边距（英寸，顺序：上/下/左/右） */
  private printMargins(): number[] {
    if (this.printMargin === 'none') { return [0, 0, 0, 0]; }
    if (this.printMargin === 'narrow') { return [0.2, 0.2, 0.2, 0.2]; }
    if (this.printMargin === 'custom') {
      return [
        Math.max(0, Math.min(50, this.printMarginTop)) / 25.4,
        Math.max(0, Math.min(50, this.printMarginBottom)) / 25.4,
        Math.max(0, Math.min(50, this.printMarginLeft)) / 25.4,
        Math.max(0, Math.min(50, this.printMarginRight)) / 25.4
      ];
    }
    return [0.4, 0.4, 0.4, 0.4];
  }

  private printEffectiveScale(): number {
    if (this.printScaleMode === 'fit') { return this.printFitScale; }
    if (this.printScaleMode === 'custom') { return this.printScale; }
    return 100;
  }

  /** 按页面实际 scrollWidth 与可打印宽度计算「适合页面宽度」比例 */
  private computePrintFitScale(): void {
    const c: webview.WebviewController | undefined = this.findableController();
    if (!c) { return; }
    const sz: number[] = this.printPaperSize();
    const m: number[] = this.printMargins();
    const printablePx: number = Math.max(120, (sz[0] - m[2] - m[3]) * 96);
    const js: string = '(function(){return String(Math.max(document.documentElement.scrollWidth||0,' +
      'document.body?document.body.scrollWidth||0:0));})();';
    c.runJavaScript(js).then((raw: string) => {
      const n: number = parseFloat(String(raw).replace(/[^0-9.]/g, ''));
      if (!isNaN(n) && n > 0) {
        this.printFitScale = Math.round(Math.max(50, Math.min(200, printablePx / n * 100)));
        if (this.printOpen && this.printScaleMode === 'fit') { this.refreshPrintPreview(); }
      }
    }).catch(() => {});
  }

  private releasePrintPreviewMap(): void {
    this.printSnapSeq++;
    const old: image.PixelMap | undefined = this.printPreviewMap;
    this.printPreviewMap = undefined;
    if (old) { try { old.release(); } catch (e) { /* ignore */ } }
  }

  private refreshPrintPreview(): void {
    if (this.printPreviewTimer >= 0) { clearTimeout(this.printPreviewTimer); }
    this.printPreviewTimer = setTimeout(() => {
      this.printPreviewTimer = -1;
      this.capturePrintPreview();
    }, 120);
  }

  /**
   * 抓取真实预览图：网页用 webPageSnapshot（渲染进程真实静态图像），
   * 起始页/功能页用 componentSnapshot 抓标签内容组件；不再绘制假横线示意。
   */
  private capturePrintPreview(): void {
    if (!this.printOpen) { return; }
    const tab: TabItem | undefined = this.activeTab();
    if (!tab) { return; }
    const seq: number = ++this.printSnapSeq;
    const assign = (pm: image.PixelMap | undefined): void => {
      if (seq !== this.printSnapSeq || !this.printOpen) {
        try { if (pm) { pm.release(); } } catch (e) { /* ignore */ }
        return;
      }
      const old: image.PixelMap | undefined = this.printPreviewMap;
      this.printPreviewMap = pm;
      if (old) { try { old.release(); } catch (e) { /* ignore */ } }
    };
    if (!tab.home && tab.feature.length === 0 && tab.url.length > 0) {
      try {
        const info: webview.SnapshotInfo = {
          id: 'khPrint' + seq.toString(), size: { width: '100%', height: '100%' }
        };
        tab.controller.webPageSnapshot(info, (err: BusinessError, result: webview.SnapshotResult) => {
          if (err && err.code) { return; }
          if (!result || !result.status || !result.imagePixelMap) { return; }
          assign(result.imagePixelMap);
        });
      } catch (e) { /* 快照失败保留标题卡 */ }
    } else {
      componentSnapshot.get('khTabPane_' + tab.id.toString())
        .then((pm: image.PixelMap) => { assign(pm); })
        .catch(() => { /* 快照失败保留标题卡 */ });
    }
  }

  /** 打开 Chrome 风格打印预览：所有打印参数在面板中确认后才执行 createPdf。 */
  private printPage(): void {
    const c: webview.WebviewController | undefined = this.findableController();
    if (!c) {
      promptAction.showToast({ message: '当前页面不支持打印', duration: 2000 });
      return;
    }
    this.printPageHint = this.printPageMode === 'custom' ? ('页面 ' + this.printPageRange) : '全部页面';
    this.printDropdown = '';
    this.printOpen = true;
    this.computePrintFitScale();
    this.refreshPrintPreview();
  }

  /** 从生成的 PDF 字节统计页数（排除 /Pages 树节点），用于打印预览右上角的页数提示。 */
  private countPdfPages(bytes: Uint8Array): number {
    const pat: number[] = [47, 84, 121, 112, 101, 32, 47, 80, 97, 103, 101]; // "/Type /Page"
    let count: number = 0;
    for (let i: number = 0; i <= bytes.length - pat.length - 1; i++) {
      if (bytes[i] !== 47) { continue; }
      let ok: boolean = true;
      for (let j: number = 1; j < pat.length; j++) {
        if (bytes[i + j] !== pat[j]) { ok = false; break; }
      }
      if (ok && bytes[i + pat.length] !== 115) { count++; } // 115 = 's'，排除 /Pages
    }
    return count;
  }

  /**
   * 按打印预览选项生成 PDF。
   * 平台接口：WebviewController.createPdf()（API 14+，SystemCapability.Web.Webview.Core），
   * 官方 PdfConfiguration 只支持纸张宽高/四边边距/缩放/背景图形（单位英寸）；
   * 灰度通过打印期 CSS filter 落实，保存后由系统应用选择框打开或继续打印。
   */
  private async doPrint(): Promise<void> {
    const c: webview.WebviewController | undefined = this.findableController();
    if (!c) {
      this.printOpen = false;
      promptAction.showToast({ message: '当前页面不支持打印', duration: 2000 });
      return;
    }
    const tab: TabItem | undefined = this.activeTab();
    const rawTitle: string = tab ? tab.title : '网页';
    const safeTitle: string = rawTitle.replace(/[\\/:*?"<>|]/g, '_').trim().substring(0, 60);
    const fileName: string = (safeTitle.length > 0 ? safeTitle : 'webpage') + '.pdf';
    this.printBusy = true;
    hilog.info(LOG_DOMAIN, 'PrintPdf', `BEGIN url=${tab ? tab.url : ''} file=${fileName} paper=${this.printPaper}`);
    const now: Date = new Date();
    const dateStr: string = now.getFullYear().toString() + '-' + (now.getMonth() + 1).toString() +
      '-' + now.getDate().toString();
    await c.runJavaScript(printStyleScript(
      this.printColor === 'gray', this.printHeaderFooter, rawTitle,
      tab ? tab.url : '', dateStr
    )).catch(() => {});
    try {
      const sz: number[] = this.printPaperSize();
      const m: number[] = this.printMargins();
      const cfg: webview.PdfConfiguration = {
        width: sz[0],
        height: sz[1],
        marginTop: m[0],
        marginBottom: m[1],
        marginLeft: m[2],
        marginRight: m[3],
        scale: this.printEffectiveScale() / 100,
        shouldPrintBackground: this.printBackground
      };
      const pdf: webview.PdfData = await c.createPdf(cfg);
      let bytes: Uint8Array = pdf.pdfArrayBuffer();
      if (bytes.byteLength === 0) { throw new Error('PDF 数据为空'); }
      if (this.printPageMode === 'custom') {
        const sub = subsetPdfPages(bytes, this.printPageRange);
        if (sub.ok) {
          bytes = sub.data;
          this.printPageHint = '页面 ' + this.printPageRange + '（共 ' + sub.selected.toString() + ' 页）';
        } else {
          hilog.warn(LOG_DOMAIN, 'PrintPdf', `page range fallback: ${sub.error}`);
          promptAction.showToast({ message: '页码筛选不可用，已打印全部页面', duration: 2200 });
        }
      }
      const pages: number = this.countPdfPages(bytes);
      if (pages > 0 && this.printPageMode !== 'custom') {
        this.printPageHint = '全部（共 ' + pages.toString() + ' 页）';
      }
      hilog.info(LOG_DOMAIN, 'PrintPdf', `createPdf bytes=${bytes.byteLength} pages=${pages} scale=${cfg.scale}`);
      const ctx: common.UIAbilityContext | undefined = this.context;
      if (!ctx) { throw new Error('页面上下文不可用'); }
      const result: ExportResult = await exportBytesToPublic(ctx, fileName, bytes);
      if (!result.ok) {
        hilog.warn(LOG_DOMAIN, 'PrintPdf', `save failed: ${result.error}`);
        promptAction.showToast({
          message: result.error.length > 0 ? result.error : '已取消保存', duration: 2200
        });
        return;
      }
      hilog.info(LOG_DOMAIN, 'PrintPdf', `saved path=${result.path} uri=${result.uri}`);
      // 打印生成的 PDF 与下载文件一致地进入下载管理，便于后续打开、复制路径或再次保存。
      const rec: DownloadRecord = {
        url: tab ? tab.url : '',
        fileName: fileName,
        mimeType: 'application/pdf',
        timestamp: Date.now(),
        localPath: '',
        publicPath: result.path,
        publicUri: result.uri,
        status: '已完成 · 已保存到下载目录',
        size: bytes.byteLength
      };
      await this.store.addDownload(rec);
      await this.refreshDownloads();
      promptAction.showToast({
        message: '已生成 PDF' + (pages > 0 ? '（' + pages.toString() + ' 页）' : '') + '：' + result.path,
        duration: 2600
      });
      if (this.printDestination === 'system') {
        // 系统打印框架需要 ohos.permission.PRINT（普通应用不可申请）；
        // 无权限时回退为系统「打开方式」，由系统 PDF 应用/打印服务接管。
        try {
          await print.print([result.path], ctx);
          return;
        } catch (pe) {
          hilog.warn(LOG_DOMAIN, 'PrintPdf', `system print unavailable: ${JSON.stringify(pe)}`);
        }
      }
      // 与「打开方式」一致：FileOpen Want 需带 viewData action、UTD 与 Picker URI 读授权，
      // 否则 startAbility 静默失败，用户只看到点了打印却没有任何反应。
      const want: Want = {
        action: 'ohos.want.action.viewData',
        uri: result.uri,
        type: 'com.adobe.pdf',
        flags: wantConstant.Flags.FLAG_AUTH_READ_URI_PERMISSION,
        parameters: {
          'ohos.ability.params.showDefaultPicker': true,
          'showCaller': true
        }
      };
      ctx.startAbility(want).catch((err: BusinessError) => {
        hilog.warn(LOG_DOMAIN, 'PrintPdf', `open failed code=${err.code} ${err.message ?? ''}`);
        promptAction.showToast({ message: 'PDF 已保存，可在下载目录打开', duration: 2200 });
      });
    } catch (err) {
      const message: string = err instanceof Error ? err.message : JSON.stringify(err);
      hilog.error(LOG_DOMAIN, 'PrintPdf', `FAILED ${message}`);
      promptAction.showToast({ message: '打印失败：' + message, duration: 3000 });
    } finally {
      this.printBusy = false;
      this.printOpen = false;
      this.releasePrintPreviewMap();
      c.runJavaScript(cleanupInjectedScript()).catch(() => {});
    }
  }

  private printPreviewTitle(): string {
    const tab: TabItem | undefined = this.activeTab();
    return tab ? tab.title : '当前网页';
  }

  private printPreviewUrl(): string {
    const tab: TabItem | undefined = this.activeTab();
    return tab ? tab.url : '';
  }

  /** Chrome 打印对话框风格的分段选择器（单参数按引用传递） */
  @Builder
  printChoiceRow(p: PrintChoiceParams) {
    Column({ space: 6 }) {
      Text(p.label).fontSize(12).fontColor(this.innerUi().TEXT_2).width('100%')
      Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
        ForEach(p.options, (o: string) => {
          Text(o).fontSize(12)
            .fontColor(o === p.current ? '#FFFFFF' : '#3C4043')
            .backgroundColor(o === p.current ? '#1A73E8' : '#E8EAED')
            .padding({ left: 12, right: 12, top: 5, bottom: 5 })
            .borderRadius(14).margin({ right: 6, bottom: 6 })
            .onClick(() => { p.onPick(o); })
        }, (o: string) => o)
      }.width('100%')
    }.width('100%')
  }

  /**
   * Chrome 风格打印预览（v2.80.1）：左侧真实网页快照纸张预览，右侧目标打印机/页面/
   * 布局/色彩/更多设置（完整纸张尺寸与自定义、边距与自定义、缩放与适合宽度、
   * 页眉和页脚、背景图形），全部按 API23 PdfConfiguration 与打印期 CSS 真实落实。
   */
  private printPreviewPaperW(): number {
    const sz: number[] = this.printPaperSize();
    const ratio: number = sz[0] / sz[1];
    let h: number = 410;
    let w: number = h * ratio;
    if (w > 500) { w = 500; h = w / ratio; }
    return Math.round(w);
  }

  private printPreviewPaperH(): number {
    const sz: number[] = this.printPaperSize();
    return Math.round(this.printPreviewPaperW() / (sz[0] / sz[1]));
  }

  private printPreviewPad(): number {
    if (this.printMargin === 'none') { return 0; }
    if (this.printMargin === 'narrow') { return 8; }
    if (this.printMargin === 'custom') {
      const m: number[] = this.printMargins();
      const sz: number[] = this.printPaperSize();
      return Math.round(((m[0] + m[1] + m[2] + m[3]) / 4) / sz[0] * this.printPreviewPaperW());
    }
    return 16;
  }

  private printOptionLabel(options: string[], marks: string[], current: string): string {
    const i: number = options.indexOf(current);
    return i >= 0 ? (i < marks.length ? marks[i] : current) : current;
  }

  /** Chrome 打印对话框风格的下拉字段：选择框完整保留，选项紧贴其下并带完整边线 */
  @Builder
  printSelectRow(p: PrintSelectParams) {
    Column({ space: 0 }) {
      Text(p.label).fontSize(12).fontColor(this.innerUi().TEXT_2).width('100%').margin({ bottom: 4 })
      Row() {
        Text(p.value).fontSize(13).fontColor(this.innerUi().TEXT).layoutWeight(1)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        Text('▾').fontSize(12).fontColor(this.innerUi().TEXT_2).margin({ left: 6 })
      }
      .width('100%').height(32).padding({ left: 10, right: 10 })
      .border({ width: 1, color: p.expanded ? '#1A73E8' : '#DADCE0', radius: 4 })
      .backgroundColor(this.innerUi().BG)
      .onClick(() => { p.onToggle(); })

      if (p.expanded) {
        Scroll() {
          Column() {
            ForEach(p.options, (o: string) => {
              Text(o).fontSize(13)
                .fontColor(o === p.value ? '#FFFFFF' : '#3C4043')
                .fontWeight(o === p.value ? FontWeight.Medium : FontWeight.Normal)
                .backgroundColor(o === p.value ? '#1A73E8'
                  : (this.printOptionHover === p.label + '|' + o ? '#F1F3F4' : '#FFFFFF'))
                .width('100%').height(32).padding({ left: 10 })
                .onHover((v: boolean) => {
                  this.printOptionHover = v ? (p.label + '|' + o) : '';
                })
                .onClick(() => { p.onPick(o); })
            }, (o: string) => o)
          }.width('100%')
        }
        // 紧接选择框下方（间距 2vp），高度按实际项数自适应，无多余空白；
        // 流内展开而非 position 浮层，保证纸张 17 项可随右侧 Scroll 滚到底。
        .width('100%').height(Math.min(200, p.options.length * 32))
        .margin({ top: 2 })
        .backgroundColor(this.innerUi().BG)
        .border({ width: 1, color: '#DADCE0', radius: 4 })
        .clip(true)
        .shadow({ radius: 8, color: '#33000000', offsetY: 3 })
        .hitTestBehavior(HitTestMode.Default)
      }
    }.width('100%')
  }

  @Builder
  printPreviewOverlay() {
    Column() {
      Column() {
        Row() {
          Text('打印').fontSize(20).fontWeight(FontWeight.Bold).fontColor(this.innerUi().TEXT)
          Blank()
          Row() {
            Text(this.printPageHint).fontSize(12)
              .fontColor(this.printHeaderHover === 'pages' ? this.innerUi().TEXT : this.innerUi().TEXT_2)
          }
          .height(30).padding({ left: 10, right: 10 }).borderRadius(15)
          .backgroundColor(this.printHeaderHover === 'pages' ? this.innerUi().SURFACE_2 : '#00000000')
          .margin({ right: 8 })
          .onHover((v: boolean) => { this.printHeaderHover = v ? 'pages' : ''; })
          Text('×').fontSize(22)
            .fontColor(this.printHeaderHover === 'close' ? this.innerUi().TEXT : this.innerUi().TEXT_2)
            .width(30).height(30)
            .textAlign(TextAlign.Center).borderRadius(15)
            .backgroundColor(this.printHeaderHover === 'close' ? this.innerUi().CHIP : '#00000000')
            .onHover((v: boolean) => { this.printHeaderHover = v ? 'close' : ''; })
            .onClick(() => { this.printOpen = false; })
        }
        .width('100%').height(52).padding({ left: 20, right: 16 })
        .border({ width: { bottom: 1 }, color: this.innerUi().BORDER })

        Row() {
          // 左侧真实纸张预览：webPageSnapshot / componentSnapshot 抓到的实际页面图像
          Column() {
            Column() {
              Stack({ alignContent: Alignment.TopStart }) {
                if (this.printHeaderFooter) {
                  Text(this.printPreviewTitle() + '   ' + this.printPaper)
                    .fontSize(6).fontColor(this.innerUi().TEXT_3)
                    .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                    .width('100%').padding({ left: 4, right: 4, top: 2 })
                    .position({ x: 0, y: 0 })
                }
                Column() {
                  if (this.printPreviewMap !== undefined) {
                    Image(this.printPreviewMap)
                      .objectFit(ImageFit.Contain)
                      .width(Math.min(200, this.printEffectiveScale()).toString() + '%')
                      .height(Math.min(200, this.printEffectiveScale()).toString() + '%')
                  } else {
                    Column({ space: 6 }) {
                      Text(this.printPreviewTitle())
                        .fontSize(11).fontWeight(FontWeight.Bold).fontColor(this.innerUi().TEXT)
                        .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis }).width('90%')
                      Text(this.printPreviewUrl())
                        .fontSize(8).fontColor(this.innerUi().TEXT_2)
                        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).width('90%')
                    }
                    .width('100%').height('100%').justifyContent(FlexAlign.Start)
                  }
                }
                .width('100%').height('100%')
                .padding(this.printPreviewPad())
                .clip(true)
                .grayscale(this.printColor === 'gray' ? 1 : 0)
                if (this.printHeaderFooter) {
                  Text(this.printPreviewUrl() + '   1 / 1')
                    .fontSize(6).fontColor(this.innerUi().TEXT_3)
                    .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                    .width('100%').padding({ left: 4, right: 4, bottom: 2 })
                    .position({ x: 0, y: '100%' })
                    .markAnchor({ x: 0, y: '100%' })
                }
              }
              .width('100%').height('100%')
            }
            .width(this.printPreviewPaperW()).height(this.printPreviewPaperH())
            .backgroundColor('#FFFFFF').borderRadius(3)
            .shadow({ radius: 8, color: '#33000000', offsetY: 3 })
          }
          .layoutWeight(1).height('100%')
          .backgroundColor(this.innerUi().SURFACE_2)
          .justifyContent(FlexAlign.Center)

          // 右侧设置栏（Scroll 包裹，窗口较小时仍可滚动到底部选项）
          Scroll() {
            Column({ space: 10 }) {
              Column({ space: 6 }) {
                Text('目标打印机').fontSize(12).fontColor(this.innerUi().TEXT_2).width('100%')
                Row({ space: 10 }) {
                  Text(Ico.print).fontFamily(Ico.FONT).fontSize(18).fontColor('#1A73E8')
                  Column({ space: 2 }) {
                    Text(this.printDestination === 'system' ? '使用系统打印对话框' : '追光 PDF 打印')
                      .fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.innerUi().TEXT)
                    Text(this.printDestination === 'system'
                      ? '生成 PDF 后交由系统打印服务，无权限时打开方式选择'
                      : '另存为 PDF，并可交由系统应用打开或打印')
                      .fontSize(10).fontColor(this.innerUi().TEXT_2)
                  }.alignItems(HorizontalAlign.Start).layoutWeight(1)
                  Text('✓').fontSize(14).fontColor('#1A73E8')
                }
                .width('100%').padding({ left: 12, right: 12, top: 10, bottom: 10 })
                .backgroundColor(this.innerUi().ACCENT_SOFT).border({ width: 1, color: '#1A73E8', radius: 8 })
                this.printChoiceRow({
                  label: '',
                  options: ['另存为 PDF', '系统打印对话框'],
                  current: this.printDestination === 'system' ? '系统打印对话框' : '另存为 PDF',
                  onPick: (v: string) => { this.printDestination = v === '系统打印对话框' ? 'system' : 'pdf'; }
                })
              }.width('100%')

              this.printSelectRow({
                label: '页面',
                value: this.printPageMode === 'all' ? '全部' : ('自定义（' + this.printPageRange + '）'),
                expanded: this.printDropdown === 'pages',
                options: ['全部', '自定义'],
                onToggle: () => { this.printDropdown = this.printDropdown === 'pages' ? '' : 'pages'; },
                onPick: (v: string) => {
                  this.printPageMode = v === '自定义' ? 'custom' : 'all';
                  this.printDropdown = '';
                  this.printPageHint = this.printPageMode === 'custom' ? ('页面 ' + this.printPageRange) : '全部页面';
                }
              })
              if (this.printPageMode === 'custom') {
                TextInput({ text: this.printPageRange, placeholder: '例如 1-3,5' })
                        .placeholderColor(this.innerUi().TEXT_3)
                        .fontColor(this.innerUi().TEXT)
                  .fontSize(12).height(30).width('100%')
                  .onChange((v: string) => {
                    this.printPageRange = v;
                    this.printPageHint = '页面 ' + v;
                  })
              }
              this.printChoiceRow({
                label: '布局',
                options: ['纵向', '横向'],
                current: this.printLayout === 'landscape' ? '横向' : '纵向',
                onPick: (v: string) => {
                  this.printLayout = v === '横向' ? 'landscape' : 'portrait';
                  this.refreshPrintPreview();
                }
              })
              this.printChoiceRow({
                label: '色彩',
                options: ['彩色', '灰度'],
                current: this.printColor === 'gray' ? '灰度' : '彩色',
                onPick: (v: string) => { this.printColor = v === '灰度' ? 'gray' : 'color'; }
              })

              Text('更多设置').fontSize(13).fontWeight(FontWeight.Medium).fontColor(this.innerUi().TEXT)
                .width('100%').margin({ top: 2 })

              this.printSelectRow({
                label: '纸张尺寸',
                value: this.printPaper,
                expanded: this.printDropdown === 'paper',
                options: PRINT_PAPERS.map((p: PrintPaperDef) => p.name),
                onToggle: () => { this.printDropdown = this.printDropdown === 'paper' ? '' : 'paper'; },
                onPick: (v: string) => {
                  this.printPaper = v;
                  this.printDropdown = '';
                  this.computePrintFitScale();
                  this.refreshPrintPreview();
                }
              })
              if (this.printPaper === '自定义') {
                Row({ space: 8 }) {
                  TextInput({ text: this.printCustomW.toString(), placeholder: '宽 mm' })
                          .placeholderColor(this.innerUi().TEXT_3)
                    .fontSize(12).height(30).layoutWeight(1)
                    .onChange((v: string) => {
                      const n: number = parseInt(v, 10);
                      if (!isNaN(n)) { this.printCustomW = Math.max(50, Math.min(600, n)); this.refreshPrintPreview(); }
                    })
                  Text('×').fontSize(12).fontColor(this.innerUi().TEXT_2)
                  TextInput({ text: this.printCustomH.toString(), placeholder: '高 mm' })
                          .placeholderColor(this.innerUi().TEXT_3)
                          .fontColor(this.innerUi().TEXT)
                    .fontSize(12).height(30).layoutWeight(1)
                    .onChange((v: string) => {
                      const n: number = parseInt(v, 10);
                      if (!isNaN(n)) { this.printCustomH = Math.max(50, Math.min(600, n)); this.refreshPrintPreview(); }
                    })
                }.width('100%')
              }
              this.printSelectRow({
                label: '边距',
                value: this.printMargin === 'none' ? '无' : (this.printMargin === 'narrow' ? '窄'
                  : (this.printMargin === 'custom' ? '自定义' : '默认')),
                expanded: this.printDropdown === 'margin',
                options: ['默认', '无', '窄', '自定义'],
                onToggle: () => { this.printDropdown = this.printDropdown === 'margin' ? '' : 'margin'; },
                onPick: (v: string) => {
                  this.printMargin = v === '无' ? 'none' : (v === '窄' ? 'narrow'
                    : (v === '自定义' ? 'custom' : 'default'));
                  this.printDropdown = '';
                  this.computePrintFitScale();
                  this.refreshPrintPreview();
                }
              })
              if (this.printMargin === 'custom') {
                Row({ space: 6 }) {
                  TextInput({ text: this.printMarginTop.toString(), placeholder: '上 mm' })
                          .placeholderColor(this.innerUi().TEXT_3)
                          .fontColor(this.innerUi().TEXT)
                    .fontSize(11).height(28).layoutWeight(1)
                    .onChange((v: string) => { const n: number = parseInt(v, 10); if (!isNaN(n)) { this.printMarginTop = Math.max(0, Math.min(50, n)); } })
                  TextInput({ text: this.printMarginBottom.toString(), placeholder: '下 mm' })
                          .placeholderColor(this.innerUi().TEXT_3)
                          .fontColor(this.innerUi().TEXT)
                    .fontSize(11).height(28).layoutWeight(1)
                    .onChange((v: string) => { const n: number = parseInt(v, 10); if (!isNaN(n)) { this.printMarginBottom = Math.max(0, Math.min(50, n)); } })
                }.width('100%')
                Row({ space: 6 }) {
                  TextInput({ text: this.printMarginLeft.toString(), placeholder: '左 mm' })
                          .placeholderColor(this.innerUi().TEXT_3)
                          .fontColor(this.innerUi().TEXT)
                    .fontSize(11).height(28).layoutWeight(1)
                    .onChange((v: string) => { const n: number = parseInt(v, 10); if (!isNaN(n)) { this.printMarginLeft = Math.max(0, Math.min(50, n)); } })
                  TextInput({ text: this.printMarginRight.toString(), placeholder: '右 mm' })
                          .placeholderColor(this.innerUi().TEXT_3)
                          .fontColor(this.innerUi().TEXT)
                    .fontSize(11).height(28).layoutWeight(1)
                    .onChange((v: string) => { const n: number = parseInt(v, 10); if (!isNaN(n)) { this.printMarginRight = Math.max(0, Math.min(50, n)); } })
                }.width('100%')
              }
              this.printSelectRow({
                label: '缩放',
                value: this.printScaleMode === 'fit' ? ('适合页面宽度（' + this.printFitScale.toString() + '%）')
                  : (this.printScaleMode === 'custom' ? this.printEffectiveScale().toString() + '%' : '默认（100%）'),
                expanded: this.printDropdown === 'scale',
                options: ['默认', '适合页面宽度', '自定义'],
                onToggle: () => { this.printDropdown = this.printDropdown === 'scale' ? '' : 'scale'; },
                onPick: (v: string) => {
                  this.printScaleMode = v === '适合页面宽度' ? 'fit' : (v === '自定义' ? 'custom' : 'default');
                  if (this.printScaleMode === 'fit') { this.computePrintFitScale(); }
                  this.printDropdown = '';
                  this.refreshPrintPreview();
                }
              })
              if (this.printScaleMode === 'custom') {
                Column({ space: 2 }) {
                  Row() {
                    Text('自定义缩放').fontSize(12).fontColor(this.innerUi().TEXT_2)
                    Blank()
                    Text(this.printScale.toString() + '%').fontSize(12).fontColor(this.innerUi().TEXT)
                  }.width('100%')
                  Slider({ value: this.printScale, min: 50, max: 200, step: 10 })
                    .width('100%').selectedColor('#1A73E8')
                    .onChange((v: number) => { this.printScale = Math.round(v); this.refreshPrintPreview(); })
                }.width('100%')
              }
              Text('选项').fontSize(12).fontColor(this.innerUi().TEXT_2).width('100%').margin({ top: 2 })
              Row() {
                Text('页眉和页脚').fontSize(13).fontColor(this.innerUi().TEXT).layoutWeight(1)
                Toggle({ type: ToggleType.Switch, isOn: this.printHeaderFooter })
                  .onChange((v: boolean) => { this.printHeaderFooter = v; })
              }.width('100%')
              Row() {
                Text('背景图形').fontSize(13).fontColor(this.innerUi().TEXT).layoutWeight(1)
                Toggle({ type: ToggleType.Switch, isOn: this.printBackground })
                  .onChange((v: boolean) => { this.printBackground = v; })
              }.width('100%')
              Text('使用系统对话框进行打印（Ctrl+Shift+P）')
                .fontSize(11).fontColor('#1A73E8').width('100%')
                .onClick(() => {
                  this.printDestination = 'system';
                  this.doPrint();
                })
            }
            .width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 })
          }
          .width(310).height('100%')
          .border({ width: { left: 1 }, color: this.innerUi().BORDER })
          .backgroundColor(this.innerUi().BG)
        }
        .layoutWeight(1).width('100%')

        Row({ space: 12 }) {
          Blank()
          Button('取消').height(32).fontSize(13).fontColor(this.innerUi().TEXT)
            .backgroundColor(this.innerUi().CHIP).borderRadius(16)
            .onClick(() => { this.printOpen = false; })
          Button(this.printBusy ? '生成中…' : '打印').height(32).fontSize(13)
            .backgroundColor('#1A73E8').borderRadius(16).enabled(!this.printBusy)
            .onClick(() => { this.doPrint(); })
        }
        .width('100%').height(48).padding({ left: 20, right: 20 })
        .border({ width: { top: 1 }, color: this.innerUi().BORDER })
      }
      .width(920).height(520)
      .backgroundColor(this.innerUi().BG).borderRadius(12)
      .shadow({ radius: 24, color: '#66000000', offsetY: 8 })
      .onClick(() => { this.printDropdown = ''; })
    }
    .width('100%').height('100%')
    .backgroundColor('#80000000')
    .justifyContent(FlexAlign.Center)
    .position({ x: 0, y: 0 })
    .zIndex(2000)
    .hitTestBehavior(HitTestMode.Default)
    .onClick(() => { this.printDropdown = ''; this.printOpen = false; })
  }


  // ---------- 用户脚本管理器（折叠在「数据与脚本」设置页） ----------
  private async openScripts(): Promise<void> {
    this.settingsSection = 'data';
    this.scriptManagerOpen = true;
    await this.openFeatureTab('settings');
  }

  private async refreshScripts(): Promise<void> {
    this.scripts = await this.scriptStore.list();
  }

  private newScript(): void {
    this.editingScript = true;
    this.editId = '';
    this.editName = '';
    this.editMatch = '*';
    this.editCode = '';
    this.editEnabled = true;
  }

  private editScript(s: UserScript): void {
    this.editingScript = true;
    this.editId = s.id;
    this.editName = s.name;
    this.editMatch = s.match;
    this.editCode = s.code;
    this.editEnabled = s.enabled;
  }

  private async saveScript(): Promise<void> {
    if (this.editName.trim().length === 0 || this.editCode.trim().length === 0) {
      promptAction.showToast({ message: '请填写脚本名称和代码', duration: 1500 });
      return;
    }
    const s: UserScript = {
      id: this.editId.length > 0 ? this.editId : newScriptId(),
      name: this.editName.trim(),
      description: '',
      match: this.editMatch.trim().length > 0 ? this.editMatch.trim() : '*',
      code: this.editCode,
      enabled: this.editEnabled,
      runAt: 'document_end'
    };
    if (this.editId.length > 0) {
      await this.scriptStore.update(s);
    } else {
      await this.scriptStore.add(s);
    }
    await this.refreshScripts();
    this.editingScript = false;
    promptAction.showToast({ message: '脚本已保存，刷新网页后生效', duration: 1800 });
  }

  private async toggleScript(s: UserScript): Promise<void> {
    const updated: UserScript = {
      id: s.id, name: s.name, description: s.description,
      match: s.match, code: s.code, enabled: !s.enabled, runAt: s.runAt
    };
    await this.scriptStore.update(updated);
    await this.refreshScripts();
  }

  private async removeScript(s: UserScript): Promise<void> {
    await this.scriptStore.remove(s.id);
    await this.refreshScripts();
    promptAction.showToast({ message: '已删除脚本：' + s.name, duration: 1200 });
  }

  private async addBuiltin(b: BuiltinScript): Promise<void> {
    const s: UserScript = {
      id: newScriptId(),
      name: b.name,
      description: b.description,
      match: b.match,
      code: b.code,
      enabled: true,
      runAt: 'document_end'
    };
    await this.scriptStore.add(s);
    await this.refreshScripts();
    promptAction.showToast({ message: '已添加：' + b.name + '，刷新网页生效', duration: 1500 });
  }

  /** 扩展商店页面识别：粘贴商店详情页 URL 或扩展 ID，给出诚实的转换评估 */
  private detectStoreExtension(): void {
    if (this.storeInput.trim().length === 0) {
      promptAction.showToast({ message: '请粘贴扩展商店详情页网址或扩展 ID', duration: 1600 });
      return;
    }
    this.storeResult = detectExtensionStore(this.storeInput);
  }

  /** 用当前标签页网址自动填入商店识别输入框 */
  private fillStoreFromCurrentTab(): void {
    const tab: TabItem | undefined = this.activeTab();
    if (!tab || tab.home) {
      promptAction.showToast({ message: '请先打开扩展商店页面', duration: 1500 });
      return;
    }
    this.storeInput = tab.url;
    this.storeResult = detectExtensionStore(tab.url);
  }

  private async importScripts(): Promise<void> {
    if (this.scriptImportText.trim().length === 0) {
      promptAction.showToast({ message: '请先粘贴脚本 JSON 或 CRX 的 manifest.json', duration: 1500 });
      return;
    }
    const text: string = this.scriptImportText.trim();
    // 判断是 manifest（CRX 转换）还是脚本列表（油猴 JSON）
    if (text.startsWith('{') && text.indexOf('"manifest_version"') >= 0) {
      const map: Map<string, string> = new Map<string, string>();
      const result: CrxConvertResult = convertManifest(text, map);
      if (!result.ok) {
        this.scriptWarning = result.warnings;
        promptAction.showToast({ message: 'CRX 转换失败，请查看提示', duration: 2000 });
        return;
      }
      const s: UserScript = {
        id: newScriptId(),
        name: result.name,
        description: result.description,
        match: result.match,
        code: result.code,
        enabled: true,
        runAt: 'document_end'
      };
      await this.scriptStore.add(s);
      await this.refreshScripts();
      this.scriptWarning = result.warnings.length > 0 ? result.warnings : '转换完成，请检查脚本是否正常工作。';
      this.scriptImportText = '';
      promptAction.showToast({ message: 'CRX 已转为脚本，请查看提示', duration: 2000 });
      return;
    }
    const added: number = await this.scriptStore.importJson(text);
    if (added === 0) {
      this.scriptWarning = '导入失败：不是有效的脚本 JSON 数组，或全部重复。';
      promptAction.showToast({ message: '未导入任何脚本', duration: 1800 });
      return;
    }
    await this.refreshScripts();
    this.scriptImportText = '';
    this.scriptWarning = '';
    promptAction.showToast({ message: `已导入 ${added} 条脚本`, duration: 1800 });
  }

  private async exportScripts(): Promise<void> {
    const text: string = await this.scriptStore.exportJson();
    this.scriptImportText = text;
    promptAction.showToast({ message: '脚本 JSON 已填入下方，可复制保存', duration: 2000 });
  }

  // ---------- 密码管理器 ----------
  private async openPasswords(): Promise<void> {
    await this.openFeatureTab('passwords');
  }

  /**
   * 关闭密码页：兼容两种打开方式。
   * - 浮层（panel==='passwords'）：清 panel 即关。
   * - 功能标签（toolbar→密码与自动填充，activeTab.feature==='passwords'）：
   *   此时 panel 本就是 'none'，只清 panel 会毫无反应（用户反馈「关闭点了没用」），必须关掉该标签。
   * 无论哪种都先退出编辑态，避免残留编辑表单。
   */
  private closePasswordsView(): void {
    this.editingPwd = false;
    this.editingPwdOriginal = undefined;
    if (this.panel === 'passwords') {
      this.panel = 'none';
      return;
    }
    const tab: TabItem | undefined = this.activeTab();
    if (tab && tab.feature === 'passwords') {
      this.closeTab(tab.id);
    } else {
      this.panel = 'none';
    }
  }

  /**
   * 查看明文密码前走系统身份认证（PIN / 人脸 / 指纹）。
   * 若设备未设置锁屏密码（免密登录），getAvailableStatus 抛 12500010/12500005，直接放行；
   * 60 秒内已通过认证也不重复弹窗。对齐 Chrome 查看密码需重新验证系统身份的约定。
   */
  private verifyBeforeRevealPassword(onPass: () => void): void {
    if (Date.now() < this.pwdVerifiedUntil) {
      onPass();
      return;
    }
    let pinAvailable: boolean = false;
    try {
      userAuth.getAvailableStatus(userAuth.UserAuthType.PIN, userAuth.AuthTrustLevel.ATL1);
      pinAvailable = true;
    } catch (e) {
      pinAvailable = false;
    }
    if (!pinAvailable) {
      this.pwdVerifiedUntil = Date.now() + 60000;
      onPass();
      return;
    }
    const challenge: Uint8Array = new Uint8Array(32);
    for (let i: number = 0; i < challenge.length; i++) {
      challenge[i] = Math.floor(Math.random() * 256);
    }
    try {
      const auth: userAuth.UserAuthInstance = userAuth.getUserAuthInstance(
        {
          challenge: challenge,
          authType: [userAuth.UserAuthType.PIN, userAuth.UserAuthType.FACE,
            userAuth.UserAuthType.FINGERPRINT],
          authTrustLevel: userAuth.AuthTrustLevel.ATL1
        },
        { title: '验证身份以查看密码' });
      auth.on('result', {
        onResult: (result: userAuth.UserAuthResult): void => {
          if (result.result === userAuth.UserAuthResultCode.SUCCESS ||
            result.result === userAuth.UserAuthResultCode.NOT_ENROLLED) {
            this.pwdVerifiedUntil = Date.now() + 60000;
            onPass();
          } else if (result.result !== userAuth.UserAuthResultCode.CANCELED) {
            promptAction.showToast({ message: '身份验证未通过，密码未显示', duration: 1600 });
          }
        }
      });
      auth.start();
    } catch (e) {
      const code: number = (e as BusinessError).code;
      if (code === 12500010 || code === 12500005) {
        this.pwdVerifiedUntil = Date.now() + 60000;
        onPass();
      } else {
        promptAction.showToast({ message: '无法启动身份验证，密码未显示', duration: 1600 });
      }
    }
  }

  private toggleCredentialReveal(cred: Credential): void {
    const key: string = cred.origin + '|' + cred.username;
    if (this.revealedPwdKey === key) {
      this.revealedPwdKey = '';
      return;
    }
    this.verifyBeforeRevealPassword(() => { this.revealedPwdKey = key; });
  }

  private async refreshCredentials(): Promise<void> {
    this.credentials = await this.vault.listAll();
    this.pwdReloadKey++;
  }

  /** 解析 CSV 文本并批量入库（粘贴与选文件两条路共用） */
  private async importCsvText(csv: string): Promise<number> {
    const creds: Credential[] = this.vault.parseCsv(csv);
    if (creds.length === 0) {
      return 0;
    }
    let ok: number = 0;
    for (const c of creds) {
      if (await this.vault.save(c)) { ok++; }
    }
    await this.refreshCredentials();
    return ok;
  }

  /** 手动粘贴 CSV（保留为备选路径） */
  private async importPasswords(): Promise<void> {
    if (this.csvInput.trim().length === 0) {
      promptAction.showToast({ message: '请先粘贴 CSV 内容，或用上方「选择 CSV 文件」', duration: 1800 });
      return;
    }
    const ok: number = await this.importCsvText(this.csvInput);
    this.csvInput = '';
    if (ok === 0) {
      promptAction.showToast({ message: '未解析到有效密码，请检查格式（name,url,username,password）', duration: 2200 });
      return;
    }
    promptAction.showToast({ message: `已导入 ${ok} 条密码`, duration: 2000 });
  }

  /** 一键选择浏览器导出的密码 CSV 文件并自动识别导入 */
  private async importPasswordsFromFile(): Promise<void> {
    if (!this.context) {
      promptAction.showToast({ message: '页面尚未就绪，请稍后再试', duration: 1500 });
      return;
    }
    const text: string = await pickTextFile(this.context, ['.csv', '.txt'], 20 * 1024 * 1024);
    if (text.length === 0) {
      promptAction.showToast({ message: '未选择文件或读取失败', duration: 1800 });
      return;
    }
    const ok: number = await this.importCsvText(text);
    if (ok === 0) {
      promptAction.showToast({
        message: looksLikePasswordCsv(text) ? '文件是 CSV 但没解析出密码，请检查列顺序' : '这个文件不像密码 CSV（应为 name,url,username,password）',
        duration: 2600
      });
      return;
    }
    promptAction.showToast({ message: `已从文件导入 ${ok} 条密码`, duration: 2000 });
  }

  /** 一键选择书签 HTML 文件（Chrome/Edge/Firefox 导出格式）导入书签 */
  private async importBookmarksFromFile(): Promise<void> {
    if (!this.context) {
      promptAction.showToast({ message: '页面尚未就绪，请稍后再试', duration: 1500 });
      return;
    }
    const text: string = await pickTextFile(this.context, ['.html', '.htm'], 20 * 1024 * 1024);
    if (text.length === 0) {
      promptAction.showToast({ message: '未选择文件或读取失败', duration: 1800 });
      return;
    }
    const tree: BookmarkNode[] = parseBookmarksTree(text);
    const total: number = countBookmarkLinks(tree);
    if (total === 0) {
      promptAction.showToast({ message: '未解析到书签，请确认是浏览器导出的书签 HTML', duration: 2400 });
      return;
    }
    const folders: number = this.bmCountFolders(tree);
    const hasBar: boolean = tree.some((n: BookmarkNode) =>
      n.kind === 'folder' && (n.name === '书签栏' || n.name === 'Bookmarks bar' ||
        n.name === 'Bookmarks Bar' || n.name === '收藏夹栏'));
    promptAction.showDialog({
      title: '导入书签',
      message: `解析到 ${total} 个链接、${folders} 个文件夹。\n\n` +
        '「导入为书签栏文件夹」：保留文件中的「书签栏」顶层文件夹。\n' +
        '「直接导入」：展开顶层「书签栏」，其下内容与已有文件夹并列。',
      buttons: [
        { text: '导入为书签栏文件夹', color: '#2964D6' },
        { text: '直接导入', color: '#2964D6' },
        { text: '取消', color: '#8A8A8E' }
      ]
    }, (err: BusinessError, data: promptAction.ShowDialogSuccessResponse) => {
      if (err || data.index === 2) { return; }
      void this.applyBookmarkImport(tree, data.index === 1 && hasBar, total);
    });
  }

  /** 按用户选择的层级把解析出的书签树合并进现有书签 */
  private async applyBookmarkImport(tree: BookmarkNode[], flattenBar: boolean, total: number): Promise<void> {
    let importTree: BookmarkNode[] = tree;
    if (flattenBar) {
      const flat: BookmarkNode[] = [];
      for (const n of tree) {
        if (n.kind === 'folder' && (n.name === '书签栏' || n.name === 'Bookmarks bar' ||
          n.name === 'Bookmarks Bar' || n.name === '收藏夹栏')) {
          for (const c of n.children) { flat.push(c); }
        } else {
          flat.push(n);
        }
      }
      importTree = flat;
    }
    // 合并：按 (所在文件夹路径 + URL) 去重，重复导入不会产生两份
    let added: number = 0;
    for (const node of importTree) {
      added += this.mergeBookmarkNode(node, this.bookmarkTree);
    }
    await this.store.saveBookmarkTree(this.bookmarkTree);
    this.bookmarks = await this.store.getBookmarks();
    const folders: number = this.bmCountFolders(importTree);
    this.bmFolderPath = [];
    this.bmRevision += 1;
    await this.openFeatureTab('bookmarks');
    // 只在本次导入后一次性限流补齐新书签图标，不随每次冷启动常驻执行。
    if (added > 0) { setTimeout(() => { this.probeBookmarkIcons(); }, 1200); }
    promptAction.showToast({
      message: `已导入 ${added} 个链接、${folders} 个文件夹（解析到 ${total} 个链接）。` +
        (folders > 0 ? '点文件夹可进入下一层。' : '该文件没有文件夹标签，所以是平级结构。'),
      duration: 3200
    });
  }

  /** 导出全部书签为标准 HTML：文件夹层级原样保留，可再导入 Chrome / Edge / 本浏览器 */
  private async exportBookmarksHtml(): Promise<void> {
    const ctx: common.UIAbilityContext | undefined = this.context;
    if (!ctx) {
      promptAction.showToast({ message: '页面尚未就绪，请稍后再试', duration: 1500 });
      return;
    }
    const total: number = countBookmarkLinks(this.bookmarkTree);
    if (total === 0) {
      promptAction.showToast({ message: '还没有书签可导出', duration: 1600 });
      return;
    }
    const stamp: string = Date.now().toString();
    const result: ExportResult = await exportTextToPublic(ctx,
      'kaihong-bookmarks-' + stamp + '.html', buildBookmarksHtml(this.bookmarkTree));
    if (result.ok) {
      promptAction.showToast({ message: `已导出 ${total} 个书签：${result.path}`, duration: 2600 });
    } else if (result.error !== '已取消保存') {
      promptAction.showToast({ message: result.error, duration: 2600 });
    }
  }

  /** 导出密码 CSV：列顺序与导入器完全一致，可直接再导入 */
  private async exportPasswordsCsv(): Promise<void> {
    const ctx: common.UIAbilityContext | undefined = this.context;
    if (!ctx) {
      promptAction.showToast({ message: '页面尚未就绪，请稍后再试', duration: 1500 });
      return;
    }
    if (this.credentials.length === 0) {
      promptAction.showToast({ message: '还没有已保存的密码可导出', duration: 1600 });
      return;
    }
    const stamp: string = Date.now().toString();
    const result: ExportResult = await exportTextToPublic(ctx,
      'kaihong-passwords-' + stamp + '.csv', buildPasswordsCsv(this.credentials));
    if (result.ok) {
      promptAction.showToast({ message: `已导出 ${this.credentials.length} 条密码：${result.path}`, duration: 2600 });
    } else if (result.error !== '已取消保存') {
      promptAction.showToast({ message: result.error, duration: 2600 });
    }
  }

  private bmCountFolders(nodes: BookmarkNode[]): number {
    let n: number = 0;
    for (const node of nodes) {
      if (node.kind === 'folder') {
        n += 1 + this.bmCountFolders(node.children);
      }
    }
    return n;
  }

  /** 把导入树的一个节点合并进现有树：同名文件夹复用，同 URL 链接跳过 */
  private mergeBookmarkNode(node: BookmarkNode, target: BookmarkNode[]): number {
    if (node.kind === 'link') {
      if (target.some((n: BookmarkNode) => n.kind === 'link' && n.url === node.url)) {
        return 0;
      }
      target.push({
        id: 'imp_' + Date.now().toString() + '_' + target.length.toString(),
        name: node.name, kind: 'link', url: node.url, children: [], collapsed: false
      });
      return 1;
    }
    // 文件夹：找同名（忽略大小写）复用，否则新建
    let folder: BookmarkNode | undefined = target.find(
      (n: BookmarkNode) => n.kind === 'folder' && n.name.toLowerCase() === node.name.toLowerCase());
    if (!folder) {
      folder = {
        id: 'impf_' + Date.now().toString() + '_' + target.length.toString(),
        name: node.name, kind: 'folder', url: '', children: [], collapsed: false
      };
      target.push(folder);
    }
    let added: number = 0;
    for (const child of node.children) {
      added += this.mergeBookmarkNode(child, folder.children);
    }
    return added;
  }

  /** 取当前文件夹路径对应的节点数组（根目录返回 this.bookmarkTree） */
  private currentBookmarkList(): BookmarkNode[] {
    let list: BookmarkNode = {
      id: '__root__', name: '', kind: 'folder', url: '', children: this.bookmarkTree, collapsed: false
    };
    for (const idx of this.bmFolderPath) {
      if (list.children.length === 0) { break; }
      const next: BookmarkNode | undefined = list.children[idx];
      if (!next || next.kind !== 'folder') { break; }
      list = next;
    }
    return list.children;
  }

  /** 深拷贝书签树：改动深层节点后必须换新数组引用，ArkUI 才会重新渲染。 */
  private cloneBookmarkTree(list: BookmarkNode[]): BookmarkNode[] {
    const out: BookmarkNode[] = [];
    for (const n of list) {
      out.push({
        id: n.id, name: n.name, kind: n.kind, url: n.url, collapsed: n.collapsed,
        favicon: n.favicon,
        children: this.cloneBookmarkTree(n.children)
      });
    }
    return out;
  }

  private async persistBookmarkTree(): Promise<void> {
    await this.store.saveBookmarkTree(this.bookmarkTree);
    this.bookmarkTree = this.cloneBookmarkTree(this.bookmarkTree);
    this.bmRevision += 1;
    this.bookmarks = await this.store.getBookmarks();
  }

  /** 面包屑文字，如「全部书签 / 学习 / 编程」 */
  private bookmarkBreadcrumb(): string {
    if (this.bmFolderPath.length === 0) { return '全部书签'; }
    const parts: string[] = ['全部书签'];
    let list: BookmarkNode[] = this.bookmarkTree;
    for (const idx of this.bmFolderPath) {
      if (idx < 0 || idx >= list.length) { break; }
      const node: BookmarkNode = list[idx];
      if (node.kind !== 'folder') { break; }
      parts.push(node.name);
      list = node.children;
    }
    return parts.join(' / ');
  }

  /** 收集全部文件夹（含根目录）为带路径的行，供书签管理页左侧树显示 */
  private bmFolderRows(): BmFolderRow[] {
    const out: BmFolderRow[] = [];
    const root: BmFolderRow = { node: {
      id: '__root__', name: '全部书签', kind: 'folder', url: '', children: this.bookmarkTree,
      collapsed: false
    }, depth: 0, path: [] };
    out.push(root);
    const walk = (nodes: BookmarkNode[], depth: number, prefix: number[]): void => {
      for (let i: number = 0; i < nodes.length; i++) {
        const n: BookmarkNode = nodes[i];
        if (n.kind !== 'folder') { continue; }
        const path: number[] = prefix.concat([i]);
        out.push({ node: n, depth: depth, path: path });
        walk(n.children, depth + 1, path);
      }
    };
    walk(this.bookmarkTree, 1, []);
    return out;
  }

  /** 左侧树点击文件夹：设置当前路径，并递增版本号强制右侧列表重建 */
  private bmSelectFolder(row: BmFolderRow): void {
    this.bmFolderPath = row.path.slice();
    this.bmRevision += 1;
  }

  /** 当前路径是否在左侧树里被选中（比较索引路径） */
  private bmPathActive(path: number[]): boolean {
    if (path.length !== this.bmFolderPath.length) { return false; }
    for (let i: number = 0; i < path.length; i++) {
      if (path[i] !== this.bmFolderPath[i]) { return false; }
    }
    return true;
  }

  /** 新建一个文件夹到当前目录（书签管理器顶部输入框） */
  private async bmCreateFolder(): Promise<void> {
    const name: string = this.bmNewFolderName.trim();
    if (name.length === 0) {
      promptAction.showToast({ message: '请输入文件夹名称', duration: 1500 });
      return;
    }
    const list: BookmarkNode[] = this.currentBookmarkList();
    list.push({
      id: 'uf_' + Date.now().toString(), name: name, kind: 'folder',
      url: '', children: [], collapsed: false
    });
    this.bmNewFolderName = '';
    await this.persistBookmarkTree();
    promptAction.showToast({ message: `已新建文件夹「${name}」`, duration: 1500 });
  }

  /** 取目标文件夹的 children；'__root__' 返回书签树根 */
  private bmTargetList(targetId: string): BookmarkNode[] | undefined {
    if (targetId === '__root__') { return this.bookmarkTree; }
    const folder: BookmarkNode | undefined = this.bmFind(targetId, this.bookmarkTree);
    if (!folder || folder.kind !== 'folder') { return undefined; }
    return folder.children;
  }

  /** 打开通用新建文件夹弹窗。forSave=true 时创建后自动选中为收藏目标。 */
  private bmOpenFolderCreateDialog(targetId: string, forSave: boolean): void {
    this.bmFolderCreateTargetId = targetId.length > 0 ? targetId : '__root__';
    this.bmFolderCreateForSave = forSave;
    this.bmFolderCreateName = '';
    this.bmShowFolderCreatePicker = true;
  }

  /** Chrome Ctrl+Shift+D：把所有网页标签一次性收藏到新建文件夹 */
  private async bookmarkAllTabs(): Promise<void> {
    const webTabs: TabItem[] = this.tabs.filter((t: TabItem) =>
      !t.home && t.feature.length === 0 && t.url.length > 0 && !t.url.startsWith('about:'));
    if (webTabs.length === 0) {
      promptAction.showToast({ message: '没有可收藏的网页标签', duration: 1400 });
      return;
    }
    const stamp: string = new Date().toLocaleString('zh-CN', { hour12: false });
    const folder: BookmarkNode = {
      id: 'nf_' + Date.now().toString(), name: '全部标签 ' + stamp,
      kind: 'folder', url: '', children: [], collapsed: false
    };
    for (const t of webTabs) {
      folder.children.push({
        id: newScriptId(), name: t.title.length > 0 ? t.title : t.url,
        kind: 'link', url: t.url, children: [], collapsed: false
      });
    }
    this.bookmarkTree.push(folder);
    this.bmRevision++;
    await this.persistBookmarkTree();
    promptAction.showToast({ message: `已收藏 ${webTabs.length} 个标签到「${folder.name}」`, duration: 1800 });
  }

  /** 通用新建文件夹落盘，返回新文件夹 id（失败返回空串） */
  private async bmConfirmFolderCreate(): Promise<void> {
    const name: string = this.bmFolderCreateName.trim();
    if (name.length === 0) {
      promptAction.showToast({ message: '请输入文件夹名称', duration: 1400 });
      return;
    }
    const list: BookmarkNode[] | undefined = this.bmTargetList(this.bmFolderCreateTargetId);
    if (!list) {
      promptAction.showToast({ message: '目标文件夹已不存在', duration: 1400 });
      return;
    }
    const folder: BookmarkNode = {
      id: 'nf_' + Date.now().toString(), name: name, kind: 'folder',
      url: '', children: [], collapsed: false
    };
    list.push(folder);
    await this.persistBookmarkTree();
    if (this.bmFolderCreateForSave) {
      this.bmSaveTargetId = folder.id;
    } else {
      const path: number[] | undefined = this.bmFindFolderPath(folder.id, this.bookmarkTree, []);
      if (path) { this.bmFolderPath = path; }
    }
    this.bmShowFolderCreatePicker = false;
    this.bmFolderCreateName = '';
    promptAction.showToast({ message: `已新建文件夹「${name}」`, duration: 1500 });
  }

  /** 收藏弹窗内快速新建文件夹：用当前选中的保存位置作父目录，并自动选中新文件夹 */
  private async bmQuickCreateFolderForSave(): Promise<void> {
    this.bmFolderCreateTargetId = this.bmSaveTargetId;
    this.bmFolderCreateForSave = true;
    await this.bmConfirmFolderCreate();
  }

  /** 递归找文件夹的索引路径，rr 移动后用它重建左侧树选中态 */
  private bmFindFolderPath(id: string, list: BookmarkNode[], prefix: number[]): number[] | undefined {
    for (let i: number = 0; i < list.length; i++) {
      const node: BookmarkNode = list[i];
      if (node.id === id) { return prefix.concat([i]); }
      if (node.kind === 'folder') {
        const found: number[] | undefined = this.bmFindFolderPath(id, node.children, prefix.concat([i]));
        if (found) { return found; }
      }
    }
    return undefined;
  }

  private bmSelectFolderById(id: string): void {
    if (id === '__root__') {
      this.bmFolderPath = [];
      return;
    }
    const path: number[] | undefined = this.bmFindFolderPath(id, this.bookmarkTree, []);
    if (path) { this.bmFolderPath = path; }
  }

  /** 打开书签编辑器（新增或编辑链接/文件夹） */
  private bmOpenEditor(node: BookmarkNode | undefined): void {
    if (node) {
      this.bmEditId = node.id;
      this.bmEditName = node.name;
      this.bmEditUrl = node.url;
    } else {
      this.bmEditId = '';
      this.bmEditName = '';
      this.bmEditUrl = '';
    }
    // 编辑器浮层只画在书签管理标签里。书签栏右键「修改…」是在网页上触发的，
    // 如果只置 bmShowEditor 而不切到管理标签，用户看到的就是「点了没反应」。
    const active: TabItem | undefined = this.activeTab();
    if (!active || active.feature !== 'bookmarks') {
      this.openFeatureTab('bookmarks');
    }
    this.bmShowEditor = true;
  }

  /** 在树中递归查找节点及其父数组 */
  private bmFind(id: string, list: BookmarkNode[]): BookmarkNode | undefined {
    for (const node of list) {
      if (node.id === id) { return node; }
      if (node.kind === 'folder') {
        const found: BookmarkNode | undefined = this.bmFind(id, node.children);
        if (found) { return found; }
      }
    }
    return undefined;
  }

  /** 书签/文件夹上移下移一位：对齐自定义工具栏 ↑↓，解决 OpenHarmony 平台拖拽难操控 */
  private async bmReorder(id: string, delta: number): Promise<void> {
    const list: BookmarkNode[] = this.currentBookmarkList();
    const idx: number = list.findIndex((n: BookmarkNode) => n.id === id);
    const to: number = idx + delta;
    if (idx < 0 || to < 0 || to >= list.length) { return; }
    const moved: BookmarkNode = list.splice(idx, 1)[0];
    list.splice(to, 0, moved);
    await this.persistBookmarkTree();
  }

  /** 从树中递归删除节点（按 id，避免同名误删） */
  private bmRemove(id: string, list: BookmarkNode[]): boolean {
    const idx: number = list.findIndex((n: BookmarkNode) => n.id === id);
    if (idx >= 0) {
      list.splice(idx, 1);
      return true;
    }
    for (const node of list) {
      if (node.kind === 'folder' && this.bmRemove(id, node.children)) { return true; }
    }
    return false;
  }

  private async bmSaveEdit(): Promise<void> {
    const name: string = this.bmEditName.trim();
    if (name.length === 0) {
      promptAction.showToast({ message: '名称不能为空', duration: 1500 });
      return;
    }
    if (this.bmEditId.length > 0) {
      const node: BookmarkNode | undefined = this.bmFind(this.bmEditId, this.bookmarkTree);
      if (node) {
        node.name = name;
        if (node.kind === 'link') {
          const url: string = this.bmEditUrl.trim();
          if (url.length === 0) {
            promptAction.showToast({ message: '网址不能为空', duration: 1500 });
            return;
          }
          node.url = url;
        }
      }
    } else {
      // 新增：在当前目录建链接
      const url: string = this.bmEditUrl.trim();
      if (url.length === 0) {
        promptAction.showToast({ message: '网址不能为空', duration: 1500 });
        return;
      }
      const list: BookmarkNode[] = this.currentBookmarkList();
      list.push({
        id: 'ul_' + Date.now().toString(), name: name, kind: 'link',
        url: url, children: [], collapsed: false
      });
    }
    this.bmShowEditor = false;
    await this.persistBookmarkTree();
    promptAction.showToast({ message: '已保存', duration: 1200 });
  }

  private async bmDeleteNode(node: BookmarkNode): Promise<void> {
    this.bmRemove(node.id, this.bookmarkTree);
    await this.persistBookmarkTree();
    promptAction.showToast({ message: '已删除' + (node.kind === 'folder' ? '文件夹及其内容' : '书签'), duration: 1400 });
  }

  /** 列出所有文件夹（含根目录），供「移动到」选择框使用 */
  private bmFolderOptions(): BookmarkNode[] {
    const out: BookmarkNode[] = [{
      id: '__root__', name: '全部书签（根目录）', kind: 'folder', url: '', children: [], collapsed: false
    }];
    const walk = (list: BookmarkNode[]): void => {
      for (const node of list) {
        if (node.kind === 'folder') {
          out.push(node);
          walk(node.children);
        }
      }
    };
    walk(this.bookmarkTree);
    return out;
  }

  /** 判断 targetId 是否为 sourceId 的子孙，防止把文件夹拖进自己造成环 */
  private bmIsDescendant(source: BookmarkNode, targetId: string): boolean {
    for (const child of source.children) {
      if (child.id === targetId) { return true; }
      if (child.kind === 'folder' && this.bmIsDescendant(child, targetId)) { return true; }
    }
    return false;
  }

  /** 从树中摘除节点并返回它 */
  private bmTakeNode(id: string, list: BookmarkNode[]): BookmarkNode | undefined {
    const idx: number = list.findIndex((n: BookmarkNode) => n.id === id);
    if (idx >= 0) {
      const taken: BookmarkNode = list[idx];
      list.splice(idx, 1);
      return taken;
    }
    for (const node of list) {
      if (node.kind === 'folder') {
        const found: BookmarkNode | undefined = this.bmTakeNode(id, node.children);
        if (found) { return found; }
      }
    }
    return undefined;
  }

  /** 节点是否直接位于根目录（用于「移到根目录」判定与界面提示） */
  private bmInRoot(nodeId: string): boolean {
    return this.bookmarkTree.some((n: BookmarkNode) => n.id === nodeId);
  }

  /**
   * 把节点移动到目标文件夹（targetId='__root__' 表示移到根目录，即移出文件夹）。
   * 如果目标节点不存在或是自身的子孙，则放弃并提示；已在目标目录时给出明确反馈，不静默失败。
   */
  private async bmMoveTo(nodeId: string, targetId: string): Promise<void> {
    if (nodeId.length === 0 || nodeId === targetId) { return; }
    const source: BookmarkNode | undefined = this.bmFind(nodeId, this.bookmarkTree);
    if (!source) { return; }
    if (targetId !== '__root__') {
      if (this.bmIsDescendant(source, targetId)) {
        promptAction.showToast({ message: '不能把文件夹移入它自己的子文件夹', duration: 2000 });
        return;
      }
    }
    const targetFolder: BookmarkNode | undefined = targetId === '__root__'
      ? undefined
      : this.bmFind(targetId, this.bookmarkTree);
    if (targetId !== '__root__' && (!targetFolder || targetFolder.kind !== 'folder')) { return; }
    const targetList: BookmarkNode[] = targetFolder ? targetFolder.children : this.bookmarkTree;
    // 已经在目标目录中：明确提示，避免「点了没反应」
    if (targetList.some((n: BookmarkNode) => n.id === nodeId)) {
      promptAction.showToast({
        message: targetId === '__root__' ? '已位于根目录' : '已位于该文件夹',
        duration: 1400
      });
      return;
    }
    const taken: BookmarkNode | undefined = this.bmTakeNode(nodeId, this.bookmarkTree);
    if (!taken) { return; }
    // bmTakeNode 会触发 @State 数组观测更新，移动前缓存的 targetList 可能已失效；
    // 必须在摘除之后重新从 this.bookmarkTree 取目标数组再 push，否则节点会「移出但未落入」。
    if (targetId === '__root__') {
      this.bookmarkTree.push(taken);
    } else {
      const dest: BookmarkNode | undefined = this.bmFind(targetId, this.bookmarkTree);
      if (!dest || dest.kind !== 'folder') { return; }
      dest.children.push(taken);
    }
    await this.persistBookmarkTree();
    const destName: string = targetId === '__root__'
      ? '根目录'
      : (this.bmFind(targetId, this.bookmarkTree)?.name ?? '目标文件夹');
    promptAction.showToast({ message: `已移动到「${destName}」`, duration: 1600 });
  }

  /** 打开「移动到文件夹」选择框 */
  private bmOpenMovePicker(node: BookmarkNode): void {
    this.bmMoveNodeId = node.id;
    this.bmShowMovePicker = true;
  }

  // ---------- 书签批量选择 ----------
  /** 进入/退出批量模式，进入时清空上次选中 */
  private bmToggleSelectMode(): void {
    this.bmSelectMode = !this.bmSelectMode;
    this.bmSelectedIds = [];
  }

  /** 单击一条书签切换选中状态（用新数组赋值才能触发 @State 刷新） */
  private bmToggleSelected(id: string): void {
    const idx: number = this.bmSelectedIds.indexOf(id);
    if (idx >= 0) {
      this.bmSelectedIds = this.bmSelectedIds.filter((x: string) => x !== id);
    } else {
      this.bmSelectedIds = this.bmSelectedIds.concat([id]);
    }
  }

  /** 全选 / 取消全选当前目录 */
  private bmToggleSelectAll(): void {
    const list: BookmarkNode[] = this.currentBookmarkList();
    if (this.bmSelectedIds.length === list.length) {
      this.bmSelectedIds = [];
    } else {
      const ids: string[] = [];
      for (const node of list) { ids.push(node.id); }
      this.bmSelectedIds = ids;
    }
  }

  /**
   * 批量把选中项移动到根目录。逐项 bmTakeNode 后统一 persist，只写一次盘。
   * 只处理当前仍在树里的节点；已在根目录的项 bmTakeNode 仍能拿到再放回，顺序无碍。
   */
  private async bmBatchMoveToRoot(): Promise<void> {
    if (this.bmSelectedIds.length === 0) {
      promptAction.showToast({ message: '请先勾选要移动的书签', duration: 1500 });
      return;
    }
    let moved: number = 0;
    for (const id of this.bmSelectedIds) {
      const taken: BookmarkNode | undefined = this.bmTakeNode(id, this.bookmarkTree);
      if (taken) {
        this.bookmarkTree.push(taken);
        moved++;
      }
    }
    if (moved > 0) { await this.persistBookmarkTree(); }
    this.bmSelectMode = false;
    this.bmSelectedIds = [];
    promptAction.showToast({ message: `已将 ${moved} 项移到根目录`, duration: 1600 });
  }

  /**
   * 书签栏各项矩形 [x, width]（屏幕 vp 坐标，onAreaChange.globalPosition.x + width）。
   * key = 'bar_0'(全部书签) / 'bar_1..n'(各书签)，用于判定指针落在项的哪一侧/是否进文件夹。
   */
  private bmBarRects: Map<string, number[]> = new Map<string, number[]>();

  /** 把 Area 的 Length 安全转成数字（Length 可能是 "88vp" 字符串或 undefined，直接 as number 会失效） */
  private bmPx(v: Length | undefined): number {
    const n: number = parseFloat(String(v));
    return isNaN(n) ? 0 : n;
  }

  /**
   * 拖拽经过书签栏项时计算 drop 位置——严格照搬 Chromium
   * `BookmarkBarView::CalculateDropLocation()`：
   *
   * 普通书签（node->is_url()）：
   *   button_x < button_w/2  → index=i     （插到它前）
   *   否则                   → index=i+1   （插到它后）
   * 文件夹（node->is_folder()）：
   *   button_x <= kDropBetweenPixels        → index=i     （插到文件夹前）
   *   button_x <  w - kDropBetweenPixels    → on=true     （进入文件夹，不画线）
   *   否则                                   → index=i+1   （插到文件夹后）
   *
   * bmBarInsertIndex 语义（含「全部书签」占位）：-1=不画线/进文件夹，
   * 0=最前，1..n=各书签前，n+1=末尾。
   * idx = 含占位的项序号（根项=0，书签=1..n）；isFolder 标记是否文件夹项。
   * 坐标用屏幕 vp：getDisplayX() 与 onAreaChange.globalPosition.x。
   */
  private bmUpdateBarInsert(idx: number, event: DragEvent, isFolder: boolean = false): void {
    let x: number = 0;
    try { x = event.getDisplayX(); } catch (err) { x = event.getWindowX(); }
    const rect: number[] | undefined = this.bmBarRects.get('bar_' + idx.toString());
    if (!rect || rect.length < 2 || rect[1] <= 0) {
      this.bmBarInsertIndex = idx;
      return;
    }
    const buttonX: number = x - rect[0];       // views::button_x
    const buttonW: number = rect[1];           // views::button_w
    const kDropBetweenPixels: number = 3;      // Chromium ui/views 同名常量
    if (isFolder) {
      if (buttonX <= kDropBetweenPixels) {
        this.bmBarInsertIndex = idx;           // 左边缘 → 插到它前
      } else if (buttonX < buttonW - kDropBetweenPixels) {
        this.bmBarInsertIndex = -1;            // 中段 → 进入文件夹（on=true，不画线）
      } else {
        this.bmBarInsertIndex = idx + 1;       // 右边缘 → 插到它后
      }
    } else {
      this.bmBarInsertIndex = buttonX < buttonW / 2 ? idx : idx + 1;
    }
  }

  /**
   * 垂直列表（书签栏文件夹下拉 / 书签管理器）通用插入点计算，对齐标签拖拽的蓝色分割线方案。
   * 指针落在该行上半 → 插到该行前；下半 → 插到该行后。
   * 坐标统一用屏幕坐标 getDisplayY 与 onAreaChange 记的 globalPosition.y 比较（均为 vp，
   * 之前的混用 getWindowX 会差一个窗口偏移导致落点错乱）。
   */
  private bmUpdateRowDrop(rowId: string, event: DragEvent, scope: 'popup' | 'mgr'): void {
    let y: number = 0;
    try { y = event.getDisplayY(); } catch (err) { y = event.getWindowY(); }
    const rect: number[] | undefined = this.bmRowRects.get(scope + '_' + rowId);
    let after: boolean = false;
    if (rect && rect.length >= 2 && rect[1] > 0) {
      after = y >= rect[0] + rect[1] / 2;
    }
    if (scope === 'popup') {
      this.bmPopupDropRowId = rowId;
      this.bmPopupDropAfter = after;
    } else {
      this.bmMgrDropRowId = rowId;
      this.bmMgrDropAfter = after;
    }
  }

  /** 垂直列表行坐标 [globalY, height]，key = scope_nodeId */
  private bmRowRects: Map<string, number[]> = new Map<string, number[]>();

  private bmClearRowDrop(scope: 'popup' | 'mgr'): void {
    if (scope === 'popup') {
      this.bmPopupDropRowId = '';
      this.bmPopupDropAfter = false;
    } else {
      this.bmMgrDropRowId = '';
      this.bmMgrDropAfter = false;
    }
  }

  /**
   * 找到包含 targetId 的直接子节点数组（用于精确插入，不受展平层级下标影响）。
   * 返回 targetList 与 target 在其中的下标；找不到返回 undefined。
   */
  private bmParentListOf(targetId: string, list: BookmarkNode[]): BookmarkNode[] | undefined {
    if (list.some((n: BookmarkNode) => n.id === targetId)) { return list; }
    for (const node of list) {
      if (node.kind === 'folder') {
        const found: BookmarkNode[] | undefined = this.bmParentListOf(targetId, node.children);
        if (found) { return found; }
      }
    }
    return undefined;
  }

  /** 悬停文件夹超过 1s 自动展开，便于把书签放到文件夹内的具体位置 */
  private bmScheduleHoverExpand(idx: number, folderId: string): void {
    this.bmCancelHoverExpand();
    this.bmHoverExpandId = folderId;
    this.bmHoverTimer = setTimeout(() => {
      if (this.bmHoverExpandId === folderId && this.bmDragId.length > 0) {
        this.barPopIndex = idx;
      }
    }, 1000);
  }

  private bmCancelHoverExpand(): void {
    if (this.bmHoverTimer >= 0) {
      clearTimeout(this.bmHoverTimer);
      this.bmHoverTimer = -1;
    }
    this.bmHoverExpandId = '';
  }

  /**
   * 拖拽释放到书签栏某一项（对齐标签拖拽：松手时用 event 实时重算落点）。
   * idx = 该项在 this.bookmarkTree 中的原始下标（不含「全部书签」）。
   * v2.74 修复三点：
   *  1) 恢复「拖到文件夹=移入该文件夹」（v2.73 误删，导致用户无法把书签拖进文件夹）；
   *  2) onDrop 用 event 重新计算落点，不再依赖 onDragMove 缓存的 insertIndex——
   *     用户拖到位后停顿，缓存可能因 onDragLeave 等被清掉，松手就落空；
   *  3) 链接排序必须先摘除源再按 id 定位目标，避免相邻偏移导致「移错位置」。
   */
  private async bmBarDropOn(target: BookmarkNode, idx: number, event?: DragEvent): Promise<void> {
    const sourceId: string = this.bmDragId;
    this.bmDragId = '';
    this.bmBarDropTargetId = '';
    this.bmCancelHoverExpand();
    if (sourceId.length === 0 || sourceId === target.id) {
      this.bmBarInsertIndex = -1;
      return;
    }

    // 关键：松手瞬间用 event 重算落点——拖到位后无论停顿多久都能正确放下。
    // insertAt=-1 表示指针在该项"中段"（没到缝隙）：文件夹就移入，链接则忽略（不做无意义调整）。
    if (event) { this.bmUpdateBarInsert(idx + 1, event); }
    const insertAt: number = this.bmBarInsertIndex;
    this.bmBarInsertIndex = -1;

    if (insertAt === -1) {
      // 落在文件夹本体 → 移入；落在链接中段 → 不调整（Chrome 也是需对准缝隙才插入）
      if (target.kind === 'folder') {
        if (this.bmIsDescendant(target, sourceId)) {
          promptAction.showToast({ message: '不能把文件夹移入它自己的子文件夹', duration: 2000 });
          return;
        }
        await this.bmMoveTo(sourceId, target.id);
        promptAction.showToast({ message: `已移入「${target.name}」`, duration: 1200 });
      }
      return;
    }

    // 落在缝隙（左/右边缘）→ 按插入线位置同级排序，文件夹也参与排序（"放在旁边空隙就插空"）。
    // 插入线索引含「全部书签」占位：idx+1=插到 target 之前，idx+2=插到 target 之后。
    const after: boolean = insertAt === idx + 2;
    const source: BookmarkNode | undefined = this.bmTakeNode(sourceId, this.bookmarkTree);
    if (!source) { return; }
    // 摘除后再按 id 查目标下标，天然消掉源在目标之前时的那一位偏移。
    let at: number = this.bookmarkTree.findIndex((n: BookmarkNode) => n.id === target.id);
    if (at < 0) { at = this.bookmarkTree.length - 1; }
    this.bookmarkTree.splice(after ? at + 1 : at, 0, source);
    await this.persistBookmarkTree();
    promptAction.showToast({ message: '已调整书签栏顺序', duration: 1200 });
  }

  /** 拖到「全部书签」：移出到根目录；已在根目录则移到最前 */
  private async bmBarDropToRoot(): Promise<void> {
    const sourceId: string = this.bmDragId;
    this.bmDragId = '';
    this.bmBarDropTargetId = '';
    this.bmCancelHoverExpand();
    this.bmBarInsertIndex = -1;
    if (sourceId.length === 0) { return; }
    if (this.bmFind(sourceId, this.bookmarkTree) !== undefined) {
      const source: BookmarkNode | undefined = this.bmTakeNode(sourceId, this.bookmarkTree);
      if (!source) { return; }
      this.bookmarkTree.unshift(source);
      await this.persistBookmarkTree();
      promptAction.showToast({ message: '已移到书签栏最前', duration: 1200 });
      return;
    }
    await this.bmMoveTo(sourceId, '__root__');
  }

  // ---------- 书签栏右键菜单动作 ----------
  private bmCtxOpenNode(node: BookmarkNode, newTab: boolean): void {
    this.bmCtxMenuVisible = false;
    if (node.kind === 'link') {
      if (newTab) {
        this.addTab(node.url, false);
        const nt: TabItem | undefined = this.activeTab();
        const fav: string = this.bookmarkFavicon(node);
        if (nt && fav.startsWith('file://')) { this.applyBookmarkFavicon(nt.id, fav); }
        if (nt) { this.setTabTitle(nt.id, node.name); }
      } else { this.navigateTo(node.url, this.bookmarkFavicon(node), node.name); }
    } else {
      this.bmOpenAll(node);
    }
  }

  private bmCtxEditNode(node: BookmarkNode): void {
    this.bmCtxMenuVisible = false;
    this.bmOpenEditor(node);
  }

  private async bmCtxDeleteNode(node: BookmarkNode): Promise<void> {
    this.bmCtxMenuVisible = false;
    await this.bmDeleteNode(node);
  }

  private bmCtxCopyNode(node: BookmarkNode): void {
    this.bmCtxMenuVisible = false;
    this.copyText(node.kind === 'link' ? node.url : node.name);
  }

  private bmCtxReplaceCurrent(node: BookmarkNode): void {
    this.bmCtxMenuVisible = false;
    if (node.kind !== 'link') { return; }
    this.navigateTo(node.url, this.bookmarkFavicon(node), node.name);
  }

  private bmCtxOpenManager(): void {
    this.bmCtxMenuVisible = false;
    this.openFeatureTab('bookmarks');
  }

  /** 右键「添加网页」：打开书签管理器的编辑器（当前目录新增） */
  private bmCtxAddPage(): void {
    this.bmCtxMenuVisible = false;
    this.bmOpenEditor(undefined);
    this.openFeatureTab('bookmarks');
  }

  /** 当前书签管理器所在文件夹 id（根为 __root__），供粘贴/拖拽落点使用 */
  private bmCurrentFolderId(): string {
    let list: BookmarkNode = {
      id: '__root__', name: '全部书签', kind: 'folder', url: '', children: this.bookmarkTree,
      collapsed: false
    };
    for (const idx of this.bmFolderPath) {
      if (idx < 0 || idx >= list.children.length) { break; }
      const next: BookmarkNode = list.children[idx];
      if (next.kind !== 'folder') { break; }
      list = next;
    }
    return list.id;
  }

  /** 文件夹双击展开；单击只记录，避免和右键/拖拽/子按钮冲突 */
  private bmHandleManagerRowClick(node: BookmarkNode, idx: number): void {
    if (this.bmSelectMode) {
      this.bmToggleSelected(node.id);
      return;
    }
    if (node.kind === 'link') {
      this.navigateTo(node.url, this.bookmarkFavicon(node), node.name);
      return;
    }
    const now: number = Date.now();
    if (this.bmFolderLastClickId === node.id && now - this.bmFolderLastClickTime < 400) {
      this.bmFolderPath = this.bmFolderPath.concat([idx]);
      this.bmFolderLastClickId = '';
      this.bmFolderLastClickTime = 0;
    } else {
      this.bmFolderLastClickId = node.id;
      this.bmFolderLastClickTime = now;
    }
  }

  private bmCtxCutNode(node: BookmarkNode): void {
    this.bmClipboardNodeId = node.id;
    this.bmClipboardIsCut = true;
  }

  private bmCtxCopyBookmarkNode(node: BookmarkNode): void {
    this.bmClipboardNodeId = node.id;
    this.bmClipboardIsCut = false;
  }

  private bmCloneBookmarkNode(node: BookmarkNode): BookmarkNode {
    this.bmClipboardSeq += 1;
    const children: BookmarkNode[] = [];
    for (const child of node.children) {
      children.push(this.bmCloneBookmarkNode(child));
    }
    return {
      id: 'cp_' + Date.now().toString() + '_' + this.bmClipboardSeq.toString(),
      name: node.name, kind: node.kind, url: node.url, favicon: node.favicon,
      collapsed: node.collapsed, children: children
    };
  }

  /** 粘贴到当前文件夹：剪切=移动，复制=生成新 id 的副本 */
  private async bmPasteBookmark(): Promise<void> {
    const id: string = this.bmClipboardNodeId;
    if (id.length === 0) { return; }
    const targetId: string = this.bmCurrentFolderId();
    const list: BookmarkNode[] | undefined = this.bmTargetList(targetId);
    if (!list) { return; }
    if (this.bmClipboardIsCut) {
      await this.bmMoveTo(id, targetId);
      this.bmSelectFolderById(targetId);
    } else {
      const source: BookmarkNode | undefined = this.bmFind(id, this.bookmarkTree);
      if (!source) { return; }
      list.push(this.bmCloneBookmarkNode(source));
      await this.persistBookmarkTree();
      promptAction.showToast({ message: '已粘贴到当前文件夹', duration: 1400 });
    }
  }

  /** 右键「在无痕窗口打开」；文件夹则逐个链接开到新无痕窗口 */
  private bmCtxOpenIncognito(node: BookmarkNode): void {
    if (node.kind === 'link') {
      this.startNewWindowWithUrl(node.url, true);
      return;
    }
    const urls: string[] = [];
    const collect = (list: BookmarkNode[]): void => {
      for (const n of list) {
        if (n.kind === 'link') { urls.push(n.url); } else { collect(n.children); }
      }
    };
    collect(node.children);
    for (const url of urls) { this.startNewWindowWithUrl(url, true); }
  }

  /** 右键「在新窗口打开」 */
  private bmCtxOpenNewWindow(node: BookmarkNode): void {
    if (node.kind === 'link') { this.startNewWindowWithUrl(node.url, false); }
  }

  /** 右键「在拆分视图中打开」：先找一个可承载的左窗格，再复用 openSplitWith 的配对逻辑 */
  private bmCtxOpenInSplit(node: BookmarkNode): void {
    if (node.kind !== 'link') { return; }
    let host: TabItem | undefined = this.tabs.find((t: TabItem) =>
      t.feature.length === 0 && !t.home && t.id !== this.activeTabId);
    if (!host) {
      host = this.tabs.find((t: TabItem) => t.feature.length === 0 && t.id !== this.activeTabId);
    }
    if (!host) {
      promptAction.showToast({ message: '请先打开一个网页再拆分', duration: 1400 });
      return;
    }
    this.activateTab(host.id);
    this.openSplitWith(node.url);
  }

  /** 管理器内 drop（v2.73）：按蓝色分割线位置精确排到目标行前/后，文件夹与链接同级排序 */
  private async bmDropBefore(targetId: string): Promise<void> {
    const sourceId: string = this.bmDragId;
    const after: boolean = this.bmMgrDropAfter;
    this.bmDragId = '';
    this.bmDropTargetId = '';
    this.bmClearRowDrop('mgr');
    if (sourceId.length === 0 || sourceId === targetId) { return; }
    const source: BookmarkNode | undefined = this.bmFind(sourceId, this.bookmarkTree);
    if (!source) { return; }
    const folderId: string = this.bmCurrentFolderId();
    if (source.kind === 'folder' && this.bmIsDescendant(source, folderId)) {
      promptAction.showToast({ message: '不能把文件夹移到它自己的子目录', duration: 1800 });
      return;
    }
    const taken: BookmarkNode | undefined = this.bmTakeNode(sourceId, this.bookmarkTree);
    if (!taken) { return; }
    const list: BookmarkNode[] = this.currentBookmarkList();
    let at: number = list.findIndex((n: BookmarkNode) => n.id === targetId);
    if (at < 0) { at = list.length - 1; }
    list.splice(after ? at + 1 : at, 0, taken);
    await this.persistBookmarkTree();
    promptAction.showToast({ message: '已调整顺序', duration: 1200 });
  }

  /**
   * popup 内 drop（v2.73）：
   * - 所有节点统一按蓝色分割线位置做精确同级排序（前/后由 bmPopupDropAfter 决定），
   *   不再把「拖到文件夹」隐式当成移入文件夹（避免拖 A 却把书签移走）。移入走右键「移动」。
   * - 目标行可能是深层节点，用 bmParentListOf 找到它真实的父数组再插入，
   *   不再一律 folder.children（旧实现深层节点 findIndex=-1 → push 到末尾，位置全错）。
   */
  private async bmPopupDropOn(folder: BookmarkNode, row: BookmarkBarRow): Promise<void> {
    const sourceId: string = this.bmDragId;
    const after: boolean = this.bmPopupDropAfter;
    this.bmDragId = '';
    this.bmClearRowDrop('popup');
    this.bmCancelHoverExpand();
    if (sourceId.length === 0 || sourceId === row.node.id) { return; }
    const source: BookmarkNode | undefined = this.bmTakeNode(sourceId, this.bookmarkTree);
    if (!source) { return; }
    // 摘除后再定位目标父数组与下标，天然消掉源在目标之前时的那一位偏移
    const list: BookmarkNode[] | undefined = this.bmParentListOf(row.node.id, folder.children);
    if (!list) { return; }
    let at: number = list.findIndex((n: BookmarkNode) => n.id === row.node.id);
    if (at < 0) { at = list.length - 1; }
    list.splice(after ? at + 1 : at, 0, source);
    await this.persistBookmarkTree();
    promptAction.showToast({ message: '已调整顺序', duration: 1200 });
  }

  /** 拖拽释放：目标是文件夹则移入，目标是链接则排到它前面 */
  private async bmDropOn(target: BookmarkNode): Promise<void> {
    const sourceId: string = this.bmDragId;
    this.bmDragId = '';
    this.bmDropTargetId = '';
    if (sourceId.length === 0 || sourceId === target.id) { return; }
    if (target.kind === 'folder') {
      await this.bmMoveTo(sourceId, target.id);
      return;
    }
    // 排到目标链接前面：在当前目录内调整顺序
    const source: BookmarkNode | undefined = this.bmTakeNode(sourceId, this.bookmarkTree);
    if (!source) { return; }
    const list: BookmarkNode[] = this.currentBookmarkList();
    const insertAt: number = list.findIndex((n: BookmarkNode) => n.id === target.id);
    if (insertAt < 0) {
      list.push(source);
    } else {
      list.splice(insertAt, 0, source);
    }
    await this.persistBookmarkTree();
    promptAction.showToast({ message: '已调整顺序', duration: 1200 });
  }

  /** 打开文件夹内全部链接（每个链接开一个新标签） */
  private bmOpenAll(node: BookmarkNode): void {
    const urls: string[] = [];
    const collect = (list: BookmarkNode[]): void => {
      for (const n of list) {
        if (n.kind === 'link') { urls.push(n.url); }
        else { collect(n.children); }
      }
    };
    collect(node.children);
    if (urls.length === 0) {
      promptAction.showToast({ message: '该文件夹内没有书签', duration: 1500 });
      return;
    }
    // 一次打开超过阈值的书签时先确认，避免误点造成大量标签与卡顿。
    if (this.settings.largeBookmarkWarn && urls.length > this.settings.largeBookmarkThreshold) {
      promptAction.showDialog({
        title: '打开大量书签',
        message: '该文件夹包含 ' + urls.length + ' 个书签，超过设定的 ' +
          this.settings.largeBookmarkThreshold + ' 个。是否全部打开？',
        buttons: [
          { text: '全部打开', color: '#2964D6' },
          { text: '取消', color: '#8A8A8E' }
        ]
      }, (err: BusinessError, data: promptAction.ShowDialogSuccessResponse) => {
        if (err || data.index !== 0) { return; }
        this.openUrlsInSequence(urls);
      });
      return;
    }
    // 不再一次性建出所有 Web：逐个加载，避免整排白屏。
    this.openUrlsInSequence(urls);
  }

  private async removeCredential(cred: Credential): Promise<void> {
    await this.vault.remove(cred);
    await this.refreshCredentials();
    promptAction.showToast({ message: '已删除该密码', duration: 1200 });
  }

  /** 打开某条密码的编辑表单：字段用改前的快照填充，原记录整体保留用于定位 */
  private beginEditCredential(cred: Credential): void {
    this.editingPwdOriginal = {
      origin: cred.origin, url: cred.url ?? cred.origin,
      username: cred.username, password: cred.password
    };
    this.editOrigin = cred.origin;
    this.editUrl = cred.url ?? cred.origin;
    this.editUsername = cred.username;
    this.editPassword = cred.password;
    this.editShowPwd = false;
    this.revealedPwdKey = '';
    this.editingPwd = true;
  }

  /** 保存编辑：用旧记录快照定位，写入修改后的新值，实时刷新列表 */
  private async saveEditedCredential(): Promise<void> {
    const origin: string = this.editOrigin.trim();
    const url: string = this.editUrl.trim();
    const username: string = this.editUsername.trim();
    if (origin.length === 0 || username.length === 0 || this.editPassword.length === 0) {
      promptAction.showToast({ message: '站点、网址和账号密码都不能为空', duration: 1800 });
      return;
    }
    if (!this.editingPwdOriginal) { return; }
    const next: Credential = { origin: origin, username: username, password: this.editPassword, url: url };
    const ok: boolean = await this.vault.update(this.editingPwdOriginal, next);
    this.editingPwd = false;
    if (ok) {
      await this.refreshCredentials();
      promptAction.showToast({ message: '密码已更新', duration: 1500 });
    } else {
      promptAction.showToast({ message: '保存失败：本地存储不可用', duration: 2000 });
    }
  }

  /** 把保存回调注册为 window.khPwdBridge，供网页内的「保存密码」按钮调用 */
  private attachPasswordBridge(controller: webview.WebviewController): void {
    try {
      controller.registerJavaScriptProxy(this.saveProxy, 'khPwdBridge',
        ['save', 'formSubmit', 'formsFor']);
    } catch (err) {
      console.error(`[password] registerJavaScriptProxy failed: ${JSON.stringify(err)}`);
    }
    try {
      controller.registerJavaScriptProxy(this.scriptBridge, 'khGMBridge',
        ScriptBridge.proxyMethods(), ScriptBridge.asyncMethods());
    } catch (err) {
      console.error(`[scripts] registerJavaScriptProxy failed: ${JSON.stringify(err)}`);
    }
    try {
      controller.registerJavaScriptProxy(this.webKeyProxy, 'khKeyBridge', ['handle']);
    } catch (err) {
      console.error(`[key] registerJavaScriptProxy failed: ${JSON.stringify(err)}`);
    }
    // 网页 fullscreenchange 兜底：内核全屏回调在部分 x86 构建上不到达。
    try {
      controller.registerJavaScriptProxy(this.webFullscreenProxy, 'khFullscreenBridge', ['notify']);
    } catch (err) {
      console.error(`[fullscreen] registerJavaScriptProxy failed: ${JSON.stringify(err)}`);
    }
  }

  /**
   * 在密码输入框旁插入「保存密码」按钮。
   * 只在当前页面首次执行，用 dataset 标记避免重复插入；
   * 点击后把账号/密码/站点回调给 ArkTS 弹确认框。
   */
  private buildPasswordWatcherJs(): string {
    return '(function(){' +
      'function vis(e){var r=e.getBoundingClientRect();return r.width>0&&r.height>0;}' +
      'function userFor(p){var f=p.closest("form")||document;' +
      'var xs=[].slice.call(f.querySelectorAll("input"));' +
      'var u=xs.filter(function(e){var t=(e.type||"text").toLowerCase();' +
      'return (t==="text"||t==="email"||t==="tel")&&vis(e);})[0];' +
      'return u?u.value:"";}' +
      'var ps=[].slice.call(document.querySelectorAll("input[type=password]"));' +
      'for(var i=0;i<ps.length;i++){var p=ps[i];if(!vis(p)||p.getAttribute("data-kh-watched"))continue;' +
      'p.setAttribute("data-kh-watched","1");' +
      'var b=document.createElement("button");b.type="button";b.textContent="保存密码";' +
      'b.setAttribute("data-kh-save","1");' +
      'b.style.cssText="font-size:12px;padding:2px 8px;margin-left:6px;border:1px solid #2964D6;' +
      'border-radius:4px;color:#2964D6;background:#fff;cursor:pointer;";' +
      'b.onclick=function(){var u=userFor(p);var pwd=p.value;' +
      'if(!u||!pwd){alert("请先填写账号和密码");return;}' +
      'try{window.khPwdBridge.save(u,pwd,location.origin);}catch(e){}' +
      '};p.parentNode&&p.parentNode.insertBefore(b,p.nextSibling);}' +
      // 结尾必须有分号：下一段注入也是以 '(' 开头的 IIFE，缺少分号会被拼成一次函数调用。
      'return ps.length;})();';
  }

  /** 用户点网页里的保存按钮后弹出确认，确认才落库——不存在偷偷保存 */
  /** Chrome 式强密码生成器：系统安全随机数 + 四类字符各至少一个，16 位 */
  private async generateStrongPassword(): Promise<string> {
    const chars: string = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789!@#$%^&*_-';
    const groups: string[] = ['ABCDEFGHJKLMNPQRSTUVWXYZ', 'abcdefghijkmnopqrstuvwxyz',
      '23456789', '!@#$%^&*_-'];
    let bytes: Uint8Array = new Uint8Array(16);
    try {
      const blob: cryptoFramework.DataBlob =
        await cryptoFramework.createRandom().generateRandom(16);
      bytes = blob.data;
    } catch (err) {
      return '';
    }
    let out: string = '';
    for (let i: number = 0; i < groups.length; i++) {
      out += groups[i].charAt(bytes[i] % groups[i].length);
    }
    for (let i: number = groups.length; i < 16; i++) {
      out += chars.charAt(bytes[i] % chars.length);
    }
    const arr: string[] = out.split('');
    for (let i: number = arr.length - 1; i > 0; i--) {
      const j: number = bytes[i] % (i + 1);
      const t: string = arr[i]; arr[i] = arr[j]; arr[j] = t;
    }
    return arr.join('');
  }

  private clearFormSuggestions(): void {
    promptAction.showDialog({
      title: '清除已记住的表单内容',
      message: '清除后，暗号、2FA、邀请码等非密码文本字段的记忆记录将被删除，点击输入框时不再显示可选项。',
      buttons: [
        { text: '清除', color: '#D32F2F' },
        { text: '取消', color: '#8A8A8E' }
      ]
    }, (err: BusinessError, data: promptAction.ShowDialogSuccessResponse) => {
      if (err || data.index !== 0) { return; }
      this.formSuggestions = [];
      this.store.clearFormSuggestions().catch(() => {});
      promptAction.showToast({ message: '表单记忆已清除', duration: 1500 });
    });
  }

  /** Edge 式非密码表单记忆：表单提交后保存文本字段，下次点击输入框时提供选择（不自动填充） */
  private recordFormSuggestions(origin: string, fieldsJson: string): void {
    if (this.settings.incognito || origin.length === 0) { return; }
    let items: FormSuggestion[] = [];
    try {
      items = JSON.parse(fieldsJson) as FormSuggestion[];
    } catch (e) {
      return;
    }
    if (!Array.isArray(items)) { return; }
    let changed: boolean = false;
    for (const it of items) {
      if (!it || typeof it.field !== 'string' || typeof it.value !== 'string') { continue; }
      const field: string = it.field.trim();
      const value: string = it.value.trim();
      if (field.length === 0 || value.length === 0 || value.length > 200) { continue; }
      const dup: number = this.formSuggestions.findIndex((f: FormSuggestion) =>
        f.origin === origin && f.field === field && f.value === value);
      if (dup >= 0) { continue; }
      // 同一字段最多记住最近 8 个不同值，防止无限膨胀
      const same: FormSuggestion[] = this.formSuggestions.filter((f: FormSuggestion) =>
        f.origin === origin && f.field === field);
      if (same.length >= 8) {
        const idx: number = this.formSuggestions.indexOf(same[0]);
        if (idx >= 0) { this.formSuggestions.splice(idx, 1); }
      }
      this.formSuggestions.push({ origin: origin, field: field, value: value });
      changed = true;
    }
    if (changed) {
      this.store.saveFormSuggestions(this.formSuggestions).catch(() => {});
      promptAction.showToast({ message: '已记住表单内容，下次点击输入框可选择填入', duration: 2000 });
    }
  }

  /** 保存/更新密码确认：区分新增与更新，并支持「不再提醒」该站点 */
  private offerSavePassword(username: string, password: string, origin: string): void {
    if (username.length === 0 || password.length === 0 || origin.length === 0) { return; }
    if (this.neverSavePasswordOrigins.has(origin)) { return; }
    const existing: boolean = this.credentials.some((c: Credential) =>
      c.origin === origin && c.username === username);
    promptAction.showDialog({
      title: existing ? '更新密码' : '保存密码',
      message: '站点：' + origin + '\n账号：' + username + '\n\n' +
        (existing ? '已保存该账号的旧密码，是否更新？' : '保存后下次打开该站点会自动填充。'),
      buttons: [
        { text: existing ? '更新' : '保存', color: '#2964D6' },
        { text: '暂不保存', color: '#8A8A8E' },
        { text: '不再提醒', color: '#8A8A8E' }
      ]
    }, (err: BusinessError, data: promptAction.ShowDialogSuccessResponse) => {
      if (err) { return; }
      if (data.index === 2) {
        this.neverSavePasswordOrigins.add(origin);
        this.store.saveNeverSavePasswordOrigins(Array.from(this.neverSavePasswordOrigins)).catch(() => {});
        return;
      }
      if (data.index !== 0) { return; }
      this.vault.save({ origin: origin, username: username, password: password }).then(() => {
        this.refreshCredentials();
        promptAction.showToast({ message: existing ? '密码已更新' : '密码已保存，下次访问将自动填充', duration: 2000 });
      }).catch(() => {
        promptAction.showToast({ message: '保存失败', duration: 1500 });
      });
    });
  }

  /** 站点设置目标 URL：功能页激活时回退到最近访问的网页 */
  private currentSiteUrl(): string {
    const cur: string = this.currentAddressUrl();
    return cur.length > 0 ? cur : this.lastWebUrl;
  }

  /** 当前网页所属站点来源（用于站点设置页展示） */
  private currentSiteOriginLabel(): string {
    const o: string = urlOrigin(this.currentSiteUrl());
    return o.length > 0 ? o : '请先打开一个网页以设置该站点';
  }

  /** 站点内容设置的存储键：origin|key */
  private siteContentKey(url: string, key: string): string {
    const origin: string = urlOrigin(url);
    return origin.length > 0 ? origin + '|' + key : '';
  }

  /**
   * 把 ArkWeb 权限回调给出的 origin 归一化为与站点设置一致的键：
   * 兼容 'https://host/'、'host:443'、'host' 等形态；与 urlOrigin(url) 严格同构。
   */
  private normalizePermissionOrigin(raw: string, fallbackUrl: string): string {
    let s: string = (raw ?? '').trim().replace(/\/+$/, '');
    if (s.length === 0) { return urlOrigin(fallbackUrl); }
    if (s.indexOf('://') < 0) {
      s = (fallbackUrl.startsWith('http://') ? 'http://' : 'https://') + s;
    }
    return urlOrigin(s);
  }

  /**
   * 按 Chromium ContentSetting 三档读取站点策略：allow / ask / block。
   * 未单独设置时使用 SITE_CONTENT_DEFS 中的 Chrome 默认档位（自动下载默认 ask，不默认允许）。
   */
  private siteContentState(url: string, key: string, def?: string): string {
    const d: SiteContentDef | undefined = siteContentDef(key);
    const fallback: string = def !== undefined ? def : (d ? d.def : 'ask');
    const k: string = this.siteContentKey(url, key);
    return k.length > 0 ? (this.siteContentSettings.get(k) ?? fallback) : fallback;
  }

  /** 布尔兼容视图：仅 allow 视为允许，ask/block 都不允许 */
  private siteAllows(url: string, key: string, def: boolean = true): boolean {
    return this.siteContentState(url, key, def ? 'allow' : 'block') === 'allow';
  }

  /** 写入三档站点策略并立即刷新当前标签，使 JS/图片等实时生效 */
  private setSiteContentState(url: string, key: string, state: string): void {
    const k: string = this.siteContentKey(url, key);
    if (k.length === 0) { return; }
    this.siteContentSettings.set(k, state);
    this.persistSitePermissions();
    this.refresh();
  }

  /** 兼容旧两档调用 */
  private setSiteAllow(url: string, key: string, value: boolean): void {
    this.setSiteContentState(url, key, value ? 'allow' : 'block');
  }

  /** 汇总已有个别站点设置/权限的域名，供站点设置页列出 */
  private siteSettingOrigins(): string[] {
    const out: Set<string> = new Set<string>();
    this.sitePermissions.forEach((_v: boolean, k: string) => {
      const bar: number = k.indexOf('|');
      if (bar > 0) { out.add(k.substring(0, bar)); }
    });
    this.siteContentSettings.forEach((_v: string, k: string) => {
      const bar: number = k.indexOf('|');
      if (bar > 0) { out.add(k.substring(0, bar)); }
    });
    return Array.from(out).sort();
  }

  /** 下拉选项文案：默认值标注「(默认)」，对齐 Chrome siteDetails 下拉框 */
  private siteContentOptions(key: string, three: boolean, def: string): SelectOption[] {
    const out: SelectOption[] = [];
    out.push({ value: '允许' + (def === 'allow' ? '（默认）' : '') });
    if (three) { out.push({ value: '询问' + (def === 'ask' ? '（默认）' : '') }); }
    out.push({ value: '屏蔽' + (def === 'block' ? '（默认）' : '') });
    return out;
  }

  private siteContentSelectedIndex(state: string, three: boolean): number {
    if (state === 'allow') { return 0; }
    if (state === 'ask' && three) { return 1; }
    return three ? 2 : 1;
  }

  /** Select 显示文本：x86 ArkUI 必须显式 .value()，仅 .selected() 不会绘制文字 */
  private siteContentLabel(state: string, three: boolean, def: string): string {
    if (state === 'allow') { return '允许' + (def === 'allow' ? '（默认）' : ''); }
    if (state === 'ask' && three) { return '询问' + (def === 'ask' ? '（默认）' : ''); }
    return '屏蔽' + (def === 'block' ? '（默认）' : '');
  }

  private stateFromSiteContentIndex(index: number, three: boolean): string {
    if (index === 0) { return 'allow'; }
    if (index === 1 && three) { return 'ask'; }
    return 'block';
  }

  private permissionLabel(resource: string): string {
    if (resource.indexOf('VIDEO_CAPTURE') >= 0) { return '摄像头'; }
    if (resource.indexOf('AUDIO_CAPTURE') >= 0) { return '麦克风'; }
    if (resource.indexOf('MIDI') >= 0) { return 'MIDI 设备'; }
    if (resource.indexOf('SENSOR') >= 0) { return '传感器'; }
    return '设备功能';
  }

  private permissionKeyForResource(resource: string): string {
    if (resource.indexOf('VIDEO_CAPTURE') >= 0) { return 'camera'; }
    if (resource.indexOf('AUDIO_CAPTURE') >= 0) { return 'microphone'; }
    if (resource.indexOf('MIDI') >= 0) { return 'midi'; }
    if (resource.indexOf('SENSOR') >= 0) { return 'sensors'; }
    return 'device';
  }

  /**
   * 站点权限请求（摄像头/麦克风/MIDI/传感器）：三档 允许 / 拒绝 / 每次询问。
   * 对齐 Chromium ContentSetting 的 ALLOW / BLOCK / ASK，ASK 不落盘、下次仍询问。
   */
  private handlePermissionRequest(event: OnPermissionRequestEvent): void {
    const request: PermissionRequest = event.request;
    const rawOrigin: string = request.getOrigin();
    const origin: string = this.normalizePermissionOrigin(rawOrigin, this.currentSiteUrl());
    const resources: string[] = request.getAccessibleResource();
    if (resources.length === 0) { request.deny(); return; }
    if (origin.length === 0) { request.deny(); return; }
    const permKeys: string[] = resources.map((r: string) =>
      this.permissionKeyForResource(r));
    let allAllowed: boolean = true;
    let allBlocked: boolean = true;
    for (const pk of permKeys) {
      const st: string = this.siteContentState(origin, pk, 'ask');
      if (st !== 'allow') { allAllowed = false; }
      if (st !== 'block') { allBlocked = false; }
    }
    if (allAllowed) { request.grant(resources); return; }
    if (allBlocked) { request.deny(); return; }

    const names: string = resources.map((r: string) => this.permissionLabel(r)).join('、');
    promptAction.showDialog({
      title: '站点权限请求',
      message: origin + '\n\n请求使用：' + names + '\n\n选择「每次询问」本次拒绝且不记住决定。',
      buttons: [
        { text: '允许', color: '#2964D6' },
        { text: '拒绝', color: '#D32F2F' },
        { text: '每次询问', color: '#8A8A8E' }
      ]
    }, (err: BusinessError, data: promptAction.ShowDialogSuccessResponse) => {
      if (err) { request.deny(); return; }
      if (data.index === 2) { request.deny(); return; } // ASK：不写盘
      const state: string = data.index === 0 ? 'allow' : 'block';
      for (const pk of permKeys) { this.siteContentSettings.set(origin + '|' + pk, state); }
      this.persistSitePermissions();
      hilog.info(0x2B00, 'Index', 'permission decision raw=%{public}s key=%{public}s state=%{public}s',
        rawOrigin, origin + '|' + permKeys.join(','), state);
      if (state === 'allow') { request.grant(resources); } else { request.deny(); }
    });
  }

  /** 定位权限三档：对齐 Chromium GEOLOCATION 的 ALLOW / BLOCK / ASK */
  private handleGeolocationShow(event: OnGeolocationShowEvent): void {
    const rawOrigin: string = event.origin;
    const origin: string = this.normalizePermissionOrigin(rawOrigin, this.currentSiteUrl());
    const geo: JsGeolocation = event.geolocation;
    if (origin.length === 0) { geo.invoke(rawOrigin, false, false); return; }
    const state: string = this.siteContentState(origin, 'geolocation', 'ask');
    if (state === 'allow') { geo.invoke(origin, true, true); return; }
    if (state === 'block') { geo.invoke(origin, false, true); return; }
    promptAction.showDialog({
      title: '位置信息权限请求',
      message: origin + '\n\n请求获取设备位置信息。',
      buttons: [
        { text: '允许', color: '#2964D6' },
        { text: '拒绝', color: '#D32F2F' },
        { text: '每次询问', color: '#8A8A8E' }
      ]
    }, (err: BusinessError, data: promptAction.ShowDialogSuccessResponse) => {
      if (err || data.index === 2) { geo.invoke(origin, false, false); return; }
      const allow: boolean = data.index === 0;
      this.siteContentSettings.set(origin + '|geolocation', allow ? 'allow' : 'block');
      this.persistSitePermissions();
      hilog.info(0x2B00, 'Index', 'geolocation decision raw=%{public}s key=%{public}s allow=%{public}s',
        rawOrigin, origin + '|geolocation', String(allow));
      geo.invoke(origin, allow, true);
    });
  }

  /** 持久化站点权限选择；无痕窗口只记住本次会话，不写盘。 */
  private persistSitePermissions(): void {
    this.sitePermissionCount = this.sitePermissions.size + this.siteContentSettings.size;
    if (this.settings.incognito) { return; }
    this.store.saveSitePermissions(this.sitePermissions);
    this.store.saveSiteContentSettings(this.siteContentSettings);
  }

  private clearSitePermissions(): void {
    promptAction.showDialog({
      title: '清除站点权限记录',
      message: '清除后，网站再次申请位置、摄像头、麦克风等权限时会恢复默认并重新询问。',
      buttons: [
        { text: '清除', color: '#D32F2F' },
        { text: '取消', color: '#8A8A8E' }
      ]
    }, (err: BusinessError, data: promptAction.ShowDialogSuccessResponse) => {
      if (err || data.index !== 0) { return; }
      this.sitePermissions.clear();
      this.siteContentSettings.clear();
      this.sitePermissionCount = 0;
      if (!this.settings.incognito) {
        this.store.clearSitePermissions();
        this.store.clearSiteContentSettings();
      }
      promptAction.showToast({ message: '站点权限记录已清除', duration: 1500 });
    });
  }

  /** 从系统密码保险箱请求自动填充（API 23 官方能力，依赖设备密码保险箱服务） */
  private requestSystemAutoFill(): void {
    const r: WebContextMenuResult | undefined = this.ctxResult;
    if (r) {
      try { r.requestPasswordAutoFill(); } catch (err) { /* 设备不支持时忽略 */ }
      this.closeCtxMenu();
      return;
    }
    // 非右键场景：通过 hint 提示用户点击输入框后使用右键菜单的填充项
    promptAction.showToast({ message: '请点击密码输入框后，右键选择“自动填充密码”', duration: 2500 });
  }

  /**
   * 构建注入脚本：把用户名/密码填进可见的登录框。
   * 触发 input + change + blur 事件，兼容 React/Vue 等受控表单。
   */
  /**
   * v2.40.1：分步登录填充核心。账号框、密码框各自独立判定——谁出现填谁，
   * 不再要求「必须同时存在密码框」。这样 login.live.com 第一步只显示账号框时能填账号，
   * 第二步动态插入密码框后能单独填密码。
   * 幂等：每个填过的元素打 data-kh-filled 标记，MutationObserver 反复触发不会覆盖用户输入。
   * 返回位掩码 1=账号 2=密码，兼容手动填充的 toast 判断。
   */
  private buildFillJs(creds: Credential[], forceInitial: boolean = false): string {
    // v2.41.1：支持同站点多套凭据。注入所有 {u,p}，网页内渲染账号选择浮层，
    // 用户点选某套后用该套账号+密码强制重填（清除 data-kh-filled 标记）。
    // 单套保持原自动填充行为；多套默认填第一套并弹出选择器供切换。
    const pairs: CredentialPair[] = creds.map((c: Credential): CredentialPair => {
      return { u: c.username, p: c.password };
    });
    const credsLiteral: string = JSON.stringify(pairs);
    return '(function(){' +
      'var CREDS=' + credsLiteral + ';' +
      'window.__khCreds=CREDS;' +
      'if(typeof window.__khSelected!=="number")window.__khSelected=0;' +
      'function setVal(el,v,force){if(!el)return false;' +
      'if(!force&&el.getAttribute("data-kh-filled"))return false;' +
      'var proto=Object.getPrototypeOf(el);' +
      'var desc=Object.getOwnPropertyDescriptor(proto,"value");' +
      'if(desc&&desc.set){desc.set.call(el,v);}else{el.value=v;}' +
      'el.setAttribute("data-kh-filled","1");' +
      'el.dispatchEvent(new Event("input",{bubbles:true}));' +
      'el.dispatchEvent(new Event("change",{bubbles:true}));' +
      'el.dispatchEvent(new Event("blur",{bubbles:true}));return true;}' +
      'function visible(el){var r=el.getBoundingClientRect();return r.width>0&&r.height>0;}' +
      // 严格账号框语义：只有明确标注为账号/邮箱/登录的文本框才算，绝不碰搜索框。
      // loginfmt 是微软登录第一步账号框的 name，必须命中。
      'function isAccount(el){var t=(el.type||"text").toLowerCase();' +
      'if(t!=="text"&&t!=="email"&&t!=="tel")return false;' +
      'var ac=(el.autocomplete||"").toLowerCase();' +
      'if(ac==="username"||ac==="email")return true;' +
      'var s=((el.name||"")+" "+(el.id||"")+" "+(el.placeholder||"")).toLowerCase();' +
      'return /user(name)?|login|loginfmt|account|e-?mail|phone|passport|账号|用户名|邮箱|手机/.test(s);}' +
      'function fields(){var ins=[].slice.call(document.querySelectorAll("input"));' +
      'var p=ins.filter(function(e){return (e.type||"").toLowerCase()==="password"&&visible(e);})[0];' +
      'var u=ins.filter(function(e){return isAccount(e)&&visible(e);})[0];' +
      'return {u:u,p:p};}' +
      'function fill(idx,force){var c=CREDS[idx];if(!c)return 0;' +
      'var f=fields(),n=0;' +
      'if(f.u&&(!f.u.value||force)){if(setVal(f.u,c.u,force))n|=1;}' +
      'if(f.p&&(!f.p.value||force)){if(setVal(f.p,c.p,force))n|=2;}' +
      'return n;}' +
      // v2.47：账号选择器改为「点击账号/密码框才弹出」，不再常驻遮挡网页。
      // 浮层只创建一次、默认 display:none；点击输入框锚定到该框，点页面其它处关闭。
      'var credsKey=JSON.stringify(CREDS.map(function(c){return c.u;}));' +
      'function closePicker(){window.__khPickerOpen=0;' +
      'var b=window.__khPickerBox;if(b)b.style.display="none";}' +
      'function ensurePicker(){' +
      'if(CREDS.length<2)return;' +
      'if(window.__khPickerBox&&window.__khPickerKey===credsKey)return;' +
      'if(window.__khPickerBox){try{document.body.removeChild(window.__khPickerBox);}catch(e){}window.__khPickerBox=null;}' +
      'var box=document.createElement("div");' +
      'box.style.cssText="position:absolute;display:none;z-index:2147483647;background:#fff;border:1px solid #dadce0;' +
      'border-radius:6px;box-shadow:0 2px 12px rgba(0,0,0,.25);min-width:200px;max-height:260px;' +
      'overflow:auto;font-family:Arial,sans-serif;";' +
      'var title=document.createElement("div");' +
      'title.textContent="选择要填充的账号";' +
      'title.style.cssText="padding:6px 12px;font-size:11px;color:#5f6368;border-bottom:1px solid #e8eaed;background:#f8f9fa;";' +
      'box.appendChild(title);' +
      'for(var i=0;i<CREDS.length;i++){' +
      '(function(idx){var row=document.createElement("div");' +
      'row.textContent=CREDS[idx].u;' +
      'row.style.cssText="padding:9px 12px;font-size:13px;color:#202124;background:#fff;cursor:pointer;border-bottom:1px solid #f1f3f4;";' +
      'row.onmouseover=function(){row.style.background="#e8f0fe";};' +
      'row.onmouseout=function(){row.style.background="#fff";};' +
      'row.onclick=function(){window.__khSelected=idx;fill(idx,true);closePicker();};' +
      'box.appendChild(row);})(i);}' +
      'document.body.appendChild(box);' +
      'window.__khPickerBox=box;window.__khPickerKey=credsKey;}' +
      'function openPicker(anchor){' +
      'if(CREDS.length<2)return;ensurePicker();' +
      'var box=window.__khPickerBox;if(!box)return;' +
      'if(!anchor){var f=fields();anchor=f.u||f.p;}' +
      'if(!anchor)return;' +
      'var r=anchor.getBoundingClientRect();' +
      'box.style.left=(window.scrollX+r.left)+"px";box.style.top=(window.scrollY+r.bottom+2)+"px";' +
      'box.style.display="block";window.__khPickerOpen=1;}' +
      'function bindFieldClicks(){' +
      'var ins=[].slice.call(document.querySelectorAll("input"));' +
      'for(var i=0;i<ins.length;i++){(function(el){' +
      'if(el.getAttribute("data-kh-picker-bound"))return;' +
      'if(!isAccount(el)&&String(el.type||"").toLowerCase()!=="password")return;' +
      'el.setAttribute("data-kh-picker-bound","1");' +
      'el.addEventListener("click",function(){openPicker(el);});' +
      '})(ins[i]);}}' +
      'if(!window.__khPickerDocBound){window.__khPickerDocBound=1;' +
      'document.addEventListener("click",function(e){' +
      'if(!window.__khPickerOpen)return;' +
      'var b=window.__khPickerBox;if(!b||b.contains(e.target))return;' +
      'var t=e.target;if(t&&t.getAttribute&&t.getAttribute("data-kh-picker-bound"))return;' +
      'closePicker();},true);}' +
      // 暴露给 MutationObserver：只补绑新输入框的点击，不再强制显示浮层。
      'window.__khFillOnce=function(){return fill(window.__khSelected,false);};' +
      'window.__khPickerTry=function(){bindFieldClicks();' +
      'if(window.__khPickerOpen){var f=fields();openPicker(f.u||f.p);}};' +
      'window.__khPickerTry();' +
      'return fill(window.__khSelected,' + (forceInitial ? 'true' : 'false') + ');' +
      '})();';
  }

  /**
   * 页面表单脚本：保存按钮监视 + 可选自动填充，合并为一次跨进程注入。
   * v2.40.1：关键修复——从「固定 4 次 setTimeout（最多 6 秒）」改为页面内常驻 MutationObserver。
   * login.live.com 的密码框在用户点「下一步」后才动态插入，远超 6 秒窗口，
   * 旧方案那时已停止重试，密码框再出现也没人填。MutationObserver 监听 DOM 插入/属性变化，
   * 每当账号框或密码框出现就调用幂等的 fillOnce，覆盖分步登录的完整生命周期。
   */
  private buildPageFormScript(creds: Credential[]): string {
    let body: string = this.buildPasswordWatcherJs();
    if (creds.length > 0) { body += this.buildFillJs(creds); }
    // 各段以 IIFE 结尾，必须显式分号分隔（历史坑：缺分号整段作废）。
    let script: string = '(function(){var khFormTry=function(){' + body +
      '};khFormTry();setTimeout(khFormTry,400);setTimeout(khFormTry,1400);' +
      'setTimeout(khFormTry,3000);})();';
    if (creds.length > 0) {
      // 常驻 observer：同一页面只注册一个，避免 onPageEnd 重复注入产生多个实例。
      script += '(function(){' +
        'if(window.__khFillObserver)return;' +
        'window.__khFillObserver=1;' +
        'function tick(){try{if(window.__khFillOnce)window.__khFillOnce();' +
        'if(window.__khPickerTry)window.__khPickerTry();}catch(e){}}' +
        'try{' +
        'var ob=new MutationObserver(function(){tick();});' +
        'ob.observe(document.documentElement||document.body,' +
        '{childList:true,subtree:true,attributes:true,attributeFilter:["style","class","type"]});' +
        '}catch(e){}' +
        'setTimeout(tick,500);setTimeout(tick,2000);' +
        '})();';
    }
    return script;
  }

  /** 页面结束后只注入一次；SPA 延迟渲染由页面内重试覆盖。
   *  v2.40：tabId 用于分步登录的凭据链——账号页填过之后，同标签跳到登录域名时继续用它。 */
  private async preparePageForms(url: string, controller: webview.WebviewController,
    tabId: number = -1): Promise<void> {
    let creds: Credential[] = [];
    if (this.autoFillEnabled) {
      const origin: string = urlOrigin(url);
      if (origin.length > 0) {
        try {
          creds = await this.vault.queryByOrigin(origin);
          // 分步登录：当前是登录/SSO 域名且本域名查不到时，用同一标签导航链上一条用到的凭据。
          // cn.bing.com 账号页 → login.live.com 密码页，域名不同但属于同一次登录。
          if (creds.length === 0 && tabId >= 0 && this.isLoginUrl(url)) {
            const prev: string | undefined = this.tabFillOrigin.get(tabId);
            if (prev && prev.length > 0 && prev !== origin) {
              creds = await this.vault.queryByOrigin(prev);
            }
          }
          if (creds.length > 0 && tabId >= 0) {
            this.tabFillOrigin.set(tabId, creds[0].origin);
          }
        } catch (e) { /* 静默失败 */ }
      }
    }
    try { await controller.runJavaScript(this.buildPageFormScript(creds)); } catch (e) { /* ignore */ }
  }

  /** 是否登录/SSO 类页面：这类页面才启用跨域名凭据链，避免把密码填到无关站点 */
  private isLoginUrl(url: string): boolean {
    return /(^|\/\/)(login|passport|signin|sign-in|sso|auth|oauth|account|accounts|security)\./i.test(url) ||
      /[?&#/](login|signin|sso|auth|oauth|passport)(=|\/|$|\?)/i.test(url) ||
      /live\.com|microsoftonline\.com|microsoft\.com/i.test(url);
  }

  /** 手动触发填充（菜单/密码面板点击） */
  private async autoFillFromVault(): Promise<void> {
    const tab: TabItem | undefined = this.activeTab();
    if (!tab || tab.home) {
      promptAction.showToast({ message: '请先打开登录页面', duration: 1500 });
      return;
    }
    const origin: string = urlOrigin(tab.url);
    if (origin.length === 0) {
      promptAction.showToast({ message: '无法识别当前站点', duration: 1500 });
      return;
    }
    const creds: Credential[] = await this.vault.queryByOrigin(origin);
    if (creds.length === 0) {
      promptAction.showToast({ message: '本应用密码本中没有此站点的密码', duration: 2000 });
      return;
    }
    const c: webview.WebviewController | undefined = tab.controller;
    // v2.41.1：多套凭据时在账号框旁显示选择列表，用户点选切换；手动触发强制重填。
    c.runJavaScript(this.buildFillJs(creds, creds.length === 1))
      .then((res: string) => {
        const msg: string = creds.length > 1
          ? '已填充，点按账号或密码框可切换账号'
          : (res === '3' ? '已自动填充账号和密码' : '部分填充：请检查输入框');
        promptAction.showToast({ message: msg, duration: 2000 });
      })
      .catch(() => { promptAction.showToast({ message: '自动填充失败', duration: 1500 }); });
  }

  // ---------- 拦截请求（隐私核心） ----------
  // ---------- 内置资源嗅探（用户主动点击才采集，零常驻开销） ----------
  private sniffAdd(url: string, kind: string, referer: string, userAgent: string): void {
    if (url.length === 0 || kind.length === 0 || this.sniffSeen.has(url) ||
        this.sniffAll.length >= 240) { return; }
    this.sniffSeen.add(url);
    this.sniffAll.push({ url: url, kind: kind, referer: referer, userAgent: userAgent });
  }

  private sniffObserveRequest(url: string, req: WebResourceRequest, frameUrl: string): void {
    const kind: string = sniffKindOfUrl(url);
    if (kind.length === 0 || this.sniffSeen.has(url) || this.sniffAll.length >= 240) { return; }
    let referer: string = '';
    let ua: string = '';
    try {
      const headers: Array<Header> = req.getRequestHeader();
      for (const h of headers) {
        const k: string = h.headerKey.toLowerCase();
        if (k === 'referer') { referer = h.headerValue; }
        else if (k === 'user-agent') { ua = h.headerValue; }
      }
    } catch (e) { /* 请求头不可读时用页面 URL 兜底 */ }
    const before: number = this.sniffAll.length;
    this.sniffAdd(url, kind, referer.length > 0 ? referer : frameUrl, ua);
    // 仅命中媒体直链且确实新增时才刷新列表；普通页面请求不触发 UI 重绘
    if (this.sniffAll.length > before) { this.sniffCommit(); }
  }

  private sniffFilterLabel(f: string): string {
    return f === 'all' ? '全部' : (f === 'image' ? '图片' : (f === 'video' ? '视频' :
      (f === 'audio' ? '音频' : (f === 'm3u8' ? 'm3u8' : '文档'))));
  }

  private sniffCommit(): void {
    const f: string = this.sniffFilter;
    this.sniffList = f === 'all'
      ? this.sniffAll.slice()
      : this.sniffAll.filter((s: SniffResource) => s.kind === f);
  }

  private toggleSniffPanel(): void {
    if (this.sniffPanelVisible) {
      this.sniffPanelVisible = false;
      return;
    }
    this.extPopupVisible = false;
    this.sniffPanelVisible = true;
    this.sniffAll = [];
    this.sniffSeen = new Set<string>();
    this.sniffFilter = 'all';
    this.sniffList = [];
    this.sniffScanDom();
  }

  /** 一次性 DOM + performance 扫描，补齐已渲染资源；之后新请求由 onInterceptRequest 增量捕获 */
  private sniffScanDom(): void {
    const tab: TabItem | undefined = this.activeTab();
    if (!tab || tab.home || tab.feature.length > 0) { return; }
    const referer: string = tab.url;
    const ua: string = this.currentUserAgent();
    this.safeRunJs(tab.controller, SNIFF_DOM_JS, (raw: string) => {
      const arr: Object[] = this.parseJsArray(raw);
      for (const item of arr) {
        const u: string = String(item);
        this.sniffAdd(u, sniffKindOfUrl(u), referer, ua);
      }
      this.sniffCommit();
    });
  }

  private async downloadSniffResource(item: SniffResource): Promise<void> {
    const ctx: common.UIAbilityContext | undefined = this.context;
    if (!ctx) { return; }
    const dir: string = ctx.filesDir + '/Download';
    try { fileIo.mkdirSync(dir); } catch (e) { /* 目录已存在 */ }
    const name: string = sniffFileName(item.url, item.kind);
    let dest: string = dir + '/' + name;
    let seq: number = 1;
    while (fileIo.accessSync(dest)) {
      const dot: number = name.lastIndexOf('.');
      dest = dir + '/' + name.substring(0, dot) + '_' + seq.toString() + name.substring(dot);
      seq++;
      if (seq > 999) { return; }
    }
    this.sniffBusy = true;
    let res: SniffDownloadResult;
    try {
      res = await downloadWithReferer(item.url, dest, item.referer, item.userAgent);
    } finally {
      this.sniffBusy = false;
    }
    const rec: DownloadRecord = {
      url: item.url, fileName: name, mimeType: this.mimeFromFileName(name) || item.kind,
      timestamp: Date.now(), localPath: dest, status: res.ok ? '已完成' : '下载失败',
      size: 0, referer: item.referer
    };
    if (res.ok) {
      this.exportDownloadRecord(rec);
    } else {
      await this.store.addDownload(rec);
      await this.refreshDownloads();
      promptAction.showToast({ message: '下载失败：' + res.error, duration: 2400 });
    }
  }

  /** 下载管理页对失败项重试（嗅探下载的 Referer 一并复用） */
  private async retryFailedDownload(rec: DownloadRecord): Promise<void> {
    const ctx: common.UIAbilityContext | undefined = this.context;
    const lp: string = rec.localPath ?? '';
    if (!ctx || lp.length === 0) { return; }
    const item: SniffResource = {
      url: rec.url, kind: sniffKindOfUrl(rec.url) || 'doc',
      referer: rec.referer ?? '', userAgent: this.currentUserAgent()
    };
    try { fileIo.mkdirSync(ctx.filesDir + '/Download'); } catch (e) { /* ignore */ }
    const res = await downloadWithReferer(item.url, lp, item.referer, item.userAgent);
    if (!res.ok) {
      promptAction.showToast({ message: '重试失败：' + res.error, duration: 2400 });
      return;
    }
    const fresh: DownloadRecord = {
      url: rec.url, fileName: rec.fileName, mimeType: rec.mimeType,
      timestamp: Date.now(), localPath: rec.localPath, status: '已完成',
      size: 0, referer: rec.referer
    };
    this.exportDownloadRecord(fresh);
  }

  private onIntercept(event: OnInterceptRequestEvent, frameUrl: string): WebResourceResponse | undefined {
    const url: string = event.request.getRequestUrl();
    // 嗅探只在用户主动打开面板期间生效；平时一次字符串判断即返回，不影响内核吞吐
    if (this.sniffPanelVisible) { this.sniffObserveRequest(url, event.request, frameUrl); }
    if (!this.settings.blockTrackers) { return undefined; }
    const bit: number = uboGuessBit(url, frameUrl);
    if (uboShouldBlockBits(url, frameUrl, bit) || shouldBlock(url)) {
      return blockedResponse();
    }
    return undefined;
  }

  // ---------- CEF 内核 / MV3 扩展 ----------
  private async cefRefreshStatus(): Promise<void> {
    this.cefStatus = await probeKernel();
    this.cefMessage = '内核探测：' + this.cefStatus.probe +
      (this.cefStatus.available ? '' : '\n（扩展接口需要内核库先加载，请确认上方显示"内核库加载成功"）');
  }

  private async cefPickAndInstall(): Promise<void> {
    // 1) libcef.so 必须先 dlopen；2) 观星的安装接口依赖 manager browser id > 0，
    // 而该 id 只有在 GxCefOpenExtensionManager 创建过 chrome://extensions 浏览器后才有值。
    // 视频里观星也是先打开扩展面板，再点商店的「获取」，顺序不能反。
    await this.cefRefreshStatus();
    if (!this.cefStatus.available) {
      this.cefMessage = '内核库未加载成功，安装接口必然失败。请先查看上方探测结果。';
      return;
    }
    const managerOpened: boolean = cefOpenManager();
    cefDevMode(true);
    this.cefDeveloperMode = true;
    // 同上：本地 CRX 安装同样需要 browserId > 0；当前环境无法启动 CEF 扩展服务，如实提示。
    const svcId: number = await cefEnsureService();
    if (svcId <= 0) {
      this.cefMessage = '当前开鸿环境不支持扩展安装：CEF 扩展服务需观星独立内核进程才能启动，本应用无法拉起。' +
        '已安装扩展在网页内的注入生效不受影响。';
      return;
    }

    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    const picked: string = await pickCrxToSandbox(context);
    if (picked.length === 0) {
      this.cefMessage = '未选择 CRX 文件';
      return;
    }
    const parts: string[] = picked.split('|');
    const path: string = parts[0];
    const idFromName: string = parts.length > 1 ? parts[1] : '';
    const candidate: string = idFromName.length > 0 ? idFromName : this.cefExtensionId.trim();
    // ID 不合法时不要传第二个参数：NAPI 会对 argc===2 强制校验 32 位，直接抛异常。
    const id: string = /^[a-p]{32}$/.test(candidate) ? candidate : '';
    if (id.length > 0) { this.cefExtensionId = id; }
    const code: number = await cefInstallRetry(path, id);
    const status: string = await this.waitInstallStatusOk();
    this.cefMessage = '安装请求返回码：' + code.toString() + ' · ' + status +
      (id.length === 0 ? '\n（未提供合法 ID，已让内核从 CRX 自身推导）' : '');
    this.cefMessage += '\n' + await this.autoGrantAndEnable(id, status);
    await this.cefRefreshSnapshot();
    if (code === 1 && cefStatusCode(status) > 0) {
      const snap: string = await cefApiSnapshot();
      const found: boolean = snap.indexOf(id.length > 0 ? id : path.substring(path.lastIndexOf('/') + 1)) >= 0 ||
        snap.length > 2;
      this.cefMessage += found ? '\n扩展快照已更新，请检查下方列表。' : '\n安装返回成功但快照仍为空，请检查扩展服务是否就绪。';
    }
  }

  /**
   * 「安装到浏览器」：按商店链接 / ID 下载 CRX 并安装。
   * 与观星视频里的真实流程一致——打开扩展面板（创建 manager browser）→
   * 从官方 CRX 直链拉包到 extension-import → startExtensionInstall(path, id) →
   * 内核走 cef_gx_install_store_crx → 读安装状态里的权限令牌 → 授予权限。
   */
  private async cefInstallFromStore(): Promise<void> {
    await this.cefRefreshStatus();
    if (!this.cefStatus.available) {
      this.cefMessage = '内核库未加载，安装接口会返回 -1。请先点「探测内核」确认显示加载成功。';
      return;
    }
    const raw: string = this.storeInput.trim();
    if (raw.length === 0) {
      this.cefMessage = '请先粘贴 Edge/Chrome 商店详情页链接，或直接粘贴 32 位扩展 ID。';
      return;
    }
    // 先打开扩展管理页，确保 GxCefManagerBrowserId() > 0（否则会走错到本地 CRX 分支）
    cefOpenManager();
    cefDevMode(true);
    this.cefDeveloperMode = true;
    // 关键：先确保 CEF 扩展服务 browser 就绪（观星 prepareCefExtensionRuntime 的效果）。
    // 否则 startExtensionInstall 会因 browserId<=0 直接返回 -1，连权限框都不会弹。
    const svcId: number = await cefEnsureService();
    if (svcId <= 0) {
      this.cefMessage = '当前开鸿环境不支持商店扩展安装：CEF 扩展服务的初始化依赖观星独立内核进程 runBrowser，' +
        '我们打包的 so 里没有可调用的运行时初始化入口（19 个 NAPI 无一能触发；libadapter.so 的 ' +
        'runBrowser 非导出 C++ 符号，静态加载会导致冷启动闪退）。已装扩展在网页内的注入生效不受影响。';
      return;
    }
    this.cefMessage = '扩展服务已就绪（browserId ' + svcId.toString() + '）';

    this.cefMessage += '\n正在从官方 CRX 直链下载扩展包…';
    const context: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
    const dl: CrxDownloadResult = await cefDownloadCrx(context, raw);
    if (dl.path.length === 0) {
      this.cefMessage = dl.error;
      return;
    }
    this.cefExtensionId = dl.id;
    const code: number = await cefInstallRetry(dl.path, dl.id);
    const status: string = await this.waitInstallStatusOk();
    this.cefMessage = '安装返回码：' + code.toString() + ' · ' + status;
    const manifest: CrxManifestInfo = parseCrxManifestFile(dl.path);
    this.extPopupVisible = false;
    // 观星：只有返回码 1 且状态码 > 0 才算安装成功；其余情况不做授权，避免误报。
    const ok: boolean = code === 1 && cefStatusCode(status) > 0;
    // 统一自动授权：安装成功后直接授予权限并启用，不再要求用户去扩展管理页手动确认。
    const grantResult: string = ok ? await this.autoGrantAndEnable(dl.id, status) : '安装未完成，跳过授权';
    this.cefMessage += '\n' + grantResult +
      '\n扩展：' + (manifest.name.length > 0 ? manifest.name : dl.id) +
      (manifest.version.length > 0 ? ' ' + manifest.version : '');
    await this.cefRefreshSnapshot();
  }

  /**
   * 观星在 startExtensionInstall 成功后还会轮询安装状态，
   * 等竖线前的安装码 > 0 才认定真正装好（modules.abc 里最多等 180 次）。
   * 这里等最多 5 秒，避免扩展服务尚未就绪时被误判为失败。
   */
  private async waitInstallStatusOk(): Promise<string> {
    let s: string = await cefInstallStatus();
    for (let i: number = 0; i < 20 && cefStatusCode(s) <= 0; i++) {
      await new Promise<void>((resolve: () => void) => { setTimeout(resolve, 250); });
      s = await cefInstallStatus();
    }
    return s;
  }

  /** 安装状态文本形如 "<code>|<message>"，兼容旧版 64 位十六进制串。 */
  private cefConsentToken(status: string): string {
    const m: RegExpMatchArray | null = status.match(/[0-9a-fA-F]{64}/);
    return m ? m[0] : '';
  }

  /**
   * 从扩展快照里读权限令牌。
   * 观星真实实现：安装状态里的记录带 permissionConsentRequired / permissionConsentToken
   * 两个字段（见 modules.abc 反汇编），grantExtensionPermissionsAsync 用的就是后者。
   * 旧代码只从状态字符串抠 64 位 hex，拿不到令牌，才误报"请手动授权"。
   */
  private cefSnapshotToken(id: string): string {
    try {
      const parsed: Object = JSON.parse(this.cefSnapshot);
      const rawList: Object[] = Array.isArray(parsed) ? parsed as Object[] : [];
      for (const raw of rawList) {
        const rec: SnapshotRecord = raw as SnapshotRecord;
        if (rec.id !== id) { continue; }
        const t: string | undefined = rec.permissionConsentToken;
        return t === undefined || t === null ? '' : t;
      }
    } catch (_e) { /* 快照为空时按无令牌处理 */ }
    return '';
  }

  /**
   * 自动授权并启用：安装成功后直接调用，不再让用户手动去扩展管理页确认。
   * 令牌优先取快照 permissionConsentToken，其次兼容旧版状态串里的 64 位 hex。
   * 观星字节码里 grant 之后再 setExtensionEnabled(id,true)，这里保持同样顺序。
   */
  private async autoGrantAndEnable(id: string, status: string): Promise<string> {
    if (id.length === 0) { return '未提供扩展 ID，跳过自动授权'; }
    await this.cefRefreshSnapshot();
    const token: string = this.cefSnapshotToken(id);
    const used: string = token.length > 0 ? token : this.cefConsentToken(status);
    const grantCode: number = used.length > 0 ? await cefGrant(id, used) : 0;
    const enableCode: number = cefApiSetEnabled(id, true);
    await this.cefRefreshSnapshot();
    if (grantCode < 0 && enableCode < 0) {
      return '自动授权失败（授予 ' + grantCode.toString() + ' / 启用 ' + enableCode.toString() + '）';
    }
    return '已自动授权并启用（令牌 ' + (used.length > 0 ? '已获取' : '内核未要求') +
      ' · 授予 ' + grantCode.toString() + ' · 启用 ' + enableCode.toString() + '）';
  }

  private async cefRefreshSnapshot(): Promise<void> {
    this.cefSnapshot = await cefApiSnapshot();
    // 能取到非空快照说明扩展服务 browser 已就绪，同步状态灯
    if (this.cefSnapshot.length > 2) { this.cefServiceReady = true; }
    this.refreshExtItems();
  }

  /** 把内核原始 JSON 转成弹窗列表项，字段缺失时安全降级。 */
  private refreshExtItems(): void {
    const items: CefExtItem[] = [];
    try {
      const parsed: Object = JSON.parse(this.cefSnapshot);
      const rawList: Object[] = Array.isArray(parsed) ? parsed as Object[] : [];
      for (const raw of rawList) {
        const rec: SnapshotRecord = raw as SnapshotRecord;
        const idVal: string | undefined = rec.id;
        const id: string = idVal === undefined || idVal === null ? '' : idVal;
        if (id.length === 0) { continue; }
        const nameVal: string | undefined = rec.name;
        const name: string = nameVal === undefined || nameVal === null || nameVal.length === 0 ? id : nameVal;
        const versionVal: string | undefined = rec.version;
        const version: string = versionVal === undefined || versionVal === null ? '' : versionVal;
        const enabledVal: boolean | string | undefined = rec.enabled;
        const enabled: boolean = enabledVal === true || enabledVal === 'true';
        items.push({ id: id, name: name, version: version, enabled: enabled });
      }
    } catch (_e) {
      // 快照为空或格式变化时保持空列表，不让弹窗崩掉
    }
    this.extItems = items;
  }

  /**
   * 是否显示观星式商店安装横条：仅当当前标签是 Edge/Chrome 扩展商店页面时显示。
   * 之前是「非主页标签都显示」，导致在任何网页（如 HAP Store）顶部都挂着安装按钮，
   * 用户反馈困惑。现按 host + /addons 或 /detail 路径判断，普通网页不再出现。
   */
  private shouldShowStoreBar(): boolean {
    const tab: TabItem | undefined = this.activeTab();
    if (tab === undefined || tab.home || tab.feature.length > 0) { return false; }
    // 安装过程中即使 URL 变化也保持横条可见，方便用户看到阶段状态
    if (this.extInstallBusy || this.storeBarMessage.length > 0) { return true; }
    const u: string = tab.url.toLowerCase();
    if (u.indexOf('http') !== 0) { return false; }
    const isEdge: boolean = u.indexOf('microsoftedge.microsoft.com/addons') >= 0 ||
      u.indexOf('edge.microsoft.com/addons') >= 0;
    const isChrome: boolean = u.indexOf('chromewebstore.google.com') >= 0 ||
      u.indexOf('chrome.google.com/webstore') >= 0;
    return isEdge || isChrome;
  }

  /** 右上角快捷入口：展开脚本管理器下拉面板，不再打开扩展管理弹窗。 */
  private toggleScriptPopup(): void {
    this.extPopupVisible = !this.extPopupVisible;
    if (this.extPopupVisible) {
      this.pendingExt = null;
      this.refreshScripts();
    }
  }

  /** 下拉面板里点脚本名：关掉浮层，回到完整脚本管理器并进入编辑态。 */
  private editScriptFromPopup(s: UserScript): void {
    this.extPopupVisible = false;
    this.openScripts();
    this.editScript(s);
  }

  /** 下拉面板「新建脚本」：进入完整管理器并打开新建表单。 */
  private newScriptFromPopup(): void {
    this.extPopupVisible = false;
    this.openScripts();
    this.newScript();
  }

  /** 弹窗底部的商店入口：直接打开对应商店首页，随后在详情页点安装按钮。 */
  private openStoreFromPopup(platform: string): void {
    this.extPopupVisible = false;
    if (platform === 'chrome') {
      this.navigateTo('https://chromewebstore.google.com/');
    } else {
      this.navigateTo('https://microsoftedge.microsoft.com/addons');
    }
  }

  /** 从商店详情页 DOM 读取扩展名，manifest 里没有时用。 */
  private async readCurrentStoreName(): Promise<string> {
    const c: webview.WebviewController | undefined = this.activeController();
    if (!c) { return ''; }
    try {
      const raw: string = await c.runJavaScript(
        '(document.querySelector("h1")&&document.querySelector("h1").innerText)||document.title||""');
      let name: string = raw.trim();
      if (name.length >= 2 && name.charAt(0) === '"' && name.charAt(name.length - 1) === '"') {
        name = name.substring(1, name.length - 1);
      }
      return name;
    } catch (_e) {
      return '';
    }
  }

  /**
   * 蓝色「安装到浏览器」按钮：只认当前 Edge/Chrome 扩展详情页，
   * 下载官方 CRX → 安装到内核 → 弹出浏览器自己的权限确认框，不自动授权。
   */
  private async installFromCurrentStorePage(): Promise<void> {
    if (this.extInstallBusy) { return; }
    const tab: TabItem | undefined = this.activeTab();
    if (!tab || tab.home) {
      this.storeBarMessage = '请先打开 Edge/Chrome 扩展详情页';
      promptAction.showToast({ message: this.storeBarMessage, duration: 1800 });
      return;
    }
    // 关键修复：Edge 商店是 SPA，onPageBegin 只给到 /addons 首页，
    // tab.url 不更新会让 detectExtensionStore 直接判失败（视频里点了没反应）。
    // 观星是在页面里拿 currentUrl，这里按 getUrl() → DOM location.href → tab.url 依次兜底。
    let pageUrl: string = '';
    const c: webview.WebviewController | undefined = this.activeController();
    if (c) {
      try { pageUrl = c.getUrl(); } catch (_e) { pageUrl = ''; }
      if (pageUrl.length === 0 || pageUrl.indexOf('/addons') >= 0 || pageUrl.indexOf('/detail') >= 0) {
        try {
          const domUrl: string = await c.runJavaScript('location.href');
          let u: string = domUrl.trim();
          if (u.length >= 2 && u.charAt(0) === '"' && u.charAt(u.length - 1) === '"') {
            u = u.substring(1, u.length - 1);
          }
          if (u.indexOf('http') === 0) { pageUrl = u; }
        } catch (_e) { /* 保留 getUrl 结果 */ }
      }
    }
    if (pageUrl.length === 0) { pageUrl = tab.url; }
    this.storeBarUrl = pageUrl;
    let info: StoreExtInfo = detectExtensionStore(pageUrl);
    // 页面 URL 仍停在主页时，直接从 DOM 里抠 32 位 ID（观星 parseStoreExtension 同样从页面解析）
    if (!info.recognized && c) {
      try {
        const html: string = await c.runJavaScript('document.documentElement.outerHTML');
        const m: RegExpMatchArray | null = html.match(/[a-p]{32}/g);
        if (m) {
          for (const cand of m) {
            const guess: StoreExtInfo = detectExtensionStore(cand);
            if (guess.recognized) { info = guess; pageUrl = cand; break; }
          }
        }
      } catch (_e) { /* 保持未识别 */ }
    }
    if (!info.recognized) {
      this.storeBarMessage = '未识别到扩展 ID：请打开 Edge/Chrome 扩展详情页后再点安装';
      promptAction.showToast({ message: this.storeBarMessage, duration: 2600 });
      return;
    }
    this.extInstallBusy = true;
    this.extPopupVisible = false;
    try {
      await this.cefRefreshStatus();
      if (!this.cefStatus.available) {
        promptAction.showToast({ message: 'CEF 内核未加载，请先探测内核', duration: 2200 });
        return;
      }
      // manager browser 必须先创建，否则 startExtensionInstall 会走本地分支并返回 -1
      cefOpenManager();
      cefDevMode(true);
      this.cefDeveloperMode = true;
      // 扩展服务就绪检测：反汇编确认本机 CEF 扩展服务的初始化只能靠观星独立
      // web_engine 进程完成，当前环境无法启动；若 browserId<=0 则如实告知，
      // 不再让用户反复"打开扩展管理页重试"（那条路径同样起不来）。
      const svcId: number = await cefEnsureService();
      if (svcId <= 0) {
        this.storeBarMessage = '当前开鸿环境不支持商店扩展安装：CEF 扩展服务需要观星独立内核进程才能启动，本应用无法拉起。已安装扩展在网页内的生效不受影响。';
        promptAction.showToast({ message: '当前环境不支持商店扩展安装', duration: 3000 });
        return;
      }
      this.storeBarMessage = '扩展服务已就绪，正在从官方商店下载扩展包…';
      const ctx: common.UIAbilityContext = getContext(this) as common.UIAbilityContext;
      const dl: CrxDownloadResult = await cefDownloadCrx(ctx, pageUrl);
      if (dl.path.length === 0) {
        this.storeBarMessage = dl.error;
        promptAction.showToast({ message: dl.error.slice(0, 120), duration: 2600 });
        return;
      }
      const manifest: CrxManifestInfo = parseCrxManifestFile(dl.path);
      const pageName: string = manifest.name.length > 0 ? manifest.name : await this.readCurrentStoreName();
      const code: number = await cefInstallRetry(dl.path, dl.id);
      const status: string = await this.waitInstallStatusOk();
      this.cefExtensionId = dl.id;
      const installed: boolean = code === 1 && cefStatusCode(status) > 0;
      this.storeBarMessage = installed ? '扩展已安装，正在自动授权并启用…' :
        '安装未完成（返回码 ' + code.toString() + ' · ' + status + '）';
      if (installed) {
        const grantResult: string = await this.autoGrantAndEnable(dl.id, status);
        this.storeBarMessage = (pageName.length > 0 ? pageName : dl.id) + ' · ' + grantResult;
        promptAction.showToast({ message: '扩展已安装并自动启用', duration: 2000 });
      }
      await this.cefRefreshSnapshot();
    } finally {
      this.extInstallBusy = false;
    }
  }

  /**
   * 权限确认框「同意并启用」备用入口（默认安装流程已自动授权）。
   * 仍按观星方式取快照里的令牌；拿不到就直接启用，不再要求用户手动授权。
   */
  private async grantPendingExt(): Promise<void> {
    const pending: PendingExtInstall | null = this.pendingExt;
    if (pending === null) { return; }
    this.pendingExt = null;
    const status: string = await cefInstallStatus();
    const result: string = await this.autoGrantAndEnable(pending.id, status);
    promptAction.showToast({ message: result, duration: 2200 });
    await this.cefRefreshSnapshot();
  }

  /** 权限确认框「暂不授权」：保留已落盘安装包，扩展保持停用。 */
  private async declinePendingExt(): Promise<void> {
    this.pendingExt = null;
    promptAction.showToast({ message: '已保留安装包，扩展保持停用', duration: 1800 });
    await this.cefRefreshSnapshot();
  }

  private cefOpenExtensionManager(): void {
    if (!cefOpenManager()) {
      this.cefMessage = '内核未就绪，请先点「探测内核」';
      return;
    }
    this.cefMessage = '已请求打开 chrome://extensions';
  }

  private cefOpenExtensionPage(): void {
    const id: string = this.cefExtensionId.trim();
    if (!/^[a-p]{32}$/.test(id)) {
      this.cefMessage = '请先输入 32 位扩展 ID';
      return;
    }
    if (!cefNavigate('chrome-extension://' + id + '/')) {
      this.cefMessage = '导航失败，请确认内核已启动且该扩展已安装';
      return;
    }
    this.cefMessage = '已在 CEF 内嵌页打开扩展页面';
  }

  private cefSetEnabled(enabled: boolean): void {
    const id: string = this.cefExtensionId.trim();
    if (!/^[a-p]{32}$/.test(id)) {
      this.cefMessage = '请先输入 32 位扩展 ID';
      return;
    }
    const code: number = cefApiSetEnabled(id, enabled);
    this.cefMessage = (enabled ? '启用' : '停用') + '请求返回码：' + code.toString();
    this.cefRefreshSnapshot();
  }

  private cefUninstallExtension(): void {
    const id: string = this.cefExtensionId.trim();
    if (!/^[a-p]{32}$/.test(id)) {
      this.cefMessage = '请先输入 32 位扩展 ID';
      return;
    }
    const code: number = cefUninstall(id);
    this.cefMessage = '卸载请求返回码：' + code.toString();
    this.cefRefreshSnapshot();
  }

  private cefToggleDeveloperMode(): void {
    this.cefDeveloperMode = !this.cefDeveloperMode;
    const code: number = cefDevMode(this.cefDeveloperMode);
    this.cefMessage = '开发者模式已设为 ' + this.cefDeveloperMode.toString() +
      '，返回码：' + code.toString();
  }

  private cefParseStoreLink(): void {
    const raw: string = this.storeInput.trim();
    const id: string = extensionIdFromStoreLink(raw);
    if (id.length === 0) {
      this.cefMessage = '链接里没有找到 a-p 字符段。Edge 商店地址应包含 32 位扩展 ID；' +
        '如果链接只有商店名称，请直接粘贴 32 位 ID。';
      return;
    }
    this.cefExtensionId = id;
    if (id.length !== 32) {
      this.cefMessage = '识别到 ' + id.length + ' 位候选：' + id +
        '。扩展 ID 必须是 32 位，请检查是否漏了一位后手动补全。';
    } else {
      this.cefMessage = '已识别 32 位扩展 ID：' + id;
    }
  }

  // ---------- UI 构建 ----------
  /** 把书签子树整理成带缩进的行，保留节点引用以便显示 favicon（文件夹与子文件夹都要有图标）。 */
  private collectBarRows(nodes: BookmarkNode[], depth: number, out: BookmarkBarRow[]): void {
    for (const node of nodes) {
      out.push({ node: node, depth: depth });
      if (node.kind === 'folder') {
        this.collectBarRows(node.children, depth + 1, out);
      }
    }
  }

  private barRowsOf(folder: BookmarkNode): BookmarkBarRow[] {
    const out: BookmarkBarRow[] = [];
    this.collectBarRows(folder.children, 0, out);
    return out;
  }

  private barRowIndent(depth: number): string {
    return depth === 0 ? '' : '　'.repeat(depth) + '└ ';
  }

  /** 旧版保留的失败 host 列表：仅作兼容，不再用它拉黑整个 host（避免打开网站后仍不刷新） */
  @State faviconFailedHosts: string[] = [];
  /** 单个失效的图标 URL：避免同一个坏地址反复请求，但不影响该 host 的其他图标源 */
  private failedIconUrls: Set<string> = new Set<string>();
  /** 图标缓存变更代次：落盘/探测到新图标时递增，驱动书签栏、管理器、起始页即时重绘 */
  @State iconRevision: number = 0;

  /**
   * Chromium IconCache 式站点大图标表（host -> {url,size,large}）：
   * 页面加载完从 DOM 探测 apple-touch-icon / 大尺寸 link[rel=icon]，同时记录 Web 回调 favicon 的真实尺寸。
   * 大图标在起始页铺满圆角卡片，小图标居中留白，避免把 16/32px 图标放大裁切。
   */
  @State siteIconInfos: Record<string, SiteIconInfo> = {};
  /** 快捷站大图标通用探测：每个 host 每轮只尝试一次，不针对任何特定站点硬编码 */
  private quickIconProbed: Set<string> = new Set<string>();

  /**
   * 快捷站图标串味判定：图标 URL 的 host 命中了「另一个快捷站」的主域（如 github.com 名下
   * 出现 www.baidu.com 的图标），而不是禁止站方 CDN（B站 hdslb.com、网易 126.net、
   * 微博 sinaimg.cn、腾讯 gtimg.com 都是合法的独立 CDN 域名，必须保留大图标）。
   */
  private isQuickSiteHostCollision(iconUrl: string, siteHost: string): boolean {
    const iconHost: string = urlHost(iconUrl).toLowerCase();
    const target: string = siteHost.toLowerCase();
    if (iconHost.length === 0 || target.length === 0 || iconHost === target) { return false; }
    for (const s of this.quickSites) {
      const h: string = urlHost(s.url).toLowerCase();
      if (h.length > 0 && h !== target && (iconHost === h || iconHost.endsWith('.' + h))) {
        return true;
      }
    }
    return false;
  }

  /** 清理某个 host 的全部图标缓存（删除/改址快捷站时调用，避免旧站图标残留） */
  private async clearSiteIconCache(host: string): Promise<void> {
    if (host.length === 0) { return; }
    this.siteIconInfos = this.cloneSiteIcons(host);
    await this.store.removeSiteIcon(host);
    this.faviconFailedHosts = this.faviconFailedHosts.filter((h: string) => h !== host);
    const kept: string[] = [];
    for (const h of this.faviconSavedHosts) { if (h !== host) { kept.push(h); } }
    this.faviconSavedHosts = new Set<string>(kept);
    this.faviconLastSize.delete(host);
    this.quickIconProbed.delete(host);
    this.iconRevision += 1;
    const ctx: common.UIAbilityContext | undefined = this.context;
    if (ctx) {
      const uri: string = savedFaviconPath(ctx, host);
      if (uri.length > 'file://'.length) {
        try { fileIo.unlinkSync(uri.substring('file://'.length)); } catch (_e) { /* 不存在 */ }
      }
    }
  }

  /** 启动时清理已落盘的「快捷站互串」污染记录（如 github.com 被写成百度图标 URL），不误伤站方 CDN */
  private async purgeCrossSiteIcons(): Promise<void> {
    const icons: Record<string, SiteIconInfo> = await this.store.getSiteIcons();
    const safe: Record<string, SiteIconInfo> = {};
    let dirty: boolean = false;
    for (const host of Object.keys(icons)) {
      const info: SiteIconInfo = icons[host];
      if (info.url.startsWith('http') && this.isQuickSiteHostCollision(info.url, host)) {
        dirty = true;
        continue;
      }
      safe[host] = info;
    }
    this.siteIconInfos = safe;
    if (dirty) {
      this.iconRevision += 1;
      for (const bad of Object.keys(icons)) {
        if (safe[bad] === undefined) { await this.store.removeSiteIcon(bad); }
      }
    }
  }

  /** ArkTS 禁 delete / Object.assign：重建 Record 并按需排除一个 host */
  private cloneSiteIcons(excludeHost: string): Record<string, SiteIconInfo> {
    const out: Record<string, SiteIconInfo> = {};
    for (const k of Object.keys(this.siteIconInfos)) {
      if (k !== excludeHost) { out[k] = this.siteIconInfos[k]; }
    }
    return out;
  }

  /** 记录更优的站点图标源并持久化（旧图标失效时无条件替换，否则仅在更优时覆盖） */
  private rememberSiteIcon(host: string, info: SiteIconInfo): void {
    if (host.length === 0 || info.url.length === 0) { return; }
    this.failedIconUrls.delete(info.url);
    if (this.faviconFailedHosts.indexOf(host) >= 0) {
      this.faviconFailedHosts = this.faviconFailedHosts.filter((h: string) => h !== host);
    }
    const old: SiteIconInfo | undefined = this.siteIconInfos[host];
    const oldBroken: boolean = old !== undefined && this.failedIconUrls.has(old.url);
    if (old && !oldBroken) {
      const oldScore: number = (old.large ? 1000 : 0) + old.size;
      const newScore: number = (info.large ? 1000 : 0) + info.size;
      if (newScore <= oldScore) { return; }
    }
    const next: Record<string, SiteIconInfo> = this.cloneSiteIcons(host);
    next[host] = info;
    this.siteIconInfos = next;
    this.iconRevision += 1;
    this.store.setSiteIcon(host, info).catch(() => {});
  }

  /** 对齐 Chromium IconCacheImpl：页面加载完探测大图标 URL（apple-touch-icon / sizes>=64） */
  private discoverLargeIcon(url: string, c: webview.WebviewController): void {
    if (!url.startsWith('http')) { return; }
    const host: string = urlHost(url);
    if (host.length === 0) { return; }
    const self = this;
    this.safeRunJs(c, LARGE_ICON_PROBE_JS, (raw: string) => {
      const obj: Record<string, Object> = self.parseJsObject(raw);
      const iconUrl: string = typeof obj['url'] === 'string' ? obj['url'] as string : '';
      // 页面自己声明的图标（含站方独立 CDN，如 hdslb.com / 126.net）一律可信；
      // 只拦截与另一快捷站主域冲突的串味记录。
      if (!iconUrl.startsWith('http') || self.isQuickSiteHostCollision(iconUrl, host)) { return; }
      const size: number = typeof obj['size'] === 'number' ? obj['size'] as number : 0;
      const large: boolean = obj['large'] === true;
      self.rememberSiteIcon(host, { url: iconUrl, size: size, large: large });
    });
  }

  /**
   * 打开站点后按需重探图标（同 host 8 秒节流），只在真正拿到更优图标时由 rememberSiteIcon
   * 递增 iconRevision 触发属性级刷新，绝不做无条件整树重绘。
   */
  private refreshIconForOpenedPage(url: string): void {
    if (!url.startsWith('http')) { return; }
    const host: string = urlHost(url);
    if (host.length === 0) { return; }
    const now: number = Date.now();
    if (now - (this.lastIconProbeAt.get(host) ?? 0) < 8000) { return; }
    const known: SiteIconInfo | undefined = this.siteIconInfos[host];
    if (known && known.large && !this.failedIconUrls.has(known.url)) { return; }
    this.lastIconProbeAt.set(host, now);
    this.quickIconProbed.delete(host);
    void this.fetchQuickSiteLargeIcon(url, host, true);
  }

  /** 只淘汰失效的那一个图标地址，自动回退到同站其他来源；不再永久拉黑整个 host */
  private markSiteIconFailed(url: string, failedIconUrl: string = ''): void {
    const host: string = urlHost(url);
    const bad: string = failedIconUrl.length > 0 ? failedIconUrl : this.siteIconFor(url).url;
    let changed: boolean = false;
    if (bad.length > 0 && !this.failedIconUrls.has(bad)) {
      this.failedIconUrls.add(bad);
      changed = true;
      if (this.failedIconUrls.size > 300) {
        const all: string[] = [];
        this.failedIconUrls.forEach((v: string) => { all.push(v); });
        this.failedIconUrls = new Set<string>(all.slice(all.length - 200));
      }
    }
    if (host.length > 0) {
      const info: SiteIconInfo | undefined = this.siteIconInfos[host];
      if (info && info.url === bad) {
        this.siteIconInfos = this.cloneSiteIcons(host);
        this.store.removeSiteIcon(host).catch(() => {});
        changed = true;
      }
    }
    if (changed) { this.iconRevision += 1; }
    if (host.length === 0) { this.markFaviconFailed(url); }
  }

  /** 起始页快捷站 / 地址栏联想共用的站点图标信息：大图标 > 已落盘真实 favicon > favicon.ico */
  private siteIconFor(url: string): SiteIconInfo {
    const empty: SiteIconInfo = { url: '', size: 0, large: false };
    // 读 @State 建立依赖：落盘新 favicon 后书签栏与起始页立即重绘，无需重启
    if (this.iconRevision < 0) { return empty; }
    const host: string = urlHost(url);
    if (host.length === 0) { return empty; }
    const info: SiteIconInfo | undefined = this.siteIconInfos[host];
    const ctx: common.UIAbilityContext | undefined = this.context;
    const saved: string = ctx ? savedFaviconPath(ctx, host) : '';
    // 大图标（touch icon / >=96px）优先满铺；否则用 Web 回调落盘的真实位图居中留白，
    // 最后回退 favicon.ico。单个地址失效只跳过该地址，继续尝试同站下一个来源。
    if (info && info.large && !this.failedIconUrls.has(info.url)) { return info; }
    if (saved.length > 0 && !this.failedIconUrls.has(saved)) {
      return { url: saved, size: info ? info.size : 0, large: false };
    }
    if (info && !this.failedIconUrls.has(info.url)) { return info; }
    const fallback: string = faviconUrl(url);
    return fallback.length > 0 && !this.failedIconUrls.has(fallback)
      ? { url: fallback, size: 0, large: false } : empty;
  }

  /** 起始页快捷站 / 地址栏联想共用的站点图标 URL（兼容旧调用点） */
  private siteFavicon(url: string): string {
    return this.siteIconFor(url).url;
  }

  /**
   * 通用快捷站大图标探测：对尚未发现大图标的快捷站，读取站点 HTML 的
   * apple-touch-icon / link[rel=icon] 大尺寸声明，按 Chromium IconCacherImpl 的
   * 取图优先级缓存到 site_icons。纯通用规则，不针对任何站点写死图标地址。
   */
  private probeQuickSiteIcons(): void {
    for (const site of this.quickSites) {
      const host: string = urlHost(site.url);
      if (host.length === 0 || this.quickIconProbed.has(host)) { continue; }
      const known: SiteIconInfo | undefined = this.siteIconInfos[host];
      if (known && known.large) { continue; }
      this.quickIconProbed.add(host);
      this.fetchQuickSiteLargeIcon(site.url, host, true);
    }
  }

  /** 导入书签后一次性限流补齐图标：每批 3 个并发、最多 48 个 host，不随冷启动常驻执行 */
  private async probeBookmarkIcons(): Promise<void> {
    const hostUrl: Map<string, string> = new Map<string, string>();
    const collect = (nodes: BookmarkNode[]): void => {
      for (const n of nodes) {
        if (n.kind === 'link') {
          const h: string = urlHost(n.url);
          if (h.length > 0 && !hostUrl.has(h)) { hostUrl.set(h, n.url); }
        } else if (n.kind === 'folder') {
          collect(n.children);
        }
      }
    };
    collect(this.bookmarkTree);
    const hosts: string[] = [];
    hostUrl.forEach((_v: string, k: string) => { hosts.push(k); });
    let done: number = 0;
    for (let i: number = 0; i < hosts.length && done < 48; i += 3) {
      const batch: Promise<void>[] = [];
      for (let j: number = i; j < Math.min(i + 3, hosts.length) && done < 48; j++) {
        const host: string = hosts[j];
        if (this.quickIconProbed.has(host)) { continue; }
        const known: SiteIconInfo | undefined = this.siteIconInfos[host];
        if (known && known.large) { continue; }
        this.quickIconProbed.add(host);
        done += 1;
        batch.push(this.fetchQuickSiteLargeIcon(hostUrl.get(host) ?? ('https://' + host), host));
      }
      if (batch.length > 0) { await Promise.all(batch); }
    }
  }

  private originOf(url: string): string {
    const schemeEnd: number = url.indexOf('://');
    if (schemeEnd < 0) { return ''; }
    const rest: string = url.substring(schemeEnd + 3);
    const slash: number = rest.indexOf('/');
    return url.substring(0, schemeEnd + 3) + (slash < 0 ? rest : rest.substring(0, slash));
  }

  private htmlAttr(tag: string, name: string): string {
    const re: RegExp = new RegExp('\\b' + name + '\\s*=\\s*(?:"([^"]*)"|\'([^\']*)\'|([^\\s>]+))', 'i');
    const m: RegExpMatchArray | null = tag.match(re);
    if (!m) { return ''; }
    return m[1] || m[2] || m[3] || '';
  }

  /** 相对地址按页面 URL 解析为绝对地址（ArkTS 不使用 new URL()） */
  private resolveHttpUrl(href: string, baseUrl: string): string {
    if (href.startsWith('http://') || href.startsWith('https://')) { return href; }
    const origin: string = this.originOf(baseUrl);
    if (origin.length === 0) { return ''; }
    if (href.startsWith('//')) {
      const schemeEnd: number = origin.indexOf('://');
      return origin.substring(0, schemeEnd + 3) + href.substring(2);
    }
    if (href.startsWith('/')) { return origin + href; }
    const q: number = baseUrl.indexOf('?');
    const clean: string = q >= 0 ? baseUrl.substring(0, q) : baseUrl;
    const slash: number = clean.lastIndexOf('/');
    return (slash >= 0 ? clean.substring(0, slash + 1) : origin + '/') + href;
  }

  /** 跳转目标必须与原站同主域，防止 github.com 被劫持到百度后串味 */
  private sameRegistrableDomain(a: string, b: string): boolean {
    const la: string = a.toLowerCase();
    const lb: string = b.toLowerCase();
    if (la === lb) { return true; }
    const pa: string[] = la.split('.');
    const pb: string[] = lb.split('.');
    if (pa.length < 2 || pb.length < 2) { return false; }
    return pa.slice(-2).join('.') === pb.slice(-2).join('.');
  }

  /**
   * 从任意站点 HTML 中挑出最高质量的图标绝对地址（允许站方独立 CDN）。
   * >=64px / apple-touch-icon 作为起始页大图标（large=true）；>=16px 的小图标也能补齐书签栏。
   */
  private pickLargeIconFromHtml(html: string, origin: string): SiteIconInfo {
    const empty: SiteIconInfo = { url: '', size: 0, large: false };
    if (origin.length === 0) { return empty; }
    const tags: RegExpMatchArray | null = html.match(/<link\b[^>]*>/gi);
    if (!tags) { return empty; }
    let best: string = '';
    let bestScore: number = -1;
    let bestSize: number = 0;
    for (const tag of tags) {
      const rel: string = this.htmlAttr(tag, 'rel').toLowerCase();
      if (rel.indexOf('icon') < 0) { continue; }
      let href: string = this.htmlAttr(tag, 'href').trim();
      if (href.length === 0) { continue; }
      if (href.startsWith('//')) { href = 'https:' + href; }
      else if (href.startsWith('/')) { href = origin + href; }
      else if (!href.startsWith('http://') && !href.startsWith('https://')) {
        href = origin + '/' + href;
      }
      if (!href.startsWith('http://') && !href.startsWith('https://')) { continue; }
      const sizes: string = this.htmlAttr(tag, 'sizes').toLowerCase();
      const m: RegExpMatchArray | null = sizes.match(/(\d+)x(\d+)/);
      const s: number = m ? Math.min(Number(m[1]), Number(m[2])) : 0;
      let score: number = s;
      if (rel.indexOf('apple-touch-icon') >= 0) { score = 1000 + s; }
      else if (s >= 128) { score = 900 + s; }
      else if (s >= 96) { score = 800 + s; }
      else if (s >= 64) { score = 700 + s; }
      else if (s >= 32) { score = 400 + s; }
      else if (s >= 16) { score = 200 + s; }
      if (score > bestScore) {
        bestScore = score;
        best = href;
        bestSize = s > 0 ? s : (score >= 1000 ? 152 : (score >= 700 ? 128 : 32));
      }
    }
    return bestScore >= 200
      ? { url: best, size: bestSize, large: bestScore >= 700 } : empty;
  }

  /** 只跟随同主域重定向（最多 3 跳），既兼容站点首页跳转，又阻断跨站图标串味 */
  private async fetchQuickSiteLargeIcon(siteUrl: string, host: string,
    tryDefaultPaths: boolean = false): Promise<void> {
    let curUrl: string = siteUrl;
    for (let hop: number = 0; hop < 3; hop++) {
      try {
        const req: http.HttpRequest = http.createHttp();
        const resp: http.HttpResponse = await req.request(curUrl, {
          method: http.RequestMethod.GET,
          header: { 'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/132.0.0.0 Safari/537.36' },
          expectDataType: http.HttpDataType.STRING,
          connectTimeout: 6000,
          readTimeout: 8000,
          maxRedirects: 0
        });
        req.destroy();
        if (resp.responseCode >= 300 && resp.responseCode < 400) {
          const hd: Record<string, Object> = resp.header as Record<string, Object>;
          const loc: string = String(hd['location'] ?? hd['Location'] ?? '');
          if (loc.length === 0) { return; }
          const nextUrl: string = this.resolveHttpUrl(loc, curUrl);
          const nextHost: string = urlHost(nextUrl);
          if (nextHost.length === 0 || !this.sameRegistrableDomain(nextHost, host) ||
              this.isQuickSiteHostCollision(nextUrl, host)) { return; }
          curUrl = nextUrl;
          continue;
        }
        if (resp.responseCode < 200 || resp.responseCode >= 300) { return; }
        const html: string = String(resp.result);
        if (html.length === 0 || html.length > 2 * 1024 * 1024) { return; }
        const homeOrigin: string = this.originOf(siteUrl);
        const picked: SiteIconInfo = this.pickLargeIconFromHtml(html, this.originOf(curUrl));
        if (picked.url.length > 0 && !this.isQuickSiteHostCollision(picked.url, host)) {
          this.rememberSiteIcon(host, picked);
        }
        // HTML 未声明 >=64px 图标时（如 GitHub 只声明 16px favicon），
        // 通用探测站点根目录下的标准大图标文件，命中即升级为满铺大图标。
        if (tryDefaultPaths && !picked.large) {
          await this.probeDefaultLargeIconPaths(host, homeOrigin);
        }
        return;
      } catch (_e) {
        // 探测失败不阻塞使用，回退已有的 favicon 或首字色块；每个 host 本轮仅试一次。
        return;
      }
    }
  }

  /**
   * 对齐 Chromium IconCacherImpl 的标准路径兜底：
   * 部分站点不在 HTML 里声明 apple-touch-icon，但根目录实际提供 180/192px 图标。
   * 用 HEAD 逐个探测，仅采纳 200 且 Content-Type 为 image/* 的同站文件，命中即停。
   */
  private async probeDefaultLargeIconPaths(host: string, origin: string): Promise<void> {
    if (origin.length === 0 || host.length === 0) { return; }
    const paths: string[] = [
      '/apple-touch-icon.png', '/apple-touch-icon-180x180.png', '/favicon-192x192.png'
    ];
    for (const p of paths) {
      const iconUrl: string = origin + p;
      if (this.isQuickSiteHostCollision(iconUrl, host)) { continue; }
      try {
        const req: http.HttpRequest = http.createHttp();
        const resp: http.HttpResponse = await req.request(iconUrl, {
          method: http.RequestMethod.HEAD,
          header: { 'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/132.0.0.0 Safari/537.36' },
          connectTimeout: 3000,
          readTimeout: 3000,
          maxRedirects: 0
        });
        req.destroy();
        const hd: Record<string, Object> = resp.header as Record<string, Object>;
        const ct: string = String(hd['content-type'] ?? hd['Content-Type'] ?? '');
        if (resp.responseCode === 200 && ct.indexOf('image/') >= 0) {
          this.rememberSiteIcon(host, { url: iconUrl, size: 180, large: true });
          return;
        }
      } catch (_e) {
        return;
      }
    }
  }

  /** 起始页是否使用真实大图标满铺 56vp；否则改用首字/首字母色块，避免低清图标大小不一 */
  private siteTileFullBleed(url: string): boolean {
    const icon: SiteIconInfo = this.siteIconFor(url);
    return icon.large || icon.size >= 64;
  }

  private markFaviconFailed(url: string): void {
    const host: string = urlHost(url);
    if (host.length === 0 || this.faviconFailedHosts.indexOf(host) >= 0) { return; }
    this.faviconFailedHosts = this.faviconFailedHosts.concat([host]);
  }

  /** 地址栏/起始页候选项左侧图标：历史与书签显示真实站点图标，其余显示语义字形。 */
  @Builder
  suggestionIcon(s: SuggestionItem, fallback: string) {
    Stack() {
      Text(fallback)
        .fontSize(14).fontColor(s.kind === 'search' ? this.innerUi().ACCENT : this.innerUi().TEXT_3)
        .width(16).textAlign(TextAlign.Center)
      if ((s.kind === 'history' || s.kind === 'bookmark' ||
        (s.kind === 'best' && s.value.indexOf('http') === 0)) &&
        this.siteFavicon(s.value).length > 0) {
        // Contain 保持原始宽高比，不裁切、不拉伸低清 favicon。
        Image(this.siteFavicon(s.value))
          .width(16).height(16).borderRadius(3)
          .objectFit(ImageFit.Contain)
          .onError(() => { this.markSiteIconFailed(s.value, this.siteFavicon(s.value)); })
      }
    }
    .width(16).height(16)
  }

  /**
   * 书签图标：与起始页共用 Chromium IconCache 优先级（大图标 > 落盘真实 favicon > favicon.ico），
   * 再回退书签节点自带的历史 favicon。共享缓存保证打开网站后书签栏立即同步，无需重启。
   */
  private bookmarkFavicon(node: BookmarkNode): string {
    if (node.kind !== 'link') { return ''; }
    // 属性级依赖：只让 Image 的 src 随新图标更新，绝不把 iconRevision 写进 ForEach key
    // （整行重建会打断 bindMenu / bindContextMenu 绑定，导致菜单闪退或错绑）。
    const rev: number = this.iconRevision;
    if (rev < 0) { return ''; }
    const info: SiteIconInfo = this.siteIconFor(node.url);
    if (info.url.length > 0) { return info.url; }
    const legacy: string = node.favicon ?? '';
    return legacy.length > 0 && !this.failedIconUrls.has(legacy) ? legacy : '';
  }

  @Builder
  bookmarkFolderPopup(folder: BookmarkNode) {
    Column() {
      Scroll() {
        Column({ space: 0 }) {
          ForEach(this.barRowsOf(folder), (row: BookmarkBarRow) => {
            Column() {
              // v2.73.1：内联 if 直接读 @State（@Builder 传 boolean 按值不重绘）
              // 文件夹内拖拽也画蓝色分割线——上半插到该行前，下半插到该行后
              if (this.bmPopupDropRowId === row.node.id && !this.bmPopupDropAfter) {
                Row() {
                  Circle().width(7).height(7).fill('#1A73E8')
                  Row().height(3).layoutWeight(1).backgroundColor('#1A73E8')
                  Circle().width(7).height(7).fill('#1A73E8')
                }
                .width('100%').height(9).flexShrink(0)
              }
              if (row.node.kind === 'folder') {
                Text(this.barRowIndent(row.depth) + '📁 ' + row.node.name)
                  .fontSize(11).fontColor('#8A8A8E').fontWeight(FontWeight.Medium)
                  .width('100%').padding({ left: 6, right: 6, top: 4, bottom: 2 })
                  .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  .backgroundColor(this.bmPopupDropRowId === row.node.id ? '#F1ECFB' : Color.Transparent)
                  .borderRadius(4)
                  .draggable(true)
                  .allowDrop(['text/plain'])
                  .onAreaChange((_old: Area, nw: Area) => {
                    this.bmRowRects.set('popup_' + row.node.id,
                      [this.bmPx(nw.globalPosition.y), this.bmPx(nw.height)]);
                  })
                  .onDragStart(() => {
                    // 若已有拖拽源（从主栏拖进展开的 popup 途中），绝不覆盖——否则「拖 A 变成移 B」
                    if (this.bmDragId.length === 0) { this.bmDragId = row.node.id; }
                    const info: DragItemInfo = { extraInfo: row.node.name };
                    return info;
                  })
                  .onDragEnter((event: DragEvent) => { this.bmUpdateRowDrop(row.node.id, event, 'popup'); })
                  .onDragMove((event: DragEvent) => { this.bmUpdateRowDrop(row.node.id, event, 'popup'); })
                  .onDragLeave(() => { if (this.bmPopupDropRowId === row.node.id) { this.bmClearRowDrop('popup'); } })
                  .onDrop(() => { this.bmPopupDropOn(folder, row); })
                  .bindContextMenu(this.bmBookmarkMenu(row.node), ResponseType.RightClick)
              } else {
                Row({ space: 6 }) {
                  Image(this.bookmarkFavicon(row.node))
                    .width(14).height(14).borderRadius(2).alt('★')
                    .onError(() => { /* 加载失败时 alt 占位生效 */ })
                  Text(this.barRowIndent(row.depth) + row.node.name)
                    .fontSize(12).fontColor('#2B2B30').layoutWeight(1)
                    .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .width('100%').padding({ left: 6, right: 6, top: 5, bottom: 5 })
                .backgroundColor(this.bmPopupDropRowId === row.node.id ? '#EAF1FD' : Color.Transparent)
                .borderRadius(4)
                .onClick(() => {
                  this.barPopIndex = -1;
                  this.navigateTo(row.node.url, this.bookmarkFavicon(row.node), row.node.name);
                })
                .draggable(true)
                .allowDrop(['text/plain'])
                .onAreaChange((_old: Area, nw: Area) => {
                  this.bmRowRects.set('popup_' + row.node.id,
                    [this.bmPx(nw.globalPosition.y), this.bmPx(nw.height)]);
                })
                .onDragStart(() => {
                  // 若已有拖拽源（从主栏拖进展开的 popup 途中），绝不覆盖——否则「拖 A 变成移 B」
                  if (this.bmDragId.length === 0) { this.bmDragId = row.node.id; }
                  const info: DragItemInfo = { extraInfo: row.node.name };
                  return info;
                })
                .onDragEnter((event: DragEvent) => { this.bmUpdateRowDrop(row.node.id, event, 'popup'); })
                .onDragMove((event: DragEvent) => { this.bmUpdateRowDrop(row.node.id, event, 'popup'); })
                .onDragLeave(() => { if (this.bmPopupDropRowId === row.node.id) { this.bmClearRowDrop('popup'); } })
                .onDrop(() => { this.bmPopupDropOn(folder, row); })
                .bindContextMenu(this.bmBookmarkMenu(row.node), ResponseType.RightClick)
              }
              if (this.bmPopupDropRowId === row.node.id && this.bmPopupDropAfter) {
                Row() {
                  Circle().width(7).height(7).fill('#1A73E8')
                  Row().height(3).layoutWeight(1).backgroundColor('#1A73E8')
                  Circle().width(7).height(7).fill('#1A73E8')
                }
                .width('100%').height(9).flexShrink(0)
              }
            }
            .width('100%')
          }, (row: BookmarkBarRow) => 'row_' + row.node.id + '_' + row.depth)
          if (this.barRowsOf(folder).length === 0) {
            Text('（空文件夹）').fontSize(11).fontColor('#9A9AA0').padding(8)
          }
        }
      }
      .scrollable(ScrollDirection.Vertical)
      .constraintSize({ maxHeight: 320 })
    }
    .width(200)
    .padding({ top: 4, bottom: 4 })
    .backgroundColor(this.innerUi().BG)
    .border({ width: 1, color: '#DCDCE4', radius: 6 })
    .shadow({ radius: 10, color: '#33000000', offsetX: 0, offsetY: 3 })
  }

  /** 收藏弹窗：窄卡片，名称/网址可直接编辑，下面选保存位置 */
  @Builder
  bookmarkSavePicker() {
    Column() {
      Text('收藏到').fontSize(16).fontWeight(FontWeight.Medium).margin({ bottom: 10 })
      TextInput({ text: this.bmPendingTitle, placeholder: '书签名称' })
             .placeholderColor(this.innerUi().TEXT_3)
             .fontColor(this.innerUi().TEXT)
        .fontSize(13).height(36).margin({ bottom: 8 })
        .onChange((v: string) => { this.bmPendingTitle = v; })
      TextInput({ text: this.bmPendingUrl, placeholder: 'https://...' })
             .placeholderColor(this.innerUi().TEXT_3)
        .fontSize(12).height(36).margin({ bottom: 12 })
        .onChange((v: string) => { this.bmPendingUrl = v; })
      Text('保存位置').fontSize(12).fontColor('#8A8A8E').margin({ bottom: 6 })
      Scroll() {
        Column() {
          ForEach(this.bmFolderOptions(), (folder: BookmarkNode) => {
            Row({ space: 8 }) {
              Text(folder.id === '__root__' ? '📁' : '📂').fontSize(13)
              Text(folder.name).fontSize(13)
                .fontColor(folder.id === this.bmSaveTargetId ? '#174EA6' : '#1A1A1A')
                .layoutWeight(1)
              if (folder.id === this.bmSaveTargetId) {
                Text(Ico.check).fontFamily(Ico.FONT).fontSize(14).fontColor('#174EA6')
              }
            }
            .width('100%').padding({ left: 8, right: 8, top: 8, bottom: 8 })
            .backgroundColor(folder.id === this.bmSaveTargetId ? '#EAF1FD' : Color.Transparent)
            .borderRadius(6)
            .onClick(() => { this.bmSaveTargetId = folder.id; })
          }, (folder: BookmarkNode) => folder.id)
        }
      }
      .width('100%').height(150).scrollBar(BarState.Auto)
      Row({ space: 8 }) {
        TextInput({ text: this.bmFolderCreateName, placeholder: '新文件夹名称' })
               .placeholderColor(this.innerUi().TEXT_3)
          .fontSize(12).height(32).layoutWeight(1)
          .backgroundColor('#F7F8FA').border({ width: 1, color: '#D8DCE2', radius: 6 })
          .onChange((v: string) => { this.bmFolderCreateName = v; })
        Text('新建并选中').fontSize(12).fontColor('#2964D6').backgroundColor(this.innerUi().ACCENT_SOFT)
          .height(32).padding({ left: 10, right: 10 }).borderRadius(6).flexShrink(0)
          .onClick(() => { this.bmQuickCreateFolderForSave(); })
      }
      .width('100%').margin({ top: 8 })
      Row({ space: 10 }) {
        Button('取消').fontSize(13).backgroundColor(this.innerUi().CHIP).fontColor(this.innerUi().TEXT)
          .onClick(() => { this.bmShowSavePicker = false; })
        Button('保存').fontSize(13)
          .onClick(() => { this.bmConfirmSave(); })
      }
      .width('100%').justifyContent(FlexAlign.End).margin({ top: 12 })
    }
    .padding(16).backgroundColor(this.innerUi().BG)
    .borderRadius(12).border({ width: 1, color: '#D8D8DE' })
    .shadow({ radius: 14, color: '#44000000' })
    .width(340).constraintSize({ maxWidth: '86%' })
  }

  /** 通用新建文件夹弹窗：书签栏空白处右键 / 管理器右键均可复用 */
  @Builder
  folderCreateDialog() {
    Column() {
      Text('新建文件夹').fontSize(16).fontWeight(FontWeight.Medium).margin({ bottom: 12 })
      TextInput({ text: this.bmFolderCreateName, placeholder: '文件夹名称' })
             .placeholderColor(this.innerUi().TEXT_3)
        .fontSize(14).height(38).margin({ bottom: 16 })
        .onChange((v: string) => { this.bmFolderCreateName = v; })
      Row({ space: 12 }) {
        Button('取消').fontSize(13).backgroundColor(this.innerUi().CHIP).fontColor(this.innerUi().TEXT)
          .onClick(() => { this.bmShowFolderCreatePicker = false; })
        Button('创建').fontSize(13).onClick(() => { this.bmConfirmFolderCreate(); })
      }
      .width('100%').justifyContent(FlexAlign.End)
    }
    .padding(20).backgroundColor(this.innerUi().BG)
    .borderRadius(10).border({ width: 1, color: '#D8D8DE' })
    .shadow({ radius: 12, color: '#33000000' })
    .width(320)
  }

  /** 标签页右键菜单：固定/静音/复制网址/新窗口/关闭其他/关闭右侧，仿 Windows Chrome */
  @Builder
  tabContextMenu(tab: TabItem) {
    Menu() {
      MenuItem({ content: tab.pinned === true ? '取消固定' : '固定标签' })
        .onClick(() => { this.toggleTabPin(tab.id); })
      MenuItem({ content: tab.muted === true ? '取消静音' : '静音标签' })
        .onClick(() => { this.toggleTabMute(tab.id); })
      MenuItem({ content: '复制网址' })
        .onClick(() => { this.copyTabUrl(tab.id); })
      MenuItem({ content: '拆分到右侧' })
        .onClick(() => { this.startSplitView(tab); })
      MenuItem({ content: '在新窗口打开' })
        .onClick(() => { this.openTabInNewWindow(tab.id); })
      MenuItem({ content: '关闭其他标签' })
        .onClick(() => { this.closeOtherTabs(tab.id); })
      MenuItem({ content: '关闭右侧标签' })
        .onClick(() => { this.closeTabsToRight(tab.id); })
      MenuItem({ content: '关闭标签' })
        .onClick(() => { this.closeTab(tab.id); })
    }
    .width(180)
  }

  /** 书签栏右键菜单（链接 / 文件夹），仿 Windows 浏览器风格 */
  @Builder
  bmBookmarkMenu(node: BookmarkNode) {
    Menu() {
      if (node.kind === 'link') {
        MenuItem({ content: '在新标签页中打开' })
          .onClick(() => { this.bmCtxOpenNode(node, true); })
        MenuItem({ content: '在当前标签页中打开' })
          .onClick(() => { this.bmCtxOpenNode(node, false); })
        MenuItem({ content: '替换为当前网页' })
          .onClick(() => { this.bmCtxReplaceCurrent(node); })
      } else {
        MenuItem({ content: '在新标签页中打开全部' })
          .onClick(() => { this.bmCtxOpenNode(node, true); })
      }
      MenuItem({ content: node.kind === 'folder' ? '重命名…' : '修改…' })
        .onClick(() => { this.bmCtxEditNode(node); })
      MenuItem({ content: node.kind === 'link' ? '复制链接' : '复制名称' })
        .onClick(() => { this.bmCtxCopyNode(node); })
      MenuItem({ content: '添加到收藏夹（新网页）' })
        .onClick(() => { this.bmCtxAddPage(); })
      MenuItem({ content: '删除' })
        .onClick(() => { this.bmCtxDeleteNode(node); })
      MenuItem({ content: '打开书签管理器' })
        .onClick(() => { this.bmCtxOpenManager(); })
    }
    .width(200)
    .font({ size: 14 })
  }

  /** 书签栏空白处右键：在当前书签栏（根目录）新建文件夹 */
  @Builder
  bmBarBlankMenu() {
    Menu() {
      MenuItem({ content: '新建文件夹' })
        .onClick(() => { this.bmOpenFolderCreateDialog('__root__', false); })
      MenuItem({ content: '打开书签管理器' })
        .onClick(() => { this.openFeatureTab('bookmarks'); })
    }
    .width(180)
    .font({ size: 14 })
  }

  /** 书签管理器右键菜单：Chrome 式编辑/剪切/复制/粘贴 + 打开方式 */
  @Builder
  bmManagerMenu(node: BookmarkNode) {
    Menu() {
      MenuItem({ content: node.kind === 'folder' ? '重命名' : '修改' })
        .onClick(() => { this.bmCtxEditNode(node); })
      MenuItem({ content: '删除' })
        .onClick(() => { this.bmCtxDeleteNode(node); })
      MenuItem({ content: '剪切' })
        .onClick(() => { this.bmCtxCutNode(node); })
      MenuItem({ content: '复制' })
        .onClick(() => { this.bmCtxCopyBookmarkNode(node); })
      MenuItem({ content: '粘贴' })
        .onClick(() => { this.bmPasteBookmark(); })
      if (node.kind === 'link') {
        MenuItem({ content: '在新的无痕窗口中打开' })
          .onClick(() => { this.bmCtxOpenIncognito(node); })
        MenuItem({ content: '在拆分视图中打开' })
          .onClick(() => { this.bmCtxOpenInSplit(node); })
        MenuItem({ content: '在新标签页中打开' })
          .onClick(() => { this.bmCtxOpenNode(node, true); })
        MenuItem({ content: '在新窗口中打开' })
          .onClick(() => { this.bmCtxOpenNewWindow(node); })
      } else {
        MenuItem({ content: '在新标签页中打开全部' })
          .onClick(() => { this.bmCtxOpenNode(node, true); })
      }
      if (!this.bmInRoot(node.id)) {
        MenuItem({ content: '移到根目录' })
          .onClick(() => { this.bmMoveTo(node.id, '__root__'); })
      }
    }
    .width(214)
    .font({ size: 14 })
  }

  /** Chrome 式插入分割线：一条蓝色竖线 + 上下圆点，撑满书签栏内容高度，拖到哪就插到哪 */
  /** 书签栏/垂直列表通用插入线：对齐标签拖拽的蓝色分割线（3vp 粗实心 + 两端圆点），拖到哪就插到哪 */
  @Builder
  bmInsertLine(show: boolean) {
    Column() {
      Circle().width(7).height(7).fill('#1A73E8')
      Column()
        .width(3)
        .layoutWeight(1)
        .backgroundColor('#1A73E8')
      Circle().width(7).height(7).fill('#1A73E8')
    }
    .width(show ? 9 : 0)
    .height(38)
    .margin({ left: show ? 2 : 0, right: show ? 2 : 0 })
    .visibility(show ? Visibility.Visible : Visibility.None)
  }

  /** 垂直列表（下拉/管理器）横向插入线：撑满行宽的蓝色分割线 + 两端圆点 */
  @Builder
  bmRowDropLine(show: boolean) {
    Row() {
      Circle().width(7).height(7).fill('#1A73E8')
      Row()
        .height(3)
        .layoutWeight(1)
        .backgroundColor('#1A73E8')
      Circle().width(7).height(7).fill('#1A73E8')
    }
    .width('100%')
    .height(show ? 9 : 0)
    .margin({ top: show ? 1 : 0, bottom: show ? 1 : 0 })
    .visibility(show ? Visibility.Visible : Visibility.None)
  }

  @Builder
  bookmarkBar() {
    Scroll() {
      Row({ space: 2 }) {
        // 根目录项：位置 0，是插入线的第一候选位
        // v2.73.1：必须内联 if 直接读 @State——@Builder 传 boolean 在 ForEach 里按值传递，
        // 状态变化不会重绘内部，导致分割线永远不显示（标签页蓝线正是内联写法才有效）。
        if (this.bmBarInsertIndex === 0) {
          Column().width(2).height(34).backgroundColor(this.isDarkAppearance() ? '#E8EAED' : '#202124')
            .borderRadius(1).margin({ left: 1, right: 1 }).flexShrink(0)
        }
        Row({ space: 4 }) {
          Text(Ico.folder).fontFamily(Ico.FONT).fontSize(13).fontColor(this.chromeUi().ACCENT)
          Text('全部书签').fontSize(13).fontColor(this.innerUi().ACCENT)
        }
        .padding({ left: 10, right: 10, top: 7, bottom: 7 })
        .backgroundColor(this.bmBarDropTargetId === '__root__' ? '#3C4043' : (this.isDarkAppearance() ? '#394457' : '#E9F0FD'))
        .borderRadius(6)
        .onClick(() => { this.openFeatureTab('bookmarks'); })
        .allowDrop(['text/plain'])
        .onAreaChange((_old: Area, nw: Area) => {
          this.bmBarRects.set('bar_0',
            [this.bmPx(nw.globalPosition.x), this.bmPx(nw.width)]);
        })
        .onDragEnter((event: DragEvent) => {
          this.bmBarDropTargetId = '__root__';
          this.bmUpdateBarInsert(0, event);
        })
        .onDragMove((event: DragEvent) => { this.bmUpdateBarInsert(0, event); })
        .onDragLeave(() => {
          if (this.bmBarDropTargetId === '__root__') { this.bmBarDropTargetId = ''; }
        })
        .onDrop(() => { this.bmBarDropToRoot(); })

        ForEach(this.bookmarkTree, (node: BookmarkNode, idx: number) => {
          Row({ space: 2 }) {
            if (this.bmBarInsertIndex === idx + 1) {
              Column().width(2).height(34).backgroundColor(this.isDarkAppearance() ? '#E8EAED' : '#202124')
                .borderRadius(1).margin({ left: 1, right: 1 }).flexShrink(0)
            }
            if (node.kind === 'folder') {
              Row({ space: 5 }) {
                Text(Ico.folder).fontFamily(Ico.FONT).fontSize(14).fontColor(this.chromeUi().GOLD)
                Text(node.name).fontSize(13).fontColor(this.innerUi().TEXT)
                  .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  .constraintSize({ maxWidth: 130 })
              }
              .padding({ left: 10, right: 10, top: 7, bottom: 7 })
              .borderRadius(6)
              // v2.74：拖到文件夹本体=移入（整块高亮）；拖到它旁边缝隙=竖线插入排序
              .backgroundColor(this.bmBarDropTargetId === node.id ? '#4A3F63' : (this.isDarkAppearance() ? '#35363A' : '#F0ECFA'))
              .onClick(() => {
                this.barPopIndex = this.barPopIndex === idx ? -1 : idx;
              })
              .draggable(true)
              .allowDrop(['text/plain'])
              .onAreaChange((_old: Area, nw: Area) => {
                this.bmBarRects.set('bar_' + (idx + 1).toString(),
                  [this.bmPx(nw.globalPosition.x), this.bmPx(nw.width)]);
              })
              .onDragStart(() => {
                this.bmDragId = node.id;
                const info: DragItemInfo = { extraInfo: node.name };
                return info;
              })
              .onDragEnter((event: DragEvent) => {
                // Chromium 三段式：左边缘插前/中段进文件夹(不画线+悬停展开)/右边缘插后
                this.bmBarDropTargetId = node.id;
                this.bmUpdateBarInsert(idx + 1, event, true);
                if (this.bmBarInsertIndex === -1) {
                  this.bmScheduleHoverExpand(idx, node.id);
                } else {
                  this.bmCancelHoverExpand();
                }
              })
              .onDragMove((event: DragEvent) => {
                this.bmUpdateBarInsert(idx + 1, event, true);
                if (this.bmBarInsertIndex === -1) {
                  this.bmScheduleHoverExpand(idx, node.id);
                } else {
                  this.bmCancelHoverExpand();
                }
              })
              .onDragLeave(() => {
                if (this.bmBarDropTargetId === node.id) { this.bmBarDropTargetId = ''; }
                this.bmCancelHoverExpand();
              })
              .onDrop((event: DragEvent) => { this.bmBarDropOn(node, idx, event); })
              .bindContextMenu(this.bmBookmarkMenu(node), ResponseType.RightClick)
              .bindPopup(this.barPopIndex === idx, {
                builder: this.bookmarkFolderPopup(node),
                placement: Placement.Bottom,
                enableArrow: false,
                mask: false,
                onStateChange: (e) => {
                  if (!e.isVisible && this.barPopIndex === idx) { this.barPopIndex = -1; }
                }
              })
            } else {
              Row({ space: 5 }) {
                Image(this.bookmarkFavicon(node))
                  .width(18).height(18).borderRadius(3)
                  .alt('★')
                  .onError(() => { this.markSiteIconFailed(node.url, this.bookmarkFavicon(node)); })
                Text(node.name).fontSize(13).fontColor(this.innerUi().TEXT)
                  .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  .constraintSize({ maxWidth: 130 })
              }
              .padding({ left: 10, right: 10, top: 7, bottom: 7 })
              .borderRadius(6)
              .backgroundColor(this.bmBarDropTargetId === node.id ? '#394457' : (this.isDarkAppearance() ? '#35363A' : '#F2F2F6'))
              .onClick(() => { this.navigateTo(node.url, this.bookmarkFavicon(node), node.name); })
              .draggable(true)
              .allowDrop(['text/plain'])
              .onAreaChange((_old: Area, nw: Area) => {
                this.bmBarRects.set('bar_' + (idx + 1).toString(),
                  [this.bmPx(nw.globalPosition.x), this.bmPx(nw.width)]);
              })
              .onDragStart(() => {
                this.bmDragId = node.id;
                const info: DragItemInfo = { extraInfo: node.name };
                return info;
              })
              .onDragEnter((event: DragEvent) => {
                this.bmBarDropTargetId = node.id;
                // 按左右半画蓝色定位线
                this.bmUpdateBarInsert(idx + 1, event);
              })
              .onDragMove((event: DragEvent) => { this.bmUpdateBarInsert(idx + 1, event); })
              .onDragLeave(() => {
                if (this.bmBarDropTargetId === node.id) { this.bmBarDropTargetId = ''; }
              })
              .onDrop((event: DragEvent) => { this.bmBarDropOn(node, idx, event); })
              .bindContextMenu(this.bmBookmarkMenu(node), ResponseType.RightClick)
            }
          }
        }, (node: BookmarkNode) => 'bar_' + node.id + '_' + this.bmRevision)
        // 末尾定位线：插到书签栏最后
        if (this.bmBarInsertIndex === this.bookmarkTree.length + 1) {
          Column().width(2).height(34).backgroundColor(this.isDarkAppearance() ? '#E8EAED' : '#202124')
            .borderRadius(1).margin({ left: 1, right: 1 }).flexShrink(0)
        }
      }
      .padding({ left: 8, right: 8 })
    }
    .scrollable(ScrollDirection.Horizontal)
    .height(44)
    .width('100%')
    .backgroundColor(this.uiTheme().toolbar)
    .border({ width: { bottom: 1 }, color: this.uiTheme().topSeparator })
    // v2.62.1：右键入口挂在整条书签栏上，空白处任意位置都能新建文件夹；
    // 书签项自身仍绑定各自的右键菜单，优先于这里。
    .bindContextMenu(this.bmBarBlankMenu(), ResponseType.RightClick)
  }

  /**
   * 标签滚动区宽度 = 窗口总宽 - 窗口三键(150)。
   * 新建 + 按钮放回标签列表末尾跟随标签（恢复图二原样式），不再有常驻箭头区。
   * onAreaChange 挂在外层整条标题栏测宽，Scroll 用 layoutWeight 吃掉剩余空间，
   * 三键自然顶到最右，不会留白。
   */
  private tabViewportWidth(): number {
    // 138 = 窗口三键(46×3)，42 = 左侧拖动把手(16) + 布局切换按钮(26)
    return Math.max(120, this.tabBarWidth - 180);
  }

  /** Chrome 固定标签只留图标的窄槽宽 */
  private pinnedTabWidth(): number { return 40; }

  /**
   * Chrome 式标签槽位宽度——普通标签少时用自然宽度(190)，标签增多时自动等分压缩，
   * 压到最小 88 后才真正滚动。固定标签(pinned)单独用窄槽宽，不参与等分。
   * 关键：标签 Row 宽度、tabContentWidth、滚动步进都走同一套函数，才不会滚不到头。
   */
  private tabNormalSlotWidth(): number {
    const pinned: number = this.tabs.filter((t: TabItem) => t.pinned === true).length;
    const n: number = Math.max(1, this.tabs.length - pinned);
    // 34=末尾新建按钮，20=尾部拖动区最小保留，(tabs.length-1)*6=标签间距
    const avail: number = this.tabViewportWidth() - 34 - 20 -
      (this.tabs.length - 1) * 6 - pinned * this.pinnedTabWidth();
    return Math.max(88, Math.min(190, Math.floor(avail / n)));
  }

  /** 单个标签的实际槽宽：固定标签窄、普通标签等分 */
  private tabSlotWidth(tab?: TabItem): number {
    if (tab && tab.pinned === true) { return this.pinnedTabWidth(); }
    return this.tabNormalSlotWidth();
  }

  /** 标题最大宽度 = 槽宽 - 图标16 - 关闭20 - 水平内边距22 - 两处间距16 */
  private tabTitleMaxWidth(tab?: TabItem): number {
    const slot: number = this.tabSlotWidth(tab);
    if (tab && tab.pinned === true) { return 0; }
    return Math.max(20, slot - 74);
  }

  private tabContentWidth(): number {
    const n: number = Math.max(1, this.tabs.length);
    let sum: number = 0;
    for (const t of this.tabs) { sum += this.tabSlotWidth(t); }
    const natural: number = sum + (n - 1) * 6 + 34 + 20;
    return Math.max(this.tabViewportWidth(), natural);
  }

  /** 第 idx 个标签左边缘相对标签内容起点的偏移，供滚动定位与落点换算共用 */
  private tabOffsetAt(idx: number): number {
    let x: number = 0;
    for (let i: number = 0; i < idx && i < this.tabs.length; i++) {
      x += this.tabSlotWidth(this.tabs[i]) + 6;
    }
    return x;
  }

  /**
   * 最大化标签拖拽落点：对齐 Chrome TabContainer::GetDropIndex 的四分区规则。
   * 左右各 1/4 是"插到缝隙"（蓝色线落在相邻标签之间），中间 1/2 是"占位替换"
   * （拖来的标签占据该位置）。三者最终都落到同一个数组插入点，但指示线的位置不同。
   */
  private tabUpdateDropIndex(event: DragEvent): void {
    let x: number = 0;
    try { x = event.getDisplayX(); } catch (e) { x = event.getWindowX(); }
    let index: number = this.tabs.length;
    let marker: number = -1;
    let markerAfter: boolean = false;
    for (let i: number = 0; i < this.tabs.length; i++) {
      const tab: TabItem = this.tabs[i];
      const rect: number[] | undefined = this.tabAreaRects.get(tab.id);
      if (!rect || rect.length < 4 || rect[2] <= 0) { continue; }
      if (x >= rect[0] && x <= rect[0] + rect[2]) {
        const quarter: number = rect[2] / 4;
        if (x >= rect[0] + rect[2] - quarter) {
          index = i + 1; marker = i; markerAfter = true;
        } else if (x < rect[0] + quarter) {
          index = i; marker = i; markerAfter = false;
        } else {
          // 中间 1/2：占位替换，指示线贴在该标签左缘，插入点仍是 i。
          index = i; marker = i; markerAfter = false;
        }
        break;
      }
    }
    this.tabDropIndex = Math.max(0, Math.min(this.tabs.length, index));
    this.tabDropMarker = marker;
    this.tabDropMarkerAfter = markerAfter;
  }

  private resetTabDrag(): void {
    this.tabDragId = -1;
    this.tabDropIndex = -1;
    this.tabDropMarker = -1;
    this.tabDropMarkerAfter = false;
  }

  /** 只改标签数组顺序，不碰 controller / Web，页面不会重载 */
  private finishTabDrag(): void {
    const sourceId: number = this.tabDragId;
    const targetIndex: number = this.tabDropIndex;
    this.resetTabDrag();
    if (sourceId < 0 || targetIndex < 0) { return; }
    const from: number = this.tabs.findIndex((t: TabItem) => t.id === sourceId);
    if (from < 0 || from === targetIndex || targetIndex > this.tabs.length) { return; }
    const copy: TabItem[] = this.tabs.slice();
    const moved: TabItem = copy[from];
    copy.splice(from, 1);
    copy.splice(targetIndex, 0, moved);
    this.tabs = copy;
    this.persistSession();
  }

  /** 左右箭头按钮：按当前滚动位置平移，clamp 防止越界。 */
  private scrollTabsBy(delta: number): void {
    const max: number = Math.max(0, this.tabContentWidth() - this.tabViewportWidth());
    const x: number = Math.max(0, Math.min(max, this.tabScrollX + delta));
    this.tabScrollX = x;
    const opt: ScrollOptions = { xOffset: x, yOffset: 0 };
    try { this.tabScroller.scrollTo(opt); } catch (e) { /* 布局尚未完成时忽略 */ }
  }

  /**
   * 对齐 Chromium TabStrip::ScrollTabToVisible：仅在当前标签未完整可见时做最小幅度平移，
   * 并带平滑动画；已可见（含首尾循环回到已可见标签）时不产生任何位移，
   * 避免循环切标签时整条标签栏突然「顶一下」。
   */
  private scrollActiveTabIntoView(): void {
    const idx: number = this.tabs.findIndex((t: TabItem) => t.id === this.activeTabId);
    if (idx < 0) { return; }
    const left: number = this.tabOffsetAt(idx);
    const width: number = this.tabSlotWidth(this.tabs[idx]);
    const viewport: number = this.tabViewportWidth();
    const max: number = Math.max(0, this.tabContentWidth() - viewport);
    const cur: number = Math.max(0, Math.min(max, this.tabScrollX));
    const margin: number = 10;
    let target: number = cur;
    if (left < cur + margin) {
      target = Math.max(0, left - margin);
    } else if (left + width > cur + viewport - margin) {
      target = Math.min(max, left + width - viewport + margin);
    }
    if (Math.abs(target - cur) < 1) { return; }
    this.tabScrollX = target;
    const opt: ScrollOptions = {
      xOffset: target, yOffset: 0,
      animation: { duration: 180, curve: Curve.EaseOut }
    };
    try { this.tabScroller.scrollTo(opt); } catch (e) { /* 布局尚未完成时忽略 */ }
  }

  /** 自绘标题栏拖动（逆向观星 v1.5.5 同款）：Down 只标记，Move 才真正启动窗口移动。 */
  private onDragTouch(event: TouchEvent): void {
    if (event.type === TouchType.Down) {
      // 只在还原态、且点在空白拖动区时标记；最大化窗口不能移动。
      this.stripDragging = !this.isWindowMaximized;
      return;
    }
    if (event.type === TouchType.Move) {
      if (!this.stripDragging) { return; }
      this.stripDragging = false; // 一次手势只启动一次，后续 Move 交给窗口管理器接管
      this.startWindowDrag();
      return;
    }
    if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
      this.stripDragging = false;
    }
  }

  /**
   * 调用系统窗口拖动：window.getLastWindow(ctx).startMoving()。
   * SDK 明确：自由窗口(FLOATING)模式下对主窗口有效；只有窗口以 floating 模式启动
   * （module.json5 的 supportWindowMode）才生效——这正是观星能拖、我之前不能拖的分水岭。
   * 官方文档允许在 TouchType.Move（Down 已触发过）里调用，观星就是这么做的。
   */
  private startWindowDrag(): void {
    const ctx: common.UIAbilityContext | undefined = this.context;
    if (!ctx || this.isWindowMaximized) { return; }
    window.getLastWindow(ctx).then((win: window.Window) => {
      const p: Promise<void> = win.startMoving();
      p.catch((e: Error) => {
        const code: number = (e as BusinessError).code;
        console.warn(`[drag] startMoving rejected code=${code}: ${JSON.stringify(e)}`);
        if (!this.dragErrorShown) {
          this.dragErrorShown = true;
          promptAction.showToast({
            message: `系统拖动不可用(${code})：窗口需以自由窗口模式启动`,
            duration: 2500
          });
        }
      });
    }).catch((e: Error) => {
      console.warn(`[drag] getLastWindow failed: ${JSON.stringify(e)}`);
    });
  }

  /** 标签栏左上角布局切换：水平标签 ⇄ 垂直标签，和 Edge 的位置一致。 */
  private toggleTabLayout(): void {
    this.settings.verticalTabs = !this.settings.verticalTabs;
    this.applySettings();
  }

  /** 标签悬停预览：350ms 后才显示，鼠标快速划过不闪卡片。 */
  private showTabPreview(id: number): void {
    if (this.hoverPreviewTimer >= 0) { clearTimeout(this.hoverPreviewTimer); }
    this.hoverPreviewReady = false;
    this.previewPixelMap = undefined;
    this.hoverPreviewTimer = setTimeout(() => {
      const tab: TabItem | undefined = this.tabs.find((t: TabItem) => t.id === id);
      if (!tab) { return; }
      this.hoverPreviewTabId = id;
      // 卡片锚到当前标签：读该标签 onAreaChange 记下的屏幕矩形。
      const rect: number[] | undefined = this.tabAreaRects.get(id);
      const cardW: number = 280;
      let x: number = this.settings.verticalTabs
        ? (this.settings.foldedVerticalTabs ? 50 : 196)
        : (rect ? rect[0] : 14);
      let y: number = this.settings.verticalTabs
        ? (rect ? rect[1] : 100)
        : 47;
      const maxX: number = Math.max(4, this.webAreaWidth - cardW - 8);
      if (!this.settings.verticalTabs) { x = Math.min(Math.max(x, 4), maxX); }
      this.previewCardX = x;
      this.previewCardY = y;
      // Chromium TabHoverCardBubbleView：有缓存缩略图立即展示；没有就只显示标题+网址，
      // 不展示「正在生成页面预览…」占位文案，也绝不画假的骨架示意。
      this.previewPixelMap = this.tabThumbnails.get(id);
      this.hoverPreviewReady = true;
      if (this.previewPixelMap === undefined && !tab.home && tab.feature.length === 0 && tab.url.length > 0) {
        this.captureTabThumbnail(tab);
      }
    }, 350);
  }

  private hideTabPreview(id: number): void {
    if (this.hoverPreviewTimer >= 0) {
      clearTimeout(this.hoverPreviewTimer);
      this.hoverPreviewTimer = -1;
    }
    if (this.hoverPreviewTabId === id) {
      this.hoverPreviewTabId = -1;
      this.hoverPreviewReady = false;
      this.previewPixelMap = undefined; // 缓存仍保留在 tabThumbnails，不随卡片关闭释放
      this.previewSnapshotId++; // 作废在途的异步快照，避免切标签后旧图覆盖新图
    }
  }

  private previewTab(): TabItem | undefined {
    return this.tabs.find((t: TabItem) => t.id === this.hoverPreviewTabId);
  }

  /** 关闭标签时释放其缩略图缓存，避免 PixelMap 泄漏。 */
  private releaseTabThumbnail(id: number): void {
    if (this.hoverPreviewTabId === id) {
      this.hoverPreviewTabId = -1;
      this.hoverPreviewReady = false;
      this.previewPixelMap = undefined;
    }
    const old: image.PixelMap | undefined = this.tabThumbnails.get(id);
    this.tabThumbnails.delete(id);
    this.tabThumbSeq.delete(id);
    if (old) { try { old.release(); } catch (e) { /* ignore */ } }
  }

  /**
   * 对齐 Chromium ThumbnailTabHelper / TabRendererData.thumbnail：
   * 在标签仍可见时抓取最近一帧并缓存，悬停卡片直接读缓存，彻底消除 hover 才抓图的等待。
   * 网页用 webPageSnapshot（100%×100% 完整视口）；起始页/功能页用 componentSnapshot
   * 抓真实 UI 内容，取代原先手绘的假骨架缩略图。
   */
  /**
   * PDF 由 ArkWeb 插件异步渲染首帧，onPageEnd 当刻往往是空白帧；
   * 按 Chromium ThumbnailTabHelper 的「页面稳定后补抓」策略，分几次重试预缓存，
   * 让 PDF 标签与普通网页一样悬停即显（不再等 hover 时才抓图）。
   */
  private schedulePdfThumbnail(tab: TabItem): void {
    if (!this.isPdfTab(tab)) { return; }
    const delays: number[] = [150, 450, 900, 1600];
    for (const d of delays) {
      setTimeout(() => {
        if (this.tabThumbnails.has(tab.id)) { return; }
        const cur: TabItem | undefined = this.tabs.find((t: TabItem) => t.id === tab.id);
        if (cur && !cur.home && cur.feature.length === 0) { this.captureTabThumbnail(cur); }
      }, d);
    }
  }

  /** 判断是否为 PDF 文档标签（PDF 由 ArkWeb 插件渲染，webPageSnapshot 会返回全黑帧） */
  private isPdfTab(tab: TabItem): boolean {
    const clean: string = tab.url.split('#')[0].split('?')[0].toLowerCase();
    return clean.endsWith('.pdf') || tab.title.toLowerCase().endsWith('.pdf');
  }

  /** 检测快照是否为全黑/空白帧（PDF 插件 surface 的典型表现），避免预览卡片发黑 */
  private isBlankSnapshot(pm: image.PixelMap): boolean {
    try {
      const bytes: number = pm.getPixelBytesNumber();
      if (bytes <= 0) { return true; }
      if (bytes > 8 * 1024 * 1024) { return false; }
      const buf: ArrayBuffer = new ArrayBuffer(bytes);
      pm.readPixelsToBufferSync(buf);
      const arr: Uint8Array = new Uint8Array(buf);
      const step: number = Math.max(4, Math.floor(arr.length / 400 / 4) * 4);
      let minLum: number = 255;
      let maxLum: number = 0;
      let colorful: number = 0;
      for (let i: number = 0; i + 2 < arr.length; i += step) {
        const lum: number = (arr[i] * 3 + arr[i + 1] * 6 + arr[i + 2]) / 10;
        if (lum < minLum) { minLum = lum; }
        if (lum > maxLum) { maxLum = lum; }
        if (arr[i] > 24 || arr[i + 1] > 24 || arr[i + 2] > 24) { colorful++; }
      }
      // 全黑（PDF 插件 surface）或纯色无内容帧都不可用作预览
      return colorful < 3 || maxLum - minLum < 12;
    } catch (e) {
      return false;
    }
  }

  private captureTabThumbnail(tab: TabItem): void {
    if (!tab || !this.tabs.some((t: TabItem) => t.id === tab.id)) { return; }
    const isWeb: boolean = !tab.home && tab.feature.length === 0 && tab.url.length > 0;
    if (!isWeb && !tab.home && tab.feature.length === 0) { return; }
    const seq: number = (this.tabThumbSeq.get(tab.id) ?? 0) + 1;
    this.tabThumbSeq.set(tab.id, seq);
    const assign = (pm: image.PixelMap): void => {
      if (!pm) { return; }
      if (this.isBlankSnapshot(pm) || seq !== this.tabThumbSeq.get(tab.id) ||
          !this.tabs.some((t: TabItem) => t.id === tab.id)) {
        try { pm.release(); } catch (e) { /* ignore */ }
        return;
      }
      const old: image.PixelMap | undefined = this.tabThumbnails.get(tab.id);
      this.tabThumbnails.set(tab.id, pm);
      if (this.hoverPreviewTabId === tab.id && this.hoverPreviewReady) {
        this.previewPixelMap = pm;
      }
      if (old && old !== pm) { try { old.release(); } catch (e) { /* ignore */ } }
    };
    try {
      if (isWeb && !this.isPdfTab(tab)) {
        // v2.46：size 传纯数字时单位是 vp，内核会按小视口重新渲染只截左上角；
        // 100%×100% 表示按 Web 当前完整视口渲染，再由 ImageFit.Contain 等比缩放。
        const info: webview.SnapshotInfo = {
          id: 'khThumb' + tab.id.toString() + '_' + seq.toString(),
          size: { width: '100%', height: '100%' }
        };
        tab.controller.webPageSnapshot(info, (err: BusinessError, result: webview.SnapshotResult) => {
          if (err && err.code) { return; }
          if (!result || !result.status || !result.imagePixelMap) { return; }
          assign(result.imagePixelMap);
        });
      } else {
        // 起始页/内部页，以及 PDF 插件页：尝试组件级快照；
        // 若仍为全黑则释放，由 tabPreviewCard 展示 PDF 文档卡片而不是黑色方块。
        componentSnapshot.get('khTabPane_' + tab.id.toString())
          .then((pm: image.PixelMap) => { assign(pm); })
          .catch(() => { /* 组件尚未渲染时静默，等待下次激活补抓 */ });
      }
    } catch (e) { /* 快照失败不阻塞标签交互 */ }
  }

  /**
   * 标签中键/右键关闭：对齐 Chromium TabStripRegionView::OnMousePressed。
   * 兼容 ArkUI 两种上报形态：Press 事件 button=Middle，或 button=None 且 pressedButtons 含 Middle；
   * 同时接受 Press/Release 并以 250ms 去重，避免父子节点冒泡或两次动作重复关闭。
   */
  private handleTabMouse(event: MouseEvent, tabId: number): void {
    if (event.action !== MouseAction.Press && event.action !== MouseAction.Release) { return; }
    const pressed: MouseButton[] | undefined = event.pressedButtons;
    const hasMiddle: boolean = event.button === MouseButton.Middle ||
      (pressed !== undefined && pressed.indexOf(MouseButton.Middle) >= 0);
    const hasRight: boolean = event.button === MouseButton.Right ||
      (pressed !== undefined && pressed.indexOf(MouseButton.Right) >= 0);
    if (hasMiddle && this.settings.middleClickCloseTab) {
      const now: number = Date.now();
      if (now - this.tabMiddleCloseAt < 250) { return; }
      this.tabMiddleCloseAt = now;
      this.closeTab(tabId);
      event.stopPropagation();
    } else if (hasRight && this.settings.rightClickCloseTab && event.action === MouseAction.Press) {
      this.closeTab(tabId);
      event.stopPropagation();
    }
  }

  @Builder
  tabBar() {
    // Windows 浏览器式标题条：标签页居左，三键固定在最右且同一行。
    // 系统原生标题栏已在 EntryAbility 用 setWindowDecorVisible(false) 关闭。
    Row() {
      // 拖动把手：还原态窗口可在此处按住拖动，既不占用标签也不抢按钮点击。
      Row()
        .width(16).height(this.tabBarHeight)
        .border({ width: { bottom: 1 }, color: this.uiTheme().topSeparator })
        .onTouch((event: TouchEvent) => { this.onDragTouch(event); })
        .onAxisEvent((event: AxisEvent) => { this.forwardTabWheel(event); })

      // 水平 / 垂直标签布局切换按钮，常驻在标签栏最左侧。
      // hover 要有背景色反馈 + bindPopup 文案，和主工具栏按钮保持同一手感。
      Text(this.settings.verticalTabs ? '▤' : '▥')
        .fontSize(16)
        .fontColor(this.uiTheme().inactiveFg)
        .width(26).height(32).textAlign(TextAlign.Center)
        .borderRadius(6)
        .backgroundColor(this.navBtnHover === 'tabLayout'
          ? this.uiTheme().inactiveHoverBg : Color.Transparent)
        .border({ width: { bottom: 1 }, color: this.uiTheme().topSeparator })
        .animation({ duration: 120, curve: Curve.EaseInOut })
        .onHover((v: boolean) => {
          this.navBtnHover = v ? 'tabLayout' : '';
          this.hoverTip = v ? (this.settings.verticalTabs ? '切换为水平标签' : '切换为垂直标签') : '';
        })
        .bindPopup(this.navBtnHover === 'tabLayout', {
          message: this.hoverTip, placement: Placement.Bottom, mask: false, enableArrow: false
        })
        .onClick(() => { this.toggleTabLayout(); })
        .onAxisEvent((event: AxisEvent) => { this.forwardTabWheel(event); })

      // 标签搜索按钮（对齐 Turbo/Chrome「显示『标签搜索』按钮」）
      if (this.settings.tabSearchButton) {
        Text(Ico.search).fontFamily(Ico.FONT).fontSize(14)
          .fontColor(this.tabSearchOpen ? this.chromeUi().ACCENT : this.uiTheme().inactiveFg)
          .width(26).height(32).textAlign(TextAlign.Center)
          .borderRadius(6)
          .backgroundColor(this.tabSearchOpen || this.navBtnHover === 'tabSearch'
            ? this.uiTheme().inactiveHoverBg : Color.Transparent)
          .border({ width: { bottom: 1 }, color: this.uiTheme().topSeparator })
          .onHover((v: boolean) => {
            this.navBtnHover = v ? 'tabSearch' : '';
            this.hoverTip = v ? '搜索标签' : '';
          })
          .bindPopup(this.navBtnHover === 'tabSearch' && !this.tabSearchOpen, {
            message: this.hoverTip, placement: Placement.Bottom, mask: false, enableArrow: false
          })
          .onClick(() => { this.tabSearchOpen = !this.tabSearchOpen; })
          .onAxisEvent((event: AxisEvent) => { this.forwardTabWheel(event); })
      }

      // 垂直标签模式下标签移到左侧竖条，这里只保留窗口三键，避免两套标签。
      if (!this.settings.verticalTabs) {
      Scroll(this.tabScroller) {
        Row({ space: 6 }) {
          ForEach(this.tabs, (tab: TabItem, idx: number) => {
            // Chrome 式落点线：左 1/4 和中段贴标签左缘，右 1/4 贴标签右缘。
            // 中性深灰细线，不再用蓝色；marker<0 时用 tabDropIndex 兜底（刚开始拖动）。
            if (this.isWindowMaximized && this.tabDragId >= 0 &&
                ((this.tabDropMarker >= 0 &&
                  ((this.tabDropMarker === idx && !this.tabDropMarkerAfter) ||
                   (this.tabDropMarker === idx - 1 && this.tabDropMarkerAfter))) ||
                 (this.tabDropMarker < 0 && this.tabDropIndex === idx))) {
              Row().width(2).height(28).backgroundColor(this.isDarkAppearance() ? '#E8EAED' : '#3C4043')
                .borderRadius(1).flexShrink(0)
            }
            Row({ space: 8 }) {
              // 轴事件按 Begin 命中组件派发且默认不冒泡：所有非交互子节点设为 None，
              // 让光标落在图标/标题/空白任意位置都由标签 Row 统一接管 onAxisEvent，
              // 避免「只有部分标签能滚轮切换」的命中目标差异。
              if (this.tabIconSrc(tab).length > 0) {
                Image(this.tabIconSrc(tab))
                  .width(16).height(16).borderRadius(3).alt('◉')
                  .hitTestBehavior(HitTestMode.None)
              } else {
                if (tab.home) {
                  Text('⌂').fontSize(15)
                    .fontColor(tab.id === this.activeTabId
                      ? this.uiTheme().activeFg : this.uiTheme().inactiveFg)
                    .hitTestBehavior(HitTestMode.None)
                } else if (tab.feature.length > 0) {
                  Text(this.featureGlyph(tab.feature)).fontFamily(Ico.FONT).fontSize(13)
                    .fontColor(tab.id === this.activeTabId
                      ? this.uiTheme().activeFg : this.uiTheme().inactiveFg)
                    .hitTestBehavior(HitTestMode.None)
                } else {
                  Text('◉').fontSize(15)
                    .fontColor(tab.id === this.activeTabId
                      ? this.uiTheme().activeFg : this.uiTheme().inactiveFg)
                    .hitTestBehavior(HitTestMode.None)
                }
              }
              if (tab.muted === true) {
                Text(Ico.mute).fontFamily(Ico.FONT).fontSize(11)
                  .hitTestBehavior(HitTestMode.None)
              }
              Text(tab.title)
                .fontSize(15)
                .fontWeight(tab.id === this.activeTabId ? FontWeight.Medium : FontWeight.Normal)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
                .constraintSize({ maxWidth: this.tabTitleMaxWidth(tab) })
                .fontColor(tab.id === this.activeTabId
                  ? this.uiTheme().activeFg : this.uiTheme().inactiveFg)
                .hitTestBehavior(HitTestMode.None);
              // v2.72.3：撑开标题与关闭按钮之间的空隙，把关闭按钮顶到标签末尾。
              // 之前没有这个占位，图标+标题+关闭按钮整体靠左挤，短标题时关闭按钮右边
              // 空出一截（用户反馈「关闭按钮不在末尾，后面还有一截」）。Blank 吃掉剩余宽度，
              // 标题仍受 maxWidth 限制、超长照常省略。
              Blank().hitTestBehavior(HitTestMode.None);
              // 固定标签不显示关闭按钮（仿 Chrome）
              // v2.59：关闭按钮加 hover 圆形底色 + 深色反馈（之前完全没有鼠标反馈）
              if (tab.pinned !== true) {
                Stack() {
                  Text(Ico.close).fontFamily(Ico.FONT)
                    .fontSize(15)
                    .fontColor(this.tabCloseHoverId === tab.id
                      ? this.uiTheme().activeFg : this.uiTheme().inactiveFg)
                    .hitTestBehavior(HitTestMode.None)
                }
                .width(20).height(20).borderRadius(10)
                .backgroundColor(this.tabCloseHoverId === tab.id
                  ? this.uiTheme().inactiveHoverBg : Color.Transparent)
                .animation({ duration: 100, curve: Curve.EaseInOut })
                .onHover((v: boolean) => { this.tabCloseHoverId = v ? tab.id : -1; })
                .onClick(() => { this.closeTab(tab.id); })
                .onMouse((event: MouseEvent) => { this.handleTabMouse(event, tab.id); })
                .onAxisEvent((event: AxisEvent) => { this.forwardTabWheel(event); })
              }
            }
            .width(this.tabSlotWidth(tab))
            .height(this.tabBarHeight)
            .padding({ left: 12, right: 10 })
            // Chromium 活动标签：顶部圆角、底部直角且与工具栏同色，连成一体；
            // 非活动标签透明露出帧色，底部补齐 GetToolbarTopSeparatorColor 分隔线。
            .borderRadius({ topLeft: 9, topRight: 9, bottomLeft: 0, bottomRight: 0 })
            .backgroundColor(tab.id === this.activeTabId
              ? this.uiTheme().toolbar
              : (this.tabHoverId === tab.id ? this.uiTheme().inactiveHoverBg : Color.Transparent))
            .border(tab.id === this.activeTabId
              ? { width: 0, color: Color.Transparent }
              : { width: { bottom: 1 }, color: this.uiTheme().topSeparator })
            .onClick(() => {
              if (this.settings.doubleClickCloseTab) {
                const now: number = Date.now();
                if (this.tabLastClickId === tab.id && now - this.tabLastClickAt < 320) {
                  this.tabLastClickId = -1;
                  this.closeTab(tab.id);
                  return;
                }
                this.tabLastClickId = tab.id;
                this.tabLastClickAt = now;
              }
              this.activateTab(tab.id);
            })
            .onMouse((event: MouseEvent) => { this.handleTabMouse(event, tab.id); })
            // 开启「右键标签关闭」时把原生菜单改为长按触发，避免右键菜单拦截关闭动作（v2.80.1）。
            .bindContextMenu(this.tabContextMenu(tab),
              this.settings.rightClickCloseTab ? ResponseType.LongPress : ResponseType.RightClick)
            .onHover((v: boolean) => {
              this.tabHoverId = v ? tab.id : -1;
              if (v && this.settings.hoverSelectTab && tab.id !== this.activeTabId) {
                this.activateTab(tab.id);
              }
              if (this.settings.tabHoverCard) {
                if (v) { this.showTabPreview(tab.id); } else { this.hideTabPreview(tab.id); }
              } else {
                this.hideTabPreview(tab.id);
              }
            })
            .onAreaChange((_o: Area, n: Area) => {
              this.tabAreaRects.set(tab.id, [
                n.globalPosition.x as number, n.globalPosition.y as number,
                n.width as number, n.height as number
              ]);
            })
            // 只在最大化状态拖拽标签；页面/controller 不变，只改数组顺序。
            .draggable(this.isWindowMaximized && tab.pinned !== true)
            .allowDrop(this.isWindowMaximized ? ['text/plain'] : [])
            .onDragStart(() => {
              if (!this.isWindowMaximized || tab.pinned === true) { return { extraInfo: '' }; }
              this.tabDragId = tab.id;
              this.tabDropIndex = idx;
              const info: DragItemInfo = { extraInfo: tab.title };
              return info;
            })
            .onDragEnter((event: DragEvent) => {
              if (this.isWindowMaximized) { this.tabUpdateDropIndex(event); }
            })
            .onDragMove((event: DragEvent) => {
              if (this.isWindowMaximized) { this.tabUpdateDropIndex(event); }
            })
            .onDrop((event: DragEvent) => {
              if (!this.isWindowMaximized) { return; }
              this.tabUpdateDropIndex(event);
              this.finishTabDrag();
            })
            .onDragEnd(() => { this.resetTabDrag(); })
            // 轴事件在 Scroll 容器上不总是下发，直接挂在标签节点上兜底。
            .onAxisEvent((event: AxisEvent) => { this.forwardTabWheel(event); })
          }, (tab: TabItem) => tab.id.toString() + '|' + tab.title + '|' + (tab.favicon ? tab.favicon : ''))
          // 关键：key 必须包含 title/favicon。只用 id 时，标题/图标变化后 ArkUI 认为
          // 是同一个 item，复用旧节点不重绘，表现就是「先开 A 再点 B，标签仍是 A」。
          // 落在末尾右缘：线画在 + 按钮前。
          if (this.isWindowMaximized && this.tabDragId >= 0 &&
              this.tabDropMarker >= 0 && this.tabDropMarkerAfter &&
              this.tabDropMarker === this.tabs.length - 1) {
            Row().width(2).height(28).backgroundColor(this.isDarkAppearance() ? '#E8EAED' : '#3C4043')
              .borderRadius(1).flexShrink(0)
          }
          // 新建按钮跟在最后一个标签后面（图二原样式）；标签多时随滚动区一起滚，
          // 不再固定在最右端、也不再怼两个左右箭头。
          // 悬停反馈对齐工具栏按钮：圆形底色 + 阴影 + 轻微放大 + 文案气泡。
          Stack() {
            Text('+').fontSize(22).fontColor(this.uiTheme().inactiveFg)
          }
          .width(30).height(30).borderRadius(15)
          .backgroundColor(this.navBtnHover === 'hAdd'
            ? this.uiTheme().inactiveHoverBg : Color.Transparent)
          .shadow({ radius: this.navBtnHover === 'hAdd' ? 6 : 0,
            color: '#2A2964D6', offsetY: 1 })
          .scale({ x: this.navBtnHover === 'hAdd' ? 1.08 : 1,
            y: this.navBtnHover === 'hAdd' ? 1.08 : 1 })
          .animation({ duration: 120, curve: Curve.EaseInOut })
          .onHover((v: boolean) => {
            this.navBtnHover = v ? 'hAdd' : '';
            this.hoverTip = v ? '新建标签页' : '';
          })
          .bindPopup(this.navBtnHover === 'hAdd', {
            message: this.hoverTip, placement: Placement.Bottom, mask: false, enableArrow: false
          })
          .onClick(() => { this.addTab(HOME_URL, true); })
          .onAxisEvent((event: AxisEvent) => { this.forwardTabWheel(event); })
          // 标签栏尾部拖动区：吃掉「最后一个标签/+ 按钮右侧 → 三键左侧」的全部剩余空间，
          // 用 layoutWeight(1) 而不是固定宽度——否则中间那一大片空白没有任何拖动绑定，
          // 用户点在中间就拖不动。还原态下这段区间任意位置按住都能移动窗口。
          Row()
            .layoutWeight(1).height(this.tabBarHeight)
            .onTouch((event: TouchEvent) => { this.onDragTouch(event); })
            .onAxisEvent((event: AxisEvent) => { this.forwardTabWheel(event); })
        }
        .width(this.tabContentWidth())
        .justifyContent(FlexAlign.Start)
        .alignItems(VerticalAlign.Center)
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      // 关键：ArkUI Scroll 内建「鼠标滚轮→水平滚动」（axis_event.cpp ConvertToOffset
      // 把垂直轴同时映射到 x/y），与滚轮切标签冲突并造成循环时整条标签栏突然「顶一下」。
      // 关闭手势滚动后，滚轮只由 onAxisEvent 切标签；下方左右箭头与 scroll ActiveTabIntoView
      // 仍通过 tabScroller.scrollTo() 控制器正常工作（官方说明控制器 API 不受影响）。
      .enableScrollInteraction(false)
      // 弹性占满窗口三键以外的全部空间：三键自然贴到右上角，不留空隙。
      .layoutWeight(1)
      .height(this.tabBarHeight)
      // onScroll 只记录滚动位置；滚轮切标签统一由 onAxisEvent 处理。
      .onScroll((xOffset: number, _yOffset: number) => {
        this.tabScrollX = xOffset;
        this.tabScrollLastX = xOffset;
      })
      // 中键/右键关闭兜底：若标签子节点消费了鼠标事件，仍可在 Scroll 容器上按 x 命中对应标签。
      .onMouse((event: MouseEvent) => {
        if (!this.settings.middleClickCloseTab && !this.settings.rightClickCloseTab) { return; }
        if (event.action !== MouseAction.Press && event.action !== MouseAction.Release) { return; }
        const pressed: MouseButton[] | undefined = event.pressedButtons;
        const mid: boolean = event.button === MouseButton.Middle ||
          (pressed !== undefined && pressed.indexOf(MouseButton.Middle) >= 0);
        const right: boolean = event.button === MouseButton.Right ||
          (pressed !== undefined && pressed.indexOf(MouseButton.Right) >= 0);
        if (!mid && !right) { return; }
        const x: number = event.x + this.tabScrollLastX;
        let acc: number = 0;
        for (const t of this.tabs) {
          const w: number = this.tabSlotWidth(t);
          if (x >= acc && x <= acc + w) { this.handleTabMouse(event, t.id); return; }
          acc += w + 6;
        }
      })
      // v2.80.1：API17+ 官方 onAxisEvent 捕获鼠标滚轮垂直轴（onScroll 仅在标签栏溢出时触发，
      // 导致普通鼠标滚轮在标签栏上无效）。按 Chrome TabStrip 行为切换相邻标签并节流 180ms。
      .onAxisEvent((event: AxisEvent) => {
        this.forwardTabWheel(event);
      })
      } // end if (!verticalTabs)

      // 垂直模式：留一块空白占位把窗口三键推到最右（标签已移到左侧竖条），
      // 同时这块空白也是还原态窗口的拖动区。
      if (this.settings.verticalTabs) {
        Row()
          .layoutWeight(1).height(this.tabBarHeight)
          .border({ width: { bottom: 1 }, color: this.uiTheme().topSeparator })
          .onTouch((event: TouchEvent) => { this.onDragTouch(event); })
      }

      // Chrome/Edge 风格窗口三键：统一图标字体、细线条、主题色 hover、关闭 hover 红
      Button() {
        Text(Ico.winMin).fontFamily(Ico.FONT).fontSize(14)
          .fontColor(this.windowBtnHover === 'min'
            ? this.uiTheme().activeFg : this.uiTheme().inactiveFg)
      }
      .width(46).height(this.tabBarHeight).borderRadius(0)
      .backgroundColor(this.windowBtnHover === 'min'
        ? this.uiTheme().inactiveHoverBg : Color.Transparent)
      .border({ width: { bottom: 1 }, color: this.uiTheme().topSeparator })
      .onHover((v: boolean) => { this.windowBtnHover = v ? 'min' : ''; })
      .onClick(() => { this.minimizeWindow(); })
      .onAxisEvent((event: AxisEvent) => { this.forwardTabWheel(event); })

      Button() {
        Text(this.isWindowMaximized ? Ico.winRestore : Ico.winMax)
          .fontFamily(Ico.FONT).fontSize(this.isWindowMaximized ? 12 : 14)
          .fontColor(this.windowBtnHover === 'max'
            ? this.uiTheme().activeFg : this.uiTheme().inactiveFg)
      }
      .width(46).height(this.tabBarHeight).borderRadius(0)
      .backgroundColor(this.windowBtnHover === 'max'
        ? this.uiTheme().inactiveHoverBg : Color.Transparent)
      .border({ width: { bottom: 1 }, color: this.uiTheme().topSeparator })
      .onHover((v: boolean) => { this.windowBtnHover = v ? 'max' : ''; })
      .onClick(() => { this.toggleMaximizeWindow(); })
      .onAxisEvent((event: AxisEvent) => { this.forwardTabWheel(event); })

      Button() {
        Text(Ico.close).fontFamily(Ico.FONT).fontSize(16)
          .fontColor(this.windowBtnHover === 'close' ? '#FFFFFF' : this.uiTheme().inactiveFg)
      }
      .width(46).height(this.tabBarHeight).borderRadius(0)
      .backgroundColor(this.windowBtnHover === 'close' ? '#E81123' : Color.Transparent)
      .border({ width: { bottom: 1 }, color: this.uiTheme().topSeparator })
      .onHover((v: boolean) => { this.windowBtnHover = v ? 'close' : ''; })
      .onClick(() => { this.closeWindow(); })
      .onAxisEvent((event: AxisEvent) => { this.forwardTabWheel(event); })
    }
    .width('100%')
    .height(this.tabBarHeight)
    .alignItems(VerticalAlign.Center)
    .backgroundColor(this.uiTheme().frame)
    // 在外层整条标题栏测量宽度；不能在 Scroll 上测，否则会把滚动区宽度当成窗口宽度。
    .onAreaChange((_old: Area, nw: Area) => {
      const w: number = nw.width as number;
      if (Math.abs(this.tabBarWidth - w) >= 1) { this.tabBarWidth = w; }
    })
    // 对齐 Chromium TabStripRegionView::OnMouseWheel：滚轮落在整条标签栏即切相邻标签。
    .onAxisEvent((event: AxisEvent) => { this.forwardTabWheel(event); })
  }

  /** 垂直标签条：浮在 Web 区左侧，折叠时仅显示图标。纯 ArkUI，不触碰 ArkWeb 内核。 */
  @Builder
  verticalTabStrip() {
    Column({ space: 4 }) {
      // 顶部按钮纵向排列：折叠态侧栏仅 44vp（内容区 36vp），横排必然溢出到网页区，故改竖排。
      // 每个按钮撑满侧栏宽度，带 hover 底色 + 轻阴影 + 文字提示，图标统一用字体字形。
      Column({ space: 3 }) {
        // 切换为水平标签
        Row() {
          Text(Ico.tabList).fontFamily(Ico.FONT).fontSize(16)
            .fontColor(this.uiTheme().inactiveFg)
        }
        .width('100%').height(32).borderRadius(8).justifyContent(FlexAlign.Center)
        .backgroundColor(this.navBtnHover === 'vLayout'
          ? this.uiTheme().inactiveHoverBg : Color.Transparent)
        .shadow({ radius: 2, color: '#14000000', offsetX: 0, offsetY: 1 })
        .onHover((v: boolean) => {
          this.navBtnHover = v ? 'vLayout' : '';
          this.hoverTip = v ? '切换为水平标签' : '';
        })
        .bindPopup(this.navBtnHover === 'vLayout', {
          message: '切换为水平标签', placement: Placement.Right, mask: false, enableArrow: false
        })
        .onClick(() => { this.toggleTabLayout(); })

        // 新建标签页
        Row() {
          Text(Ico.plus).fontFamily(Ico.FONT).fontSize(17)
            .fontColor(this.uiTheme().inactiveFg)
        }
        .width('100%').height(32).borderRadius(8).justifyContent(FlexAlign.Center)
        .backgroundColor(this.navBtnHover === 'vAdd'
          ? this.uiTheme().inactiveHoverBg : Color.Transparent)
        .shadow({ radius: 2, color: '#14000000', offsetX: 0, offsetY: 1 })
        .onHover((v: boolean) => {
          this.navBtnHover = v ? 'vAdd' : '';
          this.hoverTip = v ? '新建标签页' : '';
        })
        .bindPopup(this.navBtnHover === 'vAdd', {
          message: '新建标签页', placement: Placement.Right, mask: false, enableArrow: false
        })
        .onClick(() => { this.addTab(HOME_URL, true); })

        // 折叠 / 展开标签栏
        Row() {
          Text(this.settings.foldedVerticalTabs ? Ico.foldRight : Ico.foldLeft)
            .fontFamily(Ico.FONT).fontSize(16).fontColor(this.uiTheme().inactiveFg)
        }
        .width('100%').height(32).borderRadius(8).justifyContent(FlexAlign.Center)
        .backgroundColor(this.navBtnHover === 'vFold'
          ? this.uiTheme().inactiveHoverBg : Color.Transparent)
        .shadow({ radius: 2, color: '#14000000', offsetX: 0, offsetY: 1 })
        .onHover((v: boolean) => {
          this.navBtnHover = v ? 'vFold' : '';
          this.hoverTip = v ? (this.settings.foldedVerticalTabs ? '展开标签栏' : '折叠标签栏') : '';
        })
        .bindPopup(this.navBtnHover === 'vFold', {
          message: this.settings.foldedVerticalTabs ? '展开标签栏' : '折叠标签栏',
          placement: Placement.Right, mask: false, enableArrow: false
        })
        .onClick(() => {
          this.settings.foldedVerticalTabs = !this.settings.foldedVerticalTabs;
          this.applySettings();
        })
      }
      .width('100%').padding({ top: 6, bottom: 6 })

      Scroll() {
        Column({ space: 2 }) {
          ForEach(this.tabs, (tab: TabItem) => {
            Row({ space: 6 }) {
              if (this.tabIconSrc(tab).length > 0) {
                Image(this.tabIconSrc(tab))
                  .width(20).height(20).borderRadius(4).alt('◉')
                  .flexShrink(0)
              } else {
                if (tab.home) {
                  Text('⌂').fontSize(16).flexShrink(0)
                    .fontColor(tab.id === this.activeTabId
                      ? this.uiTheme().activeFg : this.uiTheme().inactiveFg)
                } else if (tab.feature.length > 0) {
                  Text(this.featureGlyph(tab.feature)).fontFamily(Ico.FONT)
                    .fontSize(14).flexShrink(0)
                    .fontColor(tab.id === this.activeTabId
                      ? this.uiTheme().activeFg : this.uiTheme().inactiveFg)
                } else {
                  Text('◉').fontSize(16).flexShrink(0)
                    .fontColor(tab.id === this.activeTabId
                      ? this.uiTheme().activeFg : this.uiTheme().inactiveFg)
                }
              }
              if (tab.muted === true) {
                Text(Ico.mute).fontFamily(Ico.FONT).fontSize(10).flexShrink(0)
              }
              if (!this.settings.foldedVerticalTabs) {
                Text(tab.title).fontSize(13)
                  .fontWeight(tab.id === this.activeTabId ? FontWeight.Medium : FontWeight.Normal)
                  .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  .layoutWeight(1)
                  .fontColor(tab.id === this.activeTabId
                    ? this.uiTheme().activeFg : this.uiTheme().inactiveFg)
                if (tab.pinned !== true) {
                  Text(Ico.close).fontFamily(Ico.FONT).fontSize(15)
                    .fontColor(this.uiTheme().inactiveFg)
                    .onClick(() => { this.closeTab(tab.id); })
                }
              }
            }
            .width('100%')
            .padding({ left: 8, right: 8, top: 9, bottom: 9 })
            .borderRadius(8)
            .backgroundColor(tab.id === this.activeTabId
              ? this.uiTheme().toolbar
              : (this.tabHoverId === tab.id ? this.uiTheme().inactiveHoverBg : Color.Transparent))
            .onClick(() => {
              if (this.settings.doubleClickCloseTab) {
                const now: number = Date.now();
                if (this.tabLastClickId === tab.id && now - this.tabLastClickAt < 320) {
                  this.tabLastClickId = -1;
                  this.closeTab(tab.id);
                  return;
                }
                this.tabLastClickId = tab.id;
                this.tabLastClickAt = now;
              }
              this.activateTab(tab.id);
            })
            .onMouse((event: MouseEvent) => { this.handleTabMouse(event, tab.id); })
            // 开启「右键标签关闭」时把原生菜单改为长按触发，避免右键菜单拦截关闭动作（v2.80.1）。
            .bindContextMenu(this.tabContextMenu(tab),
              this.settings.rightClickCloseTab ? ResponseType.LongPress : ResponseType.RightClick)
            .onHover((v: boolean) => {
              this.tabHoverId = v ? tab.id : -1;
              if (v && this.settings.hoverSelectTab && tab.id !== this.activeTabId) {
                this.activateTab(tab.id);
              }
              if (this.settings.tabHoverCard) {
                if (v) { this.showTabPreview(tab.id); } else { this.hideTabPreview(tab.id); }
              } else {
                this.hideTabPreview(tab.id);
              }
            })
            .onAreaChange((_o: Area, n: Area) => {
              this.tabAreaRects.set(tab.id, [
                n.globalPosition.x as number, n.globalPosition.y as number,
                n.width as number, n.height as number
              ]);
            })
          }, (tab: TabItem) => tab.id.toString() + '|' + tab.title + '|' + (tab.favicon ? tab.favicon : ''))
        }
        .width('100%')
      }
      .scrollable(ScrollDirection.Vertical)
      .scrollBar(BarState.Off)
      .layoutWeight(1)
      .width('100%')
      .onAxisEvent((event: AxisEvent) => { this.forwardTabWheel(event); })
    }
    .width(this.settings.foldedVerticalTabs ? 44 : 190)
    .flexShrink(0)
    .height('100%')
    .padding({ left: 4, right: 4 })
    .backgroundColor(this.uiTheme().frame)
    .border({ width: { right: 1 }, color: this.uiTheme().topSeparator })
    // 不再用 position 浮在 Web 上：作为 Row 的首列参与布局，折叠/展开时 Web 区自动伸缩。
    .zIndex(1200)
    .onAxisEvent((event: AxisEvent) => { this.forwardTabWheel(event); })
  }

  /** 标签悬停卡片：真实缓存缩略图 + 标题 + 图标 + 网址，锚到当前悬停标签。 */
  @Builder
  tabPreviewCard() {
    if (this.hoverPreviewReady && this.previewTab() !== undefined) {
      Column({ space: 6 }) {
        // Chromium TabHoverCardBubbleView：有真实缩略图才显示图片区；
        // 没有时直接隐藏图片区，只留标题与网址（不画骨架、不显示「正在生成页面预览」）。
        if (this.previewPixelMap !== undefined) {
          Image(this.previewPixelMap)
            .width('100%').height(150)
            .objectFit(ImageFit.Contain)
            .border({ width: 1, color: this.innerUi().BORDER, radius: 5 })
            .backgroundColor(this.innerUi().SURFACE_2)
        } else if (this.isPdfTab(this.previewTab() as TabItem)) {
          // ArkWeb PDF 插件 surface 不参与 webPageSnapshot（返回全黑），
          // 无真实页面缩略图时展示清晰的文档卡片，替代黑色方块。
          Column({ space: 6 }) {
            Text('PDF').fontSize(16).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
              .width(44).height(44).borderRadius(8).backgroundColor('#D93025')
              .textAlign(TextAlign.Center)
            Text((this.previewTab() as TabItem).title).fontSize(12).fontColor(this.innerUi().TEXT)
              .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
              .padding({ left: 8, right: 8 })
            Text('PDF 文档').fontSize(10).fontColor(this.innerUi().TEXT_3)
          }
          .width('100%').height(150).justifyContent(FlexAlign.Center)
          .border({ width: 1, color: this.innerUi().BORDER, radius: 5 })
          .backgroundColor(this.innerUi().SURFACE_2)
        }
        Row({ space: 8 }) {
          if (this.tabIconSrc(this.previewTab() as TabItem).length > 0) {
            Image(this.tabIconSrc(this.previewTab() as TabItem))
              .width(18).height(18).borderRadius(3).alt('◉')
          } else if ((this.previewTab() as TabItem).home) {
            Text('⌂').fontSize(15).fontColor(this.chromeUi().ACCENT)
          } else if ((this.previewTab() as TabItem).feature.length > 0) {
            Text(this.featureGlyph((this.previewTab() as TabItem).feature))
              .fontFamily(Ico.FONT).fontSize(14).fontColor(this.chromeUi().ACCENT)
          } else {
            Text(Ico.globe).fontFamily(Ico.FONT).fontSize(14).fontColor(this.innerUi().TEXT_2)
          }
          Text((this.previewTab() as TabItem).title)
            .fontSize(13).fontColor(this.innerUi().TEXT)
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
        }
        .width('100%')
        Text((this.previewTab() as TabItem).url.length > 0
          ? (this.previewTab() as TabItem).url : '起始页')
          .fontSize(11).fontColor(this.innerUi().TEXT_2)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
      }
      .width(280).padding(12)
      .backgroundColor(this.innerUi().BG)
      .border({ width: 1, color: this.innerUi().BORDER, radius: 8 })
      .shadow({ radius: 12, color: '#33000000', offsetY: 3 })
      .hitTestBehavior(HitTestMode.Transparent)
      .position({ x: this.previewCardX, y: this.previewCardY })
      .zIndex(1400)
      // 悬停卡片紧邻标签栏下缘，若光标落在重叠区也照样转发滚轮，不吞掉切标签手势。
      .onAxisEvent((event: AxisEvent) => { this.forwardTabWheel(event); })
    }
  }

  /**
   * v2.60：所有标签共用这一棵组件树。拆分时只给参与的两个标签换个尺寸/坐标，
   * Web 组件和 controller 原样保留，所以「选择拆分 / 取消拆分」只是自适应缩放，不重载。
   */
  @Builder
  allTabsStack() {
    Stack() {
      // 退休标签也留在组件树里（可见性为 None），避免关闭标签时析构 Web 导致闪退。
      ForEach(this.tabs.concat(this.retiredTabs), (tab: TabItem) => {
        Stack() {
          if (tab.feature.length > 0) {
            this.featureView(tab)
          } else if (tab.home) {
            this.homePage()
          } else {
            this.webView(tab)
          }
          if (!tab.home && tab.feature.length === 0 && tab.errorInfo) {
            this.errorPage(tab)
          }
        }
        .id('khTabPane_' + tab.id.toString())
        .width(this.paneWidthFor(tab))
        .height(this.paneHeightFor(tab))
        .position({ x: this.paneXFor(tab), y: this.paneYFor(tab) })
        .visibility(this.paneVisibility(tab))
        .zIndex(this.paneZIndex(tab))
      }, (tab: TabItem) => tab.id.toString())
    }
    .width('100%')
    .height('100%')
  }

  /** v2.59 图五：右键拆分按钮的菜单 */
  @Builder
  splitContextMenu() {
    Menu() {
      MenuItem({ content: '取消拆分视图' })
        .onClick(() => { this.closeSplitView(); })
      MenuItem({ content: '关闭左侧视图' })
        .onClick(() => { this.closeSplitLeft(); })
      MenuItem({ content: '关闭右侧视图' })
        .onClick(() => { this.closeSplitRight(); })
      MenuItem({ content: this.splitVertical ? '左右布局' : '上下布局' })
        .onClick(() => { this.toggleSplitVertical(); })
      MenuItem({ content: '反转视图' })
        .onClick(() => { this.reverseSplit(); })
      MenuItem({ content: '在右侧标签中打开链接' })
        .onClick(() => { this.splitOpenLinksInRight = !this.splitOpenLinksInRight; })
      MenuItem({ content: this.splitSyncScroll ? '关闭同步滚动' : '同步滚动' })
        .onClick(() => { this.splitSyncScroll = !this.splitSyncScroll; })
    }
    .width(200)
    .font({ size: 14 })
  }

  /**
   * 工具栏图标右键菜单（对齐 Chromium ToolbarView::ShowContextMenu / customize toolbar）：
   * 取消固定 = tbToggle(id, false)；自定义工具栏 = 跳转到设置 → 外观并展开自定义工具栏。
   */
  @Builder
  toolbarIconContextMenu(id: string) {
    Menu() {
      // 三横杠是固定菜单入口，不可取消固定，只提供「自定义工具栏」
      if (id.length > 0) {
        MenuItem({ content: '取消固定' })
          .onClick(() => {
            this.tbToggle(id, false);
            promptAction.showToast({ message: '已取消固定，可在自定义工具栏中重新添加', duration: 1800 });
          })
      }
      MenuItem({ content: '自定义工具栏' })
        .onClick(() => {
          this.settingsSection = 'appearance';
          this.customToolbarOpen = true;
          this.openFeatureTab('settings');
        })
    }
    .width(190)
    .font({ size: 14 })
  }

  /** v2.59 图二：点拆分按钮后右侧的「选择已在的标签页」面板 */
  @Builder
  splitPicker() {
    Column() {
      Row() {
        Text(Ico.split).fontFamily(Ico.FONT).fontSize(15).fontColor(this.chromeUi().ACCENT)
        Text('选择一个标签页显示在右侧').fontSize(13).fontColor(this.innerUi().TEXT).margin({ left: 8 })
        Blank()
        Text(Ico.close).fontFamily(Ico.FONT).fontSize(16).fontColor(this.innerUi().TEXT_2)
          .onClick(() => { this.closeSplitView(); })
      }
      .width('100%').padding({ left: 14, right: 14, top: 12, bottom: 12 })

      List() {
        // 只列可拆分的网页标签：起始页/功能页没有 Web，选了会重载成新 Web。
        ForEach(this.tabs.filter((t: TabItem) =>
          !t.home && t.feature.length === 0 && t.id !== this.activeTabId), (tab: TabItem) => {
          ListItem() {
            Row({ space: 10 }) {
              Text(Ico.globe).fontFamily(Ico.FONT).fontSize(16).fontColor('#8AB4F8').width(20)
              Column({ space: 3 }) {
                Text(tab.title.length > 0 ? tab.title : titleFromUrl(tab.url))
                  .fontSize(13).fontColor(this.innerUi().TEXT)
                  .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                Text(tab.url).fontSize(11).fontColor('#9AA0A6')
                  .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .alignItems(HorizontalAlign.Start).layoutWeight(1)
            }
            .width('100%').padding({ left: 18, right: 18, top: 12, bottom: 12 })
            .backgroundColor(this.splitMiniTitle === tab.url ? '#F1F6FD' : '#FFFFFF')
            .onHover((v: boolean) => { this.splitMiniTitle = v ? tab.url : ''; })
            .onClick(() => { this.chooseSplitTab(tab); })
          }
        }, (tab: TabItem) => tab.id.toString())
      }
      .width('100%').layoutWeight(1)
    }
    .width('100%').height('100%')
    .backgroundColor(this.innerUi().BG)
    .border({ width: { left: 1 }, color: '#D8DCE2' })
  }

  /** 选择器浮层：只占副窗格，不与 Web 抢同一组件树位置。 */
  @Builder
  splitPickerOverlay() {
    Column() {
      this.splitPicker()
    }
    .width(this.splitVertical ? this.webAreaWidth : this.webAreaWidth / 2)
    .height(this.splitVertical ? this.webAreaHeight / 2 : this.webAreaHeight)
    .position({
      x: this.splitVertical ? 0 : (this.splitReversed ? 0 : this.webAreaWidth / 2),
      y: this.splitVertical ? (this.splitReversed ? 0 : this.webAreaHeight / 2) : 0
    })
    .zIndex(150)
  }

  /** 两窗格之间的分隔线；不拦截点击。 */
  @Builder
  splitDivider() {
    if (this.splitVertical) {
      Column()
        .width(this.webAreaWidth).height(1)
        .position({ x: 0, y: this.webAreaHeight / 2 })
        .backgroundColor('#D8DCE2')
        .hitTestBehavior(HitTestMode.Transparent)
        .zIndex(160)
    } else {
      Column()
        .width(1).height(this.webAreaHeight)
        .position({ x: this.webAreaWidth / 2, y: 0 })
        .backgroundColor('#D8DCE2')
        .hitTestBehavior(HitTestMode.Transparent)
        .zIndex(160)
    }
  }

  // v2.60：已删除原 splitPane()（它用新 controller 新建了一个 Web，选择/取消拆分会重载页面）。
  // 现在右窗格就是标签栏里那个标签自己的 Web，由 allTabsStack() 按窗格几何重新定位。

  /**
   * 自定义工具栏统一按钮渲染（v2.80.1）：所有可配置按钮都按 settings.toolbarButtons
   * 的真实顺序与开关状态生成，彻底替换原先的固定硬编码按钮序列。
   */
  @Builder
  tbButton(id: string) {
    if (id === 'bookmarksMenu') {
      Button() {
        Text(Ico.bookmark).fontFamily(Ico.FONT).fontSize(17).fontColor('#E6A700')
      }
      .width(30).height(34).borderRadius(15)
      .backgroundColor(this.navBtnHover === id ? this.chromeUi().BG_HOVER : Color.Transparent)
      .animation({ duration: 120, curve: Curve.EaseInOut })
      .onClick(() => { this.showSuggestions = false; })
      .onHover((v: boolean) => { this.navBtnHover = v ? id : ''; this.hoverTip = v ? this.tbTip(id) : ''; })
      .bindPopup(this.navBtnHover === id, {
        message: this.tbTip(id), placement: Placement.Bottom, mask: false, enableArrow: false
      })
      .bindMenu(this.bookmarksMenu(), { placement: Placement.BottomRight })
      .bindContextMenu(this.toolbarIconContextMenu(id), ResponseType.RightClick)
    } else if (id === 'split') {
      Stack() {
        Text(Ico.split).fontFamily(Ico.FONT).fontSize(17).fontColor(this.tbColor(id))
        if (this.splitActive) {
          Row() {
            if (this.splitFocus === 'left') {
              Row().width(4).height(2).backgroundColor(this.chromeUi().ACCENT)
              Blank().width(6)
            } else {
              Blank().width(6)
              Row().width(4).height(2).backgroundColor(this.chromeUi().ACCENT)
            }
          }
          .width(16).height(2)
        }
      }
      .width(30).height(34).alignContent(Alignment.Center)
      .backgroundColor(this.navBtnHover === id ? this.chromeUi().BG_HOVER : Color.Transparent)
      .borderRadius(15)
      .animation({ duration: 120, curve: Curve.EaseInOut })
      .onClick(() => { this.toggleSplitCurrent(); })
      .onHover((v: boolean) => { this.navBtnHover = v ? id : ''; this.hoverTip = v ? this.tbTip(id) : ''; })
      .bindPopup(this.navBtnHover === id, {
        message: this.tbTip(id), placement: Placement.Bottom, mask: false, enableArrow: false
      })
      .bindContextMenu(this.splitContextMenu(), ResponseType.RightClick)
    } else if (id === 'home') {
      Button() {
        Stack() {
          Text(Ico.home).fontFamily(Ico.FONT).fontSize(21).fontColor(this.chromeUi().TEXT)
          Text(Ico.home).fontFamily(Ico.FONT).fontSize(17).fontColor('#F1F3F4')
        }
        .width(32).height(34).alignContent(Alignment.Center)
      }
      .width(32).height(34).borderRadius(this.chromeUi().R_BTN)
      .backgroundColor(this.navBtnHover === id ? this.chromeUi().BG_HOVER : Color.Transparent)
      .animation({ duration: 120, curve: Curve.EaseInOut })
      .onClick(() => this.goHome())
      .onHover((v: boolean) => { this.navBtnHover = v ? id : ''; this.hoverTip = v ? this.tbTip(id) : ''; })
      .bindPopup(this.navBtnHover === id, {
        message: this.settings.homeIsNewTabPage ? '主页（新标签页）' : '主页（' + this.settings.homePage + '）',
        placement: Placement.Bottom, mask: false, enableArrow: false
      })
      .bindContextMenu(this.toolbarIconContextMenu(id), ResponseType.RightClick)
    } else {
      Button() {
        Stack() {
          if (id === 'downloads' && this.activeDownloads.length > 0) {
            Progress({
              value: this.activeDownloads[0].total > 0
                ? this.activeDownloadPercent(this.activeDownloads[0]) : 0,
              total: 100, type: ProgressType.Ring
            })
              .width(28).height(28)
              .color(this.activeDownloads[0].total > 0 ? '#2964D6' : '#B8CCEA')
              .backgroundColor('#E6E9EF')
              .style({ strokeWidth: 2.5 })
          }
          Text(this.tbIcon(id)).fontFamily(Ico.FONT)
            .fontSize(this.tbSize(id)).fontColor(this.tbColor(id))
        }
        .alignContent(Alignment.Center)
      }
      .width(30).height(34).borderRadius(15)
      .backgroundColor(this.navBtnHover === id ? this.chromeUi().BG_HOVER : Color.Transparent)
      .animation({ duration: 120, curve: Curve.EaseInOut })
      .onClick(() => { this.showSuggestions = false; this.tbAction(id); })
      .onHover((v: boolean) => { this.navBtnHover = v ? id : ''; this.hoverTip = v ? this.tbTip(id) : ''; })
      .bindPopup(this.navBtnHover === id && !(id === 'downloads' && this.downloadPopupVisible), {
        message: this.tbTip(id), placement: Placement.Bottom, mask: false, enableArrow: false
      })
      .bindContextMenu(this.toolbarIconContextMenu(id), ResponseType.RightClick)
    }
  }

  @Builder
  mainToolbar() {
    Row({ space: 4 }) {
      Button() {
        Text(Ico.back).fontFamily(Ico.FONT).fontSize(18)
          .fontColor(this.canGoBack ? this.chromeUi().TEXT : this.chromeUi().TEXT_2)
      }
      .width(30).height(34).borderRadius(15)
      .backgroundColor(this.navBtnHover === 'back' ? this.chromeUi().BG_HOVER : Color.Transparent)
      .animation({ duration: 120, curve: Curve.EaseInOut })
      .onClick(() => this.goBack())
      .onHover((v: boolean) => {
        this.navBtnHover = v ? 'back' : '';
        this.hoverTip = v ? '后退' : '';
      })
      .bindPopup(this.hoverTip === '后退', {
        message: this.hoverTip, placement: Placement.Bottom, mask: false, enableArrow: false
      })

      // 地址栏左侧导航区：完全按 settings.toolbarButtons 的顺序与开关状态生成。
      ForEach(this.toolbarNavIds(), (id: string) => {
        this.tbButton(id)
      }, (id: string) => id)

      // 胶囊地址栏（Chrome 风格）：整条一个灰色圆角容器，TextInput 透明嵌入，
      // 右端图标在容器内；聚焦时容器转白底 + 主题蓝发丝边，形成明确的聚焦反馈。
      Stack({ alignContent: Alignment.Top }) {
        Row() {
          // 地址栏左侧「查看站点信息」按钮（对齐 Chromium Omnibox PageInfo / LocationBar 的 tune 图标）：
          // 点击弹出站点快速管理面板——连接安全性、Cookie 和网站数据、网站设置。
          Button() {
            Text(Ico.sliders).fontFamily(Ico.FONT).fontSize(14)
              .fontColor(this.siteInfoBubbleVisible || this.omniBtnHover === 'siteinfo'
                ? this.chromeUi().ACCENT : this.chromeUi().TEXT_2)
          }
          .width(28).height(30).borderRadius(15)
          .backgroundColor(this.siteInfoBubbleVisible || this.omniBtnHover === 'siteinfo'
            ? this.chromeUi().BG_HOVER : Color.Transparent)
          .animation({ duration: 120, curve: Curve.EaseInOut })
          .onClick(() => {
            this.showSuggestions = false;
            this.translatePopupVisible = false;
            this.downloadPopupVisible = false;
            this.siteInfoBubbleVisible = !this.siteInfoBubbleVisible;
            if (this.siteInfoBubbleVisible) { this.syncSiteInfo(); }
          })
          .onHover((v: boolean) => {
            this.omniBtnHover = v ? 'siteinfo' : '';
            this.hoverTip = v ? '查看站点信息' : '';
          })
          .bindPopup(this.hoverTip === '查看站点信息' && !this.siteInfoBubbleVisible, {
            message: this.hoverTip, placement: Placement.Bottom, mask: false, enableArrow: false
          })

          // 地址栏搜索引擎选择胶囊（对齐 Chromium Omnibox 的引擎选择入口）：独立保存，不联动起始页。
          Button() {
            Text(this.engineNameOf(this.omniEngineTemplate()).slice(0, 2) + ' ▾')
              .fontSize(11)
              .fontColor(this.chromeUi().TEXT_2)
          }
          .width(48).height(30).borderRadius(15)
          .backgroundColor(this.engineChipHover === 'omni'
            ? this.chromeUi().BG_HOVER : Color.Transparent)
          .onHover((v: boolean) => { this.engineChipHover = v ? 'omni' : ''; })
          .onClick(() => { this.showSuggestions = false; })
          .bindMenu(this.engineChooserMenu('omnibox'), { placement: Placement.BottomLeft })

          TextInput({ text: this.addressDisplayText(), placeholder: '搜索或输入网址', controller: this.omniController })
            .id('omniInput')
            .layoutWeight(1)
            .height(34)
            .fontSize(14)
            .fontColor(this.chromeUi().TEXT)
            .placeholderColor(this.chromeUi().TEXT_2)
            .backgroundColor(Color.Transparent)
            .border({ width: 0 })
            .padding({ left: 6, right: 4 })
            .caretColor(this.chromeUi().ACCENT)
            .onChange((value: string) => {
              // 只消耗程序回写产生的一次性 onChange；绝不用「值相等」判断，
              // 否则用户选中后按删除键恰好得到相同值时会被误判为程序回写，addressInput 不跟着更新，
              // 下次重渲染 TextInput 又把旧地址填回来，表现为「删除后内容仍在框内」。
              if (this.omniProgrammaticPending) {
                this.omniProgrammaticPending = false;
                // 只吞掉与程序写入值一致的回写；值不同说明是用户紧接着的新输入，必须继续重算候选
                if (value === this.addressInput) { return; }
              }
              // 外部程序性赋值（导航/切标签/加载完成）触发的 onChange：addressInput 已是该值，安全忽略
              if (value === this.addressInput) { return; }
              // Chrome Omnibox user_text 模型：只有「输入」才允许内联补齐——
              // ①新文本是 user_text(omniTyped) 的更长前缀（补齐态下敲字替换选中后缀，如 b→ba）；
              // ②聚焦全选后直接敲首字替换整个网址。
              // 其余都是删除动作（删内联补齐后缀、拖选删除、逐字退格、剪切），本次绝不回补。
              // x86 ArkUI 的删除键可能不进 onKeyEvent，故不能只依赖按键事件设跳过标记。
              const wasSelectedAll: boolean = this.omniSelectedAll;
              this.omniSelectedAll = false;
              const isTyping: boolean = wasSelectedAll || this.omniTyped.length === 0 ||
                this.omniSelectAllPending ||
                (this.omniTyped.length > 0 && value.startsWith(this.omniTyped) &&
                  value.length > this.omniTyped.length);
              if (!isTyping) { this.omniSkipInlineOnce = true; }
              this.omniSelectAllPending = false;
              this.omniInlineSeq++;
              this.addressInput = value;
              this.updateSuggestions(value);
            })
            .onSubmit(() => { this.submitAddressOmnibox(); })
            .onKeyEvent((event: KeyEvent) => { return this.handleAddressKey(event); })
            // Chrome：首次聚焦全选；用户点击框内任意位置即按落点定位光标，
            // 必须无条件停止全选重试，否则 300ms 内的重复 setTextSelection 会反复全选、无法选中删除。
            .onClick(() => {
              // 点击框内定位光标：立刻停止全选重试与待执行的内联补齐，保留用户落点/选区
              this.omniSelectAllPending = false;
              this.omniInlineSeq++;
              // 首次聚焦那一次点击保留全选态（敲首字仍内联补齐）；已聚焦后再次点击则取消全选态，
              // 以便随后拖选一段删除时不会被误判为「全选后输入」。
              if (this.omniClickSeen) { this.omniSelectedAll = false; }
              this.omniClickSeen = true;
              // 点击取消内联补齐后缀选中时，显示的整串即成为新的 user_text；
              // 否则随后在任意位置删除都会被误判为「在 user_text 上继续输入」而回补。
              if (this.omniTyped.length > 0 && this.showSuggestions && this.suggestions.length > 0 &&
                  this.suggestions[0].inlineFrom > 0 &&
                  this.suggestions[0].display === this.addressInput &&
                  this.addressInput.startsWith(this.omniTyped) &&
                  this.addressInput.length > this.omniTyped.length) {
                this.omniTyped = this.addressInput;
              }
            })
            .onFocus(() => {
              // x86 ArkUI 在已聚焦的地址栏上再次点击时也可能再派发一次 onFocus；
              // 只有真正的「失焦→聚焦」才按 Chrome 全选，二次点击必须保留光标落点。
              const wasFocused: boolean = this.addressFocused;
              const forceSelectAll: boolean = this.omniForceSelectAll;
              this.omniForceSelectAll = false;
              if (this.omniBlurTimer >= 0) { clearTimeout(this.omniBlurTimer); this.omniBlurTimer = -1; }
              this.addressFocused = true;
              this.omniFocusAt = Date.now();
              this.zoomBubbleVisible = false;
              if (wasFocused && !forceSelectAll) {
                // 已聚焦状态下的再次 onFocus（x86 ArkUI 点击抖动）绝不重算候选/内联补齐，
                // 否则 16ms 后写入补齐文本并 setTextSelection 会覆盖用户选区，无法选中删除。
                this.omniSelectAllPending = false;
                this.omniSelectedAll = false;
                return;
              }
              this.omniSelectedAll = this.addressInput.length > 0;
              // 真正的失焦→聚焦（或 Ctrl+L）：只刷新候选列表，绝不把当前网址写进 omniTyped
              // （那是 Chrome 的 user_text，只应记录用户真实输入）或排内联补齐定时器。
              const base: string = this.omniTyped.length > 0 ? this.omniTyped : this.addressInput;
              if (base.trim().length > 0) {
                const got: OmniboxCandidates = this.buildOmniboxCandidates(base);
                this.suggestions = got.items;
                this.showSuggestions = got.items.length > 0;
                this.suggestIndex = -1;
              } else {
                this.clearSuggestions();
              }
              this.omniClickSeen = false;
              // Chrome：点一下地址栏（从未聚焦→聚焦）直接全选当前网址，再点一下定位光标。
              // 即时全选 + 一次短延迟兜底（应对输入法弹起重置光标）；用户一点击或开始输入即停止。
              // 绝不做多级长延迟重试，否则会反复全选，导致无法在地址栏内选中部分文本删除。
              if (this.addressInput.length > 0) {
                this.omniSelectAllPending = true;
                this.selectAllOmniNow();
                setTimeout(() => {
                  if (!this.omniSelectAllPending || !this.addressFocused) { return; }
                  this.selectAllOmniNow();
                }, 80);
              }
            })
            .onBlur(() => {
              this.omniSelectAllPending = false;
              this.omniSelectedAll = false;
              this.omniClickSeen = false;
              // 内联补全的 setTextSelection 会产生一次伪 blur，必须忽略。
              if (this.omniSelecting) { this.addressFocused = true; return; }
              this.addressFocused = false;
              // 先把下拉留一帧：鼠标按下候选行会先触发 blur，立即清空会让点击落空。
              this.omniBlurTimer = setTimeout(() => {
                if (!this.addressFocused) { this.clearSuggestions(); }
                this.omniBlurTimer = -1;
              }, 180);
            })
            // 把网页里的链接拖到地址栏放开：识别 hyperlink/plain text，在新标签打开。
            // TextInput 默认就支持落入，显式声明类型与 onDrop 以便拿到 URL。
            .allowDrop([uniformTypeDescriptor.UniformDataType.HYPERLINK,
              uniformTypeDescriptor.UniformDataType.PLAIN_TEXT])
            .onDrop((event: DragEvent) => {
              const url: string = this.urlFromDrag(event);
              if (url.length === 0) { return false; }
              this.showSuggestions = false;
              this.addTab(url, false);
              return true;
            })

          // 地址栏右端内嵌入口（Windows 浏览器习惯）：
          // 放大镜=整页缩放（点击弹出 Chrome 式比例气泡，非 100% 时带蓝点），放在收藏星标左侧。
          // 文/A=翻译网页（v2.66 从右上角工具栏移入胶囊地址栏），点击弹出翻译卡片。
          // 星标=收藏本网站（Ctrl+D），二维码=用当前网页真实网址生成二维码。
          Button() {
            Stack() {
              Text(Ico.search).fontFamily(Ico.FONT).fontSize(14).fontColor(this.chromeUi().TEXT_2)
              if (this.zoomPercent !== 100) {
                Circle().width(5).height(5).fill(this.chromeUi().ACCENT).position({ x: 20, y: 3 })
              }
            }
            .alignContent(Alignment.Center)
          }
          .width(30).height(34).borderRadius(15)
          .backgroundColor(this.omniBtnHover === 'zoom' || this.zoomBubbleVisible
            ? this.chromeUi().BG_HOVER : Color.Transparent)
          .animation({ duration: 120, curve: Curve.EaseInOut })
          .onClick(() => {
            this.showSuggestions = false;
            this.toolsMenuVisible = false;
            this.zoomBubbleVisible = !this.zoomBubbleVisible;
            this.syncZoomFromPage();
          })
          .onHover((v: boolean) => {
            this.omniBtnHover = v ? 'zoom' : '';
            this.hoverTip = v ? ('缩放：' + this.zoomPercent.toString() + '%（点击调整）') : '';
          })
          .bindPopup(this.hoverTip.startsWith('缩放：') && !this.zoomBubbleVisible, {
            message: this.hoverTip, placement: Placement.Bottom, mask: false, enableArrow: false
          })

          // v2.66：翻译入口从右上角工具栏移入胶囊地址栏。沿用原有弹窗状态，
          // 只切换 translatePopupVisible，不碰 Web/controller，避免误触导致页面重载或崩溃。
          // 显隐由「自定义工具栏」的「翻译」开关（tbHas）实时控制。
          if (this.tbHas('translate')) {
            Button() {
              Text('文/A').fontSize(11).fontColor(this.translatePopupVisible ? this.chromeUi().ACCENT : this.chromeUi().TEXT_2)
                .fontWeight(FontWeight.Medium)
            }
            .width(30).height(34).borderRadius(15)
            .backgroundColor(this.omniBtnHover === 'translate' || this.translatePopupVisible
              ? this.chromeUi().BG_HOVER : Color.Transparent)
            .animation({ duration: 120, curve: Curve.EaseInOut })
            .onClick(() => {
              this.showSuggestions = false;
              this.translatePopupVisible = !this.translatePopupVisible;
              this.toolsMenuVisible = false;
            })
            .onHover((v: boolean) => {
              this.omniBtnHover = v ? 'translate' : '';
              this.hoverTip = v ? '翻译网页' : '';
            })
            .bindPopup(this.hoverTip === '翻译网页', {
              message: this.hoverTip, placement: Placement.Bottom, mask: false, enableArrow: false
            })
          }

          // Chrome 逻辑：未收藏=深灰空心星，已收藏=黄色实心星。
          // 关键：和左右两个按钮(放大镜/二维码)用完全相同的字体渲染管线 Text(Ico.FONT)，
          // 不要自绘 Path —— Path 走几何中心、字体走 baseline，两套基准永远对不齐。
          // 空心用双层实心星挖空：底层深灰实心 + 上层小一号背景色实心盖住中心，只留一圈边。
          Button() {
            if (this.currentBookmarked) {
              Text(Ico.starOn).fontFamily(Ico.FONT).fontSize(16).fontColor('#E6A700')
            } else {
              Stack() {
                Text(Ico.starOn).fontFamily(Ico.FONT).fontSize(16).fontColor(this.chromeUi().TEXT)
                Text(Ico.starOn).fontFamily(Ico.FONT).fontSize(12).fontColor(this.starCutoutColor())
              }
              .alignContent(Alignment.Center)
            }
          }
          .width(30).height(34).borderRadius(15).padding(0)
          .backgroundColor(this.omniBtnHover === 'star' ? this.chromeUi().BG_HOVER : Color.Transparent)
          .animation({ duration: 120, curve: Curve.EaseInOut })
          .onClick(() => { this.showSuggestions = false; this.toggleBookmark(); })
          .onHover((v: boolean) => {
            this.omniBtnHover = v ? 'star' : '';
            this.hoverTip = v ? '收藏本网站（Ctrl+D）' : '';
          })
          .bindPopup(this.hoverTip === '收藏本网站（Ctrl+D）', {
            message: this.hoverTip, placement: Placement.Bottom, mask: false, enableArrow: false
          })

          // 二维码按钮固定在胶囊地址栏内，显隐由「自定义工具栏」的「为此页面创建二维码」开关控制。
          if (this.tbHas('qr')) {
            Button() {
              Text(Ico.grid).fontFamily(Ico.FONT).fontSize(16).fontColor(this.chromeUi().ACCENT)
            }
            .width(30).height(34).borderRadius(15)
            .backgroundColor(this.omniBtnHover === 'qr' ? this.chromeUi().BG_HOVER : Color.Transparent)
            .animation({ duration: 120, curve: Curve.EaseInOut })
            .onClick(() => { this.showSuggestions = false; this.openQrForCurrent(); })
            .onHover((v: boolean) => {
              this.omniBtnHover = v ? 'qr' : '';
              this.hoverTip = v ? '生成当前网页二维码' : '';
            })
            .bindPopup(this.hoverTip === '生成当前网页二维码', {
              message: this.hoverTip, placement: Placement.Bottom, mask: false, enableArrow: false
            })
          }
        }
        .width('100%')
        .height(36)
        .padding({ left: 4, right: 4 })
        // 胶囊容器：常态灰底无边框，聚焦转白底 + 主题蓝发丝边，hover 底色加深。
        .backgroundColor(this.addressFocused ? this.chromeUi().SURFACE : (this.omniboxHover ? this.chromeUi().BG_HOVER : this.chromeUi().BG))
        .border({ width: this.addressFocused ? 1 : 0, color: this.chromeUi().ACCENT, radius: this.chromeUi().R_PILL })
        .animation({ duration: 160, curve: Curve.EaseInOut })
        .onHover((v: boolean) => { this.omniboxHover = v; })

        if (this.showSuggestions) {
          Column() {
            ForEach(this.suggestions, (s: SuggestionItem, idx: number) => {
              Row({ space: 10 }) {
                this.suggestionIcon(s, s.kind === 'search' ? '⌕' : (s.kind === 'bookmark' ? '☆' :
                  (s.kind === 'builtin' ? '⌂' : '◷')))
                Column() {
                  Text(s.title).fontSize(13)
                    .fontColor(idx === this.suggestIndex ? this.innerUi().ACCENT : this.innerUi().TEXT)
                    .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text() {
                    Span(s.detail.substring(0, s.matched))
                      .fontWeight(FontWeight.Bold).fontColor(this.innerUi().TEXT_2)
                    Span(s.detail.substring(s.matched)).fontColor(this.innerUi().TEXT_3)
                  }
                  .fontSize(11)
                  .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)
              }
              .width('100%').height(46)
              .padding({ left: 14, right: 10, top: 7, bottom: 7 })
              // 每一行自己画不透明底色：x86 ArkUI 上父 Column 的 backgroundColor
              // 在 position 溢出父 Stack 高度时可能不绘制，必须按行兜底。
              // 未按方向键时 Chrome 把默认项（第 0 行）画成浅灰底。
              .backgroundColor(idx === (this.suggestIndex >= 0 ? this.suggestIndex : 0)
                ? '#F1F3F4' : '#FFFFFF')
              .border({ width: { bottom: 1 }, color: '#F0F0F3' })
              // 只让真正的一条建议吃掉点击，空白处点击透传给网页输入框。
              .hitTestBehavior(HitTestMode.Block)
              .onHover((v: boolean) => {
                if (v) { this.suggestIndex = idx; this.prefetchSuggestion(s); }
              })
              .onClick(() => { this.applySuggestion(s); })
            }, (s: SuggestionItem) => s.kind + '|' + s.value + '|' + s.detail)
          }
          .width('100%')
          // x86 ArkUI 在固定高度父 Stack 里会把溢出子 Column 只画出第一行；
          // 必须显式给高度（按每行真实高度 46vp 计算），否则多行候选只显示 1~2 条。
          .height(this.suggestions.length * 46 + 16)
          .clip(false)
          .backgroundColor(this.innerUi().BG)
          .border({ width: 1, color: this.innerUi().BORDER, radius: 8 })
          .shadow({ radius: 8, color: '#33000000', offsetY: 3 })
          // 父容器不参与命中测试，只有每一行建议响应点击；否则透明的空白区域
          // 会盖住网页右上角的输入框，表现为"点了没反应"。
          .hitTestBehavior(HitTestMode.Transparent)
          // 用绝对定位浮在地址栏下方，并抬高层级；否则会被下面的 Web 区盖住，
          // 表现就是「有联想数据但下拉框根本看不见」。
          .position({ x: 0, y: 40 })
          .zIndex(1200)
        }

        // Chrome 式缩放气泡：显示内核真实比例 + 缩小/放大/重置（对齐 ZoomBubbleView）
        if (this.zoomBubbleVisible) {
          Row() {
            Row({ space: 8 }) {
              Text(this.zoomPercent.toString() + '%')
                .fontSize(13).fontColor(this.chromeUi().TEXT).fontWeight(FontWeight.Medium)
                .width(52).textAlign(TextAlign.Center)
              Button() {
                Text('-').fontSize(18).fontColor(this.chromeUi().TEXT).fontWeight(FontWeight.Medium)
              }
              .width(28).height(26).borderRadius(13)
              .backgroundColor(this.innerUi().SURFACE_2)
              .onClick(() => { this.adjustZoom(-1); })
              Button() {
                Text('+').fontSize(17).fontColor(this.chromeUi().TEXT).fontWeight(FontWeight.Medium)
              }
              .width(28).height(26).borderRadius(13)
              .backgroundColor(this.innerUi().SURFACE_2)
              .onClick(() => { this.adjustZoom(1); })
              Button('重置').height(26).fontSize(12).padding({ left: 10, right: 10 })
                .backgroundColor(this.innerUi().ACCENT_SOFT).fontColor('#2964D6')
                .onClick(() => { this.adjustZoom(0, true); })
            }
            .padding({ left: 10, right: 10, top: 6, bottom: 6 })
            .backgroundColor(this.innerUi().BG)
            .border({ width: 1, color: '#E0E0E6', radius: 8 })
            .shadow({ radius: 8, color: '#33000000', offsetY: 3 })
          }
          .width('100%')
          .justifyContent(FlexAlign.End)
          .position({ x: 0, y: 40 })
          .zIndex(1210)
          .hitTestBehavior(HitTestMode.Transparent)
        }
      }
      .layoutWeight(1)
      .height(36)
      // 关键：整条地址栏容器必须比下方 Web 高一层，否则下拉虽然在控件树里，
      // 却会被 Web 覆盖，表现为「输入框有内容但完全没有下拉窗口」。
      .zIndex(1200)

      // 地址栏右侧动作区：完全按 settings.toolbarButtons 的顺序与开关状态生成，
      // 开关与 ↑↓ 调整立即落实到真实工具栏（v2.80.1）。
      ForEach(this.toolbarActionIds(), (id: string) => {
        this.tbButton(id)
      }, (id: string) => id)

      // 三横杠：v2.69 起改用 ArkUI 原生 Menu（与标签右键菜单同一套系统菜单接口），
      // 不再自绘浮层；原生菜单作为独立弹窗显示，原生 Web 不会吃掉点击。
      Button() {
        Text(Ico.menu).fontFamily(Ico.FONT).fontSize(18).fontColor(this.chromeUi().TEXT)
      }
      .width(30).height(34).borderRadius(15)
      .backgroundColor(Color.Transparent)
      .onClick(() => { this.showSuggestions = false; })
      .onHover((v: boolean) => { this.hoverTip = v ? '菜单（工具与设置）' : ''; })
      .bindPopup(this.hoverTip === '菜单（工具与设置）', {
        message: this.hoverTip, placement: Placement.Bottom, mask: false, enableArrow: false
      })
      .bindMenu(this.toolsMenu(), { placement: Placement.BottomRight })
      .bindContextMenu(this.toolbarIconContextMenu(''), ResponseType.RightClick)

    }
    .width('100%')
    .height(48)
    .padding({ left: 6, right: 6 })
    .backgroundColor(this.uiTheme().toolbar)
    // 浮层必须抬到整条工具栏这一层：内部 Stack 的 zIndex 只在 Row 自己的
    // 层叠上下文里生效，仍会被后面的书签栏 Scroll 盖住。
    .zIndex(1200)
  }

  @Builder
  progressBar() {
    if (this.loading) {
      Progress({ value: this.progress, total: 100, type: ProgressType.Linear })
        .color('#2964D6')
        .height(2)
        .width('100%')
    }
  }

  /** 打开快捷方式编辑器：index<0 新增，>=0 编辑 */
  private qsOpenEditor(index: number): void {
    this.qsEditIndex = index;
    if (index >= 0 && index < this.quickSites.length) {
      this.qsEditName = this.quickSites[index].name;
      this.qsEditUrl = this.quickSites[index].url;
    } else {
      this.qsEditName = '';
      this.qsEditUrl = '';
    }
    this.qsShowEditor = true;
  }

  private async qsSave(): Promise<void> {
    const name: string = this.qsEditName.trim();
    let url: string = this.qsEditUrl.trim();
    if (name.length === 0) {
      promptAction.showToast({ message: '请输入名称', duration: 1500 });
      return;
    }
    if (url.length === 0) {
      promptAction.showToast({ message: '请输入网址', duration: 1500 });
      return;
    }
    if (!url.startsWith('http://') && !url.startsWith('https://')) { url = 'https://' + url; }
    const colors: string[] = ['#2932E1', '#0066FF', '#E6162D', '#FB7299', '#D32A2A',
      '#12B7F5', '#24292F', '#000000', '#7B4FD5', '#00897B'];
    if (this.qsEditIndex >= 0 && this.qsEditIndex < this.quickSites.length) {
      const old: QuickSite = this.quickSites[this.qsEditIndex];
      this.quickSites[this.qsEditIndex] = { name: name, url: url, color: old.color };
      const oldHost: string = urlHost(old.url);
      if (oldHost !== urlHost(url)) { await this.clearSiteIconCache(oldHost); }
    } else {
      this.quickSites = this.quickSites.concat([{
        name: name, url: url, color: colors[this.quickSites.length % colors.length]
      }]);
    }
    await this.store.saveQuickSites(this.quickSites);
    // 删除/改址后按干净缓存重新探测一次大图标，避免重新添加仍显示旧图标
    this.quickIconProbed.delete(urlHost(url));
    this.probeQuickSiteIcons();
    this.qsShowEditor = false;
    promptAction.showToast({ message: '已保存快捷方式', duration: 1200 });
  }

  private async qsDelete(index: number): Promise<void> {
    if (index < 0 || index >= this.quickSites.length) { return; }
    const host: string = urlHost(this.quickSites[index].url);
    this.quickSites = this.quickSites.filter((_s: QuickSite, i: number) => i !== index);
    await this.store.saveQuickSites(this.quickSites);
    await this.clearSiteIconCache(host);
    promptAction.showToast({ message: '已删除快捷方式', duration: 1200 });
  }

  @Builder
  qsQuickMenu(index: number) {
    Menu() {
      MenuItem({ content: '编辑' })
        .onClick(() => { this.qsOpenEditor(index); })
      MenuItem({ content: '删除' })
        .onClick(() => { this.qsDelete(index); })
    }
    .width(140)
  }

  // 起始页配色（v2.52「现代简洁」）：去掉生硬蓝标题与灰边框，用中性墨色 + 柔和白卡。
  /** 无痕窗口起始页配色：仿 Chrome 深色无痕主题 */
  // 起始页色板随 Chrome 外观模式（浅色/深色/设备）和无痕窗口共同决定。
  private homeBg(): string {
    return this.incognitoWindow ? '#202127' : (this.isDarkAppearance() ? '#202124' : '#F4F6FB');
  }
  private homeTitleColor(): string {
    return this.incognitoWindow ? '#F5F6FA' : (this.isDarkAppearance() ? '#E8EAED' : '#20242E');
  }
  // 辅助文字：浅灰在低分辨率屏上抗锯齿后发糊，用深一档的石板灰更锐利。
  private homeSubColor(): string {
    return this.incognitoWindow ? '#9AA0AA' : (this.isDarkAppearance() ? '#9AA0A6' : '#6B7280');
  }
  private homeInputBg(): string {
    return this.incognitoWindow ? '#33343C' : (this.isDarkAppearance() ? '#35363A' : '#FFFFFF');
  }
  private homeInputBorder(): string {
    return this.incognitoWindow ? '#45464F' : (this.isDarkAppearance() ? '#3C4043' : '#E6E9F0');
  }


  private errLine(tab: TabItem, idx: number): string {
    const lines: string[] = (tab.errorInfo ? tab.errorInfo : '').split('\n');
    return idx < lines.length ? lines[idx] : '';
  }

  /** 加载失败页：覆盖在 Web 之上，仿 Windows 浏览器样式，明确区分错误类型。 */
  @Builder
  errorPage(tab: TabItem) {
    Column() {
      Column({ space: 10 }) {
        Text(Ico.grid).fontFamily(Ico.FONT).fontSize(52).fontColor('#9AA0A6')
        Text(this.errLine(tab, 0)).fontSize(24).fontWeight(FontWeight.Medium).fontColor(this.innerUi().TEXT)
        Text('检查 ' + urlHost(tab.url) + ' 中是否有拼写错误，或稍后重试。')
          .fontSize(13).fontColor(this.innerUi().TEXT_2).textAlign(TextAlign.Center)
        if (this.errLine(tab, 1).length > 0) {
          Text(this.errLine(tab, 1)).fontSize(13).fontColor(this.innerUi().TEXT_2).textAlign(TextAlign.Center)
        }
        if (this.errLine(tab, 2).length > 0) {
          Text(this.errLine(tab, 2)).fontSize(12).fontColor('#8A8F94')
        }
        Button('重新加载').fontSize(14).margin({ top: 14 })
          .onClick(() => { this.setTabError(tab.id, ''); this.refresh(); })
      }
      .width('80%').constraintSize({ maxWidth: 620 })
    }
    .width('100%').height('100%')
    .backgroundColor(this.innerUi().BG)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  homePage() {
    // v2.52「现代简洁」：去掉壁纸底图与右下铅笔，柔和浅色背景 + 居中搜索框 + 精致卡片。
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        // 无痕窗口顶部标识：仿 Chrome 的深色无痕徽标
        if (this.incognitoWindow) {
          Row({ space: 10 }) {
            Text(Ico.circleDot).fontFamily(Ico.FONT).fontSize(26).fontColor('#F1F1F3')
            Text('无痕模式').fontSize(20).fontWeight(FontWeight.Medium).fontColor('#F1F1F3')
          }
          .margin({ top: 48, bottom: 8 })
          Text('在此窗口中浏览的内容不会保存到历史记录')
            .fontSize(12).fontColor('#A8A8B0').margin({ bottom: 18 })
        }

        // 品牌标识：克制的墨色标题 + 一行浅色副标，去掉旧版刺眼的大号蓝字。
        Column({ space: 6 }) {
          Text('追光浏览器')
            .fontSize(30)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.homeTitleColor())
            .letterSpacing(2)
          Text('追光而行，一搜即达')
            .fontSize(12)
            .fontColor(this.homeSubColor())
        }
        .margin({ top: this.incognitoWindow ? 20 : 84, bottom: 30 })

        // 搜索框：纯文本输入，不提供地址栏式下拉候选（避免候选/内联补齐干扰光标定位，也更轻）。
        Stack({ alignContent: Alignment.TopEnd }) {
          TextInput({ text: this.homeQuery, placeholder: '搜索或输入网址', controller: this.homeController })
            .width('100%').height(48)
            .fontSize(15)
            .backgroundColor(this.homeInputBg())
            .fontColor(this.homeTitleColor())
            .placeholderColor(this.homeSubColor())
            .border({ width: 1, color: this.homeInputBorder(), radius: 24 })
            .shadow({ radius: 16, color: '#1A2A4A12', offsetY: 3 })
            .padding({ left: 20, right: 78 })
            .onChange((value: string) => { this.updateHomeQuery(value); })
            .onSubmit(() => { this.submitHomeSearch(); })
            .onKeyEvent((event: KeyEvent) => { return this.handleHomeKey(event); })
            .onFocus(() => { this.homeFocused = true; })
            .onBlur(() => { this.homeFocused = false; })

          // 起始页独立搜索引擎选择胶囊（与地址栏引擎互不干扰，对齐 Chrome 引擎下拉勾选样式）
          Button() {
            Text(this.engineNameOf(this.homeEngineTemplate()).slice(0, 2) + ' ▾')
              .fontSize(11)
              .fontColor(this.homeSubColor())
          }
          .width(60).height(34).borderRadius(17)
          .backgroundColor(this.engineChipHover === 'home'
            ? (this.incognitoWindow || this.isDarkAppearance() ? '#3C4043' : '#E8EAED') : Color.Transparent)
          .margin({ top: 7, right: 8 })
          .onHover((v: boolean) => { this.engineChipHover = v ? 'home' : ''; })
          .onClick(() => { this.clearHomeSuggestions(); })
          .bindMenu(this.engineChooserMenu('home'), { placement: Placement.BottomRight })
        }
        .width('78%')
        .constraintSize({ maxWidth: 580 })
        .height(48)
        .zIndex(1200)

        // v2.61：去掉「常用网站」小标题，直接展示圆角方形卡片。
        Grid() {
          ForEach(this.quickSites, (site: QuickSite, idx: number) => {
            GridItem() {
              Stack({ alignContent: Alignment.TopEnd }) {
                Column({ space: 10 }) {
                  // 起始页统一 56vp 圆角卡：仅 >=64px / touch icon 的真实大图标满铺；
                  // 低清 favicon 不再以小图居中显示，直接用站点首字/首字母色块替代，
                  // 保证首页添加或原有网站视觉大小完全一致（不放大低清图、不垫底色）。
                  Stack() {
                    if (this.siteTileFullBleed(site.url) && this.siteIconFor(site.url).url.length > 0) {
                      Image(this.siteIconFor(site.url).url)
                        .width(56).height(56)
                        .objectFit(ImageFit.Cover)
                        .borderRadius(16)
                        .shadow({ radius: 12, color: this.incognitoWindow ? '#00000040' : '#1A1A1A1A', offsetY: 4 })
                        .onError(() => { this.markSiteIconFailed(site.url, this.siteIconFor(site.url).url); })
                    } else {
                      Column() {
                        Text(site.name.charAt(0))
                          .fontSize(26)
                          .fontColor('#FFFFFF')
                          .fontWeight(FontWeight.Bold)
                      }
                      .width(56).height(56)
                      .borderRadius(16)
                      .backgroundColor(site.color)
                      .shadow({ radius: 12, color: this.incognitoWindow ? '#00000040' : site.color + '55', offsetY: 4 })
                      .justifyContent(FlexAlign.Center)
                    }
                  }
                  .width(56).height(56)
                  Text(site.name)
                    .fontSize(12)
                    .fontColor(this.homeTitleColor())
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .onClick(() => { this.navigateTo(site.url); })

                // 常驻三点编辑入口：hover 只改变透明度，绝不卸载节点。
                Text(Ico.ellipsis).fontFamily(Ico.FONT)
                  .fontSize(15)
                  .fontColor(this.qsHoverIndex === idx ? this.innerUi().TEXT : this.innerUi().TEXT_3)
                  .backgroundColor(this.homeInputBg())
                  .borderRadius(9)
                  .width(22).height(19)
                  .textAlign(TextAlign.Center)
                  .opacity(this.qsHoverIndex === idx ? 1 : 0.8)
                  .shadow({ radius: 4, color: '#22000000' })
                  .bindMenu(this.qsQuickMenu(idx))
              }
              .width(82)
              .onHover((v: boolean) => {
                if (v) { this.qsHoverIndex = idx; this.qsMenuIndex = idx; }
                else if (this.qsHoverIndex === idx) { this.qsHoverIndex = -1; }
              })
            }
          }, (site: QuickSite) => site.url + '_' + site.name)

          // 新增快捷方式卡片：结构与站点卡片一致，圆角方形 + 虚化加号。
          GridItem() {
            Stack({ alignContent: Alignment.TopEnd }) {
              Column({ space: 10 }) {
                Column() {
                  Text(Ico.plus).fontFamily(Ico.FONT)
                    .fontSize(28)
                    .fontColor(this.homeSubColor())
                    .fontWeight(FontWeight.Medium)
                }
                .width(56).height(56)
                .borderRadius(16)
                .backgroundColor(this.incognitoWindow || this.isDarkAppearance() ? '#35363A' : '#FFFFFFA0')
                .border({ width: 1, color: (this.incognitoWindow || this.isDarkAppearance()) ? '#4A4D51' : '#D9DEE8', style: BorderStyle.Dashed })
                .justifyContent(FlexAlign.Center)
                Text('添加网址')
                  .fontSize(12)
                  .fontColor(this.homeSubColor())
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .onClick(() => { this.qsOpenEditor(-1); })
            }
            .width(82)
            .onHover((v: boolean) => {
              if (v) { this.qsHoverIndex = -100; }
              else if (this.qsHoverIndex === -100) { this.qsHoverIndex = -1; }
            })
          }
        }
        .columnsTemplate('1fr 1fr 1fr 1fr')
        .rowsGap(20)
        .width('78%')
        .margin({ top: 48 })
        .constraintSize({ maxWidth: 580 })
      }
      .width('100%')
      .height('100%')
      .justifyContent(FlexAlign.Start)
      .alignItems(HorizontalAlign.Center)
      .backgroundColor(this.homeBg())
      // 点击起始页空白处收起地址栏/搜索框的联想浮层（Chrome 行为）。
      .onClick(() => { this.clearSuggestions(); this.clearHomeSuggestions(); })

      // 快捷方式编辑浮层：全屏遮罩 + 居中卡片，点遮罩空白处关闭
      if (this.qsShowEditor) {
        Stack({ alignContent: Alignment.Center }) {
          // 遮罩层：点击空白处关闭，避免浮层点了没反应的零碎感
          Column()
            .width('100%').height('100%')
            .backgroundColor('#66000000')
            .onClick(() => { this.qsShowEditor = false; })
          Column() {
            Text(this.qsEditIndex >= 0 ? '编辑快捷方式' : '添加网址快捷方式')
              .fontSize(17).fontWeight(FontWeight.Medium).margin({ bottom: 14 })
              .fontColor(this.innerUi().TEXT)
            Text('名称')
              .fontSize(12).fontColor(this.innerUi().TEXT_2).alignSelf(ItemAlign.Start).margin({ bottom: 4 })
            TextInput({ text: this.qsEditName, placeholder: '例如：哔哩哔哩' })
                   .placeholderColor(this.innerUi().TEXT_3)
              .fontSize(14).height(40).margin({ bottom: 12 })
              .onChange((v: string) => { this.qsEditName = v; })
            Text('网址')
              .fontSize(12).fontColor(this.innerUi().TEXT_2).alignSelf(ItemAlign.Start).margin({ bottom: 4 })
            TextInput({ text: this.qsEditUrl, placeholder: 'https://www.bilibili.com' })
                   .placeholderColor(this.innerUi().TEXT_3)
              .fontSize(13).height(40).margin({ bottom: 18 })
              .onChange((v: string) => { this.qsEditUrl = v; })
            Row({ space: 12 }) {
              Button('取消').fontSize(13).backgroundColor(this.innerUi().CHIP).fontColor(this.innerUi().TEXT)
                .layoutWeight(1)
                .onClick(() => { this.qsShowEditor = false; })
              Button('保存').fontSize(13).layoutWeight(1)
                .onClick(() => { this.qsSave(); })
            }
            .width('100%')
          }
          .padding(22)
          .backgroundColor(this.innerUi().BG)
          .borderRadius(14)
          .shadow({ radius: 16, color: '#44000000' })
          .width('86%')
          .constraintSize({ maxWidth: 420 })
          .onClick((_e: ClickEvent) => { /* 卡片内点击不冒泡关闭 */ })
        }
        .width('100%').height('100%')
        .position({ x: 0, y: 0 })
        .zIndex(1500)
      }
    }
    .width('100%').height('100%')
  }

  @Builder
  webView(tab: TabItem) {
    Web({
      // v2.71：不能用 src 直接导航。src 会在控制器 attach（= setCustomUserAgent 生效）之前
      // 就开始加载，页面早期脚本读到引擎默认 UA，UA 嗅探站点会选错布局。
      // 首次导航统一放到 onControllerAttached 里、applyUserAgent 之后执行。
      src: '',
      controller: tab.controller
    })
      .width('100%')
      .layoutWeight(1)
      // 兜底：x86 ArkUI 有时不会把网页点击转成 TextInput 的 blur，主动关掉联想框。
      // v2.60：按「这个 Web 属于哪一侧」切焦点，反转/上下布局都适用。
      .onClick(() => {
        this.clearSuggestions();
        this.clearHomeSuggestions();
        if (this.splitActive) { this.focusSplit(this.splitRole(tab.id)); }
      })
      // 焦点落在网页里时，根容器的 onKeyEvent 收不到按键，F5/Ctrl+* 会被吞掉。
      // 这里把 Web 自身的按键也转发给统一处理器；返回 false 时网页仍可正常输入。
      .onKeyEvent((event: KeyEvent) => { return this.handleKeyEvent(event); })
      // Chrome：鼠标侧键后退/前进，直接作用于鼠标所在 Web 对应的标签
      .onMouse((event: MouseEvent) => {
        if (event.action !== MouseAction.Press) { return; }
        if (event.button === MouseButton.Back) {
          try { tab.controller.backward(); } catch (e) { /* ignore */ }
          setTimeout(() => { this.refreshNavButtons(); }, 120);
        } else if (event.button === MouseButton.Forward) {
          try { tab.controller.forward(); } catch (e) { /* ignore */ }
          setTimeout(() => { this.refreshNavButtons(); }, 120);
        }
      })
      // ArkWeb 报告网页全屏：内核只铺满 Web 区，这里同时隐藏浏览器 UI 才是沉浸式全屏。
      .onFullScreenEnter((event: FullScreenEnterEvent) => {
        this.enterWebFullscreen(event.handler);
      })
      .onFullScreenExit(() => {
        this.fullscreenExitHandler = undefined;
        this.restoreWindowAfterFullscreen();
      })
      // 站点摄像头/麦克风/MIDI/传感器权限：按站点记忆，弹窗只问一次
      .onPermissionRequest((event: OnPermissionRequestEvent) => {
        this.handlePermissionRequest(event);
      })
      .onControllerAttached(() => {
        // 控制器与 Web 绑定后设置 UA（setCustomUserAgent 在绑定前调用会抛 17100001）
        this.applyUserAgent(tab.controller);
        this.attachDownloadDelegate(tab.controller);
        // 同一个 Web 组件可能重复触发 attached；代理重复注册会在销毁时留下野指针
        if (this.proxyRegisteredTabs.indexOf(tab.id) < 0) {
          this.attachPasswordBridge(tab.controller);
          this.proxyRegisteredTabs.push(tab.id);
        }
        // 隐藏标签切回可见时控制器才 attach；钩子与补加载都放在这里兜底。
        try { tab.controller.runJavaScript(this.browserHooksScript()).catch(() => {}); } catch (e) { /* ignore */ }
        // v2.71：首次导航必须在 applyUserAgent 之后。src 留空就是为了把导航权交给这里，
        // 让页面的早期脚本（UA 嗅探、viewport 判断）看到最终 UA，而不是引擎默认 UA。
        // 同时把 Referer 一起带上，原来的「src 先加载、这里再带 Referer 重载一次」不再需要。
        if (!tab.home && tab.feature.length === 0 && tab.url.length > 0 &&
            this.loadedTabIds.indexOf(tab.id) < 0 &&
            this.attachedNavTabs.indexOf(tab.id) < 0 && tab.id === this.activeTabId) {
          this.attachedNavTabs.push(tab.id);
          setTimeout(() => {
            if (tab.id !== this.activeTabId || this.loadedTabIds.indexOf(tab.id) >= 0) { return; }
            try {
              const ref: string = tab.referer ?? '';
              if (ref.length > 0) {
                const headers: Array<webview.WebHeader> = [{ headerKey: 'Referer', headerValue: ref }];
                tab.controller.loadUrl(tab.url, headers);
              } else {
                tab.controller.loadUrl(tab.url);
              }
            } catch (e) { /* ignore */ }
          }, 80);
        }
      })
      .javaScriptAccess(this.siteContentState(tab.url, 'javascript',
        this.settings.javascriptEnabled ? 'allow' : 'block') === 'allow')
      // v2.71：document-start 注入，必须早于站点脚本，否则 UA/方向嗅探已经选完模板。
      .runJavaScriptOnDocumentStart(this.desktopCompatScripts())
      .domStorageAccess(true)
      .onlineImageAccess(true)
      .imageAccess(this.siteContentState(tab.url, 'images',
        this.settings.imageAccess ? 'allow' : 'block') === 'allow')
      // 允许加载 file://：本地文档选择器已把文件复制进本应用沙箱，仅此来源可被加载
      .fileAccess(true)
      // 对齐 Chrome 桌面默认的兼容混合内容策略：HTTPS 页面中 HTTP 子资源/上传接口不被一刀切拦截
      .mixedMode(MixedMode.Compatible)
      // 关闭内核原生缩放（手势 + Ctrl+滚轮/按键）：ArkWeb zoom(<1) 受「网页内容宽度」
      // 限制无法真正缩小到 100% 以下，且原生 Ctrl 缩放改 browser zoom 不走
      // onScaleChange/visualViewport.scale。统一由应用接管并写入 CSS 根 zoom，
      // 双向缩放真实生效且工具读到的就是页面真实比例。
      .zoomAccess(false)
      .forceEnableZoom(true)
      .zoomControlAccess(false)
      // Ctrl+滚轮：按 Chrome 档位连续缩放，并即时弹出放大镜菜单显示实时比例（对齐华为浏览器）。
      .onAxisEvent((event: AxisEvent) => {
        if (tab.id !== this.activeTabId) { return; }
        let ctrl: boolean = false;
        try { ctrl = event.getModifierKeyState?.(['Ctrl']) === true; } catch (e) { /* ignore */ }
        if (!ctrl || event.action === AxisAction.END || event.action === AxisAction.CANCEL) { return; }
        const v: number = event.getVerticalAxisValue();
        if (Math.abs(v) < 0.01) { return; }
        const now: number = Date.now();
        if (now - this.ctrlWheelZoomAt < 90) { return; }
        this.ctrlWheelZoomAt = now;
        // 真机实测该设备 Ctrl+滚轮向下为正轴值：正=缩小，负=放大（与 Chrome 手势一致）
        this.adjustZoom(v > 0 ? -1 : 1);
      })
      .geolocationAccess(true)
      .onGeolocationShow((event: OnGeolocationShowEvent) => { this.handleGeolocationShow(event); })
      .databaseAccess(true)
      // v2.69：桌面 UA 下强制忽略网页的 viewport meta。校园网门户常用
      // `width=640px, target-densitydpi=device-dpi`，真机高 DPI 下会把整页放大/错位；
      // 显式关掉 metaViewport 后按默认桌面布局渲染，与 Chrome 桌面一致。
      // 只有用户主动切到 mobile UA 时才保留移动端 viewport 行为。
      .metaViewport(this.settings.userAgentMode === 'mobile')
      // v2.48：同主标签，允许有声视频自动播放；否则 B 站等站点会因内核手势门槛
      // 把 video.muted 置 true 静音起播（详见 splitPane 处注释）。默认 true 是平台行为，不是站点设置。
      .mediaPlayGestureAccess(false)
      // Chromium 外观模式（浅色/深色/设备）驱动 prefers-color-scheme：
      // 深色=On、设备=Auto、浅色=Off；「强制深色阅读」是独立的 forceDarkAccess，
      // 会把不支持暗色样式的浅色页面也反转为暗色，二者不混淆。
      .darkMode(this.webDarkMode())
      .forceDarkAccess(this.settings.darkMode)
        .onTitleReceive((event: OnTitleReceiveEvent) => {
          // 闭包里的 tab 是创建 Web 时的旧对象，原地改属性 ArkUI 观测不到；
          // 必须从 tabs 数组按 id 实时替换（ForEach key 含 title，替换后强制重绘）。
          if (event.title) { this.setTabTitle(tab.id, event.title); }
        })
        // 开发者工具：收集网页 console 日志。返回 false 保留内核默认打印，不影响原行为。
        .onConsole((event: OnConsoleEvent) => {
          this.recordDevLog(tab.id, event.message);
          return false;
        })
      // 网页文件上传：<input type="file"> 点击时接管，拉起系统文件选择器并回传 uri
      .onShowFileSelector((event: OnShowFileSelectorEvent) => {
        const ctx: common.UIAbilityContext | undefined = this.context;
        if (!ctx) { return false; }
        const mode: number = event.fileSelector.getMode();
        // FileSelectorMode: FileOpenMode=0, FileOpenMultipleMode=1, FileOpenFolderMode=2
        const multiple: boolean = mode === 1 || mode === 2;
        handleWebFileSelector(event, ctx, multiple);
        return true;
      })
      // 接收网页真实 favicon：落盘给书签用，同时回填当前标签，
      // 否则垂直标签折叠后所有网站都只是一个灰色圆点，无法一眼分辨。
      .onFaviconReceived((event: OnFaviconReceivedEvent) => {
        if (!this.context || !event.favicon) { return; }
        // v2.49：闭包里的 tab 是创建 Web 时的旧对象，直接读 tab.url 会拿到旧网址，
        // 导航到 B 后仍把图标按 A 的 host 落盘。从 tabs 数组实时取当前地址。
        const cur: TabItem | undefined = this.tabs.find((t: TabItem) => t.id === tab.id);
        // 回调可能早于 onPageBegin 到达，此时 tab.url 仍是起始页，不能在这里因空 host 丢弃。
        const callbackHost: string = urlHost(cur ? cur.url : tab.url);
        const seq: number = this.tabNavSeq.get(tab.id) ?? 0;
        const pixel: image.PixelMap = event.favicon as image.PixelMap;
        const self = this;
        setTimeout(() => {
          const live: TabItem | undefined = self.tabs.find((t: TabItem) => t.id === tab.id);
          if (!live) { return; }
          const liveHost: string = urlHost(live.url);
          if (liveHost.length === 0) { return; }
          // 只在「导航代次已变 + 回调站点与当前站点确实跨站」时丢弃迟到回调；
          // 回调时还在起始页/旧 URL 的情况按实时地址落盘，避免丢掉唯一一次 favicon 回调。
          if ((self.tabNavSeq.get(tab.id) ?? 0) !== seq && callbackHost.length > 0 &&
              callbackHost !== liveHost && !self.sameRegistrableDomain(callbackHost, liveHost)) {
            return;
          }
          self.captureTabFavicon(tab.id, live.url, pixel);
        }, 350);
      })
      .onPageBegin((event: OnPageBeginEvent) => {
        this.tabNavSeq.set(tab.id, (this.tabNavSeq.get(tab.id) ?? 0) + 1);
        const li: number = this.loadedTabIds.indexOf(tab.id);
        if (li >= 0) { this.loadedTabIds.splice(li, 1); }
        // 重新导航先清掉上一次的错误页，避免成功加载后仍盖着旧错误。
        if (tab.errorInfo) { this.setTabError(tab.id, ''); }
        // 真机局部件：ArkWeb 对部分本地 file://docs/ 页面会回调「file://」空路径，
        // 绝不能用它覆盖真实 tab.url 与地址栏，否则随后刷新会把页面洗成空白。
        const badFileUrl: boolean = event.url.length <= 'file:///'.length ||
          /^file:\/\/\/?$/.test(event.url);
        if (event.url && !badFileUrl) {
          // v2.49：跨域导航先清旧图标（内部用 tab.url 旧值比较），再更新地址。
          this.clearTabFavicon(tab.id, event.url);
          tab.url = event.url;
          tab.home = false;
          if (tab.id === this.activeTabId) {
            this.addressInput = event.url;
          }
          if (tab.id === this.activeTabId) {
            // 离开扩展商店页面时清空横条状态，避免普通网页顶部残留安装按钮
            const u: string = event.url.toLowerCase();
            const onStore: boolean = u.indexOf('microsoftedge.microsoft.com/addons') >= 0 ||
              u.indexOf('edge.microsoft.com/addons') >= 0 ||
              u.indexOf('chromewebstore.google.com') >= 0 ||
              u.indexOf('chrome.google.com/webstore') >= 0;
            if (!onStore && !this.extInstallBusy) { this.storeBarMessage = ''; }
          }
        }
        this.markTabLoading(tab.id, true);
        // document-start 脚本必须在页面脚本之前尽量早注入；隐藏标签也要注入。
        this.injectUserScript(tab, tab.controller, true);
      })
      .onPageEnd((event: OnPageEndEvent) => {
        // 必须用本 Web 自己的 controller：关闭标签瞬间 activeTabId 已切换，
        // 若这里取全局 active controller，回调会拿到另一个标签的对象而崩溃。
        const c: webview.WebviewController = tab.controller;
        const url: string = event.url ? event.url : tab.url;
        if (this.loadedTabIds.indexOf(tab.id) < 0) { this.loadedTabIds.push(tab.id); }
        // v2.67.1：首次冷启动黑屏自愈。仅本次会话第一个加载完成的真实网页做一次延迟重载：
        // 冷启动时渲染进程/surface 尚未就绪，DOM 虽完成但画面全黑，且整个会话后续导航都黑。
        // 延迟 1.2s 让内核完成合成后再 reload 一次即可恢复；实例字段保证每进程只做一次，
        // 起始页/功能页/错误页不触发。
        if (!this.coldStartReloadDone && tab.id === this.activeTabId &&
            !tab.home && tab.feature.length === 0 &&
            url.length > 0 && !url.startsWith('about:') && !url.startsWith('khpack://') &&
            !url.startsWith('file://') &&
            (tab.errorInfo ?? '').length === 0) {
          this.coldStartReloadDone = true;
          const self = this;
          setTimeout(() => {
            // 用实时数组和实时 controller：闭包里的 tab 是旧对象；此时若用户已导航到别的网址，
            // 或标签已关闭，就不要打扰当前页面。
            const cur: TabItem | undefined = self.tabs.find((t: TabItem) => t.id === tab.id);
            if (!cur || cur.id !== self.activeTabId || cur.home || cur.feature.length > 0) { return; }
            if (cur.url !== url || (cur.errorInfo ?? '').length > 0) { return; }
            // API23 的 WebviewController 用 refresh() 重载当前页（无 reload()）。
            try { cur.controller.refresh(); } catch (e) { /* ignore */ }
          }, 1200);
        }
        // 即使这个标签此刻不在前台，也要收回它自己的加载状态；
        // 否则切回来时全局进度条会假装在加载。
        this.markTabLoading(tab.id, false);
        // 页面加载完成后 opportunistic 抓一次真实缩略图，新开网址首次悬停即可有图。
        setTimeout(() => {
          const cur: TabItem | undefined = this.tabs.find((t: TabItem) => t.id === tab.id);
          if (cur && cur.url === url && !cur.home && cur.feature.length === 0) {
            this.captureTabThumbnail(cur);
            this.schedulePdfThumbnail(cur);
          }
        }, 150);
        if (tab.id === this.activeTabId) {
          // onPageEnd 当刻内核历史栈可能尚未就绪，立即刷一次 + 延迟补一次，
          // 避免「导航已成功但前进/后退一直是灰的」。
          this.refreshNavButtons();
          setTimeout(() => { this.refreshNavButtons(); }, 200);
          this.refreshBookmarkState();
          this.applyPendingZoom(tab, c);
          this.preconnectForPage(tab, c);
        }
        // 闭包里的 tab 是建 Web 时的旧对象，title 可能还是 URL 派生的临时名；
        // 必须从 tabs 数组按 id 取实时标题，历史里才会存页面真实名称（联想候选据此显示）。
        const liveTab: TabItem | undefined =
          this.tabs.find((t: TabItem) => t.id === tab.id);
        this.recordHistory(url, liveTab && liveTab.title.length > 0
          ? liveTab.title : tab.title);
        this.persistSession();
        // Chromium IconCacheImpl：页面加载完从 DOM 收集 apple-touch-icon / 大尺寸图标，
        // 供起始页与联想显示清晰大图标，避免把 16/32px favicon 放大铺满。
        this.discoverLargeIcon(url, c);
        this.refreshIconForOpenedPage(url);
        this.injectUserScript(tab, c, false);
        // 密码保存按钮 + 自动填充合并为一次注入；重试在页面内完成，减少跨进程开销。
        this.preparePageForms(url, c, tab.id);
        this.maybeAutoTranslatePrompt(tab, c, url).catch(() => {});
        if (this.batchOpening && tab.id === this.activeTabId) {
          this.continueBatchOpening();
        }
      })
      .onErrorReceive((event: OnErrorReceiveEvent) => {
        // 只把主文档的网络错误显示为整页错误：图片/脚本等子资源失败不应盖住整页。
        let failedUrl: string = '';
        try { failedUrl = event.request.getRequestUrl(); } catch (e) { failedUrl = ''; }
        const main: string = tab.url.length > 0 ? tab.url : tab.initUrl;
        const isMain: boolean = failedUrl.length === 0 || failedUrl === main ||
          urlOrigin(failedUrl) === urlOrigin(main);
        if (!isMain || failedUrl.startsWith('data:') || failedUrl.startsWith('about:')) { return; }
        let code: number = 0;
        let info: string = '';
        try { code = event.error.getErrorCode(); info = event.error.getErrorInfo(); } catch (e) { /* ignore */ }
        const parts: string[] = this.describeLoadError(code, info);
        this.setTabError(tab.id, parts.join('\n'));
        this.markTabLoading(tab.id, false);
      })
      .onHttpErrorReceive((event: OnHttpErrorReceiveEvent) => {
        // HTTP 4xx/5xx（404/403/500 等）：只有主文档才算整页失败。
        let failedUrl: string = '';
        let status: number = 0;
        try { failedUrl = event.request.getRequestUrl(); } catch (e) { failedUrl = ''; }
        try { status = event.response.getResponseCode(); } catch (e) { status = 0; }
        if (status < 400) { return; }
        const main: string = tab.url.length > 0 ? tab.url : tab.initUrl;
        if (failedUrl.length > 0 && urlOrigin(failedUrl) !== urlOrigin(main)) { return; }
        const label: string = status === 404 ? '页面不存在（404）' :
          status === 403 ? '没有权限访问（403）' :
          status >= 500 ? '网站服务器出错（' + status.toString() + '）' :
          '网站返回错误（' + status.toString() + '）';
        const hint: string = status === 404 ? '该网址对应的页面不存在，请检查地址是否完整。' :
          '网站服务器返回了错误状态，属于网站自身问题，不是本机网络故障。';
        this.setTabError(tab.id, [label, hint, 'HTTP ' + status.toString()].join('\n'));
        this.markTabLoading(tab.id, false);
      })
      .onProgressChange((event: OnProgressChangeEvent) => {
        // 后台标签的进度也记下来，但只投影当前标签到界面。
        this.markTabProgress(tab.id, event.newProgress);
      })
      .onLoadIntercept((event: OnLoadInterceptEvent) => {
        // 返回 true 会阻止默认加载。这里只做两件事：
        // 1) B站移动/桌面域名横跳：页面内部 JS 重定向到 m.bilibili.com 时，
        //    地址栏输入那条链路不会触发，必须在拦截层统一规范化成 www 后重新加载。
        //    规范化后的 www URL 再次进入本回调时 normalizeMobileUrl 返回原值，不会递归。
        // 2) 其余链接不拦截，在当前 WebView 内打开，仅同步地址栏。
        const url: string = event.data.getRequestUrl();
        if (url.length > 0) {
          // 脚本猫 / 油猴 / GreasyFork 等商店的 .user.js 安装链接统一接管，
          // 避免无扩展时只显示一页 JS 源码；同步充当 window.external.Scriptcat 宿主。
          if (this.scriptPolyfill && event.data.isMainFrame() && this.isUserScriptInstallUrl(url)) {
            void this.installScriptFromLink(url, tab.id);
            return true;
          }
          // v2.43：外协议交给系统应用，绝不留在 WebView 里白屏。
          if (this.openExternalProtocol(url)) { return true; }
          const normalized: string = normalizeMobileUrl(url);
          if (normalized !== url) {
            try { tab.controller.loadUrl(normalized); } catch (err) { return false; }
            return true;
          }
          // 地址栏只由 onPageBegin 的主帧导航同步；此处按请求 URL 更新会被子资源
          // （含 file:// 空请求）覆盖成 file://，造成真机打开本地 HTML 后地址栏错乱。
        }
        return false;
      })
      .onInterceptRequest((event: OnInterceptRequestEvent) => {
        return this.onIntercept(event, tab.url);
      })
      .onDownloadStart((event: OnDownloadStartEvent) => {
        // 委托已接管时会落库带路径的记录，这里不要再写一条"仅记录"的重复项
        if (event.url && !this.downloadDelegateReady) {
          this.recordDownload(event.url);
        }
      })
      .onContextMenuShow((event: OnContextMenuShowEvent) => {
        if (!event) { return false; }
        // 修复：非拆分态 splitRole() 恒返回 ''（设计如此），不能据此 return false，
        // 否则普通网页的空白处/选中文本右键菜单全部丢失。非拆分时统一按 'left' 处理。
        const role: string = this.splitRole(tab.id);
        const side: string = role === '' ? 'left' : role;
        return this.handleContextMenu(event, side);
      })
      .onContextMenuHide(() => {
        this.ctxVisible = false;
      })
      // v2.43：系统文件拖入网页区 → 新标签打开，借鉴 Chromium 158 DragDropAdapter 思路
      .allowDrop([uniformTypeDescriptor.UniformDataType.FILE_URI,
        uniformTypeDescriptor.UniformDataType.FILE])
      .onDrop((event: DragEvent) => { this.handleDroppedFiles(event); })
      // v2.60：可见性统一由 allTabsStack 的外层容器控制，Web 自身不再二次隐藏。
      .visibility(Visibility.Visible)
  }

  /** 开发者工具：网站基础信息 + 控制台日志 + 简易 JS 执行，轻量起步，逐步扩充 */
  @Builder
  devtoolsPanel() {
    Column() {
      Row() {
        Column() {
          Text('开发者工具')
            .fontSize(20).fontWeight(FontWeight.Bold).fontColor(this.innerUi().TEXT)
          Text('页面概览、DOM 结构、网络资源、本地存储、控制台日志与 JS 执行（基于 ArkWeb 页面侧真实数据）。')
            .fontSize(12).fontColor('#80868B').margin({ top: 2 })
        }.alignItems(HorizontalAlign.Start).layoutWeight(1)
        Button('刷新信息').height(32).fontSize(12)
          .onClick(() => { this.devCollectInfo(); })
      }.width('100%').margin({ top: 20, bottom: 16 })

      // 顶部横向切换菜单：基础信息 / 元素 / 网络 / 存储（圈底 + 悬停与选中反馈）
      Row({ space: 10 }) {
        ForEach(['info', 'elements', 'network', 'storage'], (key: string) => {
          Button(key === 'info' ? '基础信息' : (key === 'elements' ? '元素' :
            (key === 'network' ? '网络' : '存储')))
            .height(32).fontSize(13)
            .fontColor(this.devTab === key ? '#FFFFFF' : this.innerUi().ACCENT)
            .backgroundColor(this.devTab === key ? '#2964D6'
              : (this.devTabHover === key ? this.innerUi().HOVER : this.innerUi().ACCENT_SOFT))
            .border({ width: 1, color: this.devTab === key ? '#2964D6' : this.innerUi().BORDER,
              radius: 16 })
            .padding({ left: 14, right: 14 })
            .onHover((v: boolean) => { this.devTabHover = v ? key : ''; })
            .onClick(() => { this.devTab = key; })
        }, (key: string) => key)
      }
      .width('100%').margin({ bottom: 14 })

      Scroll() {
        Column({ space: 14 }) {
          // ===== 基础信息（JS 采集的真实信息）=====
          if (this.devTab === 'info') {
            Column({ space: 8 }) {
              Text('基础信息').fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.innerUi().TEXT)
              if (this.devInfoLines.length === 0) {
                Text('打开网页标签后点右上角「刷新信息」。')
                  .fontSize(12).fontColor('#9AA0A6').padding({ top: 6, bottom: 6 })
              } else {
                ForEach(this.devInfoLines, (line: string, idx: number) => {
                  this.devInfoLine(line)
                }, (line: string, idx: number) => idx.toString() + '|' + line)
              }
            }
            .width('100%').padding(14)
            .backgroundColor('#F8F9FA').borderRadius(10)
          }

          // ===== 元素：DOM 结构摘要 =====
          if (this.devTab === 'elements') {
            Column({ space: 8 }) {
              Text('元素（DOM 结构摘要）').fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.innerUi().TEXT)
              if (this.devDomLines.length === 0) {
                Text('暂无 DOM 信息，点「刷新信息」采集。').fontSize(12).fontColor('#9AA0A6')
              } else {
                ForEach(this.devDomLines, (line: string, idx: number) => {
                  Text(line).fontSize(11).fontColor(this.innerUi().TEXT_2)
                    .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                }, (line: string, idx: number) => idx.toString() + '|' + line)
              }
            }
            .width('100%').padding(14)
            .backgroundColor(this.innerUi().SURFACE).borderRadius(10)
          }

          // ===== 网络：真实资源加载耗时 =====
          if (this.devTab === 'network') {
            Column({ space: 8 }) {
              Text('网络（PerformanceResourceTiming）')
                .fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.innerUi().TEXT)
              if (this.devNetworkLines.length === 0) {
                Text('暂无资源请求记录，点「刷新信息」采集。').fontSize(12).fontColor('#9AA0A6')
              } else {
                ForEach(this.devNetworkLines, (line: string, idx: number) => {
                  Text(line.replace('|', '  ')).fontSize(11).fontColor(this.innerUi().TEXT_2)
                    .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                }, (line: string, idx: number) => idx.toString() + '|' + line)
              }
            }
            .width('100%').padding(14)
            .backgroundColor(this.innerUi().SURFACE).borderRadius(10)
          }

          // ===== 存储：本地/会话存储 =====
          if (this.devTab === 'storage') {
            Column({ space: 8 }) {
              Text('存储（localStorage / sessionStorage）')
                .fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.innerUi().TEXT)
              if (this.devStorageLines.length === 0) {
                Text('暂无存储项，点「刷新信息」采集。').fontSize(12).fontColor('#9AA0A6')
              } else {
                ForEach(this.devStorageLines, (line: string, idx: number) => {
                  Text(line.replace('|', '  ')).fontSize(11).fontColor(this.innerUi().TEXT_2)
                    .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                }, (line: string, idx: number) => idx.toString() + '|' + line)
              }
            }
            .width('100%').padding(14)
            .backgroundColor(this.innerUi().SURFACE).borderRadius(10)
          }

          // ===== JS 执行：运行按钮放在标题行右侧 =====
          Column({ space: 8 }) {
            Row() {
              Text('执行 JavaScript').fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.innerUi().TEXT)
                .layoutWeight(1)
              Button('运行').height(28).fontSize(12)
                .onClick(() => { this.devRunJs(); })
            }.width('100%')
            TextInput({ placeholder: '输入表达式，例如 document.title', text: this.devJsInput })
                    .placeholderColor(this.innerUi().TEXT_3)
              .width('100%').height(36).fontSize(13)
              .onChange((v: string) => { this.devJsInput = v; })
              .onSubmit(() => { this.devRunJs(); })
            if (this.devJsOutput.length > 0) {
              Text(this.devJsOutput).fontSize(12).fontColor('#37474F')
                .width('100%').padding(10).backgroundColor(this.innerUi().BG)
                .border({ width: 1, color: '#E0E0E6', radius: 6 })
                .textOverflow({ overflow: TextOverflow.Ellipsis }).maxLines(8)
            }
          }
          .width('100%').padding(14)
          .backgroundColor('#F8F9FA').borderRadius(10)

          // ===== 控制台日志 =====
          Column({ space: 8 }) {
            Row() {
              Text('控制台日志（' + this.devVisibleLogs().length + '）')
                .fontSize(15).fontWeight(FontWeight.Bold).fontColor(this.innerUi().TEXT)
                .layoutWeight(1)
              Button('清空').height(28).fontSize(12)
                .onClick(() => { this.devLogs = []; })
            }.width('100%')
            if (this.devVisibleLogs().length === 0) {
              Text('暂无日志。打开网页后，页面输出的信息会显示在这里。')
                .fontSize(12).fontColor('#9AA0A6').padding({ top: 8, bottom: 8 })
            } else {
              ForEach(this.devVisibleLogs(), (log: DevConsoleLog, idx: number) => {
                Row({ space: 8 }) {
                  Text(log.level.toUpperCase())
                    .fontSize(10).fontColor(this.devLevelColor(log.level))
                    .width(42).textAlign(TextAlign.Center)
                  Column() {
                    Text(log.message).fontSize(12).fontColor(this.innerUi().TEXT)
                      .textOverflow({ overflow: TextOverflow.Ellipsis }).maxLines(3)
                    Text(log.time + (log.source.length > 0 ? '  ' + log.source + ':' + log.line : ''))
                      .fontSize(10).fontColor('#9AA0A6')
                      .textOverflow({ overflow: TextOverflow.Ellipsis }).maxLines(1)
                  }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                }
                .width('100%').padding({ top: 6, bottom: 6 })
                .border({ width: { bottom: 1 }, color: '#ECEFF1' })
              }, (log: DevConsoleLog, idx: number) => idx.toString() + '|' + log.time + '|' + log.message)
            }
          }
          .width('100%').padding(14)
          .backgroundColor('#F8F9FA').borderRadius(10)
        }
        .width('100%').constraintSize({ maxWidth: 900 })
      }
      .layoutWeight(1).width('100%').scrollBar(BarState.Auto)
    }
    .width('100%').height('100%')
    .padding({ left: 20, right: 20 })
    .backgroundColor(this.innerUi().BG)
  }

  @Builder
  devInfoLine(line: string) {
    Row({ space: 10 }) {
      Text(line.split('|')[0]).fontSize(12).fontColor('#80868B').width(96)
      Text(line.substring(line.indexOf('|') + 1)).fontSize(12).fontColor(this.innerUi().TEXT)
        .layoutWeight(1).textOverflow({ overflow: TextOverflow.Ellipsis }).maxLines(2)
    }.width('100%').alignItems(VerticalAlign.Top).padding({ top: 3, bottom: 3 })
  }

  @Builder
  devInfoRow(label: string, value: string) {
    Row({ space: 10 }) {
      Text(label).fontSize(12).fontColor('#80868B').width(90)
      Text(value.length > 0 ? value : '—').fontSize(12).fontColor(this.innerUi().TEXT)
        .layoutWeight(1).textOverflow({ overflow: TextOverflow.Ellipsis }).maxLines(3)
    }.width('100%').alignItems(VerticalAlign.Top)
  }

  /** 内部功能标签页：像桌面浏览器一样占据整个内容区，标题与地址栏由 tab 自身携带 */
  @Builder
  featureView(tab: TabItem) {
    Column() {
      if (tab.feature === 'settings' || tab.feature === 'extensions' || tab.feature === 'scripts') {
        this.settingsPanel()
      } else if (tab.feature === 'bookmarks') {
        this.bookmarkPanel()
      } else if (tab.feature === 'history') {
        this.historyPanel()
      } else if (tab.feature === 'downloads') {
        this.downloadPanel()
      } else if (tab.feature === 'passwords') {
        this.passwordPanel()
      } else if (tab.feature === 'tools') {
        this.toolsPanel()
      } else if (tab.feature === 'changelog') {
        this.changelogPanel()
      } else if (tab.feature === 'devtools') {
        this.devtoolsPanel()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.innerUi().BG)
    // v2.60：功能页无 Web 组件，点击按所属窗格切焦点；可见性交给外层容器。
    .onClick(() => {
      this.clearSuggestions();
      if (this.splitActive) { this.focusSplit(this.splitRole(tab.id)); }
    })
    .visibility(Visibility.Visible)
  }

  @Builder
  tipContent() {
    Text(this.hoverTip).fontSize(12).fontColor('#FFFFFF')
      .backgroundColor('#3A3A40').borderRadius(4)
      .padding({ left: 8, right: 8, top: 5, bottom: 5 })
  }

  @Builder
  ctxMenuRow(label: string, shortcut: string, action: () => void) {
    Row() {
      Text(label).fontSize(13).fontColor(this.innerUi().TEXT).layoutWeight(1)
        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      if (shortcut.length > 0) {
        Text(shortcut).fontSize(11).fontColor(this.innerUi().TEXT_3).flexShrink(0)
      }
    }
    .width('100%').padding({ left: 12, right: 12, top: 8, bottom: 8 })
    .onClick(action)
  }

  @Builder
  ctxMenuSep() {
    Divider().color(this.innerUi().BORDER).strokeWidth(1).margin({ top: 3, bottom: 3 })
  }

  @Builder
  ctxMenuCard() {
    Column() {
      Scroll() {
        Column({ space: 0 }) {
          // ===== 导航区（空白处右键也有）=====
          this.ctxMenuRow('返回', 'Alt+←', () => { this.closeCtxMenu(); this.goBack(); })
          this.ctxMenuRow('前进', 'Alt+→', () => { this.closeCtxMenu(); this.goForward(); })
          this.ctxMenuRow('重新加载', 'Ctrl+R', () => { this.closeCtxMenu(); this.refresh(); })
          this.ctxMenuSep()

          // ===== 链接区（选中内容 / 图片上有链接时）=====
          if (this.ctxHasLink) {
            this.ctxMenuRow('在新标签页中打开链接', '', () => { this.ctxOpenInNewTab(); })
            this.ctxMenuRow('在右侧拆分打开链接', '', () => { this.ctxOpenInSplit(); })
            this.ctxMenuRow('在当前标签打开链接', '', () => { this.ctxOpenInCurrentTab(); })
            this.ctxMenuRow('复制链接地址', '', () => { this.ctxCopyLink(); })
          }
          if (this.ctxHasImage) {
            this.ctxMenuRow('复制图片', '', () => { this.ctxCopyImage(); })
            this.ctxMenuRow('复制图片地址', '', () => { this.ctxCopyImageUrl(); })
            // 图片搜索：Chrome 的「使用图片搜索搜索此标签页」用图片地址走 Google Lens
            this.ctxMenuRow('使用图片搜索此图片', '', () => {
              this.closeCtxMenu();
              if (this.ctxImageUrl.length > 0) {
                this.addTab('https://lens.google.com/uploadbyurl?url=' +
                  encodeURIComponent(this.ctxImageUrl), false);
              }
            })
          }
          if (this.ctxHasLink || this.ctxHasImage) { this.ctxMenuSep() }

          // ===== 选中文字区 =====
          if (this.ctxHasSelection) {
            this.ctxMenuRow('复制', 'Ctrl+C', () => { this.ctxAction('copy'); })
            this.ctxMenuRow('复制指向突出显示内容的链接', '', () => { this.ctxCopySelectionLink(); })
            // 使用默认引擎搜索（显示引擎名）
            this.ctxMenuRow('使用' + this.currentEngineName() + '搜索', '', () => { this.ctxSearchSelection(); })
            if (!this.ctxEngineMenu) {
              this.ctxMenuRow('使用其他搜索引擎  ›', '', () => { this.ctxShowEngineMenu(); })
            } else {
              this.ctxMenuRow('‹ 返回', '', () => { this.ctxEngineMenu = false; })
              ForEach(SEARCH_ENGINES, (e: SearchEngine) => {
                this.ctxMenuRow('　用 ' + e.name + ' 搜索', '', () => {
                  this.ctxSearchWithEngine(e.template, e.name);
                })
              }, (e: SearchEngine) => e.name)
            }
          }
          if (this.ctxHasSelection || this.ctxEditable) {
            this.ctxMenuSep()
            this.ctxMenuRow('剪切', '', () => { this.ctxAction('cut'); })
            this.ctxMenuRow('复制', '', () => { this.ctxAction('copy'); })
            this.ctxMenuRow('粘贴', '', () => { this.ctxAction('paste'); })
            this.ctxMenuRow('全选', '', () => { this.ctxAction('selectAll'); })
          }
          if (this.ctxEditable) {
            this.ctxMenuRow('自动填充密码', '', () => { this.requestSystemAutoFill(); })
          }
          this.ctxMenuSep()

          // ===== 页面操作区 =====
          this.ctxMenuRow('另存为…', '', () => { this.ctxSaveAs(); })
          this.ctxMenuRow('打印…', 'Ctrl+P', () => { this.closeCtxMenu(); this.printPage(); })
          this.ctxMenuRow('在阅读模式下打开', 'Alt+Shift+R', () => {
            this.closeCtxMenu(); this.toggleReaderMode();
          })
          this.ctxMenuRow('为此页面创建二维码', '', () => { this.ctxQRPage(); })
          this.ctxMenuRow('翻译为中文（简体）', '', () => { this.ctxTranslatePage(); })
          this.ctxMenuRow('翻译选中文本', '', () => { this.closeCtxMenu(); this.runTranslateSelection(); })
          this.ctxMenuSep()
          this.ctxMenuRow('查看网页源代码', 'Ctrl+U', () => { this.ctxViewSource(); })
          this.ctxMenuRow('检查', '', () => { this.ctxInspect(); })
        }
      }
      .scrollable(ScrollDirection.Vertical)
      .constraintSize({ maxHeight: 400 })
    }
    .width(230)
    .backgroundColor(this.innerUi().BG)
    .border({ width: 1, color: this.innerUi().BORDER, radius: 6 })
    .shadow({ radius: 12, color: '#3D000000', offsetX: 0, offsetY: 4 })
    .position({ x: this.ctxMenuX, y: this.ctxMenuY })
    .zIndex(999)
    .onClick(() => { /* 吞掉点击，避免透传到下层 Web */ })
  }

  /**
   * 观星式商店安装横条：原生 ArkUI 组件，叠在 Web 上方（对应观星 gx-extension-store-bar）。
   * 关键点：按钮必须像观星一样常驻可见，而不是藏进弹窗——用户视频里观星就是在
   * 商店详情页右上角直接看到蓝色「安装到观星」按钮并一键安装。
   */
  @Builder
  storeInstallBar() {
    Row({ space: 12 }) {
      Column({ space: 2 }) {
        Text(this.extInstallBusy ? '正在安装扩展' : '本浏览器支持从官方商店安装扩展')
          .fontSize(12).fontWeight(FontWeight.Medium).fontColor(this.innerUi().TEXT)
        Text(this.storeBarMessage.length > 0 ? this.storeBarMessage :
          '打开 Edge / Chrome 扩展详情页，即可安装到浏览器')
          .fontSize(10).fontColor(this.innerUi().TEXT_2)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          .constraintSize({ maxWidth: 620 })
      }
      .layoutWeight(1).alignItems(HorizontalAlign.Start)

      Button(this.extInstallBusy ? '安装中…' : '安装到浏览器')
        .id('gx-store-install')
        .fontSize(13).fontWeight(FontWeight.Medium).fontColor('#FFFFFF')
        .height(34).padding({ left: 16, right: 16 })
        .borderRadius(17)
        .backgroundColor(this.extInstallBusy ? '#9DD1EE' : '#2F9BE0')
        .enabled(!this.extInstallBusy)
        .onClick(() => { this.installFromCurrentStorePage(); })
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 7, bottom: 7 })
    .backgroundColor(this.innerUi().ACCENT_SOFT)
    .border({ width: { bottom: 1 }, color: this.innerUi().BORDER })
    .onClick(() => { /* 吞掉点击，避免透传到 Web */ })
  }

  /** v2.43：下载卡片（气泡与下载页共用），暂停/继续/取消都在同一框内。 */
  @Builder
  activeDownloadCard(a: ActiveDownload) {
    Column({ space: 6 }) {
      Row() {
        Text(a.fileName).fontSize(12).fontColor(this.innerUi().TEXT)
          .layoutWeight(1).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(this.downloadPercentText(a))
          .fontSize(12).fontColor(a.paused ? this.innerUi().TEXT_3 : this.innerUi().ACCENT).margin({ left: 8 })
      }
      .width('100%')
      if (a.total > 0) {
        Progress({ value: this.activeDownloadPercent(a), total: 100, type: ProgressType.Linear })
          .width('100%').height(6).color(this.innerUi().ACCENT).backgroundColor(this.innerUi().CHIP)
      } else {
        Row() {
          Row().width('38%').height(6).backgroundColor(this.innerUi().ACCENT_SOFT).borderRadius(3)
        }
        .width('100%').height(6).backgroundColor(this.innerUi().CHIP).borderRadius(3)
      }
      Row() {
        Text(a.status + ' · ' + this.formatDownloadBytes(a.received) + ' / ' +
          (a.total > 0 ? this.formatDownloadBytes(a.total) : '未知'))
          .fontSize(10).fontColor(this.innerUi().TEXT_3).layoutWeight(1)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(this.downloadSpeedText(a)).fontSize(10).fontColor(this.innerUi().TEXT_3)
        // 对齐 Edge / Chrome 下载项：图标按钮 + 32×32 热区 + 圆形悬停高亮，替代小字点击区
        Row({ space: 4 }) {
          Text(a.paused ? Ico.play : Ico.pause).fontFamily(Ico.FONT).fontSize(15)
            .fontColor(this.innerUi().TEXT_2)
            .width(32).height(32).borderRadius(16).textAlign(TextAlign.Center)
            .backgroundColor(this.dlActHover === a.guid + '|pause'
              ? this.innerUi().HOVER : Color.Transparent)
            .animation({ duration: 120, curve: Curve.EaseInOut })
            .onHover((v: boolean) => { this.dlActHover = v ? a.guid + '|pause' : ''; })
            .onClick(() => { this.dlActHover = ''; this.toggleDownloadPause(a.guid); })
          Text(Ico.closeCircle).fontFamily(Ico.FONT).fontSize(15)
            .fontColor(this.innerUi().TEXT_2)
            .width(32).height(32).borderRadius(16).textAlign(TextAlign.Center)
            .backgroundColor(this.dlActHover === a.guid + '|cancel'
              ? this.innerUi().HOVER : Color.Transparent)
            .animation({ duration: 120, curve: Curve.EaseInOut })
            .onHover((v: boolean) => { this.dlActHover = v ? a.guid + '|cancel' : ''; })
            .onClick(() => { this.dlActHover = ''; this.cancelDownload(a.guid); })
        }
        .margin({ left: 4 })
      }
      .width('100%')
    }
    .width('100%').alignItems(HorizontalAlign.Start)
    // v2.58：左右内容与气泡标题/底部按钮统一留 16vp 边距，避免文件名贴左缘、
    // 暂停/取消贴右缘；进度条也随之收窄，中间不再空一大片。
    .padding({ left: 16, right: 16, top: 10, bottom: 10 })
    .border({ width: { bottom: 1 }, color: this.innerUi().BORDER })
  }

  /** v2.41：Edge 式下载气泡，显示进行中下载的真实进度（onDownloadUpdated 驱动）。 */
  @Builder
  downloadPopup() {
    Column({ space: 0 }) {
      Row() {
        Text('下载').fontSize(16).fontWeight(FontWeight.Medium).fontColor(this.innerUi().TEXT)
        Blank()
        Text(this.activeDownloads.length.toString() + ' 个进行中')
          .fontSize(11).fontColor(this.innerUi().TEXT_3)
        Text(Ico.close).fontFamily(Ico.FONT).fontSize(16).fontColor(this.innerUi().TEXT_2)
          .width(30).height(30).borderRadius(15).textAlign(TextAlign.Center)
          .backgroundColor(this.dlActHover === 'popup|close' ? this.innerUi().HOVER : Color.Transparent)
          .animation({ duration: 120, curve: Curve.EaseInOut })
          .onHover((v: boolean) => { this.dlActHover = v ? 'popup|close' : ''; })
          .onClick(() => { this.dlActHover = ''; this.downloadPopupVisible = false; })
      }
      .width('100%').padding({ left: 16, right: 16, top: 14, bottom: 10 })

      if (this.activeDownloads.length === 0) {
        Text('暂无进行中的下载').fontSize(12).fontColor(this.innerUi().TEXT_3)
          .width('100%').textAlign(TextAlign.Center).padding({ top: 24, bottom: 24 })
      } else {
        List() {
          // v2.56.5：key 必须包含会变化的进度字段。只按 guid 时，进度更新虽整体替换了数组，
          // 但 key 不变 → ArkUI 复用旧 ListItem，卡片里的字节/百分比/状态不重绘（工具栏圆环
          // 不走 ForEach 所以能刷新）。把进度字段拼进 key 强制重建，数值才实时跟进。
          ForEach(this.activeDownloads, (a: ActiveDownload) => {
            ListItem() {
              this.activeDownloadCard(a)
            }
          }, (a: ActiveDownload) => a.guid + '|' + a.received.toString() + '|' +
               a.total.toString() + '|' + a.percent.toString() + '|' + a.speed.toString() +
               '|' + a.status + '|' + a.paused.toString())
        }
        .width('100%').height(180)
      }

      Row() {
        Button('查看全部下载').fontSize(12).height(32).layoutWeight(1)
          .backgroundColor(this.innerUi().ACCENT_SOFT).fontColor(this.innerUi().ACCENT)
          .onClick(() => { this.downloadPopupVisible = false; this.openDownloads(); })
      }
      .width('100%').padding({ left: 16, right: 16, top: 10, bottom: 14 })
    }
    // v2.56.5：加宽以利用屏幕中间空白，文件名/进度不再被挤到裁切；
    // 提到根层级后用窗口坐标定位：右边缘距窗口右侧 8vp，顶部贴工具栏下缘
    // （webAreaTop 是 Web 区顶部=书签栏下方，减去书签栏高度即工具栏下缘），从而盖住书签栏。
    .width(480)
    .backgroundColor(this.innerUi().BG)
    .border({ width: 1, color: this.innerUi().BORDER, radius: 10 })
    .shadow({ radius: 18, color: '#3D000000', offsetX: 0, offsetY: 6 })
    .position({
      x: Math.max(8, this.tabBarWidth - 488),
      y: Math.max(8, this.webAreaTop - (this.shouldShowBookmarkBar() ? 44 : 0))
    })
    .zIndex(1280)
    .onClick(() => { /* 吞掉点击，避免透传到 Web */ })
  }

  /** 右上角快捷入口下拉面板：保留浏览器原生弹窗的位置/尺寸/圆角/阴影，内容换成脚本管理器。 */
  @Builder
  scriptPopup() {
    Column({ space: 0 }) {
      Row() {
        Column({ space: 2 }) {
          Text('脚本管理器').fontSize(18).fontWeight(FontWeight.Medium).fontColor(this.innerUi().TEXT)
          Text(this.scripts.length.toString() + ' 个脚本 · 兼容模式 ' +
            (this.scriptPolyfill ? '已开启' : '已关闭'))
            .fontSize(10).fontColor(this.innerUi().TEXT_3)
        }
        .alignItems(HorizontalAlign.Start)
        Blank()
        Text(Ico.close).fontFamily(Ico.FONT).fontSize(20).fontColor(this.innerUi().TEXT_3)
          .onClick(() => { this.extPopupVisible = false; })
      }
      .width('100%').padding({ left: 16, right: 16, top: 14, bottom: 12 })

      Row() {
        Column({ space: 2 }) {
          Text('启用用户脚本').fontSize(13).fontColor(this.innerUi().TEXT)
          Text('关闭后所有脚本都不再注入网页').fontSize(10).fontColor(this.innerUi().TEXT_3)
        }
        .layoutWeight(1).alignItems(HorizontalAlign.Start)
        Toggle({ type: ToggleType.Switch, isOn: this.scriptPolyfill })
          .onChange((v: boolean) => {
            this.scriptPolyfill = v;
            this.scriptStore.setPolyfill(v);
            this.injectUserScript();
          })
      }
      .width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 })

      Row() {
        Column({ space: 2 }) {
          Text('开发者模式').fontSize(13).fontColor(this.innerUi().TEXT)
          Text('在列表里显示脚本 ID，便于调试匹配规则').fontSize(10).fontColor(this.innerUi().TEXT_3)
        }
        .layoutWeight(1).alignItems(HorizontalAlign.Start)
        Toggle({ type: ToggleType.Switch, isOn: this.cefDeveloperMode })
          .onChange((v: boolean) => {
            this.cefDeveloperMode = v;
            cefDevMode(v);
          })
      }
      .width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 })

      Scroll() {
        Column({ space: 6 }) {
          if (this.scripts.length === 0) {
            Text('暂无脚本，点下方「新建脚本」添加')
              .fontSize(12).fontColor(this.innerUi().TEXT_3).padding({ top: 18, bottom: 18 })
          }
          ForEach(this.scripts, (s: UserScript) => {
            Row({ space: 10 }) {
              Column() {
                Text('JS').fontSize(12).fontWeight(FontWeight.Medium).fontColor('#6A3FD6')
              }
              .width(34).height(34).borderRadius(8).backgroundColor('#EFEAFB')
              .justifyContent(FlexAlign.Center)
              Column({ space: 2 }) {
                Text(s.name).fontSize(12).fontColor(this.innerUi().TEXT).maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .onClick(() => { this.editScriptFromPopup(s); })
                Text(this.cefDeveloperMode ? s.id + ' · ' + s.match : s.match)
                  .fontSize(9).fontColor(this.innerUi().TEXT_3).maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .layoutWeight(1).alignItems(HorizontalAlign.Start)
              Toggle({ type: ToggleType.Switch, isOn: s.enabled })
                .onChange((_v: boolean) => { this.toggleScript(s); })
            }
            .width('100%').padding({ left: 14, right: 14, top: 8, bottom: 8 })
            .backgroundColor(this.innerUi().BG).borderRadius(8)
          }, (s: UserScript) => s.id)
        }
        .width('100%').padding({ left: 8, right: 8 })
      }
      .width('100%').layoutWeight(1)

      Row({ space: 6 }) {
        Button('搜索脚本').fontSize(12).layoutWeight(1).height(32)
          .backgroundColor(this.innerUi().ACCENT_SOFT).fontColor(this.innerUi().ACCENT)
          .onClick(() => {
            this.extPopupVisible = false;
            this.addTab('https://scriptcat.org/zh-CN/search', false);
          })
        Button('新建脚本').fontSize(12).layoutWeight(1).height(32)
          .backgroundColor(this.innerUi().ACCENT_SOFT).fontColor(this.innerUi().ACCENT)
          .onClick(() => { this.newScriptFromPopup(); })
        Button('管理全部').fontSize(12).layoutWeight(1).height(32)
          .backgroundColor(this.innerUi().ACCENT_SOFT).fontColor(this.innerUi().ACCENT)
          .onClick(() => { this.extPopupVisible = false; this.openScripts(); })
      }
      .width('100%').padding({ left: 16, right: 16, top: 10 })

      Text('修改脚本后刷新网页生效；完整编辑在脚本管理器中')
        .fontSize(10).fontColor(this.innerUi().TEXT_3)
        .width('100%').textAlign(TextAlign.Center)
        .margin({ top: 8, bottom: 12 })
    }
    .width(340).height(560)
    .backgroundColor(this.innerUi().SURFACE)
    .border({ width: 1, color: this.innerUi().BORDER, radius: 10 })
    .shadow({ radius: 18, color: '#3D000000', offsetX: 0, offsetY: 6 })
    // 提到根层级后用窗口坐标定位：顶部贴住工具栏下沿（对齐原生 Menu 的 BottomRight），
    // 盖在书签栏之上，而不是落在书签栏下方留一条空隙。
    .position({
      x: Math.max(8, this.tabBarWidth - 352),
      y: Math.max(0, this.webAreaTop - (this.shouldShowBookmarkBar() ? 44 : 0))
    })
    .zIndex(1290)
    .hitTestBehavior(HitTestMode.Default)
    .onClick(() => { /* 吞掉点击，避免透传到 Web */ })
  }

  /** 内置资源嗅探面板：仅在用户点击自定义工具栏按钮后打开，不主动提醒资源有无 */
  @Builder
  sniffPanel() {
    Column({ space: 0 }) {
      Row() {
        Column({ space: 2 }) {
          Text('资源嗅探').fontSize(18).fontWeight(FontWeight.Medium).fontColor(this.innerUi().TEXT)
          Text('已发现 ' + this.sniffList.length.toString() + ' 条直链 · 自动带来源页 Referer')
            .fontSize(10).fontColor(this.innerUi().TEXT_3)
        }
        .alignItems(HorizontalAlign.Start)
        Blank()
        Text('刷新').fontSize(12).fontColor(this.innerUi().ACCENT)
          .onClick(() => {
            this.sniffAll = [];
            this.sniffSeen = new Set<string>();
            this.sniffList = [];
            this.sniffScanDom();
          })
        Text(Ico.close).fontFamily(Ico.FONT).fontSize(20).fontColor(this.innerUi().TEXT_3)
          .margin({ left: 12 })
          .onClick(() => { this.sniffPanelVisible = false; })
      }
      .width('100%').padding({ left: 16, right: 16, top: 14, bottom: 10 })

      Row({ space: 6 }) {
        ForEach(['all', 'image', 'video', 'audio', 'm3u8', 'doc'], (f: string) => {
          Text(this.sniffFilterLabel(f)).fontSize(11)
            .fontColor(this.sniffFilter === f ? '#FFFFFF' : this.innerUi().TEXT_2)
            .backgroundColor(this.sniffFilter === f ? '#2964D6' : this.innerUi().CHIP)
            .padding({ left: 10, right: 10, top: 4, bottom: 4 }).borderRadius(12)
            .onClick(() => { this.sniffFilter = f; this.sniffCommit(); })
        }, (f: string) => f)
      }
      .width('100%').padding({ left: 16, right: 16, bottom: 8 })

      Scroll() {
        Column({ space: 6 }) {
          if (this.sniffList.length === 0) {
            Text('暂无可下载直链（可先播放视频或点「刷新」）')
              .fontSize(12).fontColor(this.innerUi().TEXT_3).padding({ top: 24, bottom: 24 })
          }
          ForEach(this.sniffList, (s: SniffResource) => {
            Row({ space: 8 }) {
              Text(s.kind.toUpperCase()).fontSize(9).fontWeight(FontWeight.Medium)
                .fontColor(this.innerUi().ACCENT).backgroundColor(this.innerUi().ACCENT_SOFT)
                .padding({ left: 6, right: 6, top: 3, bottom: 3 }).borderRadius(4)
              Text(s.url).fontSize(10).fontColor(this.innerUi().TEXT_2)
                .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
                .layoutWeight(1)
              Button('下载').fontSize(11).height(26).padding({ left: 10, right: 10 })
                .enabled(!this.sniffBusy)
                .backgroundColor(this.innerUi().ACCENT_SOFT).fontColor(this.innerUi().ACCENT)
                .onClick(() => { void this.downloadSniffResource(s); })
            }
            .width('100%').padding({ left: 12, right: 12, top: 8, bottom: 8 })
            .backgroundColor(this.innerUi().BG).borderRadius(8)
          }, (s: SniffResource) => s.url)
        }
        .width('100%').padding({ left: 8, right: 8 })
      }
      .width('100%').layoutWeight(1)

      Text('支持 m3u8/音视频/图片直链；下载自动带来源页 Referer，失败自动重试')
        .fontSize(10).fontColor(this.innerUi().TEXT_3)
        .width('100%').textAlign(TextAlign.Center)
        .margin({ top: 8, bottom: 12 })
    }
    .width(420).height(560)
    .backgroundColor(this.innerUi().SURFACE)
    .border({ width: 1, color: this.innerUi().BORDER, radius: 10 })
    .shadow({ radius: 18, color: '#3D000000', offsetX: 0, offsetY: 6 })
    .position({
      x: Math.max(8, this.tabBarWidth - 432),
      y: Math.max(0, this.webAreaTop - (this.shouldShowBookmarkBar() ? 44 : 0))
    })
    .zIndex(1290)
    .hitTestBehavior(HitTestMode.Default)
    .onClick(() => { /* 吞掉点击，避免透传到 Web */ })
  }

  /** 权限确认框：内容来自 CRX manifest 与安装状态，按钮语义对齐浏览器原生确认框。 */
  @Builder
  extensionConsentView(pending: PendingExtInstall) {
    Column({ space: 6 }) {
      Text('确认扩展权限').fontSize(18).fontWeight(FontWeight.Medium).fontColor(this.innerUi().TEXT)
        .margin({ bottom: 6 })
      Text('扩展：' + pending.name).fontSize(13).fontColor(this.innerUi().TEXT).width('100%')
      if (pending.version.length > 0) {
        Text('版本：' + pending.version).fontSize(12).fontColor(this.innerUi().CHIP_TEXT).width('100%')
      }
      Text('ID：' + pending.id).fontSize(12).fontColor(this.innerUi().CHIP_TEXT).width('100%')

      Text('所需 API 权限：').fontSize(12).fontColor(this.innerUi().TEXT).width('100%').margin({ top: 6 })
      if (pending.permissions.length === 0) {
        Text('未从 CRX 清单读到额外 API 权限（以内核状态为准）')
          .fontSize(11).fontColor(this.innerUi().TEXT_3).width('100%')
      }
      ForEach(pending.permissions, (perm: string) => {
        Text('• ' + perm).fontSize(11).fontColor(this.innerUi().CHIP_TEXT).width('100%')
      }, (perm: string) => perm)

      Text('允许访问的网站：').fontSize(12).fontColor(this.innerUi().TEXT).width('100%').margin({ top: 6 })
      if (pending.hostPermissions.length === 0) {
        Text('未从 CRX 清单读到额外站点权限')
          .fontSize(11).fontColor(this.innerUi().TEXT_3).width('100%')
      }
      ForEach(pending.hostPermissions, (host: string) => {
        Text('• ' + host).fontSize(11).fontColor(this.innerUi().CHIP_TEXT).width('100%')
      }, (host: string) => host)

      Text('确认后将授予以上权限并启用扩展。取消会保留安装包并保持停用。可选权限需在扩展内另行申请。')
        .fontSize(11).fontColor(this.innerUi().TEXT_2).width('100%').margin({ top: 8 })

      if (pending.detail.length > 0) {
        Text(pending.detail).fontSize(9).fontColor(this.innerUi().TEXT_3).width('100%').maxLines(3)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }

      Row({ space: 0 }) {
        Text('暂不授权').fontSize(13).fontColor(this.innerUi().ACCENT).layoutWeight(1)
          .textAlign(TextAlign.Center)
          .onClick(() => { this.declinePendingExt(); })
        Text('同意并启用').fontSize(13).fontColor(this.innerUi().ACCENT).layoutWeight(1)
          .textAlign(TextAlign.Center)
          .onClick(() => { this.grantPendingExt(); })
      }
      .width('100%').margin({ top: 14 })
    }
    .width(460).constraintSize({ maxWidth: '92%' })
    .padding({ left: 20, right: 20, top: 18, bottom: 18 })
    .backgroundColor(this.innerUi().BG)
    .border({ width: 1, color: this.innerUi().BORDER, radius: 14 })
    .shadow({ radius: 24, color: '#4D000000', offsetX: 0, offsetY: 8 })
    .position({ x: Math.max(12, (this.webAreaWidth - 460) / 2), y: 72 })
    .zIndex(1300)
  }

  private taskMgrTotalText(): string {
    let total: number = 0;
    let usable: number = 0;
    for (const row of this.taskMgrRows) {
      if (row.memoryKb > 0) { total += row.memoryKb; usable++; }
    }
    if (usable === 0) { return 'JS 堆数据不可用（内核未暴露）'; }
    return 'JS 堆合计 ' + this.taskMgrMemoryText(total) + ' · ' + usable + '/' +
      this.taskMgrRows.length + ' 个可读';
  }

  /** Chrome Shift+Esc 式任务管理器：纯 ArkUI 覆盖层，不碰 ArkWeb 内核。 */
  @Builder
  taskManagerPanel() {
    Column({ space: 0 }) {
      Row({ space: 10 }) {
        Text('任务管理器').fontSize(18).fontWeight(FontWeight.Medium).fontColor(this.innerUi().TEXT)
        Text('Shift+Esc').fontSize(10).fontColor(this.innerUi().TEXT_3)
        Blank()
        Text(this.taskMgrRows.length.toString() + ' 个任务').fontSize(12).fontColor(this.innerUi().TEXT_2)
        Text('关闭').fontSize(13).fontColor(this.innerUi().ACCENT)
          .onClick(() => {
            if (this.taskMgrTimer >= 0) { clearInterval(this.taskMgrTimer); this.taskMgrTimer = -1; }
            this.panel = 'none';
          })
      }
      .width('100%').height(48).padding({ left: 18, right: 18 })
      .backgroundColor(this.innerUi().BG).border({ width: { bottom: 1 }, color: this.innerUi().BORDER })

      Row({ space: 8 }) {
        Button(this.taskMgrBusy ? '刷新中…' : '立即刷新').fontSize(12).height(30)
          .padding({ left: 12, right: 12 }).backgroundColor(this.innerUi().ACCENT_SOFT).fontColor(this.innerUi().ACCENT)
          .enabled(!this.taskMgrBusy)
          .onClick(() => { this.refreshTaskManager(); })
        Text('排序：').fontSize(11).fontColor(this.innerUi().TEXT_2)
        Text('内存').fontSize(12)
          .fontColor(this.taskMgrSort === 'memory' ? this.innerUi().ACCENT : 'this.innerUi().TEXT_2')
          .onClick(() => { this.taskMgrSort = 'memory'; this.refreshTaskManager(); })
        Text('名称').fontSize(12)
          .fontColor(this.taskMgrSort === 'name' ? this.innerUi().ACCENT : 'this.innerUi().TEXT_2')
          .onClick(() => { this.taskMgrSort = 'name'; this.refreshTaskManager(); })
        Text('创建顺序').fontSize(12)
          .fontColor(this.taskMgrSort === 'id' ? this.innerUi().ACCENT : 'this.innerUi().TEXT_2')
          .onClick(() => { this.taskMgrSort = 'id'; this.refreshTaskManager(); })
        Blank()
        Text('每 3 秒自动刷新').fontSize(10).fontColor(this.innerUi().TEXT_3)
      }
      .width('100%').height(42).padding({ left: 18, right: 18 })
      .backgroundColor(this.innerUi().BG).border({ width: { bottom: 1 }, color: this.innerUi().BORDER })

      Row({ space: 8 }) {
        Text('类型').fontSize(11).fontColor(this.innerUi().TEXT_3).width(52)
        Text('任务').fontSize(11).fontColor(this.innerUi().TEXT_3).layoutWeight(1)
        Text('状态').fontSize(11).fontColor(this.innerUi().TEXT_3).width(52)
        Text('内存').fontSize(11).fontColor(this.innerUi().TEXT_3).width(72).textAlign(TextAlign.End)
        Text('操作').fontSize(11).fontColor(this.innerUi().TEXT_3).width(196).textAlign(TextAlign.Center)
      }
      .width('100%').height(32).padding({ left: 18, right: 18 })
      .backgroundColor(this.innerUi().SURFACE)

      Scroll() {
        Column({ space: 4 }) {
          if (this.taskMgrRows.length === 0) {
            Text('暂无标签任务').fontSize(13).fontColor(this.innerUi().TEXT_3).padding({ top: 24 })
          }
          ForEach(this.taskMgrRows, (row: TaskMgrRow) => {
            Row({ space: 8 }) {
              Text(row.type).fontSize(10).fontColor(row.active ? this.innerUi().ACCENT : 'this.innerUi().TEXT_3')
                .width(52).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
              Column({ space: 2 }) {
                Text(row.title).fontSize(12).fontColor(this.innerUi().TEXT).maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .onClick(() => { this.taskMgrSwitch(row.id); })
                Text(row.detail).fontSize(10).fontColor(this.innerUi().TEXT_3).maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
              }
              .layoutWeight(1).alignItems(HorizontalAlign.Start)
              Text(row.status).fontSize(11).width(52)
                .fontColor(row.frozen ? '#B06000' : (row.loading ? this.innerUi().ACCENT : this.innerUi().CHIP_TEXT))
              Text(this.taskMgrMemoryText(row.memoryKb)).fontSize(11).fontColor(this.innerUi().CHIP_TEXT)
                .width(72).textAlign(TextAlign.End)
              Row({ space: 4 }) {
                Text('切换').fontSize(11).fontColor(this.innerUi().ACCENT).width(34).textAlign(TextAlign.Center)
                  .onClick(() => { this.taskMgrSwitch(row.id); })
                Text(row.muted ? '取消静音' : '静音').fontSize(11).fontColor(this.innerUi().ACCENT)
                  .width(48).textAlign(TextAlign.Center)
                  .onClick(() => { this.toggleTabMute(row.id); this.refreshTaskManager(); })
                Text(row.frozen ? '解冻' : '冻结').fontSize(11).fontColor(this.innerUi().ACCENT)
                  .width(34).textAlign(TextAlign.Center)
                  .onClick(() => { this.taskMgrFreeze(row.id); })
                Text('重载').fontSize(11).fontColor(this.innerUi().ACCENT).width(34).textAlign(TextAlign.Center)
                  .onClick(() => { this.taskMgrReload(row.id); })
                Text('结束').fontSize(11).fontColor('#D93025').width(28).textAlign(TextAlign.Center)
                  .onClick(() => { this.taskMgrEnd(row.id); })
              }
              .width(196).justifyContent(FlexAlign.Center)
            }
            .width('100%').height(56).padding({ left: 18, right: 18 })
            .backgroundColor(row.active ? this.innerUi().ACCENT_SOFT : this.innerUi().BG)
            .borderRadius(6)
          }, (row: TaskMgrRow) => row.id.toString())
        }
        .width('100%').padding({ top: 6, bottom: 6 })
      }
      .width('100%').layoutWeight(1)

      Column({ space: 4 }) {
        Text(this.taskMgrTotalText()).fontSize(11).fontColor(this.innerUi().TEXT_2)
        Text('说明：开鸿 ArkWeb 不向应用暴露逐标签进程内存，"内存"列仅显示网页 performance.memory 自报值；冻结/结束只作用于本浏览器标签，不影响系统其他进程。')
          .fontSize(10).fontColor(this.innerUi().TEXT_3).maxLines(2)
      }
      .width('100%').padding({ left: 18, right: 18, top: 10, bottom: 12 })
      .backgroundColor(this.innerUi().BG).alignItems(HorizontalAlign.Start)
      .border({ width: { top: 1 }, color: this.innerUi().BORDER })
    }
    .width('100%').height('100%')
    .backgroundColor(this.innerUi().SURFACE)
    .zIndex(1150)
    .onClick(() => { /* 吞掉点击，避免透传到 Web */ })
  }

  /** 标签搜索面板：按标题/网址筛选，排序遵循「标签搜索列表排序」设置 */
  private sortedTabSearchResults(): TabItem[] {
    const q: string = this.tabSearchQuery.trim().toLowerCase();
    let list: TabItem[] = this.tabs.filter((t: TabItem) =>
      q.length === 0 || t.title.toLowerCase().indexOf(q) >= 0 || t.url.toLowerCase().indexOf(q) >= 0);
    if (this.settings.tabSearchSort === 'alpha') {
      list = list.slice().sort((a: TabItem, b: TabItem) => a.title.localeCompare(b.title));
    } else if (this.settings.tabSearchSort === 'url') {
      list = list.slice().sort((a: TabItem, b: TabItem) => a.url.localeCompare(b.url));
    } else {
      list = list.slice().sort((a: TabItem, b: TabItem) =>
        (this.tabLastActive.get(b.id) ?? 0) - (this.tabLastActive.get(a.id) ?? 0));
    }
    return list;
  }

  /** 关闭标签搜索面板并清空筛选词（所有关闭入口统一走这里）。 */
  private closeTabSearch(): void {
    this.tabSearchOpen = false;
    this.tabSearchQuery = '';
  }

  @Builder
  tabSearchOverlay() {
    if (this.tabSearchOpen && this.settings.tabSearchButton) {
      Column() {
        Row({ space: 8 }) {
          TextInput({ placeholder: '搜索标签', text: this.tabSearchQuery })
                 .placeholderColor(this.innerUi().TEXT_3)
            .width(240).height(34).fontSize(13)
            .backgroundColor(this.innerUi().SURFACE_2).border({ width: 1, color: this.innerUi().BORDER, radius: 17 })
            .padding({ left: 12, right: 12 })
            .onChange((v: string) => { this.tabSearchQuery = v; })
          Blank()
          Text('关闭').fontSize(12).fontColor(this.innerUi().ACCENT)
            .width(48).height(30).textAlign(TextAlign.Center)
            .backgroundColor(this.innerUi().ACCENT_SOFT).borderRadius(15)
            .onClick(() => { this.closeTabSearch(); })
        }
        .width('100%').padding({ left: 12, right: 12, top: 10, bottom: 8 })
        List() {
          ForEach(this.sortedTabSearchResults(), (tab: TabItem) => {
            ListItem() {
              Row({ space: 8 }) {
                Text(tab.home ? '⌂' : '◉').fontSize(14).fontColor(this.innerUi().ACCENT).width(18)
                Column({ space: 2 }) {
                  Text(tab.title.length > 0 ? tab.title : '新标签页').fontSize(13).fontColor(this.innerUi().TEXT)
                    .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text(tab.url.length > 0 ? tab.url : '起始页').fontSize(11).fontColor(this.innerUi().TEXT_3)
                    .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .alignItems(HorizontalAlign.Start).layoutWeight(1)
                Text('×').fontSize(14).fontColor(this.innerUi().TEXT_3)
                  .onClick(() => { this.closeTab(tab.id); })
              }
              .width('100%').padding({ left: 12, right: 12, top: 8, bottom: 8 })
              .backgroundColor(tab.id === this.activeTabId ? this.innerUi().ACCENT_SOFT : this.innerUi().BG)
              .onClick(() => {
                this.activateTab(tab.id);
                this.closeTabSearch();
              })
            }
          }, (tab: TabItem) => tab.id.toString())
        }
        .width('100%').constraintSize({ maxHeight: 300 })
      }
      .width(340)
      .backgroundColor(this.innerUi().BG)
      .border({ width: 1, color: this.innerUi().BORDER, radius: 8 })
      .shadow({ radius: 12, color: '#3D000000', offsetY: 4 })
      .position({ x: 44, y: 44 })
      .zIndex(1400)
      // v2.79 真因：HitTestMode.Block 会「阻塞子组件的触摸测试」，导致浮层里
      // 关闭按钮/输入框/标签行全部点不到（只能再点工具栏搜索图标关闭）。
      // Default 自身命中时已阻塞兄弟，且不阻塞子组件；只有纯遮罩才用 Block。
      .hitTestBehavior(HitTestMode.Default)
    }
  }

  build() {
    Column() {
      // 全屏时整组浏览器 UI 必须参与布局、只切 visibility，
      // 这样 Web 区（layoutWeight(1)）会自动长到整个窗口高度。
      Column() {
        this.tabBar()
        this.mainToolbar()
        this.tabSearchOverlay()
        this.progressBar()
        if (this.shouldShowBookmarkBar()) {
          this.bookmarkBar()
        }

        // 观星式商店安装横条：常驻在 Web 上方，不藏进扩展面板。
        // 只有非主页标签才出现，避免首页出现无关按钮。
        if (this.shouldShowStoreBar()) {
          this.storeInstallBar()
        }

        // 页内查找栏必须在 Web 区（layoutWeight(1) 占满剩余高度）之前，
        // 否则整条被挤出屏幕，表现就是点 ⊕ 后"没有任何反应"。
        if (this.panel === 'find') {
          this.findBar()
        }
      }
      .width('100%')
      .visibility(this.webFullScreenActive ? Visibility.None : Visibility.Visible)
      // 地址栏下拉建议必须盖在书签栏（zIndex 1150）与 Web 区之上。
      // 原来给 1100，结果下拉刚好被书签栏那一行盖住，控件树里有、屏幕上看不见。
      .zIndex(1250)

      // 左侧垂直标签 + Web 视图区：垂直条作为 Row 的首列参与布局，
      // 折叠(44px)/展开(190px) 时 Web 区宽度自动跟随变化，不再被标签盖住。
      Row() {
        if (this.settings.verticalTabs && !this.webFullScreenActive) {
          this.verticalTabStrip()
        }
        // Web 视图区 + 面板浮层：面板覆盖在 Web 之上，高度与 Web 区一致。
        // 旧写法把 height('100%') 的面板作为 Web 区兄弟节点追加，总高度超出屏幕，
        // 底部内容（扩展/脚本）被切掉且 Scroll 滚不到底——这里用 Stack 覆盖解决。
        Stack() {
          // v2.60：所有标签的 Web 始终留在同一组件树里。拆分只把它们摆进两个窗格，
          // 不再另建 Web，也不把配对标签从标签栏移除——选择/取消拆分都不会重新加载页面。
          this.allTabsStack()
          if (this.splitActive && this.splitPickerVisible) {
            this.splitPickerOverlay()
          }
          if (this.splitActive && this.splitPartnerId >= 0) {
            this.splitDivider()
          }

        // 全屏时不让任何面板/浮层盖住视频
        if (!this.webFullScreenActive) {
        if (this.panel === 'source') {
          this.sourceView()
        } else if (this.panel === 'passwords') {
          this.passwordPanel()
        } else if (this.panel === 'reader') {
          this.readerPanel()
        } else if (this.panel === 'siteinfo') {
          this.siteInfoPanel()
        } else if (this.panel === 'tools') {
          this.toolsPanel()
        } else if (this.panel === 'taskmgr') {
          this.taskManagerPanel()
        } else if (this.panel !== 'none' && this.panel !== 'find') {
          this.sidePanel()
        }

        // v2.56.5：下载气泡已提到 build 根层级（见下方 toolsMenu 之后），
        // 此处不再渲染，否则它在 Web 区 Stack 内会被 zIndex=1100 的顶栏/书签栏吞掉。

        // 工具箱下拉菜单已提到 build 根层级（见 tabPreviewCard 之后），
        // 这样它和顶栏 Column 是兄弟节点，zIndex 才能盖过书签栏，不被吞掉。

        // 翻译气泡：与工具箱互斥，点外部关闭
        if (this.translatePopupVisible) {
          Column()
            .width('100%').height('100%')
            .backgroundColor('#00000000')
            .hitTestBehavior(HitTestMode.Block)
            .position({ x: 0, y: 0 })
            .zIndex(1230)
            .onClick(() => { this.translatePopupVisible = false; })
          this.translatePopup()
        }

        // 安装后的权限确认框：用户确认前绝不把令牌交给内核，复刻浏览器原生流程。
        if (this.pendingExt !== null) {
          this.extensionConsentView(this.pendingExt as PendingExtInstall)
        }

        // 收藏位置选择：单击★后选择「全部书签」或指定文件夹
        if (this.bmShowSavePicker) {
          Column() {
            Column() {
              this.bookmarkSavePicker()
            }
            .onClick(() => { /* 消费点击，不关闭浮层 */ })
          }
          .width('100%').height('100%')
          .justifyContent(FlexAlign.Center)
          .backgroundColor('#66000000')
          .position({ x: 0, y: 0 })
          .zIndex(1290)
          .onClick(() => { this.bmShowSavePicker = false; })
        }

        // 通用新建文件夹弹窗（书签栏空白处右键）
        if (this.bmShowFolderCreatePicker) {
          Column() {
            Column() {
              this.folderCreateDialog()
            }
            .onClick(() => { /* 消费点击，不关闭浮层 */ })
          }
          .width('100%').height('100%')
          .justifyContent(FlexAlign.Center)
          .backgroundColor('#66000000')
          .position({ x: 0, y: 0 })
          .zIndex(1300)
          .onClick(() => { this.bmShowFolderCreatePicker = false; })
        }

        // 网页右键菜单：绝对定位在 Web 覆盖层的点击坐标附近，不再依赖 Popup 锚点
        if (this.ctxVisible) {
          this.ctxMenuCard()
        }
        }
        }
        .layoutWeight(1)
        .height('100%')
        .onAreaChange((_old: Area, nw: Area) => {
          // 面板坐标基于 Web 区（去掉左侧垂直条后的宽度），不是整个窗口宽度。
          const w: number = nw.width as number;
          const h: number = nw.height as number;
          const top: number = nw.globalPosition.y as number;
          if (Math.abs(this.webAreaWidth - w) >= 1 ||
              Math.abs(this.webAreaHeight - h) >= 1 ||
              Math.abs(this.webAreaTop - top) >= 1) {
            this.webAreaWidth = w;
            this.webAreaHeight = h;
            this.webAreaTop = top;
          }
        })
      }
      .layoutWeight(1)
      .width('100%')
      // 悬停预览卡片作为最外层 Column 的最后一个子节点，跨标签栏和 Web 区显示。
      this.tabPreviewCard()

      // v2.69：工具栏菜单改由按钮 .bindMenu() 弹出的原生 Menu，自绘遮罩浮层已移除。
      // v2.56.5：下载气泡提到根层级（与顶栏 Column 兄弟），zIndex 才能真正盖过书签栏；
      // 遮罩点外部关闭，HitTestMode.Block 防止原生 Web 吃掉点击。
      if (this.downloadPopupVisible && !this.webFullScreenActive) {
        Column()
          .width('100%').height('100%')
          .backgroundColor('#00000000')
          .hitTestBehavior(HitTestMode.Block)
          .position({ x: 0, y: 0 })
          .zIndex(1270)
          .onClick(() => { this.downloadPopupVisible = false; })
        this.downloadPopup()
      }

      // 右上角脚本管理器下拉面板：与下载气泡同在根层级，顶部贴住工具栏下沿、盖过书签栏。
      if (this.extPopupVisible && !this.webFullScreenActive) {
        Column()
          .width('100%').height('100%')
          .backgroundColor('#00000000')
          .hitTestBehavior(HitTestMode.Block)
          .position({ x: 0, y: 0 })
          .zIndex(1285)
          .onClick(() => { this.extPopupVisible = false; })
        this.scriptPopup()
      }

      // 内置资源嗅探面板：与脚本管理器同级，顶部贴住工具栏下沿
      if (this.sniffPanelVisible && !this.webFullScreenActive) {
        Column()
          .width('100%').height('100%')
          .backgroundColor('#00000000')
          .hitTestBehavior(HitTestMode.Block)
          .position({ x: 0, y: 0 })
          .zIndex(1285)
          .onClick(() => { this.sniffPanelVisible = false; })
        this.sniffPanel()
      }

      // Chrome 地址栏左侧站点信息快速管理气泡（对齐 PageInfoView）
      if (this.siteInfoBubbleVisible && !this.webFullScreenActive) {
        Column()
          .width('100%').height('100%')
          .backgroundColor('#00000000')
          .hitTestBehavior(HitTestMode.Block)
          .position({ x: 0, y: 0 })
          .zIndex(1275)
          .onClick(() => { this.closeSiteInfoBubble(); })
        if (this.siteDataManageVisible) {
          this.siteDataManageBubble()
        } else if (this.siteInfoCookieVisible) {
          this.siteInfoCookieBubble()
        } else {
          this.siteInfoBubble()
        }
      }

      // Chrome 式「删除浏览数据」对话框：zIndex 2050
      if (this.clearDataDialogVisible) {
        this.clearBrowsingDataDialog()
      }

      // Chrome 风格打印预览（v2.80.1）：zIndex 2000，高于所有常规浮层
      if (this.printOpen) {
        this.printPreviewOverlay()
      }

      // 离线翻译引擎：必须保持 Visible（Visibility.None/Hidden 会让内核挂起 JS），
      // 用 1×1 透明 + 负坐标移出可视区，不参与任何交互。
      Web({ src: '', controller: this.mtEngineController })
        .width(1).height(1).opacity(0)
        .position({ x: -20, y: -20 })
        .hitTestBehavior(HitTestMode.None)
        .mediaPlayGestureAccess(false)
        .onControllerAttached(() => { this.initMtEngine(this.mtEngineController); })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.innerUi().BG)
    .focusable(true)
    .onKeyEvent((event: KeyEvent) => { return this.handleKeyEvent(event); })
    // 滚轮轴事件在 Scroll 容器上可能被自身消费，根容器按窗口坐标兜底：仅标签栏区域生效。
    .onAxisEvent((event: AxisEvent) => {
      const inTopBar: boolean = !this.settings.verticalTabs && event.windowY <= this.tabBarHeight + 12;
      const inLeftBar: boolean = this.settings.verticalTabs &&
        event.windowX <= (this.settings.foldedVerticalTabs ? 48 : 194);
      if (inTopBar || inLeftBar) { this.handleTabWheel(event); }
    })
  }

  @Builder
  findBar() {
    Row({ space: 8 }) {
      Text('查找').fontSize(12).fontColor(this.innerUi().TEXT_2)
      TextInput({ text: this.findText, placeholder: '在页面中查找' })
             .placeholderColor(this.innerUi().TEXT_3)
             .fontColor(this.innerUi().TEXT)
        .layoutWeight(1)
        .height(34)
        .fontSize(13)
        .backgroundColor(this.innerUi().BG)
        .border({ width: 1, color: this.innerUi().ACCENT, radius: 17 })
        .padding({ left: 12, right: 12 })
        .onChange((value: string) => { this.findText = value; this.doFind(); })
        .onSubmit(() => { this.doFind(); })
      Text(this.findMatches > 0 ? this.findCurrent.toString() + ' / ' + this.findMatches.toString() : '无匹配')
        .fontSize(11)
        .fontColor(this.findMatches > 0 ? this.innerUi().ACCENT : '#C0C0C5')
      Text(Ico.up).fontFamily(Ico.FONT).fontSize(18).fontColor(this.innerUi().ACCENT).onClick(() => this.findNext(-1))
      Text(Ico.down).fontFamily(Ico.FONT).fontSize(18).fontColor(this.innerUi().ACCENT).onClick(() => this.findNext(1))
      Text(Ico.close).fontFamily(Ico.FONT).fontSize(18).fontColor(this.innerUi().TEXT_3).onClick(() => { this.closeFindBar(); })
    }
    .width('100%')
    .height(48)
    .padding({ left: 12, right: 12 })
    .backgroundColor(this.innerUi().SURFACE)
    .border({ width: { bottom: 1 }, color: this.innerUi().BORDER })
  }

  @Builder
  sidePanel() {
    Column() {
      Row() {
        Text(this.panel === 'bookmarks' ? '书签' : (this.panel === 'history' ? '历史记录' :
          (this.panel === 'downloads' ? '下载管理' :
          (this.panel === 'extensions' ? '脚本管理器' : '设置'))))
          .fontSize(18)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.innerUi().TEXT)
        Blank()
        Text('快捷键 Ctrl+H 历史 · Ctrl+B 书签 · Ctrl+D 收藏 · Ctrl+F 查找')
          .fontSize(10)
          .fontColor(this.innerUi().TEXT_3)
        Text('关闭')
          .fontSize(14)
          .fontColor(this.innerUi().ACCENT)
          .margin({ left: 12 })
          .onClick(() => { this.panel = 'none'; })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 14, bottom: 14 })

      if (this.panel === 'bookmarks') {
        this.bookmarkPanel()
      } else if (this.panel === 'history') {
        this.historyPanel()
      } else if (this.panel === 'downloads') {
        this.downloadPanel()
      } else {
        this.settingsPanel()
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.innerUi().BG)
    .border({ width: { top: 1 }, color: this.innerUi().BORDER })
  }

  @Builder
  bookmarkPanel() {
    Stack() {
      Column() {
        // 顶部操作区：恢复旧版平铺样式；按钮全部内联，不依赖带参 @Builder
        Row({ space: 10 }) {
          Text(this.bmFolderPath.length > 0 ? '← 上级' : '🔖 书签')
            .fontSize(16).fontColor(this.innerUi().ACCENT).flexShrink(0)
            .onClick(() => {
              if (this.bmFolderPath.length > 0) {
                this.bmFolderPath = this.bmFolderPath.slice(0, -1);
              }
            })
          Text(this.bookmarkBreadcrumb()).fontSize(16).fontColor(this.innerUi().TEXT)
            .layoutWeight(1).constraintSize({ minWidth: 0 })
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          Text('+ 网址').fontSize(13).fontColor('#FFFFFF').backgroundColor('#2964D6')
            .width(66).height(32).borderRadius(16).textAlign(TextAlign.Center).flexShrink(0)
            .onClick(() => { this.bmOpenEditor(undefined); })
          Text('导入').fontSize(13).fontColor(this.innerUi().ACCENT).backgroundColor(this.innerUi().ACCENT_SOFT)
            .width(52).height(32).borderRadius(16).textAlign(TextAlign.Center).flexShrink(0)
            .onClick(() => { this.importBookmarksFromFile(); })
          Text('导出').fontSize(13).fontColor(this.innerUi().ACCENT).backgroundColor(this.innerUi().ACCENT_SOFT)
            .width(52).height(32).borderRadius(16).textAlign(TextAlign.Center).flexShrink(0)
            .onClick(() => { this.exportBookmarksHtml(); })
          Text(this.bmSelectMode ? '退出批量' : '批量选择')
            .fontSize(13)
            .fontColor(this.bmSelectMode ? '#FFFFFF' : this.innerUi().ACCENT)
            .backgroundColor(this.bmSelectMode ? '#2964D6' : this.innerUi().ACCENT_SOFT)
            .width(72).height(32).borderRadius(16).textAlign(TextAlign.Center).flexShrink(0)
            .onClick(() => { this.bmToggleSelectMode(); })
        }
        .width('100%').padding({ left: 16, right: 16, top: 12, bottom: 10 })

        // 批量操作条：只在批量模式出现
        if (this.bmSelectMode) {
          Row({ space: 10 }) {
            Text('已选 ' + this.bmSelectedIds.length + ' 项')
              .fontSize(13).fontColor(this.innerUi().TEXT).layoutWeight(1)
              .constraintSize({ minWidth: 0 })
            Text('全选').fontSize(13).fontColor(this.innerUi().ACCENT).backgroundColor(this.innerUi().ACCENT_SOFT)
              .width(52).height(32).borderRadius(16).textAlign(TextAlign.Center).flexShrink(0)
              .onClick(() => { this.bmToggleSelectAll(); })
            if (this.bmFolderPath.length > 0) {
              Text('批量移到根目录').fontSize(13).fontColor('#FFFFFF').backgroundColor('#2964D6')
                .width(116).height(32).borderRadius(16).textAlign(TextAlign.Center).flexShrink(0)
                .onClick(() => { this.bmBatchMoveToRoot(); })
            }
          }
          .width('100%').padding({ left: 16, right: 16, bottom: 10 })
          .border({ width: { bottom: 1 }, color: this.innerUi().BORDER })
        }

        // 左右分栏：左侧文件夹树，右侧当前文件夹内容（对齐 Chrome 书签管理器）
        Row({ space: 0 }) {
          Column() {
            Text('文件夹').fontSize(13).fontWeight(FontWeight.Medium).fontColor(this.innerUi().TEXT_2)
              .width('100%').padding({ left: 16, top: 10, bottom: 8 })
            Scroll() {
              Column({ space: 2 }) {
                ForEach(this.bmFolderRows(), (row: BmFolderRow) => {
                  Row({ space: 6 }) {
                    Text(row.node.id === '__root__' ? '📚' : '📁').fontSize(13)
                    Text(row.node.name).fontSize(13)
                      .fontColor(this.bmPathActive(row.path) ? '#174EA6' : this.innerUi().CHIP_TEXT)
                      .layoutWeight(1)
                      .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                  .width('100%')
                  .padding({
                    left: 10 + row.depth * 14, right: 10, top: 8, bottom: 8
                  })
                  .borderRadius(6)
                  .backgroundColor(this.bmPathActive(row.path) ? this.innerUi().ACCENT_SOFT :
                    (this.bmDropTargetId === row.node.id ? '#E8E0FA' : Color.Transparent))
                  .onClick(() => { this.bmSelectFolder(row); })
                  .allowDrop(['text/plain'])
                  .onDragEnter(() => { this.bmDropTargetId = row.node.id; })
                  .onDragLeave(() => {
                    if (this.bmDropTargetId === row.node.id) { this.bmDropTargetId = ''; }
                  })
                  .onDrop(() => {
                    const sourceId: string = this.bmDragId;
                    this.bmDragId = '';
                    this.bmDropTargetId = '';
                    if (sourceId.length > 0) {
                      this.bmMoveTo(sourceId, row.node.id);
                      this.bmSelectFolderById(row.node.id);
                    }
                  })
                  .bindContextMenu(this.bmManagerMenu(row.node), ResponseType.RightClick)
                }, (row: BmFolderRow) => 'tree_' + row.node.id + '_' + row.path.join('-') + '_' + this.bmRevision)
              }
              .width('100%')
            }
            .layoutWeight(1).width('100%').scrollBar(BarState.Auto)
          }
          .width(210).height('100%').padding({ bottom: 10 })
          .backgroundColor(this.innerUi().SURFACE).border({ width: { right: 1 }, color: this.innerUi().BORDER })

          Column() {
            Row({ space: 8 }) {
              TextInput({ text: this.bmNewFolderName, placeholder: '新文件夹名称' })
                     .placeholderColor(this.innerUi().TEXT_3)
                .fontSize(13).height(34).layoutWeight(1)
                .backgroundColor(this.innerUi().SURFACE).border({ width: 1, color: this.innerUi().BORDER, radius: 17 })
                .padding({ left: 12, right: 12 })
                .onChange((v: string) => { this.bmNewFolderName = v; })
              Text('新建文件夹').fontSize(12).fontColor('#FFFFFF').backgroundColor('#2964D6')
                .width(86).height(32).borderRadius(16).textAlign(TextAlign.Center).flexShrink(0)
                .onClick(() => { this.bmCreateFolder(); })
            }
            .width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 })

            Scroll() {
              Column({ space: 0 }) {
                ForEach(this.currentBookmarkList(), (node: BookmarkNode, idx: number) => {
                  Column({ space: 4 }) {
                    // v2.73.1：内联 if 直接读 @State（@Builder 传 boolean 按值不重绘）
                    // 蓝色分割线——上半插到该行前，下半插到该行后
                    if (this.bmMgrDropRowId === node.id && !this.bmMgrDropAfter) {
                      Row() {
                        Circle().width(7).height(7).fill('#1A73E8')
                        Row().height(3).layoutWeight(1).backgroundColor('#1A73E8')
                        Circle().width(7).height(7).fill('#1A73E8')
                      }
                      .width('100%').height(9).flexShrink(0)
                    }
                    Row({ space: 10 }) {
                      if (this.bmSelectMode) {
                        Text(this.bmSelectedIds.indexOf(node.id) >= 0 ? '☑' : '☐')
                          .fontSize(20).fontColor(this.innerUi().ACCENT).flexShrink(0)
                      }
                      if (node.kind === 'folder') {
                        Text('📁').fontSize(18).flexShrink(0)
                      } else {
                        Image(this.bookmarkFavicon(node))
                          .width(18).height(18).borderRadius(3).alt('★')
                          .onError(() => { this.markSiteIconFailed(node.url, this.bookmarkFavicon(node)); })
                          .flexShrink(0)
                      }
                      Text(node.name).fontSize(15).fontColor(this.innerUi().TEXT)
                        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                        .layoutWeight(1).constraintSize({ minWidth: 0 })
                    }
                    .width('100%')
                    .onClick(() => { this.bmHandleManagerRowClick(node, idx); })
                    // 拖拽只绑定在标题区：整行 draggable 会吞掉下方操作按钮的点击。
                    .draggable(!this.bmSelectMode)
                    .onDragStart(() => {
                      this.bmDragId = node.id;
                      const info: DragItemInfo = { extraInfo: node.name };
                      return info;
                    })

                    Text(node.kind === 'link' ? node.url :
                      (countBookmarkLinks(node.children)).toString() + ' 个书签')
                      .fontSize(12).fontColor(this.innerUi().TEXT_3).maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%')

                    // 批量模式下隐藏单条操作按钮，避免误触
                    if (!this.bmSelectMode) {
                      Row({ space: 8 }) {
                        // 与自定义工具栏同款 ↑↓ 排序按钮，统一放在「打开」之前：
                        // 文件夹行比书签行多一个「全部」按钮，放前面才能让所有行上下对齐。
                        // 禁用态灰显、可移动态蓝显、悬停蓝底白字，替代难操控的拖拽。
                        Text('↑').fontSize(12).fontWeight(FontWeight.Medium)
                          .fontColor(this.bmMoveHover === node.id + '|u' ? '#FFFFFF'
                            : (idx > 0 ? '#2964D6' : '#BDC1C6'))
                          .width(26).height(28).textAlign(TextAlign.Center).borderRadius(14)
                          .backgroundColor(this.bmMoveHover === node.id + '|u' ? '#2964D6'
                            : this.innerUi().ACCENT_SOFT)
                          .onHover((v: boolean) => {
                            this.bmMoveHover = v && idx > 0 ? node.id + '|u' : '';
                          })
                          .onClick(() => { this.bmMoveHover = ''; this.bmReorder(node.id, -1); })
                        Text('↓').fontSize(12).fontWeight(FontWeight.Medium)
                          .fontColor(this.bmMoveHover === node.id + '|d' ? '#FFFFFF'
                            : (idx < this.currentBookmarkList().length - 1 ? '#2964D6' : '#BDC1C6'))
                          .width(26).height(28).textAlign(TextAlign.Center).borderRadius(14)
                          .backgroundColor(this.bmMoveHover === node.id + '|d' ? '#2964D6'
                            : this.innerUi().ACCENT_SOFT)
                          .onHover((v: boolean) => {
                            this.bmMoveHover = v && idx < this.currentBookmarkList().length - 1
                              ? node.id + '|d' : '';
                          })
                          .onClick(() => { this.bmMoveHover = ''; this.bmReorder(node.id, 1); })
                        if (node.kind === 'folder') {
                          Text('打开').fontSize(12).fontColor(this.innerUi().ACCENT).backgroundColor(this.innerUi().ACCENT_SOFT)
                            .width(44).height(28).borderRadius(14).textAlign(TextAlign.Center).flexShrink(0)
                            .onClick(() => {
                                                            this.bmFolderPath = this.bmFolderPath.concat([idx]);
                            })
                          Text('全部').fontSize(12).fontColor(this.innerUi().ACCENT).backgroundColor(this.innerUi().ACCENT_SOFT)
                            .width(44).height(28).borderRadius(14).textAlign(TextAlign.Center).flexShrink(0)
                            .onClick(() => {
                                                            this.bmOpenAll(node);
                            })
                        } else {
                          Text('打开').fontSize(12).fontColor(this.innerUi().ACCENT).backgroundColor(this.innerUi().ACCENT_SOFT)
                            .width(44).height(28).borderRadius(14).textAlign(TextAlign.Center).flexShrink(0)
                            .onClick(() => {
                                                            this.navigateTo(node.url, this.bookmarkFavicon(node), node.name);
                            })
                        }
                        Text(node.kind === 'folder' ? '重命名' : '编辑')
                          .fontSize(12).fontColor(this.innerUi().ACCENT).backgroundColor(this.innerUi().ACCENT_SOFT)
                          .width(52).height(28).borderRadius(14).textAlign(TextAlign.Center).flexShrink(0)
                          .onClick(() => {
                                                        this.bmOpenEditor(node);
                          })
                        Text('移动').fontSize(12).fontColor(this.innerUi().ACCENT).backgroundColor(this.innerUi().ACCENT_SOFT)
                          .width(44).height(28).borderRadius(14).textAlign(TextAlign.Center).flexShrink(0)
                          .onClick(() => {
                                                        this.bmOpenMovePicker(node);
                          })
                        if (!this.bmInRoot(node.id)) {
                          Text('移到根目录').fontSize(12).fontColor(this.innerUi().ACCENT).backgroundColor(this.innerUi().ACCENT_SOFT)
                            .width(72).height(28).borderRadius(14).textAlign(TextAlign.Center).flexShrink(0)
                            .onClick(() => {
                                                          this.bmMoveTo(node.id, '__root__');
                            })
                        }
                        Text('删除').fontSize(12).fontColor('#D32F2F').backgroundColor(this.innerUi().DANGER_SOFT)
                          .width(44).height(28).borderRadius(14).textAlign(TextAlign.Center).flexShrink(0)
                          .onClick(() => {
                                                        this.bmDeleteNode(node);
                          })
                      }
                      .width('100%').margin({ top: 2 })
                    }
                    if (this.bmMgrDropRowId === node.id && this.bmMgrDropAfter) {
                      Row() {
                        Circle().width(7).height(7).fill('#1A73E8')
                        Row().height(3).layoutWeight(1).backgroundColor('#1A73E8')
                        Circle().width(7).height(7).fill('#1A73E8')
                      }
                      .width('100%').height(9).flexShrink(0)
                    }
                  }
                  .width('100%')
                  .padding({ left: 14, right: 14, top: 10, bottom: 10 })
                  .backgroundColor(this.bmDropTargetId === node.id ? this.innerUi().ACCENT_SOFT
                    : (this.bmRowHoverId === node.id ? this.innerUi().HOVER : this.innerUi().BG))
                  .border({ width: { bottom: 1 }, color: this.innerUi().BORDER })
                  .onHover((v: boolean) => { this.bmRowHoverId = v ? node.id : ''; })
                  .allowDrop(this.bmSelectMode ? [] : ['text/plain'])
                  .onAreaChange((_old: Area, nw: Area) => {
                    this.bmRowRects.set('mgr_' + node.id,
                      [this.bmPx(nw.globalPosition.y), this.bmPx(nw.height)]);
                  })
                  .onDragEnter((event: DragEvent) => {
                    this.bmDropTargetId = node.id;
                    this.bmUpdateRowDrop(node.id, event, 'mgr');
                  })
                  .onDragMove((event: DragEvent) => { this.bmUpdateRowDrop(node.id, event, 'mgr'); })
                  .onDragLeave(() => {
                    if (this.bmDropTargetId === node.id) { this.bmDropTargetId = ''; }
                    if (this.bmMgrDropRowId === node.id) { this.bmClearRowDrop('mgr'); }
                  })
                  .onDrop(() => {
                    const sourceId: string = this.bmDragId;
                    this.bmDragId = '';
                    this.bmDropTargetId = '';
                    this.bmClearRowDrop('mgr');
                    if (sourceId.length === 0 || sourceId === node.id) { return; }
                    // v2.73：文件夹也按分割线同级排序，不再隐式移入（移入走右键「移动」）
                    this.bmDropBefore(node.id);
                  })
                  .bindContextMenu(this.bmManagerMenu(node), ResponseType.RightClick)
                // key 必须包含当前文件夹路径：切换目录时 bmRevision 不变，
                // 若只用 node.id，ArkUI 会按 key/index 复用上一目录的行组件，
                // 表现为「点 Win工具/政治文献/Learn 却残留书签栏等别处的个别书签」。
                }, (node: BookmarkNode) => this.bmFolderPath.join('-') + '_' + node.id + '_' + this.bmRevision)
              }
              .width('100%')
            }
            .layoutWeight(1).width('100%').scrollBar(BarState.Auto)
          }
          .layoutWeight(1).height('100%')
        }
        .layoutWeight(1).width('100%')
      }
      .width('100%').height('100%').backgroundColor(this.innerUi().BG)

      // 编辑浮层（新增网址 / 重命名）：与「收藏到」弹窗同宽同圆角，避免大屏下横向过宽
      if (this.bmShowEditor) {
        Column() {
          Text(this.bmEditId.length > 0 ? '编辑' : '添加到 ' + this.bookmarkBreadcrumb())
            .fontSize(16).fontWeight(FontWeight.Medium).fontColor(this.innerUi().TEXT).margin({ bottom: 12 })
          TextInput({ text: this.bmEditName, placeholder: '名称' })
                 .placeholderColor(this.innerUi().TEXT_3)
                 .fontColor(this.innerUi().TEXT)
            .fontSize(14).height(36).margin({ bottom: 8 })
            .backgroundColor(this.innerUi().SURFACE_2)
            .onChange((v: string) => { this.bmEditName = v; })
          TextInput({ text: this.bmEditUrl, placeholder: 'https://...' })
                 .placeholderColor(this.innerUi().TEXT_3)
            .fontSize(13).height(36).margin({ bottom: 16 })
            .backgroundColor(this.innerUi().SURFACE_2)
            .onChange((v: string) => { this.bmEditUrl = v; })
          Row({ space: 10 }) {
            Button('取消').fontSize(13).backgroundColor(this.innerUi().CHIP).fontColor(this.innerUi().TEXT)
              .onClick(() => { this.bmShowEditor = false; })
            Button('保存').fontSize(13).onClick(() => { this.bmSaveEdit(); })
          }
          .width('100%').justifyContent(FlexAlign.End)
        }
        .padding(16).backgroundColor(this.innerUi().BG)
        .borderRadius(12).border({ width: 1, color: '#D8D8DE' })
        .shadow({ radius: 14, color: '#44000000' })
        .width(340).constraintSize({ maxWidth: '86%' })
      }

      // 移动到文件夹选择框：与「收藏到」弹窗同宽同圆角
      if (this.bmShowMovePicker) {
        Column() {
          Text('移动到文件夹').fontSize(16).fontWeight(FontWeight.Medium).margin({ bottom: 4 })
          Text('第一行“移动到根目录”可直接移出当前文件夹')
            .fontSize(11).fontColor(this.innerUi().TEXT_3).margin({ bottom: 10 })
          Scroll() {
            Column() {
              ForEach(this.bmFolderOptions(), (folder: BookmarkNode) => {
                Text(folder.id === '__root__'
                  ? (this.bmInRoot(this.bmMoveNodeId)
                    ? '📁 全部书签（根目录 · 当前位置）' : '📁 移动到根目录')
                  : ('📂 ' + folder.name +
                    (folder.children.some((n: BookmarkNode) => n.id === this.bmMoveNodeId)
                      ? '（当前位置）' : '')))
                  .fontSize(13)
                  .fontColor((folder.id === '__root__'
                    ? this.bmInRoot(this.bmMoveNodeId)
                    : folder.children.some((n: BookmarkNode) => n.id === this.bmMoveNodeId))
                    ? '#9A9AA0' : (folder.id === '__root__' ? this.innerUi().ACCENT : this.innerUi().TEXT))
                  .fontWeight(folder.id === '__root__' ? FontWeight.Medium : FontWeight.Normal)
                  .width('100%').padding({ left: 12, right: 12, top: 10, bottom: 10 })
                  .onClick(async () => {
                    await this.bmMoveTo(this.bmMoveNodeId, folder.id);
                    this.bmShowMovePicker = false;
                    this.bmMoveNodeId = '';
                  })
              }, (folder: BookmarkNode) => folder.id)
            }
          }
          .width('100%').height(260)
          Row() {
            Button('取消').fontSize(13).backgroundColor(this.innerUi().CHIP).fontColor(this.innerUi().TEXT)
              .onClick(() => { this.bmShowMovePicker = false; })
          }
          .width('100%').justifyContent(FlexAlign.End).margin({ top: 8 })
        }
        .padding(16).backgroundColor(this.innerUi().BG)
        .borderRadius(12).border({ width: 1, color: '#D8D8DE' })
        .shadow({ radius: 14, color: '#44000000' })
        .width(340).constraintSize({ maxWidth: '86%' })
      }
    }
    .layoutWeight(1).width('100%')
  }

  @Builder
  historyPanel() {
    Column() {
      // ===== 顶部：标题 + 搜索 + 分组切换 + 多选操作（对齐 Chrome chrome://history）=====
      Row() {
        Text('历史记录').fontSize(22).fontWeight(FontWeight.Bold).fontColor(this.innerUi().TEXT)
        Blank()
        if (this.historySelecting) {
          Text('全选').fontSize(12).fontColor(this.innerUi().ACCENT)
            .onClick(() => {
              this.historySelectedUrls = this.filteredHistory().map((h: HistoryEntry) => h.url);
            })
          Text('取消').fontSize(12).fontColor(this.innerUi().TEXT_2).margin({ left: 16 })
            .onClick(() => {
              this.historySelecting = false;
              this.historySelectedUrls = [];
            })
        } else {
          Text('清空').fontSize(12).fontColor('#D32F2F').onClick(() => this.clearHistory())
        }
      }
      .width('100%').padding({ left: 28, right: 28, top: 22, bottom: 12 })

      Row({ space: 12 }) {
        TextInput({ placeholder: '搜索历史记录', text: this.historyQuery })
               .placeholderColor(this.innerUi().TEXT_3)
               .fontColor(this.innerUi().TEXT)
          .width(360).height(36).fontSize(13)
          .backgroundColor(this.innerUi().SURFACE_2).border({ width: 1, color: this.innerUi().BORDER, radius: 18 })
          .padding({ left: 16, right: 12 })
          .onChange((v: string) => { this.historyQuery = v; })
        // 分段切换：按日期 / 按网站（Chrome 的「按日期排序 / 按分组」等价物）
        Row({ space: 0 }) {
          Text('按日期').fontSize(12)
            .fontColor(this.historyGroupMode === 'date' ? this.innerUi().ACCENT : 'this.innerUi().TEXT_2')
            .fontWeight(this.historyGroupMode === 'date' ? FontWeight.Medium : FontWeight.Normal)
            .padding({ left: 14, right: 14, top: 8, bottom: 8 })
            .backgroundColor(this.historyGroupMode === 'date' ? this.innerUi().ACCENT_SOFT : Color.Transparent)
            .borderRadius(4)
            .onClick(() => { this.historyGroupMode = 'date'; })
          Text('按网站').fontSize(12)
            .fontColor(this.historyGroupMode === 'site' ? this.innerUi().ACCENT : 'this.innerUi().TEXT_2')
            .fontWeight(this.historyGroupMode === 'site' ? FontWeight.Medium : FontWeight.Normal)
            .padding({ left: 14, right: 14, top: 8, bottom: 8 })
            .backgroundColor(this.historyGroupMode === 'site' ? this.innerUi().ACCENT_SOFT : Color.Transparent)
            .borderRadius(4)
            .onClick(() => { this.historyGroupMode = 'site'; })
        }
        Blank()
        if (this.historySelectedUrls.length > 0) {
          Text('删除选中（' + this.historySelectedUrls.length.toString() + '）')
            .fontSize(12).fontColor('#FFFFFF').backgroundColor('#D32F2F')
            .padding({ left: 14, right: 14, top: 8, bottom: 8 }).borderRadius(4)
            .onClick(() => { this.historyDeleteUrls(this.historySelectedUrls.slice()); })
        } else {
          Text('多选').fontSize(12).fontColor(this.innerUi().CHIP_TEXT)
            .border({ width: 1, color: this.innerUi().BORDER, radius: 4 })
            .padding({ left: 14, right: 14, top: 7, bottom: 7 })
            .onClick(() => { this.historySelecting = true; })
        }
      }
      .width('100%').padding({ left: 28, right: 28, bottom: 10 })

      // ===== 主体：白色卡片 + 分组标题 + 宽松的条目行 =====
      if (this.filteredHistory().length === 0) {
        Column() {
          Text(Ico.history).fontFamily(Ico.FONT).fontSize(44).fontColor('#DADCE0')
          Text(this.historyQuery.length > 0 ? '没有找到匹配的历史记录' : '暂无历史记录')
            .fontSize(14).fontColor(this.innerUi().TEXT_3).margin({ top: 12 })
        }
        .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
      } else {
        List() {
          ForEach(this.groupHistory(this.filteredHistory()), (group: HistoryGroup) => {
            ListItem() {
              Column({ space: 0 }) {
                // 分组标题
                Row({ space: 10 }) {
                  Text(Ico.clock).fontFamily(Ico.FONT).fontSize(13).fontColor(this.innerUi().TEXT_2)
                  Text(group.label).fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.innerUi().TEXT)
                  Text('（' + group.items.length.toString() + '）').fontSize(12).fontColor(this.innerUi().TEXT_3)
                }
                .width('100%').padding({ left: 20, right: 20, top: 16, bottom: 8 })

                ForEach(group.items, (item: HistoryEntry) => {
                  Row({ space: 12 }) {
                    // 复选框（仅多选模式占位，非多选时留空保持对齐）。
                    // 用自绘勾选圆替代原生 Checkbox：x86 ArkUI 下原生 Checkbox.onChange
                    // 与父容器点击叠加会重复切换选中态，连续勾选时导致进程无响应。
                    if (this.historySelecting) {
                      Text(this.historySelectedUrls.indexOf(item.url) >= 0 ? '✓' : '')
                        .fontSize(13).fontWeight(FontWeight.Bold).fontColor('#FFFFFF')
                        .width(18).height(18).borderRadius(3)
                        .textAlign(TextAlign.Center)
                        .backgroundColor(this.historySelectedUrls.indexOf(item.url) >= 0
                          ? '#2964D6' : '#FFFFFF')
                        .border({ width: 1, color: this.historySelectedUrls.indexOf(item.url) >= 0
                          ? '#2964D6' : '#BDC1C6' })
                        .hitTestBehavior(HitTestMode.Block)
                        .onClick(() => { this.historyToggleSelected(item.url); })
                    } else {
                      Text(Ico.globe).fontFamily(Ico.FONT).fontSize(16).fontColor('#8AB4F8').width(18)
                    }
                    // 标题 + 网址（宽松两行）。点击只挂在这里，不能挂整行 Row：
                    // 整行 onClick 会与 Checkbox.onChange 双重触发 historyToggleSelected，
                    // 导致勾选状态来回翻转、连续勾选第二条时 UI 线程卡死（进程无响应）。
                    Column({ space: 4 }) {
                      Text(item.title.length > 0 ? item.title : urlHost(item.url))
                        .fontSize(14).fontColor(this.innerUi().TEXT)
                        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                      Text(item.url).fontSize(11).fontColor(this.innerUi().TEXT_2)
                        .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                    }
                    .alignItems(HorizontalAlign.Start).layoutWeight(1)
                    .onClick(() => {
                      if (this.historySelecting) {
                        this.historyToggleSelected(item.url);
                      } else {
                        this.navigateTo(item.url);
                      }
                    })
                    // 时间
                    Text(this.historyTime(item.timestamp)).fontSize(11).fontColor(this.innerUi().TEXT_3).width(44)
                      .textAlign(TextAlign.End)
                    // 单条清除（对齐 Chrome 历史条目移除，直接可见，无需先开三点菜单）。
                    // 悬停显示圆形灰底并加深图标，与三点菜单保持一致的点击反馈。
                    Text('×').fontSize(18)
                      .fontColor(this.historyHoverKey === item.url + '|' + item.timestamp.toString() + '|x'
                        ? '#D32F2F' : '#9AA0A6')
                      .width(28).height(28).textAlign(TextAlign.Center)
                      .borderRadius(14)
                      .backgroundColor(this.historyHoverKey === item.url + '|' + item.timestamp.toString() + '|x'
                        ? '#F1F3F4' : Color.Transparent)
                      .onHover((isHover: boolean) => {
                        this.historyHoverKey = isHover
                          ? item.url + '|' + item.timestamp.toString() + '|x' : '';
                      })
                      .onClick(() => {
                        this.historyHoverKey = '';
                        this.historyDeleteUrls([item.url]);
                      })
                    // 三点菜单（右键同款）
                    Text(Ico.ellipsis).fontFamily(Ico.FONT).fontSize(16)
                      .fontColor(this.historyHoverKey === item.url + '|' + item.timestamp.toString() + '|m'
                        ? '#1A1A1A' : '#5F6368')
                      .width(28).height(28).textAlign(TextAlign.Center)
                      .borderRadius(14)
                      .backgroundColor(this.historyHoverKey === item.url + '|' + item.timestamp.toString() + '|m'
                        ? '#E8EAED' : Color.Transparent)
                      .onHover((isHover: boolean) => {
                        this.historyHoverKey = isHover
                          ? item.url + '|' + item.timestamp.toString() + '|m' : '';
                      })
                      .bindMenu(this.historyItemMenu(item.url, item.timestamp))
                  }
                  .width('100%')
                  // v2.59：右侧留 36vp，避免 ⋯ 按钮贴到滚动条被遮住点不到（图一）
                  .padding({ left: 20, right: 36, top: 11, bottom: 11 })
                  .backgroundColor(this.historySelectedUrls.indexOf(item.url) >= 0 ? this.innerUi().ACCENT_SOFT : this.innerUi().BG)
                  .border({ width: { bottom: 1 }, color: this.innerUi().BORDER })
                  .bindContextMenu(this.historyItemMenu(item.url, item.timestamp), ResponseType.RightClick)
                }, (item: HistoryEntry) => item.url + '|' + item.timestamp.toString())
              }
              .width('100%')
              .backgroundColor(this.innerUi().BG)
              .borderRadius(10)
              .margin({ left: 28, right: 28, bottom: 14 })
              .padding({ bottom: 6 })
            }
          // 键必须含组内条目签名：搜索筛选只改变组内的 items、组名不变，
          // 若只用 group.label，ArkUI 会复用旧分组组件，列表仍显示未筛选的旧条目。
          }, (group: HistoryGroup) => group.label + '|' +
            group.items.map((h: HistoryEntry) => h.url + '@' + h.timestamp.toString()).join(';'))
        }
        .layoutWeight(1).width('100%')
        .backgroundColor(this.innerUi().SURFACE)
      }
    }
    .layoutWeight(1)
    .width('100%')
    .backgroundColor(this.innerUi().BG)
  }

  /** v2.58：历史条目右键/三点菜单——只保留用户要的四项，其余交给 Chrome 自己。 */
  @Builder
  historyItemMenu(url: string, timestamp: number) {
    Menu() {
      MenuItem({ content: '在新标签页中打开' })
        .onClick(() => {
          this.historyCtxTarget = { url: url, timestamp: timestamp };
          this.historyCtxOpenNewTab();
        })
      MenuItem({ content: '在拆分视图中打开' })
        .onClick(() => {
          this.historyCtxTarget = { url: url, timestamp: timestamp };
          this.historyCtxOpenSplit();
        })
      MenuItem({ content: '复制链接地址' })
        .onClick(() => {
          this.historyCtxTarget = { url: url, timestamp: timestamp };
          this.historyCtxCopyLink();
        })
      MenuItem({ content: '删除' })
        .onClick(() => {
          this.historyCtxTarget = { url: url, timestamp: timestamp };
          this.historyCtxDeleteOne();
        })
    }
    .width(200)
    .font({ size: 14 })
  }

  @Builder
  cefExtensionPanel() {
    Scroll() {
      Column({ space: 12 }) {
        Column() {
          Text('CEF 内核 / MV3 扩展').fontSize(18).fontWeight(FontWeight.Medium)
          Text('真实 Chromium 内核 · 支持 content script / service worker / storage')
            .fontSize(11).fontColor(this.innerUi().TEXT_3)
        }
        .width('100%').alignItems(HorizontalAlign.Start)

        Row({ space: 8 }) {
          Text(this.cefStatus.available ? '● 内核已加载' : '○ 内核未探测')
            .fontSize(12).fontColor(this.cefStatus.available ? '#1A9D55' : '#C0A020')
          Text('窗口ID ' + this.cefStatus.previewWindowId.toString())
            .fontSize(11).fontColor(this.innerUi().TEXT_3)
          Blank()
          Text('探测内核').fontSize(12).fontColor(this.innerUi().ACCENT)
            .onClick(() => { this.cefRefreshStatus(); })
        }
        .width('100%')

        // 观星式启动/注入状态：区分"装上了"与"每个网页真正生效"
        Column({ space: 3 }) {
          Text((this.cefServiceReady ? '● 扩展服务已启动' : '○ 扩展服务未就绪') +
            ' · 网页注入：' + (this.cefInjectStatus.length > 0 ? this.cefInjectStatus : '本页暂无扩展脚本'))
            .fontSize(11).fontColor(this.cefServiceReady ? '#1A9D55' : '#C0A020')
          Text('说明：普通网页通过 chrome API 兼容层注入 content script；' +
            '需要 service worker / native messaging 的扩展由 CEF 内核加载。')
            .fontSize(10).fontColor(this.innerUi().TEXT_3)
        }
        .width('100%').alignItems(HorizontalAlign.Start)

        Text(this.cefMessage.length > 0 ? this.cefMessage : this.cefStatus.probe)
          .fontSize(11).fontColor(this.innerUi().TEXT_2).width('100%')
          .maxLines(6).textOverflow({ overflow: TextOverflow.Ellipsis })

        Row({ space: 8 }) {
          Text('打开扩展管理页').fontSize(12).fontColor('#FFFFFF').backgroundColor('#6A3FD6')
            .padding({ left: 10, right: 10, top: 7, bottom: 7 }).borderRadius(5)
            .onClick(() => { this.cefOpenExtensionManager(); })
          Text('打开扩展页面').fontSize(12).fontColor(this.innerUi().ACCENT)
            .onClick(() => { this.cefOpenExtensionPage(); })
          Text('关闭内嵌页').fontSize(12).fontColor(this.innerUi().TEXT_3)
            .onClick(() => { cefClose(); })
        }
        .width('100%')

        Row({ space: 8 }) {
          Text('开发者模式').fontSize(12)
          Toggle({ type: ToggleType.Switch, isOn: this.cefDeveloperMode })
            .onChange(async (on: boolean) => {
              if (!this.cefStatus.available) { await this.cefRefreshStatus(); }
              if (!this.cefStatus.available) {
                this.cefDeveloperMode = !on;
                this.cefMessage = '内核库未加载，开发者模式接口会返回 -1。请先确认上方探测成功。';
                return;
              }
              this.cefDeveloperMode = on;
              const code: number = cefDevMode(on);
              this.cefMessage = '开发者模式已设为 ' + on.toString() + '，返回码：' +
                code.toString() + (code < 0 ? '\n（内核已加载但扩展服务尚未就绪，属观星适配边界）' : '');
            })
        }
        .width('100%')

        Text('扩展 ID（32 位 a-p，或从商店链接识别）').fontSize(12).fontColor(this.innerUi().CHIP_TEXT)
        TextInput({ text: this.cefExtensionId, placeholder: '例如 ckcendljdlmgnhghiaomidhiiclmapok' })
                .placeholderColor(this.innerUi().TEXT_3)
                .fontColor(this.innerUi().TEXT)
          .height(36).fontSize(12).width('100%')
          .backgroundColor(this.innerUi().SURFACE).border({ width: 1, color: this.innerUi().BORDER, radius: 6 })
          .padding({ left: 10, right: 10 })
          .onChange((v: string) => { this.cefExtensionId = v.trim(); })

        Row({ space: 12 }) {
          Text('启用').fontSize(12).fontColor('#1A9D55')
            .onClick(() => { this.cefSetEnabled(true); })
          Text('停用').fontSize(12).fontColor('#C07A20')
            .onClick(() => { this.cefSetEnabled(false); })
          Text('卸载').fontSize(12).fontColor('#D04040')
            .onClick(() => { this.cefUninstallExtension(); })
          Text('刷新列表').fontSize(12).fontColor(this.innerUi().ACCENT)
            .onClick(() => { this.cefRefreshSnapshot(); })
        }
        .width('100%')

        Text('安装到浏览器（按商店链接 / ID）').fontSize(13).fontWeight(FontWeight.Medium)
        Text('按浏览器内核安装流程：粘贴 Edge/Chrome 扩展详情页链接或 32 位 ID，内核会从官方 CRX 直链' +
          '下载并按 ID 安装，全程无需点商店里那个灰掉的「获取」。')
          .fontSize(11).fontColor(this.innerUi().TEXT_3)
        Row({ space: 8 }) {
          TextInput({ text: this.storeInput, placeholder: '粘贴 Edge/Chrome 商店链接或 32 位 ID' })
                      .placeholderColor(this.innerUi().TEXT_3)
            .layoutWeight(1).height(34).fontSize(12)
            .backgroundColor(this.innerUi().SURFACE).border({ width: 1, color: this.innerUi().BORDER, radius: 6 })
            .padding({ left: 10, right: 10 })
            .onChange((v: string) => { this.storeInput = v; })
          Text('识别').fontSize(12).fontColor(this.innerUi().ACCENT)
            .onClick(() => { this.cefParseStoreLink(); })
        }
        .width('100%')
        Text('安装到浏览器').fontSize(12).fontColor('#FFFFFF').backgroundColor('#2964D6')
          .padding({ left: 12, right: 12, top: 8, bottom: 8 }).borderRadius(5)
          .margin({ top: 8 })
          .onClick(() => { this.cefInstallFromStore(); })

        Text('高级：安装本地 CRX 文件').fontSize(12).fontColor(this.innerUi().TEXT_3).margin({ top: 12 })
        Text('已有 .crx 文件时可走本地路径安装；ID 留空则由内核从 CRX 公钥推导。')
          .fontSize(10).fontColor(this.innerUi().TEXT_3)
        Text('选择本地 CRX 并安装').fontSize(11).fontColor(this.innerUi().ACCENT)
          .padding({ left: 10, right: 10, top: 6, bottom: 6 })
          .onClick(() => { this.cefPickAndInstall(); })

        Text('扩展快照（CEF 内核原始输出）').fontSize(13).fontWeight(FontWeight.Medium)
        Text(this.cefSnapshot.length > 0 ? this.cefSnapshot : '[]')
          .fontSize(10).fontColor(this.innerUi().TEXT_2).width('100%')
          .maxLines(40).textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 24 })
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%').height('100%')
    .backgroundColor(this.innerUi().BG)
  }

  // ---------- PC 分栏式设置页 ----------
  private settingMatch(keys: string): boolean {
    const q: string = this.settingSearch.trim().toLowerCase();
    return q.length === 0 || keys.toLowerCase().includes(q);
  }

  private settingsSectionMatch(s: SettingsSection): boolean {
    const q: string = this.settingSearch.trim().toLowerCase();
    return q.length === 0 || (s.name + ' ' + s.keys).toLowerCase().includes(q);
  }

  private currentSettingsSection(): SettingsSection {
    for (const s of SETTINGS_SECTIONS) {
      if (s.id === this.settingsSection) { return s; }
    }
    return SETTINGS_SECTIONS[0];
  }

  private startupLabel(): string {
    if (this.settings.startupMode === 'restore') { return '恢复上次'; }
    if (this.settings.startupMode === 'custom') { return '指定网址'; }
    return '新标签页';
  }

  private bookmarkBarLabel(): string {
    if (this.settings.bookmarkBarMode === 'always') { return '总是显示'; }
    if (this.settings.bookmarkBarMode === 'never') { return '从不'; }
    return '仅新标签页';
  }

  private uaModeLabel(): string {
    const idx: number = UA_PRESET_VALUES.indexOf(this.settings.userAgentMode);
    if (this.settings.userAgentMode === 'custom') { return '自定义'; }
    return idx >= 0 ? UA_PRESET_LABELS[idx] : '桌面 Chrome';
  }

  private searchEngineNames(): string[] {
    const names: string[] = [];
    for (const e of SEARCH_ENGINES) { names.push(e.name); }
    return names;
  }

  @Builder
  settingNavItem(s: SettingsSection) {
    Row({ space: 12 }) {
      Text(s.icon).fontFamily(Ico.FONT)
        .fontSize(17)
        .fontColor(s.id === 'tabs' ? Ui.GOLD
          : (s.id === this.settingsSection ? this.innerUi().ACCENT : this.innerUi().TEXT_2))
        .width(22).textAlign(TextAlign.Center)
      Text(s.name).fontSize(14)
        .fontColor(s.id === this.settingsSection ? this.innerUi().ACCENT : this.innerUi().CHIP_TEXT)
        .fontWeight(s.id === this.settingsSection ? FontWeight.Medium : FontWeight.Normal)
    }
    .width('100%').height(40).padding({ left: 14, right: 14 })
    .borderRadius(10)
    .backgroundColor(s.id === this.settingsSection ? this.innerUi().ACCENT_SOFT : Color.Transparent)
    .opacity(this.settingsSectionMatch(s) ? 1 : 0.4)
    .onClick(() => {
      this.settingsSection = s.id;
      this.settingSearch = '';
      // v2.57：切到含密码/脚本的分区时重新加载，避免条数停留在上次快照。
      if (s.id === 'privacy') { this.refreshCredentials(); }
      if (s.id === 'data') {
        this.refreshScripts();
        this.scriptStore.isPolyfillEnabled().then((v: boolean) => { this.scriptPolyfill = v; });
      }
    })
  }

  @Builder
  settingCardTitle(title: string) {
    // 全局搜索时卡片标题会与分类标题重复，隐藏它，把结果直接摊在分类标题下
    if (this.settingSearch.trim().length === 0) {
      Text(title).fontSize(18).fontWeight(FontWeight.Medium).fontColor(this.innerUi().TEXT)
        .width('100%').padding({ left: 24, right: 24, top: 18, bottom: 12 })
    }
  }

  @Builder
  settingToggle(p: SettingToggleParams) {
    if (this.settingMatch(p.keys)) {
      Row() {
        Column({ space: 3 }) {
          Text(p.label).fontSize(16).fontColor(this.innerUi().TEXT)
          if (p.sub.length > 0) { Text(p.sub).fontSize(14).fontColor(this.innerUi().TEXT_2); }
        }
        .layoutWeight(1).alignItems(HorizontalAlign.Start)
        Toggle({ type: ToggleType.Switch, isOn: p.checked }).onChange(p.onChange)
      }
      .width('100%').padding({ left: 24, right: 24, top: 14, bottom: 14 })
      .border({ width: { bottom: 1 }, color: this.innerUi().DIVIDER })
    }
  }

  @Builder
  settingActionRow(p: SettingActionParams) {
    if (this.settingMatch(p.keys)) {
      Row() {
        Column({ space: 3 }) {
          Text(p.label).fontSize(16).fontColor(this.innerUi().TEXT)
          if (p.sub.length > 0) { Text(p.sub).fontSize(14).fontColor(this.innerUi().TEXT_2); }
        }
        .layoutWeight(1).alignItems(HorizontalAlign.Start)
        Text(p.action).fontSize(14)
          .fontColor(p.danger ? '#D32F2F' : this.innerUi().ACCENT)
          .backgroundColor(p.danger ? this.innerUi().DANGER_SOFT : this.innerUi().ACCENT_SOFT)
          .padding({ left: 16, right: 16, top: 8, bottom: 8 })
          .borderRadius(16)
          .onClick(p.onClick)
      }
      .width('100%').padding({ left: 24, right: 24, top: 14, bottom: 14 })
      .border({ width: { bottom: 1 }, color: this.innerUi().DIVIDER })
    }
  }

  @Builder
  settingChoiceRow(p: SettingChoiceParams) {
    if (this.settingMatch(p.keys)) {
      Row() {
        Column({ space: 3 }) {
          Text(p.label).fontSize(16).fontColor(this.innerUi().TEXT)
          if (p.sub.length > 0) { Text(p.sub).fontSize(14).fontColor(this.innerUi().TEXT_2); }
        }
        // 不能用 layoutWeight(1) 与右侧 FlexWrap.Wrap 的 Flex 并列：
        // x86 ArkUI 下 Flex 会先按无界宽度测量，把左侧 Column 挤成 0 宽导致标题消失。
        .width('36%').alignItems(HorizontalAlign.Start)
        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.End }) {
          ForEach(p.options, (o: string) => {
            Text(o).fontSize(14)
              .fontColor(o === p.current ? '#FFFFFF' : this.innerUi().CHIP_TEXT)
              .backgroundColor(o === p.current ? '#2964D6' : this.innerUi().CHIP)
              .padding({ left: 14, right: 14, top: 7, bottom: 7 })
              .borderRadius(16).margin({ left: 8, bottom: 5 })
              .onClick(() => { p.onPick(o); })
          }, (o: string) => o)
        }
        .width('64%')
      }
      .width('100%').padding({ left: 24, right: 24, top: 14, bottom: 14 })
      .border({ width: { bottom: 1 }, color: this.innerUi().DIVIDER })
    }
  }

  @Builder
  settingButtonsRow(p: SettingButtonsParams) {
    if (this.settingMatch(p.keys)) {
      Row() {
        Column({ space: 3 }) {
          Text(p.label).fontSize(16).fontColor(this.innerUi().TEXT)
          if (p.sub.length > 0) { Text(p.sub).fontSize(14).fontColor(this.innerUi().TEXT_2); }
        }
        .width('36%').alignItems(HorizontalAlign.Start)
        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.End }) {
          ForEach(p.buttons, (b: string, i: number) => {
            Button(b).fontSize(14).height(34)
              .backgroundColor(i === 0 ? '#2964D6' : this.innerUi().CHIP)
              .fontColor(i === 0 ? '#FFFFFF' : this.innerUi().TEXT)
              .margin({ left: 6, bottom: 4 })
              .onClick(() => { p.onPick(i); })
          }, (b: string, i: number) => b + i.toString())
        }
        .width('64%')
      }
      .width('100%').padding({ left: 24, right: 24, top: 14, bottom: 14 })
      .border({ width: { bottom: 1 }, color: this.innerUi().DIVIDER })
    }
  }

  @Builder
  settingTextRow(p: SettingTextParams) {
    if (this.settingMatch(p.keys)) {
      Row() {
        Column({ space: 3 }) {
          Text(p.label).fontSize(16).fontColor(this.innerUi().TEXT)
          if (p.sub.length > 0) { Text(p.sub).fontSize(14).fontColor(this.innerUi().TEXT_2); }
        }
        .layoutWeight(1).alignItems(HorizontalAlign.Start)
        TextInput({ text: p.value, placeholder: p.placeholder })
               .placeholderColor(this.innerUi().TEXT_3)
               .fontColor(this.innerUi().TEXT)
          .width(300).height(38).fontSize(15)
          .backgroundColor(this.innerUi().BG)
          .border({ width: 1, color: this.innerUi().BORDER, radius: 8 })
          .onChange(p.onChange).onSubmit(p.onSubmit)
      }
      .width('100%').padding({ left: 24, right: 24, top: 14, bottom: 14 })
      .border({ width: { bottom: 1 }, color: this.innerUi().DIVIDER })
    }
  }

  @Builder
  settingSliderRow(p: SettingSliderParams) {
    if (this.settingMatch(p.keys)) {
      Row() {
        Column({ space: 3 }) {
          Text(p.label).fontSize(16).fontColor(this.innerUi().TEXT)
          if (p.sub.length > 0) { Text(p.sub).fontSize(14).fontColor(this.innerUi().TEXT_2); }
        }
        .layoutWeight(1).alignItems(HorizontalAlign.Start)
        Text('A').fontSize(12).fontColor(this.innerUi().TEXT_3)
        Slider({ value: p.value, min: 50, max: 200, step: 10, style: SliderStyle.OutSet })
          .width(160).onChange(p.onChange)
        Text('A').fontSize(19).fontColor(this.innerUi().TEXT_3)
      }
      .width('100%').padding({ left: 24, right: 24, top: 14, bottom: 14 })
      .border({ width: { bottom: 1 }, color: this.innerUi().DIVIDER })
    }
  }

  @Builder
  settingNote(text: string, keys: string) {
    if (this.settingMatch(keys)) {
      Text(text).fontSize(14).fontColor(this.innerUi().TEXT_3).lineHeight(22)
        .width('100%').padding({ left: 24, right: 24, top: 14, bottom: 16 })
    }
  }

  @Builder
  settingsGeneral() {
    Column() {
      Column() {
        this.settingCardTitle('启动时')
        this.settingChoiceRow({
          label: '打开方式',
          sub: '启动浏览器时显示的页面',
          options: ['新标签页', '恢复上次', '指定网址'],
          current: this.startupLabel(),
          onPick: (v: string) => {
            if (v === '恢复上次') { this.settings.startupMode = 'restore'; }
            else if (v === '指定网址') { this.settings.startupMode = 'custom'; }
            else { this.settings.startupMode = 'newtab'; }
            this.applySettings();
          },
          keys: '启动时 新标签页 恢复上次 指定网址'
        })
        // Chromium homepage_is_newtabpage：主页可设为新标签页，也可指定自定义网址。
        this.settingChoiceRow({
          label: '主页',
          sub: '点击 ⌂ 主页按钮时打开哪个页面',
          options: ['新标签页', '自定义网址'],
          current: this.settings.homeIsNewTabPage ? '新标签页' : '自定义网址',
          onPick: (v: string) => {
            this.settings.homeIsNewTabPage = v === '新标签页';
            this.applySettings();
          },
          keys: '设置主页 主页 新标签页 自定义网址 起始页'
        })
        if (!this.settings.homeIsNewTabPage) {
          this.settingTextRow({
            label: '主页网址',
            sub: '⌂ 主页按钮与启动时「指定网址」共用此地址',
            value: this.settings.homePage,
            placeholder: '例如 https://www.example.com',
            onChange: (v: string) => { this.settings.homePage = v.trim(); },
            onSubmit: () => {
              this.applySettings();
              promptAction.showToast({ message: '主页已保存，点 ⌂ 即可打开', duration: 1400 });
            },
            keys: '设置主页 主页 指定网址 起始页'
          })
        }
        this.settingButtonsRow({
          label: '主页按钮',
          sub: '点击工具栏 ⌂ 时打开',
          buttons: ['使用当前网页', '恢复起始页', '保存主页'],
          onPick: (i: number) => {
            if (i === 0) { this.setHomeFromCurrentTab(); }
            else if (i === 1) {
              this.settings.homePage = '';
              this.applySettings();
              promptAction.showToast({ message: '主页已恢复为起始页', duration: 1200 });
            } else {
              this.applySettings();
              promptAction.showToast({ message: '主页已保存，点 ⌂ 即可打开', duration: 1400 });
            }
          },
          keys: '主页 起始页 当前网页 保存'
        })
      }
      .width('100%').margin({ bottom: 20 })
      .border({ width: 1, color: this.innerUi().BORDER, radius: 12 }).backgroundColor(this.innerUi().BG)

      Column() {
        this.settingCardTitle('收藏夹栏')
        this.settingChoiceRow({
          label: '显示时机',
          sub: '书签栏位于地址栏下方',
          options: ['总是显示', '仅新标签页', '从不'],
          current: this.bookmarkBarLabel(),
          onPick: (v: string) => {
            if (v === '总是显示') { this.settings.bookmarkBarMode = 'always'; }
            else if (v === '从不') { this.settings.bookmarkBarMode = 'never'; }
            else { this.settings.bookmarkBarMode = 'newtab'; }
            this.applySettings();
          },
          keys: '收藏夹栏 总是显示 仅新标签页 从不'
        })
      }
      .width('100%').margin({ bottom: 20 })
      .border({ width: 1, color: this.innerUi().BORDER, radius: 12 }).backgroundColor(this.innerUi().BG)

      Column() {
        this.settingCardTitle('浏览器标识（UA）')
        Row() {
          Column({ space: 3 }) {
            Text('浏览器标识（UA）').fontSize(16).fontColor(this.innerUi().TEXT)
            if (this.settingSearch.trim().length === 0) {
              Text('遇到网页无图或排版错乱时再展开切换，改动后立即重新加载网页')
                .fontSize(14).fontColor(this.innerUi().TEXT_2)
            }
          }
          .layoutWeight(1).alignItems(HorizontalAlign.Start)
        Text(this.uaOpen ? '收起' : '自定义 ›').fontSize(14)
          .fontColor(this.settingsFoldHover === 'ua' ? '#FFFFFF' : this.innerUi().ACCENT)
          .backgroundColor(this.settingsFoldHover === 'ua' ? '#2964D6' : this.innerUi().ACCENT_SOFT)
          .padding({ left: 14, right: 14, top: 8, bottom: 8 })
          .borderRadius(16)
          .onHover((v: boolean) => { this.settingsFoldHover = v ? 'ua' : ''; })
          .onClick(() => { this.settingsFoldHover = ''; this.uaOpen = !this.uaOpen; })
        }
        .width('100%').padding({ left: 24, right: 24, top: 14, bottom: 14 })
        .border({ width: { bottom: 1 }, color: this.innerUi().DIVIDER })

        if (this.uaOpen) {
          this.settingNote('部分网站会按 UA 版本拒绝加载（如网易 CDN 曾屏蔽 Chrome/131）。遇到网页无图、排版错乱时，可切换预设或填自定义 UA；改动后会立即重新加载已打开的网页。', '浏览器标识 UA 自定义 网易 兼容')
          this.settingChoiceRow({
            label: '身份预设',
            sub: '伪装成哪类浏览器访问网站',
            options: ['桌面 Chrome', '桌面 Edge', '桌面 Firefox', '移动设备', '系统默认', '自定义'],
            current: this.uaModeLabel(),
            onPick: (v: string) => {
              const idx: number = UA_PRESET_LABELS.indexOf(v);
              if (v === '自定义') { this.settings.userAgentMode = 'custom'; }
              else if (idx >= 0) { this.settings.userAgentMode = UA_PRESET_VALUES[idx]; }
              this.applySettings();
            },
            keys: '浏览器标识 UA 桌面 Chrome Edge Firefox 移动 系统默认 自定义'
          })
          if (this.settings.userAgentMode === 'custom') {
            this.settingTextRow({
              label: '自定义 UA 字符串',
              sub: '整段填写；留空表示不覆盖（用内核默认）',
              value: this.settings.customUserAgent,
              placeholder: 'Mozilla/5.0 (...)',
              onChange: (v: string) => { this.settings.customUserAgent = v; },
              onSubmit: () => {
                this.applySettings();
                promptAction.showToast({ message: 'UA 已应用，已重新加载网页', duration: 1400 });
              },
              keys: '浏览器标识 UA 自定义 字符串'
            })
          }
        }
      }
      .width('100%').margin({ bottom: 20 })
      .border({ width: 1, color: this.innerUi().BORDER, radius: 12 }).backgroundColor(this.innerUi().BG)
    }
    .width('100%')
  }

  @Builder
  settingsSearch() {
    Column() {
      Column() {
        this.settingCardTitle('地址栏与搜索引擎')
        this.settingToggle({
          label: '总是显示完整网址',
          sub: '关闭时地址栏省略协议与 www. 前缀，聚焦编辑时仍显示完整网址',
          checked: this.settings.alwaysShowFullUrls,
          onChange: (v: boolean) => {
            this.settings.alwaysShowFullUrls = v;
            this.applySettings();
          },
          keys: '总是显示完整网址 地址栏 完整网址 协议 www'
        })
        this.settingChoiceRow({
          label: '地址栏搜索引擎',
          sub: '地址栏输入关键词与搜索行使用的引擎（可点地址栏左侧切换）',
          options: this.searchEngineNames(),
          current: this.engineNameOf(this.omniEngineTemplate()),
          onPick: (v: string) => { this.setEngineFor('omnibox', v); },
          keys: '地址栏 引擎 必应 百度 谷歌 搜狗 360 DuckDuckGo'
        })
        this.settingChoiceRow({
          label: '起始页搜索引擎',
          sub: '新标签页搜索框使用的引擎（可点搜索框右侧切换）',
          options: this.searchEngineNames(),
          current: this.engineNameOf(this.homeEngineTemplate()),
          onPick: (v: string) => { this.setEngineFor('home', v); },
          keys: '起始页 新标签页 引擎 必应 百度 谷歌 搜狗 360 DuckDuckGo'
        })
        this.settingChoiceRow({
          label: '默认搜索引擎',
          sub: '右键选中文字搜索等其他入口使用的引擎',
          options: this.searchEngineNames(),
          current: this.currentEngineName(),
          onPick: (v: string) => {
            this.setSearchEngine(v);
          },
          keys: '默认引擎 必应 百度 谷歌 搜狗 360 DuckDuckGo'
        })
        this.settingNote('提示：地址栏左侧与起始页搜索框右侧的引擎胶囊可独立切换搜索引擎。',
          '搜索引擎 地址栏 起始页')
      }
      .width('100%').margin({ bottom: 20 })
      .border({ width: 1, color: this.innerUi().BORDER, radius: 12 }).backgroundColor(this.innerUi().BG)
    }
    .width('100%')
  }

  /** 站点设置下拉行参数 */
  @Builder
  siteSettingRow(p: SiteSettingRowParams) {
    Row() {
      Column({ space: 3 }) {
        Text(p.def.label).fontSize(13).fontColor(this.innerUi().TEXT)
        Text(p.def.sub).fontSize(10).fontColor(this.innerUi().TEXT_3)
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .layoutWeight(1).alignItems(HorizontalAlign.Start)
      Select(this.siteContentOptions(p.def.key, p.def.three, p.def.def))
        .value(this.siteContentLabel(
          this.siteContentState(p.origin, p.def.key, p.def.def), p.def.three, p.def.def))
        .selected(this.siteContentSelectedIndex(
          this.siteContentState(p.origin, p.def.key, p.def.def), p.def.three))
        .onSelect((index: number, _value: string) => {
          this.setSiteContentState(p.origin, p.def.key,
            this.stateFromSiteContentIndex(index, p.def.three));
        })
        .font({ size: 12 }).fontColor(this.innerUi().TEXT)
        .backgroundColor(this.innerUi().CHIP)
        .optionBgColor(this.innerUi().BG).optionFontColor(this.innerUi().TEXT)
        .menuBackgroundColor(this.innerUi().BG)
        .width(150).height(32)
    }
    .width('100%').padding({ left: 20, right: 16, top: 8, bottom: 8 })
    .border({ width: { bottom: 1 }, color: this.innerUi().DIVIDER })
  }

  /**
   * 站点设置：对齐 Chromium chrome://settings/content/siteDetails
   * 三档 允许 / 询问 / 屏蔽（ContentSetting ALLOW / ASK / BLOCK），默认值与官方注册表一致；
   * 自动下载项默认「询问」而非允许，避免站点静默连续下载多个文件。
   */
  @Builder
  settingsSites() {
    Column() {
      Column() {
        this.settingCardTitle('当前网站')
        Text(this.currentSiteOriginLabel())
          .fontSize(13).fontColor(this.innerUi().TEXT_2)
          .padding({ left: 20, right: 20, bottom: 10 })
          .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        ForEach(SITE_CONTENT_DEFS, (d: SiteContentDef) => {
          this.siteSettingRow({ def: d, origin: this.currentSiteUrl() })
        }, (d: SiteContentDef) => d.key)
      }
      .width('100%').margin({ bottom: 20 })
      .border({ width: 1, color: this.innerUi().BORDER, radius: 12 }).backgroundColor(this.innerUi().BG)

      Column() {
        this.settingCardTitle('已单独设置的网站')
        if (this.siteSettingOrigins().length === 0) {
          this.settingNote('暂无单独设置。修改上方下拉框后会为当前网站保存独立配置。',
            '站点设置 网站 暂无')
        } else {
          ForEach(this.siteSettingOrigins(), (o: string) => {
            Row({ space: 8 }) {
              Text(o).fontSize(12).fontColor(this.innerUi().TEXT).layoutWeight(1)
                .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
              Text('清除').fontSize(12).fontColor('#D32F2F')
                .onClick(() => {
                  const dead: string[] = [];
                  this.sitePermissions.forEach((_v: boolean, k: string) => {
                    if (k.startsWith(o + '|')) { dead.push(k); }
                  });
                  this.siteContentSettings.forEach((_v: string, k: string) => {
                    if (k.startsWith(o + '|')) { dead.push(k); }
                  });
                  for (const k of dead) {
                    this.sitePermissions.delete(k);
                    this.siteContentSettings.delete(k);
                  }
                  this.persistSitePermissions();
                })
            }
            .width('100%').padding({ left: 20, right: 20, top: 10, bottom: 10 })
          }, (o: string) => o)
        }
      }
      .width('100%').margin({ bottom: 20 })
      .border({ width: 1, color: this.innerUi().BORDER, radius: 12 }).backgroundColor(this.innerUi().BG)
    }
  }

  @Builder
  settingsPrivacy() {
    Column() {
      Column() {
        this.settingCardTitle('隐私')
        this.settingToggle({
          label: '拦截追踪器',
          sub: '按内置 uBlock 规则拦截广告与统计请求',
          checked: this.settings.blockTrackers,
          onChange: (v: boolean) => { this.settings.blockTrackers = v; this.applySettings(); },
          keys: '拦截追踪器 广告 隐私'
        })
        this.settingNote(uboStats(), '拦截追踪器 广告 uBlock 规则 隐私')
        this.settingToggle({
          label: '请勿追踪 (DNT)',
          sub: '尽力而为，依赖站点遵守',
          checked: this.settings.doNotTrack,
          onChange: (v: boolean) => { this.settings.doNotTrack = v; this.applySettings(); },
          keys: 'DNT 请勿追踪 隐私'
        })
        this.settingToggle({
          label: '危险下载提醒',
          sub: '下载可执行程序或安装包（.exe / .deb / .AppImage 等）前二次确认',
          checked: this.settings.safeBrowsingWarning,
          onChange: (v: boolean) => { this.settings.safeBrowsingWarning = v; this.applySettings(); },
          keys: '安全浏览 危险下载 提醒 安装包 exe deb'
        })
        this.settingToggle({
          label: '无痕模式',
          sub: '不记录历史，关闭后失效',
          checked: this.settings.incognito,
          onChange: (v: boolean) => { this.settings.incognito = v; this.applySettings(); },
          keys: '无痕模式 隐私 历史'
        })
      }
      .width('100%').margin({ bottom: 20 })
      .border({ width: 1, color: this.innerUi().BORDER, radius: 12 }).backgroundColor(this.innerUi().BG)

      Column() {
        this.settingCardTitle('站点权限')
        this.settingNote('位置、摄像头、麦克风、传感器等按「允许 / 询问 / 屏蔽」三档管理（对齐 Chrome）；自动下载默认询问，不默认放行。无痕窗口不保存记录。',
          '站点权限 传感器 摄像头 麦克风 只询问一次 三档 允许 询问 屏蔽 自动下载')
        this.settingActionRow({
          label: '已记住的站点权限',
          sub: `${this.sitePermissionCount} 条记录`,
          action: '清除',
          onClick: () => { this.clearSitePermissions(); },
          danger: true,
          keys: '站点权限 传感器 摄像头 麦克风 清除'
        })
      }
      .width('100%').margin({ bottom: 20 })
      .border({ width: 1, color: this.innerUi().BORDER, radius: 12 }).backgroundColor(this.innerUi().BG)

      Column() {
        this.settingCardTitle('广告拦截规则')
        if (this.settingMatch('广告拦截 规则 保存规则')) {
          TextArea({ text: this.customRulesText, placeholder: '每行一条：||ad.example.com^  或  关键字' })
                     .placeholderColor(this.innerUi().TEXT_3)
                     .fontColor(this.innerUi().TEXT)
            .width('calc(100% - 40px)').height(86).fontSize(12)
            .margin({ left: 20, right: 20, bottom: 8 })
            .backgroundColor(this.innerUi().SURFACE)
            .onChange((v: string) => { this.customRulesText = v; })
          Row() {
            Button('保存规则').height(32).fontSize(12).onClick(() => { this.saveCustomRules(); })
          }
          .width('100%').justifyContent(FlexAlign.End)
          .padding({ left: 20, right: 20, bottom: 16 })
        }
      }
      .width('100%').margin({ bottom: 20 })
      .border({ width: 1, color: this.innerUi().BORDER, radius: 12 }).backgroundColor(this.innerUi().BG)

      Column() {
        this.settingCardTitle('密码管理器')
        // v2.57：条数必须在这里直接绑定 @State，不能当普通 string 传给 @Builder（按值传递不刷新）。
        if (this.settingMatch('密码管理器 导入 保存')) {
          Row() {
            Column({ space: 3 }) {
              Text('已保存密码').fontSize(16).fontColor(this.innerUi().TEXT)
              Text(`${this.credentials.length} 条`).fontSize(14).fontColor(this.innerUi().TEXT_2)
            }
            .layoutWeight(1).alignItems(HorizontalAlign.Start)
            Text('管理 / 导入 ›').fontSize(14)
              .fontColor(this.innerUi().ACCENT).backgroundColor(this.innerUi().ACCENT_SOFT)
              .padding({ left: 16, right: 16, top: 8, bottom: 8 })
              .borderRadius(16)
              .onClick(() => { this.openPasswords(); })
          }
          .width('100%').padding({ left: 24, right: 24, top: 14, bottom: 14 })
          .border({ width: { bottom: 1 }, color: this.innerUi().DIVIDER })
        }
        this.settingActionRow({
          label: '系统密码自动填充',
          sub: '调用 KaihongOS 系统凭据服务',
          action: '填充 ›',
          onClick: () => { this.requestSystemAutoFill(); },
          danger: false,
          keys: '系统 自动填充 凭据'
        })
      }
      .width('100%').margin({ bottom: 20 })
      .border({ width: 1, color: this.innerUi().BORDER, radius: 12 }).backgroundColor(this.innerUi().BG)
    }
    .width('100%')
  }

  /** 外观 → 自定义工具栏：对齐 Chromium customize_chrome/customize_toolbar/toolbar.html.ts */
  @Builder
  settingsCustomToolbar() {
    Column() {
      this.settingCardTitle('自定义工具栏')
      Row() {
        Column({ space: 3 }) {
          Text('自定义工具栏').fontSize(16).fontColor(this.innerUi().TEXT)
          if (this.settingSearch.trim().length === 0) {
            Text('选择要显示在工具栏中的按钮及其顺序').fontSize(14).fontColor(this.innerUi().TEXT_2)
          }
        }
        .layoutWeight(1).alignItems(HorizontalAlign.Start)
        Text(this.customToolbarOpen ? '收起' : '自定义 ›').fontSize(14)
          .fontColor(this.settingsFoldHover === 'toolbar' ? '#FFFFFF' : this.innerUi().ACCENT)
          .backgroundColor(this.settingsFoldHover === 'toolbar' ? '#2964D6' : this.innerUi().ACCENT_SOFT)
          .padding({ left: 14, right: 14, top: 8, bottom: 8 })
          .borderRadius(16)
          .onHover((v: boolean) => { this.settingsFoldHover = v ? 'toolbar' : ''; })
          .onClick(() => { this.settingsFoldHover = ''; this.customToolbarOpen = !this.customToolbarOpen; })
      }
      .width('100%').padding({ left: 24, right: 24, top: 14, bottom: 14 })
      .border({ width: { bottom: 1 }, color: this.innerUi().DIVIDER })

      if (this.customToolbarOpen) {
        // 迷你工具栏预览（对应 Chromium #miniToolbarBackground）
        Column({ space: 10 }) {
          Row({ space: 10 }) {
            Text(Ico.back).fontFamily(Ico.FONT).fontSize(14).fontColor(this.innerUi().TEXT_2)
            ForEach(this.toolbarNavIds().concat(this.toolbarActionIds()).slice(0, 10), (id: string) => {
              Text(this.tbIcon(id)).fontFamily(Ico.FONT).fontSize(14).fontColor(this.innerUi().CHIP_TEXT)
            }, (id: string) => id)
            Blank()
            Row().width(60).height(14).borderRadius(7).backgroundColor(this.innerUi().CHIP)
            Text(Ico.menu).fontFamily(Ico.FONT).fontSize(14).fontColor(this.innerUi().CHIP_TEXT)
          }
          .width('100%').padding({ left: 14, right: 14, top: 12, bottom: 12 })
          .backgroundColor(this.innerUi().ACCENT_SOFT).borderRadius(10)
          Text('选择要显示在工具栏中的按钮').fontSize(14).fontColor(this.innerUi().TEXT_2)
          Row() {
            Blank()
            Button('重置为默认设置').height(32).fontSize(13)
              .backgroundColor('#2964D6').borderRadius(16)
              .onClick(() => { this.tbReset(); })
          }
          .width('100%')
        }
        .width('100%').padding({ left: 24, right: 24, top: 10, bottom: 10 })

        ForEach(TOOLBAR_BUTTON_GROUPS, (group: string) => {
          Column() {
            Text(group).fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.innerUi().CHIP_TEXT)
              .width('100%').padding({ left: 24, right: 24, top: 12, bottom: 6 })
            ForEach(TOOLBAR_BUTTON_DEFS.filter((d: ToolbarButtonDef) => d.group === group),
              (def: ToolbarButtonDef) => {
                Row({ space: 10 }) {
                  Text(def.icon).fontFamily(Ico.FONT).fontSize(16)
                    .fontColor(this.tbHas(def.id) ? this.innerUi().ACCENT : '#9AA0A6').width(20)
                  Text(def.label).fontSize(15).fontColor(this.innerUi().TEXT).layoutWeight(1)
                  if (this.tbHas(def.id)) {
                    Text('↑').fontSize(12).fontWeight(FontWeight.Medium)
                      .fontColor(this.tbMoveHover === def.id + '|u' ? '#FFFFFF'
                        : (this.settings.toolbarButtons.indexOf(def.id) > 0 ? '#2964D6' : '#BDC1C6'))
                      .width(26).height(24).textAlign(TextAlign.Center).borderRadius(12)
                      .backgroundColor(this.tbMoveHover === def.id + '|u' ? '#2964D6' : this.innerUi().ACCENT_SOFT)
                      .onHover((v: boolean) => {
                        this.tbMoveHover = v && this.settings.toolbarButtons.indexOf(def.id) > 0
                          ? def.id + '|u' : '';
                      })
                      .onClick(() => { this.tbMoveHover = ''; this.tbMove(def.id, -1); })
                    Text('↓').fontSize(12).fontWeight(FontWeight.Medium)
                      .fontColor(this.tbMoveHover === def.id + '|d' ? '#FFFFFF'
                        : (this.settings.toolbarButtons.indexOf(def.id) <
                          this.settings.toolbarButtons.length - 1 ? '#2964D6' : '#BDC1C6'))
                      .width(26).height(24).textAlign(TextAlign.Center).borderRadius(12)
                      .backgroundColor(this.tbMoveHover === def.id + '|d' ? '#2964D6' : this.innerUi().ACCENT_SOFT)
                      .onHover((v: boolean) => {
                        this.tbMoveHover = v && this.settings.toolbarButtons.indexOf(def.id) <
                          this.settings.toolbarButtons.length - 1 ? def.id + '|d' : '';
                      })
                      .onClick(() => { this.tbMoveHover = ''; this.tbMove(def.id, 1); })
                  }
                  Toggle({ type: ToggleType.Switch, isOn: this.tbHas(def.id) })
                    .onChange((v: boolean) => { this.tbToggle(def.id, v); })
                }
                .width('100%').padding({ left: 24, right: 24, top: 10, bottom: 10 })
                .border({ width: { bottom: 1 }, color: this.innerUi().DIVIDER })
              }, (def: ToolbarButtonDef) => def.id)
          }
          .width('100%')
        }, (group: string) => group)

        Text('启用的按钮按选择顺序排列，可用 ↑↓ 调整顺序；点击「重置为默认设置」恢复 Chrome 默认工具栏。')
          .fontSize(12).fontColor(this.innerUi().TEXT_3).lineHeight(20)
          .width('100%').padding({ left: 24, right: 24, top: 12, bottom: 16 })
      }
    }
  }

  private applyThemeColor(raw: string): void {
    const v: string = raw.trim();
    if (!/^#[0-9a-fA-F]{6}$/.test(v)) {
      promptAction.showToast({ message: '请输入 #RRGGBB 格式颜色', duration: 1500 });
      return;
    }
    this.settings.themeColor = v.toUpperCase();
    this.themeHexInput = this.settings.themeColor;
    this.applySettings();
    promptAction.showToast({ message: '主题色已应用', duration: 1200 });
  }

  @Builder
  settingsThemeColors() {
    if (this.settingMatch('主题 标题栏 标签栏 颜色 配色 主题色 theme color')) {
      Column({ space: 12 }) {
        this.settingCardTitle('主题与标题栏')
        Text('当前标签与工具栏连成一体，其余标签与标题栏使用主题色区分。')
          .fontSize(14).fontColor(this.innerUi().TEXT_2).width('100%')
          .padding({ left: 24, right: 24 })
        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
          ForEach(THEME_PRESETS, (p: ThemePreset) => {
            Column({ space: 5 }) {
              Row() {
                if (this.settings.themeColor.toLowerCase() === p.color.toLowerCase()) {
                  Text('✓').fontSize(16)
                    .fontColor(this.uiTheme().dark ? '#FFFFFF' : this.innerUi().TEXT)
                }
              }
              .width(56).height(34).borderRadius(8)
              .justifyContent(FlexAlign.Center)
              .backgroundColor(p.color)
              .border({
                width: this.settings.themeColor.toLowerCase() === p.color.toLowerCase() ? 2 : 1,
                color: this.settings.themeColor.toLowerCase() === p.color.toLowerCase()
                  ? this.innerUi().ACCENT : this.innerUi().BORDER
              })
              .onClick(() => { this.applyThemeColor(p.color); })
              Text(p.name).fontSize(12).fontColor(this.innerUi().TEXT_2)
            }
            .margin({ right: 12, bottom: 4 })
          }, (p: ThemePreset) => p.name)
        }
        .width('100%').padding({ left: 24, right: 24 })
        // 直接读 @State themeHexInput 而非经 @Builder 传值，切换预设后输入框才会同步刷新。
        Row() {
          Column({ space: 3 }) {
            Text('自定义主题色').fontSize(16).fontColor(this.innerUi().TEXT)
            Text('输入 #RRGGBB 后回车应用，如 #C2E7FF').fontSize(14).fontColor(this.innerUi().TEXT_2)
          }
          .layoutWeight(1).alignItems(HorizontalAlign.Start)
          TextInput({ text: this.themeHexInput, placeholder: '#C2E7FF' })
                 .placeholderColor(this.innerUi().TEXT_3)
                 .fontColor(this.innerUi().TEXT)
            .width(300).height(38).fontSize(15)
            .backgroundColor(this.innerUi().BG)
            .border({ width: 1, color: this.innerUi().BORDER, radius: 8 })
            .onChange((v: string) => { this.themeHexInput = v.trim(); })
            .onSubmit(() => { this.applyThemeColor(this.themeHexInput); })
        }
        .width('100%').padding({ left: 24, right: 24, top: 14, bottom: 14 })
      }
      .width('100%').padding({ bottom: 12 })
      .border({ width: { bottom: 1 }, color: this.innerUi().DIVIDER })
    }
  }

  @Builder
  settingsAppearance() {
    Column() {
      Column() {
        // Chromium ColorSchemeMode：浅色 / 深色 / 设备（kLight / kDark / kSystem）
        this.settingChoiceRow({
          label: '外观模式',
          sub: '浅色、深色或跟随设备系统设置',
          options: ['浅色', '深色', '设备'],
          current: this.settings.colorSchemeMode === 'dark' ? '深色'
            : (this.settings.colorSchemeMode === 'system' ? '设备' : '浅色'),
          onPick: (v: string) => {
            this.settings.colorSchemeMode = v === '深色' ? 'dark'
              : (v === '设备' ? 'system' : 'light');
            this.applySettings();
          },
          keys: '外观 浅色 深色 设备 模式 主题 暗色'
        })
        this.settingsThemeColors()
        this.settingsCustomToolbar()
      }
      .width('100%').margin({ bottom: 20 })
      .border({ width: 1, color: this.innerUi().BORDER, radius: 12 }).backgroundColor(this.innerUi().BG)

      Column() {
        this.settingCardTitle('网页内容')
        this.settingToggle({
          label: 'JavaScript',
          sub: '关闭可提升隐私但部分网页失效',
          checked: this.settings.javascriptEnabled,
          onChange: (v: boolean) => { this.settings.javascriptEnabled = v; this.applySettings(); },
          keys: 'JavaScript 网页 隐私'
        })
        this.settingToggle({
          label: '加载图片',
          sub: '关闭可省流量并提升隐私',
          checked: this.settings.imageAccess,
          onChange: (v: boolean) => { this.settings.imageAccess = v; this.applySettings(); },
          keys: '图片 加载 流量'
        })
        this.settingToggle({
          label: '强制暗色',
          sub: '让网页以深色显示',
          checked: this.settings.darkMode,
          onChange: (v: boolean) => { this.settings.darkMode = v; this.applySettings(); },
          keys: '暗色 深色 外观'
        })
        this.settingSliderRow({
          label: '网页文字大小',
          sub: '仅调整文字字号；整页缩放用工具栏 +/- 或 Ctrl+滚轮',
          value: this.settings.textZoom,
          onChange: (v: number, mode: SliderChangeMode) => {
            this.settings.textZoom = Math.round(v);
            if (mode === SliderChangeMode.End) { this.applySettings(); }
          },
          keys: '文字大小 缩放 字体'
        })
      }
      .width('100%').margin({ bottom: 20 })
      .border({ width: 1, color: this.innerUi().BORDER, radius: 12 }).backgroundColor(this.innerUi().BG)
    }
    .width('100%')
  }

  @Builder
  settingsTabs() {
    Column() {
      Column() {
        this.settingCardTitle('标签与书签')
        this.settingChoiceRow({
          label: '收藏夹栏',
          sub: '控制书签栏的显示时机',
          options: ['总是显示', '仅新标签页', '从不'],
          current: this.bookmarkBarLabel(),
          onPick: (v: string) => {
            if (v === '总是显示') { this.settings.bookmarkBarMode = 'always'; }
            else if (v === '从不') { this.settings.bookmarkBarMode = 'never'; }
            else { this.settings.bookmarkBarMode = 'newtab'; }
            this.applySettings();
          },
          keys: '收藏夹栏 书签栏 总是显示 仅新标签页 从不'
        })
        this.settingActionRow({
          label: '书签管理器',
          sub: '新建文件夹、移入移出、重命名、导入导出',
          action: '打开 ›',
          onClick: () => { this.openFeatureTab('bookmarks'); },
          danger: false,
          keys: '书签 管理器 文件夹 导入'
        })
      }
      .width('100%').margin({ bottom: 20 })
      .border({ width: 1, color: this.innerUi().BORDER, radius: 12 }).backgroundColor(this.innerUi().BG)

      Column() {
        this.settingCardTitle('标签布局')
        this.settingToggle({
          label: '垂直标签页',
          sub: '标签竖排在左侧，仿 Edge 垂直标签',
          checked: this.settings.verticalTabs,
          onChange: (v: boolean) => { this.settings.verticalTabs = v; this.applySettings(); },
          keys: '垂直标签页 布局 左侧'
        })
        if (this.settings.verticalTabs) {
          this.settingToggle({
            label: '折叠标签标题',
            sub: '仅显示网站图标，节省横向空间',
            checked: this.settings.foldedVerticalTabs,
            onChange: (v: boolean) => { this.settings.foldedVerticalTabs = v; this.applySettings(); },
            keys: '折叠 图标 标题'
          })
        }
      }
      .width('100%').margin({ bottom: 20 })
      .border({ width: 1, color: this.innerUi().BORDER, radius: 12 }).backgroundColor(this.innerUi().BG)

      Column() {
        this.settingCardTitle('标签搜索')
        this.settingToggle({
          label: '显示「标签搜索」按钮',
          sub: '在标签栏左侧提供搜索入口，按标题或网址查找已打开标签',
          checked: this.settings.tabSearchButton,
          onChange: (v: boolean) => { this.settings.tabSearchButton = v; this.applySettings(); },
          keys: '标签搜索 按钮 查找 标签栏'
        })
        if (this.settings.tabSearchButton) {
          this.settingChoiceRow({
            label: '标签搜索列表排序',
            sub: '搜索结果按何种顺序排列',
            options: ['按最近使用', '按名称', '按网址'],
            current: this.tabSearchSortLabel(),
            onPick: (v: string) => {
              if (v === '按名称') { this.settings.tabSearchSort = 'alpha'; }
              else if (v === '按网址') { this.settings.tabSearchSort = 'url'; }
              else { this.settings.tabSearchSort = 'recent'; }
              this.applySettings();
            },
            keys: '标签搜索 排序 最近使用 名称 网址'
          })
          this.settingActionRow({
            label: '打开标签搜索',
            sub: `当前 ${this.tabs.length} 个标签`,
            action: '搜索 ›',
            onClick: () => { this.tabSearchOpen = true; },
            danger: false,
            keys: '标签搜索 打开 查找'
          })
        }
      }
      .width('100%').margin({ bottom: 20 })
      .border({ width: 1, color: this.innerUi().BORDER, radius: 12 }).backgroundColor(this.innerUi().BG)

      Column() {
        this.settingCardTitle('标签行为')
        this.settingChoiceRow({
          label: '关闭标签后激活',
          sub: '优先选中哪个标签',
          options: ['相邻标签', '最近使用'],
          current: this.settings.tabCloseActivation === 'recent' ? '最近使用' : '相邻标签',
          onPick: (v: string) => {
            this.settings.tabCloseActivation = v === '最近使用' ? 'recent' : 'adjacent';
            this.applySettings();
          },
          keys: '关闭标签 激活 相邻 最近使用'
        })
        this.settingChoiceRow({
          label: '关闭最后一个标签时',
          sub: '关闭当前窗口最后一个标签后的行为',
          options: ['先打开新标签页', '保留空白页'],
          current: this.settings.lastTabBehavior === 'keep' ? '保留空白页' : '先打开新标签页',
          onPick: (v: string) => {
            this.settings.lastTabBehavior = v === '保留空白页' ? 'keep' : 'newtab';
            this.applySettings();
          },
          keys: '关闭最后一个标签 新标签页 空白页'
        })
        this.settingToggle({
          label: '双击标签关闭',
          sub: '双击标签标题栏即关闭该标签',
          checked: this.settings.doubleClickCloseTab,
          onChange: (v: boolean) => { this.settings.doubleClickCloseTab = v; this.applySettings(); },
          keys: '双击 关闭标签'
        })
        this.settingToggle({
          label: '右键标签关闭',
          sub: '右键点击标签直接关闭（替代标签菜单）',
          checked: this.settings.rightClickCloseTab,
          onChange: (v: boolean) => { this.settings.rightClickCloseTab = v; this.applySettings(); },
          keys: '右键 关闭标签'
        })
        this.settingToggle({
          label: '中键关闭标签',
          sub: '鼠标中键点击标签即关闭该标签',
          checked: this.settings.middleClickCloseTab,
          onChange: (v: boolean) => { this.settings.middleClickCloseTab = v; this.applySettings(); },
          keys: '中键 关闭标签'
        })
        this.settingToggle({
          label: '滚轮切换标签',
          sub: '在标签栏上滚动鼠标滚轮切换相邻标签',
          checked: this.settings.wheelSwitchTab,
          onChange: (v: boolean) => { this.settings.wheelSwitchTab = v; this.applySettings(); },
          keys: '滚轮 切换标签'
        })
        this.settingToggle({
          label: '悬停激活标签页',
          sub: '鼠标悬停在标签上时立即切换到该标签',
          checked: this.settings.hoverSelectTab,
          onChange: (v: boolean) => { this.settings.hoverSelectTab = v; this.applySettings(); },
          keys: '悬停 激活 标签'
        })
        this.settingToggle({
          label: '标签悬停预览卡片',
          sub: '悬停标签时显示网页标题与网址预览',
          checked: this.settings.tabHoverCard,
          onChange: (v: boolean) => { this.settings.tabHoverCard = v; this.applySettings(); },
          keys: '悬停 预览 卡片 标签'
        })
      }
      .width('100%').margin({ bottom: 20 })
      .border({ width: 1, color: this.innerUi().BORDER, radius: 12 }).backgroundColor(this.innerUi().BG)

      Column() {
        this.settingCardTitle('性能与行为')
        this.settingToggle({
          label: 'GitHub 加速',
          sub: '本地代理仅加速 GitHub 域名（仓库/raw/Release），其他网站不受影响',
          checked: this.settings.githubAccelerate,
          onChange: (v: boolean) => { this.setGitHubAccel(v); },
          keys: 'GitHub 加速 github 代理 仓库 下载 加速'
        })
        if (this.settings.githubAccelerate) {
          Row() {
            Text('状态：' + this.ghAccelStatus)
              .fontSize(12).fontColor(this.innerUi().TEXT_2)
          }
          .width('100%').padding({ left: 24, right: 24, top: 4, bottom: 10 })
        }
        this.settingToggle({
          label: '省内存模式',
          sub: '自动冻结长时间不活动的网页，切回时重新加载',
          checked: this.settings.memorySaver,
          onChange: (v: boolean) => { this.setMemorySaver(v); },
          keys: '省内存 冻结 性能 内存'
        })
        if (this.settings.memorySaver) {
          this.settingChoiceRow({
            label: '冻结时机',
            sub: '非活动网页多久后冻结',
            options: ['5 分钟', '15 分钟', '30 分钟'],
            current: this.memorySaverLabel(),
            onPick: (v: string) => {
              if (v === '5 分钟') { this.settings.memorySaverMinutes = 5; }
              else if (v === '30 分钟') { this.settings.memorySaverMinutes = 30; }
              else { this.settings.memorySaverMinutes = 15; }
              this.applySettings();
            },
            keys: '冻结 5 15 30 分钟 时机'
          })
        }
      }
      .width('100%').margin({ bottom: 20 })
      .border({ width: 1, color: this.innerUi().BORDER, radius: 12 }).backgroundColor(this.innerUi().BG)

      Column() {
        this.settingCardTitle('脚本')
        this.settingActionRow({
          label: '脚本管理器',
          sub: `已启用 ${this.scripts.filter((s: UserScript) => s.enabled).length} / ${this.scripts.length} 条`,
          action: '管理 ›',
          onClick: () => { this.openScripts(); },
          danger: false,
          keys: '脚本管理器 启用 CRX'
        })
        this.settingNote('脚本在网页加载完成后注入，支持域名匹配与内置 chrome.* 兼容层。',
          '脚本 注入 chrome 兼容层')
      }
      .width('100%').margin({ bottom: 20 })
      .border({ width: 1, color: this.innerUi().BORDER, radius: 12 }).backgroundColor(this.innerUi().BG)
    }
    .width('100%')
  }

  private tabSearchSortLabel(): string {
    if (this.settings.tabSearchSort === 'alpha') { return '按名称'; }
    if (this.settings.tabSearchSort === 'url') { return '按网址'; }
    return '按最近使用';
  }

  /** 书签与打开行为：对齐 Chromium/Turbo 的「打开行为」分组 */
  @Builder
  settingsOpening() {
    Column() {
      Column() {
        this.settingCardTitle('打开行为')
        this.settingChoiceRow({
          label: '新建标签的位置',
          sub: '含 Ctrl+T、链接、地址栏、书签、标签菜单等',
          options: ['当前标签后', '标签栏末尾'],
          current: this.settings.newTabAfterCurrent ? '当前标签后' : '标签栏末尾',
          onPick: (v: string) => {
            this.settings.newTabAfterCurrent = v === '当前标签后';
            this.applySettings();
          },
          keys: '新建标签位置 当前标签后 末尾'
        })
        this.settingChoiceRow({
          label: '输入网址打开方式',
          sub: '地址栏输入网址或搜索词后',
          options: ['当前标签', '新标签'],
          current: this.settings.omniboxOpenMode === 'newtab' ? '新标签' : '当前标签',
          onPick: (v: string) => {
            this.settings.omniboxOpenMode = v === '新标签' ? 'newtab' : 'current';
            this.applySettings();
          },
          keys: '输入网址 打开方式 当前标签 新标签'
        })
        this.settingChoiceRow({
          label: '书签打开方式',
          sub: '点击书签栏或书签菜单中的书签',
          options: ['当前标签', '新标签'],
          current: this.settings.bookmarkOpenMode === 'newtab' ? '新标签' : '当前标签',
          onPick: (v: string) => {
            this.settings.bookmarkOpenMode = v === '新标签' ? 'newtab' : 'current';
            this.applySettings();
          },
          keys: '书签打开方式 当前标签 新标签'
        })
        this.settingToggle({
          label: '打开大量书签提示',
          sub: '一次打开过多书签时先询问，避免卡顿',
          checked: this.settings.largeBookmarkWarn,
          onChange: (v: boolean) => { this.settings.largeBookmarkWarn = v; this.applySettings(); },
          keys: '打开大量书签提示 阈值'
        })
        if (this.settings.largeBookmarkWarn) {
          this.settingChoiceRow({
            label: '提示阈值',
            sub: '一次打开超过该数量的书签时提示',
            options: ['3 个', '5 个', '10 个', '20 个'],
            current: this.settings.largeBookmarkThreshold.toString() + ' 个',
            onPick: (v: string) => {
              this.settings.largeBookmarkThreshold = parseInt(v, 10);
              this.applySettings();
            },
            keys: '打开大量书签提示 阈值'
          })
        }
        this.settingChoiceRow({
          label: '主页链接打开方式',
          sub: '点击 ⌂ 主页按钮或主页链接',
          options: ['当前标签', '新标签'],
          current: this.settings.homeOpenMode === 'newtab' ? '新标签' : '当前标签',
          onPick: (v: string) => {
            this.settings.homeOpenMode = v === '新标签' ? 'newtab' : 'current';
            this.applySettings();
          },
          keys: '主页 打开方式 当前标签 新标签'
        })
        this.settingChoiceRow({
          label: '网页链接打开方式',
          sub: '点击网页中的 target=_blank 链接与站内表单搜索',
          options: ['新标签', '当前标签'],
          current: this.settings.openLinksInNewTab ? '新标签' : '当前标签',
          onPick: (v: string) => {
            this.settings.openLinksInNewTab = v === '新标签';
            this.applySettings();
          },
          keys: '网页链接 打开方式 新标签 当前标签'
        })
        this.settingChoiceRow({
          label: '弹出窗口打开方式',
          sub: '网页调用 window.open 打开新窗口',
          options: ['新标签', '当前标签'],
          current: this.settings.popupOpenMode === 'current' ? '当前标签' : '新标签',
          onPick: (v: string) => {
            this.settings.popupOpenMode = v === '当前标签' ? 'current' : 'newtab';
            this.applySettings();
          },
          keys: '弹出窗口 window.open 新标签 当前标签'
        })
      }
      .width('100%').margin({ bottom: 20 })
      .border({ width: 1, color: this.innerUi().BORDER, radius: 12 }).backgroundColor(this.innerUi().BG)
    }
    .width('100%')
  }

  @Builder
  settingsTranslation() {
    Column() {
      Column() {
        this.settingCardTitle('翻译服务')
        Row() {
          Column({ space: 3 }) {
            Text('默认翻译服务').fontSize(16).fontColor(this.innerUi().TEXT)
            Text('翻译整页 / 划词时使用；右上角「文/A」按钮即时生效')
              .fontSize(11).fontColor(this.innerUi().TEXT_3)
          }
          .layoutWeight(1).alignItems(HorizontalAlign.Start)
          Select([{ value: TRANSLATION_PROVIDERS[0] }, { value: TRANSLATION_PROVIDERS[1] },
            { value: TRANSLATION_PROVIDERS[2] }, { value: TRANSLATION_PROVIDERS[3] }])
            .value(TRANSLATION_PROVIDERS[this.translateProviderIndex])
            .selected(this.translateProviderIndex)
            .width(212).height(36)
            .onSelect((index: number) => { this.translateProviderIndex = index; })
        }
        .width('100%').padding({ left: 24, right: 24, top: 12, bottom: 14 })
        if (this.translateProviderIndex === 1) {
          Column() {
            Text('智谱 API Key（open.bigmodel.cn 免费申请，glm-4-flash 免费；仅本次会话有效）')
              .fontSize(10).fontColor(this.innerUi().TEXT_3).width('100%')
            TextInput({ text: this.glmApiKey, placeholder: '粘贴你的智谱 API Key' })
                     .placeholderColor(this.innerUi().TEXT_3)
                     .fontColor(this.innerUi().TEXT)
              .fontSize(12).height(32).width('100%')
              .backgroundColor(this.innerUi().SURFACE).border({ width: 1, color: this.innerUi().BORDER, radius: 8 })
              .onChange((v: string) => { this.glmApiKey = v.trim(); })
          }
          .width('100%').padding({ left: 24, right: 24, bottom: 12 })
        }
        if (this.translateProviderIndex === 3) {
          Text(this.mtPackInstalled ? '本地引擎已就绪 · 英译中 · 无需联网' :
            '当前未安装离线语言包，请到下方「离线翻译语言包」下载。')
            .fontSize(11).fontColor(this.mtPackInstalled ? '#1a7f37' : '#C0392B')
            .width('100%').padding({ left: 24, right: 24, bottom: 12 })
        }
      }
      .width('100%').margin({ bottom: 20 })
      .border({ width: 1, color: this.innerUi().BORDER, radius: 12 }).backgroundColor(this.innerUi().BG)

      Column() {
        this.settingCardTitle('离线翻译语言包')
        this.settingNote('首次下载约 48 MB 到应用沙箱后永久保留，之后翻译网页无需联网、无需 API Key。模型取自 Mozilla Bergamot，按 SHA256 逐片校验。',
          '离线翻译 语言包 英译中 Bergamot')
        Row() {
          Text('英译中（en → zh）').fontSize(15).fontColor(this.innerUi().TEXT).layoutWeight(1)
          Text(this.mtPackInstalled ? '已安装' : '未安装')
            .fontSize(13).fontColor(this.mtPackInstalled ? '#1a7f37' : '#9AA0A6')
        }
        .width('100%').padding({ left: 24, right: 24, top: 14, bottom: 4 })
        if (this.mtPackProgress.length > 0) {
          Text(this.mtPackProgress).fontSize(12).fontColor(this.innerUi().TEXT_2)
            .width('100%').padding({ left: 24, right: 24, top: 4 })
        }
        Row({ space: 12 }) {
          Button(this.mtPackDownloading ? '下载中…' : (this.mtPackInstalled ? '重新下载' : '下载语言包'))
            .fontSize(13).height(34).padding({ left: 16, right: 16 })
            .backgroundColor('#2964D6').fontColor('#FFFFFF')
            .enabled(!this.mtPackDownloading)
            .onClick(() => { this.downloadMtPack(); })
          if (this.mtPackInstalled && !this.mtPackDownloading) {
            Button('删除').fontSize(13).height(34).padding({ left: 16, right: 16 })
              .backgroundColor(this.innerUi().SURFACE_2).fontColor(this.innerUi().TEXT)
              .onClick(() => { this.removeMtPack(); })
          }
        }
        .width('100%').padding({ left: 24, right: 24, top: 12, bottom: 12 })
        Divider().color(this.innerUi().DIVIDER).margin({ left: 24, right: 24, top: 2, bottom: 2 })
        this.settingToggle({
          label: '检测到英文网页时提示翻译',
          sub: '同一站点本次会话只提示一次，可随时关闭',
          checked: this.settings.autoTranslatePrompt,
          onChange: (v: boolean) => {
            this.settings.autoTranslatePrompt = v;
            this.applySettings();
          },
          keys: '自动翻译 提示 英文网页 语言包'
        })
      }
      .width('100%').margin({ bottom: 20 })
      .border({ width: 1, color: this.innerUi().BORDER, radius: 12 }).backgroundColor(this.innerUi().BG)

      Column() {
        this.settingCardTitle('下载内容')
        this.settingActionRow({
          label: '下载管理',
          sub: `${this.downloads.length} 条记录`,
          action: '查看 ›',
          onClick: () => { this.openDownloads(); },
          danger: false,
          keys: '下载管理 记录'
        })
        this.settingButtonsRow({
          label: '默认下载路径',
          sub: this.downloadDirLabel(),
          buttons: ['更改路径', '恢复默认'],
          onPick: (i: number) => {
            if (i === 0) { this.chooseDefaultDownloadDir(); }
            else { this.resetDefaultDownloadDir(); }
          },
          keys: '默认下载路径 下载目录 保存位置 更改路径'
        })
        this.settingNote('下载文件先保存在应用沙箱，再通过系统文件选择器存入默认下载目录，并使用服务器真实文件名。',
          '下载 导出 保存位置 文件名')
      }
      .width('100%').margin({ bottom: 20 })
      .border({ width: 1, color: this.innerUi().BORDER, radius: 12 }).backgroundColor(this.innerUi().BG)
    }
    .width('100%')
  }

  @Builder
  settingsData() {
    Column() {
      Column() {
        this.settingCardTitle('导入')
        this.settingActionRow({
          label: '从 HTML 导入书签',
          sub: '支持 Chrome / Edge / Firefox 导出的书签文件',
          action: '选择文件 ›',
          onClick: () => { this.importBookmarksFromFile(); },
          danger: false,
          keys: '导入 HTML 书签'
        })
        this.settingActionRow({
          label: '从 CSV 导入密码',
          sub: '自动识别浏览器导出的密码文件',
          action: '选择文件 ›',
          onClick: () => { this.importPasswordsFromFile(); },
          danger: false,
          keys: '导入 CSV 密码'
        })
      }
      .width('100%').margin({ bottom: 20 })
      .border({ width: 1, color: this.innerUi().BORDER, radius: 12 }).backgroundColor(this.innerUi().BG)

      Column() {
        this.settingCardTitle('导出')
        this.settingActionRow({
          label: '导出书签',
          sub: '标准 Netscape HTML，保留文件夹层级，可导回 Chrome / Edge',
          action: '导出文件 ›',
          onClick: () => { this.exportBookmarksHtml(); },
          danger: false,
          keys: '导出 书签 HTML 文件夹 层级'
        })
        this.settingActionRow({
          label: '导出密码',
          sub: 'CSV（name,url,username,password），与本应用导入格式一致',
          action: '导出文件 ›',
          onClick: () => { this.exportPasswordsCsv(); },
          danger: false,
          keys: '导出 密码 CSV'
        })
      }
      .width('100%').margin({ bottom: 20 })
      .border({ width: 1, color: this.innerUi().BORDER, radius: 12 }).backgroundColor(this.innerUi().BG)

      Column() {
        this.settingCardTitle('清理')
        this.settingActionRow({
          label: '清除 Cookie',
          sub: '同时清理站点缓存',
          action: '清除',
          onClick: () => { this.clearCookiesAndCache(); },
          danger: true,
          keys: '清除 Cookie 缓存'
        })
        this.settingActionRow({
          label: '清除历史记录',
          sub: `${this.historyList.length} 条`,
          action: '清除',
          onClick: () => { this.clearHistory(); },
          danger: true,
          keys: '清除 历史记录'
        })
      }
      .width('100%').margin({ bottom: 20 })
      .border({ width: 1, color: this.innerUi().BORDER, radius: 12 }).backgroundColor(this.innerUi().BG)

      Column() {
        this.settingCardTitle('脚本管理')
        Row() {
          Column({ space: 3 }) {
            Text('脚本管理').fontSize(16).fontColor(this.innerUi().TEXT)
            if (this.settingSearch.trim().length === 0) {
              Text(`已启用 ${this.scripts.filter((s: UserScript) => s.enabled).length} / ${this.scripts.length} 条 · 用户脚本与网页注入`)
                .fontSize(14).fontColor(this.innerUi().TEXT_2)
            }
          }
          .layoutWeight(1).alignItems(HorizontalAlign.Start)
          Text(this.scriptManagerOpen ? '收起' : '管理 ›').fontSize(14)
            .fontColor(this.settingsFoldHover === 'scripts' ? '#FFFFFF' : this.innerUi().ACCENT)
            .backgroundColor(this.settingsFoldHover === 'scripts' ? '#2964D6' : this.innerUi().ACCENT_SOFT)
            .padding({ left: 14, right: 14, top: 8, bottom: 8 })
            .borderRadius(16)
            .onHover((v: boolean) => { this.settingsFoldHover = v ? 'scripts' : ''; })
            .onClick(() => {
              this.settingsFoldHover = '';
              if (this.scriptManagerOpen) { this.editingScript = false; this.scriptAddHover = ''; }
              this.scriptManagerOpen = !this.scriptManagerOpen;
            })
        }
        .width('100%').padding({ left: 24, right: 24, top: 14, bottom: 14 })
        .border({ width: { bottom: 1 }, color: this.innerUi().DIVIDER })

        if (this.scriptManagerOpen) {
          this.scriptManagerBody()
        }
      }
      .width('100%').margin({ bottom: 20 })
      .border({ width: 1, color: this.innerUi().BORDER, radius: 12 }).backgroundColor(this.innerUi().BG)
    }
    .width('100%')
  }

  @Builder
  settingsAbout() {
    Column() {
      Column() {
        this.settingCardTitle('关于浏览器')
        this.settingNote('追光浏览器 ' + this.appVersion + ' · 内核由 KaihongOS 的 ArkWeb 提供。',
          '关于 版本 内核 ArkWeb Chromium')
        this.settingActionRow({
          label: '更新日志',
          sub: '查看各版本新增与改进',
          action: '查看 ›',
          onClick: () => { this.openFeatureTab('changelog'); },
          danger: false,
          keys: '更新日志 版本 新增 改进'
        })
      }
      .width('100%').margin({ bottom: 20 })
      .border({ width: 1, color: this.innerUi().BORDER, radius: 12 }).backgroundColor(this.innerUi().BG)
    }
    .width('100%')
  }

  @Builder
  settingsPanel() {
    Row() {
      Column() {
        // 左栏整体放进一个高度确定的 Scroll：和右侧一样用 height('100%') 锁定视口。
        // 之前只有导航列表套 Scroll + layoutWeight(1)，父级 Column 高度由百分比解析时
        // Scroll 会被内容撑高，低分辨率下“常规 → 关于浏览器”就固定住滚不动。
        Scroll() {
          Column() {
            Row({ space: 8 }) {
              Text(Ico.settings).fontFamily(Ico.FONT).fontSize(24).fontColor(this.innerUi().ACCENT)
              Text('设置').fontSize(24).fontWeight(FontWeight.Medium).fontColor(this.innerUi().TEXT)
            }
            .width('100%').padding({ left: 14, right: 14, top: 20, bottom: 18 })

            TextInput({ placeholder: '搜索全部设置项', text: this.settingSearch })
                   .placeholderColor(this.innerUi().TEXT_3)
                   .fontColor(this.innerUi().TEXT)
              .height(44).fontSize(15)
              .backgroundColor(this.innerUi().SURFACE_2).border({ width: 1, color: this.innerUi().DIVIDER, radius: 22 })
              .padding({ left: 16, right: 16 })
              .margin({ left: 10, right: 10, bottom: 18 })
              .onChange((v: string) => { this.settingSearch = v; })

            Column({ space: 2 }) {
              ForEach(SETTINGS_SECTIONS, (s: SettingsSection) => {
                this.settingNavItem(s)
              }, (s: SettingsSection) => s.id)
            }
            .width('100%').padding({ left: 10, right: 10, bottom: 16 })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%').height('100%')
        .scrollable(ScrollDirection.Vertical)
        .edgeEffect(EdgeEffect.Spring)
        .scrollBar(BarState.Auto)
      }
      .width(250).height('100%')
      .backgroundColor(this.innerUi().SURFACE).border({ width: { right: 1 }, color: this.innerUi().BORDER })

      // 右侧同理：外层 Column 用 layoutWeight(1) 拿确定高度，Scroll 用 height('100%') 铺满，
      // 去掉 constraintSize(maxHeight:100%) 这个会把高度解析成内容高度的元凶。
      Column() {
        Scroll() {
          Column() {
          if (this.settingSearch.trim().length > 0) {
            Text(`“${this.settingSearch.trim()}” · 搜索结果`)
              .fontSize(18).fontWeight(FontWeight.Medium).fontColor(this.innerUi().ACCENT)
            Text('已在全部分类中检索；点击左侧任一分类可清除搜索并回到正常浏览。')
              .fontSize(14).fontColor(this.innerUi().TEXT_2).margin({ top: 6, bottom: 24 })
            ForEach(SETTINGS_SECTIONS, (s: SettingsSection) => {
              if (this.settingsSectionMatch(s)) {
                Column() {
                  Row({ space: 8 }) {
                    Text(s.icon).fontFamily(Ico.FONT).fontSize(17)
                      .fontColor(s.id === 'tabs' ? Ui.GOLD : this.innerUi().ACCENT)
                    Text(s.name).fontSize(19).fontWeight(FontWeight.Medium).fontColor(this.innerUi().TEXT)
                  }
                  .width('100%').margin({ bottom: 12 })
                  if (s.id === 'general') { this.settingsGeneral(); }
                  else if (s.id === 'search') { this.settingsSearch(); }
                  else if (s.id === 'privacy') { this.settingsPrivacy(); }
                  else if (s.id === 'sites') { this.settingsSites(); }
                  else if (s.id === 'appearance') { this.settingsAppearance(); }
                  else if (s.id === 'tabs') { this.settingsTabs(); }
                  else if (s.id === 'opening') { this.settingsOpening(); }
                  else if (s.id === 'translation') { this.settingsTranslation(); }
                  else if (s.id === 'data') { this.settingsData(); }
                  else { this.settingsAbout(); }
                }
                .width('100%')
                .margin({ bottom: 28 })
                .border({ width: { bottom: 1 }, color: this.innerUi().BORDER })
              }
            }, (s: SettingsSection) => s.id)
          } else {
            Text(this.currentSettingsSection().name)
              .fontSize(26).fontWeight(FontWeight.Medium).fontColor(this.innerUi().TEXT)
            Text(this.currentSettingsSection().sub)
              .fontSize(15).fontColor(this.innerUi().TEXT_2).margin({ top: 8, bottom: 24 })
            // 必须在这里直接按 @State settingsSection 分支：
            // ArkUI 对 @Builder 传参只做一次求值，把 id 当参数传给子 builder
            // 会导致切换分类时标题变了但内容永远停在第一次的分类。
            if (this.settingsSection === 'general') { this.settingsGeneral(); }
            else if (this.settingsSection === 'search') { this.settingsSearch(); }
            else if (this.settingsSection === 'privacy') { this.settingsPrivacy(); }
            else if (this.settingsSection === 'sites') { this.settingsSites(); }
            else if (this.settingsSection === 'appearance') { this.settingsAppearance(); }
            else if (this.settingsSection === 'tabs') { this.settingsTabs(); }
            else if (this.settingsSection === 'opening') { this.settingsOpening(); }
            else if (this.settingsSection === 'translation') { this.settingsTranslation(); }
            else if (this.settingsSection === 'data') { this.settingsData(); }
            else { this.settingsAbout(); }
          }
        }
          .width('100%').padding({ left: 40, right: 40, top: 24, bottom: 48 })
          .alignItems(HorizontalAlign.Start)
        }
        .width('100%').height('100%')
        .scrollable(ScrollDirection.Vertical)
        .edgeEffect(EdgeEffect.Spring)
        .backgroundColor(this.innerUi().BG)
      }
      .layoutWeight(1).height('100%')
      .backgroundColor(this.innerUi().BG)
    }
    // 根 Row 用 layoutWeight(1) 而非 height('100%')：sidePanel 入口上方还有标题栏，
    // 固定 100% 会把面板顶出屏幕底部；layoutWeight 让它只占父容器的剩余高度。
    .width('100%').layoutWeight(1)
  }

  private engineNameOf(template: string): string {
    for (const e of SEARCH_ENGINES) {
      if (e.template === template) { return e.name; }
    }
    return '必应';
  }

  private currentEngineName(): string {
    return this.engineNameOf(this.settings.searchEngine);
  }

  /** 地址栏实际生效引擎模板（独立于起始页与全局引擎） */
  private omniEngineTemplate(): string {
    return this.settings.omniboxSearchEngine.length > 0
      ? this.settings.omniboxSearchEngine : this.settings.searchEngine;
  }

  /** 起始页搜索框实际生效引擎模板 */
  private homeEngineTemplate(): string {
    return this.settings.homeSearchEngine.length > 0
      ? this.settings.homeSearchEngine : this.settings.searchEngine;
  }

  /** 发送搜索请求：统一处理 {q} 占位符 */
  private searchWith(template: string, text: string): string {
    return template.replace('{q}', encodeURIComponent(text));
  }

  /** 独立搜索引擎选择：global=右键等全局入口，omnibox=地址栏，home=起始页 */
  private setEngineFor(which: string, name: string): void {
    const engine: SearchEngine | undefined = SEARCH_ENGINES.find((e: SearchEngine) => e.name === name);
    if (!engine) { return; }
    if (which === 'omnibox') {
      this.settings.omniboxSearchEngine = engine.template;
    } else if (which === 'home') {
      this.settings.homeSearchEngine = engine.template;
    } else {
      this.settings.searchEngine = engine.template;
    }
    this.applySettings();
    const label: string = which === 'omnibox' ? '地址栏搜索引擎'
      : (which === 'home' ? '起始页搜索引擎' : '默认搜索引擎');
    promptAction.showToast({ message: `${label}：${name}`, duration: 1200 });
  }

  /** Chromium 式搜索引擎选择菜单：当前引擎带 ✓ 勾选，点击立即生效 */
  @Builder
  engineChooserMenu(which: string) {
    Menu() {
      ForEach(SEARCH_ENGINES, (e: SearchEngine) => {
        MenuItem({
          content: (((which === 'omnibox' ? this.omniEngineTemplate()
            : (which === 'home' ? this.homeEngineTemplate() : this.settings.searchEngine))
            === e.template) ? '✓ ' : '    ') + e.name
        })
          .onClick(() => { this.setEngineFor(which, e.name); })
      }, (e: SearchEngine) => e.name)
    }
  }

  @Builder
  sourceView() {
    Column() {
      Row() {
        Text('网页源代码').fontSize(16).fontWeight(FontWeight.Medium)
        Blank()
        Text('复制').fontSize(13).fontColor(this.innerUi().ACCENT).onClick(() => {
          this.copyText(this.pageSource);
        })
        Text('  关闭').fontSize(13).fontColor(this.innerUi().ACCENT).onClick(() => { this.panel = 'none'; })
      }
      .width('100%').padding({ left: 16, right: 16, top: 12, bottom: 12 })
      Scroll() {
        Text(this.pageSource)
          .fontSize(11)
          .fontFamily('monospace')
          .fontColor(this.innerUi().TEXT)
          .textAlign(TextAlign.Start)
          .width('100%')
      }
      .layoutWeight(1)
      .width('100%')
      .padding({ left: 12, right: 12 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.innerUi().BG)
  }

  @Builder
  pwdEditField(label: string, value: string, placeholder: string, onChange: (v: string) => void,
    isPassword: boolean) {
    Column({ space: 5 }) {
      Text(label).fontSize(12).fontColor(this.innerUi().TEXT_2).fontWeight(FontWeight.Medium)
      TextInput({ text: value, placeholder: placeholder })
             .placeholderColor(this.innerUi().TEXT_3)
             .fontColor(this.innerUi().TEXT)
        .width('100%').height(38).fontSize(13)
        .type(isPassword && !this.editShowPwd ? InputType.Password : InputType.Normal)
        .backgroundColor(this.innerUi().BG)
        .border({ width: 1, color: this.innerUi().BORDER, radius: 8 })
        .padding({ left: 12, right: 12 })
        .onChange(onChange)
    }
    .width('100%').alignItems(HorizontalAlign.Start)
  }

  @Builder
  passwordPanel() {
    Column() {
      Row() {
        Text(this.editingPwd ? '编辑密码' : '密码管理器')
          .fontSize(18).fontWeight(FontWeight.Medium).fontColor(this.innerUi().TEXT)
        Blank()
        if (this.editingPwd) {
          // v2.72.2：取消/关闭统一为标准胶囊圈底（与本页「查看/编辑/删除」同规格）
          Text('取消').fontSize(13).fontColor(this.innerUi().TEXT_2).backgroundColor(this.innerUi().SURFACE_2)
            .padding({ left: 14, right: 14, top: 6, bottom: 6 }).borderRadius(14)
            .margin({ right: 8 })
            .onClick(() => {
              this.editingPwd = false;
              this.editingPwdOriginal = undefined;
            })
        }
        Text('关闭').fontSize(13).fontColor(this.innerUi().ACCENT).backgroundColor(this.innerUi().ACCENT_SOFT)
          .padding({ left: 14, right: 14, top: 6, bottom: 6 }).borderRadius(14)
          .onClick(() => { this.closePasswordsView(); })
      }
      .width('100%').padding({ left: 20, right: 20, top: 14, bottom: 14 })
      .border({ width: { bottom: 1 }, color: this.innerUi().BORDER })

      Scroll() {
        Column({ space: 12 }) {
          if (this.editingPwd) {
            // 编辑表单：站点 / 完整网址 / 账号 / 密码，保存走 vault.update 真落盘
            Column({ space: 14 }) {
              this.pwdEditField('站点（用于自动填充匹配）', this.editOrigin,
                'https://example.com', (v: string) => { this.editOrigin = v; }, false)
              this.pwdEditField('完整网址', this.editUrl,
                '登录页地址', (v: string) => { this.editUrl = v; }, false)
              this.pwdEditField('账号', this.editUsername,
                '用户名 / 邮箱', (v: string) => { this.editUsername = v; }, false)
              this.pwdEditField('密码', this.editPassword,
                '密码', (v: string) => { this.editPassword = v; }, true)
              Row({ space: 16 }) {
                Text(this.editShowPwd ? '隐藏密码' : '显示密码')
                  .fontSize(12).fontColor(this.innerUi().ACCENT)
                  .onClick(() => { this.editShowPwd = !this.editShowPwd; })
                Text('生成强密码')
                  .fontSize(12).fontColor(this.innerUi().ACCENT)
                  .onClick(() => {
                    this.generateStrongPassword().then((pwd: string) => {
                      this.editPassword = pwd;
                      this.editShowPwd = true;
                      promptAction.showToast({ message: '已生成 16 位强密码', duration: 1500 });
                    });
                  })
                Blank()
                Button('保存修改').height(36).fontSize(13)
                  .backgroundColor(Ui.ACCENT).borderRadius(18)
                  .padding({ left: 20, right: 20 })
                  .onClick(() => { this.saveEditedCredential(); })
              }
              .width('100%')
            }
            .width('100%').padding(16)
            .backgroundColor(this.innerUi().SURFACE).border({ width: 1, color: this.innerUi().BORDER, radius: 12 })
            .margin({ bottom: 16 })
          } else {
            Text('密码保存在本应用沙箱内（优先系统安全存储，不可用时自动回退到本地加密存储），不会上传网络。')
              .fontSize(11).fontColor(this.innerUi().TEXT_3).padding({ left: 20, right: 20, top: 4, bottom: 10 })
            Row() {
              Text('网页自动填充').fontSize(13).fontColor(this.innerUi().TEXT).layoutWeight(1)
              Toggle({ type: ToggleType.Switch, isOn: this.autoFillEnabled })
                .onChange((v: boolean) => { this.autoFillEnabled = v; })
            }
            .width('100%').padding({ left: 20, right: 20, bottom: 10 })
            Row() {
              Column({ space: 2 }) {
                Text('已记住的非密码表单').fontSize(13).fontColor(this.innerUi().TEXT)
                Text(this.formSuggestions.length.toString() + ' 条 · 暗号、邀请码等文本字段')
                  .fontSize(10).fontColor(this.innerUi().TEXT_3)
              }
              .layoutWeight(1).alignItems(HorizontalAlign.Start)
              Text('清除').fontSize(12).fontColor('#D32F2F')
                .onClick(() => { this.clearFormSuggestions(); })
            }
            .width('100%').padding({ left: 20, right: 20, bottom: 10 })
            if (this.neverSavePasswordOrigins.size > 0) {
              Row() {
                Text('不再提醒保存密码的站点（' + this.neverSavePasswordOrigins.size + '）')
                  .fontSize(12).fontColor(this.innerUi().TEXT_3).layoutWeight(1)
                Text('恢复提醒').fontSize(12).fontColor(this.innerUi().ACCENT)
                  .onClick(() => {
                    this.neverSavePasswordOrigins.clear();
                    this.store.saveNeverSavePasswordOrigins([]).catch(() => {});
                    promptAction.showToast({ message: '已恢复密码保存提醒', duration: 1500 });
                  })
              }
              .width('100%').padding({ left: 20, right: 20, bottom: 10 })
            }

            // 导入入口前置到「已保存密码」上方，密码条目很多时也能一眼找到。
            Divider().margin({ top: 4, bottom: 12 })
            Row() {
              Text('从 Chrome / Edge 导入').fontSize(14).fontWeight(FontWeight.Medium)
                .fontColor(this.innerUi().TEXT).layoutWeight(1).textAlign(TextAlign.Start)
              Button('选择 CSV 文件并导入')
                .height(32).fontSize(12).padding({ left: 14, right: 14 })
                .backgroundColor(Ui.ACCENT).borderRadius(16)
                .onClick(() => { this.importPasswordsFromFile(); })
            }
            .width('100%').padding({ left: 20, right: 20, bottom: 8 })
            Text('推荐：直接选择浏览器导出的密码 CSV 文件，自动识别导入（推荐）。也可手动粘贴作为备选。')
              .fontSize(11).fontColor(this.innerUi().TEXT_3).padding({ left: 20, right: 20, bottom: 10 })
            Text('导出方法：Chrome/Edge → 设置 → 密码管理器 → 导出密码，保存为 .csv 文件。')
              .fontSize(11).fontColor(this.innerUi().TEXT_3).padding({ left: 20, right: 20, bottom: 12 })
            Text('—— 或手动粘贴 CSV 内容 ——').fontSize(11).fontColor(this.innerUi().TEXT_3)
              .width('100%').textAlign(TextAlign.Center).margin({ bottom: 8 })
            TextArea({ text: this.csvInput, placeholder: 'name,url,username,password…' })
                   .placeholderColor(this.innerUi().TEXT_3)
              .width('calc(100% - 40px)')
              .height(110).fontSize(12).fontColor(this.innerUi().TEXT)
              .margin({ left: 20, right: 20 })
              .backgroundColor(this.innerUi().SURFACE)
              .onChange((value: string) => { this.csvInput = value; })
            Row() {
              Button('导入密码').onClick(() => { this.importPasswords(); })
                .height(36).fontSize(13).backgroundColor(Ui.ACCENT).borderRadius(18)
            }
            .width('100%').padding({ left: 20, right: 20, top: 12, bottom: 24 })
            Divider().margin({ bottom: 12 })

            Row() {
              Text('已保存密码').fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.innerUi().TEXT)
              Blank()
              Text(`${this.credentials.length} 条 · 刷新`)
                .fontSize(12).fontColor(this.innerUi().ACCENT)
                .onClick(() => { this.refreshCredentials(); })
            }
            .width('100%').padding({ left: 20, right: 20, bottom: 10 })

            ForEach(this.credentials, (cred: Credential) => {
              Column({ space: 6 }) {
                Row({ space: 16 }) {
                  Column({ space: 2 }) {
                    Text(cred.origin).fontSize(13).fontColor(this.innerUi().TEXT)
                    Text(cred.username).fontSize(11).fontColor(this.innerUi().TEXT_3)
                  }
                  .layoutWeight(1).alignItems(HorizontalAlign.Start)
                  // v2.67：删「填充」，保留查看/编辑/删除三个按钮同一行依次排列，横向间距拉大 + 圆形底
                  Text(this.revealedPwdKey === cred.origin + '|' + cred.username ? '隐藏' : '查看')
                    .fontSize(12).fontColor(this.innerUi().ACCENT).backgroundColor(this.innerUi().ACCENT_SOFT)
                    .padding({ left: 12, right: 12, top: 6, bottom: 6 }).borderRadius(14)
                    .onClick(() => { this.toggleCredentialReveal(cred); })
                  Text('编辑').fontSize(12).fontColor(this.innerUi().ACCENT).backgroundColor(this.innerUi().ACCENT_SOFT)
                    .padding({ left: 12, right: 12, top: 6, bottom: 6 }).borderRadius(14)
                    .onClick(() => { this.beginEditCredential(cred); })
                  Text('删除').fontSize(12).fontColor('#D32F2F').backgroundColor(this.innerUi().DANGER_SOFT)
                    .padding({ left: 12, right: 12, top: 6, bottom: 6 }).borderRadius(14)
                    .onClick(() => { this.removeCredential(cred); })
                }
                .width('100%')
                Row() {
                  Text(this.revealedPwdKey === cred.origin + '|' + cred.username
                    ? cred.password : '•'.repeat(Math.min(cred.password.length, 12)))
                    .fontSize(11)
                    .fontColor(this.revealedPwdKey === cred.origin + '|' + cred.username
                      ? '#1A1A1A' : '#9A9AA0')
                    .layoutWeight(1)
                }
                .width('100%')
              }
              .width('100%')
              .padding({ left: 20, right: 20, top: 12, bottom: 12 })
              .border({ width: { bottom: 1 }, color: this.innerUi().BORDER })
            }, (cred: Credential) => cred.origin + '|' + cred.username + '|' + this.pwdReloadKey)

            Row() {
              Text('当前站点自动填充').fontSize(13).fontColor(this.innerUi().ACCENT)
                .onClick(() => { this.panel = 'none'; this.autoFillFromVault(); })
            }
            .width('100%').padding({ left: 20, right: 20, top: 16, bottom: 32 })
          }
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
      }
      .layoutWeight(1)
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.innerUi().BG)
  }

  /** 脚本管理主体：折叠进「数据与脚本」设置卡片，不再单独占 about:scripts 标签 */
  @Builder
  scriptManagerBody() {
        Column() {
          if (this.editingScript) {
            // ===== 编辑表单 =====
            Text('名称').fontSize(12).fontColor(this.innerUi().TEXT_2).margin({ left: 16, bottom: 4 })
            TextInput({ text: this.editName, placeholder: '例如：去广告' })
                   .placeholderColor(this.innerUi().TEXT_3)
              .height(38).fontSize(13).backgroundColor(this.innerUi().SURFACE)
              .margin({ left: 16, right: 16, bottom: 10 })
              .onChange((v: string) => { this.editName = v; })

            Text('生效域名（逗号分隔，* 表示全部）').fontSize(12).fontColor(this.innerUi().TEXT_2).margin({ left: 16, bottom: 4 })
            TextInput({ text: this.editMatch, placeholder: '* 或 *.example.com,baidu.com' })
                     .placeholderColor(this.innerUi().TEXT_3)
              .height(38).fontSize(13).backgroundColor(this.innerUi().SURFACE)
              .margin({ left: 16, right: 16, bottom: 10 })
              .onChange((v: string) => { this.editMatch = v; })

            Text('脚本代码（JavaScript）').fontSize(12).fontColor(this.innerUi().TEXT_2).margin({ left: 16, bottom: 4 })
            TextArea({ text: this.editCode, placeholder: 'document.querySelectorAll(".ad").forEach(e=>e.remove());' })
                   .placeholderColor(this.innerUi().TEXT_3)
                   .fontColor(this.innerUi().TEXT)
              .width('calc(100% - 32px)').height(180).fontSize(11)
              .margin({ left: 16, right: 16 })
              .backgroundColor(this.innerUi().SURFACE)
              .onChange((v: string) => { this.editCode = v; })

            Row({ space: 12 }) {
              Button('保存').onClick(() => { this.saveScript(); }).height(36).fontSize(13).layoutWeight(1)
              Button('取消').onClick(() => { this.editingScript = false; })
                .height(36).fontSize(13).layoutWeight(1)
                .backgroundColor(this.innerUi().CHIP).fontColor(this.innerUi().TEXT)
            }
            .width('100%').padding({ left: 16, right: 16, top: 12, bottom: 24 })

            Text('提示：脚本在页面加载完成后运行，可用 document 操作 DOM；已内置 chrome.storage / GM_addStyle 等兼容 API。')
              .fontSize(11).fontColor(this.innerUi().TEXT_3).padding({ left: 16, right: 16, bottom: 24 })
          } else {
            // ===== 主列表 =====
            Row() {
              Text(`我的脚本 (${this.scripts.length})`).fontSize(14).fontWeight(FontWeight.Medium)
                .fontColor(this.innerUi().TEXT)
              Blank()
              Text('搜索脚本').fontSize(12)
                .fontColor(this.innerUi().ACCENT).backgroundColor(this.innerUi().ACCENT_SOFT)
                .padding({ left: 10, right: 10, top: 5, bottom: 5 }).borderRadius(14)
                .margin({ right: 8 })
                .onClick(() => { this.addTab('https://scriptcat.org/zh-CN/search', false); })
              Text(this.scriptUpdateChecking ? '检查中…' :
                (this.scriptUpdateAvailable > 0 ? `检查更新 (${this.scriptUpdateAvailable})` : '检查更新'))
                .fontSize(12)
                .fontColor(this.innerUi().ACCENT).backgroundColor(this.innerUi().ACCENT_SOFT)
                .padding({ left: 10, right: 10, top: 5, bottom: 5 }).borderRadius(14)
                .onClick(() => { void this.checkScriptUpdates(true); })
              Text('+ 新建').fontSize(13)
                .fontColor(this.scriptAddHover === '__new__' ? '#FFFFFF' : this.innerUi().ACCENT)
                .backgroundColor(this.scriptAddHover === '__new__' ? '#2964D6' : this.innerUi().ACCENT_SOFT)
                .padding({ left: 12, right: 12, top: 5, bottom: 5 }).borderRadius(14)
                .onHover((v: boolean) => { this.scriptAddHover = v ? '__new__' : ''; })
                .onClick(() => { this.scriptAddHover = ''; this.newScript(); })
            }
            .width('100%').padding({ left: 16, right: 16, top: 4, bottom: 8 })

            this.settingToggle({
              label: 'chrome.* 兼容层',
              sub: '模拟 chrome.storage/i18n/runtime，多数扩展脚本需要开启',
              checked: this.scriptPolyfill,
              onChange: (v: boolean) => {
                this.scriptPolyfill = v; this.scriptStore.setPolyfill(v);
              },
              keys: 'chrome 兼容层 脚本'
            })

            if (this.scripts.length === 0) {
              Text('还没有脚本。可以从内置库一键添加，或新建/导入。')
                .fontSize(12).fontColor(this.innerUi().TEXT_3).padding({ left: 16, right: 16, top: 16, bottom: 8 })
            } else {
              ForEach(this.scripts, (s: UserScript) => {
                Row({ space: 8 }) {
                  Column({ space: 3 }) {
                    Text(s.name).fontSize(14).fontColor(s.enabled ? this.innerUi().TEXT : this.innerUi().TEXT_3)
                    Text('域名：' + s.match).fontSize(11).fontColor(this.innerUi().TEXT_3).maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                  .layoutWeight(1).alignItems(HorizontalAlign.Start)
                  Toggle({ type: ToggleType.Switch, isOn: s.enabled })
                    .onChange(() => { this.toggleScript(s); })
                  Text('改').fontSize(12)
                    .fontColor(this.scriptAddHover === s.id + '|edit' ? '#FFFFFF' : this.innerUi().ACCENT)
                    .backgroundColor(this.scriptAddHover === s.id + '|edit' ? '#2964D6' : this.innerUi().ACCENT_SOFT)
                    .padding({ left: 8, right: 8, top: 3, bottom: 3 }).borderRadius(10)
                    .onHover((v: boolean) => { this.scriptAddHover = v ? s.id + '|edit' : ''; })
                    .onClick(() => { this.scriptAddHover = ''; this.editScript(s); })
                  Text('删').fontSize(12)
                    .fontColor(this.scriptAddHover === s.id + '|del' ? '#FFFFFF' : '#D32F2F')
                    .backgroundColor(this.scriptAddHover === s.id + '|del' ? '#D32F2F' : '#FDECEA')
                    .padding({ left: 8, right: 8, top: 3, bottom: 3 }).borderRadius(10)
                    .onHover((v: boolean) => { this.scriptAddHover = v ? s.id + '|del' : ''; })
                    .onClick(() => { this.scriptAddHover = ''; this.removeScript(s); })
                }
                .width('100%')
                .padding({ left: 16, right: 16, top: 10, bottom: 10 })
                .border({ width: { bottom: 1 }, color: this.innerUi().BORDER })
              }, (s: UserScript) => s.id)
            }

            // 内置脚本库
            Row() {
              Text('内置脚本库').fontSize(14).fontWeight(FontWeight.Medium)
                .fontColor(this.innerUi().TEXT)
              Blank()
              Text(this.showBuiltins ? '收起' : '展开').fontSize(12)
                .fontColor(this.scriptAddHover === '__builtins__' ? '#FFFFFF' : this.innerUi().ACCENT)
                .backgroundColor(this.scriptAddHover === '__builtins__' ? '#2964D6' : this.innerUi().ACCENT_SOFT)
                .padding({ left: 10, right: 10, top: 4, bottom: 4 }).borderRadius(12)
                .onHover((v: boolean) => { this.scriptAddHover = v ? '__builtins__' : ''; })
                .onClick(() => { this.scriptAddHover = ''; this.showBuiltins = !this.showBuiltins; })
            }
            .width('100%').padding({ left: 16, right: 16, top: 18, bottom: 8 })

            if (this.showBuiltins) {
              ForEach(BUILTIN_SCRIPTS, (b: BuiltinScript) => {
                Row({ space: 8 }) {
                  Column({ space: 2 }) {
                    Text(b.name).fontSize(13).fontColor(this.innerUi().TEXT)
                    Text(b.description).fontSize(11).fontColor(this.innerUi().TEXT_3).maxLines(2)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                  .layoutWeight(1).alignItems(HorizontalAlign.Start)
                  Text('添加').fontSize(12)
                    .fontColor(this.scriptAddHover === b.name ? '#FFFFFF' : this.innerUi().ACCENT)
                    .backgroundColor(this.scriptAddHover === b.name ? '#2964D6' : this.innerUi().ACCENT_SOFT)
                    .padding({ left: 10, right: 10, top: 4, bottom: 4 }).borderRadius(12)
                    .onHover((v: boolean) => { this.scriptAddHover = v ? b.name : ''; })
                    .onClick(() => { this.scriptAddHover = ''; this.addBuiltin(b); })
                }
                .width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 })
              }, (b: BuiltinScript) => b.name)
            }

            // 扩展商店识别助手
            Divider().margin({ top: 12, bottom: 12 })
            Row() {
              Text('扩展商店识别助手').fontSize(14).fontWeight(FontWeight.Medium)
                .fontColor(this.innerUi().TEXT)
              Blank()
              Text(this.showStoreHelper ? '收起' : '展开').fontSize(12)
                .fontColor(this.scriptAddHover === '__store__' ? '#FFFFFF' : this.innerUi().ACCENT)
                .backgroundColor(this.scriptAddHover === '__store__' ? '#2964D6' : this.innerUi().ACCENT_SOFT)
                .padding({ left: 10, right: 10, top: 4, bottom: 4 }).borderRadius(12)
                .onHover((v: boolean) => { this.scriptAddHover = v ? '__store__' : ''; })
                .onClick(() => { this.scriptAddHover = ''; this.showStoreHelper = !this.showStoreHelper; })
            }
            .width('100%').padding({ left: 16, right: 16, bottom: 6 })

            if (this.showStoreHelper) {
              Column() {
                Text('粘贴 Edge / Chrome 扩展商店详情页网址，或 32 位扩展 ID，识别后给出官方 CRX 下载直链与转换评估。')
                  .fontSize(11).fontColor(this.innerUi().TEXT_3).padding({ left: 16, right: 16, bottom: 8 })
                TextArea({ text: this.storeInput, placeholder: 'https://microsoftedge.microsoft.com/addons/detail/...' })
                       .placeholderColor(this.innerUi().TEXT_3)
                       .fontColor(this.innerUi().TEXT)
                  .width('calc(100% - 32px)').height(64).fontSize(11)
                  .margin({ left: 16, right: 16 }).backgroundColor(this.innerUi().SURFACE)
                  .onChange((v: string) => { this.storeInput = v; })
                Row({ space: 12 }) {
                  Button('识别网址').onClick(() => { this.detectStoreExtension(); })
                    .height(34).fontSize(12).layoutWeight(1)
                  Button('用当前页').onClick(() => { this.fillStoreFromCurrentTab(); })
                    .height(34).fontSize(12).layoutWeight(1)
                    .backgroundColor(this.innerUi().CHIP).fontColor(this.innerUi().TEXT)
                }
                .width('100%').padding({ left: 16, right: 16, top: 10, bottom: 8 })

                if (this.storeResult !== null && this.storeResult.recognized) {
                  Column({ space: 6 }) {
                    Text('平台：' + (this.storeResult.platform === 'chrome' ? 'Chrome 网上商店' : 'Edge 加载项商店'))
                      .fontSize(12).fontColor(this.innerUi().TEXT)
                    Text('扩展 ID：' + this.storeResult.extId).fontSize(12).fontColor(this.innerUi().TEXT)
                    Text('CRX 直链（点“复制”后在电脑下载）：').fontSize(11).fontColor(this.innerUi().TEXT_2)
                    Text(this.storeResult.crxUrl).fontSize(10).fontColor(this.innerUi().ACCENT)
                      .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis })
                      .width('100%')
                    Row({ space: 12 }) {
                      Button('复制 CRX 直链').onClick(() => {
                        const data: pasteboard.PasteData = pasteboard.createData('text/plain', this.storeResult!.crxUrl);
                        pasteboard.getSystemPasteboard().setData(data, () => {});
                        promptAction.showToast({ message: 'CRX 直链已复制', duration: 1400 });
                      }).height(32).fontSize(11).layoutWeight(1)
                      Button('复制扩展 ID').onClick(() => {
                        const data: pasteboard.PasteData = pasteboard.createData('text/plain', this.storeResult!.extId);
                        pasteboard.getSystemPasteboard().setData(data, () => {});
                        promptAction.showToast({ message: '扩展 ID 已复制', duration: 1400 });
                      }).height(32).fontSize(11).layoutWeight(1).backgroundColor(this.innerUi().CHIP).fontColor(this.innerUi().TEXT)
                    }.width('100%')
                    Text(this.storeResult.assessment).fontSize(11).fontColor('#B26A00')
                      .padding({ top: 6, bottom: 6 })
                  }
                  .width('100%').padding({ left: 16, right: 16, top: 6, bottom: 6 })
                  .backgroundColor('#FFF8EC').borderRadius(8)
                  .margin({ left: 16, right: 16, bottom: 8 })
                } else if (this.storeResult !== null) {
                  Text(this.storeResult.assessment).fontSize(11).fontColor('#B26A00')
                    .padding({ left: 16, right: 16, bottom: 8 })
                }
              }
              .width('100%')
            }

            // 导入 / 导出
            Divider().margin({ top: 12, bottom: 12 })
            Text('导入 / 导出脚本').fontSize(14).fontWeight(FontWeight.Medium)
              .fontColor(this.innerUi().TEXT)
              .padding({ left: 16, right: 16, bottom: 6 })
            Text('推荐直接选本地 .user.js 安装，自动识别匹配站点并启用；也可粘贴脚本直链一键安装。JSON 导入用于备份迁移。')
              .fontSize(11).fontColor(this.innerUi().TEXT_3).padding({ left: 16, right: 16, bottom: 10 })
            Row({ space: 12 }) {
              Button('选择本地 .user.js 安装').onClick(() => { this.installScriptFromFile(); })
                .height(36).fontSize(12).layoutWeight(1)
                .backgroundColor('#2964D6').fontColor('#FFFFFF')
              Button('从网址安装').onClick(() => { this.installScriptFromUrl(); })
                .height(36).fontSize(12).layoutWeight(1)
                .backgroundColor(this.innerUi().ACCENT_SOFT).fontColor(this.innerUi().ACCENT)
            }
            .width('100%').padding({ left: 16, right: 16, bottom: 10 })
            TextArea({ text: this.scriptImportText, placeholder: '粘贴脚本直链或 JSON…' })
                    .placeholderColor(this.innerUi().TEXT_3)
                    .fontColor(this.innerUi().TEXT)
              .width('calc(100% - 32px)').height(80).fontSize(11)
              .margin({ left: 16, right: 16 }).backgroundColor(this.innerUi().SURFACE)
              .onChange((v: string) => { this.scriptImportText = v; })
            Row({ space: 12 }) {
              Button('导入 JSON').onClick(() => { this.importScripts(); }).height(34).fontSize(12).layoutWeight(1)
              Button('导出').onClick(() => { this.exportScripts(); })
                .height(34).fontSize(12).layoutWeight(1)
                .backgroundColor(this.innerUi().CHIP).fontColor(this.innerUi().TEXT)
            }
            .width('100%').padding({ left: 16, right: 16, top: 10, bottom: 8 })

            if (this.scriptWarning.length > 0) {
              Text(this.scriptWarning).fontSize(11).fontColor('#B26A00')
                .padding({ left: 16, right: 16, top: 4, bottom: 8 })
            }
            Text('说明：已移除 CEF，改用 ArkWeb 原生脚本引擎，支持 GM_xmlhttpRequest/GM_download/GM_cookie 等桥接。改脚本后刷新网页生效。')
              .fontSize(11).fontColor(this.innerUi().TEXT_3).padding({ left: 16, right: 16, top: 8, bottom: 24 })
          }
        }
        .width('100%')
  }

  /** 下载管理页统一按钮：悬停底色 + 圆角胶囊，浅/深色随外观自适应 */
  @Builder
  dlActionChip(p: DownloadActionChipParams) {
    Text(p.label).fontSize(12)
      .fontColor(p.danger ? '#D32F2F' : (p.accent ? this.innerUi().ACCENT : this.innerUi().TEXT_2))
      .padding({ left: 10, right: 10, top: 5, bottom: 5 })
      .borderRadius(14)
      .backgroundColor(this.dlBtnHover === p.hoverKey
        ? (p.danger ? this.innerUi().DANGER_SOFT
          : (p.accent ? this.innerUi().ACCENT_SOFT : this.innerUi().HOVER))
        : this.innerUi().CHIP)
      .animation({ duration: 120, curve: Curve.EaseInOut })
      .flexShrink(0)
      .onHover((v: boolean) => { this.dlBtnHover = v ? p.hoverKey : ''; })
      .onClick(() => { this.dlBtnHover = ''; p.onTap(); })
  }

  @Builder
  downloadPanel() {
    Column() {
      Row() {
        Text(`共 ${this.downloads.length} 条下载记录`).fontSize(12).fontColor(this.innerUi().TEXT_3)
        Blank()
        this.dlActionChip({
          label: '清空', hoverKey: 'header|clear', accent: false, danger: true,
          onTap: () => { this.clearDownloads(); }
        })
      }
      .width('100%').padding({ left: 16, right: 16, top: 10, bottom: 10 })

      // 默认下载路径：由系统文件选择器授权选择，遵循平台沙箱与用户授权规范
      Row({ space: 8 }) {
        Column({ space: 2 }) {
          Text('默认下载路径').fontSize(13).fontColor(this.innerUi().TEXT)
          Text(this.downloadDirLabel()).fontSize(10).fontColor(this.innerUi().TEXT_3)
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
            .constraintSize({ maxWidth: 520 })
        }
        .layoutWeight(1).alignItems(HorizontalAlign.Start)
        this.dlActionChip({
          label: '更改', hoverKey: 'header|choose', accent: true, danger: false,
          onTap: () => { this.chooseDefaultDownloadDir(); }
        })
        this.dlActionChip({
          label: '恢复默认', hoverKey: 'header|reset', accent: false, danger: false,
          onTap: () => { this.resetDefaultDownloadDir(); }
        })
      }
      .width('100%').padding({ left: 16, right: 16, top: 8, bottom: 10 })
      Text('下载文件先保存到应用沙箱，完成后经系统文件选择器存入上述目录，并保留服务器真实文件名。')
        .fontSize(10).fontColor(this.innerUi().TEXT_3)
        .width('100%').padding({ left: 16, right: 16, bottom: 10 })
        .border({ width: { bottom: 1 }, color: this.innerUi().DIVIDER })

      // v2.41：进行中的下载实时进度区（Edge 式），完成后自动移入下方历史列表
      if (this.activeDownloads.length > 0) {
        Column({ space: 8 }) {
          Row() {
            Text('正在下载（' + this.activeDownloads.length + '）')
              .fontSize(13).fontColor(this.innerUi().ACCENT)
            Blank()
            Text('实时进度').fontSize(10).fontColor(this.innerUi().TEXT_3)
          }
          .width('100%')
          // v2.56.5：key 含进度字段，否则下载管理页的卡片进度也不刷新（同气泡根因）。
          ForEach(this.activeDownloads, (a: ActiveDownload) => {
            Column() {
              this.activeDownloadCard(a)
            }
            // v2.58：边距统一由卡片自身处理（左右 16vp），此处不再重复 padding。
            .width('100%').backgroundColor(this.innerUi().BG).borderRadius(8)
          }, (a: ActiveDownload) => a.guid + '|' + a.received.toString() + '|' +
               a.total.toString() + '|' + a.percent.toString() + '|' + a.speed.toString() +
               '|' + a.status + '|' + a.paused.toString())
        }
        .width('100%').padding({ left: 16, right: 16, bottom: 12 })
        .backgroundColor(this.innerUi().SURFACE)
      }

      if (this.downloads.length === 0) {
        Column() {
          Text(Ico.download).fontFamily(Ico.FONT).fontSize(40).fontColor('#D0D0D6')
          Text('暂无下载记录').fontSize(13).fontColor(this.innerUi().TEXT_3).margin({ top: 12 })
        }
        .width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
      } else {
        List() {
          ForEach(this.downloads, (d: DownloadRecord) => {
            ListItem() {
              Row({ space: 10 }) {
                Column() { Text(Ico.download).fontFamily(Ico.FONT).fontSize(16).fontColor(this.innerUi().ACCENT) }
                  .width(36).height(36).borderRadius(18).backgroundColor(this.innerUi().ACCENT_SOFT)
                  .justifyContent(FlexAlign.Center)
                Column({ space: 3 }) {
                  Text(d.fileName).fontSize(13).fontColor(this.innerUi().TEXT).maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                  Text((d.status ?? '已完成') + ' · ' + d.mimeType + ' · ' + urlHost(d.url))
                    .fontSize(11).fontColor(this.innerUi().TEXT_3)
                  Text(d.publicPath ?? (d.localPath ?? '旧记录：无本地文件'))
                    .fontSize(10).fontColor(d.publicPath ? '#2E7D32' : '#B0B0B6')
                    .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                }
                .layoutWeight(1).alignItems(HorizontalAlign.Start)
                Row({ space: 2 }) {
                  if ((d.status ?? '').indexOf('失败') >= 0) {
                    this.dlActionChip({
                      label: '重试', hoverKey: d.timestamp + '|retry', accent: true, danger: false,
                      onTap: () => { void this.retryFailedDownload(d); }
                    })
                  } else {
                    this.dlActionChip({
                      label: '打开', hoverKey: d.timestamp + '|open', accent: true, danger: false,
                      onTap: () => { this.openDownloadedFile(d); }
                    })
                  }
                  if (!d.publicPath && d.localPath) {
                    this.dlActionChip({
                      label: '保存到下载目录', hoverKey: d.timestamp + '|save', accent: true, danger: false,
                      onTap: () => { this.exportDownloadRecord(d); }
                    })
                  }
                  this.dlActionChip({
                    label: '复制路径', hoverKey: d.timestamp + '|copy', accent: false, danger: false,
                    onTap: () => {
                      const p: string = d.publicPath ?? d.localPath ?? '';
                      if (p.length > 0) { this.copyText(p); }
                      else { promptAction.showToast({ message: '这条记录没有本地路径', duration: 1200 }); }
                    }
                  })
                  this.dlActionChip({
                    label: '删除', hoverKey: d.timestamp + '|del', accent: false, danger: true,
                    onTap: () => { this.deleteDownloadRecord(d); }
                  })
                }
                .justifyContent(FlexAlign.End)
              }
              .width('100%').padding({ left: 16, right: 16, top: 10, bottom: 10 })
            }
          }, (d: DownloadRecord) => d.url + d.timestamp)
        }
        .width('100%').layoutWeight(1)
      }
    }
    .width('100%').height('100%')
  }

  @Builder
  toolMenuRow(iconText: string, label: string, keyText: string, action: string) {
    Row({ space: 12 }) {
      // 书签/收藏星标保持金黄色；其余菜单项用中性灰。替换 UI 后这里一度全灰，用户反馈“黑乎乎”。
      Text(iconText).fontFamily(Ico.FONT).fontSize(16)
        .fontColor(action === 'bookmarks' ? Ui.GOLD : this.innerUi().TEXT_2)
        .width(18).textAlign(TextAlign.Center)
      Text(label).fontSize(12).fontColor(this.innerUi().TEXT)
      Blank()
      Text(keyText).fontSize(10).fontColor(this.innerUi().TEXT_3)
    }
    .width('100%').height(34).padding({ left: 14, right: 14 })
    .borderRadius(Ui.R_SM)
    .onClick(() => { this.onToolsMenuAction(action); })
  }

  /** 自定义工具栏「书签菜单」按钮：原生 Menu 列出根目录书签，点击按打开行为设置跳转 */
  @Builder
  bookmarksMenu() {
    Menu() {
      ForEach(this.bookmarkTree.filter((n: BookmarkNode) => n.kind === 'link').slice(0, 12),
        (node: BookmarkNode) => {
          MenuItem({ content: node.name.length > 0 ? node.name : urlHost(node.url) })
            .onClick(() => { this.openBookmarkUrl(node.url); })
        }, (node: BookmarkNode) => node.id)
      ForEach(this.bookmarkTree.filter((n: BookmarkNode) => n.kind === 'folder').slice(0, 6),
        (node: BookmarkNode) => {
          MenuItem({ content: '📂 ' + node.name })
            .onClick(() => { this.openFeatureTab('bookmarks'); })
        }, (node: BookmarkNode) => node.id)
      MenuItem({ content: '管理书签…' })
        .onClick(() => { this.openFeatureTab('bookmarks'); })
    }
    .width(220)
    .font({ size: 14 })
  }

  /** 书签打开方式（对齐 Chromium 书签栏点击行为设置） */
  private openBookmarkUrl(url: string): void {
    if (url.length === 0) { return; }
    if (this.settings.bookmarkOpenMode === 'newtab') {
      this.addTab(url, false);
    } else {
      this.navigateTo(url);
    }
  }

  /** 工具栏原生菜单：贴边悬浮于书签栏之上，保持系统原生样式与定位 */
  @Builder
  toolsMenu() {
    Menu() {
      MenuItem({ content: '打开新的标签页', labelInfo: 'Ctrl+T' })
        .onClick(() => { this.onToolsMenuAction('newtab'); })
      MenuItem({ content: '打开新的窗口', labelInfo: 'Ctrl+N' })
        .onClick(() => { this.onToolsMenuAction('newwindow'); })
      MenuItem({ content: '打开新的无痕窗口', labelInfo: 'Ctrl+Shift+N' })
        .onClick(() => { this.onToolsMenuAction('incognito'); })

      MenuItem({ content: '密码和自动填充', labelInfo: '›' })
        .onClick(() => { this.onToolsMenuAction('passwords'); })
      MenuItem({ content: '历史记录', labelInfo: 'Ctrl+H' })
        .onClick(() => { this.onToolsMenuAction('history'); })
      MenuItem({ content: '下载内容', labelInfo: 'Ctrl+J' })
        .onClick(() => { this.onToolsMenuAction('downloads'); })
      MenuItem({ content: '书签和清单', labelInfo: 'Ctrl+B' })
        .onClick(() => { this.onToolsMenuAction('bookmarks'); })
      MenuItem({ content: '脚本管理器', labelInfo: '›' })
        .onClick(() => { this.onToolsMenuAction('extensions'); })
      MenuItem({ content: '删除浏览数据', labelInfo: 'Ctrl+Shift+Del' })
        .onClick(() => { this.onToolsMenuAction('clear'); })

      // 一级菜单直接调起缩放气泡（− 百分比 + 重置），可连续点击调整，不再收进二级菜单
      MenuItem({ content: '缩放（' + this.zoomPercent.toString() + '%）', labelInfo: '− / +' })
        .onClick(() => { this.syncZoomFromPage(); this.showZoomBubble(); })
      MenuItem({ content: '打印（另存为 PDF）', labelInfo: 'Ctrl+P' })
        .onClick(() => { this.onToolsMenuAction('print'); })
      MenuItem({ content: '在当前页面查找', labelInfo: 'Ctrl+F' })
        .onClick(() => { this.onToolsMenuAction('find'); })
      MenuItem({ content: '查看网页源代码', labelInfo: 'Ctrl+U' })
        .onClick(() => { this.onToolsMenuAction('source'); })
      MenuItem({ content: '更多工具', labelInfo: '›', builder: (): void => { this.toolsMoreMenu(); } })

      MenuItem({ content: '浏览器设置' })
        .onClick(() => { this.onToolsMenuAction('settings'); })
      MenuItem({ content: '更新日志' })
        .onClick(() => { this.onToolsMenuAction('changelog'); })
      MenuItem({ content: '关于追光浏览器' })
        .onClick(() => { this.onToolsMenuAction('about'); })
      MenuItem({ content: '退出' })
        .onClick(() => { this.onToolsMenuAction('exit'); })
    }
    .width(248)
    .font({ size: 13 })
  }

  @Builder
  toolsMoreMenu() {
    Menu() {
      MenuItem({ content: '阅读模式' })
        .onClick(() => { this.onToolsMenuAction('reader'); })
      MenuItem({ content: '提取正文' })
        .onClick(() => { this.onToolsMenuAction('extract'); })
      MenuItem({ content: '页面字数统计' })
        .onClick(() => { this.onToolsMenuAction('stats'); })
      MenuItem({ content: '站点安全信息' })
        .onClick(() => { this.onToolsMenuAction('siteinfo'); })
      MenuItem({ content: '文档只读预览' })
        .onClick(() => { this.onToolsMenuAction('doc'); })
      MenuItem({ content: '任务管理器', labelInfo: 'Shift+Esc' })
        .onClick(() => { this.onToolsMenuAction('taskmgr'); })
      MenuItem({ content: this.splitActive ? '退出拆分视图' : '拆分视图（选择网页）' })
        .onClick(() => { this.onToolsMenuAction('split'); })
      MenuItem({ content: '开发者工具' })
        .onClick(() => { this.openFeatureTab('devtools'); })
    }
    .width(230)
    .font({ size: 13 })
  }

  private swapTranslateLangs(): void {
    if (this.translateFromIndex === 0) { return; }
    const old: number = this.translateFromIndex;
    this.translateFromIndex = this.translateToIndex;
    this.translateToIndex = old;
  }

  /** 右上角翻译气泡：语言对 + 翻译整页 / 翻译选中 / 恢复原文 */
  @Builder
  translatePopup() {
    Column({ space: 0 }) {
      Row({ space: 8 }) {
        Select([{ value: TRANSLATION_PROVIDERS[0] }, { value: TRANSLATION_PROVIDERS[1] },
          { value: TRANSLATION_PROVIDERS[2] }, { value: TRANSLATION_PROVIDERS[3] }])
          .value(TRANSLATION_PROVIDERS[this.translateProviderIndex])
          .selected(this.translateProviderIndex)
          .width(190).height(30)
          .onSelect((index: number) => { this.translateProviderIndex = index; })
        Blank()
        Text(Ico.close).fontFamily(Ico.FONT).fontSize(18).fontColor(this.innerUi().TEXT_3)
          .onClick(() => { this.translatePopupVisible = false; })
      }
      .width('100%').padding({ left: 12, right: 12, top: 10, bottom: 4 })

      if (this.translateProviderIndex === 1) {
        Column() {
          Text('智谱 API Key（open.bigmodel.cn 免费申请，glm-4-flash 免费；仅本次会话有效）')
            .fontSize(10).fontColor(this.innerUi().TEXT_3).width('100%')
          TextInput({ text: this.glmApiKey, placeholder: '粘贴你的智谱 API Key' })
                   .placeholderColor(this.innerUi().TEXT_3)
                   .fontColor(this.innerUi().TEXT)
            .fontSize(12).height(32).width('100%')
            .backgroundColor(this.innerUi().SURFACE).border({ width: 1, color: this.innerUi().BORDER, radius: 8 })
            .onChange((v: string) => { this.glmApiKey = v.trim(); })
        }
        .width('100%').padding({ left: 12, right: 12, bottom: 6 })
      }
      if (this.translateProviderIndex === 3) {
        Text(this.mtPackInstalled ? '本地引擎已就绪 · 英译中 · 无需联网' :
          '请先在「设置 → 翻译 → 离线翻译语言包」下载语言包')
          .fontSize(10).fontColor(this.mtPackInstalled ? '#1a7f37' : '#C0392B')
          .width('100%').padding({ left: 12, right: 12, bottom: 6 })
      }

      Row({ space: 8 }) {
        Select([{ value: '自动检测' }, { value: '英语' }, { value: '中文（简体）' }, { value: '日语' },
          { value: '韩语' }, { value: '法语' }, { value: '德语' }, { value: '西班牙语' }, { value: '俄语' }])
          .value(this.translateLangNames[this.translateFromIndex])
          .selected(this.translateFromIndex)
          .width(126).height(30)
          .onSelect((index: number) => { this.translateFromIndex = index; })
        Text(Ico.swap).fontFamily(Ico.FONT).fontSize(16).fontColor(this.innerUi().TEXT_2)
          .onClick(() => { this.swapTranslateLangs(); })
        Select([{ value: '自动检测' }, { value: '英语' }, { value: '中文（简体）' }, { value: '日语' },
          { value: '韩语' }, { value: '法语' }, { value: '德语' }, { value: '西班牙语' }, { value: '俄语' }])
          .value(this.translateLangNames[this.translateToIndex])
          .selected(this.translateToIndex)
          .width(126).height(30)
          .onSelect((index: number) => { this.translateToIndex = index; })
      }
      .width('100%').padding({ left: 12, right: 12, top: 4, bottom: 8 })

      Row({ space: 8 }) {
        Text(Ico.check).fontFamily(Ico.FONT).fontSize(11).fontColor('#FFFFFF').width(15).height(15)
          .borderRadius(3).backgroundColor('#2964D6').textAlign(TextAlign.Center)
        Text('翻译网页：' + this.translateLangNames[this.translateFromIndex] + ' → ' +
          this.translateLangNames[this.translateToIndex])
          .fontSize(12).fontColor(this.innerUi().TEXT)
      }
      .width('100%').padding({ left: 14, right: 12, bottom: 8 })

      Row({ space: 10 }) {
        Text(this.translateBusy ? '翻译中…' : '翻译整页')
          .fontSize(12).fontColor('#FFFFFF').backgroundColor('#2964D6')
          .height(30).borderRadius(15).padding({ left: 16, right: 16 })
          .onClick(() => { this.runTranslatePage(); })
        Text('翻译选中')
          .fontSize(12).fontColor(this.innerUi().ACCENT).backgroundColor(this.innerUi().BG)
          .height(30).borderRadius(15).padding({ left: 16, right: 16 })
          .border({ width: 1, color: this.innerUi().BORDER })
          .onClick(() => { this.runTranslateSelection(); })
        Text('恢复原文').fontSize(12).fontColor(this.innerUi().TEXT_3)
          .onClick(() => { this.restorePageTranslation(); })
      }
      .width('100%').padding({ left: 14, right: 12, top: 4, bottom: 8 })

      if (this.translateResult.length > 0) {
        Text(this.translateResult).fontSize(11).fontColor('#236044').width('100%')
          .padding({ left: 14, right: 12, bottom: 6 })
      }
      if (this.translateError.length > 0) {
        Text(this.translateError).fontSize(11).fontColor('#C0342B').width('100%')
          .padding({ left: 14, right: 12, bottom: 6 })
      }
      Text('服务：' + TRANSLATION_PROVIDERS[this.translateProviderIndex] +
        '（Edge 免鉴权；GLM 需填自己的 Key；MyMemory ≤500 字符）')
        .fontSize(10).fontColor(this.innerUi().TEXT_3).width('100%').padding({ left: 14, right: 12, bottom: 10 })
    }
    .width(390)
    .backgroundColor(this.innerUi().BG)
    .border({ width: 1, color: this.innerUi().BORDER, radius: 12 })
    .shadow({ radius: 18, color: '#3D000000', offsetY: 6 })
    .position({ x: Math.max(8, this.webAreaWidth - 404), y: 8 })
    .zIndex(1240)
    .onClick(() => { /* 吞掉点击 */ })
  }

  private changelogTextOf(entry: ChangeEntry): string {
    let out: string = entry.version + ' ' + entry.title + '（' + entry.date + '）\n';
    for (const item of entry.items) { out += '• ' + item + '\n'; }
    return out;
  }

  private copyChangelog(all: boolean): void {
    let text: string = '';
    if (all) {
      for (const e of CHANGELOG) { text += this.changelogTextOf(e) + '\n'; }
    } else if (CHANGELOG.length > 0) {
      text = this.changelogTextOf(CHANGELOG[0]);
    }
    if (text.length > 0) { this.copyText(text.trimEnd()); }
  }

  /** 内置更新日志页：正文可选中复制，并提供「复制今日 / 复制全部」快捷按钮 */
  @Builder
  changelogPanel() {
    Column() {
      Row() {
        Column({ space: 4 }) {
          Text('更新日志').fontSize(22).fontWeight(FontWeight.Medium).fontColor(this.innerUi().TEXT)
          Text('当前版本：追光浏览器 ' + this.appVersion + ' · 正文可选中复制')
            .fontSize(12).fontColor(this.innerUi().TEXT_3)
        }
        .alignItems(HorizontalAlign.Start).layoutWeight(1)
        Text('复制今日').fontSize(12).fontColor(this.innerUi().ACCENT)
          .backgroundColor(this.innerUi().ACCENT_SOFT).padding({ left: 10, right: 10, top: 6, bottom: 6 })
          .borderRadius(14).margin({ right: 8 })
          .onClick(() => { this.copyChangelog(false); })
        Text('复制全部').fontSize(12).fontColor(this.innerUi().CHIP_TEXT)
          .backgroundColor(this.innerUi().CHIP).padding({ left: 10, right: 10, top: 6, bottom: 6 })
          .borderRadius(14)
          .onClick(() => { this.copyChangelog(true); })
      }
      .width('100%').padding({ left: 28, right: 28, top: 24, bottom: 16 })

      Scroll() {
        Column({ space: 16 }) {
          ForEach(CHANGELOG, (entry: ChangeEntry) => {
            Column({ space: 10 }) {
              Row() {
                Text(entry.version).fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.innerUi().ACCENT)
                  .copyOption(CopyOptions.LocalDevice)
                Blank()
                Text(entry.date).fontSize(12).fontColor(this.innerUi().TEXT_3)
                  .copyOption(CopyOptions.LocalDevice)
              }
              .width('100%')
              Text(entry.title).fontSize(17).fontWeight(FontWeight.Medium).fontColor(this.innerUi().TEXT)
                .width('100%').copyOption(CopyOptions.LocalDevice)
              Column({ space: 7 }) {
                ForEach(entry.items, (item: string, idx: number) => {
                  Row({ space: 8 }) {
                    Text('•').fontSize(14).fontColor(this.innerUi().ACCENT).width(10)
                    Text(item).fontSize(14).fontColor(this.innerUi().CHIP_TEXT).lineHeight(22).layoutWeight(1)
                      .copyOption(CopyOptions.LocalDevice)
                  }
                  .width('100%').alignItems(VerticalAlign.Top)
                }, (item: string, idx: number) => idx.toString())
              }
              .width('100%')
            }
            .width('100%').padding({ left: 20, right: 20, top: 18, bottom: 18 })
            .backgroundColor(this.innerUi().BG)
            .border({ width: 1, color: this.innerUi().BORDER, radius: 12 })
          }, (entry: ChangeEntry) => entry.version)
        }
        .width('100%').padding({ left: 28, right: 28, top: 4, bottom: 40 })
        .alignItems(HorizontalAlign.Start)
      }
      .width('100%').layoutWeight(1)
      .scrollable(ScrollDirection.Vertical)
      .edgeEffect(EdgeEffect.Spring)
    }
    .width('100%').height('100%').backgroundColor(this.innerUi().SURFACE)
  }

  @Builder
  toolsPanel() {
    Column() {
      Scroll() {
        Column() {
          Text('阅读').fontSize(13).fontColor(this.innerUi().ACCENT).margin({ left: 16, top: 12, bottom: 4 })
          Row() {
            Column({ space: 2 }) {
              Text(this.readerModeOn ? '关闭阅读模式' : '开启阅读模式').fontSize(14).fontColor(this.innerUi().TEXT)
              Text('隐藏干扰元素、放大字号、限宽排版').fontSize(11).fontColor(this.innerUi().TEXT_3)
            }
            .layoutWeight(1).alignItems(HorizontalAlign.Start)
            Toggle({ type: ToggleType.Switch, isOn: this.readerModeOn })
              .onChange(() => { this.toggleReaderMode(); })
          }
          .width('100%').padding({ left: 16, right: 16, top: 10, bottom: 10 })
          Row() {
            Text('提取正文阅读').fontSize(14)
            Blank()
            Text('提取 ›').fontSize(12).fontColor(this.innerUi().ACCENT).onClick(() => { this.extractArticle(); })
          }
          .width('100%').padding({ left: 16, right: 16, top: 4, bottom: 10 })
          Row() {
            Text('页面字数统计').fontSize(14)
            Blank()
            Text('统计 ›').fontSize(12).fontColor(this.innerUi().ACCENT).onClick(() => { this.showPageStats(); })
          }
          .width('100%').padding({ left: 16, right: 16, top: 4, bottom: 10 })

          Text('翻译').fontSize(13).fontColor(this.innerUi().ACCENT).margin({ left: 16, top: 12, bottom: 4 })
          Row({ space: 8 }) {
            Text('目标语言').fontSize(13)
            Blank()
            ForEach(TRANSLATE_LANGS, (lang: string) => {
              Text(langName(lang))
                .fontSize(11)
                .fontColor(this.translateLang === lang ? Color.White : this.innerUi().CHIP_TEXT)
                .backgroundColor(this.translateLang === lang ? '#2964D6' : this.innerUi().CHIP)
                .padding({ left: 8, right: 8, top: 5, bottom: 5 }).borderRadius(12)
                .onClick(() => { this.translateLang = lang; })
            }, (lang: string) => lang)
          }
          .width('100%').padding({ left: 16, right: 16, top: 8, bottom: 8 })
          Row({ space: 10 }) {
            Button('翻译整页').height(34).fontSize(12).layoutWeight(1).onClick(() => { this.runTranslatePage(); })
            Button('翻译选中').height(34).fontSize(12).layoutWeight(1).onClick(() => { this.runTranslateSelection(); })
          }
          .width('100%').padding({ left: 16, right: 16, bottom: 10 })

          Text('文档只读预览').fontSize(13).fontColor(this.innerUi().ACCENT).margin({ left: 16, top: 12, bottom: 4 })
          Text('点下方按钮从设备选择 PDF 或文本：PDF 在浏览器内直接阅读，文本类只读展示。也可输入在线 PDF 网址（需联网）。')
            .fontSize(11).fontColor(this.innerUi().TEXT_3).padding({ left: 16, right: 16, bottom: 8 })
          Row({ space: 10 }) {
            Button('选择本地文档打开').height(34).fontSize(12).layoutWeight(1)
              .onClick(() => { this.openLocalDocument(); })
          }
          .width('100%').padding({ left: 16, right: 16, bottom: 8 })
          TextInput({ text: this.docInput, placeholder: 'https://example.com/report.pdf' })
                 .placeholderColor(this.innerUi().TEXT_3)
                 .fontColor(this.innerUi().TEXT)
            .height(38).fontSize(13)
            .backgroundColor(this.innerUi().SURFACE)
            .border({ width: 1, color: this.innerUi().BORDER, radius: 8 })
            .margin({ left: 16, right: 16, bottom: 8 })
            .onChange((value: string) => { this.docInput = value; })
            .onSubmit(() => { this.openDoc(this.docInput); })
          Row({ space: 10 }) {
            Button('预览文档').height(34).fontSize(12).layoutWeight(1).onClick(() => { this.openDoc(this.docInput); })
            Button('预览当前链接').height(34).fontSize(12).layoutWeight(1).onClick(() => { this.previewCurrentAsDoc(); })
          }
          .width('100%').padding({ left: 16, right: 16, bottom: 10 })

          Text('分享与其他').fontSize(13).fontColor(this.innerUi().ACCENT).margin({ left: 16, top: 12, bottom: 4 })
          Row() {
            Text('当前网址生成二维码').fontSize(14)
            Blank()
            Text('生成 ›').fontSize(12).fontColor(this.innerUi().ACCENT).onClick(() => { this.openQrForCurrent(); })
          }
          .width('100%').padding({ left: 16, right: 16, top: 10, bottom: 8 })
          Row() {
            Text('站点安全信息').fontSize(14)
            Blank()
            Text('查看 ›').fontSize(12).fontColor(this.innerUi().ACCENT).onClick(() => { this.showSiteInfo(); })
          }
          .width('100%').padding({ left: 16, right: 16, top: 4, bottom: 8 })
          Row() {
            Text('打印友好样式').fontSize(14)
            Blank()
            Text('应用 ›').fontSize(12).fontColor(this.innerUi().ACCENT).onClick(() => { this.printPage(); })
          }
          .width('100%').padding({ left: 16, right: 16, top: 4, bottom: 24 })
        }
      }
      .width('100%')
    }
    .width('100%').height('100%').backgroundColor(this.innerUi().BG)
  }

  @Builder
  readerPanel() {
    Column() {
      Row() {
        Text('正文阅读').fontSize(17).fontWeight(FontWeight.Medium)
        Blank()
        Text('关闭').fontSize(13).fontColor(this.innerUi().ACCENT).onClick(() => { this.panel = 'none'; })
      }
      .width('100%').padding({ left: 16, right: 16, top: 14, bottom: 12 })
      Scroll() {
        Text(this.articleText).fontSize(16).fontColor(this.innerUi().TEXT).lineHeight(28)
          .padding({ left: 20, right: 20, bottom: 30 })
      }
      .width('100%').layoutWeight(1)
    }
    .width('100%').height('100%').backgroundColor(this.innerUi().BG)
  }

  @Builder
  siteInfoPanel() {
    Column() {
      Row() {
        Text('站点信息').fontSize(17).fontWeight(FontWeight.Medium)
        Blank()
        Text('关闭').fontSize(13).fontColor(this.innerUi().ACCENT).onClick(() => { this.panel = 'none'; })
      }
      .width('100%').padding({ left: 16, right: 16, top: 14, bottom: 16 })
      Column({ space: 16 }) {
        Column({ space: 4 }) {
          Text('域名').fontSize(11).fontColor(this.innerUi().TEXT_3)
          Text(this.siteInfo.host).fontSize(18).fontColor(this.innerUi().TEXT)
        }
        Column({ space: 4 }) {
          Text('连接安全性').fontSize(11).fontColor(this.innerUi().TEXT_3)
          Row({ space: 8 }) {
            Text(this.siteInfo.secure ? '🔒 HTTPS 安全连接' : '⚠ HTTP 非安全连接')
              .fontSize(14).fontColor(this.siteInfo.secure ? '#1D9E75' : '#D32F2F')
          }
        }
        Column({ space: 4 }) {
          Text('协议').fontSize(11).fontColor(this.innerUi().TEXT_3)
          Text(this.siteInfo.scheme.toUpperCase()).fontSize(14).fontColor(this.innerUi().TEXT)
        }
        Column({ space: 4 }) {
          Text('页面标题').fontSize(11).fontColor(this.innerUi().TEXT_3)
          Text(this.siteInfo.title).fontSize(14).fontColor(this.innerUi().TEXT).maxLines(3)
        }
      }
      .width('100%').padding({ left: 20, right: 20 })
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%').height('100%').backgroundColor(this.innerUi().BG)
  }

  /** Chrome 地址栏左侧「查看站点信息」快速管理气泡（PageInfoView） */
  @Builder
  siteInfoBubble() {
    Column() {
      Row({ space: 10 }) {
        Text(this.siteInfo.secure ? Ico.shield : Ico.unlock)
          .fontFamily(Ico.FONT).fontSize(18)
          .fontColor(this.siteInfo.secure ? '#1D9E75' : '#D32F2F')
        Column({ space: 3 }) {
          Text(this.siteInfo.host.length > 0 ? this.siteInfo.host : '当前标签页')
            .fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.innerUi().TEXT)
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(this.siteInfo.secure ? '连接是安全的' : '不安全连接')
            .fontSize(11).fontColor(this.siteInfo.secure ? '#1D9E75' : '#D32F2F')
        }
        .layoutWeight(1).alignItems(HorizontalAlign.Start)
      }
      .width('100%').padding({ left: 8, right: 8, top: 4, bottom: 12 })

      Divider().color(this.innerUi().DIVIDER)

      Row({ space: 10 }) {
        Text(Ico.cookie).fontFamily(Ico.FONT).fontSize(15).fontColor(this.innerUi().TEXT_2).width(20)
        Text('Cookie 和网站数据').fontSize(13).fontColor(this.innerUi().TEXT).layoutWeight(1)
        Text('›').fontSize(14).fontColor(this.innerUi().TEXT_3)
      }
      .width('100%').padding({ left: 8, right: 8, top: 11, bottom: 11 })
      .borderRadius(6)
      .onHover((v: boolean) => { this.hoverTip = v ? 'Cookie 和网站数据' : ''; })
      .onClick(() => { this.openSiteInfoCookiePage(); })

      Row({ space: 10 }) {
        Text(Ico.sliders).fontFamily(Ico.FONT).fontSize(15).fontColor(this.innerUi().TEXT_2).width(20)
        Text('网站设置').fontSize(13).fontColor(this.innerUi().TEXT).layoutWeight(1)
        Text('›').fontSize(14).fontColor(this.innerUi().TEXT_3)
      }
      .width('100%').padding({ left: 8, right: 8, top: 11, bottom: 11 })
      .borderRadius(6)
      .onClick(() => { this.openSiteSettingsForCurrent(); })

      Row({ space: 10 }) {
        Text(Ico.info).fontFamily(Ico.FONT).fontSize(15).fontColor(this.innerUi().TEXT_2).width(20)
        Text('站点安全信息').fontSize(13).fontColor(this.innerUi().TEXT).layoutWeight(1)
        Text('›').fontSize(14).fontColor(this.innerUi().TEXT_3)
      }
      .width('100%').padding({ left: 8, right: 8, top: 11, bottom: 11 })
      .borderRadius(6)
      .onClick(() => { this.showSiteInfo(); })
    }
    .width(290).padding(12)
    .backgroundColor(this.innerUi().BG)
    .border({ width: 1, color: this.innerUi().BORDER, radius: 10 })
    .shadow({ radius: 14, color: '#33000000', offsetY: 3 })
    .hitTestBehavior(HitTestMode.Default)
    .position({
      x: this.settings.verticalTabs ? (this.settings.foldedVerticalTabs ? 60 : 208) : 88,
      y: 88
    })
    .zIndex(1276)
  }

  /** Chrome PageInfo →「Cookie 和网站数据」二级面板（展开而非删除） */
  @Builder
  siteInfoCookieBubble() {
    Column() {
      Row({ space: 10 }) {
        Column() {
          Text(Ico.back).fontFamily(Ico.FONT).fontSize(16).fontColor(this.innerUi().ACCENT)
        }
        .width(28).height(28).borderRadius(14).backgroundColor(this.innerUi().CHIP)
        .justifyContent(FlexAlign.Center)
        .onClick(() => { this.siteInfoCookieVisible = false; })
        Column({ space: 2 }) {
          Text('Cookie 和网站数据').fontSize(15).fontWeight(FontWeight.Medium)
            .fontColor(this.innerUi().TEXT).maxLines(1)
          Text(this.siteInfo.host).fontSize(11).fontColor(this.innerUi().TEXT_3)
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .layoutWeight(1).alignItems(HorizontalAlign.Start)
        Text(Ico.close).fontFamily(Ico.FONT).fontSize(14).fontColor(this.innerUi().TEXT_2)
          .width(24).height(24).textAlign(TextAlign.Center)
          .onClick(() => { this.closeSiteInfoBubble(); })
      }
      .width('100%').padding({ left: 4, right: 4, top: 2, bottom: 10 })

      Divider().color(this.innerUi().DIVIDER)

      Column({ space: 10 }) {
        Text('网站会使用 Cookie 和其他数据来记住您，以便帮您登录或向您展示个性化广告等。' +
          '如需管理所有网站的 Cookie，请前往设置。')
          .fontSize(12).fontColor(this.innerUi().TEXT_2).width('100%')
          .onClick(() => {
            this.closeSiteInfoBubble();
            this.settingsSection = 'privacy';
            this.openFeatureTab('settings');
          })
        Text('网站无法正常运行？')
          .fontSize(12).fontWeight(FontWeight.Medium).fontColor(this.innerUi().TEXT).width('100%')
        Text('请尝试允许使用第三方 Cookie。虽然这会降低浏览保护力度，但更有助于确保网站功能按预期正常运行。')
          .fontSize(12).fontColor(this.innerUi().TEXT_2).width('100%')
      }
      .width('100%').padding({ top: 14, bottom: 12 })
      .alignItems(HorizontalAlign.Start)

      Row({ space: 10 }) {
        Text(Ico.cookie).fontFamily(Ico.FONT).fontSize(16).fontColor(this.innerUi().TEXT_2).width(22)
        Column({ space: 2 }) {
          Text('第三方 Cookie').fontSize(13).fontColor(this.innerUi().TEXT)
          Text(this.settings.thirdPartyCookiesBlocked ? '已屏蔽' : '已允许')
            .fontSize(11).fontColor(this.innerUi().TEXT_3)
        }
        .layoutWeight(1).alignItems(HorizontalAlign.Start)
        Toggle({ type: ToggleType.Switch, isOn: !this.settings.thirdPartyCookiesBlocked })
          .onChange((v: boolean) => {
            this.settings.thirdPartyCookiesBlocked = !v;
            this.applySettings();
          })
      }
      .width('100%').padding({ left: 4, right: 4, top: 10, bottom: 10 })

      Divider().color(this.innerUi().DIVIDER)

      Row({ space: 10 }) {
        Text(Ico.globe).fontFamily(Ico.FONT).fontSize(16).fontColor(this.innerUi().TEXT_2).width(22)
        Column({ space: 2 }) {
          Text('管理设备端网站数据').fontSize(13).fontColor(this.innerUi().TEXT)
          Text('已允许 ' + this.siteDataOrigins.length.toString() + ' 个网站')
            .fontSize(11).fontColor(this.innerUi().TEXT_3)
        }
        .layoutWeight(1).alignItems(HorizontalAlign.Start)
        Text('↗').fontSize(15).fontColor(this.innerUi().TEXT_3)
      }
      .width('100%').padding({ left: 4, right: 4, top: 11, bottom: 11 })
      .borderRadius(6)
      .onClick(() => {
        this.siteInfoCookieVisible = false;
        this.siteDataManageVisible = true;
        this.syncSiteDataOrigins();
      })
    }
    .width(340).padding(14)
    .backgroundColor(this.innerUi().BG)
    .border({ width: 1, color: this.innerUi().BORDER, radius: 10 })
    .shadow({ radius: 14, color: '#33000000', offsetY: 3 })
    .hitTestBehavior(HitTestMode.Default)
    .position({
      x: this.settings.verticalTabs ? (this.settings.foldedVerticalTabs ? 60 : 208) : 88,
      y: 88
    })
    .zIndex(1276)
  }

  /** Chrome「管理设备端网站数据」：列出真实留存站点并可按站点删除 */
  @Builder
  siteDataManageBubble() {
    Column() {
      Row({ space: 10 }) {
        Column() {
          Text(Ico.back).fontFamily(Ico.FONT).fontSize(16).fontColor(this.innerUi().ACCENT)
        }
        .width(28).height(28).borderRadius(14).backgroundColor(this.innerUi().CHIP)
        .justifyContent(FlexAlign.Center)
        .onClick(() => { this.siteDataManageVisible = false; this.siteInfoCookieVisible = true; })
        Column({ space: 2 }) {
          Text('管理设备端网站数据').fontSize(15).fontWeight(FontWeight.Medium)
            .fontColor(this.innerUi().TEXT).maxLines(1)
          Text('已允许 ' + this.siteDataOrigins.length.toString() + ' 个网站')
            .fontSize(11).fontColor(this.innerUi().TEXT_3)
        }
        .layoutWeight(1).alignItems(HorizontalAlign.Start)
        Text(Ico.close).fontFamily(Ico.FONT).fontSize(14).fontColor(this.innerUi().TEXT_2)
          .width(24).height(24).textAlign(TextAlign.Center)
          .onClick(() => { this.closeSiteInfoBubble(); })
      }
      .width('100%').padding({ left: 4, right: 4, top: 2, bottom: 10 })

      Divider().color(this.innerUi().DIVIDER)

      if (this.siteDataOrigins.length === 0) {
        Text('暂无设备端网站数据').fontSize(12).fontColor(this.innerUi().TEXT_3)
          .width('100%').padding({ top: 24, bottom: 24 }).textAlign(TextAlign.Center)
      } else {
        Scroll() {
          Column() {
            ForEach(this.siteDataOrigins, (o: string) => {
              Row({ space: 8 }) {
                Text(o).fontSize(12).fontColor(this.innerUi().TEXT).layoutWeight(1)
                  .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
                Text('删除').fontSize(12).fontColor('#D32F2F')
                  .onClick(() => { this.removeSiteDataOrigin(o); })
              }
              .width('100%').padding({ top: 9, bottom: 9 })
              .border({ width: { bottom: 1 }, color: this.innerUi().DIVIDER })
            }, (o: string) => o)
          }
          .width('100%')
        }
        .width('100%').height(220)
      }

      Divider().color(this.innerUi().DIVIDER)

      Row({ space: 12 }) {
        Text('全部删除').fontSize(12).fontColor('#D32F2F')
          .onClick(() => { this.clearAllSiteDataOrigins(); })
        Text('完成').fontSize(12).fontColor(this.innerUi().ACCENT).layoutWeight(1)
          .textAlign(TextAlign.End)
          .onClick(() => { this.closeSiteInfoBubble(); })
      }
      .width('100%').padding({ left: 4, right: 4, top: 10, bottom: 2 })
    }
    .width(340).padding(14)
    .backgroundColor(this.innerUi().BG)
    .border({ width: 1, color: this.innerUi().BORDER, radius: 10 })
    .shadow({ radius: 14, color: '#33000000', offsetY: 3 })
    .hitTestBehavior(HitTestMode.Default)
    .position({
      x: this.settings.verticalTabs ? (this.settings.foldedVerticalTabs ? 60 : 208) : 88,
      y: 88
    })
    .zIndex(1276)
  }

  /** Chrome 式「删除浏览数据」对话框：时间范围 + 数据类型勾选，原生菜单不改动 */
  @Builder
  clearBrowsingDataDialog() {
    Stack() {
      // 纯遮罩才用 Block：点对话框外部关闭，卡片子节点命中后不穿透
      Column()
        .width('100%').height('100%')
        .backgroundColor('#66000000')
        .hitTestBehavior(HitTestMode.Block)
        .onClick(() => { this.clearDataDialogVisible = false; })
      Column() {
        Column({ space: 10 }) {
          Text('删除浏览数据').fontSize(18).fontWeight(FontWeight.Medium).fontColor(this.innerUi().TEXT)
          Row({ space: 10 }) {
            Text('时间范围').fontSize(13).fontColor(this.innerUi().TEXT).layoutWeight(1)
            Select([
              { value: '过去 15 分钟' }, { value: '过去 1 小时' }, { value: '过去 24 小时' },
              { value: '过去 7 天' }, { value: '全部时间' }
            ])
              .value(this.clearRangeLabel())
              .selected(this.clearRangeIndex)
              .onSelect((index: number, _value: string) => { this.clearRangeIndex = index; })
              .font({ size: 12 }).fontColor(this.innerUi().TEXT)
              .backgroundColor(this.innerUi().CHIP)
              .optionBgColor(this.innerUi().BG).optionFontColor(this.innerUi().TEXT)
              .menuBackgroundColor(this.innerUi().BG)
              .width(140).height(32)
          }
          .width('100%')
        }
        .width('100%').padding({ left: 20, right: 20, top: 18, bottom: 10 })

        Scroll() {
          Column({ space: 12 }) {
            Row({ space: 12 }) {
              Checkbox({ name: 'clearHistory' }).select(this.clearHistoryChecked)
                .onChange((v: boolean) => { this.clearHistoryChecked = v; })
              Column({ space: 2 }) {
                Text('浏览记录').fontSize(13).fontColor(this.innerUi().TEXT)
                Text('访问过的网页与输入过的搜索词').fontSize(10).fontColor(this.innerUi().TEXT_3)
              }
              .layoutWeight(1).alignItems(HorizontalAlign.Start)
            }
            .width('100%')

            Row({ space: 12 }) {
              Checkbox({ name: 'clearCookies' }).select(this.clearCookiesChecked)
                .onChange((v: boolean) => { this.clearCookiesChecked = v; })
              Column({ space: 2 }) {
                Text('Cookie 及其他网站数据').fontSize(13).fontColor(this.innerUi().TEXT)
                Text('站点登录状态与 Cookie（受平台限制按全量清除）').fontSize(10).fontColor(this.innerUi().TEXT_3)
              }
              .layoutWeight(1).alignItems(HorizontalAlign.Start)
            }
            .width('100%')

            Row({ space: 12 }) {
              Checkbox({ name: 'clearCache' }).select(this.clearCacheChecked)
                .onChange((v: boolean) => { this.clearCacheChecked = v; })
              Column({ space: 2 }) {
                Text('缓存的图片和文件').fontSize(13).fontColor(this.innerUi().TEXT)
                Text('已缓存的网页资源（受平台限制按全量清除）').fontSize(10).fontColor(this.innerUi().TEXT_3)
              }
              .layoutWeight(1).alignItems(HorizontalAlign.Start)
            }
            .width('100%')

            Row({ space: 12 }) {
              Checkbox({ name: 'clearDownloads' }).select(this.clearDownloadsChecked)
                .onChange((v: boolean) => { this.clearDownloadsChecked = v; })
              Column({ space: 2 }) {
                Text('下载记录').fontSize(13).fontColor(this.innerUi().TEXT)
                Text('仅清除下载列表，不删除已保存的文件').fontSize(10).fontColor(this.innerUi().TEXT_3)
              }
              .layoutWeight(1).alignItems(HorizontalAlign.Start)
            }
            .width('100%')

            if (this.clearDataMoreExpanded) {
              Row({ space: 12 }) {
                Checkbox({ name: 'clearPasswords' }).select(this.clearPasswordsChecked)
                  .onChange((v: boolean) => { this.clearPasswordsChecked = v; })
                Text('已保存密码').fontSize(13).fontColor(this.innerUi().TEXT).layoutWeight(1)
              }
              .width('100%')
              Row({ space: 12 }) {
                Checkbox({ name: 'clearFormData' }).select(this.clearFormDataChecked)
                  .onChange((v: boolean) => { this.clearFormDataChecked = v; })
                Text('自动填充表单数据（含非密码表单记忆）').fontSize(13)
                  .fontColor(this.innerUi().TEXT).layoutWeight(1)
              }
              .width('100%')
              Row({ space: 12 }) {
                Checkbox({ name: 'clearSiteSettings' }).select(this.clearSiteSettingsChecked)
                  .onChange((v: boolean) => { this.clearSiteSettingsChecked = v; })
                Text('站点设置与权限').fontSize(13).fontColor(this.innerUi().TEXT).layoutWeight(1)
              }
              .width('100%')
            }

            Text(this.clearDataMoreExpanded ? '收起 ▲' : '展开更多数据类型 ▼')
              .fontSize(12).fontColor(this.innerUi().ACCENT)
              .onClick(() => { this.clearDataMoreExpanded = !this.clearDataMoreExpanded; })
            Text('浏览记录与下载记录按所选时间范围清理；Cookie、缓存与站点设置受 ArkWeb 平台接口限制按全量清理。')
              .fontSize(10).fontColor(this.innerUi().TEXT_3).lineHeight(16)
          }
          .width('100%')
        }
        .width('100%').layoutWeight(1)

        Row({ space: 12 }) {
          Blank()
          Button('取消').height(34).fontSize(13).backgroundColor(this.innerUi().CHIP)
            .fontColor(this.innerUi().CHIP_TEXT).borderRadius(17)
            .onClick(() => { this.clearDataDialogVisible = false; })
          Button('删除数据').height(34).fontSize(13).backgroundColor(Ui.ACCENT)
            .fontColor('#FFFFFF').borderRadius(17)
            .onClick(() => { this.executeClearBrowsingData(); })
        }
        .width('100%').padding({ top: 12, bottom: 16 })
      }
      .width(460).constraintSize({ maxHeight: '85%' })
      .padding({ left: 4, right: 4 })
      .backgroundColor(this.innerUi().BG)
      .border({ width: 1, color: this.innerUi().BORDER, radius: 14 })
      .shadow({ radius: 20, color: '#44000000', offsetY: 6 })
      .hitTestBehavior(HitTestMode.Default)
    }
    .width('100%').height('100%')
    .position({ x: 0, y: 0 })
    .zIndex(2050)
  }
}
