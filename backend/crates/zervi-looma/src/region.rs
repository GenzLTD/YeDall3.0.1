//! 数据驻留 / 司法辖区（与 Wukong 合规叙事 CN / EU / SG 对齐）

use serde::{Deserialize, Serialize};

#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub enum DataRegion {
    Cn,
    Eu,
    Sg,
    Other,
}

impl DataRegion {
    pub fn as_str(self) -> &'static str {
        match self {
            DataRegion::Cn => "CN",
            DataRegion::Eu => "EU",
            DataRegion::Sg => "SG",
            DataRegion::Other => "OTHER",
        }
    }

    pub fn parse(s: &str) -> Option<Self> {
        match s.trim().to_uppercase().as_str() {
            "CN" | "CN-CN" => Some(DataRegion::Cn),
            "EU" | "EU-EU" | "GDPR" => Some(DataRegion::Eu),
            "SG" | "SG-SG" => Some(DataRegion::Sg),
            "OTHER" | "*" => Some(DataRegion::Other),
            _ => None,
        }
    }
}
