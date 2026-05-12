//! # Zervi Connection — 设备连接层抽象
//!
//! 为 YeDall 3.0 提供统一的设备连接抽象层，支持：
//! - **BLE**（蓝牙低功耗）— 通过 MQTT 代理（网关/手机 BLE-MQTT bridge）
//! - **WiFi**（WiFi + MQTT 直连）
//! - **StarFlash**（星闪，未来扩展）
//! - **Hybrid**（BLE + WiFi 双模）
//!
//! ## 设计原则
//!
//! 后端业务逻辑（DeviceService）**不关心**设备用何种方式连接。
//! 所有连接方式均实现 `ConnectionAdapter` trait，由 `ConnectionManager`
//! 根据设备的 `connection_type` 字段自动分派。
//!
//! ## 扩展新连接方式
//!
//! 1. 在 `ConnectionType` 枚举中添加新变体
//! 2. 实现 `ConnectionAdapter` trait
//! 3. 在 `ConnectionManager::new()` 中注册适配器
//!
//! 无需修改任何业务逻辑代码。

pub mod adapter;
pub mod manager;
pub mod error;
pub mod types;

// 便捷重导出
pub use adapter::ConnectionAdapter;
pub use manager::ConnectionManager;
pub use error::ConnectionError;
pub use types::{ConnectionType, DeviceCommand, DeviceResponse, DeviceMessage};
