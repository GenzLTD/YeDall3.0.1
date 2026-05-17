// cycling/services/ScanService.ets
// 扫码解锁服务 — 封装 ScanKit

import { scanBarcode, scanCore } from '@kit.ScanKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { ScanResult } from '../models/RideModels';

const DOMAIN = 0x0000;
const TAG = 'RideScanSvc';

type ScanCallback = (result: ScanResult | null, error?: string) => void;

export class ScanService {
  /**
   * 启动扫码，解析二维码获取单车信息
   */
  static startScan(uiContext: UIContext, onResult: ScanCallback): void {
    const options: scanBarcode.ScanOptions = {
      scanTypes: [scanCore.ScanType.QR_CODE],
      enableMultiMode: false,
      enableAlbum: true
    };

    try {
      scanBarcode.startScanForResult(uiContext.getHostContext(), options)
        .then((result: scanBarcode.ScanResult) => {
          const parsed = ScanService.parseScanResult(result.originalValue);
          if (parsed) {
            hilog.info(DOMAIN, TAG, '扫码成功: bikeId=%{public}s', parsed.bikeId);
            onResult(parsed);
          } else {
            hilog.warn(DOMAIN, TAG, '无法解析二维码数据: %{public}s', result.originalValue);
            onResult(null, '无法识别的二维码，请扫描单车二维码');
          }
        })
        .catch((error: BusinessError) => {
          hilog.error(DOMAIN, TAG, '扫码失败: %{public}d %{public}s', error.code, error.message);
          onResult(null, `扫码失败: ${error.message}`);
        });
    } catch (error) {
      const e = error as BusinessError;
      hilog.error(DOMAIN, TAG, '启动扫码异常: %{public}d %{public}s', e.code, e.message);
      onResult(null, `启动扫码失败: ${e.message}`);
    }
  }

  /**
   * 解析二维码内容 — 支持多种格式
   * 示例：yedall://bike/ABC123?code=xxxx
   */
  private static parseScanResult(rawValue: string): ScanResult | null {
    // 尝试 URL 格式解析
    if (rawValue.startsWith('yedall://bike/')) {
      const afterScheme = rawValue.substring('yedall://bike/'.length);
      const questionIdx = afterScheme.indexOf('?');
      const bikeId = questionIdx >= 0 ? afterScheme.substring(0, questionIdx) : afterScheme;
      let bikeNumber = bikeId;
      let unlockCode: string | undefined;

      if (questionIdx >= 0) {
        const queryStr = afterScheme.substring(questionIdx + 1);
        const kvPairs = queryStr.split('&');
        for (let i = 0; i < kvPairs.length; i++) {
          const eqIdx = kvPairs[i].indexOf('=');
          if (eqIdx > 0) {
            const key = kvPairs[i].substring(0, eqIdx);
            const val = kvPairs[i].substring(eqIdx + 1);
            if (key === 'no') bikeNumber = val;
            if (key === 'code') unlockCode = val;
          }
        }
      }
      return {
        bikeId: bikeId,
        bikeNumber: bikeNumber,
        unlockCode: unlockCode
      };
    }

    // 尝试纯 JSON 格式
    try {
      const parsed = JSON.parse(rawValue) as Record<string, Object>;
      if (parsed['bikeId'] && typeof parsed['bikeId'] === 'string') {
        return {
          bikeId: parsed['bikeId'] as string,
          bikeNumber: (parsed['bikeNumber'] as string) || (parsed['bikeId'] as string),
          unlockCode: parsed['unlockCode'] as string | undefined
        };
      }
    } catch (_) {
      // 不是 JSON，继续尝试其他格式
    }

    // 尝试简单的 bikeId 格式 (如 "B12345")
    if (/^[A-Z0-9]{4,16}$/.test(rawValue.trim())) {
      return {
        bikeId: rawValue.trim(),
        bikeNumber: rawValue.trim()
      };
    }

    return null;
  }
}
