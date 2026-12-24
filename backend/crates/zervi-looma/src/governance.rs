//! 供 AI 系统提示拼接的治理上下文片段（全三层：Layer0/1/2）

use crate::registry::{CanonicalRegistry, Layer};
use serde_json::json;

/// 生成可注入 LLM system 或 tool 结果的短文本（中英混合，便于国内模型）
/// 默认显示全三层
pub fn governance_prompt_fragment(registry: &CanonicalRegistry) -> String {
    governance_prompt_fragment_filtered(registry, "all")
}

/// 按 Layer 过滤的文本形态治理摘要
pub fn governance_prompt_fragment_filtered(
    registry: &CanonicalRegistry,
    layer_filter: &str,
) -> String {
    let mut tiers = String::new();
    for (k, v) in registry.privacy_tier_help() {
        tiers.push_str(&format!("- {}: {}\n", k, v));
    }

    let layer_info = registry.layer_counts();
    let total = registry.total_fields();
    let l0 = layer_info.get(&Layer::L0Identity).unwrap_or(&0);
    let l1 = layer_info.get(&Layer::L1Interest).unwrap_or(&0);
    let l2 = layer_info.get(&Layer::L2Profile).unwrap_or(&0);

    let fields_summary = match layer_filter {
        "L0_identity" => format_layer_fields(registry, Layer::L0Identity),
        "L1_interest" => format_layer_fields(registry, Layer::L1Interest),
        "L2_profile" => format_layer_fields(registry, Layer::L2Profile),
        _ => format_all_layer_fields(registry),
    };

    format!(
        "[Looma 数据治理 — Wukong 共识字段注册表]\n\
         总字段数: {total} (L0_identity: {l0}, L1_interest: {l1}, L2_profile: {l2})\n\
         \n隐私分级说明：\n\
         {tiers}\n\
         共识字段清单：\n\
         {fields_summary}\n\
         对具体字段查询请使用 MCP 工具 `looma_canonical_field_describe`；\n\
         跨境评估请使用 `looma_cross_border_evaluate`；\n\
         合规扫描请使用 `looma_compliance_scan`；\n\
         共识度评分请使用 `looma_consensus_score`。"
    )
}

fn format_layer_fields(registry: &CanonicalRegistry, layer: Layer) -> String {
    registry
        .fields_by_layer(layer)
        .map(|f| {
            format!(
                "  [{:<6}] {:20} — {}",
                f.privacy_tier.as_str(),
                f.canonical_name,
                f.description
            )
        })
        .collect::<Vec<_>>()
        .join("\n")
}

fn format_all_layer_fields(registry: &CanonicalRegistry) -> String {
    let layers = [Layer::L0Identity, Layer::L1Interest, Layer::L2Profile];
    let mut out = String::new();
    for layer in &layers {
        out.push_str(&format!("\n--- {} ---\n", layer.as_str()));
        out.push_str(&format_layer_fields(registry, *layer));
        out.push('\n');
    }
    out
}

/// JSON 形态，便于前端或 BFF 消费（默认全三层）
pub fn governance_json(registry: &CanonicalRegistry) -> serde_json::Value {
    governance_json_filtered(registry, "all")
}

/// 按 Layer 过滤的 JSON 形态
pub fn governance_json_filtered(
    registry: &CanonicalRegistry,
    layer_filter: &str,
) -> serde_json::Value {
    let iter: Box<dyn Iterator<Item = &crate::registry::CanonicalFieldMeta>> = match layer_filter {
        "L0_identity" => Box::new(registry.fields_by_layer(Layer::L0Identity)),
        "L1_interest" => Box::new(registry.fields_by_layer(Layer::L1Interest)),
        "L2_profile" => Box::new(registry.fields_by_layer(Layer::L2Profile)),
        _ => Box::new(registry.all_fields()),
    };

    let fields: Vec<_> = iter
        .map(|f| {
            json!({
                "canonical": f.canonical_name,
                "privacy_tier": f.privacy_tier.as_str(),
                "layer": f.layer.as_str(),
                "description": f.description,
                "aliases": f.source_aliases,
            })
        })
        .collect();

    let layer_counts: serde_json::Map<_, _> = registry
        .layer_counts()
        .iter()
        .map(|(k, v)| (k.as_str().to_string(), json!(v)))
        .collect();

    json!({
        "total_fields": registry.total_fields(),
        "layer_counts": layer_counts,
        "privacy_tiers": registry.privacy_tier_help(),
        "fields_summary": fields,
    })
}
