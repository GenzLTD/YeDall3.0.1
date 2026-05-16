//! MCP 工具 schema 与调用辅助（由服务层注册到 HTTP MCP 端点）

use crate::governance;
use crate::policy::evaluate_cross_border;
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
pub fn looma_mcp_tool_specs() -> Vec<McpToolSpec> {
    vec![
        McpToolSpec {
            name: "looma_canonical_field_describe".into(),
            description:
                "按 Wukong/Layer0 共识 schema 描述 canonical 字段的隐私分级与别名（支持别名反查）"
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
                "返回可注入 AI system prompt 的数据治理摘要（Layer0 字段表 + 隐私分级说明）".into(),
            input_schema: json!({
                "type": "object",
                "properties": {
                    "format": { "type": "string", "description": "text | json", "default": "text" }
                }
            }),
        },
    ]
}

/// 执行 MCP 工具体（同步、无 IO）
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
            let verdict = evaluate_cross_border(meta.privacy_tier, source, dest);
            Ok(json!({
                "field": meta.canonical_name,
                "privacy_tier": meta.privacy_tier.as_str(),
                "source_region": source.as_str(),
                "dest_region": dest.as_str(),
                "verdict": verdict.as_str(),
                "disclaimer": "Heuristic only; not legal advice. Production must use audited policy packs.",
            }))
        }
        "looma_governance_context" => {
            let fmt = arguments
                .get("format")
                .and_then(|v| v.as_str())
                .unwrap_or("text");
            if fmt == "json" {
                Ok(governance::governance_json(registry))
            } else {
                Ok(json!({ "text": governance::governance_prompt_fragment(registry) }))
            }
        }
        _ => Err(format!("unknown looma tool: {tool}")),
    }
}
