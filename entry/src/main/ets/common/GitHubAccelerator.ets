/**
 * GitHubAccelerator — 追光浏览器内置「GitHub 加速」本地代理组件
 *
 * 设计目标（源自对 FastGithub 的移植评估）：
 *   FastGithub 本体是 .NET 7 + dnscrypt-proxy + WinDivert + 自签 CA MITM，
 *   在 KaihongOS 的 HAP 沙箱里无法直接运行（无 .NET 运行时、不能 exec、
 *   不能改系统 DNS/hosts、不能占特权端口）。这里重写它的核心价值：
 *     GitHub 域名 DoH 纯净解析 + 多 IP 测速选优 + 本地 CONNECT 代理(选择性)
 *
 * 与浏览器集成：
 *   代理监听 127.0.0.1:<port>，浏览器用
 *   webview.ProxyController.applyProxyOverride(cfg, cb) + enableReverseBypass(true)
 *   只让 GitHub 域名走本代理，其他流量直连（合规：只优化 GitHub，不翻墙）。
 *
 * 协议：只处理标准 HTTP 代理
 *   - CONNECT host:443 HTTP/1.1 → 解析 host、选最优 IP、TCP 连接、回 200，
 *     之后双向透传 TLS 字节（不解密、不做 MITM，证书校验照常由 ArkWeb 完成）。
 *   - 普通 http:// 请求 → 解析 host、选 IP、转发原始请求字节。
 *
 * 隐私/合规：默认只代理 GITHUB_HOSTS 白名单域名；非白名单域名在代理内部
 *   退化为「按系统 DNS 解析结果直连」，绝不转发到第三方。
 */

import { socket } from '@kit.NetworkKit';
import { http } from '@kit.NetworkKit';
import { BusinessError } from '@kit.BasicServicesKit';
import connection from '@ohos.net.connection';

const TAG: string = '[GitHubAccel]';
const LISTEN_HOST: string = '127.0.0.1';
const LISTEN_PORT: number = 38457;
const CONNECT_TIMEOUT_MS: number = 6000;
const DNS_CACHE_MS: number = 5 * 60 * 1000;
const BEST_IP_CACHE_MS: number = 3 * 60 * 1000;
const PROBE_CONNECT_TIMEOUT_MS: number = 1800;

/** 需要加速的 GitHub 域名（精确匹配 + 子域匹配） */
const GITHUB_HOSTS: string[] = [
  'github.com', 'www.github.com', 'api.github.com', 'uploads.github.com',
  'raw.githubusercontent.com', 'codeload.github.com',
  'objects.githubusercontent.com', 'release-assets.githubusercontent.com',
  'avatars.githubusercontent.com', 'github.githubassets.com',
  'githubusercontent.com', 'githubassets.com', 'github.io', 'github.dev',
  'githubapp.com', 'githubstatus.com', 'gist.github.com', 'gist.githubusercontent.com',
  'raw.githack.com', 'github.map.fastly.net'
];

/** 内置候选 IP 兜底（DoH 失败或返回被污染结果时使用；均为 GitHub 官方段） */
const FALLBACK_IPS: Record<string, string[]> = {
  'github.com': ['140.82.114.4', '140.82.113.4', '140.82.121.4', '20.205.243.166'],
  'api.github.com': ['140.82.114.5', '140.82.113.5', '140.82.121.5', '20.205.243.168'],
  'raw.githubusercontent.com': ['185.199.108.133', '185.199.109.133', '185.199.110.133', '185.199.111.133'],
  'codeload.github.com': ['140.82.114.9', '140.82.113.9', '20.205.243.165'],
  'github.githubassets.com': ['185.199.108.154', '185.199.109.154', '185.199.110.154', '185.199.111.154'],
  'avatars.githubusercontent.com': ['185.199.108.133', '185.199.109.133', '185.199.110.133', '185.199.111.133'],
  'objects.githubusercontent.com': ['185.199.108.133', '185.199.111.133']
};

interface DnsCacheEntry {
  ips: string[];
  ts: number;
}

interface BestIpEntry {
  ip: string;
  ts: number;
}

/** 一对转发连接：浏览器侧 <-> 目标站 */
interface TunnelPair {
  clientId: number;
  client: socket.TCPSocketConnection;
  upstream: socket.TCPSocket;
  buf: ArrayBuffer;
}

export class GitHubAccelerator {
  private server: socket.TCPSocketServer | null = null;
  private running: boolean = false;
  private dnsCache: Map<string, DnsCacheEntry> = new Map<string, DnsCacheEntry>();
  private bestCache: Map<string, BestIpEntry> = new Map<string, BestIpEntry>();
  private pairs: Map<number, TunnelPair> = new Map<number, TunnelPair>();
  /** 累计统计：经代理的连接数 / 失败数，供 UI 显示状态 */
  private connectedCount: number = 0;
  private failedCount: number = 0;

  /** 是否 GitHub 域名（精确或子域） */
  static isGitHubHost(hostRaw: string): boolean {
    const host: string = hostRaw.toLowerCase().replace(/\.$/, '').trim();
    for (const h of GITHUB_HOSTS) {
      if (host === h || host.endsWith('.' + h)) { return true; }
    }
    return false;
  }

  isRunning(): boolean { return this.running; }
  getPort(): number { return LISTEN_PORT; }
  stats(): string {
    return `已加速 ${this.connectedCount} 次连接，失败 ${this.failedCount} 次`;
  }

  /** 启动本地代理服务（幂等） */
  async start(): Promise<boolean> {
    if (this.running) { return true; }
    try {
      const srv: socket.TCPSocketServer = socket.constructTCPSocketServerInstance();
      await srv.listen({ address: LISTEN_HOST, port: LISTEN_PORT });
      srv.on('connect', (conn: socket.TCPSocketConnection) => {
        this.onClientConnect(conn);
      });
      srv.on('error', (err: BusinessError) => {
        console.error(`${TAG} server error: ${JSON.stringify(err)}`);
      });
      this.server = srv;
      this.running = true;
      console.info(`${TAG} listening on ${LISTEN_HOST}:${LISTEN_PORT}`);
      return true;
    } catch (err) {
      const e = err as BusinessError;
      console.error(`${TAG} start failed: ${e.code} ${JSON.stringify(err)}`);
      this.running = false;
      return false;
    }
  }

  /** 停止代理服务并关闭所有转发连接 */
  async stop(): Promise<void> {
    try {
      if (this.server) { await this.server.close(); }
    } catch (e) { /* ignore */ }
    this.server = null;
    this.running = false;
    this.pairs.forEach((p: TunnelPair) => {
      try { p.upstream.close(); } catch (e) { /* ignore */ }
      try { p.client.close(); } catch (e) { /* ignore */ }
    });
    this.pairs.clear();
    this.dnsCache.clear();
    this.bestCache.clear();
  }

  // ---------- 客户端连接处理 ----------

  private onClientConnect(client: socket.TCPSocketConnection): void {
    const id: number = client.clientId;
    let headerBuf: ArrayBuffer = new ArrayBuffer(0);
    let resolved: boolean = false;

    const onData = (info: socket.SocketMessageInfo): void => {
      if (resolved) { return; }
      headerBuf = this.concatBuf(headerBuf, info.message);
      const head: string = this.bufToUtf8(headerBuf);
      const idx: number = head.indexOf('\r\n\r\n');
      if (idx < 0) {
        if (head.length > 16384) { this.safeCloseClient(client); }
        return;
      }
      resolved = true;
      client.off('message', onData);
      const header: string = head.substring(0, idx);
      const firstLine: string = header.split('\r\n')[0];
      const parts: string[] = firstLine.split(' ');
      if (parts.length < 2) { this.safeCloseClient(client); return; }
      const method: string = parts[0].toUpperCase();
      const target: string = parts[1];

      if (method === 'CONNECT') {
        this.handleConnect(client, target, headerBuf, idx + 4);
      } else {
        this.handleHttp(client, target, headerBuf);
      }
    };
    client.on('message', onData);
    client.on('error', () => { this.safeCloseClient(client); });
    client.on('close', () => { this.cleanupPair(id); });
  }

  /** CONNECT host:port —— 主流：GitHub 的 HTTPS / WebSocket */
  private async handleConnect(client: socket.TCPSocketConnection,
    target: string, fullBuf: ArrayBuffer, headerEnd: number): Promise<void> {
    const colon: number = target.lastIndexOf(':');
    const host: string = colon > 0 ? target.substring(0, colon) : target;
    const port: number = colon > 0 ? Number(target.substring(colon + 1)) : 443;
    const ip: string = await this.resolveBest(host);
    if (ip.length === 0) {
      console.warn(`${TAG} no IP for ${host}`);
      this.failedCount++;
      this.writeUtf8(client, 'HTTP/1.1 502 Bad Gateway\r\n\r\n');
      this.safeCloseClient(client);
      return;
    }
    try {
      const upstream: socket.TCPSocket = socket.constructTCPSocketInstance();
      await upstream.connect({ address: { address: ip, port: port }, timeout: CONNECT_TIMEOUT_MS });
      // 回 200 给浏览器，此后进入 TLS 透传
      this.writeUtf8(client, 'HTTP/1.1 200 Connection Established\r\n\r\n');
      this.connectedCount++;
      this.bindTunnel(client, upstream);
      // CONNECT 请求体理论上为空；若浏览器在 200 前已附带数据（少见），补转发
      const rest: ArrayBuffer = this.sliceBuf(fullBuf, headerEnd);
      if (rest.byteLength > 0) {
        try { await upstream.send({ data: rest }); } catch (e) { /* ignore */ }
      }
    } catch (err) {
      const e = err as BusinessError;
      console.warn(`${TAG} connect ${host}:${port}@${ip} failed: ${e.code}`);
      this.failedCount++;
      try { this.writeUtf8(client, 'HTTP/1.1 502 Bad Gateway\r\n\r\n'); } catch (e2) { /* ignore */ }
      this.safeCloseClient(client);
    }
  }

  /** 普通 http:// 请求：解析 URL host，连最优 IP，转发原始字节 */
  private async handleHttp(client: socket.TCPSocketConnection,
    target: string, fullBuf: ArrayBuffer): Promise<void> {
    // ArkTS 禁用 new URL()，手写解析 authority（http://host:port/path）
    const parsed: string[] = this.parseAuthority(target);
    const host: string = parsed[0];
    const port: number = parsed[1].length > 0 ? Number(parsed[1]) : (parsed[2] === 'https' ? 443 : 80);
    if (host.length === 0) {
      this.safeCloseClient(client);
      return;
    }
    const ip: string = await this.resolveBest(host);
    if (ip.length === 0) {
      this.failedCount++;
      this.safeCloseClient(client);
      return;
    }
    try {
      const upstream: socket.TCPSocket = socket.constructTCPSocketInstance();
      await upstream.connect({ address: { address: ip, port: port }, timeout: CONNECT_TIMEOUT_MS });
      this.connectedCount++;
      this.bindTunnel(client, upstream);
      try { await upstream.send({ data: fullBuf }); } catch (e) { /* ignore */ }
    } catch (err) {
      this.failedCount++;
      this.safeCloseClient(client);
    }
  }

  /** 建立双向字节转发：client(message) ↔ upstream(message) */
  private bindTunnel(client: socket.TCPSocketConnection, upstream: socket.TCPSocket): void {
    const id: number = client.clientId;
    const pair: TunnelPair = {
      clientId: id, client: client, upstream: upstream, buf: new ArrayBuffer(0)
    };
    this.pairs.set(id, pair);

    upstream.on('message', (info: socket.SocketMessageInfo): void => {
      try { client.send({ data: info.message }); } catch (e) { /* ignore */ }
    });
    client.on('message', (info: socket.SocketMessageInfo): void => {
      try { upstream.send({ data: info.message }); } catch (e) { /* ignore */ }
    });
    const closeUp = (): void => { this.cleanupPair(id); };
    upstream.on('close', closeUp);
    upstream.on('error', closeUp);
    client.on('close', closeUp);
  }

  private cleanupPair(id: number): void {
    const p: TunnelPair | undefined = this.pairs.get(id);
    if (!p) { return; }
    this.pairs.delete(id);
    try { p.upstream.close(); } catch (e) { /* ignore */ }
    try { p.client.close(); } catch (e) { /* ignore */ }
  }

  // ---------- 域名解析 + 选优 ----------

  /** 返回该 host 的最优 IP：缓存 > DoH > 内置兜底；非 GitHub 域名走系统 DNS */
  private async resolveBest(host: string): Promise<string> {
    const cached: BestIpEntry | undefined = this.bestCache.get(host);
    if (cached && Date.now() - cached.ts < BEST_IP_CACHE_MS) { return cached.ip; }

    let ips: string[] = [];
    if (GitHubAccelerator.isGitHubHost(host)) {
      ips = await this.dohResolve(host);
      if (ips.length === 0) {
        const fb: string[] | undefined = FALLBACK_IPS[host];
        ips = fb ? fb.slice() : [];
      }
    } else {
      // 非白名单域名理论上不会进代理（reverse bypass），兜底用系统 DNS 直连
      ips = await this.systemResolve(host);
    }
    if (ips.length === 0) { return ''; }

    const best: string = await this.pickFastest(ips);
    if (best.length > 0) {
      this.bestCache.set(host, { ip: best, ts: Date.now() });
    }
    return best;
  }

  /** 通过 DoH 拿 A 记录（阿里 / 腾讯双源），只接受 IPv4 */
  private async dohResolve(host: string): Promise<string[]> {
    const cached: DnsCacheEntry | undefined = this.dnsCache.get(host);
    if (cached && Date.now() - cached.ts < DNS_CACHE_MS) { return cached.ips.slice(); }
    const endpoints: string[] = [
      `https://dns.alidns.com/resolve?name=${host}&type=A`,
      `https://doh.pub/dns-query?name=${host}&type=A`
    ];
    for (const url of endpoints) {
      try {
        const req: http.HttpRequest = http.createHttp();
        const resp: http.HttpResponse = await req.request(url, {
          method: http.RequestMethod.GET,
          header: { 'Accept': 'application/dns-json' },
          connectTimeout: 4000,
          readTimeout: 4000,
          expectDataType: http.HttpDataType.STRING
        });
        req.destroy();
        if (resp.responseCode === 200 && typeof resp.result === 'string') {
          const ips: string[] = this.parseDohJson(resp.result as string);
          if (ips.length > 0) {
            this.dnsCache.set(host, { ips: ips, ts: Date.now() });
            return ips;
          }
        }
      } catch (e) { /* 换下一个源 */ }
    }
    return [];
  }

  /** 解析 DoH JSON：{"Answer":[{"type":1,"data":"x.x.x.x"},...]} */
  private parseDohJson(text: string): string[] {
    const out: string[] = [];
    try {
      const obj: object = JSON.parse(text) as object;
      const rec: Record<string, Object> = obj as Record<string, Object>;
      const ans: Object | undefined = rec['Answer'];
      if (ans !== undefined && Array.isArray(ans)) {
        const list: Object[] = ans as Object[];
        for (const item of list) {
          const m: Record<string, Object> = item as Record<string, Object>;
          const type: number = Number(m['type']);
          const data: string = String(m['data'] ?? '');
          if (type === 1 && /^\d{1,3}(\.\d{1,3}){3}$/.test(data) && out.indexOf(data) < 0) {
            out.push(data);
          }
        }
      }
    } catch (e) { /* ignore */ }
    return out;
  }

  /** 系统 DNS 解析（非 GitHub 域名兜底） */
  private async systemResolve(host: string): Promise<string[]> {
    try {
      const addr = await connection.getAddressesByName(host);
      const out: string[] = [];
      for (const a of addr) {
        if (a.address && out.indexOf(a.address) < 0) { out.push(a.address); }
      }
      return out;
    } catch (e) { return []; }
  }

  /** 对候选 IP 并发 TCP 连接测速，返回握手最快的可用 IP */
  private async pickFastest(ips: string[]): Promise<string> {
    if (ips.length === 0) { return ''; }
    if (ips.length === 1) {
      return (await this.tcpReachable(ips[0], 443)) ? ips[0] : '';
    }
    return await new Promise<string>((resolve: (v: string) => void) => {
      let finished: number = 0;
      let done: boolean = false;
      for (const ip of ips) {
        this.tcpReachable(ip, 443).then((ok: boolean) => {
          if (done) { return; }
          if (ok) {
            done = true;
            resolve(ip);
            return;
          }
          finished++;
          if (finished >= ips.length) { done = true; resolve(''); }
        });
      }
    });
  }

  /** TCP 端口可达性探测（成功立即关闭，超时视为不可达） */
  private async tcpReachable(ip: string, port: number): Promise<boolean> {
    let s: socket.TCPSocket | null = null;
    try {
      s = socket.constructTCPSocketInstance();
      await s.connect({
        address: { address: ip, port: port },
        timeout: PROBE_CONNECT_TIMEOUT_MS
      });
      try { s.close(); } catch (e) { /* ignore */ }
      return true;
    } catch (e) {
      try { if (s) { s.close(); } } catch (e2) { /* ignore */ }
      return false;
    }
  }

  // ---------- 缓冲区工具 ----------

  private concatBuf(a: ArrayBuffer, b: ArrayBuffer): ArrayBuffer {
    const out: ArrayBuffer = new ArrayBuffer(a.byteLength + b.byteLength);
    const o: Uint8Array = new Uint8Array(out);
    o.set(new Uint8Array(a), 0);
    o.set(new Uint8Array(b), a.byteLength);
    return out;
  }

  private sliceBuf(buf: ArrayBuffer, from: number): ArrayBuffer {
    if (from >= buf.byteLength) { return new ArrayBuffer(0); }
    return buf.slice(from);
  }

  /** 解析 authority：返回 [host, port字符串, scheme] */
  private parseAuthority(url: string): string[] {
    let scheme: string = 'http';
    let rest: string = url;
    const sp: number = url.indexOf('://');
    if (sp > 0) {
      scheme = url.substring(0, sp).toLowerCase();
      rest = url.substring(sp + 3);
    }
    const slash: number = rest.search(/[\/?#]/);
    const authority: string = slash >= 0 ? rest.substring(0, slash) : rest;
    const at: number = authority.lastIndexOf('@');
    const hostport: string = at >= 0 ? authority.substring(at + 1) : authority;
    const colon: number = hostport.lastIndexOf(':');
    // 仅当冒号后是全数字才当端口（排除 IPv6 未加括号的情况）
    if (colon > 0 && /^\d+$/.test(hostport.substring(colon + 1))) {
      return [hostport.substring(0, colon), hostport.substring(colon + 1), scheme];
    }
    return [hostport, '', scheme];
  }

  private bufToUtf8(buf: ArrayBuffer): string {
    const bytes: Uint8Array = new Uint8Array(buf);
    let s: string = '';
    for (let i = 0; i < bytes.length; i++) { s += String.fromCharCode(bytes[i]); }
    return s;
  }

  private utf8ToBuf(text: string): ArrayBuffer {
    const bytes: number[] = [];
    for (let i = 0; i < text.length; i++) {
      const c: number = text.charCodeAt(i);
      if (c < 0x80) { bytes.push(c); }
      else if (c < 0x800) { bytes.push(0xC0 | (c >> 6), 0x80 | (c & 0x3F)); }
      else { bytes.push(0xE0 | (c >> 12), 0x80 | ((c >> 6) & 0x3F), 0x80 | (c & 0x3F)); }
    }
    return new Uint8Array(bytes).buffer;
  }

  private writeUtf8(client: socket.TCPSocketConnection, text: string): void {
    try { client.send({ data: this.utf8ToBuf(text) }); } catch (e) { /* ignore */ }
  }

  private safeCloseClient(client: socket.TCPSocketConnection): void {
    try { client.close(); } catch (e) { /* ignore */ }
  }
}
