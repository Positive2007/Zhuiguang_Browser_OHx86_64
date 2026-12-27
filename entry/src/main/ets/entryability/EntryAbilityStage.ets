import AbilityStage from '@ohos.app.ability.AbilityStage';
import Want from '@ohos.app.ability.Want';
import hilog from '@ohos.hilog';

const DOMAIN: number = 0x2B00;
const TAG: string = 'EntryAbilityStage';
/** 内部「新建窗口 / 无痕窗口」传入的唯一实例标识，见 Index.startNewWindow() */
const KEY_WINDOW_ID: string = 'khWindowKey';

/**
 * specified 启动模式：由应用决定 Want 复用哪个 EntryAbility 实例。
 *
 * Chrome 规范：从文件管理器打开外部 PDF/HTML，或由外部应用传入链接时，
 * 应在已有浏览器窗口的新标签页打开，而不是另起一个浏览器窗口。
 * 外部 Want 不带 khWindowKey，统一落到固定 id='main' 的主实例，
 * 由 EntryAbility.onNewWant() 交给当前窗口 addTab()。
 *
 * 用户主动「新建窗口 / 无痕窗口」时 Index.startNewWindow() 会带唯一 khWindowKey，
 * 因此仍会创建独立窗口，多窗口与无痕窗口不受影响。
 */
export default class EntryAbilityStage extends AbilityStage {
  onAcceptWant(want: Want): string {
    const custom: Object | undefined = want?.parameters?.[KEY_WINDOW_ID];
    if (custom !== undefined && custom !== null) {
      const key: string = String(custom);
      if (key.length > 0) {
        hilog.info(DOMAIN, TAG, 'new window key=%{public}s', key);
        return key;
      }
    }
    hilog.info(DOMAIN, TAG, 'reuse main window instance');
    return 'main';
  }
}
