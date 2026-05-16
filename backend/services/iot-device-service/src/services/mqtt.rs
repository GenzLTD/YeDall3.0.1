// IoT Device Service — MQTT 服务
// 设备状态消息订阅和发布

use crate::error::{DeviceError, Result};
use async_trait::async_trait;
use rumqttc::{AsyncClient, Event, EventLoop, MqttOptions, Packet, QoS};
use std::sync::Arc;
use tokio::sync::RwLock;

/// MQTT 消息处理器
#[async_trait]
pub trait MqttMessageHandler: Send + Sync {
    async fn handle(&self, topic: &str, payload: &[u8]) -> Result<()>;
}

/// MQTT 服务
pub struct MqttService {
    client: AsyncClient,
    handler: Arc<RwLock<Option<Box<dyn MqttMessageHandler>>>>,
}

impl MqttService {
    /// 创建新的 MQTT 服务（内部已启动 event loop 轮询任务）
    pub fn new(
        broker_url: &str,
        client_id: &str,
        username: Option<&str>,
        password: Option<&str>,
    ) -> Result<Self> {
        let mut mqttoptions =
            MqttOptions::new(client_id, broker_url.trim_start_matches("tcp://"), 1883);
        mqttoptions.set_keep_alive(std::time::Duration::from_secs(30));

        if let (Some(u), Some(p)) = (username, password) {
            mqttoptions.set_credentials(u, p);
        }

        let (client, eventloop) = AsyncClient::new(mqttoptions, 100);
        let handler: Arc<RwLock<Option<Box<dyn MqttMessageHandler>>>> = Arc::new(RwLock::new(None));
        let handler_clone = Arc::clone(&handler);
        tokio::spawn(run_event_loop(eventloop, handler_clone));

        Ok(Self { client, handler })
    }

    /// 设置消息处理器（后续入站消息将交给该处理器）
    pub async fn set_handler(&self, handler: impl MqttMessageHandler + 'static) {
        *self.handler.write().await = Some(Box::new(handler));
    }

    /// 订阅主题
    pub async fn subscribe(&self, topic: &str, qos: QoS) -> Result<()> {
        self.client
            .subscribe(topic, qos)
            .await
            .map_err(|e| DeviceError::Mqtt(format!("Subscribe error: {}", e)))?;
        tracing::info!("Subscribed to topic: {}", topic);
        Ok(())
    }

    /// 发布消息
    pub async fn publish(&self, topic: &str, qos: QoS, payload: &[u8], retain: bool) -> Result<()> {
        self.client
            .publish(topic, qos, retain, payload)
            .await
            .map_err(|e| DeviceError::Mqtt(format!("Publish error: {}", e)))?;
        Ok(())
    }

    /// 发布 JSON 消息
    pub async fn publish_json(
        &self,
        topic: &str,
        qos: QoS,
        payload: &serde_json::Value,
        retain: bool,
    ) -> Result<()> {
        let bytes = serde_json::to_vec(payload)
            .map_err(|e| DeviceError::Internal(format!("JSON serialize error: {}", e)))?;
        self.publish(topic, qos, &bytes, retain).await
    }

    /// 订阅设备状态主题
    pub async fn subscribe_device_state(&self, org_id: &str) -> Result<()> {
        let topic = format!("yedall/{}/+/state", org_id);
        self.subscribe(&topic, QoS::AtLeastOnce).await
    }

    /// 发布设备控制命令
    pub async fn publish_device_command(
        &self,
        device_id: &str,
        command: &serde_json::Value,
    ) -> Result<()> {
        let topic = format!("yedall/device/{}/cmd", device_id);
        self.publish_json(&topic, QoS::AtLeastOnce, command, false)
            .await
    }
}

async fn run_event_loop(
    mut eventloop: EventLoop,
    handler: Arc<RwLock<Option<Box<dyn MqttMessageHandler>>>>,
) {
    loop {
        match eventloop.poll().await {
            Ok(Event::Incoming(Packet::Publish(publish))) => {
                let guard = handler.read().await;
                if let Some(ref h) = *guard {
                    if let Err(e) = h.handle(&publish.topic, &publish.payload).await {
                        tracing::error!("MQTT message handler error: {}", e);
                    }
                }
            }
            Ok(_) => {}
            Err(e) => {
                tracing::error!("MQTT error: {}", e);
                tokio::time::sleep(std::time::Duration::from_secs(1)).await;
            }
        }
    }
}

/// 默认消息处理器
pub struct DefaultMqttHandler;

#[async_trait]
impl MqttMessageHandler for DefaultMqttHandler {
    async fn handle(&self, topic: &str, payload: &[u8]) -> Result<()> {
        let payload_str = String::from_utf8_lossy(payload);
        tracing::debug!("MQTT message on topic {}: {}", topic, payload_str);
        Ok(())
    }
}
