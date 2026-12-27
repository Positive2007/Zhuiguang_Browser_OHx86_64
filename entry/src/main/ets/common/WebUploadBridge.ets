/**
 * 网页文件上传桥接：把 ArkWeb 的 onShowFileSelector 回调接到系统文件选择器。
 *
 * 背景：网页里的 <input type="file"> 点击后，ArkWeb 会触发 Web 组件的 onShowFileSelector。
 * 若不接管，默认处理在 x86 开鸿上常表现为「点了没反应 / 上传失败 / 网络问题」。
 *
 * 关键修复（sydxky.cn 上传报网络错误的根因）：
 * 早期实现把 DocumentViewPicker.select() 返回的 file:// uri 直接交给
 * event.result.handleFileList()。这些 uri 属于「外部文档临时授权」，只有本应用主进程
 * 能读；Web 渲染/网络进程拿着它去读文件会失败，网页端 fetch/XHR 就把错误展示成
 * 「网络错误」。现在先把选中的文件复制进应用沙箱 files/WebUpload/，
 * 再把沙箱真实路径回传，Web 网络进程即可读取并上传。
 */
import common from '@ohos.app.ability.common';
import { picker, fileIo } from '@kit.CoreFileKit';
import promptAction from '@ohos.promptAction';
import { BusinessError } from '@kit.BasicServicesKit';

const UPLOAD_DIR: string = 'WebUpload';
/** 上传副本保留时长：给 Web 内核足够时间读取文件并完成上传 */
const COPY_TTL_MS: number = 3 * 60 * 1000;
/** 兜底清理阈值：进程被杀导致定时器没跑时，下次选择文件会清掉这些过期副本 */
const STALE_TTL_MS: number = 10 * 60 * 1000;

/** 由 onShowFileSelector 的事件参数得到 MIME 后缀过滤条件 */
function suffixFiltersFromAccept(accept: Array<string>): Array<string> {
  const out: Array<string> = [];
  if (accept === undefined || accept.length === 0) {
    return out;
  }
  // accept 形如 ['image/*', '.hap,.app', 'application/pdf']
  for (const raw of accept) {
    const v: string = raw.trim();
    if (v.length === 0) { continue; }
    if (v.startsWith('.')) {
      out.push(v);
    } else if (v === 'image/*') {
      out.push('图片|.png,.jpg,.jpeg,.gif,.webp,.bmp');
    } else if (v === 'video/*') {
      out.push('视频|.mp4,.mkv,.webm,.mov');
    } else if (v === 'audio/*') {
      out.push('音频|.mp3,.wav,.m4a,.flac');
    } else if (v === 'application/pdf') {
      out.push('PDF|.pdf');
    }
    // 其他具体 MIME 不强行映射，保留全部文件可选
  }
  if (out.length > 0) {
    out.push('所有文件|.*');
  }
  return out;
}

/** 从 file:// uri 里取安全文件名 */
function safeNameFromUri(uri: string): string {
  const slash: number = uri.lastIndexOf('/');
  const raw: string = slash >= 0 ? uri.substring(slash + 1) : uri;
  const decoded: string = raw.split('%20').join(' ').split('%2E').join('.');
  const safe: string = decoded.replace(/[^A-Za-z0-9._\u4e00-\u9fa5-]/g, '_');
  return safe.length > 0 ? safe : 'upload.bin';
}

/** 最近一次复制失败的原因，供 UI 显示，避免只报笼统的「文件读取失败」 */
let lastCopyError: string = '';

/**
 * 把 picker uri 复制进应用沙箱，返回沙箱绝对路径；失败返回空串。
 * 优先用内核态 copyFileSync（大文件如 248MB 的 HAP 也能一次完成），
 * 失败再退回手写分块复制，兼顾兼容性。
 */
function copyToSandbox(context: common.UIAbilityContext, uri: string): string {
  const dir: string = context.filesDir + '/' + UPLOAD_DIR;
  try { fileIo.mkdirSync(dir); } catch (_e) { /* 目录已存在 */ }
  const name: string = safeNameFromUri(uri);
  // 加随机后缀，避免同一毫秒内选多个同名文件互相覆盖
  const dest: string = dir + '/' + Date.now().toString() + '_' +
    Math.floor(Math.random() * 100000).toString() + '_' + name;
  let src: fileIo.File | undefined = undefined;
  let out: fileIo.File | undefined = undefined;
  try {
    // picker 返回的 uri 主进程有读授权，openSync 可直接打开
    src = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
    out = fileIo.openSync(dest, fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY);
    try {
      // 内核态复制，不受 JS 层大数组/多次分配影响
      fileIo.copyFileSync(src.fd, out.fd);
    } catch (_copyErr) {
      // 兼容回退：手写分块复制
      const CHUNK: number = 64 * 1024;
      let offset: number = 0;
      while (true) {
        const buf: ArrayBuffer = new ArrayBuffer(CHUNK);
        const n: number = fileIo.readSync(src.fd, buf, { offset: offset });
        if (n <= 0) { break; }
        fileIo.writeSync(out.fd, buf.slice(0, n), { offset: offset });
        offset += n;
      }
    }
    lastCopyError = '';
    return dest;
  } catch (e) {
    lastCopyError = errText(e as Object);
    try { fileIo.unlinkSync(dest); } catch (_e2) { /* 文件不存在 */ }
    return '';
  } finally {
    if (src) { try { fileIo.closeSync(src.fd); } catch (_e3) { /* ignore */ } }
    if (out) { try { fileIo.closeSync(out.fd); } catch (_e4) { /* ignore */ } }
  }
}

function errText(e: Object): string {
  const be: BusinessError = e as BusinessError;
  return be && be.message ? be.message : String(e);
}

/**
 * 只删除本模块在 files/WebUpload 下生成的副本。
 * 双重保险：路径必须落在 WebUpload 目录内，绝不会碰到 picker 返回的公共目录原文件。
 */
function removeSandboxCopy(path: string): void {
  if (path.indexOf('/' + UPLOAD_DIR + '/') < 0) { return; }
  try { fileIo.unlinkSync(path); } catch (_e) { /* 文件已被删除或不存在 */ }
}

/**
 * 清理过期副本（定时器因进程退出等原因没执行时的兜底）。
 * 只遍历应用沙箱里的 WebUpload 目录，按修改时间判断是否过期，
 * 不触碰公共目录，也不会删掉刚刚生成、仍在上传中的副本。
 * @returns 实际删除的文件数
 */
export function cleanupStaleUploadCopies(context: common.UIAbilityContext): number {
  const dir: string = context.filesDir + '/' + UPLOAD_DIR;
  let names: Array<string> = [];
  try { names = fileIo.listFileSync(dir); } catch (_e) { return 0; }
  const now: number = Date.now();
  let removed: number = 0;
  for (const name of names) {
    const p: string = dir + '/' + name;
    try {
      const st = fileIo.statSync(p);
      if (st.isDirectory()) { continue; }
      if (now - st.mtime > STALE_TTL_MS) {
        fileIo.unlinkSync(p);
        removed += 1;
      }
    } catch (_e2) { /* 单个文件清理失败不影响其余文件 */ }
  }
  return removed;
}

/** 给 Web 内核留出读取文件的时间，随后自动删除沙箱副本 */
function scheduleCopyRemoval(paths: Array<string>): void {
  if (paths.length === 0) { return; }
  setTimeout(() => {
    for (const p of paths) { removeSandboxCopy(p); }
  }, COPY_TTL_MS);
}

/**
 * 拉起系统文件选择器并把「沙箱副本」回传给网页。
 * @param event Web 组件 onShowFileSelector 回调事件
 * @param context UIAbilityContext
 * @param multiple 是否多选（由 FileSelectorMode 决定）
 * @returns 是否成功接管（true=已处理，false=交回 Web 默认处理）
 */
export async function handleWebFileSelector(
  event: OnShowFileSelectorEvent,
  context: common.UIAbilityContext,
  multiple: boolean): Promise<boolean> {
  try {
    // 每次选择前先兜底清理上一次残留的过期副本（例如上次上传中进程被杀）
    cleanupStaleUploadCopies(context);
    const options: picker.DocumentSelectOptions = new picker.DocumentSelectOptions();
    options.maxSelectNumber = multiple ? 10 : 1;
    const accept: Array<string> = event.fileSelector.getAcceptType();
    const filters: Array<string> = suffixFiltersFromAccept(accept);
    if (filters.length > 0) {
      options.fileSuffixFilters = filters;
    }
    const docPicker: picker.DocumentViewPicker = new picker.DocumentViewPicker(context);
    const uris: Array<string> = await docPicker.select(options);
    if (uris.length === 0) {
      // 用户取消：没有生成新副本；清掉过期残留，回传空数组让 input 保持未选状态
      cleanupStaleUploadCopies(context);
      event.result.handleFileList([]);
      return true;
    }
    // 复制到沙箱后再回传，避免 Web 网络进程读不到外部文档临时 uri
    const paths: Array<string> = [];
    for (const uri of uris) {
      const p: string = copyToSandbox(context, uri);
      if (p.length > 0) { paths.push(p); }
    }
    if (paths.length === 0) {
      const detail: string = lastCopyError.length > 0 ? '（' + lastCopyError.slice(0, 80) + '）' : '';
      promptAction.showToast({ message: '文件读取失败，请重试或换一个文件' + detail, duration: 2600 });
      event.result.handleFileList([]);
      return true;
    }
    event.result.handleFileList(paths);
    // 回传后 Web 内核会读取这些副本完成上传；保留 3 分钟后自动删除，
    // 避免沙箱副本越攒越多。原文件（公共目录）从不删除。
    scheduleCopyRemoval(paths);
    return true;
  } catch (e) {
    promptAction.showToast({ message: '文件选择失败，请重试', duration: 1800 });
    return false;
  }
}
