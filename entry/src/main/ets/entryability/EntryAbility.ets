import UIAbility from '@ohos.app.ability.UIAbility';
import hilog from '@ohos.hilog';
import window from '@ohos.window';
import Want from '@ohos.app.ability.Want';
import AbilityConstant from '@ohos.app.ability.AbilityConstant';
import { BusinessError } from '@kit.BasicServicesKit';
import { font } from '@kit.ArkUI';
import { Ico } from '../common/IconFont';
import avSession from '@ohos.multimedia.avsession';
// LocalStorage 是 ArkTS 全局声明，无需 import

const DOMAIN: number = 0x2B00;
const TAG: string = 'EntryAbility';
const KEY_INCOGNITO: string = 'khIncognito';

export default class EntryAbility extends UIAbility {
  // 每个 Ability 实例（窗口）自己的无痕标记，绝不用 AppStorage（那是全应用共享的）。
  private incognito: boolean = false;

  // 后台音频会话：浏览器退到后台时系统默认静音并冻结媒体，需持有 AVSession。
  // AUDIO_PLAYBACK 长时任务由 Index 依据网页真实播放状态申请（见 syncBackgroundAudioTask），
  // 避免在应用启动时申请导致前台弹出系统通知。
  private mediaSession: avSession.AVSession | undefined = undefined;

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(DOMAIN, TAG, 'onCreate');
    // FileOpen（PDF/HTML/MHTML）与 -U 链接统一经 wantUrl 传给 Index；
    // want.uri 可能是 file://...（系统「用其他应用打开」传入）。
    // 本应用通过「打开方式」选择自己时，AMS 会剥离 file://docs 的 want.uri，
    // 故从 khOpenFileUri 自定义参数恢复（见 Index.openWithChooser）。
    const incoming: string = this.resolveIncomingUri(want);
    AppStorage.setOrCreate<string>('wantUrl', incoming);
    const fileName: string = typeof want?.parameters?.['khOpenFileName'] === 'string'
      ? String(want.parameters['khOpenFileName']) : '';
    AppStorage.setOrCreate<string>('wantFileName', fileName);
    // 多实例窗口：新窗口/无痕窗口由 want.parameters 传入。
    // 保存到实例字段，随后通过 LocalStorage 只传给本实例的 Index，
    // 避免 AppStorage 全局共享导致「关闭无痕窗口后又恢复一个窗口」。
    this.incognito = want?.parameters?.[KEY_INCOGNITO] === true;
  }

  /** 已在运行时从系统「用其他应用打开」拉起 PDF/HTML/MHTML：把 URI 交给当前窗口打开 */
  onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    const incoming: string = this.resolveIncomingUri(want);
    hilog.info(DOMAIN, TAG, 'onNewWant uri=%{public}s param=%{public}s type=%{public}s',
      want?.uri ?? '', incoming, want?.type ?? '');
    if (incoming.length > 0) {
      AppStorage.set<string>('wantUrl', incoming);
      const fileName: string = typeof want?.parameters?.['khOpenFileName'] === 'string'
        ? String(want.parameters['khOpenFileName']) : '';
      AppStorage.set<string>('wantFileName', fileName);
    }
  }

  private resolveIncomingUri(want: Want): string {
    const raw: string = want?.uri ?? '';
    if (raw.length > 0) { return raw; }
    const param: Object | undefined = want?.parameters?.['khOpenFileUri'];
    return param !== undefined && param !== null ? String(param) : '';
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    hilog.info(DOMAIN, TAG, 'onWindowStageCreate');

    // 每个窗口独享一个 LocalStorage：无痕标记只作用在本窗口。
    const storage: LocalStorage = new LocalStorage();
    storage.setOrCreate<boolean>(KEY_INCOGNITO, this.incognito);
    windowStage.loadContent('pages/Index', storage, (err: BusinessError) => {
      if (err.code) {
        hilog.error(DOMAIN, TAG, 'loadContent failed: %{public}s', JSON.stringify(err));
        return;
      }
      // 注册自绘图标字体（Font Awesome Free 子集，PUA 码点）。
      // 必须在 loadContent 回调里注册，确保 UIContext 已就绪、首帧图标可用。
      try {
        font.registerFont({ familyName: Ico.FONT, familySrc: $rawfile('kh-icons.ttf') });
        hilog.info(DOMAIN, TAG, 'icon font registered');
      } catch (e) {
        hilog.warn(DOMAIN, TAG, 'icon font register failed: %{public}s', JSON.stringify(e));
      }
      // 桌面设备：常态只隐藏系统标题栏，用应用自绘的标签栏/三键，保持标准窗口模式。
      // 关键：常态绝不调 setWindowLayoutFullScreen(true)。那是移动端沉浸式布局接口，
      // 在开鸿 x86 PC 上会把窗口钉成不可缩放布局：拖拽边缘、最小化、最大化全部失效。
      // 它只在视频全屏时开启，退出全屏时 setWindowLayoutFullScreen(false) 关回去
      // （见 Index.ets enterWebFullscreen / restoreWindowAfterFullscreen）。
      windowStage.getMainWindow().then(async (win: window.Window) => {
        try {
          await win.setWindowDecorVisible(false);
          // 拖动方案（2026-12-17 逆向观星 v1.5.5 定论）：窗口能否拖动取决于启动模式。
          // module.json5 已声明 supportWindowMode 含 floating，2in1 上以自由窗口(FLOATING)
          // 启动，此时自绘标题栏 onTouch Move 里调 startMoving() 即可拖动（观星同款）。
          // 不要调用 setWindowTitleMoveEnabled(false)——那会关掉系统热区；也无需显式
          // 调 true（默认即为 true）。观星全程序都不碰该 API。
          win.setWindowTouchable(true);
        } catch (e) {
          hilog.warn(DOMAIN, TAG, 'window decor setup skipped: %{public}s', JSON.stringify(e));
        }
      }).catch((e: BusinessError) => {
        hilog.warn(DOMAIN, TAG, 'getMainWindow failed: %{public}s', JSON.stringify(e));
      });
      // 媒体会话：与窗口初始化并行，任何一步失败都不影响浏览器正常启动。
      // 长时任务不在启动时申请——前台弹「正在运行音视频播放任务」通知的根因。
      // 改由 Index 按网页真实播放状态申请（见 syncBackgroundAudioTask）。
      void this.setupMediaSession();
    });
  }

  /**
   * 启动时只创建常驻 PLAY 状态的 AVSession（后台播放的必要条件之一），
   * 不申请长时任务。系统规则是「长时任务申请成功即弹通知栏横幅」，
   * 在启动时无条件申请会导致每次打开浏览器都弹
   * 「正在运行音视频播放任务，删除通知后任务将停止」。
   * 2in1/PC 最小化窗口不触发 onBackground，故改由 Index 依据
   * ArkWeb getMediaPlaybackState() 在网页真正播放时才申请长时任务。
   */
  private async setupMediaSession(): Promise<void> {
    try {
      this.mediaSession = await avSession.createAVSession(this.context, 'ZhuiguangBrowserAudio', 'audio');
      const playState: avSession.AVPlaybackState = {
        state: avSession.PlaybackState.PLAYBACK_STATE_PLAY
      };
      await this.mediaSession.setAVPlaybackState(playState);
      hilog.info(DOMAIN, TAG, 'AVSession created and set to PLAY');
    } catch (e) {
      hilog.warn(DOMAIN, TAG, 'AVSession setup skipped: %{public}s', JSON.stringify(e));
    }
  }

  onForeground(): void {
    hilog.info(DOMAIN, TAG, 'onForeground');
  }

  onBackground(): void {
    hilog.info(DOMAIN, TAG, 'onBackground');
    // 2in1/PC：最小化窗口不会触发本回调，只有应用真正退出才触发。
    // 后台播放长时任务改由 Index 依据 ArkWeb getMediaPlaybackState() 在
    // 「网页真正开始播放」时申请（见 Index.syncBackgroundAudioTask），
    // 这样打开浏览器不播放时不会弹系统通知，播放时保活仍有效。
  }

  onWindowStageDestroy(): void {
    hilog.info(DOMAIN, TAG, 'onWindowStageDestroy');
  }

  onDestroy(): void {
    hilog.info(DOMAIN, TAG, 'onDestroy');
    if (this.mediaSession) {
      try { this.mediaSession.destroy(); } catch (e) { /* ignore */ }
      this.mediaSession = undefined;
    }
  }
}
