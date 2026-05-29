//! 共识 canonical 字段注册表（嵌入 Wukong Layer0/1/2 JSON 制品 + 动态加载支持）

use crate::error::{LoomaError, Result};
use crate::tiers::PrivacyTier;
use serde::Deserialize;
use serde_json::Value;
use std::collections::HashMap;
use std::path::Path;
use std::sync::LazyLock;

static LAYER0_JSON: &str = include_str!("../assets/layer0_identity.json");
static LAYER1_JSON: &str = include_str!("../assets/layer1_interest.json");
static LAYER2_JSON: &str = include_str!("../assets/layer2_profile.json");

/// 注册表层标记
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum Layer {
    L0Identity,
    L1Interest,
    L2Profile,
}

impl Layer {
    pub fn as_str(self) -> &'static str {
        match self {
            Layer::L0Identity => "L0_identity",
            Layer::L1Interest => "L1_interest",
            Layer::L2Profile => "L2_profile",
        }
    }
}

#[derive(Debug, Clone)]
pub struct CanonicalFieldMeta {
    pub json_key: String,
    pub canonical_name: String,
    pub description: String,
    pub privacy_tier: PrivacyTier,
    pub source_aliases: Vec<String>,
    pub notes: Option<String>,
    pub layer: Layer,
}

#[derive(Debug, Clone)]
pub struct CanonicalRegistry {
    by_canonical: HashMap<String, CanonicalFieldMeta>,
    alias_to_canonical: HashMap<String, String>,
    privacy_tier_descriptions: HashMap<String, String>,
    layer_counts: HashMap<Layer, usize>,
}

#[derive(Deserialize)]
struct LayerRoot {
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
    /// 获取全局单例注册表（嵌入 Layer0 + Layer1 + Layer2）
    pub fn global() -> &'static Self {
        static REGISTRY: LazyLock<CanonicalRegistry> = LazyLock::new(|| {
            let mut reg = CanonicalRegistry::empty();
            reg.merge_json(LAYER0_JSON, Layer::L0Identity)
                .expect("embedded layer0_identity.json");
            reg.merge_json(LAYER1_JSON, Layer::L1Interest)
                .expect("embedded layer1_interest.json");
            reg.merge_json(LAYER2_JSON, Layer::L2Profile)
                .expect("embedded layer2_profile.json");
            reg
        });
        &REGISTRY
    }

    /// 创建空注册表
    pub fn empty() -> Self {
        CanonicalRegistry {
            by_canonical: HashMap::new(),
            alias_to_canonical: HashMap::new(),
            privacy_tier_descriptions: HashMap::new(),
            layer_counts: HashMap::new(),
        }
    }

    /// 从单个 Layer JSON 制品加载（兼容旧 API）
    pub fn parse(json: &str) -> Result<Self> {
        let mut reg = Self::empty();
        reg.merge_json(json, Layer::L0Identity)?;
        Ok(reg)
    }

    /// 从文件路径加载 Layer JSON 制品（运行时动态加载）
    pub fn from_file(path: impl AsRef<Path>, _layer: Layer) -> Result<Self> {
        let path_ref = path.as_ref();
        let json = std::fs::read_to_string(path_ref).map_err(|e| {
            LoomaError::Schema(format!("Failed to read {}: {e}", path_ref.display()))
        })?;
        Self::parse(&json)
    }

    /// 从环境变量 `LOOMA_LAYER_PATH` 指定的路径加载（运行时动态加载）
    /// 环境变量格式：`LOOMA_LAYER_PATH=/path/to/layer0.json,/path/to/layer1.json,/path/to/layer2.json`
    pub fn from_env() -> Result<Self> {
        let path_str = std::env::var("LOOMA_LAYER_PATH").unwrap_or_default();
        if path_str.is_empty() {
            return Err(LoomaError::Schema(
                "LOOMA_LAYER_PATH environment variable not set".into(),
            ));
        }

        let mut reg = Self::empty();
        let layers = [
            (Layer::L0Identity, 0usize),
            (Layer::L1Interest, 1usize),
            (Layer::L2Profile, 2usize),
        ];

        for (idx, path) in path_str.split(',').enumerate() {
            let path = path.trim();
            if path.is_empty() {
                continue;
            }
            if let Some((layer, _)) = layers.get(idx) {
                reg.merge_file(path, *layer)?;
            }
        }

        if reg.by_canonical.is_empty() {
            return Err(LoomaError::Schema(
                "No valid layer files loaded from LOOMA_LAYER_PATH".into(),
            ));
        }
        Ok(reg)
    }

    /// 合并 Layer JSON 到注册表
    pub fn merge_json(&mut self, json: &str, layer: Layer) -> Result<()> {
        let root: LayerRoot = serde_json::from_str(json)?;
        self.merge_privacy_tiers(&root.privacy_tiers);
        let mut count = 0usize;

        for (json_key, raw) in &root.properties {
            let prop: FieldProp = serde_json::from_value(raw.clone())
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
                layer,
            };

            // 若 canonical_name 已存在（跨 layer 重复），不覆盖
            let canonical = meta.canonical_name.clone();
            if !self.by_canonical.contains_key(&canonical) {
                self.by_canonical.insert(canonical.clone(), meta.clone());
            }

            self.alias_to_canonical
                .insert(json_key.clone(), canonical.clone());
            for a in &prop.source_aliases {
                self.alias_to_canonical
                    .entry(a.clone())
                    .or_insert_with(|| canonical.clone());
            }
            count += 1;
        }

        *self.layer_counts.entry(layer).or_default() += count;
        Ok(())
    }

    /// 从文件合并 Layer JSON
    pub fn merge_file(&mut self, path: impl AsRef<Path>, layer: Layer) -> Result<()> {
        let path_ref = path.as_ref();
        let json = std::fs::read_to_string(path_ref).map_err(|e| {
            LoomaError::Schema(format!("Failed to read {}: {e}", path_ref.display()))
        })?;
        self.merge_json(&json, layer)
    }

    fn merge_privacy_tiers(&mut self, tiers: &HashMap<String, String>) {
        for (k, v) in tiers {
            self.privacy_tier_descriptions
                .entry(k.clone())
                .or_insert_with(|| v.clone());
        }
    }

    // ── 查询 API ──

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

    /// 按 Layer 过滤字段
    pub fn fields_by_layer(&self, layer: Layer) -> impl Iterator<Item = &CanonicalFieldMeta> {
        self.by_canonical
            .values()
            .filter(move |f| f.layer == layer)
    }

    /// 获取各 Layer 的字段数量统计
    pub fn layer_counts(&self) -> &HashMap<Layer, usize> {
        &self.layer_counts
    }

    /// 注册表总字段数
    pub fn total_fields(&self) -> usize {
        self.by_canonical.len()
    }
}
