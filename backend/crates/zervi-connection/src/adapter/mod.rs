//! # 连接适配器模块
//!
//! 所有设备连接方式均需实现 `ConnectionAdapter` trait。
//! 后端业务逻辑通过 `ConnectionManager` 调用适配器，无需关心底层连接方式。

pub mod wifi;
pub mod ble;
pub mod starflash;

pub use wifi::WiFiConnectionAdapter;
pub use ble::BleConnectionAdapter;
pub use starflash::StarFlashConnectionAdapter;

use async_trait::async_trait;
use futures::Stream;
use std::fmt::Debug;
use std::pin::Pin;
use std::time::Duration;

use crate::error::ConnectionError;
use crate::types::{ConnectionType, DeviceCommand, DeviceMessage, DeviceResponse};

/// 设备连接适配器 trait
///
/// 所有连接方式（BLE / WiFi / 星闪 / 双模）均需实现此 trait。
/// 业务逻辑只通过此 trait 与设备通信，不关心底层实现。
#[async_trait]
pub trait ConnectionAdapter: Debug + Send + Sync {
    /// 发送控制命令到设备，等待响应
    async fn send_command(
        &self,
        device_id: &str,
        command: &DeviceCommand,
    ) -> std::result::Result<DeviceResponse, ConnectionError>;

    /// 获取设备上报数据流（异步流）
    async fn receive_stream(
        &self,
        device_id: &str,
    ) -> std::result::Result<Pin<Box<dyn Stream<Item = DeviceMessage> + Send>>, ConnectionError>;

    /// 检查设备是否在线（超时由调用方控制）
    async fn ping(
        &self,
        device_id: &str,
        timeout: Duration,
    ) -> std::result::Result<bool, ConnectionError>;

    /// 获取适配器类型
    fn connection_type(&self) -> ConnectionType;

    /// 初始化适配器（可选，供 Manager 调用）
    async fn initialize(&self) -> std::result::Result<(), ConnectionError> {
        Ok(())
    }

    /// 关闭适配器（可选，供 Manager 调用）
    async fn shutdown(&self) -> std::result::Result<(), ConnectionError> {
        Ok(())
    }
}
