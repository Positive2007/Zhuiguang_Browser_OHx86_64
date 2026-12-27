/**
 * 下载导出：把应用沙箱里的下载文件复制到「用户可见的下载目录」。
 *
 * 为什么需要这一步：
 * - ArkWeb 的 WebDownloadDelegate.onBeforeDownload 只能把文件落到应用沙箱
 *   （context.filesDir/Download）。该目录在文件管理器里看不到，用户自然「找不到、打不开」。
 * - 直接写公共 Download 目录需要 READ_WRITE_DOWNLOAD_DIRECTORY 权限，
 *   而本项目用的是 normal / os_integration profile、空 ACL，不能越级声明该权限。
 * - DocumentViewPicker.save() 是系统提供的「用户授权写文件」通道：
 *   用户确认后返回可写的 file:// URI，再把沙箱文件复制过去。
 *   v2.43 起用默认模式 + defaultFilePathUri + 显式扩展名过滤器，
 *   因为 pickerMode=DOWNLOAD 会让 newFileNames/fileSuffixChoices 失效，导致文件名变成随机字符、
 *   .js 被改成 .txt。任何情况下都不能退回 DOWNLOAD 模式，否则真实文件名会丢失。
 *   v2.82.0 起支持传入用户设置的默认下载目录 URI，并启用 API 23 的 autoCreateEmptyFile=false。
 */
import { picker, fileIo, fileUri, fileShare } from '@kit.CoreFileKit';
import common from '@ohos.app.ability.common';
import { BusinessError } from '@kit.BasicServicesKit';

export interface ExportResult {
  ok: boolean;
  path: string;
  uri: string;
  error: string;
}

/** 目录持久化授权所需权限策略（READ + WRITE + CREATE） */
export function dirPolicy(uri: string): fileShare.PolicyInfo {
  return {
    uri: uri,
    operationMode: fileShare.OperationMode.READ_MODE |
      fileShare.OperationMode.WRITE_MODE | fileShare.OperationMode.CREATE_MODE
  };
}

/** 应用重启后重新激活已持久化的目录读写权限 */
export async function activateDirPermission(uri: string): Promise<boolean> {
  if (uri.length === 0 || !canIUse('SystemCapability.FileManagement.AppFileService.FolderAuthorization')) {
    return false;
  }
  try {
    await fileShare.activatePermission([dirPolicy(uri)]);
    return true;
  } catch (err) {
    return false;
  }
}

/** 将一次 Picker 选中的目录授权持久化，避免每次下载都要重新确认保存位置 */
export async function persistDirPermission(uri: string): Promise<boolean> {
  if (uri.length === 0 || !canIUse('SystemCapability.FileManagement.AppFileService.FolderAuthorization')) {
    return false;
  }
  try {
    await fileShare.persistPermission([dirPolicy(uri)]);
    return true;
  } catch (err) {
    return false;
  }
}

/**
 * 静默写入用户已授权的默认下载目录（不弹 DocumentViewPicker.save）。
 * 目录 URI 来自 DocumentViewPicker.select(FOLDER)，具备临时读写权限，
 * 配合 fileShare.persistPermission/activatePermission 可在重启后继续写入。
 */
export async function exportDownloadToDir(
  sandboxPath: string, fileName: string, dirUri: string): Promise<ExportResult> {
  const fail: ExportResult = { ok: false, path: '', uri: '', error: '' };
  if (sandboxPath.length === 0 || fileName.length === 0 || dirUri.length === 0) {
    fail.error = '导出参数为空';
    return fail;
  }
  await activateDirPermission(dirUri);
  const base: string = dirUri.replace(/\/+$/, '');
  const dot: number = fileName.lastIndexOf('.');
  const stem: string = dot > 0 ? fileName.substring(0, dot) : fileName;
  const ext: string = dot > 0 ? fileName.substring(dot) : '';
  const tryUri = (name: string): string => base + '/' + name;
  let targetUri: string = tryUri(fileName);
  let seq: number = 1;
  try {
    while (true) {
      const p: string = new fileUri.FileUri(targetUri).path;
      if (!fileIo.accessSync(p)) { break; }
      targetUri = tryUri(stem + '_' + seq.toString() + ext);
      seq++;
      if (seq > 999) { fail.error = '目录内同名文件过多'; return fail; }
    }
    const destPath: string = new fileUri.FileUri(targetUri).path;
    // 异步分块复制：大安装包（200MB+）绝不阻塞 UI 线程，避免看门狗/内存峰值闪退
    const dest: fileIo.File = await fileIo.open(destPath,
      fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC);
    const src: fileIo.File = await fileIo.open(sandboxPath, fileIo.OpenMode.READ_ONLY);
    try {
      const CHUNK: number = 256 * 1024;
      const buf: ArrayBuffer = new ArrayBuffer(CHUNK);
      let offset: number = 0;
      while (true) {
        const n: number = await fileIo.read(src.fd, buf, { offset: offset });
        if (n <= 0) { break; }
        await fileIo.write(dest.fd, buf.slice(0, n), { offset: offset });
        offset += n;
      }
    } finally {
      try { await fileIo.close(dest.fd); } catch (e) { /* ignore */ }
      try { await fileIo.close(src.fd); } catch (e) { /* ignore */ }
    }
    return { ok: true, path: uriToDisplayPath(targetUri), uri: targetUri, error: '' };
  } catch (err) {
    const e: BusinessError = err as BusinessError;
    fail.error = `静默保存失败：${e.code ?? ''} ${e.message ?? ''}`;
    return fail;
  }
}

/** 由 file:// URI 得到人类可读路径（仅用于展示，打开一律用 uri） */
function uriToDisplayPath(uri: string): string {
  const prefix: string = 'file://';
  if (uri.startsWith(prefix)) {
    const rest: string = uri.substring(prefix.length);
    const slash: number = rest.indexOf('/');
    return slash >= 0 ? rest.substring(slash) : rest;
  }
  return uri;
}

/**
 * 把沙箱文件导出到用户选择的下载目录。
 * @param context UIAbilityContext，用于构造 DocumentViewPicker
 * @param sandboxPath 沙箱内已下载完成的文件路径
 * @param fileName 建议文件名（含扩展名，来自服务器 Content-Disposition 或真实 URL 文件名）
 * @param defaultDirUri 默认下载目录 URI（来自系统文件选择器）；空=file://docs/Download
 */
export async function exportDownloadToPublic(
  context: common.UIAbilityContext, sandboxPath: string, fileName: string,
  defaultDirUri: string = ''): Promise<ExportResult> {
  const fail: ExportResult = { ok: false, path: '', uri: '', error: '' };
  if (sandboxPath.length === 0 || fileName.length === 0) {
    fail.error = '导出参数为空';
    return fail;
  }
  try {
    if (!fileIo.accessSync(sandboxPath)) {
      fail.error = '源文件已不存在：' + sandboxPath;
      return fail;
    }
    // v2.43：借鉴 Chromium 158 FilePickerAdapter。
    // 关键：pickerMode=DOWNLOAD 时 SDK 明确规定 newFileNames / fileSuffixChoices 全部失效，
    // 系统会按 MIME 改写扩展名（.user.js 变 .txt）。所以改用默认模式 + 指定下载目录，
    // 并显式声明扩展名过滤器，保住用户实际选择的文件名。
    const options: picker.DocumentSaveOptions = new picker.DocumentSaveOptions();
    options.newFileNames = [fileName];
    options.defaultFilePathUri = defaultDirUri.length > 0 ? defaultDirUri : 'file://docs/Download';
    const dotAt: number = fileName.lastIndexOf('.');
    const ext: string = dotAt > 0 ? fileName.substring(dotAt + 1).toLowerCase() : '';
    if (ext.length > 0 && ext.length <= 8) {
      options.fileSuffixChoices = [ext.toUpperCase() + ' 文件(*.' + ext + ')|.' + ext, '所有文件(*.*)|.*'];
    }
    // API 23：不预置空文件，并获取临时创建/删除权限；不影响真实文件名。
    if (canIUse('SystemCapability.FileManagement.UserFileService.FolderSelection')) {
      options.autoCreateEmptyFile = false;
    }
    const docPicker: picker.DocumentViewPicker = new picker.DocumentViewPicker(context);
    let uris: Array<string> = [];
    try {
      uris = await docPicker.save(options);
    } catch (err) {
      // 某些设备不支持指定默认目录：退回默认保存选择器，仍保留 newFileNames 真实文件名。
      // 绝不使用 pickerMode=DOWNLOAD（会让 newFileNames 失效并生成随机文件名）。
      const fallback: picker.DocumentSaveOptions = new picker.DocumentSaveOptions();
      fallback.newFileNames = [fileName];
      uris = await docPicker.save(fallback);
    }
    if (uris.length === 0 || uris[0].length === 0) {
      fail.error = '已取消保存到下载目录';
      return fail;
    }
    const uri: string = uris[0];
    // 用 uri 直接 openSync 写入。picker 返回的 URI 已获得写授权。
    let dest: fileIo.File | undefined = undefined;
    let src: fileIo.File | undefined = undefined;
    try {
      dest = await fileIo.open(uri, fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
      src = await fileIo.open(sandboxPath, fileIo.OpenMode.READ_ONLY);
      const CHUNK: number = 256 * 1024;
      const buf: ArrayBuffer = new ArrayBuffer(CHUNK);
      let offset: number = 0;
      while (true) {
        const n: number = await fileIo.read(src.fd, buf, { offset: offset });
        if (n <= 0) { break; }
        await fileIo.write(dest.fd, buf.slice(0, n), { offset: offset });
        offset += n;
      }
    } finally {
      if (dest) { try { await fileIo.close(dest.fd); } catch (err) { /* ignore */ } }
      if (src) { try { await fileIo.close(src.fd); } catch (err) { /* ignore */ } }
    }
    return { ok: true, path: uriToDisplayPath(uri), uri: uri, error: '' };
  } catch (err) {
    const e: BusinessError = err as BusinessError;
    fail.error = `导出失败：${e.code ?? ''} ${e.message ?? ''}`;
    return fail;
  }
}
