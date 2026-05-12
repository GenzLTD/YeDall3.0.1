/**
 * 统一 HTTP 客户端 — 对齐 Flutter `core/api_client.dart`
 *
 * - 自动注入 Authorization: Bearer
 * - 401 时调用 auth.refreshAccessToken() 后重试 1 次
 * - 统一错误处理
 * 
 * ⚠️ USE_MOCK 模式：拦截请求，直接返回模拟数据
 */
const config = require('./config.js')

// ======== MOCK 数据 ======== //
const MOCK_DEVICES = {
  statusCode: 200,
  data: {
    code: 0,
    message: 'success',
    data: [
      {
        id: 'device_001',
        name: '智能门锁 A1',
        type: 'lock',
        status: 'online',
        battery: 85,
        lastSeen: Date.now() - 300000,
        room: '客厅'
      },
      {
        id: 'device_002',
        name: '温湿度传感器 B2',
        type: 'sensor',
        status: 'online',
        battery: 62,
        lastSeen: Date.now() - 60000,
        room: '卧室',
        temperature: 24.5,
        humidity: 45
      },
      {
        id: 'device_003',
        name: '智能窗帘 C3',
        type: 'curtain',
        status: 'online',
        battery: 100,
        lastSeen: Date.now() - 120000,
        room: '客厅',
        position: 75
      },
      {
        id: 'device_004',
        name: '智能灯泡 D4',
        type: 'light',
        status: 'offline',
        battery: null,
        lastSeen: Date.now() - 3600000,
        room: '厨房'
      }
    ]
  }
}

const MOCK_HEALTH = {
  statusCode: 200,
  data: { status: 'ok', mock: true }
}

// ======== MOCK 拦截器 ======== //
function mockResponse(mockData) {
  return Promise.resolve(mockData)
}

function isMockPath(path) {
  if (!config.USE_MOCK) return false
  if (path.includes('/health')) return true
  if (path.includes('/api/devices')) return true
  if (path.includes('/api/auth/')) return true
  return false
}

function getMockResponse(path) {
  if (path.includes('/health')) return MOCK_HEALTH
  if (path.includes('/api/devices')) return MOCK_DEVICES
  return { statusCode: 200, data: { code: 0, data: null } }
}

/**
 * 发起请求。options.header.X-Skip-Auth 跳过 Token 注入。
 */
function request(url, options = {}) {
  // ======== MOCK 模式拦截 ======== //
  if (isMockPath(url)) {
    console.info(`[YeDall][MOCK] 拦截请求: ${options.method || 'GET'} ${url}`)
    return mockResponse(getMockResponse(url))
  }
  // ======== MOCK 模式结束 ======== //

  const skipAuth = options.header && options.header['X-Skip-Auth']
  const headers = {
    'Content-Type': 'application/json',
    ...(options.header || {})
  }

  // 删除标记头（不发送给后端）
  if (skipAuth) {
    delete headers['X-Skip-Auth']
  }

  function doRequest(skipToken) {
    const finalHeaders = { ...headers }
    if (!skipAuth && !skipToken) {
      const auth = require('./auth.js')
      const token = auth.getAccessToken()
      if (token) {
        finalHeaders['Authorization'] = `Bearer ${token}`
      }
    }
    return new Promise((resolve, reject) => {
      wx.request({
        url,
        method: options.method || 'GET',
        data: options.data,
        header: finalHeaders,
        timeout: options.timeout || 10000,
        success: resolve,
        fail: reject
      })
    })
  }

  return new Promise((resolve, reject) => {
    doRequest(false).then(async (res) => {
      if (res.statusCode === 401 && !skipAuth) {
        const auth = require('./auth.js')
        const newToken = await auth.refreshAccessToken()
        if (newToken) {
          try {
            const retryRes = await doRequest(false)
            resolve(retryRes)
          } catch (e) {
            reject(e)
          }
        } else {
          // 刷新失败 → 跳转登录页
          wx.reLaunch({ url: '/pages/login/login' })
          reject(new Error('Token expired, redirecting to login'))
        }
      } else {
        resolve(res)
      }
    }).catch(reject)
  })
}

// ---- 便捷方法 ---- //

function get(url, headers) {
  return request(url, { method: 'GET', header: headers })
}

function post(url, data, headers) {
  return request(url, { method: 'POST', data, header: headers })
}

function put(url, data, headers) {
  return request(url, { method: 'PUT', data, header: headers })
}

function del(url, headers) {
  return request(url, { method: 'DELETE', header: headers })
}

// ---- 对接后端 ---- //

async function checkAuthHealth() {
  const res = await request(`${config.authBaseUrl}/health`)
  return res
}

async function checkDeviceHealth() {
  const res = await request(`${config.deviceBaseUrl}/health`)
  return res
}

async function checkAiHealth() {
  const res = await request(`${config.aiBaseUrl}/health`)
  return res
}

module.exports = {
  request,
  get,
  post,
  put,
  del,
  checkAuthHealth,
  checkDeviceHealth,
  checkAiHealth
}
