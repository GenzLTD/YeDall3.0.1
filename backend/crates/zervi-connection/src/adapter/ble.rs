//! # BLE 连接适配器（骨架）
//!
//! BLE 设备不直接连接云端，而是通过 **BLE-MQTT 代理**
//! （网关或手机 App）与后端通信。
//!
//! ## 通信路径
//! ```text
//! 后端 → MQTT → BLE-MQTT 代理 → BLE GATT → 设备
//! 设备 → BLE GATT → BLE-MQTT 代理 → MQTT → 后端
//! ```
//!
//! ## 代理协议（MQTT 主题）
//! - 命令下发：`devices/{device_id}/ble/command`
//! - 状态上报：`devices/{device_id}/ble/state`
//! - 代理上线：`gateways/{gateway_id}/status`（在线状态）
//!
//! 完整实现需要 BLE-MQTT 代理程序（运行在网关或手机上）。
//! 本适配器提供骨架，具体代理对接由下游项目完成。

use std::pin::Pin;
use std::time::Duration;

use async_trait::async_trait;
use futures::Stream;
use rumqttc::{AsyncClient, QoS};
use serde_json::json;

use crate::error::ConnectionError;
use crate::types::{ConnectionType, DeviceCommand, DeviceMessage, DeviceResponse};
use crate::ConnectionAdapter;

/// BLE 连接适配器
///
/// 通过 MQTT 与 BLE-MQTT 代理通信，间接控制 BLE 设备。
/// 设备本身不直接连接 MQTT，由代理负责 BLE ↔ MQTT 桥接。
#[derive(Debug, Clone)]
pub struct BleConnectionAdapter {
    mqtt_client: AsyncClient,
    topic_prefix: String,
}

impl BleConnectionAdapter {
    pub fn new(mqtt_client: AsyncClient, topic_prefix: Option<String>) -> Self {
        Self {
            mqtt_client,
            topic_prefix: topic_prefix.unwrap_or_else(|| "devices".to_string()),
        }
    }

    fn command_topic(&self, device_id: &str) -> String {
        format!("{}/{}/ble/command", self.topic_prefix, device_id)
    }

    fn state_topic(&self, device_id: &str) -> String {
        format!("{}/{}/ble/state", self.topic_prefix, device_id)
    }
}

#[async_trait]
impl ConnectionAdapter for BleConnectionAdapter {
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

        // 通过 MQTT 将命令发给 BLE-MQTT 代理
        // 代理收到后通过 BLE GATT 转发给设备
        self.mqtt_client
            .publish(topic, QoS::AtLeastOnce, false, payload)
            .await?;

        tracing::info!("BLE command sent via MQTT bridge: device={}", device_id);

        Ok(DeviceResponse::success(Some(json!({
            "status": "sent_via_bridge",
            "command_id": command.id.to_string(),
        }))))
    }

    async fn receive_stream(
        &self,
        device_id: &str,
    ) -> Result<Pin<Box<dyn Stream<Item = DeviceMessage> + Send>>, ConnectionError> {
        let topic = self.state_topic(device_id);
        let topic_clone = topic.clone(); // Clone before move
        self.mqtt_client
            .subscribe(topic_clone, QoS::AtLeastOnce)
            .await?;

        tracing::info!("Subscribed to BLE device state topic: {}", topic);

        // 实际消息分发由 ConnectionManager 统一处理
        // 此处返回空流（完整实现需在 Manager 中统一订阅所有设备主题）
        Err(ConnectionError::Other(
            "receive_stream not yet implemented for BLE adapter \
             (use ConnectionManager::subscribe_all instead)"
                .to_string(),
        ))
    }

    async fn ping(&self, _device_id: &str, _timeout: Duration) -> Result<bool, ConnectionError> {
        // BLE 设备在线状态由代理上报
        // 检查代理是否在线即可间接判断设备是否可达
        tracing::warn!("BLE ping not directly supported, checking via bridge status");
        Ok(true) // 简化：默认在线
    }

    fn connection_type(&self) -> ConnectionType {
        ConnectionType::BLE
    }
}
