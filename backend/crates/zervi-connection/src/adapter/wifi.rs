//! # WiFi 连接适配器
//!
//! WiFi 设备直接通过 MQTT 与后端通信。
//! 适配器通过向 `devices/{device_id}/command` 主题发布命令，
//! 并订阅 `devices/{device_id}/state` 来获取设备状态上报。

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

/// WiFi 连接适配器
///
/// 通过 MQTT 与设备直接通信。
/// 设备需支持 MQTT 并能连接至平台 EMQX 实例。
#[derive(Debug, Clone)]
pub struct WiFiConnectionAdapter {
    mqtt_client: AsyncClient,
    mqtt_topic_prefix: String,
}

impl WiFiConnectionAdapter {
    /// 创建新 WiFi 适配器
    ///
    /// - `mqtt_client`: 已连接的 rumqttc AsyncClient
    /// - `topic_prefix`: MQTT 主题前缀，默认 `"devices"`
    pub fn new(mqtt_client: AsyncClient, topic_prefix: Option<String>) -> Self {
        Self {
            mqtt_client,
            mqtt_topic_prefix: topic_prefix.unwrap_or_else(|| "devices".to_string()),
        }
    }

    /// 构建命令主题名
    fn command_topic(&self, device_id: &str) -> String {
        format!("{}/{}/command", self.mqtt_topic_prefix, device_id)
    }

    /// 构建设备状态主题名（用于订阅上报）
    fn state_topic(&self, device_id: &str) -> String {
        format!("{}/{}/state", self.mqtt_topic_prefix, device_id)
    }

    /// 构建影子主题名
    #[allow(dead_code)]
    fn shadow_topic(&self, device_id: &str) -> String {
        format!("{}/{}/shadow", self.mqtt_topic_prefix, device_id)
    }
}

#[async_trait]
impl ConnectionAdapter for WiFiConnectionAdapter {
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

        self.mqtt_client
            .publish(topic, QoS::AtLeastOnce, false, payload)
            .await?;

        // WiFi 直连模式下，命令通过 MQTT 异步下发
        // 此处返回「已下发」而非「设备已响应」
        // 如需同步等待响应，可订阅 state topic 并匹配 command_id
        Ok(DeviceResponse::success(Some(json!({
            "status": "command_sent",
            "command_id": command.id.to_string(),
        }))))
    }

    async fn receive_stream(
        &self,
        device_id: &str,
    ) -> Result<Pin<Box<dyn Stream<Item = DeviceMessage> + Send>>, ConnectionError> {
        let topic = self.state_topic(device_id);

        // 订阅设备状态上报主题
        self.mqtt_client
            .subscribe(topic.clone(), QoS::AtLeastOnce)
            .await?;

        let (_tx, rx) = mpsc::channel::<DeviceMessage>(100);

        // 启动后台任务：从 MQTT event loop 接收消息并转发
        // 注意：实际使用时应复用同一个 event loop，此处为简化示意
        // 生产环境建议在 ConnectionManager 中统一处理 MQTT 消息分发
        tracing::info!("Subscribed to device state topic: {}", topic);

        Ok(Box::pin(ReceiverStream::new(rx)))
    }

    async fn ping(&self, device_id: &str, timeout: Duration) -> Result<bool, ConnectionError> {
        // WiFi 设备：通过 MQTT 最后一包消息时间判断
        // 此处简化：假设能成功发布 ping 主题即在线
        let ping_topic = format!("{}/{}/ping", self.mqtt_topic_prefix, device_id);
        let result = tokio::time::timeout(
            timeout,
            self.mqtt_client
                .publish(ping_topic, QoS::AtMostOnce, false, b"ping"),
        )
        .await;

        Ok(result.is_ok())
    }

    fn connection_type(&self) -> ConnectionType {
        ConnectionType::WiFi
    }
}
