/**
 * 用户脚本持久化：基于 @ohos.data.preferences，和浏览器设置共用同一份 Preferences 文件。
 * 脚本列表以 JSON 字符串整体存取，读写简单，条数量级（几十条）足够。
 */
import preferences from '@ohos.data.preferences';
import common from '@ohos.app.ability.common';
import { UserScript } from '../model/BrowserModels';

const PREF_NAME: string = 'kaihong_browser_prefs';
const KEY_SCRIPTS: string = 'user_scripts';
const KEY_POLYFILL: string = 'scripts_polyfill_enabled';

export class ScriptStore {
  private pref: preferences.Preferences | undefined = undefined;

  /** 与 BrowserStore 共用同名 Preferences，需在 context 就绪后调用 */
  async init(context: common.Context): Promise<void> {
    try {
      this.pref = await preferences.getPreferences(context, PREF_NAME);
    } catch (err) {
      console.error(`[ScriptStore] init failed: ${JSON.stringify(err)}`);
    }
  }

  private async save(key: string, value: string): Promise<void> {
    if (!this.pref) { return; }
    try {
      await this.pref.put(key, value);
      await this.pref.flush();
    } catch (err) {
      console.error(`[ScriptStore] save ${key} failed: ${JSON.stringify(err)}`);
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

  async list(): Promise<UserScript[]> {
    const raw: string = await this.load(KEY_SCRIPTS, '[]');
    try {
      const parsed: UserScript[] = JSON.parse(raw) as UserScript[];
      return parsed;
    } catch (err) {
      return [];
    }
  }

  async saveAll(list: UserScript[]): Promise<void> {
    await this.save(KEY_SCRIPTS, JSON.stringify(list));
  }

  async add(script: UserScript): Promise<void> {
    const list: UserScript[] = await this.list();
    list.push(script);
    await this.saveAll(list);
  }

  async update(script: UserScript): Promise<void> {
    const list: UserScript[] = await this.list();
    const next: UserScript[] = [];
    for (const s of list) {
      if (s.id === script.id) {
        next.push(script);
      } else {
        next.push(s);
      }
    }
    await this.saveAll(next);
  }

  async remove(id: string): Promise<void> {
    const list: UserScript[] = await this.list();
    const next: UserScript[] = list.filter((s: UserScript) => s.id !== id);
    await this.saveAll(next);
  }

  async setPolyfill(enabled: boolean): Promise<void> {
    await this.save(KEY_POLYFILL, enabled ? '1' : '0');
  }

  async isPolyfillEnabled(): Promise<boolean> {
    const v: string = await this.load(KEY_POLYFILL, '1');
    return v !== '0';
  }

  /** 导出为 JSON 文本，便于用户备份/迁移 */
  async exportJson(): Promise<string> {
    const list: UserScript[] = await this.list();
    return JSON.stringify(list);
  }

  /**
   * 从 JSON 文本导入。接受两种格式：
   * 1) 本应用导出的 UserScript 数组
   * 2) 极简油猴对象数组（至少含 name 与 code，match 可选）
   * 返回成功导入的条数。
   */
  async importJson(text: string): Promise<number> {
    let parsed: UserScript[] = [];
    try {
      parsed = JSON.parse(text) as UserScript[];
    } catch (err) {
      return 0;
    }
    if (!Array.isArray(parsed)) { return 0; }
    const list: UserScript[] = await this.list();
    let added: number = 0;
    for (const item of parsed) {
      if (!item || typeof item.code !== 'string' || item.code.length === 0) { continue; }
      const script: UserScript = {
        id: (typeof item.id === 'string' && item.id.length > 0) ? item.id : 'imp' + Date.now().toString() + added.toString(),
        name: (typeof item.name === 'string' && item.name.length > 0) ? item.name : '导入脚本 ' + (added + 1).toString(),
        description: typeof item.description === 'string' ? item.description : '',
        match: typeof item.match === 'string' && item.match.length > 0 ? item.match : '*',
        code: item.code,
        enabled: item.enabled !== false,
        runAt: typeof item.runAt === 'string' ? item.runAt : 'document_end'
      };
      // 去重：同名同代码视为重复
      const dup: boolean = list.some((s: UserScript) => s.name === script.name && s.code === script.code);
      if (!dup) {
        list.push(script);
        added++;
      }
    }
    if (added > 0) {
      await this.saveAll(list);
    }
    return added;
  }
}
