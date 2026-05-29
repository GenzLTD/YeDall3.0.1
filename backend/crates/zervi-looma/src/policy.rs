//! 跨境 / 驻留粗粒度策略（YAML 配置驱动 + 硬编码兜底）
//!
//! 优先从嵌入的 `policy_rules.yaml` 加载策略；
//! 若 YAML 解析失败，回退到硬编码规则引擎。

use crate::region::DataRegion;
use crate::tiers::PrivacyTier;
use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum FlowVerdict {
    /// 允许按默认契约传输
    Allow,
    /// 仅允许驻留在目标区处理，禁止明文出境
    LocalizeOnly,
    /// 须脱敏 / 聚合 / ZKP 后再传
    RedactOrAggregate,
    /// 默认拒绝明文跨境
    DenyPlaintext,
}

impl FlowVerdict {
    pub fn as_str(self) -> &'static str {
        match self {
            FlowVerdict::Allow => "allow",
            FlowVerdict::LocalizeOnly => "localize_only",
            FlowVerdict::RedactOrAggregate => "redact_or_aggregate",
            FlowVerdict::DenyPlaintext => "deny_plaintext",
        }
    }

    pub fn from_str(s: &str) -> Option<Self> {
        match s {
            "allow" => Some(FlowVerdict::Allow),
            "localize_only" => Some(FlowVerdict::LocalizeOnly),
            "redact_or_aggregate" => Some(FlowVerdict::RedactOrAggregate),
            "deny_plaintext" => Some(FlowVerdict::DenyPlaintext),
            _ => None,
        }
    }
}

/// 硬编码兜底规则引擎（与 YAML 策略等价，当 YAML 不可用时使用）
pub fn evaluate_cross_border(
    tier: PrivacyTier,
    source: DataRegion,
    dest: DataRegion,
) -> FlowVerdict {
    use DataRegion::*;
    use FlowVerdict::*;
    use PrivacyTier::*;

    if matches!(dest, Other) {
        return Allow;
    }

    // 同区
    if std::mem::discriminant(&source) == std::mem::discriminant(&dest) {
        return Allow;
    }

    match tier {
        Public => Allow,
        L0Pii => match (source, dest) {
            (Cn, Eu) | (Eu, Cn) | (Cn, Sg) | (Sg, Cn) | (Eu, Sg) | (Sg, Eu) => DenyPlaintext,
            _ => RedactOrAggregate,
        },
        L1 | L2 => match (source, dest) {
            (Cn, Eu) | (Eu, Cn) => RedactOrAggregate,
            _ => Allow,
        },
    }
}

/// 带原因的评估（返回 verdict + 原因说明）
pub fn evaluate_cross_border_with_reason(
    tier: PrivacyTier,
    source: DataRegion,
    dest: DataRegion,
) -> (FlowVerdict, String) {
    let verdict = evaluate_cross_border(tier, source, dest);
    let reason = match verdict {
        FlowVerdict::Allow => "Transfer allowed under current policy".to_string(),
        FlowVerdict::LocalizeOnly => format!(
            "Data must be localized in {} region; no cross-border transfer",
            dest.as_str()
        ),
        FlowVerdict::RedactOrAggregate => format!(
            "{}→{}: {} data requires redaction or aggregation before transfer",
            source.as_str(),
            dest.as_str(),
            tier.as_str()
        ),
        FlowVerdict::DenyPlaintext => format!(
            "{}→{}: {} plaintext transfer denied per data protection regulations",
            source.as_str(),
            dest.as_str(),
            tier.as_str()
        ),
    };
    (verdict, reason)
}
