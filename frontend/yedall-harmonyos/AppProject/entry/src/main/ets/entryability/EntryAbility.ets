import UIAbility from '@ohos.app.ability.UIAbility';
import window from '@ohos.window';
import hilog from '@ohos.hilog';
import { AbilityConstant, Want } from '@kit.AbilityKit';
import { AppStorageV2 } from '@kit.ArkUI';
import { initKasaya } from 'kasaya';
import { Config } from '../common/Config';

/**
 * 应用全局会话状态 — AppStorageV2 仅支持 class 类型，通过 @ObservedV2 + @Trace 实现。
 */
@ObservedV2
class AppSessionState {
  @Trace isLoggedIn: boolean = false;
}

/**
 * YeDall EntryAbility — 对齐 Flutter main.dart + SplashPage 启动逻辑。
 *
 * SplashPage（pages/Index）负责 restoreSession() → HomePage 或 LoginPage。
 *
 * Kasaya 在 onCreate 最早注入，保证任意页面、服务在访问 Token / ApiClient 前已完成配置。
 */
export default class EntryAbility extends UIAbility {
  private readonly TAG = 'YeDall_EntryAbility';

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    super.onCreate(want, launchParam);
    initKasaya(
      { authBaseUrl: Config.AUTH_BASE_URL, requestTimeoutMs: Config.REQUEST_TIMEOUT },
      { onLoggedInChanged: (loggedIn: boolean) => {
        const session = AppStorageV2.connect(AppSessionState, () => new AppSessionState());
        if (session) {
          session.isLoggedIn = loggedIn;
        }
      } }
    );
    hilog.info(0x0000, this.TAG, 'Kasaya init OK (auth base: %{public}s)', Config.AUTH_BASE_URL);
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    hilog.info(0x0000, this.TAG, 'onWindowStageCreate');
    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(0x0000, this.TAG,
          'Failed to load page, code: %{public}d, message: %{public}s',
          err.code, err.message);
        return;
      }
      hilog.info(0x0000, this.TAG, 'Succeeded in loading SplashPage');
    });
  }

  onWindowStageDestroy(): void {
    hilog.info(0x0000, this.TAG, 'onWindowStageDestroy');
  }

  onForeground(): void {
    hilog.info(0x0000, this.TAG, 'onForeground');
  }

  onBackground(): void {
    hilog.info(0x0000, this.TAG, 'onBackground');
  }
}
