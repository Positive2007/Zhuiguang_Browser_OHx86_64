/**
 * CEF 兼容桩（v2.14.0 起）。
 *
 * 本版本已彻底放弃 CEF：不再打包 libcef.so / libcefsimple.so / libgxcefprobe.so /
 * libadapter.so / libc++_shared.so 与 cef 资源目录，也不在启动时 dlopen 内核。
 * 保留这些导出只是让旧的扩展面板代码安全降级、不触发编译错误；
 * 所有函数返回"不可用"，不会再访问任何 native 扩展能力。
 * 真正可用的能力在 UserScriptEngine + ScriptBridge（ArkWeb 原生脚本注入）。
 */
import common from '@ohos.app.ability.common';

export interface CefKernelStatus {
  available: boolean;
  probe: string;
  pageUrl: string;
  pageTitle: string;
  previewWindowId: number;
}

export interface CrxDownloadResult {
  path: string;
  id: string;
  error: string;
}

const MESSAGE: string = 'CEF 内核已移除：本版本改用 ArkWeb 原生用户脚本引擎，请到「脚本管理器」安装 .user.js';

export async function probeKernel(): Promise<CefKernelStatus> {
  return { available: false, probe: MESSAGE, pageUrl: '', pageTitle: '', previewWindowId: -1 };
}

export function openPreview(): boolean { return false; }
export function navigateEmbedded(_url: string): boolean { return false; }
export function openExtensionManager(): boolean { return false; }
export function closeEmbedded(): boolean { return false; }

export async function extensionSnapshot(): Promise<string> { return '[]'; }
export async function installStatus(): Promise<string> { return MESSAGE; }
export async function installCrx(_path: string, _id?: string): Promise<number> { return -1; }
export async function installCrxWithRetry(_path: string, _id?: string): Promise<number> { return -1; }
export function statusCodeOf(_status: string): number { return -1; }
export async function ensureExtensionService(_context?: common.UIAbilityContext): Promise<number> { return 0; }
export function setExtensionEnabled(_id: string, _enabled: boolean): number { return -1; }
export function setDeveloperMode(_on: boolean): number { return -1; }
export function uninstall(_id: string): number { return -1; }
export async function grantPermissions(_id: string, _token: string): Promise<number> { return -1; }

export async function pickCrxToSandbox(_context: common.UIAbilityContext): Promise<string> { return ''; }
export function extensionIdFromStoreLink(_url: string): string { return ''; }
export async function downloadCrxFromStore(_context: common.UIAbilityContext, _url: string): Promise<CrxDownloadResult> {
  return { path: '', id: '', error: MESSAGE };
}
