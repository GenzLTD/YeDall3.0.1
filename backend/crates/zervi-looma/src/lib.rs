//! Looma — Zervi 数据门控语义层（Wukong 赋能）
//!
//! ## 模块结构
//!
//! - **语义模型**：`PrivacyTier`、`DataRegion`、`Layer`，嵌入 Wukong Layer0/1/2 canonical 注册表。
//! - **策略**：`evaluate_cross_border`（硬编码兜底）+ YAML 配置驱动（`compliance` 模块）。
//! - **共识度**：`consensus` 模块提供 Jaccard 加权共识度计算。
//! - **合规检查**：`compliance` 模块提供 YAML 策略驱动的批量合规扫描。
//! - **AI 上下文**：`governance_prompt_fragment` / `governance_json`（全三层支持）。
//! - **MCP 钩子**：6 个工具（原 3 + 新增 3：consensus_score / compliance_scan / field_discover）。
//! - **中间件**（feature `axum`）：`attach_looma_context` 注入 [`middleware::LoomaRequestContext`]。
//!
//! ## 注册表加载方式
//!
//! 1. **编译时嵌入**（默认）：`CanonicalRegistry::global()` 自动加载 Layer0/1/2 JSON。
//! 2. **运行时动态加载**：设置环境变量 `LOOMA_LAYER_PATH` 指向 JSON 文件路径（逗号分隔）。
//! 3. **程序化加载**：`CanonicalRegistry::from_file()` 或 `CanonicalRegistry::parse()`。

pub mod compliance;
pub mod consensus;
pub mod error;
pub mod governance;
pub mod mcp_hooks;
pub mod policy;
pub mod region;
pub mod registry;
pub mod tiers;

#[cfg(feature = "axum")]
pub mod middleware;

pub use compliance::{load_policy_rules, ComplianceResult, ComplianceScanReport};
pub use consensus::{ConsensusReport, ConsensusResult};
pub use error::{LoomaError, Result};
pub use governance::{
    governance_json, governance_json_filtered, governance_prompt_fragment,
    governance_prompt_fragment_filtered,
};
pub use mcp_hooks::{call_looma_tool, looma_mcp_tool_specs, McpToolSpec};
pub use policy::{evaluate_cross_border, evaluate_cross_border_with_reason, FlowVerdict};
pub use region::DataRegion;
pub use registry::{CanonicalFieldMeta, CanonicalRegistry, Layer};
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
        let v = evaluate_cross_border(
            reg.resolve("email").unwrap().privacy_tier,
            DataRegion::Cn,
            DataRegion::Eu,
        );
        assert_eq!(v, FlowVerdict::DenyPlaintext);
    }

    #[test]
    fn global_registry_has_three_layers() {
        let reg = CanonicalRegistry::global();
        assert!(
            reg.total_fields() > 40,
            "Expected >40 fields across 3 layers"
        );
        let counts = reg.layer_counts();
        assert!(counts.get(&Layer::L0Identity).copied().unwrap_or(0) > 0);
        assert!(counts.get(&Layer::L1Interest).copied().unwrap_or(0) > 0);
        assert!(counts.get(&Layer::L2Profile).copied().unwrap_or(0) > 0);
    }

    #[test]
    fn consensus_report_works() {
        let reg = CanonicalRegistry::global();
        let report = ConsensusReport::from_registry(reg, 103);
        assert!(report.total_fields > 0);
        assert!(
            report.high_consensus_count
                + report.medium_consensus_count
                + report.low_consensus_count
                == report.total_fields
        );
    }

    #[test]
    fn compliance_policy_loads() {
        let rules = load_policy_rules().unwrap();
        assert_eq!(rules.version, "1.0");
        assert!(!rules.rules.is_empty());
    }
}
