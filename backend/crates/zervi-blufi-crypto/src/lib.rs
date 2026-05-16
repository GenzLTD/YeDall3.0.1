// ============================================================
// Zervi BluFi Crypto Crate — BluFi AES-128-OFB 加解密实现
// 源自 Ctrl4U 项目 BluFiCrypto.ts 的 Rust 版本
// 支持：加密帧解密 / 配网数据提取 / 帧解析
// ============================================================
//
// 注意：使用手动 OFB 实现，不依赖 ofb crate 以避免 cipher 0.4/0.5 API 冲突
// OFB 模式特点：加密和解密操作相同，都是生成密钥流后 XOR
// ============================================================

use aes::Aes128;
use cipher::{generic_array::GenericArray, KeyInit};

#[derive(Debug, Clone)]
pub struct BluFiCrypto {
    /// AES-128 密钥（16 字节）
    key: [u8; 16],
    /// IV 向量（ESP32 侧通常使用全 0 或帧头部分字段）
    iv: [u8; 16],
}

impl BluFiCrypto {
    /// 使用指定密钥和 IV 构造 BluFiCrypto
    pub fn new(key: &[u8; 16], iv: &[u8; 16]) -> Self {
        Self { key: *key, iv: *iv }
    }

    /// 使用 ESP32 默认密钥（配网场景）
    /// 注：生产环境应从安全存储获取密钥，而非硬编码
    pub fn with_default_key() -> Self {
        // 这是开发/测试用的示例密钥
        // 生产部署时必须替换为设备配对时协商的密钥
        let default_key = [
            0x00u8, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08, 0x09, 0x0a, 0x0b, 0x0c, 0x0d,
            0x0e, 0x0f,
        ];
        let default_iv = [0x00u8; 16];
        Self::new(&default_key, &default_iv)
    }

    // ============ AES-128-OFB 解密 ============

    /// 对单个 16 字节块进行 OFB 模式解密
    /// OFB 模式：加密 IV 得到密钥流，然后 XOR 得到明文（解密同理）
    fn decrypt_block(&self, block: &[u8; 16], iv_state: &[u8; 16]) -> [u8; 16] {
        // OFB 解密 = 加密操作（对称性）
        let key_stream = self.encrypt_block_internal(iv_state);
        let mut plaintext = [0u8; 16];
        for i in 0..16 {
            plaintext[i] = block[i] ^ key_stream[i];
        }
        plaintext
    }

    /// OFB 模式解密（支持任意长度输入，自动 PKCS7 填充处理）
    pub fn decrypt(&self, ciphertext: &[u8]) -> Result<Vec<u8>, BluFiError> {
        if ciphertext.is_empty() {
            return Err(BluFiError::InvalidInput("Ciphertext is empty".into()));
        }

        // BluFi 帧长度通常是 16 的倍数
        let block_count = (ciphertext.len() + 15) / 16;
        let mut plaintext = Vec::with_capacity(block_count * 16);

        // OFB 模式：逐块解密
        let mut previous_ct = self.iv; // OFB 使用 IV 作为初始向量
        for i in 0..block_count {
            let start = i * 16;
            let end = std::cmp::min(start + 16, ciphertext.len());
            let block_len = end - start;

            let mut padded_block = [0u8; 16];
            padded_block[..block_len].copy_from_slice(&ciphertext[start..end]);

            // 对密文块进行加密得到密钥流，然后 XOR 得到明文
            // OFB 解密 = 加密操作（因为加密和解密都使用相同的密钥流）
            let decrypted_block = self.decrypt_block(&padded_block, &previous_ct);
            plaintext.extend_from_slice(&decrypted_block[..block_len]);

            // OFB 的 IV 更新使用的是前一个密文块（或 IV）
            // 注意：这里使用的是密文块作为下一个块的 IV 输入
            previous_ct = padded_block;
        }

        // 去除 PKCS7 填充
        if let Some(unpadded) = unpad_pkcs7(&plaintext) {
            Ok(unpadded)
        } else {
            Ok(plaintext)
        }
    }

    /// OFB 模式加密
    pub fn encrypt(&self, plaintext: &[u8]) -> Result<Vec<u8>, BluFiError> {
        let padded = pad_pkcs7(plaintext, 16);
        let block_count = padded.len() / 16;
        let mut ciphertext = Vec::with_capacity(block_count * 16);

        let mut previous_ct = self.iv;
        for i in 0..block_count {
            let block = &padded[i * 16..(i + 1) * 16];
            let encrypted_block = self.encrypt_block_internal(&previous_ct);
            let mut cipher_block = [0u8; 16];
            for j in 0..16 {
                cipher_block[j] = block[j] ^ encrypted_block[j];
            }
            ciphertext.extend_from_slice(&cipher_block);
            previous_ct = cipher_block;
        }

        Ok(ciphertext)
    }

    /// 对给定向量进行 AES 加密（OFB 密钥流生成）
    fn encrypt_block_internal(&self, input: &[u8; 16]) -> [u8; 16] {
        use cipher::BlockEncryptMut;
        let key_arr = GenericArray::from_slice(&self.key);
        let iv_arr = GenericArray::from_slice(input);
        let mut cipher = Aes128::new(key_arr);
        let mut output = *iv_arr;
        cipher.encrypt_block_mut(&mut output);
        output.into()
    }

    // ============ BluFi 帧解析 ============

    /// 解析 BluFi 帧
    /// 帧格式：[Frame Control: 1B][Total Length: 2B][Type: 1B][Data: N][Checksum: 2B]
    pub fn parse_frame(data: &[u8]) -> Result<BluFiFrame, BluFiError> {
        if data.len() < 4 {
            return Err(BluFiError::InvalidFrame("Frame too short".into()));
        }

        let frame_control = data[0];
        let total_length = u16::from_le_bytes([data[1], data[2]]);
        let frame_type = data[3];

        if data.len() < 4 + total_length as usize + 2 {
            return Err(BluFiError::InvalidFrame(format!(
                "Frame length mismatch: header says {}, actual {}",
                total_length,
                data.len() - 4
            )));
        }

        let payload_len = total_length as usize;
        let payload = data[4..4 + payload_len].to_vec();
        let checksum = u16::from_le_bytes([data[data.len() - 2], data[data.len() - 1]]);

        // 验证校验和
        let computed_checksum = Self::compute_checksum(&data[1..data.len() - 2]);
        if checksum != computed_checksum {
            return Err(BluFiError::ChecksumMismatch {
                expected: checksum,
                found: computed_checksum,
            });
        }

        Ok(BluFiFrame {
            frame_control,
            total_length,
            frame_type,
            payload,
            checksum,
            raw: data.to_vec(),
        })
    }

    /// 从加密帧提取配网数据（SSID + Password）
    /// 适用于 Type 0x05 (Wi-Fi Cloud Config) 帧
    pub fn extract_provision_data(
        &self,
        encrypted_frame: &[u8],
    ) -> Result<ProvisionData, BluFiError> {
        // 1. 解析帧头
        let frame = Self::parse_frame(encrypted_frame)?;

        // 2. 解密 Payload
        let decrypted = self.decrypt(&frame.payload)?;

        // 3. 提取字段（TLV 格式）
        let mut ssid = None;
        let mut password = None;

        let mut i = 0;
        while i < decrypted.len() {
            if i + 2 > decrypted.len() {
                break;
            }
            let tlv_type = decrypted[i];
            let tlv_len = decrypted[i + 1] as usize;
            i += 2;

            if i + tlv_len > decrypted.len() {
                break;
            }

            match tlv_type {
                0x01 => {
                    // SSID
                    ssid = Some(String::from_utf8_lossy(&decrypted[i..i + tlv_len]).to_string());
                }
                0x02 => {
                    // Password
                    password =
                        Some(String::from_utf8_lossy(&decrypted[i..i + tlv_len]).to_string());
                }
                _ => {}
            }
            i += tlv_len;
        }

        Ok(ProvisionData { ssid, password })
    }

    /// 计算 16 位校验和（XMODEM CRC）
    fn compute_checksum(data: &[u8]) -> u16 {
        let mut crc: u16 = 0;
        for byte in data {
            let mut tmp = *byte;
            for _ in 0..8 {
                let carry = (crc ^ u16::from(tmp)) & 0x01;
                crc >>= 1;
                tmp >>= 1;
                if carry != 0 {
                    crc ^= 0xA001;
                }
            }
        }
        crc
    }

    /// 解密入站 BluFi 加密帧（完整流程）
    /// 这是 Ctrl4U 项目中 `aes128OfbDecrypt()` 的 Rust 实现
    pub fn decrypt_incoming_frame(&self, data: &[u8]) -> Result<Vec<u8>, BluFiError> {
        if data.is_empty() {
            return Err(BluFiError::InvalidInput("Empty data".into()));
        }

        // 检查帧控制字是否包含加密标志
        let frame_control = data[0];
        let is_encrypted = (frame_control & 0x01) != 0;

        if !is_encrypted {
            // 未加密帧直接返回
            return Ok(data.to_vec());
        }

        // 解析帧并解密 payload
        let frame = Self::parse_frame(data)?;
        self.decrypt(&frame.payload)
    }
}

// ============ BluFi 数据结构 ============

/// BluFi 帧
#[derive(Debug, Clone)]
pub struct BluFiFrame {
    pub frame_control: u8,
    pub total_length: u16,
    pub frame_type: u8,
    pub payload: Vec<u8>,
    pub checksum: u16,
    pub raw: Vec<u8>,
}

/// BluFi 帧类型常量
pub mod frame_type {
    /// 控制帧
    pub const CONTROL: u8 = 0x00;
    /// 数据帧
    pub const DATA: u8 = 0x01;
    /// Wi-Fi 配网请求
    pub const WIFI_CONFIG_REQUEST: u8 = 0x04;
    /// Wi-Fi 云端配置
    pub const WIFI_CLOUD_CONFIG: u8 = 0x05;
    /// 设备信息
    pub const DEVICE_INFO: u8 = 0x06;
}

/// BluFi 错误类型
#[derive(Debug, thiserror::Error)]
pub enum BluFiError {
    #[error("无效输入: {0}")]
    InvalidInput(String),

    #[error("无效帧: {0}")]
    InvalidFrame(String),

    #[error("校验和不匹配: expected={expected}, found={found}")]
    ChecksumMismatch { expected: u16, found: u16 },

    #[error("解密失败: {0}")]
    DecryptionFailed(String),

    #[error("编码错误: {0}")]
    EncodingError(String),
}

/// 配网数据
#[derive(Debug, Clone, serde::Serialize)]
pub struct ProvisionData {
    pub ssid: Option<String>,
    pub password: Option<String>,
}

// ============ 辅助函数 ============

/// PKCS7 填充
fn pad_pkcs7(data: &[u8], block_size: usize) -> Vec<u8> {
    let padding = block_size - (data.len() % block_size);
    let padding_byte = padding as u8;
    let mut padded = data.to_vec();
    padded.resize(data.len() + padding, padding_byte);
    padded
}

/// 移除 PKCS7 填充
fn unpad_pkcs7(data: &[u8]) -> Option<Vec<u8>> {
    if data.is_empty() {
        return None;
    }
    let padding = data[data.len() - 1] as usize;
    if padding == 0 || padding > 16 || padding > data.len() {
        return None;
    }
    // 验证所有填充字节
    if !data[data.len() - padding..]
        .iter()
        .all(|&b| b == padding as u8)
    {
        return None;
    }
    Some(data[..data.len() - padding].to_vec())
}

// ============ 测试 ============

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_encrypt_decrypt_roundtrip() {
        let crypto = BluFiCrypto::with_default_key();
        let plaintext = b"Hello, BluFi!";

        let ciphertext = crypto.encrypt(plaintext).unwrap();
        let decrypted = crypto.decrypt(&ciphertext).unwrap();

        assert_eq!(plaintext.to_vec(), decrypted);
    }

    #[test]
    fn test_blufi_frame_parse() {
        // 构造测试帧（未加密）
        let frame = vec![
            0x00, // Frame Control: 未加密
            0x04, 0x00, // Total Length: 4
            0x06, // Type: Device Info
            0x01, 0x02, 0x03, 0x04, // Payload: 4 bytes
            0x00, 0x00, // Checksum: placeholder
        ];
        let checksum = BluFiCrypto::compute_checksum(&frame[1..frame.len() - 2]);
        let mut frame_with_checksum = frame;
        let checksum_pos = frame_with_checksum.len() - 2;
        frame_with_checksum[checksum_pos] = checksum as u8;
        frame_with_checksum[checksum_pos + 1] = (checksum >> 8) as u8;

        let parsed = BluFiCrypto::parse_frame(&frame_with_checksum).unwrap();
        assert_eq!(parsed.frame_type, 0x06);
        assert_eq!(parsed.payload.len(), 4);
    }
}
