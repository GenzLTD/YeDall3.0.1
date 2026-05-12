import UIAbility from '@ohos.app.ability.UIAbility';
import window from '@ohos.window';
import hilog from '@ohos.hilog';

/**
 * YeDall EntryAbility — 对齐 Flutter main.dart + SplashPage 启动逻辑。
 *
 * SplashPage（pages/Index）负责 restoreSession() → HomePage 或 LoginPage。
 */
export default class EntryAbility extends UIAbility {
  private readonly TAG = 'YeDall_EntryAbility';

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
