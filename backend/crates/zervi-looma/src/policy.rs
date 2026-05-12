//! 跨境 / 驻留粗粒度策略（可后续替换为配置驱动或 PG 策略表）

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
}

/// 极简规则引擎：用于门控与 AI 解释；生产环境应接入正式 Looma 策略配置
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
