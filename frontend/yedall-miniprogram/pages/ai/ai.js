// pages/ai/ai.js — AI 对话（对齐 HarmonyOS AiChatContent.ets）
const api = require('../../utils/api.js')
const config = require('../../utils/config.js')

Page({
  data: {
    messages: [],
    inputText: '',
    isLoading: false,
    isStreaming: false,
    streamingContent: '',
    conversationId: null,
    conversations: [],
    showSidebar: false,
    scrollToMessage: ''
  },

  onShow() {
    this.loadConversations()
    // 添加系统欢迎消息（对齐 HarmonyOS addSystemMessage）
    if (this.data.messages.length === 0) {
      this.addSystemMessage('你好！我是 YeDall 智能助手，可以帮你管理设备、规划场景。试试说"打开客厅的灯"或"帮我设置回家模式"。')
    }
  },

  // 加载对话列表（对齐 HarmonyOS loadConversations()）
  async loadConversations() {
    try {
      const res = await api.get(`${config.aiBaseUrl}/api/conversations`)
      if (res.statusCode === 200) {
        this.setData({ conversations: res.data.data || [] })
      } else if (res.statusCode === 404) {
        // AI 服务尚未实现对话列表接口，静默处理
        this.setData({ conversations: [] })
      }
    } catch (e) {
      // 静默失败，AI 服务可能未启动
      this.setData({ conversations: [] })
    }
  },

  // 加载历史对话（对齐 HarmonyOS loadHistory()）
  async loadHistory(e) {
    const convId = e.currentTarget.dataset.id
    try {
      const res = await api.get(`${config.aiBaseUrl}/api/conversations/${convId}/messages`)
      if (res.statusCode === 200) {
        this.setData({
          messages: res.data.data || [],
          conversationId: convId,
          showSidebar: false
        })
        this.scrollToBottom()
      }
    } catch (e) {
      wx.showToast({ title: '加载历史失败', icon: 'none' })
    }
  },

  // 添加系统消息（对齐 HarmonyOS addSystemMessage()）
  addSystemMessage(content) {
    const messages = this.data.messages
    messages.push({
      messageId: `sys_${Date.now()}`,
      conversationId: '',
      role: 'system',
      content: content,
      createdAt: Date.now()
    })
    this.setData({ messages })
  },

  // 发送消息（对齐 HarmonyOS sendMessage()）
  async sendMessage() {
    const text = this.data.inputText.trim()
    if (!text || this.data.isStreaming) return

    const now = Date.now()

    // 添加用户消息
    const userMsg = {
      messageId: `user_${now}`,
      conversationId: this.data.conversationId || '',
      role: 'user',
      content: text,
      createdAt: now
    }
    const messages = [...this.data.messages, userMsg]
    this.setData({
      messages,
      inputText: '',
      isLoading: true,
      isStreaming: true,
      streamingContent: ''
    })
    this.scrollToBottom()

    // 添加 AI 消息占位
    const aiMsg = {
      messageId: `ai_${now}`,
      conversationId: this.data.conversationId || '',
      role: 'assistant',
      content: '',
      createdAt: now
    }
    this.setData({
      messages: [...this.data.messages, aiMsg]
    })

    // 发送到后端（对齐 HarmonyOS SseClient.streamChat()）
    try {
      // 使用 wx.request 进行 SSE 流式请求
      const that = this
      wx.request({
        url: `${config.aiBaseUrl}/api/chat`,
        method: 'POST',
        header: {
          'Content-Type': 'application/json',
          'Authorization': `Bearer ${require('../../utils/storage.js').getAccessToken()}`
        },
        data: {
          message: text,
          conversation_id: that.data.conversationId,
          stream: true
        },
        timeout: 10000,
        success(res) {
          if (res.statusCode === 200) {
            const fullText = res.data.data?.content || '对话完成'
            that.onStreamDone(fullText, res.data.data?.conversation_id)
          } else {
            that.onStreamError(new Error('对话失败'))
          }
        },
        fail(err) {
          that.onStreamError(err)
        }
      })

      // TODO: 实现真正的 SSE 流式输出
      // 目前使用普通请求模拟（仅 MOCK 模式）
      if (config.USE_MOCK) {
        setTimeout(() => {
          const fullText = `收到你的消息："${text}"。\n\nMock 回复：我正在学习如何更好地帮助你管理智能设备。`
          this.onStreamDone(fullText, this.data.conversationId || 'mock_conv_001')
        }, 1000)
      }
    } catch (e) {
      this.onStreamError(e)
    }
  },

  // 流式输出 token（对齐 HarmonyOS onToken）
  onStreamToken(token) {
    const streamingContent = this.data.streamingContent + token
    const messages = [...this.data.messages]
    const lastMsg = messages[messages.length - 1]
    if (lastMsg && lastMsg.role === 'assistant') {
      lastMsg.content = streamingContent
    }
    this.setData({
      streamingContent,
      messages
    })
    this.scrollToBottom()
  },

  // 流式输出完成（对齐 HarmonyOS onDone）
  onStreamDone(fullText, convId) {
    const messages = [...this.data.messages]
    const lastMsg = messages[messages.length - 1]
    if (lastMsg && lastMsg.role === 'assistant') {
      lastMsg.content = fullText
      if (convId && !this.data.conversationId) {
        lastMsg.conversationId = convId
      }
    }
    this.setData({
      messages,
      isLoading: false,
      isStreaming: false,
      streamingContent: ''
    })
    if (convId) {
      this.setData({ conversationId: convId })
      this.loadConversations()
    }
  },

  // 流式输出错误（对齐 HarmonyOS onError）
  onStreamError(err) {
    wx.showToast({ title: `对话失败: ${err.message || err.errMsg || '未知错误'}`, icon: 'none' })
    this.setData({
      isLoading: false,
      isStreaming: false,
      streamingContent: ''
    })
    // 移除空的 AI 消息
    const messages = this.data.messages.filter(m => m.content !== '')
    this.setData({ messages })
  },

  // 输入事件（对齐 HarmonyOS TextArea.onChange））
  onInput(e) {
    this.setData({ inputText: e.detail.value })
  },

  // 开始新对话（对齐 HarmonyOS startNewChat()）
  startNewChat() {
    this.setData({
      conversationId: null,
      messages: [],
      showSidebar: false
    })
    this.addSystemMessage('开始新对话。试试说"打开客厅的灯"或"帮我设置回家模式"。')
  },

  // 切换侧边栏（对齐 HarmonyOS showSidebar）
  toggleSidebar() {
    this.setData({ showSidebar: !this.data.showSidebar })
  },

  // 滚动到底部
  scrollToBottom() {
    setTimeout(() => {
      const messages = this.data.messages
      if (messages.length > 0) {
        this.setData({
          scrollToMessage: `msg-${messages.length - 1}`
        })
      }
    }, 100)
  }
})
