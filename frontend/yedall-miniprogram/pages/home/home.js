// pages/home/home.js — 首页（对齐 HarmonyOS HomePage.ets）
const api = require('../../utils/api.js')
const config = require('../../utils/config.js')
const auth = require('../../utils/auth.js')

Page({
  data: {
    showMenu: false,
    unreadCount: 3,
    deviceCount: 0,
    onlineCount: 0,
    memberCount: 3,
    isPlaying: false,
    quickDevices: [],
    userName: 'YeDall 用户',
    userIdText: '未登录'
  },

  onShow() {
    this.loadUserInfo()
    this.loadQuickDevices()
  },

  // ---- 用户信息 ----
  loadUserInfo() {
    const uid = auth.getUserId()
    if (uid) {
      const len = uid.length
      const suffix = len > 12 ? uid.substring(len - 6) : uid
      this.setData({
        userName: `用户 ${suffix}`,
        userIdText: `ID: ${uid.substring(0, 8)}…`
      })
    }
  },

  // ---- 快捷设备 ----
  async loadQuickDevices() {
    try {
      const res = await api.get(`${config.deviceBaseUrl}/api/devices`)
      if (res.statusCode === 200) {
        const list = res.data.data || []
        const onlineCount = list.filter(d => d.status === 'online').length
        // 取前 4 个设备作为快捷控制
        const quickDevices = list.slice(0, 4).map(d => ({
          id: d.id,
          name: d.name || '未命名',
          type: d.type || 'unknown',
          status: d.status || 'offline'
        }))
        // 不足 4 个用占位填充
        while (quickDevices.length < 4) {
          quickDevices.push({ id: '', name: '', type: 'empty', status: 'offline' })
        }
        this.setData({
          deviceCount: list.length,
          onlineCount,
          quickDevices
        })
      }
    } catch (e) {
      // 使用模拟数据
      this.setData({
        deviceCount: 4,
        onlineCount: 2,
        quickDevices: [
          { id: '1', name: '智能灯带', type: 'light', status: 'online' },
          { id: '2', name: '客厅空调', type: 'ac', status: 'offline' },
          { id: '3', name: '智能插座', type: 'switch', status: 'online' },
          { id: '', name: '添加设备', type: 'add', status: 'offline' }
        ]
      })
    }
  },

  // ---- 顶部栏操作 ----
  toggleMenu() {
    this.setData({ showMenu: !this.data.showMenu })
  },

  onNotification() {
    wx.showToast({ title: `有 ${this.data.unreadCount} 条未读消息`, icon: 'none' })
  },

  // ---- 视频/动画交互 ----
  onPlayAnimation() {
    this.setData({ isPlaying: true })
    setTimeout(() => {
      this.setData({ isPlaying: false })
    }, 3000)
  },

  // ---- 快捷设备点击 ----
  onQuickDeviceTap(e) {
    const id = e.currentTarget.dataset.id
    if (id) {
      wx.navigateTo({ url: `/pages/device-detail/detail?id=${id}` })
    }
  },

  onAddDevice() {
    wx.showToast({ title: 'BLE 扫描（开发中）', icon: 'none' })
  },

  // ---- 导航 ----
  onGoToDevices() {
    wx.switchTab({ url: '/pages/devices/devices' })
  },

  onGoToAI() {
    wx.navigateTo({ url: '/pages/ai/ai' })
  },

  onGoToProfile() {
    wx.switchTab({ url: '/pages/profile/profile' })
  },

  onGoToCtrl4U() {
    wx.showToast({ title: 'Ctrl4U 开发中', icon: 'none' })
  },

  onGoToSettings() {
    wx.showToast({ title: '设置开发中', icon: 'none' })
  },

  onGoToMembers() {
    wx.showToast({ title: '成员管理开发中', icon: 'none' })
  },

  onGoToMessages() {
    wx.showToast({ title: `有 ${this.data.unreadCount} 条未读消息`, icon: 'none' })
  },

  // ---- 菜单操作 ----
  async onLogout() {
    this.setData({ showMenu: false })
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
