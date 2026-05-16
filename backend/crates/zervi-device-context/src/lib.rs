//! Zervi Device Context - 设备上下文缓存管理
//!
//! 基于 Redis 的设备上下文缓存，支持：
//! - 单设备上下文存储/读取
//! - 组织级设备上下文聚合
//! - AI 上下文构建
//!
//! # Example
//!
//! ```rust,ignore
//! use zervi_device_context::{DeviceContextCache, DeviceContext};
//!
//! #[tokio::main]
//! async fn main() -> anyhow::Result<()> {
//!     let cache = DeviceContextCache::new(
//!         "redis://127.0.0.1:6379",
//!         3600, // TTL: 1小时
//!     ).await?;
//!
//!     let ctx = DeviceContext {
//!         device_id: "device-001".into(),
//!         device_name: "客厅灯".into(),
//!         device_type: "smart_light".into(),
//!         state: serde_json::json!({"power": "on", "brightness": 80}),
//!         ..Default::default()
//!     };
//!
//!     cache.set("device-001", &ctx).await?;
//!     let loaded = cache.get("device-001").await?;
//!
//!     Ok(())
//! }
//! ```

pub mod error;
pub mod types;

use error::{DeviceContextError, Result};
use redis::aio::ConnectionManager;
use redis::AsyncCommands;
use types::*;

/// 设备上下文缓存管理器
#[derive(Clone)]
pub struct DeviceContextCache {
    conn: ConnectionManager,
    ttl_secs: u64,
}

impl DeviceContextCache {
    /// 创建新的缓存管理器
    ///
    /// # Arguments
    /// * `redis_url` - Redis 连接 URL
    /// * `ttl_secs` - 默认 TTL（秒）
    pub async fn new(redis_url: &str, ttl_secs: u64) -> Result<Self> {
        let client = redis::Client::open(redis_url)
            .map_err(|e| DeviceContextError::Connection(e.to_string()))?;

        let conn = ConnectionManager::new(client)
            .await
            .map_err(|e| DeviceContextError::Connection(e.to_string()))?;

        Ok(Self { conn, ttl_secs })
    }

    /// 设置默认 TTL
    pub fn with_ttl(mut self, ttl_secs: u64) -> Self {
        self.ttl_secs = ttl_secs;
        self
    }

    /// 存储设备上下文
    pub async fn set(&self, device_id: &str, context: &DeviceContext) -> Result<()> {
        let key = self.device_key(device_id);
        let json = serde_json::to_string(context)
            .map_err(|e| DeviceContextError::Serialize(e.to_string()))?;

        let ttl_secs: usize = self
            .ttl_secs
            .try_into()
            .map_err(|_| DeviceContextError::Redis("TTL too large for platform".into()))?;

        let mut conn = self.conn.clone();
        conn.set_ex::<_, _, ()>(&key, &json, ttl_secs)
            .await
            .map_err(|e| DeviceContextError::Redis(e.to_string()))?;

        // 同时添加到组织的设备集合
        if let Some(org_id) = &context.org_id {
            let set_key = self.org_devices_key(org_id);
            conn.sadd::<_, _, ()>(&set_key, device_id)
                .await
                .map_err(|e| DeviceContextError::Redis(e.to_string()))?;
        }

        Ok(())
    }

    /// 存储设备上下文（自定义 TTL）
    pub async fn set_with_ttl(
        &self,
        device_id: &str,
        context: &DeviceContext,
        ttl_secs: u64,
    ) -> Result<()> {
        let key = self.device_key(device_id);
        let json = serde_json::to_string(context)
            .map_err(|e| DeviceContextError::Serialize(e.to_string()))?;

        let ttl_secs: usize = ttl_secs
            .try_into()
            .map_err(|_| DeviceContextError::Redis("TTL too large for platform".into()))?;

        let mut conn = self.conn.clone();
        conn.set_ex::<_, _, ()>(&key, &json, ttl_secs)
            .await
            .map_err(|e| DeviceContextError::Redis(e.to_string()))?;

        Ok(())
    }

    /// 获取设备上下文
    pub async fn get(&self, device_id: &str) -> Result<Option<DeviceContext>> {
        let key = self.device_key(device_id);
        let mut conn = self.conn.clone();

        let json: Option<String> = conn
            .get(&key)
            .await
            .map_err(|e| DeviceContextError::Redis(e.to_string()))?;

        match json {
            Some(j) => {
                let context: DeviceContext = serde_json::from_str(&j)
                    .map_err(|e| DeviceContextError::Serialize(e.to_string()))?;
                Ok(Some(context))
            }
            None => Ok(None),
        }
    }

    /// 获取组织下所有设备上下文
    pub async fn get_org_context(&self, org_id: &str) -> Result<Vec<DeviceContext>> {
        let set_key = self.org_devices_key(org_id);
        let mut conn = self.conn.clone();

        let device_ids: Vec<String> = conn
            .smembers(&set_key)
            .await
            .map_err(|e| DeviceContextError::Redis(e.to_string()))?;

        let mut contexts = Vec::new();
        for device_id in device_ids {
            if let Some(ctx) = self.get(&device_id).await? {
                contexts.push(ctx);
            }
        }

        Ok(contexts)
    }

    /// 删除设备上下文
    pub async fn delete(&self, device_id: &str) -> Result<()> {
        let key = self.device_key(device_id);
        let mut conn = self.conn.clone();

        conn.del::<_, ()>(&key)
            .await
            .map_err(|e| DeviceContextError::Redis(e.to_string()))?;

        Ok(())
    }

    /// 构建 AI 友好的上下文摘要
    pub async fn build_ai_context(&self, org_id: &str) -> Result<String> {
        let devices = self.get_org_context(org_id).await?;

        if devices.is_empty() {
            return Ok("当前组织下没有设备。".to_string());
        }

        let mut summary = format!("组织下共有 {} 个设备：\n\n", devices.len());

        for device in &devices {
            summary.push_str(&format!(
                "- {} ({}): 状态={}\n",
                device.device_name,
                device.device_type,
                serde_json::to_string(&device.state).unwrap_or_default()
            ));
        }

        Ok(summary)
    }

    /// 生成设备 AI 描述
    pub async fn generate_device_description(&self, device_id: &str) -> Result<String> {
        let ctx = match self.get(device_id).await? {
            Some(c) => c,
            None => return Ok("未知设备".to_string()),
        };

        let description = match ctx.device_type.as_str() {
            "esp32" => format!(
                "{} 是一个 ESP32 设备，当前状态: {}",
                ctx.device_name,
                serde_json::to_string(&ctx.state).unwrap_or_default()
            ),
            "smart_light" => {
                let power = ctx
                    .state
                    .get("power")
                    .and_then(|v| v.as_str())
                    .unwrap_or("未知");
                let brightness = ctx
                    .state
                    .get("brightness")
                    .and_then(|v| v.as_u64())
                    .unwrap_or(0);
                format!(
                    "{} 是一盏智能灯泡，当前{}，亮度{}%。",
                    ctx.device_name,
                    if power == "on" { "开启" } else { "关闭" },
                    brightness
                )
            }
            "ring" => {
                format!(
                    "{} 是一个智能戒指，当前状态: {}",
                    ctx.device_name,
                    serde_json::to_string(&ctx.state).unwrap_or_default()
                )
            }
            _ => format!(
                "{} 是一个{}设备，当前状态: {}",
                ctx.device_name,
                ctx.device_type,
                serde_json::to_string(&ctx.state).unwrap_or_default()
            ),
        };

        Ok(description)
    }

    /// 推断设备能力
    pub async fn infer_capabilities(&self, device_type: &str) -> Vec<String> {
        match device_type {
            "esp32" => vec![
                "读取传感器数据".to_string(),
                "远程控制".to_string(),
                "固件升级".to_string(),
            ],
            "smart_light" => vec![
                "开关控制".to_string(),
                "亮度调节".to_string(),
                "色温调节".to_string(),
                "定时开关".to_string(),
            ],
            "ring" => vec![
                "健康监测".to_string(),
                "手势识别".to_string(),
                "触觉反馈".to_string(),
            ],
            _ => vec!["设备控制".to_string(), "状态查询".to_string()],
        }
    }

    // ============ 内部方法 ============

    fn device_key(&self, device_id: &str) -> String {
        format!("device:context:{}", device_id)
    }

    fn org_devices_key(&self, org_id: &str) -> String {
        format!("org:{}:devices", org_id)
    }
}
