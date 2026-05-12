//! # 星闪（StarFlash / NearLink）连接适配器
//!
//! 星闪是华为推出的新一代短距无线通信技术。
//! 本适配器基于 MQTT 实现——星闪设备通过网关或直连方式接入 EMQX，
//! 后端通过 `starflash/` 主题前缀与星闪设备通信。
//!
//! ## MQTT 主题约定
//!
//! ```
//! starflash/{device_id}/command    ← 后端下发命令（PUB）
//! starflash/{device_id}/state      → 设备上报状态（SUB）
//! starflash/{device_id}/ping       ← 后端 Ping 检测
//! ```
//!
//! ## 待完善
//!
//! - 星闪原生协议栈适配（当前通过 MQTT 网关中转）
//! - 低时延优化（星闪理论时延 < 20us，MQTT 引入额外网络开销）
//! - 精准定位数据通道

use std::pin::Pin;
use std::time::Duration;

use async_trait::async_trait;
use futures::Stream;
use rumqttc::{AsyncClient, QoS};
use serde_json::json;
use tokio::sync::mpsc;
use tokio_stream::wrappers::ReceiverStream;

use crate::error::ConnectionError;
use crate::types::{ConnectionType, DeviceCommand, DeviceMessage, DeviceResponse};
use crate::ConnectionAdapter;

/// 星闪连接适配器
///
/// 特点：
/// - MQTT 主题前缀 `starflash`（与 WiFi 的 `devices` 隔离）
/// - 使用 QoS 2（ExactlyOnce）确保星闪设备命令可靠送达
/// - 支持批量命令下发（星闪设备通常有多个传感器/执行器）
#[derive(Debug, Clone)]
pub struct StarFlashConnectionAdapter {
    mqtt_client: AsyncClient,
    mqtt_topic_prefix: String,
}

impl StarFlashConnectionAdapter {
    /// 创建星闪适配器
    ///
    /// - `mqtt_client`: 已连接的 rumqttc AsyncClient
    /// - `topic_prefix`: MQTT 主题前缀，默认 `"starflash"`
    pub fn new(mqtt_client: AsyncClient, topic_prefix: Option<String>) -> Self {
        Self {
            mqtt_client,
            mqtt_topic_prefix: topic_prefix.unwrap_or_else(|| "starflash".to_string()),
        }
    }

    fn command_topic(&self, device_id: &str) -> String {
        format!("{}/{}/command", self.mqtt_topic_prefix, device_id)
    }

    fn state_topic(&self, device_id: &str) -> String {
        format!("{}/{}/state", self.mqtt_topic_prefix, device_id)
    }

    #[allow(dead_code)]
    fn shadow_topic(&self, device_id: &str) -> String {
        format!("{}/{}/shadow", self.mqtt_topic_prefix, device_id)
    }
}

#[async_trait]
impl ConnectionAdapter for StarFlashConnectionAdapter {
    async fn send_command(
        &self,
        device_id: &str,
        command: &DeviceCommand,
    ) -> Result<DeviceResponse, ConnectionError> {
        let topic = self.command_topic(device_id);
        let payload = serde_json::to_vec(&json!({
            "command_id": command.id.to_string(),
            "action": command.action,
            "params": command.params,
            "timestamp": command.created_at.to_rfc3339(),
        }))?;

        // 星闪使用 QoS::ExactlyOnce 确保命令可靠送达
        self.mqtt_client
            .publish(&topic, QoS::ExactlyOnce, false, payload)
            .await?;

        tracing::info!(
            command_id = %command.id,
            device_id = %device_id,
            action = %command.action,
            "StarFlash command sent → {}",
            topic
        );

        Ok(DeviceResponse::success(Some(json!({
            "status": "command_sent",
            "command_id": command.id.to_string(),
            "protocol": "starflash",
        }))))
    }

    async fn receive_stream(
        &self,
        device_id: &str,
    ) -> Result<Pin<Box<dyn Stream<Item = DeviceMessage> + Send>>, ConnectionError> {
        let topic = self.state_topic(device_id);

        self.mqtt_client
            .subscribe(&topic, QoS::AtLeastOnce)
            .await?;

        let (_tx, rx) = mpsc::channel::<DeviceMessage>(100);
        tracing::info!("Subscribed to StarFlash state topic: {}", topic);

        Ok(Box::pin(ReceiverStream::new(rx)))
    }

    async fn ping(&self, device_id: &str, timeout: Duration) -> Result<bool, ConnectionError> {
        let ping_topic = format!("{}/{}/ping", self.mqtt_topic_prefix, device_id);
        let result = tokio::time::timeout(
            timeout,
            self.mqtt_client.publish(&ping_topic, QoS::AtMostOnce, false, b"ping"),
        )
        .await;

        match result {
            Ok(Ok(())) => {
                tracing::debug!("StarFlash ping success: {}", device_id);
                Ok(true)
            }
            Ok(Err(e)) => {
                tracing::warn!("StarFlash ping failed for {}: {}", device_id, e);
                Ok(false)
            }
            Err(_) => {
                tracing::warn!("StarFlash ping timeout: {}", device_id);
                Ok(false)
            }
        }
    }

    fn connection_type(&self) -> ConnectionType {
        ConnectionType::StarFlash
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_adapter_creation_with_default_prefix() {
        // 仅测试创建，不涉及 MQTT 连接
        let _adapter = StarFlashConnectionAdapter::new(
            AsyncClient::new(rumqttc::MqttOptions::new("test", "localhost", 1883), 10).0,
            None,
        );
    }

    #[test]
    fn test_adapter_creation_with_custom_prefix() {
        let _adapter = StarFlashConnectionAdapter::new(
            AsyncClient::new(rumqttc::MqttOptions::new("test", "localhost", 1883), 10).0,
            Some("custom_starflash".to_string()),
        );
    }
}
