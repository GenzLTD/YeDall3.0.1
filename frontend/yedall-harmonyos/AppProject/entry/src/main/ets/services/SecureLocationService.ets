// SecureLocationService.ets — 基于 HMS trustedAppService 的安全地理位置服务
// 从 Ctrl4U-HarmonyOS 原始代码中找回补齐
// 对从 GPS 硬件获取的地理位置进行 attestation 签名，确保位置未被篡改

import { trustedAppService } from '@kit.DeviceSecurityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN = 0x0000;
const TAG = 'SecureLocationService';

export interface SecureLocationData {
  latitude: number;
  longitude: number;
  accuracy: number;
  altitude: number;
  timestamp: number;
  signature: string;
  /** 初始化证明上下文返回的证书链摘要 */
  certificate?: string;
}

export interface SecureLocationResult {
  success: boolean;
  message: string;
  data?: SecureLocationData;
}

/**
 * 构建创建证明密钥的参数
 */
function createAttestOptions(): trustedAppService.AttestOptions {
  return {
    properties: [
      {
        tag: trustedAppService.AttestTag.ATTEST_TAG_ALGORITHM,
        value: trustedAppService.AttestKeyAlg.ATTEST_ALG_ECC
      },
      {
        tag: trustedAppService.AttestTag.ATTEST_TAG_KEY_SIZE,
        value: trustedAppService.AttestKeySize.ATTEST_ECC_KEY_SIZE_256
      }
    ]
  };
}

/**
 * 构建初始化证明会话的参数
 */
function initAttestOptions(): trustedAppService.AttestOptions {
  return {
    properties: [
      {
        tag: trustedAppService.AttestTag.ATTEST_TAG_DEVICE_TYPE,
        value: trustedAppService.AttestType.ATTEST_TYPE_LOCATION
      },
      {
        tag: trustedAppService.AttestTag.ATTEST_TAG_DEVICE_ID,
        value: BigInt(0) // 安全地理位置场景下该参数不生效
      }
    ]
  };
}

/**
 * 构建结束证明会话的参数
 */
function finalizeAttestOptions(): trustedAppService.AttestOptions {
  return {
    properties: [
      {
        tag: trustedAppService.AttestTag.ATTEST_TAG_DEVICE_TYPE,
        value: trustedAppService.AttestType.ATTEST_TYPE_LOCATION
      }
    ]
  };
}

/**
 * 客户端仅做签名存在性检查；权威验签应在服务端用华为证书完成
 */
function clientSignatureLooksPresent(signature: string): boolean {
  return signature.length > 8;
}

export class SecureLocationService {
  /**
   * 获取安全地理位置（基于 HMS trustedAppService）
   * 流程：创建证明密钥 → 初始化证明会话 → 获取安全地理位置 → 结束证明会话
   */
  static async getSecureLocation(): Promise<SecureLocationResult> {
    const createOpts = createAttestOptions();
    const initOpts = initAttestOptions();
    let certHint: string | undefined;

    try {
      // 1. 创建证明密钥（失败不中断流程，可能密钥已存在）
      try {
        await trustedAppService.createAttestKey(createOpts);
        hilog.info(DOMAIN, TAG, '证明密钥创建成功');
      } catch (inner) {
        const be = inner as BusinessError;
        hilog.warn(DOMAIN, TAG, 'createAttestKey（可能密钥已存在）: %{public}d %{public}s', be.code, be.message);
      }

      // 2. 初始化证明会话
      const challenge = `yedall-${Date.now()}`;
      const attestRet = await trustedAppService.initializeAttestContext(challenge, initOpts);
      if (attestRet.certChains && attestRet.certChains.length > 0) {
        const chain0 = attestRet.certChains[0];
        certHint = chain0.length > 256
          ? `${chain0.substring(0, 256)}…`
          : chain0;
      }
      hilog.info(DOMAIN, TAG, '证明会话初始化成功');

      // 3. 获取安全地理位置（精度优先，30s 超时）
      const secure = await trustedAppService.getCurrentSecureLocation(
        30000,
        trustedAppService.LocatingPriority.PRIORITY_ACCURACY
      );
      const loc = secure.originalLocation;
      const signature = `${secure.signature}`;

      if (!clientSignatureLooksPresent(signature)) {
        hilog.warn(DOMAIN, TAG, '位置签名数据长度不足');
        return {
          success: false,
          message: '未获取到有效的位置签名数据，请在服务端完成验签前勿视为已通过'
        };
      }

      hilog.info(DOMAIN, TAG, '安全地理位置获取成功 lat=%{public}f lng=%{public}f',
        loc.latitude, loc.longitude);

      return {
        success: true,
        message: '安全地理位置验证通过（客户端已拿到签名；权威校验请在服务端进行）',
        data: {
          latitude: loc.latitude,
          longitude: loc.longitude,
          accuracy: loc.accuracy,
          altitude: loc.altitude,
          timestamp: loc.timestamp,
          signature,
          certificate: certHint
        }
      };
    } catch (err) {
      const e = err as BusinessError;
      hilog.error(DOMAIN, TAG, 'getSecureLocation failed: %{public}d %{public}s', e.code, e.message);

      let errorMessage = '安全地理位置服务异常';
      switch (e.code) {
        case 201:
          errorMessage = '权限被拒绝，请检查定位与大致定位权限';
          break;
        case 401:
          errorMessage = '请求参数无效';
          break;
        case 801:
          errorMessage = '设备不支持或未开放可信应用安全定位能力';
          break;
        case 1011500012:
          errorMessage = '证明上下文未初始化';
          break;
        case 1011500013:
          errorMessage = '证明密钥已过期';
          break;
        case 1011500014:
          errorMessage = '定位服务不可用';
          break;
        case 1011500015:
          errorMessage = '定位开关未开启';
          break;
        case 1011500016:
          errorMessage = '获取安全地理位置失败';
          break;
        default:
          if (e.message.indexOf('未开通') >= 0 || e.message.indexOf('whitelist') >= 0) {
            errorMessage = '请先联系华为开通可信应用服务（白名单）';
          }
          break;
      }

      return {
        success: false,
        message: `${errorMessage}（${e.code}）`
      };
    } finally {
      // 4. 结束证明会话
      try {
        await trustedAppService.finalizeAttestContext(finalizeAttestOptions());
        hilog.info(DOMAIN, TAG, '证明会话已结束');
      } catch (fin) {
        const fe = fin as BusinessError;
        hilog.warn(DOMAIN, TAG, 'finalizeAttestContext: %{public}d %{public}s', fe.code, fe.message);
      }
    }
  }
}
