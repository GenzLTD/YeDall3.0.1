// app.js — YeDall 小程序入口（对齐 Flutter main.dart + SplashPage）
const cfg = require('./utils/config.js')
const auth = require('./utils/auth.js')

App({
  onLaunch() {
    console.info('[YeDall] env:', cfg.ENV_MODE, 'API bases:', {
      auth: cfg.authBaseUrl,
      device: cfg.deviceBaseUrl,
      ai: cfg.aiBaseUrl
    })
    // restoreSession() 由 pages/index/index.js 负责调用
    // 此处仅注入 auth 模块引用
    this.globalData.auth = auth
  },
  globalData: {
    isLoggedIn: false,
    auth: null
  }
})
