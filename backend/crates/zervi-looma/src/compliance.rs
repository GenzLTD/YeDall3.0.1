//! 合规检查模块：基于 YAML 策略规则进行跨境合规评估
//!
//! 替代 policy.rs 中的硬编码 match 分支，支持：
//! - YAML 配置驱动策略
//! - 合规法规清单查询
//! - 批量字段合规扫描

use crate::policy::FlowVerdict;
use crate::region::DataRegion;
use crate::tiers::PrivacyTier;
use serde::{Deserialize, Serialize};

/// YAML 策略规则结构
#[derive(Debug, Clone, Deserialize)]
pub struct PolicyRules {
    pub version: String,
    pub description: String,
    pub rules: Vec<PolicyRule>,
    #[serde(default)]
    pub compliance_requirements: Vec<ComplianceRequirement>,
}

#[derive(Debug, Clone, Deserialize)]
pub struct PolicyRule {
    pub privacy_tier: String,
    pub source_region: String,
    pub dest_region: String,
    #[serde(default)]
    pub same_region: bool,
    pub verdict: String,
    pub reason: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ComplianceRequirement {
    pub regulation: String,
    pub regions: Vec<String>,
    pub description: String,
    pub key_requirements: Vec<String>,
}

/// 合规检查结果
#[derive(Debug, Clone, Serialize)]
pub struct ComplianceResult {
    pub field: String,
    pub privacy_tier: String,
    pub source_region: String,
    pub dest_region: String,
    pub verdict: String,
    pub reason: String,
    pub applicable_regulations: Vec<String>,
}

/// 批量合规扫描结果
#[derive(Debug, Clone, Serialize)]
pub struct ComplianceScanReport {
    pub source_region: String,
    pub dest_region: String,
    pub total_fields: usize,
    pub denied_count: usize,
    pub redact_count: usize,
    pub allowed_count: usize,
    pub results: Vec<ComplianceResult>,
    pub relevant_regulations: Vec<ComplianceRequirement>,
}

/// 从嵌入的 YAML 加载策略规则
static EMBEDDED_POLICY: &str = include_str!("../assets/policy_rules.yaml");

/// 解析嵌入的 YAML 策略（编译时）
pub fn load_policy_rules() -> Result<PolicyRules, String> {
    serde_yaml::from_str(EMBEDDED_POLICY).map_err(|e| format!("Failed to parse policy YAML: {e}"))
}

/// 从 YAML 字符串加载策略（运行时）
pub fn load_policy_rules_from_str(yaml: &str) -> Result<PolicyRules, String> {
    serde_yaml::from_str(yaml).map_err(|e| format!("Failed to parse policy YAML: {e}"))
}

/// 基于 YAML 策略规则评估跨境合规
pub fn evaluate_with_policy(
    rules: &PolicyRules,
    tier: PrivacyTier,
    source: DataRegion,
    dest: DataRegion,
) -> (FlowVerdict, String) {
    let tier_str = tier.as_str();
    let src_str = source.as_str();
    let dst_str = dest.as_str();
    let same_region = std::mem::discriminant(&source) == std::mem::discriminant(&dest);

    for rule in &rules.rules {
        // 检查隐私分级匹配
        if rule.privacy_tier != "*" && rule.privacy_tier != tier_str {
            continue;
        }
        // 检查 same_region 匹配
        if rule.same_region && !same_region {
            continue;
        }
        if !rule.same_region && same_region {
            continue;
        }
        // 检查源区匹配
        if rule.source_region != "*" && rule.source_region != src_str {
            continue;
        }
        // 检查目标区匹配
        if rule.dest_region != "*" && rule.dest_region != dst_str {
            continue;
        }

        // 匹配成功，返回 verdict
        let verdict = match rule.verdict.as_str() {
            "allow" => FlowVerdict::Allow,
            "localize_only" => FlowVerdict::LocalizeOnly,
            "redact_or_aggregate" => FlowVerdict::RedactOrAggregate,
            "deny_plaintext" => FlowVerdict::DenyPlaintext,
            _ => FlowVerdict::Allow,
        };
        return (verdict, rule.reason.clone());
    }

    // 未匹配到任何规则，默认放行
    (FlowVerdict::Allow, "No matching rule; default allow".into())
}

/// 获取适用于给定区域组合的法规清单
pub fn applicable_regulations(
    rules: &PolicyRules,
    source: DataRegion,
    dest: DataRegion,
) -> Vec<&ComplianceRequirement> {
    let src = source.as_str();
    let dst = dest.as_str();

    rules
        .compliance_requirements
        .iter()
        .filter(|r| r.regions.contains(&src.to_string()) || r.regions.contains(&dst.to_string()))
        .collect()
}

/// 批量合规扫描：对注册表中所有字段评估跨境风险
pub fn compliance_scan(
    rules: &PolicyRules,
    fields: &[(&str, PrivacyTier)],
    source: DataRegion,
    dest: DataRegion,
) -> ComplianceScanReport {
    let mut results = Vec::new();
    let regs = applicable_regulations(rules, source, dest);

    for (field_name, tier) in fields {
        let (verdict, reason) = evaluate_with_policy(rules, *tier, source, dest);
        results.push(ComplianceResult {
            field: field_name.to_string(),
            privacy_tier: tier.as_str().to_string(),
            source_region: source.as_str().to_string(),
            dest_region: dest.as_str().to_string(),
            verdict: verdict.as_str().to_string(),
            reason,
            applicable_regulations: regs.iter().map(|r| r.regulation.clone()).collect(),
        });
    }

    let denied = results
        .iter()
        .filter(|r| r.verdict == "deny_plaintext")
        .count();
    let redact = results
        .iter()
        .filter(|r| r.verdict == "redact_or_aggregate")
        .count();
    let allowed = results.len() - denied - redact;

    ComplianceScanReport {
        source_region: source.as_str().to_string(),
        dest_region: dest.as_str().to_string(),
        total_fields: results.len(),
        denied_count: denied,
        redact_count: redact,
        allowed_count: allowed,
        results,
        relevant_regulations: regs.into_iter().cloned().collect(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn load_and_evaluate_embedded_policy() {
        let rules = load_policy_rules().unwrap();
        assert_eq!(rules.version, "1.0");

        // CN→EU L0_PII should be deny_plaintext
        let (v, reason) = evaluate_with_policy(
            &rules,
            PrivacyTier::L0Pii,
            DataRegion::Cn,
            DataRegion::Eu,
        );
        assert_eq!(v, FlowVerdict::DenyPlaintext);
        assert!(reason.contains("PIPL") || reason.contains("GDPR"));
    }

    #[test]
    fn same_region_allows_all() {
        let rules = load_policy_rules().unwrap();
        let (v, _) = evaluate_with_policy(
            &rules,
            PrivacyTier::L0Pii,
            DataRegion::Cn,
            DataRegion::Cn,
        );
        assert_eq!(v, FlowVerdict::Allow);
    }

    #[test]
    fn applicable_regulations_cn_eu() {
        let rules = load_policy_rules().unwrap();
        let regs = applicable_regulations(&rules, DataRegion::Cn, DataRegion::Eu);
        assert!(regs.iter().any(|r| r.regulation == "PIPL"));
        assert!(regs.iter().any(|r| r.regulation == "GDPR"));
    }
}
