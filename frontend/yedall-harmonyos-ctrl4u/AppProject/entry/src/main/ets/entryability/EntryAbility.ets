import UIAbility from '@ohos.app.ability.UIAbility';
import window from '@ohos.window';
import hilog from '@ohos.hilog';

export default class EntryAbility extends UIAbility {
  private readonly TAG = 'Ctrl4U_EntryAbility';

  onWindowStageCreate(windowStage: window.WindowStage): void {
    hilog.info(0x0000, this.TAG, 'onWindowStageCreate');
    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(0x0000, this.TAG, 'Failed to load page, code: %{public}d, message: %{public}s',
          err.code, err.message);
        return;
      }
      hilog.info(0x0000, this.TAG, 'Succeeded in loading page.');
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
