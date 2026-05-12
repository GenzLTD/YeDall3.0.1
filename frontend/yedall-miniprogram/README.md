# YeDall 微信小程序

YeDall 3.0 IoT 管理平台微信小程序客户端。

## 开发前置

1. 安装 [微信开发者工具](https://developers.weixin.qq.com/miniprogram/dev/devtools/download.html)
2. 打开 `frontend/yedall-miniprogram`，AppID 可使用测试号
3. **本地后端**：详情 → 本地设置 → 勾选「不校验合法域名」
4. 真机预览：将 `utils/config.js` 中 `ENV_MODE` 切换为 `staging` 并修改 IP

## API 地址

envMode 驱动，三端一致：`3001` Auth、`3002` Device、`3003` AI Brain。

## 目录结构

```
yedall-miniprogram/
├── app.js              # 入口：restoreSession() + 全局状态
├── app.json            # 页面注册 + tabBar
├── utils/
│   ├── config.js       # 环境配置（dev/staging/prod）对齐 Flutter AppConfig
│   ├── storage.js      # Token 持久化 对齐 Flutter SecureStorage
│   ├── auth.js         # Token 生命周期 对齐 Flutter AuthManager
│   └── api.js          # 统一 HTTP 客户端（Bearer + 401 retry）对齐 Flutter ApiClient
├── pages/
│   ├── index/          # 启动恢复页
│   ├── login/          # quick 登录页
│   ├── devices/        # 设备列表（Phase 2）
│   ├── ai/             # AI 对话（Phase 3）
│   └── profile/        # 我的（含登出）
└── images/             # tabBar 图标（待添加）
```

## 流程

```
启动 → pages/index → restoreSession()
  ├── Token 有效 → tabBar[devices]
  └── Token 无效 → pages/login → quickLogin() → tabBar[devices]
                                               └── 退出 → pages/login
```

## tabBar 图标

`images/` 目录下需要放置以下图标文件（40x40px）：
- `tab_device.png` / `tab_device_active.png`
- `tab_ai.png` / `tab_ai_active.png`
- `tab_profile.png` / `tab_profile_active.png`

## 相关文档

- [frontend/README.md](../README.md)
- [三端共享约定](../SHARED_CONVENTIONS.md)
- [API 文档](../../docs/API.md)
