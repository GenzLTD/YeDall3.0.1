// AI Brain Service — DeepSeek V4 API 客户端
// 支持：chat / chat_stream / reasoning modes

use crate::error::AppError;
use crate::models::ConversationMessage;
use futures::StreamExt;
use reqwest::Client;
use serde::{Deserialize, Serialize};
use std::time::Duration;

#[derive(Debug, Clone)]
pub struct DeepSeekClient {
    client: Client,
    api_key: String,
    base_url: String,
    model: String,
}

#[derive(Debug, Serialize)]
pub struct ChatMessage {
    role: String,
    content: String,
}

#[derive(Debug, Serialize)]
struct ChatPayload {
    model: String,
    messages: Vec<ChatMessage>,
    stream: bool,
    max_tokens: usize,
    #[serde(skip_serializing_if = "Option::is_none")]
    reasoning: Option<ReasoningPayload>,
}

#[derive(Debug, Serialize)]
struct ReasoningPayload {
    effort: String, // "low" | "medium" | "high"
}

#[derive(Debug, Deserialize)]
struct DeepSeekResponse {
    id: String,
    choices: Vec<Choice>,
    usage: Option<TokenUsage>,
}

#[derive(Debug, Deserialize)]
struct Choice {
    message: MessageContent,
    finish_reason: Option<String>,
}

#[derive(Debug, Deserialize)]
struct MessageContent {
    content: String,
}

#[derive(Debug, Deserialize)]
pub struct TokenUsage {
    pub prompt_tokens: u32,
    pub completion_tokens: u32,
    pub total_tokens: u32,
}

#[derive(Debug, Deserialize)]
struct StreamChunk {
    choices: Option<Vec<StreamChoice>>,
}

#[derive(Debug, Deserialize)]
struct StreamChoice {
    delta: StreamDelta,
}

#[derive(Debug, Deserialize)]
struct StreamDelta {
    content: Option<String>,
    #[serde(rename = "type")]
    delta_type: Option<String>,
    reasoning: Option<String>,
}

impl DeepSeekClient {
    pub fn new(api_key: &str, base_url: &str, model: String) -> Self {
        let client = Client::builder()
            .timeout(Duration::from_secs(120))
            .build()
            .expect("Failed to build HTTP client");

        Self {
            client,
            api_key: api_key.to_string(),
            base_url: base_url.to_string(),
            model,
        }
    }

    /// 构建系统提示词（注入设备上下文）
    pub fn build_system_prompt(device_context: &str) -> String {
        format!(
            r#"你是 YeDall 智能家居平台的核心 AI 助手。

你的职责：
1. 理解用户对智能设备的自然语言指令，转化为精确的设备操作
2. 描述设备状态、推荐自动化场景
3. 回答用户关于设备功能的问题

当前平台设备上下文：
{}

当用户请求设备操作时，请：
- 明确指出目标设备和具体操作
- 如需多设备协同，给出完整的场景方案
- 遇到不理解的设备指令，主动询问澄清

回答风格：简洁、专业、面向普通用户。"#,
            device_context
        )
    }

    /// 非流式聊天
    pub async fn chat(
        &self,
        messages: Vec<ConversationMessage>,
        system_prompt: &str,
        deep_reasoning: bool,
    ) -> Result<(String, TokenUsage), AppError> {
        let model = if deep_reasoning {
            "deepseek-v4-pro"
        } else {
            &self.model
        };

        let mut payload_messages = vec![ChatMessage {
            role: "system".to_string(),
            content: system_prompt.to_string(),
        }];

        for msg in messages {
            payload_messages.push(ChatMessage {
                role: msg.role,
                content: msg.content,
            });
        }

        let payload = ChatPayload {
            model: model.to_string(),
            messages: payload_messages,
            stream: false,
            max_tokens: 4096,
            reasoning: if deep_reasoning {
                Some(ReasoningPayload {
                    effort: "high".to_string(),
                })
            } else {
                None
            },
        };

        let resp = self
            .client
            .post(format!("{}/chat/completions", self.base_url))
            .header("Authorization", format!("Bearer {}", self.api_key))
            .header("Content-Type", "application/json")
            .json(&payload)
            .send()
            .await
            .map_err(|e| AppError::DeepSeekError(e.to_string()))?;

        let status = resp.status();
        if !status.is_success() {
            let body = resp.text().await.unwrap_or_default();
            return Err(AppError::DeepSeekError(format!(
                "API error {}: {}",
                status,
                body
            )));
        }

        let parsed: DeepSeekResponse =
            resp.json().await.map_err(|e| AppError::DeepSeekError(e.to_string()))?;

        let content = parsed
            .choices
            .first()
            .map(|c| c.message.content.clone())
            .unwrap_or_default();

        let usage = parsed.usage.unwrap_or(TokenUsage {
            prompt_tokens: 0,
            completion_tokens: 0,
            total_tokens: 0,
        });

        Ok((content, usage))
    }

    /// 流式聊天（SSE）
    pub async fn chat_stream(
        &self,
        messages: Vec<ConversationMessage>,
        system_prompt: &str,
        deep_reasoning: bool,
    ) -> Result<impl futures::Stream<Item = Result<String, AppError>>, AppError> {
        let model = if deep_reasoning {
            "deepseek-v4-pro"
        } else {
            &self.model
        };

        let mut payload_messages = vec![ChatMessage {
            role: "system".to_string(),
            content: system_prompt.to_string(),
        }];

        for msg in messages {
            payload_messages.push(ChatMessage {
                role: msg.role,
                content: msg.content,
            });
        }

        let payload = ChatPayload {
            model: model.to_string(),
            messages: payload_messages,
            stream: true,
            max_tokens: 4096,
            reasoning: if deep_reasoning {
                Some(ReasoningPayload {
                    effort: "high".to_string(),
                })
            } else {
                None
            },
        };

        let resp = self
            .client
            .post(format!("{}/chat/completions", self.base_url))
            .header("Authorization", format!("Bearer {}", self.api_key))
            .header("Content-Type", "application/json")
            .json(&payload)
            .send()
            .await
            .map_err(|e| AppError::DeepSeekError(e.to_string()))?;

        let status = resp.status();
        if !status.is_success() {
            let body = resp.text().await.unwrap_or_default();
            return Err(AppError::DeepSeekError(format!(
                "API error {}: {}",
                status,
                body
            )));
        }

        let stream = resp
            .bytes_stream()
            .map(|chunk_result| {
                chunk_result
                    .map_err(|e| AppError::DeepSeekError(e.to_string()))
            })
            .filter_map(|result| async move {
                match result {
                    Ok(bytes) => {
                        let text = String::from_utf8_lossy(&bytes).to_string();
                        // 解析 SSE data: {...}
                        for line in text.lines() {
                            if line.starts_with("data: ") {
                                let data = &line[6..];
                                if data == "[DONE]" {
                                    return None;
                                }
                                if let Ok(chunk) = serde_json::from_str::<StreamChunk>(data) {
                                    if let Some(choices) = chunk.choices {
                                        if let Some(first) = choices.into_iter().next() {
                                            if let Some(text) = first.delta.content {
                                                return Some(Ok(text));
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        None
                    }
                    Err(e) => Some(Err(e)),
                }
            });

        Ok(stream)
    }
}
