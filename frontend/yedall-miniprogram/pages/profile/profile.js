// pages/profile/profile.js — 我的（对齐 HarmonyOS MyProfileTab）
const auth = require('../../utils/auth.js')
const config = require('../../utils/config.js')

Page({
  data: {
    userId: '',
    userName: 'YeDall 用户',
    userIdText: '未登录'
  },

  onShow() {
    this.loadUserInfo()
  },

  // 加载用户信息（对齐 HarmonyOS getUserNameText / getUserIdText）
  loadUserInfo() {
    const uid = auth.getUserId()
    if (uid) {
      // 截取后 6 位作为显示名称（对齐 HarmonyOS 逻辑）
      const len = uid.length
      const suffix = len > 12 ? uid.substring(len - 6) : uid
      this.setData({
        userId: uid,
        userName: `用户 ${suffix}`,
        userIdText: `ID: ${uid.substring(0, 8)}…`
      })
    } else {
      this.setData({
        userId: '',
        userName: 'YeDall 用户',
        userIdText: '未登录'
      })
    }
  },

  // 跳转到 Ctrl4U（对齐 HarmonyOS onGoToCtrl4U）
  onGoToCtrl4U() {
    wx.showToast({ title: 'Ctrl4U 开发中', icon: 'none' })
  },

  // 跳转到设备列表（对齐 HarmonyOS currentTab = 0）
  onGoToDevices() {
    wx.switchTab({ url: '/pages/devices/devices' })
  },

  // 跳转到设备列表（对齐 HarmonyOS currentTab = 0）
  onGoToDevices() {
    wx.switchTab({ url: '/pages/devices/devices' })
  },

  // 跳转到设置（对齐 HarmonyOS SettingsPage）
  onGoToSettings() {
    wx.showToast({ title: '设置页面开发中', icon: 'none' })
  },

  // 显示帮助（对齐 HarmonyOS 帮助与反馈）
  onShowHelp() {
    wx.showToast({ title: '帮助与反馈开发中', icon: 'none' })
  },

  // 退出登录（对齐 HarmonyOS onLogout）
  async onLogout() {
    wx.showModal({
      title: '提示',
      content: '确定要退出登录吗？',
      success: async (res) => {
        if (res.confirm) {
          await auth.logout()
          wx.reLaunch({ url: '/pages/login/login' })
        }
      }
    })
  }
})
