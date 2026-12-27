/**
 * 观星 CEF 内核 NAPI 模块类型声明。
 *
 * 来自 com.qingxi.GuanXingBrowser 1.5.5 HAP 的 x86_64 构建：
 * - libgxcefprobe.so：NAPI 桥（扩展安装/管理、内核探测、页面导航）
 * - libcefsimple.so / libcef.so：真正的 Chromium/CEF 内核与 MV3 扩展服务
 */
interface GxCefProbeApi {
  /** 注意：观星实现是 Promise<string>（NAPI async_work），不是同步字符串 */
  probe(): Promise<string> | string;
  probeVideoCodec(): string;
  openPreview(): boolean;
  navigateEmbedded(url: string): boolean;
  openExtensionManager(): boolean;
  closeEmbeddedBrowser(): boolean;
  resizeEmbedded(browserId?: number): boolean;
  previewWindowId(): number;
  /**
   * libgxcefprobe.so @ 0xc080：先调 GxCefManagerBrowserId，
   * 为 0 时再调 GxCefExtensionServiceBrowserId（后者内部会惰性拉起扩展服务）。
   * 反复调用直到返回 >0，可近似观星 prepareCefExtensionRuntime 的等待效果。
   */
  managerWindowId(): number;
  embeddedPreviewPageUrl(): string;
  embeddedPreviewPageTitle(): string;
  /**
   * 安装 CRX（观星 0xac80 反汇编）：
   * - arg0 = staged CRX 本地路径（必填）
   * - arg1 = 32 位 a-p 扩展 ID（argc==2 时必填，否则抛 TypeError）
   * 内部若 GxCefManagerBrowserId()>0 走 cef_gx_install_store_crx（商店安装路径），
   * 否则走 cef_gx_install_crx（本地文件）。
   */
  startExtensionInstall(crxPath: string, extensionId?: string): Promise<number> | number;
  extensionInstallStatus(): string;
  extensionSnapshotAsync(): Promise<string> | string;
  setExtensionEnabled(extensionId: string, enabled: boolean): number;
  setExtensionDeveloperMode(enabled: boolean): number;
  setExtensionDeveloperModeAsync(enabled: boolean): Promise<number> | number;
  uninstallExtension(extensionId: string): number;
  grantExtensionPermissionsAsync(extensionId: string, token: string): Promise<number> | number;
  extensionSnapshot?(): string;
  extensionInstallStatusAsync?(): Promise<string> | string;
}

declare module 'libgxcefprobe.so' {
  const probe: GxCefProbeApi;
  export default probe;
}
