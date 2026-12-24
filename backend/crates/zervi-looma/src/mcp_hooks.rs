//! MCP 工具 schema 与调用辅助（由服务层注册到 HTTP MCP 端点）

use crate::compliance;
use crate::consensus::ConsensusReport;
use crate::governance;
use crate::policy::evaluate_cross_border_with_reason;
use crate::region::DataRegion;
use crate::registry::CanonicalRegistry;
use serde_json::{json, Value};

#[derive(Debug, Clone)]
pub struct McpToolSpec {
    pub name: String,
    pub description: String,
    pub input_schema: Value,
}

/// Looma 相关 MCP 工具清单（与 YeDall `yedall_*` 工具并列注册）
/// 现在包含 6 个工具（原 3 + 新增 3）
pub fn looma_mcp_tool_specs() -> Vec<McpToolSpec> {
    vec![
        // ── 原有工具 ──
        McpToolSpec {
            name: "looma_canonical_field_describe".into(),
            description:
                "按 Wukong/Layer0/1/2 共识 schema 描述 canonical 字段的隐私分级与别名（支持别名反查）"
                    .into(),
            input_schema: json!({
                "type": "object",
                "properties": {
                    "field": { "type": "string", "description": "canonical 名或源字段别名，如 email / user_email" }
                },
                "required": ["field"]
            }),
        },
        McpToolSpec {
            name: "looma_cross_border_evaluate".into(),
            description: "基于隐私分级与源/目标驻留区，给出粗粒度跨境流 verdict（非法律意见）"
                .into(),
            input_schema: json!({
                "type": "object",
                "properties": {
                    "field": { "type": "string", "description": "canonical 名或别名" },
                    "source_region": { "type": "string", "description": "CN | EU | SG | OTHER" },
                    "dest_region": { "type": "string", "description": "CN | EU | SG | OTHER" }
                },
                "required": ["field", "source_region", "dest_region"]
            }),
        },
        McpToolSpec {
            name: "looma_governance_context".into(),
            description:
                "返回可注入 AI system prompt 的数据治理摘要（全三层字段表 + 隐私分级说明）".into(),
            input_schema: json!({
                "type": "object",
                "properties": {
                    "format": { "type": "string", "description": "text | json", "default": "text" },
                    "layer": { "type": "string", "description": "L0_identity | L1_interest | L2_profile | all (default: all)" }
                }
            }),
        },
        // ── 新增工具 ──
        McpToolSpec {
            name: "looma_consensus_score".into(),
            description: "计算所有 canonical 字段的 Wukong 共识度评分（Jaccard 加权），返回按共识度排序的报告"
                .into(),
            input_schema: json!({
                "type": "object",
                "properties": {
                    "total_sources": { "type": "integer", "description": "总数据源数，默认 103", "default": 103 },
                    "layer": { "type": "string", "description": "按 Layer 过滤：L0_identity | L1_interest | L2_profile | all", "default": "all" }
                }
            }),
        },
        McpToolSpec {
            name: "looma_compliance_scan".into(),
            description: "对注册表中所有字段执行跨境合规扫描，返回按 verdict 分类的报告及适用法规"
                .into(),
            input_schema: json!({
                "type": "object",
                "properties": {
                    "source_region": { "type": "string", "description": "数据源驻留区：CN | EU | SG | OTHER" },
                    "dest_region": { "type": "string", "description": "目标驻留区：CN | EU | SG | OTHER" }
                },
                "required": ["source_region", "dest_region"]
            }),
        },
        McpToolSpec {
            name: "looma_field_discover".into(),
            description: "给定一组源字段名，发现哪些字段未在 canonical 注册表中注册（辅助元数据盘点）"
                .into(),
            input_schema: json!({
                "type": "object",
                "properties": {
                    "fields": { "type": "array", "items": { "type": "string" }, "description": "待检查的字段名列表" }
                },
                "required": ["fields"]
            }),
        },
    ]
}

/// 执行 MCP 工具体（同步、无 IO，除策略加载外）
pub fn call_looma_tool(
    registry: &CanonicalRegistry,
    tool: &str,
    arguments: &Value,
) -> Result<Value, String> {
    match tool {
        "looma_canonical_field_describe" => {
            let field = arguments
                .get("field")
                .and_then(|v| v.as_str())
                .ok_or_else(|| "field required".to_string())?;
            let meta = registry
                .resolve(field)
                .ok_or_else(|| format!("unknown field: {field}"))?;
            Ok(json!({
                "canonical_name": meta.canonical_name,
                "json_key": meta.json_key,
                "privacy_tier": meta.privacy_tier.as_str(),
                "layer": meta.layer.as_str(),
                "description": meta.description,
                "source_aliases": meta.source_aliases,
                "notes": meta.notes,
            }))
        }
        "looma_cross_border_evaluate" => {
            let field = arguments
                .get("field")
                .and_then(|v| v.as_str())
                .ok_or_else(|| "field required".to_string())?;
            let src = arguments
                .get("source_region")
                .and_then(|v| v.as_str())
                .ok_or_else(|| "source_region required".to_string())?;
            let dst = arguments
                .get("dest_region")
                .and_then(|v| v.as_str())
                .ok_or_else(|| "dest_region required".to_string())?;
            let meta = registry
                .resolve(field)
                .ok_or_else(|| format!("unknown field: {field}"))?;
            let source =
                DataRegion::parse(src).ok_or_else(|| format!("unknown source_region: {src}"))?;
            let dest =
                DataRegion::parse(dst).ok_or_else(|| format!("unknown dest_region: {dst}"))?;
            let (verdict, reason) =
                evaluate_cross_border_with_reason(meta.privacy_tier, source, dest);
            Ok(json!({
                "field": meta.canonical_name,
                "privacy_tier": meta.privacy_tier.as_str(),
                "source_region": source.as_str(),
                "dest_region": dest.as_str(),
                "verdict": verdict.as_str(),
                "reason": reason,
                "disclaimer": "Heuristic only; not legal advice. Production must use audited policy packs.",
            }))
        }
        "looma_governance_context" => {
            let fmt = arguments
                .get("format")
                .and_then(|v| v.as_str())
                .unwrap_or("text");
            let layer_filter = arguments
                .get("layer")
                .and_then(|v| v.as_str())
                .unwrap_or("all");
            if fmt == "json" {
                Ok(governance::governance_json_filtered(registry, layer_filter))
            } else {
                Ok(
                    json!({ "text": governance::governance_prompt_fragment_filtered(registry, layer_filter) }),
                )
            }
        }
        // ── 新增工具实现 ──
        "looma_consensus_score" => {
            let total_sources = arguments
                .get("total_sources")
                .and_then(|v| v.as_u64())
                .unwrap_or(103) as u32;
            let layer_filter = arguments
                .get("layer")
                .and_then(|v| v.as_str())
                .unwrap_or("all");

            let report = ConsensusReport::from_registry(registry, total_sources);

            // 按 layer 过滤
            let filtered: Vec<_> = if layer_filter == "all" {
                report.results
            } else {
                report
                    .results
                    .into_iter()
                    .filter(|r| {
                        registry
                            .resolve(&r.canonical_name)
                            .map(|m| m.layer.as_str() == layer_filter)
                            .unwrap_or(false)
                    })
                    .collect()
            };

            let high = filtered
                .iter()
                .filter(|r| r.consensus_level == "high")
                .count();
            let medium = filtered
                .iter()
                .filter(|r| r.consensus_level == "medium")
                .count();
            let low = filtered
                .iter()
                .filter(|r| r.consensus_level == "low")
                .count();

            Ok(serde_json::to_value(&json!({
                "total_sources": total_sources,
                "total_fields": filtered.len(),
                "high_consensus": high,
                "medium_consensus": medium,
                "low_consensus": low,
                "results": filtered,
            }))
            .unwrap_or_default())
        }
        "looma_compliance_scan" => {
            let src = arguments
                .get("source_region")
                .and_then(|v| v.as_str())
                .ok_or_else(|| "source_region required".to_string())?;
            let dst = arguments
                .get("dest_region")
                .and_then(|v| v.as_str())
                .ok_or_else(|| "dest_region required".to_string())?;
            let source =
                DataRegion::parse(src).ok_or_else(|| format!("unknown source_region: {src}"))?;
            let dest =
                DataRegion::parse(dst).ok_or_else(|| format!("unknown dest_region: {dst}"))?;

            let fields: Vec<(&str, crate::tiers::PrivacyTier)> = registry
                .all_fields()
                .map(|f| (f.canonical_name.as_str(), f.privacy_tier))
                .collect();

            // 尝试加载 YAML 策略，失败则用硬编码兜底
            let rules = compliance::load_policy_rules().unwrap_or_else(|_| {
                // 空规则列表会触发兜底逻辑
                compliance::PolicyRules {
                    version: "fallback".into(),
                    description: "Fallback hardcoded rules".into(),
                    rules: vec![],
                    compliance_requirements: vec![],
                }
            });

            let scan = compliance::compliance_scan(&rules, &fields, source, dest);
            Ok(serde_json::to_value(&scan).unwrap_or_default())
        }
        "looma_field_discover" => {
            let fields: Vec<String> = arguments
                .get("fields")
                .and_then(|v| v.as_array())
                .map(|arr| {
                    arr.iter()
                        .filter_map(|v| v.as_str().map(String::from))
                        .collect()
                })
                .ok_or_else(|| "fields array required".to_string())?;

            let unregistered = crate::consensus::discover_unregistered_fields(registry, &fields);
            let registered: Vec<&String> = fields
                .iter()
                .filter(|f| !unregistered.contains(f))
                .collect();

            Ok(json!({
                "total_checked": fields.len(),
                "registered_count": registered.len(),
                "unregistered_count": unregistered.len(),
                "registered": registered,
                "unregistered": unregistered,
            }))
        }
        _ => Err(format!("unknown looma tool: {tool}")),
    }
}
