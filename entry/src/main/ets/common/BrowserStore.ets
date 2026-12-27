/**
 * 持久化存储：书签、历史、设置。
 * 使用 @ohos.data.preferences，键对应的值为 JSON 字符串。
 * 无痕模式下不写入历史。
 */
import preferences from '@ohos.data.preferences';
import common from '@ohos.app.ability.common';
import { Bookmark, BookmarkNode, HistoryEntry, BrowserSettings, DEFAULT_SETTINGS, mergeSettings, DownloadRecord, QuickSite, QUICK_SITES, FormSuggestion, titleFromUrl } from '../model/BrowserModels';

const PREF_NAME: string = 'kaihong_browser_prefs';
const KEY_BOOKMARKS: string = 'bookmarks';
const KEY_BOOKMARK_TREE: string = 'bookmark_tree';
const KEY_HISTORY: string = 'history';
const KEY_SETTINGS: string = 'settings';
const KEY_SESSION: string = 'session';
const KEY_DOWNLOADS: string = 'downloads';
const KEY_CUSTOM_RULES: string = 'custom_filter_rules';
const KEY_QUICK_SITES: string = 'quick_sites';
const KEY_SITE_PERMISSIONS: string = 'site_permissions';
const KEY_SITE_CONTENT_SETTINGS: string = 'site_content_settings';
const KEY_FORM_SUGGESTIONS: string = 'form_suggestions';
const KEY_NEVER_SAVE_PASSWORD_ORIGINS: string = 'never_save_password_origins';
const KEY_SITE_ICONS: string = 'site_icons';
const MAX_HISTORY: number = 200;
const MAX_DOWNLOADS: number = 100;
const MAX_SITE_ICONS: number = 300;

/** 站点权限记忆条目：key = origin|资源类型，allow = 用户选择 */
interface SitePermissionRecord {
  key: string;
  allow: boolean;
}

/** 站点内容设置（对齐 Chromium ContentSetting：allow / ask / block） */
interface SiteContentSettingRecord {
  key: string;
  state: string;
}

/**
 * 站点大图标记录（对齐 Chromium IconCache：优先 touch icon / 大图标 URL，
 * 再回退网页回调的 favicon 位图；size 用于区分是否需要内边距，避免小图标被放大铺满）。
 */
export interface SiteIconInfo {
  url: string;
  size: number;
  large: boolean;
}

function collectBookmarkLinks(list: BookmarkNode[], out: Bookmark[]): void {
  for (const node of list) {
    if (node.kind === 'link') {
      out.push({ title: node.name, url: node.url });
    } else {
      collectBookmarkLinks(node.children, out);
    }
  }
}

export class BrowserStore {
  private pref: preferences.Preferences | undefined = undefined;

  /** 必须在 UIAbility 的 context 上调用一次 */
  async init(context: common.Context): Promise<void> {
    try {
      this.pref = await preferences.getPreferences(context, PREF_NAME);
    } catch (err) {
      console.error(`[BrowserStore] init failed: ${JSON.stringify(err)}`);
    }
  }

  private async save(key: string, value: string): Promise<void> {
    if (!this.pref) { return; }
    try {
      await this.pref.put(key, value);
      await this.pref.flush();
    } catch (err) {
      console.error(`[BrowserStore] save ${key} failed: ${JSON.stringify(err)}`);
    }
  }

  private async load(key: string, fallback: string): Promise<string> {
    if (!this.pref) { return fallback; }
    try {
      return await this.pref.get(key, fallback) as string;
    } catch (err) {
      return fallback;
    }
  }

  // ---------- 书签 ----------
  async getBookmarks(): Promise<Bookmark[]> {
    const raw: string = await this.load(KEY_BOOKMARKS, '[]');
    try {
      return JSON.parse(raw) as Bookmark[];
    } catch (err) {
      return [];
    }
  }

  async addBookmark(item: Bookmark): Promise<void> {
    const list: Bookmark[] = await this.getBookmarks();
    const existed: boolean = list.some((b: Bookmark) => b.url === item.url);
    if (!existed) {
      list.push(item);
      await this.save(KEY_BOOKMARKS, JSON.stringify(list));
    }
  }

  async removeBookmark(url: string): Promise<void> {
    const list: Bookmark[] = await this.getBookmarks();
    const next: Bookmark[] = list.filter((b: Bookmark) => b.url !== url);
    await this.save(KEY_BOOKMARKS, JSON.stringify(next));
  }

  async isBookmarked(url: string): Promise<boolean> {
    const list: Bookmark[] = await this.getBookmarks();
    return list.some((b: Bookmark) => b.url === url);
  }

  // ---------- 树形书签（保留文件夹层级）----------
  /**
   * 读取书签树。首次调用时若发现旧版扁平书签（bookmarks）尚无对应树，
   * 自动迁移到一个「其他书签」文件夹，避免升级后老书签丢失。
   */
  async getBookmarkTree(): Promise<BookmarkNode[]> {
    const rawTree: string = await this.load(KEY_BOOKMARK_TREE, '');
    if (rawTree.length > 0) {
      try {
        return JSON.parse(rawTree) as BookmarkNode[];
      } catch (err) {
        // 解析失败则回退到重建
      }
    }
    // 迁移旧扁平数据
    const flat: Bookmark[] = await this.getBookmarks();
    const roots: BookmarkNode[] = [];
    if (flat.length > 0) {
      const folder: BookmarkNode = {
        id: 'folder_migrated', name: '其他书签', kind: 'folder',
        url: '', children: [], collapsed: false
      };
      for (let i: number = 0; i < flat.length; i++) {
        folder.children.push({
          id: 'migrated_' + i.toString(), name: flat[i].title, kind: 'link',
          url: flat[i].url, children: [], collapsed: false
        });
      }
      roots.push(folder);
      await this.saveBookmarkTree(roots);
    }
    return roots;
  }

  async saveBookmarkTree(tree: BookmarkNode[]): Promise<void> {
    await this.save(KEY_BOOKMARK_TREE, JSON.stringify(tree));
    // 同步扁平索引，供收藏夹栏/去重/自动补全继续沿用旧接口
    await this.save(KEY_BOOKMARKS, JSON.stringify(this.flattenForIndex(tree)));
  }

  private flattenForIndex(tree: BookmarkNode[]): Bookmark[] {
    const out: Bookmark[] = [];
    collectBookmarkLinks(tree, out);
    return out;
  }

  // ---------- 历史 ----------
  async getHistory(): Promise<HistoryEntry[]> {
    const raw: string = await this.load(KEY_HISTORY, '[]');
    try {
      return JSON.parse(raw) as HistoryEntry[];
    } catch (err) {
      return [];
    }
  }

  /** 标题是否只是 URL 派生的临时名（页面真实标题尚未到达） */
  private isDerivedHistoryTitle(title: string, url: string): boolean {
    if (title.length === 0) { return true; }
    const t: string = title.toLowerCase().trim();
    const u: string = url.toLowerCase().trim();
    if (t === u || t === titleFromUrl(url).toLowerCase()) { return true; }
    const stripped: string = u.replace(/^https?:\/\//, '').replace(/^www\./, '').replace(/\/$/, '');
    return t === stripped || t === stripped.replace(/^www\./, '');
  }

  async addHistory(item: HistoryEntry, typed: boolean = false): Promise<void> {
    const list: HistoryEntry[] = await this.getHistory();
    // 去重：同 URL 只保留最新一条；新标题仍是 URL 派生名时保留此前保存过的真实页面标题。
    const prev: HistoryEntry | undefined = list.find((h: HistoryEntry) => h.url === item.url);
    let title: string = item.title;
    if (prev && this.isDerivedHistoryTitle(item.title, item.url) &&
        !this.isDerivedHistoryTitle(prev.title, prev.url)) {
      title = prev.title;
    }
    const entry: HistoryEntry = {
      title: title,
      url: item.url,
      timestamp: item.timestamp,
      visitCount: (prev?.visitCount ?? 0) + 1,
      typedCount: (prev?.typedCount ?? 0) + (typed ? 1 : 0)
    };
    const next: HistoryEntry[] = list.filter((h: HistoryEntry) => h.url !== item.url);
    next.unshift(entry);
    if (next.length > MAX_HISTORY) {
      next.length = MAX_HISTORY;
    }
    await this.save(KEY_HISTORY, JSON.stringify(next));
  }

  /** 页面真实标题晚于 onPageEnd 到达时回填历史记录，联想候选才能显示站点名称而非网址。 */
  async updateHistoryTitle(url: string, title: string): Promise<void> {
    if (url.length === 0 || title.length === 0) { return; }
    const list: HistoryEntry[] = await this.getHistory();
    let changed: boolean = false;
    for (const h of list) {
      if (h.url !== url || h.title === title) { continue; }
      // 不允许把已有的真实页面标题覆盖回 URL 派生名。
      if (this.isDerivedHistoryTitle(title, url) && !this.isDerivedHistoryTitle(h.title, h.url)) {
        continue;
      }
      h.title = title;
      changed = true;
    }
    if (changed) { await this.save(KEY_HISTORY, JSON.stringify(list)); }
  }

  async clearHistory(): Promise<void> {
    await this.save(KEY_HISTORY, '[]');
  }

  /** v2.58：按 url 批量删除历史记录（多选删除 / 右键单条删除共用） */
  async deleteHistoryUrls(urls: string[]): Promise<void> {
    const list: HistoryEntry[] = await this.getHistory();
    const next: HistoryEntry[] = list.filter((h: HistoryEntry) => urls.indexOf(h.url) < 0);
    await this.save(KEY_HISTORY, JSON.stringify(next));
  }

  // ---------- 设置 ----------
  async getSettings(): Promise<BrowserSettings> {
    const raw: string = await this.load(KEY_SETTINGS, JSON.stringify(DEFAULT_SETTINGS));
    try {
      const parsed: BrowserSettings = JSON.parse(raw) as BrowserSettings;
      // 补齐可能缺失的字段（向前兼容）
      return mergeSettings(parsed);
    } catch (err) {
      return mergeSettings(DEFAULT_SETTINGS);
    }
  }

  async saveSettings(settings: BrowserSettings): Promise<void> {
    await this.save(KEY_SETTINGS, JSON.stringify(settings));
  }

  // ---------- 下载记录 ----------
  async getDownloads(): Promise<DownloadRecord[]> {
    const raw: string = await this.load(KEY_DOWNLOADS, '[]');
    try {
      return JSON.parse(raw) as DownloadRecord[];
    } catch (err) {
      return [];
    }
  }

  async addDownload(item: DownloadRecord): Promise<void> {
    const list: DownloadRecord[] = await this.getDownloads();
    list.unshift(item);
    if (list.length > MAX_DOWNLOADS) {
      list.length = MAX_DOWNLOADS;
    }
    await this.save(KEY_DOWNLOADS, JSON.stringify(list));
  }

  async saveHistory(list: HistoryEntry[]): Promise<void> {
    await this.save(KEY_HISTORY, JSON.stringify(list));
  }

  async saveDownloads(list: DownloadRecord[]): Promise<void> {
    await this.save(KEY_DOWNLOADS, JSON.stringify(list));
  }

  async clearDownloads(): Promise<void> {
    await this.save(KEY_DOWNLOADS, '[]');
  }

  async removeDownload(url: string, timestamp: number): Promise<void> {
    const list: DownloadRecord[] = await this.getDownloads();
    const kept: DownloadRecord[] = list.filter((d: DownloadRecord) =>
      !(d.url === url && d.timestamp === timestamp));
    await this.save(KEY_DOWNLOADS, JSON.stringify(kept));
  }

  // ---------- 自定义拦截规则 ----------
  async getCustomRules(): Promise<string[]> {
    const raw: string = await this.load(KEY_CUSTOM_RULES, '[]');
    try {
      return JSON.parse(raw) as string[];
    } catch (err) {
      return [];
    }
  }

  async saveCustomRules(rules: string[]): Promise<void> {
    await this.save(KEY_CUSTOM_RULES, JSON.stringify(rules));
  }

  // ---------- 会话恢复 ----------
  async getSession(): Promise<string[]> {
    const raw: string = await this.load(KEY_SESSION, '[]');
    try {
      return JSON.parse(raw) as string[];
    } catch (err) {
      return [];
    }
  }

  async saveSession(urls: string[]): Promise<void> {
    await this.save(KEY_SESSION, JSON.stringify(urls));
  }

  // ---------- 起始页快捷方式 ----------
  async getQuickSites(): Promise<QuickSite[]> {
    const raw: string = await this.load(KEY_QUICK_SITES, '');
    if (raw.length === 0) { return QUICK_SITES.slice(); }
    try {
      const arr: QuickSite[] = JSON.parse(raw) as QuickSite[];
      return Array.isArray(arr) ? arr : QUICK_SITES.slice();
    } catch (err) {
      return QUICK_SITES.slice();
    }
  }

  async saveQuickSites(sites: QuickSite[]): Promise<void> {
    await this.save(KEY_QUICK_SITES, JSON.stringify(sites));
  }

  // ---------- 站点权限（摄像头/麦克风/传感器等，只询问一次）----------
  async getSitePermissions(): Promise<Map<string, boolean>> {
    const result: Map<string, boolean> = new Map<string, boolean>();
    const raw: string = await this.load(KEY_SITE_PERMISSIONS, '[]');
    try {
      const arr: SitePermissionRecord[] = JSON.parse(raw) as SitePermissionRecord[];
      for (const rec of arr) {
        if (rec && rec.key.length > 0) { result.set(rec.key, rec.allow === true); }
      }
    } catch (err) {
      // 坏数据当作没有记录，下次询问时重建
    }
    return result;
  }

  async saveSitePermissions(map: Map<string, boolean>): Promise<void> {
    const arr: SitePermissionRecord[] = [];
    map.forEach((allow: boolean, key: string) => {
      arr.push({ key: key, allow: allow });
    });
    await this.save(KEY_SITE_PERMISSIONS, JSON.stringify(arr));
  }

  async clearSitePermissions(): Promise<void> {
    await this.save(KEY_SITE_PERMISSIONS, '[]');
  }

  // ---------- 站点内容设置（三档：允许 / 询问 / 屏蔽，对齐 Chromium ContentSetting）----------
  async getSiteContentSettings(): Promise<Map<string, string>> {
    const result: Map<string, string> = new Map<string, string>();
    const raw: string = await this.load(KEY_SITE_CONTENT_SETTINGS, '[]');
    try {
      const arr: SiteContentSettingRecord[] = JSON.parse(raw) as SiteContentSettingRecord[];
      for (const rec of arr) {
        if (rec && rec.key.length > 0 &&
            (rec.state === 'allow' || rec.state === 'ask' || rec.state === 'block')) {
          result.set(rec.key, rec.state);
        }
      }
    } catch (err) {
      // 坏数据当作没有记录
    }
    return result;
  }

  async saveSiteContentSettings(map: Map<string, string>): Promise<void> {
    const arr: SiteContentSettingRecord[] = [];
    map.forEach((state: string, key: string) => {
      arr.push({ key: key, state: state });
    });
    await this.save(KEY_SITE_CONTENT_SETTINGS, JSON.stringify(arr));
  }

  async clearSiteContentSettings(): Promise<void> {
    await this.save(KEY_SITE_CONTENT_SETTINGS, '[]');
  }

  // ---------- Edge 式非密码表单记忆 ----------
  async getFormSuggestions(): Promise<FormSuggestion[]> {
    const raw: string = await this.load(KEY_FORM_SUGGESTIONS, '[]');
    try {
      const arr: FormSuggestion[] = JSON.parse(raw) as FormSuggestion[];
      return Array.isArray(arr) ? arr : [];
    } catch (err) {
      return [];
    }
  }

  async saveFormSuggestions(list: FormSuggestion[]): Promise<void> {
    await this.save(KEY_FORM_SUGGESTIONS, JSON.stringify(list.slice(0, 300)));
  }

  async clearFormSuggestions(): Promise<void> {
    await this.save(KEY_FORM_SUGGESTIONS, '[]');
  }

  // ---------- 「不再提醒保存密码」站点 ----------
  async getNeverSavePasswordOrigins(): Promise<string[]> {
    const raw: string = await this.load(KEY_NEVER_SAVE_PASSWORD_ORIGINS, '[]');
    try {
      const arr: string[] = JSON.parse(raw) as string[];
      return Array.isArray(arr) ? arr : [];
    } catch (err) {
      return [];
    }
  }

  async saveNeverSavePasswordOrigins(origins: string[]): Promise<void> {
    await this.save(KEY_NEVER_SAVE_PASSWORD_ORIGINS, JSON.stringify(origins));
  }

  // ---------- 站点大图标（Chrome 式大图标优先，避免小 favicon 拉满被裁切）----------
  async getSiteIcons(): Promise<Record<string, SiteIconInfo>> {
    const raw: string = await this.load(KEY_SITE_ICONS, '{}');
    try {
      const obj: Record<string, SiteIconInfo> = JSON.parse(raw) as Record<string, SiteIconInfo>;
      return obj && typeof obj === 'object' ? obj : {};
    } catch (err) {
      return {};
    }
  }

  async setSiteIcon(host: string, info: SiteIconInfo): Promise<void> {
    if (host.length === 0 || info.url.length === 0) { return; }
    const map: Record<string, SiteIconInfo> = await this.getSiteIcons();
    const old: SiteIconInfo | undefined = map[host];
    // 只在更优（更大或更大图标标记）时覆盖，防止 16px favicon 盖掉 152px touch icon。
    if (old) {
      const oldScore: number = (old.large ? 1000 : 0) + old.size;
      const newScore: number = (info.large ? 1000 : 0) + info.size;
      if (newScore <= oldScore) { return; }
    }
    map[host] = info;
    // ArkTS 禁 delete：容量超限时用重建 Record 的方式淘汰，优先丢非大图标旧记录。
    let current: Record<string, SiteIconInfo> = map;
    const keys: string[] = Object.keys(map);
    if (keys.length > MAX_SITE_ICONS) {
      let skipSmall: number = keys.length - MAX_SITE_ICONS;
      const trimmed: Record<string, SiteIconInfo> = {};
      for (const k of keys) {
        if (skipSmall > 0 && !map[k].large) { skipSmall--; continue; }
        trimmed[k] = map[k];
      }
      const tKeys: string[] = Object.keys(trimmed);
      if (tKeys.length > MAX_SITE_ICONS) {
        const finalMap: Record<string, SiteIconInfo> = {};
        for (let i: number = tKeys.length - MAX_SITE_ICONS; i < tKeys.length; i++) {
          finalMap[tKeys[i]] = trimmed[tKeys[i]];
        }
        current = finalMap;
      } else {
        current = trimmed;
      }
    }
    await this.save(KEY_SITE_ICONS, JSON.stringify(current));
  }

  async removeSiteIcon(host: string): Promise<void> {
    if (host.length === 0) { return; }
    const map: Record<string, SiteIconInfo> = await this.getSiteIcons();
    if (Object.keys(map).indexOf(host) < 0) { return; }
    const next: Record<string, SiteIconInfo> = {};
    for (const k of Object.keys(map)) {
      if (k !== host) { next[k] = map[k]; }
    }
    await this.save(KEY_SITE_ICONS, JSON.stringify(next));
  }
}
