# BluFi 配网解密（Device Service）

## 职责

**iot-device-service** 通过 `POST /api/devices/:id/provision/decode` 接收 BluFi 相关载荷（如 Base64 帧），使用 **`zervi-blufi-crypto`**（AES-128-OFB）解密并解析配网数据。

## 配置

- **密钥 / IV**：十六进制字符串；解密后为 **16 字节**。  
  - 环境变量前缀：`YEDALL_DEVICE__BLUFI__DEFAULT_KEY`、`YEDALL_DEVICE__BLUFI__DEFAULT_IV`（见 `.env.example`）。  
  - 须与固件侧约定一致；更换后旧设备帧将无法解密。

## 实现位置

- Crate：`backend/crates/zervi-blufi-crypto/`
- HTTP：`backend/services/iot-device-service/src/handlers/provision.rs`、`services/blufi.rs`

## 安全提示

默认示例密钥仅用于开发；生产必须使用安全随机密钥并限制接口访问（鉴权 + 速率限制）。
