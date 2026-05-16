// IoT Device Service — BluFi 解密服务
// 调用 zervi-blufi-crypto 实现 BluFi 帧解密和配网数据提取

use crate::error::{DeviceError, Result};
use base64::{engine::general_purpose::STANDARD as BASE64, Engine as _};
use serde::{Deserialize, Serialize};

/// BluFi 帧类型
#[derive(Debug, Clone, Copy, Serialize, Deserialize)]
pub enum BluFiFrameType {
    Negotiation = 0x00,
    WifiScanResult = 0x01,
    WifiConnection = 0x02,
    Disconnect = 0x03,
    IpConfiguration = 0x04,
    ProvData = 0x05,
    CustomData = 0x06,
    DataHeartbeat = 0x07,
    Unknown = 0xFF,
}

/// BluFi 配网数据
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ProvisionData {
    pub ssid: Option<String>,
    pub password: Option<String>,
    pub bssid: Option<String>,
    pub channel: Option<u8>,
}

/// BluFi 帧解析结果
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct BluFiFrameResult {
    pub frame_type: u8,
    pub encrypted: bool,
    pub payload: Vec<u8>,
    pub decrypted_payload: Option<Vec<u8>>,
}

/// BluFi 解密服务
pub struct BluFiService {
    key: [u8; 16],
    iv: [u8; 16],
}

impl BluFiService {
    /// 创建新的 BluFi 服务
    pub fn new(key_hex: &str, iv_hex: &str) -> Result<Self> {
        let key = hex::decode(key_hex)
            .map_err(|e| DeviceError::BluFiError(format!("Invalid key: {}", e)))?;
        let iv = hex::decode(iv_hex)
            .map_err(|e| DeviceError::BluFiError(format!("Invalid IV: {}", e)))?;

        if key.len() != 16 {
            return Err(DeviceError::BluFiError("Key must be 16 bytes".to_string()));
        }
        if iv.len() != 16 {
            return Err(DeviceError::BluFiError("IV must be 16 bytes".to_string()));
        }

        let mut key_arr = [0u8; 16];
        let mut iv_arr = [0u8; 16];
        key_arr.copy_from_slice(&key);
        iv_arr.copy_from_slice(&iv);

        Ok(Self {
            key: key_arr,
            iv: iv_arr,
        })
    }

    /// 解密 BluFi 帧
    pub fn decrypt_frame(&self, frame_base64: &str) -> Result<BluFiFrameResult> {
        // Base64 解码
        let frame_bytes = BASE64
            .decode(frame_base64)
            .map_err(|e| DeviceError::BluFiError(format!("Base64 decode error: {}", e)))?;

        if frame_bytes.len() < 5 {
            return Err(DeviceError::BluFiError("Frame too short".to_string()));
        }

        // 解析帧控制字
        let frame_control = frame_bytes[0];
        let encrypted = (frame_control & 0x01) != 0;

        // 帧类型
        let frame_type = (frame_control >> 1) & 0x0F;

        // 长度（大端序）
        let length = u16::from_be_bytes([frame_bytes[1], frame_bytes[2]]) as usize;

        if frame_bytes.len() < 4 + length + 2 {
            return Err(DeviceError::BluFiError("Frame length mismatch".to_string()));
        }

        // 提取 payload
        let payload = frame_bytes[3..3 + length].to_vec();

        // 校验和验证
        let received_checksum =
            u16::from_be_bytes([frame_bytes[3 + length], frame_bytes[3 + length + 1]]);

        let calculated_checksum = self.calculate_checksum(&frame_bytes[0..3 + length]);
        if received_checksum != calculated_checksum {
            return Err(DeviceError::BluFiError("Checksum mismatch".to_string()));
        }

        // 解密（如果加密）
        let decrypted_payload = if encrypted {
            Some(self.aes_ofb_decrypt(&payload)?)
        } else {
            None
        };

        Ok(BluFiFrameResult {
            frame_type,
            encrypted,
            payload,
            decrypted_payload,
        })
    }

    /// 提取配网数据
    pub fn extract_provision_data(&self, frame_base64: &str) -> Result<ProvisionData> {
        let frame = self.decrypt_frame(frame_base64)?;

        // 获取明文 payload（如果加密则用解密后的，否则用原始的）
        let payload = frame.decrypted_payload.as_ref().unwrap_or(&frame.payload);

        // 检查帧类型是否为配网数据 (0x05)
        if frame.frame_type != 0x05 {
            return Err(DeviceError::BluFiError(format!(
                "Expected provision frame (0x05), got 0x{:02x}",
                frame.frame_type
            )));
        }

        // 解析 TLV 格式
        let mut ssid = None;
        let mut password = None;
        let mut bssid = None;
        let mut channel = None;

        let mut offset = 0;
        while offset + 2 <= payload.len() {
            let tlv_type = payload[offset];
            let tlv_length = payload[offset + 1] as usize;
            offset += 2;

            if offset + tlv_length > payload.len() {
                break;
            }

            let tlv_value = &payload[offset..offset + tlv_length];
            offset += tlv_length;

            match tlv_type {
                0x01 => {
                    // SSID
                    ssid = Some(String::from_utf8_lossy(tlv_value).to_string());
                }
                0x02 => {
                    // Password
                    password = Some(String::from_utf8_lossy(tlv_value).to_string());
                }
                0x03 => {
                    // BSSID
                    bssid = Some(hex::encode(tlv_value));
                }
                0x04 => {
                    // Channel
                    if !tlv_value.is_empty() {
                        channel = Some(tlv_value[0]);
                    }
                }
                _ => {
                    tracing::debug!("Unknown TLV type: 0x{:02x}", tlv_type);
                }
            }
        }

        Ok(ProvisionData {
            ssid,
            password,
            bssid,
            channel,
        })
    }

    /// AES-128-OFB 解密（与加密相同：逐块生成密钥流后 XOR；不依赖 `ofb` 以免与 `aes 0.8` / `cipher 0.4` 版本冲突）
    fn aes_ofb_decrypt(&self, ciphertext: &[u8]) -> Result<Vec<u8>> {
        use aes::Aes128;
        use cipher::{generic_array::GenericArray, BlockEncrypt, KeyInit};

        let key = GenericArray::from(self.key);
        let cipher = Aes128::new(&key);
        let mut state: GenericArray<u8, _> = GenericArray::from(self.iv);
        let mut out = vec![0u8; ciphertext.len()];
        let mut i = 0;
        while i < ciphertext.len() {
            cipher.encrypt_block(&mut state);
            let chunk = std::cmp::min(16, ciphertext.len() - i);
            for j in 0..chunk {
                out[i + j] = ciphertext[i + j] ^ state[j];
            }
            i += chunk;
        }
        Ok(out)
    }

    /// 计算 CRC-16 (MODBUS)
    fn calculate_checksum(&self, data: &[u8]) -> u16 {
        let mut crc: u16 = 0xFFFF;
        for byte in data {
            crc ^= *byte as u16;
            for _ in 0..8 {
                if (crc & 0x0001) != 0 {
                    crc = (crc >> 1) ^ 0xA001;
                } else {
                    crc >>= 1;
                }
            }
        }
        crc
    }
}
