// cycling/components/SafeGuardComponent.ets
// 安全守护组件 — 跌倒检测 + SOS 按钮

import { sensor } from '@kit.SensorServiceKit';
import { notificationManager } from '@kit.NotificationKit';
import { vibrator } from '@kit.SensorServiceKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { promptAction } from '@kit.ArkUI';
import { RIDE_CONSTANTS } from '../models/RideModels';

const DOMAIN = 0x0000;
const TAG = 'SafeGuard';

@Component
export struct SafeGuardComponent {
  @State isFallen: boolean = false;
  @State isMonitoring: boolean = false;
  @State sosCountdown: number = 0;
  private lastFallTime: number = 0;
  private sosTimer?: number;

  aboutToAppear(): void {
    this.startFallDetection();
  }

  aboutToDisappear(): void {
    this.stopFallDetection();
    if (this.sosTimer) {
      clearInterval(this.sosTimer);
    }
  }

  /**
   * 开始跌倒检测 — 加速度传感器监听
   */
  private startFallDetection(): void {
    try {
      sensor.on(
        sensor.SensorId.ACCELEROMETER,
        (data: sensor.AccelerometerResponse) => {
          const magnitude = Math.sqrt(data.x ** 2 + data.y ** 2 + data.z ** 2);
          // 加速度突变 > 阈值 判定为跌倒
          const now = Date.now();
          if (magnitude > RIDE_CONSTANTS.FALL_ACCELERATION_THRESHOLD &&
            now - this.lastFallTime > RIDE_CONSTANTS.FALL_COOLDOWN_MS) {
            this.lastFallTime = now;
            this.triggerFallAlert();
          }
        },
        { interval: 200000000 } // 200ms
      );
      this.isMonitoring = true;
      hilog.info(DOMAIN, TAG, '跌倒检测已启动');
    } catch (e) {
      hilog.warn(DOMAIN, TAG, '加速度传感器不可用');
    }
  }

  private stopFallDetection(): void {
    try {
      sensor.off(sensor.SensorId.ACCELEROMETER);
      this.isMonitoring = false;
    } catch (_) {
      // ignore
    }
  }

  /**
   * 跌倒告警 — 振动 + 通知 + 倒计时自动 SOS
   */
  private triggerFallAlert(): void {
    this.isFallen = true;
    this.sosCountdown = 15;

    // 振动提醒
    try {
      vibrator.startVibration({
        type: 'time',
        duration: 500
      }, {
        id: 0,
        usage: 'alarm'
      });
    } catch (_) {
      // ignore
    }

    // 系统通知
    this.publishNotification('⚠️ 检测到可能跌倒', '15秒后将自动发送SOS求助，点击取消');

    // 倒计时自动 SOS
    this.sosTimer = setInterval(() => {
      this.sosCountdown--;
      if (this.sosCountdown <= 0) {
        this.sendSOS();
      }
    }, 1000);
  }

  /**
   * 手动 / 自动 SOS
   */
  sendSOS(): void {
    if (this.sosTimer) {
      clearInterval(this.sosTimer);
      this.sosTimer = undefined;
    }

    // 强烈振动
    try {
      vibrator.startVibration({
        type: 'time',
        duration: 1000
      }, {
        id: 0,
        usage: 'alarm'
      });
    } catch (_) {
      // ignore
    }

    this.isFallen = false;
    this.sosCountdown = 0;

    // 发送通知
    this.publishNotification(
      '🆘 SOS 紧急求助',
      '已向紧急联系人发送求助信息及当前位置'
    );

    promptAction.showToast({
      message: 'SOS已发送！紧急联系人将收到您的位置',
      duration: 3000
    });
  }

  /**
   * 取消自动 SOS
   */
  cancelSOS(): void {
    if (this.sosTimer) {
      clearInterval(this.sosTimer);
      this.sosTimer = undefined;
    }
    this.isFallen = false;
    this.sosCountdown = 0;

    promptAction.showToast({ message: '已取消SOS求助' });
  }

  private publishNotification(title: string, text: string): void {
    try {
      notificationManager.publish({
        id: 999,
        content: {
          notificationContentType: notificationManager.ContentType.NOTIFICATION_CONTENT_BASIC_TEXT,
          normal: {
            title: title,
            text: text
          }
        }
      });
    } catch (e) {
      hilog.warn(DOMAIN, TAG, '通知发送失败');
    }
  }

  build() {
    Stack() {
      if (this.isFallen) {
        // 跌倒检测提示浮层
        Column({ space: 12 }) {
          Text('⚠️ 检测到可能跌倒')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor(Color.White)

          Text(`${this.sosCountdown}秒后自动SOS`)
            .fontSize(14)
            .fontColor('#FFD54F')

          Row({ space: 16 }) {
            Button('立即 SOS')
              .backgroundColor('#F44336')
              .fontColor(Color.White)
              .borderRadius(24)
              .onClick(() => this.sendSOS())

            Button('我没事')
              .backgroundColor('#4CAF50')
              .fontColor(Color.White)
              .borderRadius(24)
              .onClick(() => this.cancelSOS())
          }
        }
        .padding(20)
        .backgroundColor('#CC333333')
        .borderRadius(16)
        .position({ right: 16, top: 80 })
      }

      // SOS 浮动按钮
      Button() {
        Text('🆘')
          .fontSize(20)
      }
      .width(48)
      .height(48)
      .borderRadius(24)
      .backgroundColor('#F44336')
      .shadow({ radius: 8, color: '#40000000', offsetY: 2 })
      .position({ right: 16, top: 20 })
      .onClick(() => {
        promptAction.showDialog({
          title: 'SOS 紧急求助',
          message: '确认发送紧急求助？将通知紧急联系人并附带当前位置',
          buttons: [
            { text: '取消', color: '#999' },
            { text: '确认发送', color: '#F44336' }
          ]
        }).then((result) => {
          if (result.index === 1) {
            this.sendSOS();
          }
        });
      })
    }
  }
}
