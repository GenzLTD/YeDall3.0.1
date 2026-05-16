//! Zervi AI Client - DeepSeek API 封装
//!
//! 提供 DeepSeek V4 API 的同步/流式调用能力，支持：
//! - Chat completion
//! - Streaming response
//! - System prompt 注入
//!
//! # Example
//!
//! ```rust,no_run
//! use zervi_ai_client::DeepSeekClient;
//!
//! #[tokio::main]
//! async fn main() -> anyhow::Result<()> {
//!     let client = DeepSeekClient::new(
//!         "your-api-key",
//!         "https://api.deepseek.com",
//!         "deepseek-chat",
//!     );
//!
//!     let messages = vec![
//!         zervi_ai_client::types::ChatMessage {
//!             role: "user".into(),
//!             content: "Hello!".into(),
//!         },
//!     ];
//!
//!     let response = client.chat(&messages).await?;
//!     println!("Response: {:?}", response);
//!
//!     Ok(())
//! }
//! ```

pub mod error;
pub mod types;

use error::{AiClientError, Result};
use reqwest::Client;
use std::time::Duration;
use types::*;

/// DeepSeek AI 客户端
#[derive(Clone)]
pub struct DeepSeekClient {
    client: Client,
    api_key: String,
    base_url: String,
    model: String,
    /// 与 `with_timeout` 传入值一致；HTTP 超时已由 `client` 承载
    #[allow(dead_code)]
    timeout: Duration,
}

impl DeepSeekClient {
    /// 创建新的 DeepSeek 客户端
    ///
    /// # Arguments
    /// * `api_key` - DeepSeek API 密钥
    /// * `base_url` - API 基础 URL（默认 https://api.deepseek.com）
    /// * `model` - 模型名称（如 deepseek-chat）
    pub fn new(
        api_key: impl Into<String>,
        base_url: impl Into<String>,
        model: impl Into<String>,
    ) -> Self {
        Self {
            client: Client::builder()
                .timeout(Duration::from_secs(120))
                .build()
                .expect("Failed to create HTTP client"),
            api_key: api_key.into(),
            base_url: base_url.into(),
            model: model.into(),
            timeout: Duration::from_secs(120),
        }
    }

    /// 创建带自定义超时的客户端
    pub fn with_timeout(
        api_key: impl Into<String>,
        base_url: impl Into<String>,
        model: impl Into<String>,
        timeout: Duration,
    ) -> Self {
        let client = Client::builder()
            .timeout(timeout)
            .build()
            .expect("Failed to create HTTP client");

        Self {
            client,
            api_key: api_key.into(),
            base_url: base_url.into(),
            model: model.into(),
            timeout,
        }
    }

    /// 设置模型
    pub fn with_model(mut self, model: impl Into<String>) -> Self {
        self.model = model.into();
        self
    }

    /// 同步聊天请求
    pub async fn chat(&self, messages: &[ChatMessage]) -> Result<ChatResponse> {
        let request = ChatRequest {
            model: self.model.clone(),
            messages: messages.to_vec(),
            stream: Some(false),
            max_tokens: Some(4096),
            temperature: Some(0.7),
            top_p: Some(0.95),
        };

        let url = format!("{}/chat/completions", self.base_url);

        let response = self
            .client
            .post(&url)
            .header("Authorization", format!("Bearer {}", self.api_key))
            .header("Content-Type", "application/json")
            .json(&request)
            .send()
            .await
            .map_err(|e| AiClientError::Network(e.to_string()))?;

        if !response.status().is_success() {
            let status = response.status();
            let body = response.text().await.unwrap_or_default();
            tracing::error!("DeepSeek API error: {} - {}", status, body);
            return Err(AiClientError::ApiError(status.as_u16(), body));
        }

        let chat_response: ChatResponse = response
            .json()
            .await
            .map_err(|e| AiClientError::Parse(e.to_string()))?;

        Ok(chat_response)
    }

    /// 流式聊天请求
    pub async fn chat_stream(
        &self,
        messages: &[ChatMessage],
    ) -> Result<impl futures::Stream<Item = Result<StreamDelta>>> {
        let request = ChatRequest {
            model: self.model.clone(),
            messages: messages.to_vec(),
            stream: Some(true),
            max_tokens: Some(4096),
            temperature: Some(0.7),
            top_p: Some(0.95),
        };

        let url = format!("{}/chat/completions", self.base_url);

        let response = self
            .client
            .post(&url)
            .header("Authorization", format!("Bearer {}", self.api_key))
            .header("Content-Type", "application/json")
            .json(&request)
            .send()
            .await
            .map_err(|e| AiClientError::Network(e.to_string()))?;

        if !response.status().is_success() {
            let status = response.status();
            let body = response.text().await.unwrap_or_default();
            tracing::error!("DeepSeek API error: {} - {}", status, body);
            return Err(AiClientError::ApiError(status.as_u16(), body));
        }

        let stream = response.bytes_stream();
        Ok(stream_filter(stream))
    }

    /// 构建 YeDall 系统提示词
    pub fn build_yedall_system_prompt(&self, device_context: Option<&str>) -> String {
        let mut prompt = String::from(
            r#"你是 YeDall 智能物联网平台的 AI 助手 YeDall AI。
你的职责是：
1. 理解用户的自然语言设备控制指令
2. 生成设备操作建议
3. 回答关于设备状态的问题
4. 帮助用户创建自动化场景

YeDall 平台支持的设备类型：ESP32 设备、智能灯泡、智能插座、空调、传感器等。
"#,
        );

        if let Some(ctx) = device_context {
            prompt.push_str("\n\n当前设备上下文：\n");
            prompt.push_str(ctx);
        }

        prompt
    }
}

/// 过滤 SSE 流中的 data 行
fn stream_filter(
    stream: impl futures::Stream<Item = std::result::Result<bytes::Bytes, reqwest::Error>>,
) -> impl futures::Stream<Item = Result<StreamDelta>> {
    use futures::StreamExt;

    stream.filter_map(|chunk| async move {
        match chunk {
            Ok(bytes) => {
                let text = String::from_utf8_lossy(&bytes);
                // 解析 SSE 格式: data: {"..."}
                for line in text.lines() {
                    let line = line.trim();
                    if line.starts_with("data:") {
                        let json_str = line.trim_start_matches("data:").trim();
                        if json_str == "[DONE]" {
                            return None;
                        }
                        if let Ok(delta) = serde_json::from_str::<StreamChunk>(json_str) {
                            if let Some(choice) = delta.choices.first() {
                                return Some(Ok(StreamDelta {
                                    content: choice.delta.content.clone().unwrap_or_default(),
                                    finish_reason: choice.finish_reason.clone(),
                                }));
                            }
                        }
                    }
                }
                None
            }
            Err(e) => Some(Err(AiClientError::Network(e.to_string()))),
        }
    })
}
