import { fileIo } from '@kit.CoreFileKit';
import hash from '@ohos.file.hash';
import { util } from '@kit.ArkTS';
import { request, BusinessError } from '@kit.BasicServicesKit';
import common from '@ohos.app.ability.common';

/**
 * 离线翻译语言包（en→zh，Mozilla Bergamot int8 模型）。
 *
 * 策略：运行时文件（worker/glue/WASM/config）留在 rawfile 随 HAP 分发；
 * 只有 48MB 的模型/词库按用户选择在设置页从镜像直链下载到应用沙箱，
 * 下载后永久保留，之后完全离线可用。每个分片按 manifest 的 SHA256 校验。
 *
 * 源站说明：GitHub / HuggingFace / Mozilla CDN 在当前网络不可达。
 * 首选 jsDelivr 的 npm 镜像直链，失败后回退 Gitee 镜像
 * （https://gitee.com/Positive07/translations），都不需要 API key。
 */

export interface MtPackFile {
  name: string;
  size: number;
  sha256: string;
}

export interface MtPackProgress {
  done: number;
  total: number;
  fileName: string;
}

const PACK_VERSION: string = 'enzh-2026.1125.0';
const PACK_DIR: string = 'translation/' + PACK_VERSION;
const MARKER: string = '.installed';
const CDNS: string[] = [
  'https://cdn.jsdelivr.net/npm/@langle/mt-en-zh@2026.1125.0/',
  'https://gitee.com/Positive07/translations/raw/master/enzh-2026.1125.0/'
];

function mf(name: string, size: number, sha256: string): MtPackFile {
  const f: MtPackFile = { name: name, size: size, sha256: sha256 };
  return f;
}

const PACK_FILES: MtPackFile[] = [
  mf('model.enzh.intgemm.alphas.bin.1', 8388608,
    '37d7531bc6481ca383574f48bd6be31228efeed9ed6c72348f0993fb506711ef'),
  mf('model.enzh.intgemm.alphas.bin.2', 8388608,
    'a638faec22a7643341f926793cce290efad70c4a6a8134db455eb67827972427'),
  mf('model.enzh.intgemm.alphas.bin.3', 8388608,
    '295e7317ffc4f19be82e2dedcca8a4b09e0ba3825bfc07b999273581aa985a3e'),
  mf('model.enzh.intgemm.alphas.bin.4', 8388608,
    '03e3897ebbe474ac3f04d04e37ca3ed76e4cfd34b95fd998e5e281af0ebad350'),
  mf('model.enzh.intgemm.alphas.bin.5', 8388608,
    '36609e78bcb0be8a4507a4a54366427488be3ded7c09ad993f4533fb02c6035d'),
  mf('model.enzh.intgemm.alphas.bin.6', 1906747,
    '837742aa3cd8601f4e217c968e17dd48a29a95b1e42b7c6d5d0b9cf9bf52bbcd'),
  mf('lex.50.50.enzh.s2t.bin', 4485184,
    '8575d8daa10e2dbff316dcdf8e1ce475357bcc2c92bdc63b736a2d5add22f681'),
  mf('srcvocab.enzh.spm', 806952,
    'bd9b65504acc6d9726dd281f7defc2adb7c2c22d0688fe2f84697de25197c8c5'),
  mf('trgvocab.enzh.spm', 772004,
    'aded6993c36e440284d11cec3f6b8aef9c0e43188a772d80be342a713adf223d')
];

const TOTAL_BYTES: number = 49913927;

function writeBuffer(path: string, buf: ArrayBuffer): void {
  const f: fileIo.File = fileIo.openSync(path,
    fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
  try {
    // 一次写 8MB 在部分文件系统会静默截断，按 256KB 分块写。
    const chunkSize: number = 256 * 1024;
    let off: number = 0;
    while (off < buf.byteLength) {
      const end: number = Math.min(off + chunkSize, buf.byteLength);
      const part: ArrayBuffer = buf.slice(off, end);
      let written: number = 0;
      while (written < part.byteLength) {
        written += fileIo.writeSync(f.fd, part.slice(written), { offset: off + written });
      }
      off = end;
    }
  } finally {
    fileIo.closeSync(f);
  }
}

export class OfflineTranslationPack {
  private ctx: common.Context | undefined = undefined;
  private downloading: boolean = false;

  setContext(ctx: common.Context): void {
    this.ctx = ctx;
  }

  isBusy(): boolean {
    return this.downloading;
  }

  private dir(): string {
    if (!this.ctx) { return ''; }
    return this.ctx.filesDir + '/' + PACK_DIR;
  }

  label(): string {
    return '英译中 · ' + PACK_VERSION;
  }

  totalBytes(): number {
    return TOTAL_BYTES;
  }

  /** 所有文件齐全且大小正确才视为已安装；marker 只是快速短路 */
  isInstalled(): boolean {
    const dir: string = this.dir();
    if (dir.length === 0) { return false; }
    if (!fileIo.accessSync(dir + '/' + MARKER)) { return false; }
    for (const f of PACK_FILES) {
      const p: string = dir + '/' + f.name;
      if (!fileIo.accessSync(p)) { return false; }
      try {
        if (fileIo.statSync(p).size !== f.size) { return false; }
      } catch (e) {
        return false;
      }
    }
    return true;
  }

  installedBytes(): number {
    const dir: string = this.dir();
    if (dir.length === 0) { return 0; }
    let n: number = 0;
    for (const f of PACK_FILES) {
      const p: string = dir + '/' + f.name;
      if (!fileIo.accessSync(p)) { continue; }
      try { n += fileIo.statSync(p).size; } catch (e) { /* ignore */ }
    }
    return n;
  }

  /** 供 JS Proxy 使用：读取沙箱语言包文件并转 base64 */
  readBase64(name: string): string {
    const dir: string = this.dir();
    if (dir.length === 0 || name.indexOf('/') >= 0 || name.indexOf('..') >= 0) { return ''; }
    const p: string = dir + '/' + name;
    if (!fileIo.accessSync(p)) { return ''; }
    try {
      const size: number = fileIo.statSync(p).size;
      const buf: ArrayBuffer = new ArrayBuffer(size);
      const view: Uint8Array = new Uint8Array(buf);
      const f: fileIo.File = fileIo.openSync(p, fileIo.OpenMode.READ_ONLY);
      const chunk: ArrayBuffer = new ArrayBuffer(256 * 1024);
      let off: number = 0;
      try {
        while (off < size) {
          const len: number = Math.min(chunk.byteLength, size - off);
          const n: number = fileIo.readSync(f.fd, chunk, { offset: off, length: len });
          if (n <= 0) { break; }
          view.set(new Uint8Array(chunk, 0, n), off);
          off += n;
        }
      } finally {
        fileIo.closeSync(f);
      }
      const helper: util.Base64Helper = new util.Base64Helper();
      return helper.encodeToStringSync(new Uint8Array(buf, 0, off));
    } catch (e) {
      return '';
    }
  }

  /**
   * 用系统下载服务把一个分片流式写入沙箱（API10+）。
   * 关键：真机上 http.createHttp + ARRAY_BUFFER 会把 8MB 整块读进 JS 堆，
   * 再多次 slice 复制写出，内存峰值叠加 ArkWeb/翻译引擎占用后触发
   * 2300023「Failed to write the received data」。系统下载由 native 侧直接落盘，
   * JS 侧不持有文件字节，内存占用恒定，彻底规避该错误。
   */
  private downloadOneFile(url: string, tmpPath: string, timeoutMs: number = 90000): Promise<void> {
    return new Promise<void>((resolve, reject) => {
      const ctx: common.Context | undefined = this.ctx;
      if (!ctx) { reject(new Error('应用上下文尚未就绪')); return; }
      try { if (fileIo.accessSync(tmpPath)) { fileIo.unlinkSync(tmpPath); } } catch (e) { /* ignore */ }
      let settled: boolean = false;
      let timer: number = -1;
      let task: request.DownloadTask | undefined = undefined;
      // 防止同一分片卡死：超时后取消任务并判失败，由外层重试其它镜像。
      // 8MB 分片在正常网络下数秒完成，90s 足够宽松，仅兜底"既不 complete 也不 fail"的挂起。
      const finish = (err?: string): void => {
        if (settled) { return; }
        settled = true;
        if (timer >= 0) { clearTimeout(timer); timer = -1; }
        if (err) { reject(new Error(err)); } else { resolve(); }
      };
      request.downloadFile(ctx, {
        url: url,
        filePath: tmpPath,
        header: { 'Accept': 'application/octet-stream' },
        enableMetered: true,
        enableRoaming: true
      }).then((t: request.DownloadTask) => {
        task = t;
        t.on('complete', () => { finish(); });
        t.on('fail', (err: number) => { finish('系统下载失败（' + err.toString() + '）'); });
        timer = setTimeout(() => {
          try { if (task) { task.remove().catch(() => {}); } } catch (e) { /* ignore */ }
          finish('下载超时（' + (timeoutMs / 1000).toString() + 's）');
        }, timeoutMs);
      }).catch((e: BusinessError) => {
        finish(e.message);
      });
    });
  }

  /** 下载全部缺失分片；已校验通过的文件直接跳过，支持断点续传 */
  async download(onProgress: (p: MtPackProgress) => void): Promise<void> {
    if (this.downloading) { throw new Error('语言包正在下载中'); }
    const dir: string = this.dir();
    if (dir.length === 0) { throw new Error('应用上下文尚未就绪'); }
    if (!fileIo.accessSync(dir)) {
      try { fileIo.mkdirSync(dir, true); } catch (e) { /* 并发创建 */ }
    }
    this.downloading = true;
    let done: number = 0;
    try {
      for (const f of PACK_FILES) {
        const finalPath: string = dir + '/' + f.name;
        let ok: boolean = false;
        if (fileIo.accessSync(finalPath)) {
          try {
            if (fileIo.statSync(finalPath).size === f.size) { ok = true; }
          } catch (e) { ok = false; }
        }
        if (!ok) {
          const tmp: string = finalPath + '.tmp';
          let lastError: string = '';
          // 自动重试：网络抖动是偶发的，用户手动重试多次能成功说明链路本身可用。
          // 每个分片最多 3 轮、每轮遍历全部镜像（6 次机会），单分片失败不再直接甩给用户。
          const rounds: number = 3;
          for (let round = 0; round < rounds && !ok; round++) {
            for (const base of CDNS) {
              try {
                // 系统下载直接流式落盘到临时文件，JS 侧不持有 8MB 字节。
                await this.downloadOneFile(base + f.name, tmp);
                const got: number = fileIo.statSync(tmp).size;
                if (got !== f.size) {
                  throw new Error('大小不符 ' + got.toString() + '/' + f.size.toString());
                }
                const hex: string = await hash.hash(tmp, 'sha256');
                if (hex.toLowerCase() !== f.sha256) {
                  throw new Error('SHA256 校验失败：' + f.name);
                }
                fileIo.renameSync(tmp, finalPath);
                ok = true;
                break;
              } catch (e) {
                lastError = e instanceof Error ? e.message : JSON.stringify(e);
                try { if (fileIo.accessSync(tmp)) { fileIo.unlinkSync(tmp); } } catch (err) { /* ignore */ }
              }
            }
          }
          if (!ok) {
            throw new Error('全部镜像下载失败：' + f.name + '（' + lastError + '）');
          }
        }
        done += f.size;
        onProgress({ done: done, total: TOTAL_BYTES, fileName: f.name });
      }
      writeBuffer(dir + '/' + MARKER, new Uint8Array([1]).buffer as ArrayBuffer);
    } finally {
      this.downloading = false;
    }
  }

  async remove(): Promise<void> {
    const dir: string = this.dir();
    if (dir.length === 0 || !fileIo.accessSync(dir)) { return; }
    for (const f of PACK_FILES) {
      const p: string = dir + '/' + f.name;
      try {
        if (fileIo.accessSync(p)) { fileIo.unlinkSync(p); }
      } catch (e) { /* ignore */ }
      const tmp: string = p + '.tmp';
      try {
        if (fileIo.accessSync(tmp)) { fileIo.unlinkSync(tmp); }
      } catch (e) { /* ignore */ }
    }
    try {
      if (fileIo.accessSync(dir + '/' + MARKER)) { fileIo.unlinkSync(dir + '/' + MARKER); }
    } catch (e) { /* ignore */ }
  }
}
