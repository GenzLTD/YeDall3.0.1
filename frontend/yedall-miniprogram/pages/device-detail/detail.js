// pages/device-detail/detail.js — 设备详情（对齐 HarmonyOS DeviceDetailPage.ets）
const api = require('../../utils/api.js')
const config = require('../../utils/config.js')

Page({
  data: {
    deviceId: '',
    device: null,
    isLoading: true,
    isSending: false,
    errorMsg: '',
    brightness: 80,
    shadowDesired: '',
    shadowReported: '',
    lastSeenText: '从未上线'
  },

  onLoad(options) {
    if (options.id) {
      this.setData({ deviceId: options.id })
      this.loadDetail()
    }
  },

  // 加载设备详情（对齐 HarmonyOS loadDeviceDetail() + 三端 DeviceShadow 规范）
  async loadDetail() {
    this.setData({ errorMsg: '', isLoading: true })
    try {
      const res = await api.get(`${config.deviceBaseUrl}/api/devices/${this.data.deviceId}`)
      if (res.statusCode === 200) {
        const device = res.data.data || null
        if (device) {
          // 处理设备影子数据（对齐 HarmonyOS ShadowCard）
          const shadowDesired = JSON.stringify(device.shadow?.desired || {}, null, 2)
          const shadowReported = JSON.stringify(device.shadow?.reported || {}, null, 2)
          const shadowDelta = JSON.stringify(device.shadow?.delta || {}, null, 2)
          const shadowVersion = device.shadow?.version || 0
          const shadowUpdatedAt = device.shadow?.updated_at || device.shadow?.updatedAt || null

          // 格式化最后在线时间（对齐 HarmonyOS formatTime()）
          let lastSeenText = '从未上线'
          if (device.last_seen || device.lastSeen) {
            const ts = device.last_seen || device.lastSeen
            const date = new Date(ts)
            const pad = (n) => String(n).padStart(2, '0')
            lastSeenText = `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())} ${pad(date.getHours())}:${pad(date.getMinutes())}`
          }

          // 获取亮度值（如果是灯光设备）
          let brightness = 80
          if ((device.type === 'light' || device.device_type === 'light') && device.shadow?.reported?.brightness) {
            brightness = device.shadow.reported.brightness
          }

          this.setData({
            device,
            brightness,
            shadowDesired,
            shadowReported,
            shadowDelta,
            shadowVersion,
            shadowUpdatedAt,
            lastSeenText
          })
        }
      } else {
        this.setData({ errorMsg: res.data?.message || '加载失败' })
      }
    } catch (e) {
      this.setData({ errorMsg: '网络请求失败' })
    } finally {
      this.setData({ isLoading: false })
    }
  },

  // 电源开关（对齐 HarmonyOS Toggle + 三端 API: action 字段）
  async onPowerSwitch(e) {
    const isOn = e.detail.value
    this.setData({ isSending: true })
    try {
      const res = await api.post(`${config.deviceBaseUrl}/api/devices/${this.data.deviceId}/control`, {
        action: isOn ? 'turn_on' : 'turn_off'  // ✅ 三端对齐: action 而非 command
      })
      if (res.statusCode === 200) {
        wx.showToast({ title: '指令发送成功', icon: 'success' })
        // 刷新详情
        setTimeout(() => this.loadDetail(), 500)
      } else {
        wx.showToast({ title: '指令执行失败', icon: 'none' })
      }
    } catch (e) {
      wx.showToast({ title: '网络请求失败', icon: 'none' })
    } finally {
      this.setData({ isSending: false })
    }
  },

  // 亮度调节（对齐 HarmonyOS Slider + 三端 API: action 字段）
  async onBrightnessChange(e) {
    const brightness = e.detail.value
    this.setData({ brightness })
    // 发送指令（对齐 HarmonyOS sendCommand('set_brightness')）
    try {
      await api.post(`${config.deviceBaseUrl}/api/devices/${this.data.deviceId}/control`, {
        action: 'set_brightness',  // ✅ 三端对齐: action 而非 command
        params: { brightness }
      })
    } catch (e) {
      // 忽略错误，亮度调节可以离线操作
    }
  },

  // 编辑设备（开发中）
  onEdit() {
    wx.showToast({ title: '编辑功能开发中', icon: 'none' })
  }
})
