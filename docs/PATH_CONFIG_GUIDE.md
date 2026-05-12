# 🚀 YeDall 3.0 三端协同开发 - 快速开始指南

> **目标**：锁定开发路径到 `/path/to/YeDall3.0.1`，实现 Flutter、微信小程序、HarmonyOS 三端协同开发。

---

## ✅ 已完成的配置

### 1. VS Code 多根工作区
- **文件**：`YeDall3.0.1.code-workspace`
- **用途**：在 VS Code 中同时打开三端项目，避免路径混乱
- **使用方法**：
  ```bash
  # 方式 1：命令行打开
  code /path/to/YeDall3.0.1/YeDall3.0.1.code-workspace
  
  # 方式 2：VS Code 菜单
  File → Open Workspace from File... → 选择上述文件
  ```

### 2. Shell 环境变量和别名
- **配置文件**：`~/.zshrc`
- **新增环境变量**：
  - `YEDALL_ROOT` - 项目根目录
  - `YEDALL_FLUTTER` - Flutter 项目路径
  - `YEDALL_MINIPROGRAM` - 小程序路径
  - `YEDALL_HARMONYOS` - HarmonyOS 路径
  - `YEDALL_BACKEND` - 后端路径
  - `YEDALL_INFRA` - 基础设施路径

- **快速跳转别名**：
  ```bash
  cdyedall      # 跳转到项目根目录
  cdflutter     # 跳转到 Flutter 项目
  cdmini        # 跳转到小程序项目
  cdharmony     # 跳转到 HarmonyOS 项目
  cdbackend     # 跳转到后端项目
  cdinfra       # 跳转到基础设施目录
  ```

- **三端协同助手函数**：
  ```bash
  yedall-status   # 查看三端开发状态
  yedall-pull     # 拉取所有子项目更新
  yedall-push     # 提交所有更改
  ```

### 3. 项目级环境配置
- **文件**：`.env.example`
- **用途**：定义项目所需的所有路径和环境变量
- **使用方法**：
  ```bash
  cd /path/to/YeDall3.0.1
  cp .env.example .env
  # 编辑 .env 填写必要的配置（如 DEEPSEEK_API_KEY）
  ```

### 4. 路径验证脚本
- **文件**：`scripts/verify-paths.sh`
- **用途**：一键验证所有路径配置是否正确
- **使用方法**：
  ```bash
  cd /path/to/YeDall3.0.1
  ./scripts/verify-paths.sh
  ```

---

## 🔧 使用方法

### 场景 1：开始一天的开发
```bash
# 打开终端（自动跳转到项目根目录）
cdyedall              # 或使用别名
yedall-status         # 查看当前状态
yedall-pull           # 拉取最新代码
code .                # 打开 VS Code
```

### 场景 2：在三端之间切换开发
```bash
# 开发 Flutter
cdflutter
flutter run

# 开发小程序
cdmini
# 在微信开发者工具中打开此目录

# 开发 HarmonyOS
cdharmony
# 在 DevEco Studio 中打开此目录
```

### 场景 3：验证路径配置
```bash
cdyedall
./scripts/verify-paths.sh
```

---

## 📋 微信开发者工具配置

1. 打开 **微信开发者工具**
2. 选择 **导入项目**
3. 项目目录选择：`/path/to/YeDall3.0.1/frontend/yedall-miniprogram`
4. 在 **项目配置** 中确认：
   - ✓ 本地开发路径：`/path/to/YeDall3.0.1/frontend/yedall-miniprogram`
   - ✓ `app.json` 存在且路径正确
   - ✓ 不勾选"使用自定义处理命令"

---

## 🎯 防止路径漂移的最佳实践

### 1. 始终使用绝对路径
```javascript
// ❌ 避免
const config = require('../../config');

// ✅ 推荐
const path = require('path');
const PROJECT_ROOT = process.env.YEDALL_ROOT || '/path/to/YeDall3.0.1';
const config = require(path.join(PROJECT_ROOT, 'config'));
```

### 2. 在代码中引用环境变量
```javascript
// 小程序端
const PROJECT_ROOT = process.env.YEDALL_ROOT;

// Flutter 端（在 pubspec.yaml 或代码中）
// 使用绝对路径引用资源
```

### 3. 使用 VS Code 工作区
- 始终通过工作区文件打开项目
- 避免直接打开单个文件夹（容易路径混乱）

### 4. 定期验证路径
```bash
# 每周或切换项目前运行
./scripts/verify-paths.sh
```

---

## 🐛 故障排查

### 问题 1：终端打开后没有自动跳转到项目目录
**解决方案**：
```bash
source ~/.zshrc
```

### 问题 2：VS Code 终端路径不对
**解决方案**：
1. 打开 VS Code 设置
2. 搜索 `terminal.integrated.cwd`
3. 确认设置为 `/path/to/YeDall3.0.1`

### 问题 3：微信开发者工具路径错误
**解决方案**：
1. 关闭当前项目
2. 重新导入，选择正确的路径

### 问题 4：Shell 别名不生效
**解决方案**：
```bash
source ~/.zshrc
# 或者重启终端
```

---

## 📞 需要帮助？

如果遇到路径配置问题，运行验证脚本查看详细错误信息：
```bash
cdyedall
./scripts/verify-paths.sh
```

---

**现在运行验证脚本，确认所有配置正确！** 🎉
