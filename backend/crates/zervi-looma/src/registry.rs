//! 共识 canonical 字段注册表（嵌入 Wukong Layer0 JSON 制品）

use crate::error::{LoomaError, Result};
use crate::tiers::PrivacyTier;
use serde::Deserialize;
use serde_json::Value;
use std::collections::HashMap;
use std::sync::LazyLock;

static LAYER0_JSON: &str = include_str!("../assets/layer0_identity.json");

#[derive(Debug, Clone)]
pub struct CanonicalFieldMeta {
    pub json_key: String,
    pub canonical_name: String,
    pub description: String,
    pub privacy_tier: PrivacyTier,
    pub source_aliases: Vec<String>,
    pub notes: Option<String>,
}

#[derive(Debug, Clone)]
pub struct CanonicalRegistry {
    by_canonical: HashMap<String, CanonicalFieldMeta>,
    alias_to_canonical: HashMap<String, String>,
    privacy_tier_descriptions: HashMap<String, String>,
}

#[derive(Deserialize)]
struct Layer0Root {
    properties: HashMap<String, Value>,
    #[serde(default)]
    privacy_tiers: HashMap<String, String>,
}

#[derive(Deserialize)]
struct FieldProp {
    canonical_name: String,
    description: String,
    #[serde(default)]
    privacy_level: Option<String>,
    #[serde(default)]
    private: Option<bool>,
    #[serde(default)]
    source_aliases: Vec<String>,
    #[serde(default)]
    notes: Option<String>,
}

impl CanonicalRegistry {
    pub fn global() -> &'static Self {
        static REGISTRY: LazyLock<CanonicalRegistry> = LazyLock::new(|| {
            CanonicalRegistry::parse(LAYER0_JSON).expect("embedded layer0_identity.json")
        });
        &REGISTRY
    }

    /// 从外部 JSON 制品加载（管线工具生成的 Layer0 快照也可传入）
    pub fn parse(json: &str) -> Result<Self> {
        let root: Layer0Root = serde_json::from_str(json)?;
        let mut by_canonical = HashMap::new();
        let mut alias_to_canonical = HashMap::new();

        for (json_key, raw) in root.properties {
            let prop: FieldProp = serde_json::from_value(raw)
                .map_err(|e| LoomaError::Schema(format!("field {json_key}: {e}")))?;
            let tier = prop
                .privacy_level
                .as_deref()
                .and_then(PrivacyTier::from_wukong_label)
                .unwrap_or_else(|| PrivacyTier::from_private_flag(prop.private.unwrap_or(false)));

            let meta = CanonicalFieldMeta {
                json_key: json_key.clone(),
                canonical_name: prop.canonical_name.clone(),
                description: prop.description,
                privacy_tier: tier,
                source_aliases: prop.source_aliases.clone(),
                notes: prop.notes,
            };

            by_canonical.insert(meta.canonical_name.clone(), meta.clone());
            alias_to_canonical.insert(json_key, meta.canonical_name.clone());
            for a in &prop.source_aliases {
                alias_to_canonical.insert(a.clone(), meta.canonical_name.clone());
            }
        }

        Ok(CanonicalRegistry {
            by_canonical,
            alias_to_canonical,
            privacy_tier_descriptions: root.privacy_tiers,
        })
    }

    pub fn resolve(&self, name: &str) -> Option<&CanonicalFieldMeta> {
        self.by_canonical.get(name).or_else(|| {
            self.alias_to_canonical
                .get(name)
                .and_then(|c| self.by_canonical.get(c))
        })
    }

    pub fn privacy_tier_help(&self) -> &HashMap<String, String> {
        &self.privacy_tier_descriptions
    }

    pub fn all_fields(&self) -> impl Iterator<Item = &CanonicalFieldMeta> {
        self.by_canonical.values()
    }
}
