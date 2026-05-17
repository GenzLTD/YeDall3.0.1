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
// 三端对齐: MOCK 数据需包含 DeviceShadow 完整字段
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
        device_type: 'lock',
        connection_type: 'wifi',
        status: 'online',
        firmware_version: '1.2.3',
        org_id: 'org_default',
        battery: 85,
        last_seen: Date.now() - 300000,
        lastSeen: Date.now() - 300000,
        room: '客厅',
        // ✅ DeviceShadow 对齐三端规范
        shadow: {
          desired: { locked: true, auto_lock: false },
          reported: { locked: true, battery: 85 },
          delta: {},
          version: 12,
          updated_at: new Date(Date.now() - 300000).toISOString()
        }
      },
      {
        id: 'device_002',
        name: '温湿度传感器 B2',
        type: 'sensor',
        device_type: 'sensor',
        connection_type: 'ble',
        status: 'online',
        firmware_version: '2.0.1',
        org_id: 'org_default',
        battery: 62,
        last_seen: Date.now() - 60000,
        lastSeen: Date.now() - 60000,
        room: '卧室',
        temperature: 24.5,
        humidity: 45,
        // ✅ DeviceShadow 对齐三端规范
        shadow: {
          desired: { report_interval: 60 },
          reported: { temperature: 24.5, humidity: 45, battery: 62 },
          delta: { report_interval: 60 },
          version: 8,
          updated_at: new Date(Date.now() - 60000).toISOString()
        }
      },
      {
        id: 'device_003',
        name: '智能窗帘 C3',
        type: 'curtain',
        device_type: 'curtain',
        connection_type: 'hybrid',
        status: 'online',
        firmware_version: '1.5.0',
        org_id: 'org_default',
        battery: 100,
        last_seen: Date.now() - 120000,
        lastSeen: Date.now() - 120000,
        room: '客厅',
        position: 75,
        // ✅ DeviceShadow 对齐三端规范
        shadow: {
          desired: { position: 100 },
          reported: { position: 75, battery: 100 },
          delta: { position: 25 },
          version: 5,
          updated_at: new Date(Date.now() - 120000).toISOString()
        }
      },
      {
        id: 'device_004',
        name: '智能灯泡 D4',
        type: 'light',
        device_type: 'light',
        connection_type: 'wifi',
        status: 'offline',
        firmware_version: '1.1.0',
        org_id: 'org_default',
        battery: null,
        last_seen: Date.now() - 3600000,
        lastSeen: Date.now() - 3600000,
        room: '厨房',
        // ✅ DeviceShadow 对齐三端规范（离线设备）
        shadow: {
          desired: { on: false, brightness: 80 },
          reported: { on: false, brightness: 80 },
          delta: {},
          version: 3,
          updated_at: new Date(Date.now() - 3600000).toISOString()
        }
      },
      {
        id: 'device_005',
        name: 'Ctrl4U InnoX 骑行戒指',
        type: 'ring',
        device_type: 'ring',
        connection_type: 'starflash',  // ✅ StarSpark NearLink
        status: 'online',
        firmware_version: '0.9.0-beta',
        org_id: 'org_default',
        battery: 78,
        last_seen: Date.now() - 5000,
        lastSeen: Date.now() - 5000,
        room: '户外',
        // ✅ DeviceShadow 对齐三端规范
        shadow: {
          desired: { direction_light: true, horn: false, follow_mode: 'hand' },
          reported: { battery: 78, signal: 'strong', gesture: 'idle' },
          delta: {},
          version: 20,
          updated_at: new Date(Date.now() - 5000).toISOString()
        }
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
