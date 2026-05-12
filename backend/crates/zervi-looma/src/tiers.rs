//! 隐私分级（与 Wukong Layer0 `privacy_level` / `privacy_tiers` 对齐）

use serde::{Deserialize, Serialize};

/// 字段级隐私分级
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub enum PrivacyTier {
    /// 强 PII（email、phone 等）
    #[serde(rename = "L0_PII")]
    L0Pii,
    /// 间接身份
    #[serde(rename = "L1")]
    L1,
    /// 行为与偏好（Layer1/2）
    #[serde(rename = "L2")]
    L2,
    /// 公开 / 非敏感
    #[serde(rename = "public")]
    Public,
}

impl PrivacyTier {
    pub fn as_str(self) -> &'static str {
        match self {
            PrivacyTier::L0Pii => "L0_PII",
            PrivacyTier::L1 => "L1",
            PrivacyTier::L2 => "L2",
            PrivacyTier::Public => "public",
        }
    }

    /// 从 Wukong schema 中的 `privacy_level` 字符串解析
    pub fn from_wukong_label(s: &str) -> Option<Self> {
        match s {
            "L0_PII" => Some(PrivacyTier::L0Pii),
            "L1" => Some(PrivacyTier::L1),
            "L2" => Some(PrivacyTier::L2),
            "public" => Some(PrivacyTier::Public),
            _ => None,
        }
    }

    /// 无显式标记时，根据 `private: bool` 推断弱默认
    pub fn from_private_flag(private: bool) -> Self {
        if private {
            PrivacyTier::L1
        } else {
            PrivacyTier::Public
        }
    }
}
