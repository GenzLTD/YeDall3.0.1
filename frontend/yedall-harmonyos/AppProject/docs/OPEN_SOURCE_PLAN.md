# YeDall 开源计划

## 目标

将 YeDall 项目中可独立复用的模块拆分为独立的开源项目，降低 IoT 开发门槛，建立开发者生态。

---

## 可独立发布的模块

### 1. `kasaya` — HarmonyOS Auth HAR 框架

| 属性 | 内容 |
|------|------|
| 仓库 | `github.com/yedall/kasaya` |
| 语言 | ArkTS（HarmonyOS HAR） |
| 依赖 | @ohos.net.http, @kit.BasicServicesKit |
| 功能 | 登录/注册、Token 管理、Session 恢复、自动刷新、请求拦截 |
| 发布方式 | OHPM 注册表（`ohpm install kasaya`） |
| 文档 | README_zh.md + API 参考 |
| 开源协议 | Apache 2.0 |

**独立价值**：任何 HarmonyOS 应用只需 `ohpm install kasaya` 即可获得完整的认证体系。

### 2. `zervi-blufi-crypto` — Rust BluFi 加密库

| 属性 | 内容 |
|------|------|
| 仓库 | `github.com/yedall/blufi-crypto` |
| 语言 | Rust（no_std 兼容） |
| 依赖 | aes, sha2, hmac, rand_core |
| 功能 | BluFi 协议加密/解密、密钥协商、DH 交换、CRC 校验 |
| 发布方式 | crates.io（`cargo add zervi-blufi-crypto`） |
| 文档 | docs.rs + 示例代码 |
| 开源协议 | MIT / Apache 2.0 双许可 |

**独立价值**：ESP32/ESP8266 等 IoT 设备可通过 BluFi 协议安全配网，本库提供标准化的 Rust 实现。

### 3. `yedall-mcp-tools` — MCP 工具集（待拆分）

| 属性 | 内容 |
|------|------|
| 仓库 | `github.com/yedall/mcp-tools` |
| 语言 | Rust |
| 依赖 | rmx-mcp, serde, tokio |
| 功能 | 设备发现、设备控制、传感器读取等 MCP 工具 |
| 发布方式 | crates.io |
| 开源协议 | Apache 2.0 |

---

## 发布路线图

| 阶段 | 时间 | 事项 |
|------|------|------|
| Phase 1 | 竞赛结束后 2 周 | kasaya HAR 发布到 OHPM，blufi-crypto 发布到 crates.io |
| Phase 2 | Phase 1 后 2 周 | 编写完整英文文档，录制入门视频 |
| Phase 3 | Phase 2 后 1 周 | 发布 mcp-tools，撰写技术博客推广 |
| Phase 4 | 持续 | 社区经营（Issue 响应、PR Review、Discord/微信群）|

---

## 开源社区运营策略

1. **中文首发**：先在国内社区（掘金、CSDN、华为开发者论坛）发布技术文章
2. **英文扩展**：同步到 dev.to、Hacker News、Reddit r/rust
3. **视频教程**：B 站 + YouTube 双平台发布「10 分钟接入 Kasaya」教学视频
4. **竞赛背书**：在 README 中标注「华为 HarmonyOS 创新应用竞赛参赛作品」

---

## 许可证选择

```
kasaya (HAR):          Apache 2.0
blufi-crypto (crate):  MIT OR Apache 2.0
mcp-tools (crate):     Apache 2.0
yedall App:            AGPL 3.0 (保留 SaaS 约束)
```
