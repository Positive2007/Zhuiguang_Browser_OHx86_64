/**
 * 观星 web_engine 的 native adapter NAPI 声明。
 *
 * 反汇编证据（观星 modules.abc + libadapter.so）：
 * - JsBindingUtils 的 module_request = @normalized:Y&&&libadapter.so&（本地 import 名 adapter）
 * - libadapter.so 的 napi_module.nm_modname = "adapter"（ELF 0x44346）
 * - 导出属性：getNativeContext(0x3fba1)、SetContextPaths(0x43609)、runBrowser(0x444ff)
 * - ContextType.kMainProcess = 0
 *
 * 观星启动扩展服务真实链路（modules_disasm.txt 547930-547999）：
 *   adapter.SetContextPaths({...})                    // prepare() 里先设 6 个目录
 *   const ctx = adapter.getNativeContext(0)           // kMainProcess
 *   ctx.runBrowser(['about:blank','--gx-extension-service-only',
 *                   '--single-process','--in-process-gpu'])
 * 这就是 libcef.so 里 cef_gx_install_crx 需要的 browserId 得以建立的前提。
 */
export interface GxContextPaths {
  cacheDir: string;
  filesDir: string;
  tempDir: string;
  userDocumentDir: string;
  userDesktopDir: string;
  userDownloadDir: string;
}

export interface GxNativeContext {
  /** 启动 CEF 主进程 / 扩展服务进程，参数为完整命令行数组。 */
  runBrowser(args: string[]): number | boolean;
  /** 其它生命周期/窗口方法由 native 内部使用，这里只声明我们可能用到的。 */
  onWindowEvent?(event: number, ...rest: Object[]): Object;
}

interface GxAdapterApi {
  /** 设置 CEF 运行所需的 6 个上下文目录，必须在 getNativeContext 之前调用。 */
  SetContextPaths(paths: GxContextPaths): number | boolean;
  /** 0 = kMainProcess, 1 = kRenderProcess, 2 = kCrashpadHandler */
  getNativeContext(type: number): GxNativeContext;
}

declare module 'libadapter.so' {
  const adapter: GxAdapterApi;
  export default adapter;
}
