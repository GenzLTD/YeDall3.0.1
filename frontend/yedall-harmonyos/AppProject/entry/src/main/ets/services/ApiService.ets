// services/ApiService.ets
// 统一 HTTP 客户端 — JWT 自动注入 / Token 过期处理 / 错误统一处理
// Token 由 Kasaya TokenStorage 管理；与 entry 内 Kasaya 初始化一致

import { http } from '@kit.NetworkKit';
import { Config } from '../common/Config';
import { getAccessToken } from 'kasaya';
import type { DeviceInfo, DeviceCommand, DeviceCommandResult, Conversation, ChatMessage, ApiResponse } from '../models/YeDallModels';

interface RequestOptions {
  timeout?: number;
}

class UpdateDeviceBody {
  name: string;
  constructor(name: string) {
    this.name = name;
  }
}

export class ApiService {

  // ==================== 通用请求 ====================

  private static async request<T>(
    method: http.RequestMethod,
    url: string,
    body?: object,
    options?: RequestOptions
  ): Promise<T> {
    const req = http.createHttp();
    const headers: Record<string, string> = {
      'Content-Type': 'application/json',
      'Accept': 'application/json'
    };

    // Token 来自 Kasaya TokenStorage
    const token = await getAccessToken();
    if (token) {
      headers['Authorization'] = `Bearer ${token}`;
    }

    try {
      const response = await req.request(url, {
        method,
        header: headers,
        extraData: body ? JSON.stringify(body) : undefined,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: options?.timeout ?? Config.REQUEST_TIMEOUT,
        readTimeout: options?.timeout ?? Config.REQUEST_TIMEOUT
      });

      const statusCode = response.responseCode;

      if (statusCode === 401) {
        throw new ApiError(401, '登录已过期，请重新登录');
      }

      if (statusCode === 403) {
        throw new ApiError(403, '无权限访问');
      }

      if (statusCode === 404) {
        throw new ApiError(404, '资源不存在');
      }

      if (statusCode >= 500) {
        throw new ApiError(statusCode, '服务器内部错误，请稍后重试');
      }

      const resultStr = response.result as string;
      if (!resultStr || resultStr.length === 0) {
        return null as T;
      }

      const apiResp = JSON.parse(resultStr) as ApiResponse<T>;
      if (apiResp.code !== 0) {
        throw new ApiError(apiResp.code, apiResp.message || '请求失败');
      }

      return apiResp.data;
    } catch (err) {
      if (err instanceof ApiError) throw err;
      throw new ApiError(-1, `网络连接失败: ${JSON.stringify(err)}`);
    } finally {
      req.destroy();
    }
  }

  // ==================== 设备域 API ====================

  /** 获取设备列表 */
  static async getDevices(): Promise<DeviceInfo[]> {
    return ApiService.request<DeviceInfo[]>(http.RequestMethod.GET, `${Config.DEVICE_BASE_URL}/api/devices`) ?? [];
  }

  /** 获取设备详情 */
  static async getDeviceDetail(deviceId: string): Promise<DeviceInfo> {
    return ApiService.request<DeviceInfo>(http.RequestMethod.GET, `${Config.DEVICE_BASE_URL}/api/devices/${deviceId}`);
  }

  /** 发送设备指令 */
  static async sendDeviceCommand(deviceId: string, command: DeviceCommand): Promise<DeviceCommandResult> {
    return ApiService.request<DeviceCommandResult>(
      http.RequestMethod.POST,
      `${Config.DEVICE_BASE_URL}/api/devices/${deviceId}/control`,
      command
    );
  }

  /** 写入设备期望状态（离线指令走影子 desired） */
  static async setDesiredState(deviceId: string, desired: Record<string, Object>): Promise<void> {
    return ApiService.request<void>(
      http.RequestMethod.PUT,
      `${Config.DEVICE_BASE_URL}/api/devices/${deviceId}/shadow/desired`,
      desired
    );
  }

  /** 更新设备名称 */
  static async updateDeviceName(deviceId: string, name: string): Promise<void> {
    const body: UpdateDeviceBody = new UpdateDeviceBody(name);
    return ApiService.request<void>(
      http.RequestMethod.PUT,
      `${Config.DEVICE_BASE_URL}/api/devices/${deviceId}`,
      body
    );
  }

  // ==================== AI 域 API ====================

  /** 获取对话列表（后端暂未实现该端点时返回空数组） */
  static async getConversations(): Promise<Conversation[]> {
    try {
      return await ApiService.request<Conversation[]>(http.RequestMethod.GET, `${Config.AI_BASE_URL}/api/ai/conversations`) ?? [];
    } catch (_err) {
      // 后端未实现 conversations 端点（404）时静默返回空数组
      return [];
    }
  }

  /** 获取对话历史消息（后端暂未实现该端点时返回空数组） */
  static async getMessages(conversationId: string): Promise<ChatMessage[]> {
    try {
      return await ApiService.request<ChatMessage[]>(
        http.RequestMethod.GET,
        `${Config.AI_BASE_URL}/api/ai/conversations/${conversationId}/messages`
      ) ?? [];
    } catch (_err) {
      // 后端未实现端点时静默返回空数组
      return [];
    }
  }

  /** 删除对话（后端暂未实现该端点时静默） */
  static async deleteConversation(conversationId: string): Promise<void> {
    try {
      return await ApiService.request<void>(
        http.RequestMethod.DELETE,
        `${Config.AI_BASE_URL}/api/ai/conversations/${conversationId}`
      );
    } catch (_err) {
      // 后端未实现端点时静默
    }
  }
}

// ==================== 自定义错误类 ====================

export class ApiError extends Error {
  code: number;

  constructor(code: number, message: string) {
    super(message);
    this.code = code;
    this.name = 'ApiError';
  }

  get isUnauthorized(): boolean {
    return this.code === 401;
  }
}
