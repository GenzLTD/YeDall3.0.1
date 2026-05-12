/**
 * 后端 API 基地址 — 与 Flutter AppConfig / 仓库根 .env.example 对齐。
 *
 * 环境切换：
 * - dev（默认）：127.0.0.1 本地 Docker
 * - staging：局域网 IP（真机预览）
 * - prod：HTTPS 生产域名
 *
 * 真机调试：开发者工具 → 详情 → 本地设置 → 勾选「不校验合法域名」。
 * 正式环境需在小程序后台配置 request 合法域名 + HTTPS。
 */
const USE_MOCK = false // ⚠️ 已禁用 MOCK 模式，请确保 Docker 后端已启动
const ENV_MODE = 'dev' // dev | staging | prod — 手动切换或从编译参数注入

const HOSTS = {
  dev: {
    auth: 'http://127.0.0.1:3001',
    device: 'http://127.0.0.1:3002',
    ai: 'http://127.0.0.1:3003'
  },
  staging: {
    auth: 'http://192.168.1.10:3001',
    device: 'http://192.168.1.10:3002',
    ai: 'http://192.168.1.10:3003'
  },
  prod: {
    auth: 'https://api.yedall.com',
    device: 'https://api.yedall.com',
    ai: 'https://api.yedall.com'
  }
}

const host = HOSTS[ENV_MODE] || HOSTS.dev

module.exports = {
  USE_MOCK,  // 开发调试模式标识
  ENV_MODE,
  authBaseUrl: host.auth,
  deviceBaseUrl: host.device,
  aiBaseUrl: host.ai,
  isDev: ENV_MODE === 'dev',
  isStaging: ENV_MODE === 'staging',
  isProd: ENV_MODE === 'prod'
}
