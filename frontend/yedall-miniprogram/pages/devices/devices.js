// pages/devices/devices.js — 设备列表（参照 HarmonyOS DeviceListContent.ets）
const api = require('../../utils/api.js')
const config = require('../../utils/config.js')

Page({
  data: {
    devices: [],
    onlineCount: 0,
    isLoading: true,
    isRefreshing: false,
    errorMsg: ''
  },

  onShow() {
    // 每次切回 tab 刷新列表
    this.loadDevices()
  },

  onPullDownRefresh() {
    this.setData({ isRefreshing: true })
    this.loadDevices().then(() => {
      wx.stopPullDownRefresh()
      this.setData({ isRefreshing: false })
    })
  },

  async loadDevices() {
    this.setData({ errorMsg: '', isLoading: true })
    try {
      const res = await api.get(`${config.deviceBaseUrl}/api/devices`)
      if (res.statusCode === 200) {
        const list = res.data.data || []
        // 计算在线设备数量（小程序 WXML 不支持箭头函数，需要预先计算）
        const onlineCount = list.filter(d => d.status === 'online').length
        this.setData({ devices: list, onlineCount, isLoading: false })
      } else {
        this.setData({ errorMsg: res.data?.message || '加载失败', isLoading: false })
      }
    } catch (e) {
      this.setData({ errorMsg: '网络请求失败', isLoading: false })
    }
  },

  onDeviceTap(e) {
    const id = e.currentTarget.dataset.id
    if (id) {
      wx.navigateTo({ url: `/pages/device-detail/detail?id=${id}` })
    }
  },

  onScanTap() {
    wx.showToast({ title: 'BLE 扫描（开发中）', icon: 'none' })
  }
})
