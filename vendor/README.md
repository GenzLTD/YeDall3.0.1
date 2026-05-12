# Vendor — 离线框架快照

本目录存放 **Zervi Framework 便携包**（来自 U 盘 `zervi-framework` 卷的 `zervi-framework-package`），对应 YeDall **1.x / 2.x** 时代的通用 crate 命名与示例（`crates/common`、`examples/*`）。

YeDall **3.0** 主代码在 `backend/`，crate 已演进为 `zervi-common`、`zervi-config` 等；此处副本用于：

- 对照 API 与模块划分，做迁移或代码审查  
- 离线运行 `vendor/zervi-framework-package/examples/*` 最小示例  
- 与新开发者说明「框架包」与「3.0 单体仓库」的关系  

更新快照时，将 U 盘根目录下 `zervi-framework-package` 整包覆盖到 `vendor/zervi-framework-package/` 即可。

## 构建说明

该快照与 **YeDall 3.0 主 `backend/` 工作区独立**，不加入根 `backend/Cargo.toml` 的 `members`，避免与 `zervi-*` 重名或双份依赖。在子目录内单独构建时，若与当前本机已解析的 `axum` 等版本不兼容，属预期现象；以文档与目录对照为主，需要可运行的最小示例时，可在该包目录下执行 `cargo check` 并按错误提示将依赖与 3.0 仓库对齐，或仅参考 `examples/` 源码结构。
