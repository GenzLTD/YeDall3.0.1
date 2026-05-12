// IoT Device Service — 设备影子服务
// 基于 Redis 的设备影子状态管理

use crate::error::{DeviceError, Result};
use crate::models::DeviceShadow;
use redis::aio::ConnectionManager;
use redis::AsyncCommands;
use serde_json::json;

/// 设备影子服务
pub struct ShadowService {
    conn: ConnectionManager,
    ttl_secs: u64,
}

impl ShadowService {
    /// 创建新的影子服务
    pub async fn new(redis_url: &str, ttl_secs: u64) -> Result<Self> {
        let client = redis::Client::open(redis_url)
            .map_err(|e| DeviceError::Redis(format!("Redis connection error: {}", e)))?;

        let conn = ConnectionManager::new(client)
            .await
            .map_err(|e| DeviceError::Redis(format!("Redis connection error: {}", e)))?;

        Ok(Self { conn, ttl_secs })
    }

    /// 获取设备影子
    pub async fn get(&self, device_id: &str) -> Result<Option<DeviceShadow>> {
        let key = self.shadow_key(device_id);
        let mut conn = self.conn.clone();

        let json: Option<String> = conn.get(&key)
            .await
            .map_err(|e| DeviceError::Redis(e.to_string()))?;

        match json {
            Some(j) => {
                let shadow: DeviceShadow = serde_json::from_str(&j)
                    .map_err(|e| DeviceError::Internal(format!("Shadow parse error: {}", e)))?;
                Ok(Some(shadow))
            }
            None => Ok(None),
        }
    }

    /// 创建或更新设备影子
    pub async fn set(&self, shadow: &DeviceShadow) -> Result<()> {
        let key = self.shadow_key(&shadow.device_id);
        let json = serde_json::to_string(shadow)
            .map_err(|e| DeviceError::Internal(e.to_string()))?;

        let mut conn = self.conn.clone();
        let ttl_secs: usize = self
            .ttl_secs
            .try_into()
            .map_err(|_| DeviceError::Redis("shadow TTL does not fit usize".to_string()))?;
        conn.set_ex::<_, _, ()>(&key, &json, ttl_secs)
            .await
            .map_err(|e| DeviceError::Redis(e.to_string()))?;

        Ok(())
    }

    /// 更新期望状态
    pub async fn update_desired(
        &self,
        device_id: &str,
        desired: serde_json::Value,
    ) -> Result<DeviceShadow> {
        let mut shadow = self.get(device_id).await?
            .unwrap_or_else(|| DeviceShadow {
                device_id: device_id.to_string(),
                desired: json!({}),
                reported: json!({}),
                delta: None,
                version: 0,
                updated_at: chrono::Utc::now(),
            });

        shadow.desired = desired;
        shadow.version += 1;
        shadow.updated_at = chrono::Utc::now();

        // 计算 delta
        shadow.delta = Some(compute_delta(&shadow.desired, &shadow.reported));

        self.set(&shadow).await?;
        Ok(shadow)
    }

    /// 更新报告状态
    pub async fn update_reported(
        &self,
        device_id: &str,
        reported: serde_json::Value,
    ) -> Result<DeviceShadow> {
        let mut shadow = self.get(device_id).await?
            .unwrap_or_else(|| DeviceShadow {
                device_id: device_id.to_string(),
                desired: json!({}),
                reported: json!({}),
                delta: None,
                version: 0,
                updated_at: chrono::Utc::now(),
            });

        shadow.reported = reported;
        shadow.version += 1;
        shadow.updated_at = chrono::Utc::now();

        // 计算 delta
        shadow.delta = Some(compute_delta(&shadow.desired, &shadow.reported));

        self.set(&shadow).await?;
        Ok(shadow)
    }

    /// 删除设备影子
    pub async fn delete(&self, device_id: &str) -> Result<()> {
        let key = self.shadow_key(device_id);
        let mut conn = self.conn.clone();

        conn.del::<_, ()>(&key)
            .await
            .map_err(|e| DeviceError::Redis(e.to_string()))?;

        Ok(())
    }

    fn shadow_key(&self, device_id: &str) -> String {
        format!("device:shadow:{}", device_id)
    }
}

/// 计算期望状态和报告状态之间的差异
fn compute_delta(desired: &serde_json::Value, reported: &serde_json::Value) -> serde_json::Value {
    let mut delta = json!({});

    if let (Some(d), Some(r)) = (desired.as_object(), reported.as_object()) {
        for (key, d_val) in d {
            if let Some(r_val) = r.get(key) {
                if d_val != r_val {
                    delta[key] = d_val.clone();
                }
            } else {
                delta[key] = d_val.clone();
            }
        }
    }

    delta
}
