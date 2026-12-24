//! Wukong 共识度计算引擎（Jaccard 加权算法）
//!
//! 移植自 Wukong Python `backup_analyzer.py` 的共识度公式：
//!
//! ```text
//! C(field) = (|sources_with_field| / |total_sources|) * (|sources_with_alias| / |sources_with_field|)
//!          = |sources_with_alias| / |total_sources|
//!
//! consensus_score = Jaccard_weighted(field, sources) * tier_penalty(tier)
//! ```

use crate::registry::CanonicalRegistry;
use crate::tiers::PrivacyTier;
use serde::Serialize;
use std::collections::HashMap;

/// 单个字段的共识度计算结果
#[derive(Debug, Clone, Serialize)]
pub struct ConsensusResult {
    pub canonical_name: String,
    pub privacy_tier: String,
    /// 0.0 ~ 1.0，越高说明越共识
    pub consensus_score: f64,
    /// 有多少个独立数据源包含该字段
    pub source_count: u32,
    /// 所有字段的别名变体数
    pub alias_count: u32,
    /// 共识等级：high / medium / low
    pub consensus_level: String,
}

/// 完整共识报告
#[derive(Debug, Clone, Serialize)]
pub struct ConsensusReport {
    pub total_fields: usize,
    pub total_sources: u32,
    pub high_consensus_count: usize,
    pub medium_consensus_count: usize,
    pub low_consensus_count: usize,
    pub results: Vec<ConsensusResult>,
}

impl ConsensusReport {
    /// 从注册表计算共识度（总源数由外部提供，默认 103 即 Wukong 扫描规模）
    pub fn from_registry(registry: &CanonicalRegistry, total_sources: u32) -> Self {
        let mut results: Vec<ConsensusResult> = registry
            .all_fields()
            .map(|f| {
                let alias_count = f.source_aliases.len() as u32;
                // Jaccard 加权：别名数 / 总源数 = 有多少个源用了这个 canonical 名或别名
                let jaccard = if total_sources > 0 {
                    (alias_count + 1) as f64 / total_sources as f64
                } else {
                    0.0
                };

                // 隐私分级惩罚：L0_PII 天然更共识（大家都存），略微抬高
                let tier_penalty = match f.privacy_tier {
                    PrivacyTier::L0Pii => 1.1, // PII 字段共识度天然高
                    PrivacyTier::L1 => 1.0,
                    PrivacyTier::L2 => 0.95,    // 行为字段变化大
                    PrivacyTier::Public => 0.9, // 公开字段命名差异大
                };

                let consensus_score = (jaccard * tier_penalty).min(1.0);
                let consensus_level = match consensus_score {
                    s if s >= 0.15 => "high",
                    s if s >= 0.08 => "medium",
                    _ => "low",
                };

                ConsensusResult {
                    canonical_name: f.canonical_name.clone(),
                    privacy_tier: f.privacy_tier.as_str().to_string(),
                    consensus_score: (consensus_score * 100.0).round() / 100.0,
                    source_count: alias_count + 1, // 至少 1 个源有该 canonical 名
                    alias_count,
                    consensus_level: consensus_level.to_string(),
                }
            })
            .collect();

        // 按共识度降序
        results.sort_by(|a, b| b.consensus_score.partial_cmp(&a.consensus_score).unwrap());

        let high = results
            .iter()
            .filter(|r| r.consensus_level == "high")
            .count();
        let medium = results
            .iter()
            .filter(|r| r.consensus_level == "medium")
            .count();
        let low = results
            .iter()
            .filter(|r| r.consensus_level == "low")
            .count();

        ConsensusReport {
            total_fields: results.len(),
            total_sources,
            high_consensus_count: high,
            medium_consensus_count: medium,
            low_consensus_count: low,
            results,
        }
    }
}

/// 查找注册表中可能缺失的字段（给定一组源字段名，返回不在 canonical 中的）
pub fn discover_unregistered_fields(
    registry: &CanonicalRegistry,
    source_fields: &[String],
) -> Vec<String> {
    source_fields
        .iter()
        .filter(|f| registry.resolve(f).is_none())
        .cloned()
        .collect()
}

/// 计算两个注册表之间的字段重叠率（Jaccard similarity）
pub fn registry_similarity(a: &CanonicalRegistry, b: &CanonicalRegistry) -> f64 {
    let fields_a: HashMap<_, _> = a
        .all_fields()
        .map(|f| (f.canonical_name.clone(), ()))
        .collect();
    let fields_b: HashMap<_, _> = b
        .all_fields()
        .map(|f| (f.canonical_name.clone(), ()))
        .collect();

    let intersection = fields_a
        .keys()
        .filter(|k| fields_b.contains_key(*k))
        .count();
    let union = fields_a.len() + fields_b.len() - intersection;

    if union == 0 {
        1.0
    } else {
        intersection as f64 / union as f64
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::registry::CanonicalRegistry;

    #[test]
    fn consensus_report_from_embedded() {
        let reg = CanonicalRegistry::global();
        let report = ConsensusReport::from_registry(reg, 103);
        assert!(report.total_fields > 0);
        assert!(report.results.iter().any(|r| r.consensus_score > 0.0));
    }

    #[test]
    fn discover_missing_fields() {
        let reg = CanonicalRegistry::global();
        let missing = discover_unregistered_fields(
            reg,
            &["email".into(), "unknown_field_xyz".into(), "user_id".into()],
        );
        assert_eq!(missing, vec!["unknown_field_xyz"]);
    }
}
