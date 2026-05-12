//! Looma — Zervi 数据门控语义层（Wukong 赋能部分）
//!
//! - **语义模型**：`PrivacyTier`、`DataRegion`、嵌入的 Layer0 canonical 注册表（JSON 制品）。
//! - **策略**：`evaluate_cross_border` 粗粒度流 verdict（可替换为配置/DB）。
//! - **AI 上下文**：`governance_prompt_fragment` / `governance_json`。
//! - **MCP 钩子**：`looma_mcp_tool_specs`、`call_looma_tool` 供 `ai-brain-service` 注册。
//! - **中间件**（feature `axum`）：`attach_looma_context` 注入 [`middleware::LoomaRequestContext`]。
//!
//! **管线工具**（重离线扫描、元数据库盘点）仍放在仓库外或独立 Python 作业；
//! 生成的新版 `layer0_identity.json` 可通过 [`CanonicalRegistry::parse`] 加载或替换 `assets/` 后重建。

pub mod error;
pub mod governance;
pub mod mcp_hooks;
pub mod policy;
pub mod region;
pub mod registry;
pub mod tiers;

#[cfg(feature = "axum")]
pub mod middleware;

pub use error::{LoomaError, Result};
pub use governance::{governance_json, governance_prompt_fragment};
pub use mcp_hooks::{call_looma_tool, looma_mcp_tool_specs, McpToolSpec};
pub use policy::{evaluate_cross_border, FlowVerdict};
pub use region::DataRegion;
pub use registry::{CanonicalFieldMeta, CanonicalRegistry};
pub use tiers::PrivacyTier;

#[cfg(feature = "axum")]
pub use middleware::{attach_looma_context, LoomaRequestContext};

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn resolve_alias_and_cross_border() {
        let json = r#"{
            "properties": {
                "email": {
                    "canonical_name": "email",
                    "description": "mailbox",
                    "privacy_level": "L0_PII",
                    "source_aliases": ["mail", "user_email"]
                }
            },
            "privacy_tiers": {"L0_PII": "PII tier"}
        }"#;
        let reg = CanonicalRegistry::parse(json).unwrap();
        assert_eq!(reg.resolve("mail").unwrap().canonical_name, "email");
        let v = crate::policy::evaluate_cross_border(
            reg.resolve("email").unwrap().privacy_tier,
            crate::region::DataRegion::Cn,
            crate::region::DataRegion::Eu,
        );
        assert_eq!(v, crate::policy::FlowVerdict::DenyPlaintext);
    }
}
