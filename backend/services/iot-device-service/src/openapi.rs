//! OpenAPI 文档定义（iot-device-service）
//!
//! 访问方式：
//! - Swagger UI：http://localhost:3002/api-docs
//! - OpenAPI JSON（可导入 Postman）：http://localhost:3002/api-docs/openapi.json
//!
//! 采用手写 openapi.json + CDN Swagger UI 方案，避免 utoipa 5.x 宏生成的不确定性。

use axum::{response::Html, routing::get, Json, Router};
use serde_json::{json, Value};

/// 返回包含 Swagger UI 和 OpenAPI JSON 端点的 Router
pub fn openapi_routes() -> Router {
    Router::new()
        .route("/api-docs", get(swagger_ui_page))
        .route("/api-docs/openapi.json", get(openapi_json))
}

/// Swagger UI 页面（从 CDN 加载，指向本服务的 /api-docs/openapi.json）
async fn swagger_ui_page() -> Html<String> {
    Html(format!(
        r#"<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1" />
    <title>YeDall 3.0 — IoT Device Service API</title>
    <link rel="stylesheet" href="https://unpkg.com/swagger-ui-dist@5/swagger-ui.css" />
</head>
<body>
    <div id="swagger-ui"></div>
    <script src="https://unpkg.com/swagger-ui-dist@5/swagger-ui-bundle.js" crossorigin></script>
    <script src="https://unpkg.com/swagger-ui-dist@5/swagger-ui-standalone-preset.js" crossorigin></script>
    <script>
        window.onload = function() {{
            SwaggerUIBundle({{
                url: "/api-docs/openapi.json",
                dom_id: '#swagger-ui',
                deepLinking: true,
                presets: [SwaggerUIBundle.presets.apis, SwaggerUIStandalonePreset],
                layout: "StandaloneLayout"
            }});
        }};
    </script>
</body>
</html>"#
    ))
}

/// 返回 OpenAPI JSON 文档
async fn openapi_json() -> Json<Value> {
    Json(build_openapi_spec())
}

/// 构建 OpenAPI 3.0 规范 JSON
fn build_openapi_spec() -> Value {
    json!({
        "openapi": "3.0.3",
        "info": {
            "title": "YeDall 3.0 — IoT Device Service",
            "version": "3.0.0",
            "description": "设备管理、设备控制、设备影子、BluFi 配网解码 API\n\n\
                嵌入式开发联调指南：[embed-dev-kit/README.md](../../embed-dev-kit/README.md)\n\n\
                所有接口统一前缀：/api/devices",
            "contact": {
                "name": "ADIRP Team",
                "url": "https://github.com/yedall3"
            }
        },
        "servers": [
            { "url": "http://localhost:3002", "description": "本地开发环境" }
        ],
        "tags": [
            { "name": "Health", "description": "服务健康检查" },
            { "name": "Device", "description": "设备 CRUD 管理" },
            { "name": "Control", "description": "设备远程控制（WiFi / BLE / 星闪）" },
            { "name": "Shadow", "description": "设备影子（期望状态 & 上报状态）" },
            { "name": "Provision", "description": "BluFi 配网解码" }
        ],
        "components": {
            "schemas": {
                "HealthResponse": {
                    "type": "object",
                    "properties": {
                        "status": { "type": "string", "example": "ok" },
                        "service": { "type": "string", "example": "iot-device-service" },
                        "version": { "type": "string", "example": "3.0.0" }
                    }
                },
                "DeviceListItem": {
                    "type": "object",
                    "properties": {
                        "id": { "type": "string", "example": "device-001" },
                        "name": { "type": "string", "example": "客厅温湿度传感器" },
                        "device_type": { "type": "string", "example": "sensor" },
                        "status": { "type": "string", "example": "online" },
                        "connection_type": { "type": "string", "example": "wifi" }
                    }
                },
                "DeviceDetail": {
                    "type": "object",
                    "properties": {
                        "device_id": { "type": "string" },
                        "shadow": { "$ref": "#/components/schemas/DeviceShadow" }
                    }
                },
                "DeviceShadow": {
                    "type": "object",
                    "properties": {
                        "device_id": { "type": "string" },
                        "desired": { "type": "object", "description": "期望状态", "example": { "on": true, "brightness": 80 } },
                        "reported": { "type": "object", "description": "上报状态", "example": { "temp": 26.5, "humidity": 60 } },
                        "delta": { "type": "object", "nullable": true },
                        "version": { "type": "integer" },
                        "updated_at": { "type": "string", "format": "date-time" }
                    }
                },
                "ControlRequest": {
                    "type": "object",
                    "required": ["action", "params"],
                    "properties": {
                        "action": { "type": "string", "description": "控制动作", "example": "set_led" },
                        "params": { "type": "object", "description": "控制参数" },
                        "connection_type": {
                            "type": "string",
                            "enum": ["wifi", "ble", "starflash", "hybrid"],
                            "default": "wifi",
                            "description": "连接方式，默认 wifi"
                        }
                    }
                },
                "ControlResponse": {
                    "type": "object",
                    "properties": {
                        "success": { "type": "boolean" },
                        "device_id": { "type": "string" },
                        "action": { "type": "string" },
                        "message": { "type": "string" }
                    }
                },
                "ProvisionDecodeRequest": {
                    "type": "object",
                    "required": ["blufi_frame"],
                    "properties": {
                        "blufi_frame": { "type": "string", "description": "Base64 编码的 BluFi 帧", "example": "AQIDBAUG..." }
                    }
                },
                "ProvisionDecodeResponse": {
                    "type": "object",
                    "properties": {
                        "success": { "type": "boolean" },
                        "ssid": { "type": "string", "nullable": true },
                        "password": { "type": "string", "nullable": true },
                        "error": { "type": "string", "nullable": true }
                    }
                },
                "ShadowUpdateRequest": {
                    "type": "object",
                    "properties": {
                        "desired": { "type": "object", "description": "期望状态" },
                        "reported": { "type": "object", "description": "上报状态" }
                    }
                }
            }
        },
        "paths": {
            "/health": {
                "get": {
                    "tags": ["Health"],
                    "summary": "服务健康检查",
                    "responses": {
                        "200": {
                            "description": "服务正常",
                            "content": {
                                "application/json": {
                                    "schema": { "$ref": "#/components/schemas/HealthResponse" }
                                }
                            }
                        }
                    }
                }
            },
            "/api/devices": {
                "get": {
                    "tags": ["Device"],
                    "summary": "获取设备列表",
                    "responses": {
                        "200": {
                            "description": "设备列表",
                            "content": {
                                "application/json": {
                                    "schema": {
                                        "type": "array",
                                        "items": { "$ref": "#/components/schemas/DeviceListItem" }
                                    }
                                }
                            }
                        }
                    }
                }
            },
            "/api/devices/{device_id}": {
                "get": {
                    "tags": ["Device"],
                    "summary": "获取设备详情",
                    "parameters": [
                        { "name": "device_id", "in": "path", "required": true, "schema": { "type": "string" } }
                    ],
                    "responses": {
                        "200": {
                            "description": "设备详情",
                            "content": {
                                "application/json": {
                                    "schema": { "$ref": "#/components/schemas/DeviceDetail" }
                                }
                            }
                        },
                        "404": { "description": "设备不存在" }
                    }
                }
            },
            "/api/devices/{device_id}/control": {
                "post": {
                    "tags": ["Control"],
                    "summary": "控制设备",
                    "description": "对指定设备下发控制命令\n\n支持连接方式：WiFi（直连 MQTT）、BLE（经网关中转）、星闪（StarFlash）、Hybrid（双模）",
                    "parameters": [
                        { "name": "device_id", "in": "path", "required": true, "schema": { "type": "string" } }
                    ],
                    "requestBody": {
                        "required": true,
                        "content": {
                            "application/json": {
                                "schema": { "$ref": "#/components/schemas/ControlRequest" },
                                "examples": {
                                    "wifi_led": {
                                        "summary": "WiFi 设备 — 开关 LED",
                                        "value": { "action": "set_led", "params": { "on": true }, "connection_type": "wifi" }
                                    },
                                    "ble_sensor": {
                                        "summary": "BLE 设备 — 读取传感器",
                                        "value": { "action": "read_sensor", "params": { "type": "temperature" }, "connection_type": "ble" }
                                    },
                                    "starflash": {
                                        "summary": "星闪设备 — 开关",
                                        "value": { "action": "toggle", "params": { "on": true }, "connection_type": "starflash" }
                                    }
                                }
                            }
                        }
                    },
                    "responses": {
                        "200": {
                            "description": "命令已下发",
                            "content": {
                                "application/json": {
                                    "schema": { "$ref": "#/components/schemas/ControlResponse" }
                                }
                            }
                        },
                        "503": { "description": "设备不可达" }
                    }
                }
            },
            "/api/devices/{device_id}/provision/decode": {
                "post": {
                    "tags": ["Provision"],
                    "summary": "BluFi 配网帧解码",
                    "description": "接收 Base64 编码的 BluFi 帧，解密后提取 Wi-Fi SSID 和密码",
                    "parameters": [
                        { "name": "device_id", "in": "path", "required": true, "schema": { "type": "string" } }
                    ],
                    "requestBody": {
                        "required": true,
                        "content": {
                            "application/json": {
                                "schema": { "$ref": "#/components/schemas/ProvisionDecodeRequest" }
                            }
                        }
                    },
                    "responses": {
                        "200": {
                            "description": "解码结果",
                            "content": {
                                "application/json": {
                                    "schema": { "$ref": "#/components/schemas/ProvisionDecodeResponse" }
                                }
                            }
                        }
                    }
                }
            },
            "/api/devices/{device_id}/shadow": {
                "get": {
                    "tags": ["Shadow"],
                    "summary": "获取设备影子",
                    "parameters": [
                        { "name": "device_id", "in": "path", "required": true, "schema": { "type": "string" } }
                    ],
                    "responses": {
                        "200": {
                            "description": "设备影子",
                            "content": {
                                "application/json": {
                                    "schema": { "$ref": "#/components/schemas/DeviceShadow" }
                                }
                            }
                        }
                    }
                }
            },
            "/api/devices/{device_id}/shadow/desired": {
                "put": {
                    "tags": ["Shadow"],
                    "summary": "更新期望状态 (desired)",
                    "parameters": [
                        { "name": "device_id", "in": "path", "required": true, "schema": { "type": "string" } }
                    ],
                    "requestBody": {
                        "required": true,
                        "content": {
                            "application/json": {
                                "schema": { "$ref": "#/components/schemas/ShadowUpdateRequest" }
                            }
                        }
                    },
                    "responses": {
                        "200": {
                            "description": "更新后的完整设备影子",
                            "content": {
                                "application/json": {
                                    "schema": { "$ref": "#/components/schemas/DeviceShadow" }
                                }
                            }
                        }
                    }
                }
            },
            "/api/devices/{device_id}/shadow/reported": {
                "put": {
                    "tags": ["Shadow"],
                    "summary": "更新上报状态 (reported)",
                    "parameters": [
                        { "name": "device_id", "in": "path", "required": true, "schema": { "type": "string" } }
                    ],
                    "requestBody": {
                        "required": true,
                        "content": {
                            "application/json": {
                                "schema": { "$ref": "#/components/schemas/ShadowUpdateRequest" }
                            }
                        }
                    },
                    "responses": {
                        "200": {
                            "description": "更新后的完整设备影子",
                            "content": {
                                "application/json": {
                                    "schema": { "$ref": "#/components/schemas/DeviceShadow" }
                                }
                            }
                        }
                    }
                }
            }
        }
    })
}
