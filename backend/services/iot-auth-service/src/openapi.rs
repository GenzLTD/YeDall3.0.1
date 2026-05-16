//! OpenAPI 文档定义（iot-auth-service）
//!
//! 访问方式：
//! - Swagger UI：http://localhost:3001/api-docs
//! - OpenAPI JSON：http://localhost:3001/api-docs/openapi.json

use axum::{response::Html, routing::get, Json, Router};
use serde_json::{json, Value};

/// 返回包含 Swagger UI 和 OpenAPI JSON 端点的 Router（无状态，需在 with_state 后合并）
pub fn openapi_routes() -> Router {
    Router::new()
        .route("/api-docs", get(swagger_ui_page))
        .route("/api-docs/openapi.json", get(openapi_json))
}

async fn swagger_ui_page() -> Html<String> {
    Html(format!(
        r#"<!DOCTYPE html>
<html lang="zh-CN">
<head>
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1" />
    <title>YeDall 3.0 — IoT Auth Service API</title>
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

async fn openapi_json() -> Json<Value> {
    Json(build_openapi_spec())
}

fn build_openapi_spec() -> Value {
    json!({
        "openapi": "3.0.3",
        "info": {
            "title": "YeDall 3.0 — IoT Auth Service",
            "version": "3.0.0",
            "description": "用户认证、组织管理、设备注册、消息通知 API\n\n\
                所有接口统一前缀：/api",
            "contact": {
                "name": "ADIRP Team",
                "url": "https://github.com/yedall3"
            }
        },
        "servers": [
            { "url": "http://localhost:3001", "description": "本地开发环境" }
        ],
        "tags": [
            { "name": "Health", "description": "服务健康检查" },
            { "name": "Auth", "description": "认证：登录、注册、短信验证码、Token 刷新" },
            { "name": "User", "description": "用户信息管理（需登录）" },
            { "name": "Org", "description": "组织管理（需登录）" },
            { "name": "Device", "description": "设备注册与管理（需登录）" },
            { "name": "Message", "description": "消息通知（需登录）" }
        ],
        "components": {
            "securitySchemes": {
                "BearerAuth": {
                    "type": "http",
                    "scheme": "bearer",
                    "bearerFormat": "JWT",
                    "description": "登录后获取的 JWT Token。Header: Authorization: Bearer <token>"
                }
            },
            "schemas": {
                "LoginRequest": {
                    "type": "object",
                    "required": ["login_type"],
                    "properties": {
                        "login_type": { "type": "string", "enum": ["phone", "wechat", "quick"], "description": "登录方式" },
                        "phone": { "type": "string", "description": "手机号（phone 方式必填）" },
                        "sms_code": { "type": "string", "description": "短信验证码（phone 方式必填）" },
                        "wechat_code": { "type": "string", "description": "微信临时 code（wechat 方式必填）" }
                    }
                },
                "LoginResponse": {
                    "type": "object",
                    "properties": {
                        "token": { "type": "string", "description": "Access Token（2 小时有效）" },
                        "refresh_token": { "type": "string", "description": "Refresh Token（7 天有效）" },
                        "expires_in": { "type": "integer", "description": "Token 过期秒数" },
                        "user_info": { "type": "object", "description": "用户基本信息" }
                    }
                },
                "SmsRequest": {
                    "type": "object",
                    "required": ["phone"],
                    "properties": {
                        "phone": { "type": "string", "example": "13800138000" }
                    }
                },
                "RegisterRequest": {
                    "type": "object",
                    "required": ["phone", "sms_code"],
                    "properties": {
                        "phone": { "type": "string", "example": "13800138000" },
                        "sms_code": { "type": "string", "example": "123456" },
                        "name": { "type": "string", "description": "用户昵称" }
                    }
                },
                "TokenRefreshRequest": {
                    "type": "object",
                    "required": ["refresh_token"],
                    "properties": {
                        "refresh_token": { "type": "string" }
                    }
                },
                "UserInfoResponse": {
                    "type": "object",
                    "properties": {
                        "id": { "type": "string" },
                        "name": { "type": "string" },
                        "phone": { "type": "string" },
                        "avatar": { "type": "string" },
                        "created_at": { "type": "string", "format": "date-time" }
                    }
                },
                "OrgResponse": {
                    "type": "object",
                    "properties": {
                        "id": { "type": "string" },
                        "name": { "type": "string" },
                        "role": { "type": "string", "description": "当前用户在该组织中的角色" },
                        "created_at": { "type": "string", "format": "date-time" }
                    }
                }
            }
        },
        "security": [],
        "paths": {
            "/health": {
                "get": {
                    "tags": ["Health"],
                    "summary": "服务健康检查",
                    "responses": {
                        "200": {
                            "description": "服务正常",
                            "content": {
                                "text/plain": { "schema": { "type": "string", "example": "OK" } }
                            }
                        }
                    }
                }
            },
            "/api/auth/sms": {
                "post": {
                    "tags": ["Auth"],
                    "summary": "发送短信验证码",
                    "requestBody": {
                        "required": true,
                        "content": {
                            "application/json": {
                                "schema": { "$ref": "#/components/schemas/SmsRequest" }
                            }
                        }
                    },
                    "responses": {
                        "200": { "description": "发送成功" },
                        "429": { "description": "发送频率限制（60s）" }
                    }
                }
            },
            "/api/auth/register": {
                "post": {
                    "tags": ["Auth"],
                    "summary": "用户注册",
                    "requestBody": {
                        "required": true,
                        "content": {
                            "application/json": {
                                "schema": { "$ref": "#/components/schemas/RegisterRequest" }
                            }
                        }
                    },
                    "responses": {
                        "200": { "description": "注册成功，返回 Token", "content": { "application/json": { "schema": { "$ref": "#/components/schemas/LoginResponse" } } } },
                        "400": { "description": "手机号已注册或验证码错误" }
                    }
                }
            },
            "/api/auth/login": {
                "post": {
                    "tags": ["Auth"],
                    "summary": "用户登录",
                    "description": "支持三种方式：phone（短信验证码登录）、wechat（微信小程序 code 登录）、quick（快速登录/免密）",
                    "requestBody": {
                        "required": true,
                        "content": {
                            "application/json": {
                                "schema": { "$ref": "#/components/schemas/LoginRequest" },
                                "examples": {
                                    "phone": {
                                        "summary": "短信验证码登录",
                                        "value": { "login_type": "phone", "phone": "13800138000", "sms_code": "123456" }
                                    }
                                }
                            }
                        }
                    },
                    "responses": {
                        "200": { "description": "登录成功", "content": { "application/json": { "schema": { "$ref": "#/components/schemas/LoginResponse" } } } },
                        "401": { "description": "登录失败" }
                    }
                }
            },
            "/api/auth/logout": {
                "post": {
                    "tags": ["Auth"],
                    "summary": "退出登录",
                    "security": [{ "BearerAuth": [] }],
                    "responses": {
                        "200": { "description": "退出成功" }
                    }
                }
            },
            "/api/auth/refresh": {
                "post": {
                    "tags": ["Auth"],
                    "summary": "刷新 Token",
                    "description": "使用 Refresh Token 获取新的 Access Token",
                    "requestBody": {
                        "required": true,
                        "content": {
                            "application/json": {
                                "schema": { "$ref": "#/components/schemas/TokenRefreshRequest" }
                            }
                        }
                    },
                    "responses": {
                        "200": { "description": "刷新成功", "content": { "application/json": { "schema": { "$ref": "#/components/schemas/LoginResponse" } } } },
                        "401": { "description": "Refresh Token 无效或过期" }
                    }
                }
            },
            "/api/user/info": {
                "get": {
                    "tags": ["User"],
                    "summary": "获取当前用户信息",
                    "security": [{ "BearerAuth": [] }],
                    "responses": {
                        "200": { "description": "用户信息", "content": { "application/json": { "schema": { "$ref": "#/components/schemas/UserInfoResponse" } } } }
                    }
                }
            },
            "/api/user/update": {
                "put": {
                    "tags": ["User"],
                    "summary": "更新用户信息",
                    "security": [{ "BearerAuth": [] }],
                    "requestBody": {
                        "required": true,
                        "content": {
                            "application/json": {
                                "schema": {
                                    "type": "object",
                                    "properties": {
                                        "name": { "type": "string", "description": "新昵称" }
                                    }
                                }
                            }
                        }
                    },
                    "responses": {
                        "200": { "description": "更新成功" }
                    }
                }
            },
            "/api/orgs": {
                "get": {
                    "tags": ["Org"],
                    "summary": "获取我的组织列表",
                    "security": [{ "BearerAuth": [] }],
                    "responses": {
                        "200": { "description": "组织列表", "content": { "application/json": { "schema": { "type": "array", "items": { "$ref": "#/components/schemas/OrgResponse" } } } } }
                    }
                },
                "post": {
                    "tags": ["Org"],
                    "summary": "创建组织",
                    "security": [{ "BearerAuth": [] }],
                    "requestBody": {
                        "required": true,
                        "content": {
                            "application/json": {
                                "schema": {
                                    "type": "object",
                                    "required": ["name"],
                                    "properties": {
                                        "name": { "type": "string", "example": "我的智能家居" },
                                        "description": { "type": "string" }
                                    }
                                }
                            }
                        }
                    },
                    "responses": {
                        "200": { "description": "创建成功" }
                    }
                }
            },
            "/api/devices": {
                "get": {
                    "tags": ["Device"],
                    "summary": "获取设备列表",
                    "security": [{ "BearerAuth": [] }],
                    "responses": {
                        "200": { "description": "设备列表" }
                    }
                },
                "post": {
                    "tags": ["Device"],
                    "summary": "添加设备",
                    "security": [{ "BearerAuth": [] }],
                    "requestBody": {
                        "required": true,
                        "content": {
                            "application/json": {
                                "schema": {
                                    "type": "object",
                                    "required": ["name", "device_type"],
                                    "properties": {
                                        "name": { "type": "string", "example": "客厅温湿度传感器" },
                                        "device_type": { "type": "string", "example": "sensor" },
                                        "connection_type": { "type": "string", "enum": ["wifi", "ble", "starflash", "hybrid"], "example": "wifi" },
                                        "org_id": { "type": "string" }
                                    }
                                }
                            }
                        }
                    },
                    "responses": {
                        "200": { "description": "添加成功" }
                    }
                }
            },
            "/api/devices/provision": {
                "post": {
                    "tags": ["Device"],
                    "summary": "设备配网",
                    "description": "触发设备 BluFi/WiFi 配网流程",
                    "security": [{ "BearerAuth": [] }],
                    "responses": {
                        "200": { "description": "配网指令已发送" }
                    }
                }
            },
            "/api/devices/{deviceId}/control": {
                "post": {
                    "tags": ["Device"],
                    "summary": "控制设备",
                    "description": "对指定设备下发控制命令（透传至 iot-device-service）",
                    "security": [{ "BearerAuth": [] }],
                    "parameters": [
                        { "name": "deviceId", "in": "path", "required": true, "schema": { "type": "string" } }
                    ],
                    "responses": {
                        "200": { "description": "命令已下发" }
                    }
                }
            },
            "/api/messages": {
                "get": {
                    "tags": ["Message"],
                    "summary": "获取消息列表",
                    "security": [{ "BearerAuth": [] }],
                    "responses": {
                        "200": { "description": "消息列表" }
                    }
                }
            },
            "/api/messages/unread-count": {
                "get": {
                    "tags": ["Message"],
                    "summary": "获取未读消息数",
                    "security": [{ "BearerAuth": [] }],
                    "responses": {
                        "200": { "description": "未读数量" }
                    }
                }
            }
        }
    })
}
