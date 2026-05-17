// cycling/services/LiveViewController.ets
// 实况窗控制器 — LiveViewKit 骑行状态胶囊
// API: startLiveView / updateLiveView / stopLiveView

import { liveViewManager } from '@kit.LiveViewKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';

const DOMAIN = 0x0000;
const TAG = 'RideLiveView';

export class LiveViewController {
  private liveViewId: number = Date.now();
  private sequence: number = 0;
  private isSupported: boolean = false;

  async checkSupport(): Promise<boolean> {
    try {
      this.isSupported = await liveViewManager.isLiveViewEnabled();
      hilog.info(DOMAIN, TAG, '实况窗支持: %{public}s', String(this.isSupported));
      return this.isSupported;
    } catch (e) {
      hilog.warn(DOMAIN, TAG, '实况窗检查失败');
      return false;
    }
  }

  async startRide(distanceKm: number, durationSec: number): Promise<boolean> {
    if (!this.isSupported) {
      await this.checkSupport();
      if (!this.isSupported) return false;
    }

    try {
      this.sequence = 1;
      const durationStr = this.formatDuration(durationSec);
      const view: liveViewManager.LiveView = {
        id: this.liveViewId,
        event: 'WORKOUT',
        sequence: this.sequence,
        isMute: false,
        liveViewData: {
          primary: {
            title: '骑行中 🚴',
            content: [
              { text: '已骑行 ' },
              { text: `${distanceKm.toFixed(1)}`, textColor: '#FF2196F3' },
              { text: ' km | ' },
              { text: durationStr, textColor: '#FF2196F3' }
            ],
            keepTime: 15
          }
        }
      };

      await liveViewManager.startLiveView(view);
      hilog.info(DOMAIN, TAG, '实况窗已创建, id=%{public}d', this.liveViewId);
      return true;
    } catch (err) {
      const e = err as BusinessError;
      hilog.error(DOMAIN, TAG, '创建实况窗失败: %{public}d %{public}s', e.code, e.message);
      return false;
    }
  }

  async updateRide(distanceKm: number, durationSec: number, speedKmh: number): Promise<void> {
    if (!this.isSupported) return;

    try {
      this.sequence++;
      const durationStr = this.formatDuration(durationSec);
      const view: liveViewManager.LiveView = {
        id: this.liveViewId,
        event: 'WORKOUT',
        sequence: this.sequence,
        isMute: false,
        liveViewData: {
          primary: {
            title: '骑行中 🚴',
            content: [
              { text: `${speedKmh.toFixed(0)}`, textColor: '#FF2196F3' },
              { text: ' km/h | ' },
              { text: `${distanceKm.toFixed(1)}`, textColor: '#FF2196F3' },
              { text: ' km | ' },
              { text: durationStr, textColor: '#FF2196F3' }
            ],
            keepTime: 15
          }
        }
      };

      await liveViewManager.updateLiveView(view);
    } catch (err) {
      const e = err as BusinessError;
      hilog.warn(DOMAIN, TAG, '更新实况窗失败: %{public}s', e.message);
    }
  }

  async endRide(): Promise<void> {
    if (!this.isSupported) return;

    try {
      const view: liveViewManager.LiveView = {
        id: this.liveViewId,
        event: 'WORKOUT',
        liveViewData: {
          primary: {
            title: '骑行结束',
            content: [
              { text: '骑行已完成' }
            ],
            keepTime: 5
          }
        }
      };
      await liveViewManager.stopLiveView(view);
      hilog.info(DOMAIN, TAG, '实况窗已关闭');
    } catch (err) {
      const e = err as BusinessError;
      hilog.warn(DOMAIN, TAG, '关闭实况窗失败: %{public}s', e.message);
    }
  }

  private formatDuration(seconds: number): string {
    const h = Math.floor(seconds / 3600);
    const m = Math.floor((seconds % 3600) / 60);
    const s = Math.floor(seconds % 60);
    if (h > 0) return `${h}:${m.toString().padStart(2, '0')}:${s.toString().padStart(2, '0')}`;
    return `${m}:${s.toString().padStart(2, '0')}`;
  }
}
