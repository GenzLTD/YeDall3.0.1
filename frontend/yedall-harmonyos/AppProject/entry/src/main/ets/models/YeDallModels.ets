// models/YeDallModels.ets
// YeDall 3.0.1 统一数据模型 — 与后端 Rust API 返回结构严格对齐

// ==================== 设备域 ====================

export interface DeviceInfo {
  deviceId: string;       // 设备唯一 ID（BLE MAC 或 SN）
  name: string;           // 设备名称（用户可编辑）
  model: string;          // 设备型号
  type: DeviceType;       // 设备分类
  online: boolean;        // 在线状态
  firmwareVersion: string; // 固件版本
  lastSeen: number;       // 最后在线时间戳
  shadow?: DeviceShadow;  // 设备影子（期望 vs 上报）
}

export enum DeviceType {
  LIGHT = 'light',
  SWITCH = 'switch',
  SENSOR = 'sensor',
  LOCK = 'lock',
  THERMOSTAT = 'thermostat',
  RING = 'ring',          // 智能戒指（BLE）
  UNKNOWN = 'unknown'
}

export interface DeviceShadow {
  desired: Record<string, Object>;   // 期望状态
  reported: Record<string, Object>;  // 上报状态
  version: number;                   // 影子版本号
  timestamp: number;                 // 更新时间戳
}

export interface DeviceCommand {
  action: string;                    // 指令名称（如 "turn_on"、"set_brightness"）
  params?: Record<string, Object>;   // 指令参数
  source?: string;                   // 指令来源（"user" = 用户显式操作）
}

export interface DeviceCommandResult {
  success: boolean;
  message?: string;
  newState?: Record<string, Object>;
}

// ==================== AI 域 ====================

export interface Conversation {
  conversationId: string;
  title: string;                     // 对话标题（首条消息截取）
  modelType: string;                 // 使用的 AI 模型
  messageCount: number;
  lastMessage: string;               // 最后一条消息摘要
  createdAt: number;
  updatedAt: number;
}

export interface ChatMessage {
  messageId: string;
  conversationId: string;
  role: 'user' | 'assistant' | 'system';
  content: string;
  tokens?: number;
  createdAt: number;
}

export interface SseTokenEvent {
  token: string;                     // 增量 token
  conversationId?: string;           // 新对话时返回
}

export interface SseDoneEvent {
  conversationId: string;
  fullText: string;
  tokens: number;
  deviceContext?: DeviceContextBrief; // AI 识别的设备上下文
}

export interface DeviceContextBrief {
  deviceId: string;
  deviceName: string;
  capability: string;                // 设备能力描述
}

export interface SceneSuggestion {
  sceneId: string;
  name: string;                      // 场景名称（如 "回家模式"）
  description: string;
  actions: SceneAction[];
}

export interface SceneAction {
  deviceId: string;
  command: string;
  params?: Record<string, Object>;
}

// ==================== 通用 ====================

export interface ApiResponse<T> {
  code: number;                      // 0 = 成功
  message: string;
  data: T;
}

export interface PaginatedData<T> {
  items: T[];
  total: number;
  page: number;
  pageSize: number;
}
