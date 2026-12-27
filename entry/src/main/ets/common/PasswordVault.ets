/**
 * 密码保险箱：基于 Asset Store Kit (@ohos.security.asset) 安全存储站点凭据。
 * - 密码明文由系统加密存储，非普通 preferences 可比。
 * - 每条资产用 ALIAS = "khpwd|origin|username" 唯一标识。
 * - 站点来源存于 DATA_LABEL_NORMAL_1，用户名存于 DATA_LABEL_NORMAL_2，便于列出。
 * 说明：这是应用自建的密码本，不等同于系统级密码保险箱的跨应用自动填充。
 */
import { asset } from '@kit.AssetStoreKit';
import { util } from '@kit.ArkTS';
import { BusinessError } from '@kit.BasicServicesKit';
import preferences from '@ohos.data.preferences';
import common from '@ohos.app.ability.common';
import { urlOrigin } from '../model/BrowserModels';

export interface Credential {
  origin: string;   // 站点来源，如 https://example.com
  username: string;
  password: string;
  /** 导入时的完整 URL（含路径）。不同路径通常是不同账号，导出往返必须保留，
   *  否则仅凭 origin|username 去重会把同域名下多条记录合并，表现为「导出少了几条」。 */
  url?: string;
}

const PREFIX: string = 'khpwd|';
const PREF_NAME: string = 'kaihong_pwd_vault';
const PREF_KEY: string = 'credentials_json';

export class PasswordVault {
  private encoder: util.TextEncoder = new util.TextEncoder();
  private decoder: util.TextDecoder = new util.TextDecoder();
  private pref: preferences.Preferences | undefined = undefined;

  /** 必须在 UIAbility context 上调用：用于 Asset Store 不可用时的本地兜底存储 */
  async init(context: common.Context): Promise<void> {
    if (this.pref) { return; }
    try {
      this.pref = await preferences.getPreferences(context, PREF_NAME);
    } catch (err) {
      console.error(`[PasswordVault] init preferences failed: ${JSON.stringify(err)}`);
    }
  }

  /** 从 preferences 读取兜底凭据（简单防护：仅本地沙箱文件，非明文外泄） */
  private async readFallback(): Promise<Credential[]> {
    if (!this.pref) { return []; }
    try {
      const raw: string = await this.pref.get(PREF_KEY, '[]') as string;
      return JSON.parse(raw) as Credential[];
    } catch (err) {
      return [];
    }
  }

  /** 返回是否真正落盘成功。v2.40：save() 必须据此返回真实结果，
   *  否则 preferences/asset 双双静默失败时仍 return true，导入会报「已导入 N 条」但列表 0 条。 */
  private async writeFallback(list: Credential[]): Promise<boolean> {
    if (!this.pref) { return false; }
    try {
      await this.pref.put(PREF_KEY, JSON.stringify(list));
      await this.pref.flush();
      return true;
    } catch (err) {
      console.error(`[PasswordVault] writeFallback failed: ${JSON.stringify(err)}`);
      return false;
    }
  }

  private toBytes(s: string): Uint8Array {
    return this.encoder.encodeInto(s);
  }

  private toStr(b: Uint8Array): string {
    return this.decoder.decodeToString(b);
  }

  /** 唯一键：包含完整 URL，避免同一域名下不同路径的账号被误判为重复 */
  private keyOf(c: Credential): string {
    return c.origin + '|' + (c.url ?? c.origin) + '|' + c.username;
  }

  /** Asset alias 有长度限制，用 FNV-1a 32 位哈希代替完整 key */
  private aliasOf(c: Credential): string {
    const key: string = this.keyOf(c);
    let hash: number = 2166136261;
    for (let i: number = 0; i < key.length; i++) {
      hash ^= key.charCodeAt(i);
      hash = Math.imul(hash, 16777619) >>> 0;
    }
    return PREFIX + hash.toString(16);
  }

  /**
   * 保存或更新一条凭据。
   * 关键修复：以前只写 Asset Store，在某些 KaihongOS x86 环境上 add 静默失败，
   * 导入提示成功但列表 0 条。现在以 preferences 为主存储（保证可用），
   * Asset Store 作为安全增强同写，失败也不影响主存储。
   */
  async save(cred: Credential): Promise<boolean> {
    // 1) 主存储：preferences，按 origin|username 去重
    const list: Credential[] = await this.readFallback();
    const idx: number = list.findIndex((c: Credential) => this.keyOf(c) === this.keyOf(cred));
    if (idx >= 0) {
      list[idx] = cred;
    } else {
      list.push(cred);
    }
    const prefOk: boolean = await this.writeFallback(list);

    // 2) 增强：同时写 Asset Store（失败不影响主存储）
    let assetOk: boolean = false;
    const alias: string = this.aliasOf(cred);
    try {
      const q: asset.AssetMap = new Map();
      q.set(asset.Tag.ALIAS, this.toBytes(alias));
      try { await asset.remove(q); } catch (e) { /* 不存在时忽略 */ }
      const attr: asset.AssetMap = new Map();
      attr.set(asset.Tag.ALIAS, this.toBytes(alias));
      attr.set(asset.Tag.SECRET, this.toBytes(cred.password));
      attr.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED);
      attr.set(asset.Tag.DATA_LABEL_NORMAL_1, this.toBytes(cred.origin));
      attr.set(asset.Tag.DATA_LABEL_NORMAL_2, this.toBytes(cred.username));
      // NORMAL_3 存完整 url，Asset 补充时用它避免同源不同路径的账号被合并
      attr.set(asset.Tag.DATA_LABEL_NORMAL_3, this.toBytes(cred.url ?? cred.origin));
      await asset.add(attr);
      assetOk = true;
    } catch (err) {
      const e = err as BusinessError;
      console.warn(`[PasswordVault] asset store unavailable, using preferences fallback: ${e.code}`);
    }
    // v2.40：只有真正写入至少一处存储才算成功。preferences 与 Asset 双双失败时返回 false，
    // 导入 toast 才会显示真实的成功条数，而不是「提示 N 条、列表 0 条」。
    return prefOk || assetOk;
  }

  /**
   * 按来源查询凭据，按匹配精度排序：精确 > 去 www/端口 > 父域后缀。
   * 父域回退解决「baidu.com 存的密码，在 passport.baidu.com 登录页填不上」：
   * 百度登录跳到 passport.baidu.com 子域，只有主域才能对上用户密码本里的站点。
   * Chrome/Edge 的密码管理器同样按可注册主域跨子域填充。
   */
  async queryByOrigin(origin: string): Promise<Credential[]> {
    const all: Credential[] = await this.listAll();
    const want: string = this.normalizeHost(origin);
    if (want.length === 0) { return []; }
    const exact: Credential[] = all.filter((c: Credential) => c.origin === origin);
    const hostEq: Credential[] = all.filter((c: Credential) =>
      this.normalizeHost(c.origin) === want && exact.indexOf(c) < 0);
    // 父域后缀匹配：凭据 host 是当前 host 的后缀，且边界以 '.' 分隔
    // （passport.baidu.com -> baidu.com 命中；evilbaidu.com 不会命中 baidu.com）。
    // 只回退到至少还有两级（a.com）的父域，避免匹配到 com 这种顶级域。
    const parent: Credential[] = all.filter((c: Credential) => {
      if (exact.indexOf(c) >= 0 || hostEq.indexOf(c) >= 0) { return false; }
      const ch: string = this.normalizeHost(c.origin);
      if (ch.length === 0 || ch.indexOf('.') < 0) { return false; }
      return want.length > ch.length && want.endsWith('.' + ch);
    });
    return exact.concat(hostEq, parent);
  }

  /** 取 host（去 www、去端口、忽略大小写） */
  private normalizeHost(input: string): string {
    let s: string = input.trim();
    const p: number = s.indexOf('://');
    if (p >= 0) { s = s.substring(p + 3); }
    const slash: number = s.indexOf('/');
    if (slash >= 0) { s = s.substring(0, slash); }
    const at: number = s.indexOf('@');
    if (at >= 0) { s = s.substring(at + 1); }
    const colon: number = s.indexOf(':');
    if (colon >= 0) { s = s.substring(0, colon); }
    s = s.toLowerCase();
    if (s.startsWith('www.')) { s = s.substring(4); }
    return s;
  }

  /** 列出全部凭据：preferences 主存储 + Asset Store 补充，按 origin|username 去重 */
  async listAll(): Promise<Credential[]> {
    const result: Credential[] = [];
    const seen: Set<string> = new Set<string>();

    // 1) 主存储 preferences
    const fallback: Credential[] = await this.readFallback();
    for (const c of fallback) {
      result.push(c);
      seen.add(this.keyOf(c));
    }

    // 2) Asset Store 补充（含历史版本通过 Asset 存的凭据）
    try {
      const q: asset.AssetMap = new Map();
      q.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
      const rows: asset.AssetMap[] = await asset.query(q);
      for (const row of rows) {
        const aliasBuf: Uint8Array | undefined = row.get(asset.Tag.ALIAS) as Uint8Array;
        if (!aliasBuf) { continue; }
        const alias: string = this.toStr(aliasBuf);
        if (!alias.startsWith(PREFIX)) { continue; }
        const secret: Uint8Array | undefined = row.get(asset.Tag.SECRET) as Uint8Array;
        const originBuf: Uint8Array | undefined = row.get(asset.Tag.DATA_LABEL_NORMAL_1) as Uint8Array;
        const userBuf: Uint8Array | undefined = row.get(asset.Tag.DATA_LABEL_NORMAL_2) as Uint8Array;
        const urlBuf: Uint8Array | undefined = row.get(asset.Tag.DATA_LABEL_NORMAL_3) as Uint8Array;
        if (secret && originBuf && userBuf) {
          const origin: string = this.toStr(originBuf);
          const cred: Credential = {
            origin: origin,
            username: this.toStr(userBuf),
            password: this.toStr(secret),
            url: urlBuf ? this.toStr(urlBuf) : origin
          };
          if (!seen.has(this.keyOf(cred))) {
            result.push(cred);
            seen.add(this.keyOf(cred));
          }
        }
      }
    } catch (err) {
      const e = err as BusinessError;
      console.warn(`[PasswordVault] asset query unavailable, using preferences: ${e.code}`);
    }
    return result;
  }

  /** 删除一条凭据（两处都删） */
  async remove(cred: Credential): Promise<void> {
    const list: Credential[] = await this.readFallback();
    const next: Credential[] = list.filter((c: Credential) => this.keyOf(c) !== this.keyOf(cred));
    await this.writeFallback(next);
    try {
      const q: asset.AssetMap = new Map();
      q.set(asset.Tag.ALIAS, this.toBytes(this.aliasOf(cred)));
      await asset.remove(q);
    } catch (err) {
      const e = err as BusinessError;
      console.warn(`[PasswordVault] asset remove skipped: ${e.code}`);
    }
  }

  /**
   * 编辑一条凭据：按旧 key 定位并替换，再同步两处存储。
   * 不能复用 save()——save() 按「新 key」去重，一旦用户改了站点/账号/网址，
   * 旧记录会残留，列表里出现两条（改前 + 改后）。这里先拿旧记录快照定位再整体替换。
   * 返回是否真正落盘，供 UI 如实提示。
   */
  async update(oldCred: Credential, newCred: Credential): Promise<boolean> {
    const list: Credential[] = await this.readFallback();
    const oldKey: string = this.keyOf(oldCred);
    const idx: number = list.findIndex((c: Credential) => this.keyOf(c) === oldKey);
    if (idx >= 0) {
      list[idx] = newCred;
    } else {
      list.push(newCred);
    }
    const prefOk: boolean = await this.writeFallback(list);

    // Asset Store 同步：删除旧 alias（key 可能已变），写入新 alias。
    try {
      const oldQ: asset.AssetMap = new Map();
      oldQ.set(asset.Tag.ALIAS, this.toBytes(this.aliasOf(oldCred)));
      await asset.remove(oldQ);
    } catch (err) {
      /* 旧 alias 不存在时忽略 */
    }
    let assetOk: boolean = false;
    try {
      const attr: asset.AssetMap = new Map();
      attr.set(asset.Tag.ALIAS, this.toBytes(this.aliasOf(newCred)));
      attr.set(asset.Tag.SECRET, this.toBytes(newCred.password));
      attr.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_FIRST_UNLOCKED);
      attr.set(asset.Tag.DATA_LABEL_NORMAL_1, this.toBytes(newCred.origin));
      attr.set(asset.Tag.DATA_LABEL_NORMAL_2, this.toBytes(newCred.username));
      attr.set(asset.Tag.DATA_LABEL_NORMAL_3, this.toBytes(newCred.url ?? newCred.origin));
      await asset.add(attr);
      assetOk = true;
    } catch (err) {
      /* Asset 不可用不影响 preferences 主存储 */
    }
    return prefOk || assetOk;
  }

  /**
   * 解析浏览器导出的密码 CSV（Chrome/Edge 格式）：
   *   name,url,username,password
   * 返回成功导入条数。逐行按逗号分割（简易解析，支持引号包裹字段的基本情形）。
   */
  parseCsv(csv: string): Credential[] {
    const list: Credential[] = [];
    const lines: string[] = csv.split(/\r?\n/);
    for (const line of lines) {
      if (line.trim().length === 0) { continue; }
      const fields: string[] = this.splitCsvLine(line);
      if (fields.length < 4) { continue; }
      const url: string = fields[1].trim();
      const username: string = fields[2].trim();
      const password: string = fields[3].trim();
      if (url.length === 0 || username.length === 0) { continue; }
      // origin 仍归一化用于自动填充匹配；url 保留完整值用于唯一性与导出往返，
      // 这样同一域名下不同路径的账号不会被 save() 当成同一条覆盖掉。
      const origin: string = this.toOrigin(url);
      list.push({ origin: origin, username: username, password: password, url: url });
    }
    return list;
  }

  private splitCsvLine(line: string): string[] {
    const out: string[] = [];
    let cur: string = '';
    let inQuote: boolean = false;
    for (let i = 0; i < line.length; i++) {
      const ch: string = line.charAt(i);
      if (ch === '"') {
        if (inQuote && i + 1 < line.length && line.charAt(i + 1) === '"') {
          cur += '"';
          i++;
        } else {
          inQuote = !inQuote;
        }
      } else if (ch === ',' && !inQuote) {
        out.push(cur);
        cur = '';
      } else {
        cur += ch;
      }
    }
    out.push(cur);
    return out;
  }

  private toOrigin(url: string): string {
    const origin: string = urlOrigin(url);
    return origin.length > 0 ? origin : url;
  }
}
