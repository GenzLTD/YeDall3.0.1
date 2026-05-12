# YeDall Flutter

YeDall 3.0 IoT 管理平台 Flutter 跨平台客户端（Android / iOS）。

## 快速开始

```bash
cd frontend/yedall-flutter
flutter pub get
flutter run
```

## 环境切换

| 环境 | YE_DALL_ENV | 后端地址 |
|------|-------------|---------|
| dev（默认） | `dev` | `http://127.0.0.1:3001/3002/3003` |
| staging | `staging` | 局域网 IP |
| prod | `prod` | HTTPS 生产域名 |

```bash
# 真机调试（Android）
flutter run --dart-define=YE_DALL_ENV=staging \
  --dart-define=AUTH_BASE_URL=http://192.168.1.10:3001 \
  --dart-define=DEVICE_BASE_URL=http://192.168.1.10:3002 \
  --dart-define=AI_BASE_URL=http://192.168.1.10:3003
```

## 依赖

| 包 | 版本 | 用途 |
|----|------|------|
| `http` | ^1.2.2 | HTTP 客户端 |
| `flutter_secure_storage` | ^9.2.4 | Token 安全存储 |
| `flutter_riverpod` | ^2.6.1 | 状态管理 |
| `go_router` | ^14.8.1 | 路由管理 |

## 最低 SDK

- Flutter SDK: ≥ 3.11.5
- Android: API 21+
- iOS: 12.0+

## 目录结构

```
lib/
├── app_config.dart        # 环境配置（dart-define 驱动）
├── main.dart              # App 入口 + MaterialApp.router
├── core/                  # 基础层
│   ├── api_client.dart    # 统一 HTTP（Bearer + 401 重试）
│   ├── api_response.dart  # ApiResponse<T> 通用模型
│   ├── auth_manager.dart  # Token 生命周期（刷新/登出）
│   └── secure_storage.dart# flutter_secure_storage 封装
├── models/                # 数据模型
│   └── user.dart
├── services/              # API 服务
│   └── auth_service.dart  # 认证（quick/sms 登录）
├── providers/             # Riverpod 状态
│   └── auth_provider.dart
├── router/                # 路由
│   └── app_router.dart    # GoRouter + auth guard
└── pages/
    ├── splash/            # 启动恢复
    ├── login/             # 登录页
    ├── home/              # Tab 主壳
    └── profile/           # 我的
```

## 工程化

```bash
flutter analyze          # 静态分析
flutter test             # 测试
flutter build apk        # Android 构建
```

## 相关文档

- [frontend/README.md](../README.md) — 前后端全景
- [docs/API.md](../../docs/API.md) — REST API 速查
- [embed-dev-kit/](../../embed-dev-kit/) — Postman 联调
