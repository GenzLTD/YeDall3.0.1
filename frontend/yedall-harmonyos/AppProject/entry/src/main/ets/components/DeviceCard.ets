// components/DeviceCard.ets
// 设备列表卡片 — 图标 / 名称 / 型号 / 在线状态（Glass UI）

import { DeviceInfo, DeviceType } from '../models/YeDallModels';
import { StatusDot } from './StatusDot';

const GLASS_BG = 'rgba(255, 255, 255, 0.58)';
const GLASS_BORDER = 'rgba(255, 255, 255, 0.35)';

@Component
export struct DeviceCard {
  @Prop device: DeviceInfo;
  onTap?: () => void;

  build() {
    Row() {
      Text(this.getIcon(this.device.type))
        .fontSize(28)
        .width(48).height(48)
        .textAlign(TextAlign.Center)
        .backgroundColor('#F0F4FF')
        .borderRadius(12)

      Column({ space: 4 }) {
        Text(this.device.name || '未命名设备')
          .fontSize(16)
          .fontWeight(FontWeight.Medium)
          .fontColor('#1A1A1A')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })

        Row({ space: 4 }) {
          StatusDot({ online: this.device.online, dotSize: 8 })
          Text(this.device.online ? '在线' : '离线')
            .fontSize(12)
            .fontColor(this.device.online ? '#4CAF50' : '#999')
          if (this.device.model) {
            Text('·')
              .fontSize(12).fontColor('#CCC')
            Text(this.device.model)
              .fontSize(12).fontColor('#999')
              .maxLines(1)
          }
        }
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
      .margin({ left: 12 })

      Text('›')
        .fontSize(24)
        .fontColor('#CCC')
    }
    .width('100%')
    .padding(16)
    .backgroundColor(GLASS_BG)
    .backgroundBlurStyle(BlurStyle.Regular, { colorMode: ThemeColorMode.SYSTEM })
    .borderRadius(12)
    .border({ width: 0.5, color: GLASS_BORDER })
    .onClick(() => {
      this.onTap?.();
    })
  }

  private getIcon(type: DeviceType): string {
    const iconMap: Record<string, string> = {
      [DeviceType.LIGHT]: '💡',
      [DeviceType.SWITCH]: '🔌',
      [DeviceType.SENSOR]: '📡',
      [DeviceType.LOCK]: '🔒',
      [DeviceType.THERMOSTAT]: '🌡',
      [DeviceType.RING]: '💍',
      [DeviceType.UNKNOWN]: '❓'
    };
    return iconMap[type] ?? iconMap[DeviceType.UNKNOWN];
  }
}
