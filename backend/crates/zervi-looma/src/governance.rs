//! 供 AI 系统提示拼接的治理上下文片段

use crate::registry::CanonicalRegistry;
use serde_json::json;

/// 生成可注入 LLM system 或 tool 结果的短文本（中英混合，便于国内模型）
pub fn governance_prompt_fragment(registry: &CanonicalRegistry) -> String {
    let mut tiers = String::new();
    for (k, v) in registry.privacy_tier_help() {
        tiers.push_str(&format!("- {}: {}\n", k, v));
    }
    format!(
        "[Looma 数据治理 — Layer0 共识字段]\n\
         以下为隐私分级说明（源自多源元数据共识 schema）：\n\
         {tiers}\
         对具体字段查询请使用 MCP 工具 `looma_canonical_field_describe`；\
         跨境评估请使用 `looma_cross_border_evaluate`。"
    )
}

/// JSON 形态，便于前端或 BFF 消费
pub fn governance_json(registry: &CanonicalRegistry) -> serde_json::Value {
    let fields: Vec<_> = registry
        .all_fields()
        .map(|f| {
            json!({
                "canonical": f.canonical_name,
                "privacy_tier": f.privacy_tier.as_str(),
                "description": f.description,
            })
        })
        .collect();
    json!({
        "layer": "L0_identity",
        "privacy_tiers": registry.privacy_tier_help(),
        "fields_summary": fields,
    })
}
