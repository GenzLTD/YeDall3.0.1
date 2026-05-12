// pages/index/index.js — 启动页 Token 恢复（对齐 Flutter SplashPage）
const auth = require('../../utils/auth.js')

Page({
  data: {
    loading: true,
    message: '正在恢复会话...'
  },
  async onLoad() {
    const restored = await auth.restoreSession()

    getApp().globalData.isLoggedIn = restored

    if (!restored) {
      wx.redirectTo({ url: '/pages/login/login' })
      return
    }

    this.setData({ loading: false, message: '会话已恢复' })
    wx.switchTab({ url: '/pages/devices/devices' })
  }
})
