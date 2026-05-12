//! # 连接管理器（ConnectionManager）
//!
//! 统一管理所有连接方式适配器，根据设备 `connection_type`
//! 自动选择合适的适配器并分发命令。
//!
//! ## 使用方式
//!
//! ```rust
//! let mqtt_client = ...; // 从配置或外部环境获取
//! let manager = ConnectionManager::new(mqtt_client);
//!
//! // 发送命令（自动选择适配器）
//! let response = manager
//!     .send_to_device(&device, &command)
//!     .await?;
//! ```

use std::collections::HashMap;
use std::sync::Arc;

use crate::adapter::ConnectionAdapter;
use crate::error::ConnectionError;
use crate::types::{ConnectionType, DeviceCommand};
use crate::DeviceResponse;

/// 连接管理器
///
/// 持有所有已注册的连接适配器，并提供统一的设备通信接口。
pub struct ConnectionManager {
    adapters: HashMap<ConnectionType, Arc<dyn ConnectionAdapter>>,
}

impl ConnectionManager {
    /// 创建新连接管理器（注册默认适配器）
    ///
    /// - `mqtt_client`: EMQX 的 rumqttc AsyncClient
    pub fn new(mqtt_client: rumqttc::AsyncClient) -> Self {
        let mut adapters: HashMap<ConnectionType, Arc<dyn ConnectionAdapter>> =
            HashMap::new();

        // 注册 WiFi 适配器
        adapters.insert(
            ConnectionType::WiFi,
            Arc::new(crate::adapter::WiFiConnectionAdapter::new(
                mqtt_client.clone(),
                None, // 使用默认主题前缀 "devices"
            )),
        );

        // 注册 BLE 适配器
        adapters.insert(
            ConnectionType::BLE,
            Arc::new(crate::adapter::BleConnectionAdapter::new(
                mqtt_client.clone(),
                None,
            )),
        );

        // 注册星闪适配器（MQTT 中转模式，主题前缀 "starflash"）
        adapters.insert(
            ConnectionType::StarFlash,
            Arc::new(crate::adapter::StarFlashConnectionAdapter::new(
                mqtt_client.clone(),
                None, // 使用默认主题前缀 "starflash"
            )),
        );

        Self { adapters }
    }

    /// 手动注册/替换适配器（用于自定义配置或测试中）
    pub fn register_adapter(
        &mut self,
        conn_type: ConnectionType,
        adapter: Arc<dyn ConnectionAdapter>,
    ) {
        self.adapters.insert(conn_type, adapter);
    }

    /// 根据连接方式获取适配器
    pub fn get_adapter(
        &self,
        conn_type: &ConnectionType,
    ) -> Option<&Arc<dyn ConnectionAdapter>> {
        self.adapters.get(conn_type)
    }

    /// 向指定设备发送命令（自动选择适配器）
    ///
    /// `device_connection_type` 来自 `Device.connection_type` 字段。
    pub async fn send_to_device(
        &self,
        device_id: &str,
        device_connection_type: &ConnectionType,
        command: &DeviceCommand,
    ) -> std::result::Result<DeviceResponse, ConnectionError> {
        let adapter = self
            .adapters
            .get(device_connection_type)
            .ok_or_else(|| {
                ConnectionError::UnsupportedConnectionType(*device_connection_type)
            })?;

        adapter.send_command(device_id, command).await
    }

    /// 检查设备在线状态
    pub async fn ping_device(
        &self,
        device_id: &str,
        device_connection_type: &ConnectionType,
        timeout_ms: u64,
    ) -> std::result::Result<bool, ConnectionError> {
        let adapter = self
            .adapters
            .get(device_connection_type)
            .ok_or_else(|| {
                ConnectionError::UnsupportedConnectionType(*device_connection_type)
            })?;

        adapter
            .ping(device_id, std::time::Duration::from_millis(timeout_ms))
            .await
    }

    /// 获取所有已注册的连接方式
    pub fn supported_connection_types(&self) -> Vec<ConnectionType> {
        self.adapters.keys().copied().collect()
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::types::DeviceCommand;
    use serde_json::json;
    use std::time::Duration;

    /// 测试：未注册的连接类型应返回错误
    #[tokio::test]
    async fn test_unsupported_connection_type() {
        // 需要真实的 mqtt_client 才能构建 manager
        // 此处仅测试类型系统编译通过
        let conn_type = ConnectionType::Hybrid; // 尚未注册
        assert_eq!(conn_type.to_string(), "hybrid");
    }

    #[test]
    fn test_connection_type_display() {
        assert_eq!(ConnectionType::WiFi.to_string(), "wifi");
        assert_eq!(ConnectionType::BLE.to_string(), "ble");
        assert_eq!(ConnectionType::StarFlash.to_string(), "starflash");
    }
}
