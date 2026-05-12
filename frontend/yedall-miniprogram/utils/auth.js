/**
 * Token 生命周期管理 — 对齐 Flutter `core/auth_manager.dart`
 *
 * - restoreSession() 启动恢复
 * - handleLogin() 登录后存储
 * - refreshAccessToken() 刷新（排队防并发）
 * - 过期前 5 分钟自动刷新
 * - 401 时自动重试（由 api.js 调用）
 * 
 * ⚠️ USE_MOCK 模式：直接返回已登录状态，无需真实后端
 */
const storage = require('./storage.js')
const config = require('./config.js')

// ======== MOCK 模式常量 ======== //
const MOCK_TOKEN = 'mock_access_token_123456'
const MOCK_REFRESH_TOKEN = 'mock_refresh_token_789012'
const MOCK_USER_ID = 'mock_user_001'
const MOCK_EXPIRY_MS = Date.now() + (7 * 24 * 60 * 60 * 1000) // 7 天后过期

let refreshTimer = null
let isRefreshing = false
let refreshQueue = [] // [{ resolve, reject }]
let isLoggedIn = false
let currentUserId = null

// ---- init ---- //

/**
 * 启动时调用：从存储恢复 Token。
 * 返回 true 表示已登录可进首页，false 需跳登录。
 */
async function restoreSession() {
  // ======== 非 MOCK 模式：清除残留的 MOCK token ======== //
  if (!config.USE_MOCK) {
    const token = storage.getAccessToken()
    // MOCK token 特征：以 'mock_' 开头
    if (token && token.startsWith('mock_')) {
      console.info('[YeDall][Auth] 检测到 MOCK token，已清除，请重新登录')
      storage.clearAll()
      return false
    }
  }
  // ======== 结束 ======== //

  // ======== MOCK 模式 ======== //
  if (config.USE_MOCK) {
    console.info('[YeDall][MOCK] 模拟登录状态')

    // 初始化 mock token（如果不存在）
    if (!storage.getAccessToken()) {
      storage.saveLogin({
        accessToken: MOCK_TOKEN,
        refreshToken: MOCK_REFRESH_TOKEN,
        userId: MOCK_USER_ID,
        expiryMs: MOCK_EXPIRY_MS
      })
    }

    currentUserId = MOCK_USER_ID
    isLoggedIn = true
    return true
  }
  // ======== MOCK 模式结束 ======== //

  const token = storage.getAccessToken()
  const expiryMs = storage.getTokenExpiryMs()

  if (!token || !expiryMs) return false

  const now = Date.now()
  if (now >= expiryMs) {
    // Token 已过期，尝试用 refresh token 刷新
    try {
      const newToken = await doRefresh()
      if (!newToken) {
        storage.clearAll()
        return false
      }
    } catch (e) {
      storage.clearAll()
      return false
    }
  }

  currentUserId = storage.getUserId()
  isLoggedIn = true
  startRefreshTimer()
  return true
}

// ---- login ---- //

async function handleLogin({ accessToken, refreshToken, userId, expiresInSeconds }) {
  const expiryMs = Date.now() + (expiresInSeconds * 1000)

  storage.saveLogin({
    accessToken,
    refreshToken,
    userId,
    expiryMs
  })

  currentUserId = userId
  isLoggedIn = true
  startRefreshTimer()
}

// ---- refresh ---- //

/**
 * 外部调用刷新（如 401 拦截器）。
 * 已在刷新中则加入等待队列。
 */
function refreshAccessToken() {
  if (isRefreshing) {
    return new Promise((resolve, reject) => {
      refreshQueue.push({ resolve, reject })
    })
  }
  return doRefresh()
}

async function doRefresh() {
  isRefreshing = true

  try {
    const rt = storage.getRefreshToken()
    if (!rt) throw new Error('No refresh token')

    const res = await new Promise((resolve, reject) => {
      wx.request({
        url: `${config.authBaseUrl}/api/auth/refresh`,
        method: 'POST',
        header: { 'Content-Type': 'application/json' },
        data: { refresh_token: rt },
        timeout: 10000,
        success: resolve,
        fail: reject
      })
    })

    if (res.statusCode === 200) {
      const body = res.data
      const data = body.data
      const newToken = data.token
      const newRefreshToken = data.refreshToken || rt
      const expiresIn = data.expiresIn || 7200

      const expiryMs = Date.now() + (expiresIn * 1000)

      storage.saveLogin({
        accessToken: newToken,
        refreshToken: newRefreshToken,
        userId: currentUserId,
        expiryMs
      })

      startRefreshTimer()

      // 通知等待队列
      resolveQueue(newToken)
      return newToken
    }

    // 刷新失败 → 强制登出
    await forceLogout()
    resolveQueue(null)
    return null
  } catch (e) {
    resolveQueue(null)
    return null
  } finally {
    isRefreshing = false
  }
}

// ---- timer ---- //

function startRefreshTimer() {
  if (refreshTimer) clearTimeout(refreshTimer)

  const expiryMs = storage.getTokenExpiryMs()
  if (!expiryMs) return

  const now = Date.now()
  const remainingMs = expiryMs - now
  const delayMs = remainingMs - 300000 // 提前 5 分钟 = 300000ms

  if (delayMs <= 0) {
    doRefresh()
    return
  }

  refreshTimer = setTimeout(doRefresh, delayMs)
}

function stopRefreshTimer() {
  if (refreshTimer) {
    clearTimeout(refreshTimer)
    refreshTimer = null
  }
}

// ---- logout ---- //

async function logout() {
  // ======== MOCK 模式 ======== //
  if (config.USE_MOCK) {
    console.info('[YeDall][MOCK] 退出模拟登录')
    await forceLogout()
    return
  }
  // ======== MOCK 模式结束 ======== //

    try {
      const token = storage.getAccessToken()
      if (token) {
        wx.request({
          url: `${config.authBaseUrl}/api/auth/logout`,
          method: 'POST',
          header: {
            'Content-Type': 'application/json',
            'Authorization': `Bearer ${token}`
          },
          data: {},
          timeout: 10000
        })
      }
    } catch (_) {
    // 登出请求失败不影响本地清理
  }
  await forceLogout()
}

async function forceLogout() {
  stopRefreshTimer()
  isLoggedIn = false
  currentUserId = null
  storage.clearAll()
}

// ---- helpers ---- //

function resolveQueue(token) {
  const q = refreshQueue
  refreshQueue = []
  q.forEach(({ resolve }) => resolve(token))
}

function getIsLoggedIn() {
  return isLoggedIn
}

function getUserIdFn() {
  return currentUserId
}

function getAccessTokenFn() {
  return storage.getAccessToken()
}

module.exports = {
  restoreSession,
  handleLogin,
  refreshAccessToken,
  logout,
  getIsLoggedIn,
  getUserId: getUserIdFn,
  getAccessToken: getAccessTokenFn
}
