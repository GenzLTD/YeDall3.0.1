/**
 * 后端 API 基地址 — 对齐 Flutter AppConfig / Miniprogram config.js
 *
 * 环境切换：
 * - dev（默认）：127.0.0.1 本地 Docker
 * - staging：局域网 IP（真机调试）
 * - prod：HTTPS 生产域名
 *
 * AI 端点模式：
 * - backend：通过本地后端代理调用 AI（默认）
 * - deepseek_direct：直连 DeepSeek API（调试/免后端）
 */
export enum EnvMode {
  DEV = 'dev',
  STAGING = 'staging',
  PROD = 'prod'
}

/** AI 端点模式 */
export enum AiEndpointMode {
  BACKEND = 'backend',           // 本地后端代理
  DEEPSEEK_DIRECT = 'deepseek_direct'  // 直连 DeepSeek API
}

// 当前环境（手动切换或通过编译参数注入）
const CURRENT_ENV: EnvMode = EnvMode.DEV

// 当前 AI 端点模式（调试时可切换为 AiEndpointMode.DEEPSEEK_DIRECT）
const CURRENT_AI_MODE: AiEndpointMode = AiEndpointMode.BACKEND

interface HostConfig {
  auth: string
  device: string
  ai: string
}

const HOSTS: Record<EnvMode, HostConfig> = {
  [EnvMode.DEV]: {
    // 真机调试：使用 hdc fport 端口转发，代码用 127.0.0.1
    //   hdc fport tcp:3001 tcp:3001
    //   hdc fport tcp:3002 tcp:3002
    //   hdc fport tcp:3003 tcp:3003
    // 模拟器：10.0.2.2 直接可达宿主机
    auth: 'http://127.0.0.1:3001',
    device: 'http://127.0.0.1:3002',
    ai: 'http://127.0.0.1:3003'
  },
  [EnvMode.STAGING]: {
    auth: 'http://192.168.1.10:3001',
    device: 'http://192.168.1.10:3002',
    ai: 'http://192.168.1.10:3003'
  },
  [EnvMode.PROD]: {
    auth: 'https://api.yedall.com',
    device: 'https://api.yedall.com',
    ai: 'https://api.yedall.com'
  }
}

const host = HOSTS[CURRENT_ENV] || HOSTS[EnvMode.DEV]

export class Config {
  static readonly ENV_MODE: EnvMode = CURRENT_ENV
  static readonly AI_ENDPOINT_MODE: AiEndpointMode = CURRENT_AI_MODE

  static readonly AUTH_BASE_URL: string = host.auth
  static readonly DEVICE_BASE_URL: string = host.device
  static readonly AI_BASE_URL: string = host.ai

  // DeepSeek 直连配置（仅 AI_ENDPOINT_MODE === 'deepseek_direct' 时生效）
  // 安全提醒：生产环境应禁用直连模式，AI 请求必须通过后端代理
  static readonly DEEPSEEK_API_KEY: string = '' // 已移除硬编码密钥，直连模式需配置有效密钥后方可使用
  static readonly DEEPSEEK_BASE_URL: string = 'https://api.deepseek.com'
  static readonly DEEPSEEK_MODEL: string = 'deepseek-chat' // deepseek-chat / deepseek-reasoner

  // 超时配置（毫秒）— 由原 services/ApiConfig 合并至此处
  static readonly REQUEST_TIMEOUT: number = 15000
  static readonly SSE_TIMEOUT: number = 120000

  static get isDev(): boolean { return CURRENT_ENV === EnvMode.DEV }
  static get isStaging(): boolean { return CURRENT_ENV === EnvMode.STAGING }
  static get isProd(): boolean { return CURRENT_ENV === EnvMode.PROD }
  static get isDeepSeekDirect(): boolean { return CURRENT_AI_MODE === AiEndpointMode.DEEPSEEK_DIRECT }
}
