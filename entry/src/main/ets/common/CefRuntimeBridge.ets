/**
 * CEF 扩展服务启动桥（安全版）。
 *
 * 【重要教训 · v2.0.1 热修复】
 * v2.0.0 曾在这里静态 import libadapter.so 并调用
 *   adapter.getNativeContext(0).runBrowser(['about:blank','--gx-extension-service-only',...])
 * 试图复刻观星的 web_engine 启动。结果导致应用冷启动即闪退，且卸载旧版装新版后
 * 「还没加载出新标签页就崩」。根因：
 *   1) libadapter.so 是观星 web_engine 的系统级 adapter，依赖 libace_ndk.z.so /
 *      libchild_process.so / libnative_window_manager.so 等一大堆系统 so，且只用老式
 *      napi_module_register 注册，没有标准的 napi_register_module_v1。在普通应用进程里
 *      静态 import 它，模块加载期就可能 dlopen 失败 → 直接崩溃（try/catch 抓不到）。
 *   2) 即便加载成功，观星的 runBrowser 属于独立 web_engine 进程的能力，调用前必须
 *      JsBindingMethod.bind() + JsBindingUtils.initNativeContext(kMainProcess) 初始化，
 *      我们并没有做（也从没暴露过这些 NAPI），native 层在空上下文上跑 runBrowser 必崩。
 *
 * 结论：这条 native 启动链路在当前工程的 so 能力边界内不可行，必须彻底移除。
 * 本模块保留接口形状，改为纯安全降级：不做任何 native 调用，只返回说明。
 * 扩展服务就绪改回 libgxcefprobe.so 的 managerWindowId() 惰性启动路径（v1.9.0 的做法），
 * 它在 CEF 内核 probe 之后调用是稳定的，不会导致启动崩溃。
 *
 * 扩展在每个网页生效的能力不依赖这里的 native 启动，而是 NativeExtensionInjector
 * 用 WebviewController.runJavaScript 注入，那部分保留不变。
 */
import common from '@ohos.app.ability.common';

const TAG: string = 'CefRuntimeBridge';

export interface CefRuntimeResult {
  started: boolean;
  /** 直接显示在扩展面板，便于真机定位 */
  detail: string;
}

/** 供 UI 展示：是否曾成功启动过 native CEF 服务（本安全版恒为 false）。 */
export function isCefRuntimeStarted(): boolean {
  return false;
}

/**
 * 兼容旧调用点：不再 import libadapter.so，也不再调用 runBrowser。
 * 直接返回降级说明，绝不触发 native 崩溃。
 *
 * 参数 context 仅用于保持调用签名兼容，函数内部不使用。
 */
export async function startCefExtensionRuntime(
  _context?: common.UIAbilityContext): Promise<CefRuntimeResult> {
  const detail: string = 'native CEF 启动链路已禁用（避免启动闪退），扩展服务改用内核惰性就绪';
  console.info(`[${TAG}] ${detail}`);
  return { started: false, detail: detail };
}
