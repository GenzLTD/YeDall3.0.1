// pages/login/login.js — 登录页（对齐 Flutter LoginPage）
const auth = require('../../utils/auth.js')
const config = require('../../utils/config.js')

Page({
  data: {
    loading: false,
    error: '',
    envInfo: `Auth: ${config.authBaseUrl}`,
    isMockMode: config.USE_MOCK
  },
  async onQuickLogin() {
    this.setData({ loading: true, error: '' })

    // ======== MOCK 模式 ======== //
    if (config.USE_MOCK) {
      console.info('[YeDall][MOCK] 执行模拟登录')

      // 模拟登录成功
      await auth.handleLogin({
        accessToken: 'mock_access_token_123456',
        refreshToken: 'mock_refresh_token_789012',
        userId: 'mock_user_001',
        expiresInSeconds: 7200
      })

      this.setData({ loading: false })
      wx.switchTab({ url: '/pages/devices/devices' })
      return
    }
    // ======== MOCK 模式结束 ======== //

    try {
      const res = await new Promise((resolve, reject) => {
        wx.request({
          url: `${config.authBaseUrl}/api/auth/login`,
          method: 'POST',
          header: { 'Content-Type': 'application/json' },
          data: { type: 'quick' },
          timeout: 10000,
          success: resolve,
          fail: reject
        })
      })

      if (res.statusCode !== 200) {
        const msg = res.data?.message || '登录失败'
        this.setData({ error: msg })
        return
      }

      const data = res.data.data
      await auth.handleLogin({
        accessToken: data.token,
        refreshToken: data.refreshToken,
        userId: data.userId,
        expiresInSeconds: data.expiresIn || 7200
      })

      wx.switchTab({ url: '/pages/devices/devices' })
    } catch (e) {
      this.setData({ error: '网络请求失败: ' + (e.errMsg || String(e)) })
    } finally {
      this.setData({ loading: false })
    }
  },
  onSmsLogin() {
    // TODO: Phase 2 手机验证码登录
    wx.showToast({ title: '手机验证码登录（开发中）', icon: 'none' })
  }
})
