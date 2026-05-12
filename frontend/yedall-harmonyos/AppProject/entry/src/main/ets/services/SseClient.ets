// services/SseClient.ets
// SSE (Server-Sent Events) 流式消费客户端 — 用于 AI 实时对话
//
// 支持两种模式：
// 1. 后端代理模式（默认）：调用本地后端 /api/ai/chat/stream，后端代理转发 DeepSeek
// 2. DeepSeek 直连模式（调试）：直连 https://api.deepseek.com/v1/chat/completions
//
// 注意：HarmonyOS 中 dataReceive 事件仅 requestInStream() 触发

import { http } from '@kit.NetworkKit'
import { util } from '@kit.ArkTS'
import { Config } from '../common/Config'
import { getAccessToken } from '../common/TokenStorage'
import { BusinessError } from '@kit.BasicServicesKit'

export interface SseCallbacks {
  onToken: (token: string) => void
  onDone: (fullText: string, conversationId: string) => void
  onError: (error: Error) => void
  onStateChange?: (state: SseState) => void
}

export enum SseState {
  CONNECTING = 'connecting',
  STREAMING = 'streaming',
  DONE = 'done',
  ERROR = 'error'
}

/** ai-brain-service SSE data 行：{"type":"content","text":"..."} 或错误载荷 */
function extractYeDallStreamDelta(parsed: Record<string, Object>): string {
  const token = parsed['token']
  if (typeof token === 'string' && token.length > 0) {
    return token
  }
  const text = parsed['text']
  if (typeof text === 'string') {
    return text
  }
  return ''
}

function extractYeDallStreamError(parsed: Record<string, Object>): string | null {
  const typ = parsed['type']
  if (typ === 'error') {
    const msg = parsed['message']
    return typeof msg === 'string' ? msg : '服务端返回错误'
  }
  return null
}

/** DeepSeek API 消息格式（对齐 OpenAI Chat API） */
export interface DeepSeekMessage {
  role: 'system' | 'user' | 'assistant'
  content: string
}

export class SseClient {
  private static activeRequest: http.HttpRequest | null = null

  /**
   * 发起 SSE 流式对话请求（后端代理模式）
   */
  static async streamChat(
    message: string,
    conversationId: string | null,
    callbacks: SseCallbacks
  ): Promise<void> {
    if (Config.isDeepSeekDirect) {
      // DeepSeek 直连模式：将单条消息转为 messages 数组
      const messages: DeepSeekMessage[] = [{ role: 'user', content: message }]
      return SseClient.streamChatDeepSeek(messages, callbacks)
    }

    // 后端代理模式（原有逻辑）
    const req = http.createHttp()
    SseClient.activeRequest = req

    let fullText = ''
    let buffer = ''
    let resolvedConversationId = conversationId || ''
    let hasError: boolean = false

    const textDecoderOptions: util.TextDecoderOptions = {
      fatal: false,
      ignoreBOM: true
    }
    const decoder: util.TextDecoder = util.TextDecoder.create('utf-8', textDecoderOptions)

    callbacks.onStateChange?.(SseState.CONNECTING)

    req.on('headersReceive', (header: Object) => {
      console.info('[SSE] Headers received:', JSON.stringify(header))
      callbacks.onStateChange?.(SseState.STREAMING)
    })

    req.on('dataReceive', (data: ArrayBuffer) => {
      if (hasError) return
      try {
        const chunk: string = decoder.decodeToString(new Uint8Array(data), { stream: true })
        buffer += chunk

        const events: string[] = buffer.split('\n\n')
        buffer = events.pop() || ''

        for (const event of events) {
          const trimmed: string = event.trim()
          if (!trimmed) continue

          const lines: string[] = trimmed.split('\n')
          for (const line of lines) {
            if (line.startsWith('data: ')) {
              const jsonStr: string = line.substring(6).trim()

              if (jsonStr === '[DONE]') {
                callbacks.onDone(fullText, resolvedConversationId)
                callbacks.onStateChange?.(SseState.DONE)
                return
              }

              try {
                const parsed: Record<string, Object> = JSON.parse(jsonStr)

                const errMsg: string | null = extractYeDallStreamError(parsed)
                if (errMsg !== null) {
                  hasError = true
                  callbacks.onError(new Error(errMsg))
                  callbacks.onStateChange?.(SseState.ERROR)
                  return
                }

                const delta: string = extractYeDallStreamDelta(parsed)
                if (delta.length > 0) {
                  fullText += delta
                  callbacks.onToken(delta)
                }

                if (parsed['conversationId']) {
                  resolvedConversationId = parsed['conversationId'] as string
                }
              } catch (_parseErr) {
                // 跳过无法解析的行
              }
            }
          }
        }
      } catch (err) {
        console.error('[SSE] Parse error:', JSON.stringify(err))
      }
    })

    req.on('dataEnd', () => {
      if (hasError) return
      if (buffer.trim()) {
        const lastLine: string = buffer.trim()
        if (lastLine.startsWith('data: ') && lastLine !== 'data: [DONE]') {
          const jsonStr: string = lastLine.substring(6)
          try {
            const parsed: Record<string, Object> = JSON.parse(jsonStr)
            const errMsg: string | null = extractYeDallStreamError(parsed)
            if (errMsg !== null) {
              hasError = true
              callbacks.onError(new Error(errMsg))
              callbacks.onStateChange?.(SseState.ERROR)
              return
            }
            const delta: string = extractYeDallStreamDelta(parsed)
            if (delta.length > 0) {
              fullText += delta
              callbacks.onToken(delta)
            }
          } catch (_e) { /* ignore */ }
        }
      }
      if (!hasError) {
        callbacks.onDone(fullText, resolvedConversationId)
        callbacks.onStateChange?.(SseState.DONE)
      }
    })

    try {
      const token: string | null = await getAccessToken()
      // 与 ai-brain ChatRequest 对齐：message + session_id（原 conversationId 字段后端不识别）
      const body: string = JSON.stringify({
        message: message,
        session_id: conversationId || undefined
      })

      req.requestInStream(`${Config.AI_BASE_URL}/api/ai/chat/stream`, {
        method: http.RequestMethod.POST,
        header: {
          'Content-Type': 'application/json',
          'Authorization': token ? `Bearer ${token}` : '',
          'Accept': 'text/event-stream'
        },
        extraData: body,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 10000,
        readTimeout: Config.SSE_TIMEOUT,
        usingProtocol: http.HttpProtocol.HTTP1_1
      }).catch((err: BusinessError) => {
        hasError = true
        const errorMsg: string = `SSE 请求失败: ${err.message}`
        callbacks.onError(new Error(errorMsg))
        callbacks.onStateChange?.(SseState.ERROR)
        SseClient.activeRequest = null
      })
    } catch (err) {
      hasError = true
      const errorMsg: string = err instanceof Error ? err.message : JSON.stringify(err)
      callbacks.onError(new Error(errorMsg))
      callbacks.onStateChange?.(SseState.ERROR)
      SseClient.activeRequest = null
    }
  }

  /**
   * 发起 SSE 流式对话请求（DeepSeek API 直连模式）
   *
   * 对齐 DeepSeek Chat Completions API：
   *   POST https://api.deepseek.com/v1/chat/completions
   *   Body: { model, messages: [{role, content}], stream: true }
   *   响应: SSE data: {"choices":[{"delta":{"content":"..."}}]} ... data: [DONE]
   */
  static async streamChatDeepSeek(
    messages: DeepSeekMessage[],
    callbacks: SseCallbacks
  ): Promise<void> {
    // 安全防护：直连模式需要配置有效的 API 密钥
    if (!Config.DEEPSEEK_API_KEY) {
      callbacks.onError(new Error('DeepSeek 直连模式未配置 API 密钥，请切换到后端代理模式或配置有效密钥'))
      callbacks.onStateChange?.(SseState.ERROR)
      return
    }

    const req = http.createHttp()
    SseClient.activeRequest = req

    let fullText = ''
    let buffer = ''
    let hasError: boolean = false

    const textDecoderOptions: util.TextDecoderOptions = {
      fatal: false,
      ignoreBOM: true
    }
    const decoder: util.TextDecoder = util.TextDecoder.create('utf-8', textDecoderOptions)

    callbacks.onStateChange?.(SseState.CONNECTING)

    req.on('headersReceive', (header: Object) => {
      console.info('[SSE-DS] Headers received:', JSON.stringify(header))
      callbacks.onStateChange?.(SseState.STREAMING)
    })

    req.on('dataReceive', (data: ArrayBuffer) => {
      if (hasError) return
      try {
        const chunk: string = decoder.decodeToString(new Uint8Array(data), { stream: true })
        buffer += chunk

        // DeepSeek SSE 格式: "data: {...}\n\n"
        const events: string[] = buffer.split('\n\n')
        buffer = events.pop() || ''

        for (const event of events) {
          const trimmed: string = event.trim()
          if (!trimmed) continue

          const lines: string[] = trimmed.split('\n')
          for (const line of lines) {
            if (!line.startsWith('data: ')) continue

            const jsonStr: string = line.substring(6).trim()

            if (jsonStr === '[DONE]') {
              callbacks.onDone(fullText, '') // DeepSeek 无 conversationId
              callbacks.onStateChange?.(SseState.DONE)
              return
            }

            try {
              const parsed: Record<string, Object> = JSON.parse(jsonStr)
              // DeepSeek 响应格式: { choices: [{ delta: { content: "..." } }] }
              const choices: Object | undefined = parsed['choices']
              if (choices !== undefined && Array.isArray(choices) && (choices as Object[]).length > 0) {
                const firstChoice: Record<string, Object> = (choices as Object[])[0] as Record<string, Object>
                const delta: Object | undefined = firstChoice['delta']
                if (delta !== undefined) {
                  const content: string = (delta as Record<string, Object>)['content'] as string || ''
                  if (content) {
                    fullText += content
                    callbacks.onToken(content)
                  }
                }
                // 检查 finish_reason，如果为 "stop" 则表示流结束
                const finishReason: string = firstChoice['finish_reason'] as string || ''
                if (finishReason === 'stop') {
                  callbacks.onDone(fullText, '')
                  callbacks.onStateChange?.(SseState.DONE)
                  return
                }
              }
            } catch (_parseErr) {
              // 跳过无法解析的行
            }
          }
        }
      } catch (err) {
        console.error('[SSE-DS] Parse error:', JSON.stringify(err))
      }
    })

    req.on('dataEnd', () => {
      if (hasError) return
      if (buffer.trim()) {
        const lastLine: string = buffer.trim()
        if (lastLine.startsWith('data: ') && lastLine !== 'data: [DONE]') {
          const jsonStr: string = lastLine.substring(6)
          try {
            const parsed: Record<string, Object> = JSON.parse(jsonStr)
            const choices: Object | undefined = parsed['choices']
            if (choices !== undefined && Array.isArray(choices) && (choices as Object[]).length > 0) {
              const firstChoice: Record<string, Object> = (choices as Object[])[0] as Record<string, Object>
              const delta: Object | undefined = firstChoice['delta']
              if (delta !== undefined) {
                const content: string = (delta as Record<string, Object>)['content'] as string || ''
                if (content) {
                  fullText += content
                  callbacks.onToken(content)
                }
              }
            }
          } catch (_e) { /* ignore */ }
        }
      }
      if (!hasError) {
        callbacks.onDone(fullText, '')
        callbacks.onStateChange?.(SseState.DONE)
      }
    })

    try {
      const body: string = JSON.stringify({
        model: Config.DEEPSEEK_MODEL,
        messages: messages,
        stream: true
      })

      const apiUrl: string = `${Config.DEEPSEEK_BASE_URL}/v1/chat/completions`

      req.requestInStream(apiUrl, {
        method: http.RequestMethod.POST,
        header: {
          'Content-Type': 'application/json',
          'Authorization': `Bearer ${Config.DEEPSEEK_API_KEY}`,
          'Accept': 'text/event-stream'
        },
        extraData: body,
        expectDataType: http.HttpDataType.STRING,
        connectTimeout: 10000,
        readTimeout: Config.SSE_TIMEOUT,
        usingProtocol: http.HttpProtocol.HTTP1_1
      }).catch((err: BusinessError) => {
        hasError = true
        const errorMsg: string = `DeepSeek API 请求失败: ${err.message}`
        callbacks.onError(new Error(errorMsg))
        callbacks.onStateChange?.(SseState.ERROR)
        SseClient.activeRequest = null
      })
    } catch (err) {
      hasError = true
      const errorMsg: string = err instanceof Error ? err.message : JSON.stringify(err)
      callbacks.onError(new Error(errorMsg))
      callbacks.onStateChange?.(SseState.ERROR)
      SseClient.activeRequest = null
    }
  }

  /** 中断当前 SSE 连接 */
  static abort(): void {
    if (SseClient.activeRequest) {
      SseClient.activeRequest.off('headersReceive')
      SseClient.activeRequest.off('dataReceive')
      SseClient.activeRequest.off('dataEnd')
      SseClient.activeRequest.destroy()
      SseClient.activeRequest = null
    }
  }
}
