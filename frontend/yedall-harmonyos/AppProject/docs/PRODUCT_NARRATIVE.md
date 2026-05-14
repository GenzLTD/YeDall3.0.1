# YeDall 产品叙事 · 竞赛版

## 一句话定义

> **YeDall —— 基于设备上下文记忆的 AI 主动式智能家居，3D 可视化设备拓扑**

---

## 叙事重构：从「AI-Native IoT」到「AI 驱动的无障碍/低碳/普惠智能家居」

### ❌ 旧叙事（弱）
- "AI-Native IoT 平台" —— 抽象、同质化、缺乏人文关怀
- 与阿里云 IoT、AWS IoT、涂鸦智能等竞品难以区分
- 对评委和用户缺乏情感共鸣

### ✅ 新叙事（强）
三大核心价值主张：

| 维度 | 价值主张 | 技术支撑 |
|------|---------|---------|
| **🌍 低碳** | AI 主动节能——根据设备上下文记忆自动优化能耗 | Rust 微服务实时分析用电模式，MCP 工具链调用智能插座/空调 |
| **♿ 无障碍** | 3D 设备拓扑 + 语音 AI 对话——视障/老年用户无需阅读说明书 | ArkUI 3D 全景视图、AI Chat 多模态交互、Ctrl4U 安全刷脸免密 |
| **🤝 普惠** | 开源 Kasaya HAR 框架 + BluFi 配网——降低 IoT 开发门槛 | Kasaya HAR（HarmonyOS Auth SDK）、zervi-blufi-crypto（Rust BluFi 加密库）|

---

## 演示叙事流（竞赛答辩用）

### 第一幕：问题（30 秒）
> "中国有 2.8 亿 60 岁以上老人，8500 万残障人士。现有智能家居 App 的复杂文字菜单对他们极不友好。同时，IoT 设备厂商各自为政，用户需要下载 N 个 App 分别控制不同品牌设备。"

### 第二幕：方案（60 秒）
> "YeDall 用三个创新解决这三个问题：
> 1. **3D 可视化设备拓扑** —— 不用看文字列表，一眼看到家里所有设备的空间关系
> 2. **设备上下文记忆** —— AI 记住你的习惯，自动调节温控、灯光、插座
> 3. **开源工具链** —— Kasaya（认证 HAR）+ BluFi Crypto（配网库），任何厂商都能接入"

### 第三幕：技术亮点（30 秒）
> "技术底座：
> - **前端** HarmonyOS 原生 ArkTS，NavPathStack 导航体系 + ArkUI 3D 变换
> - **后端** Rust 微服务（Actix-web） + MCP 工具协议 + Redis/PostgreSQL
> - **安全** DLP 防窥保护 + 人脸认证 + 安全地理位置核验
> - **开源** Kasaya HAR 已在华为应用市场可引用，blufi-crypto 发布到 crates.io"

### 第四幕：Call to Action（15 秒）
> "YeDall 不是一个 App，而是一个**让智能家居变得人人可用**的基础设施。
> 全部代码开源在 GitHub，欢迎 Star ⭐️"

---

## 竞赛材料关键词

- ✅ 设备上下文记忆（Device Context Memory）
- ✅ 3D 设备拓扑可视化（3D Device Topology）
- ✅ AI 主动式节能（AI Proactive Energy Saving）
- ✅ DLP 防窥保护（Data Leak Prevention）
- ✅ 无障碍交互（Accessibility-first）
- ✅ 开源 Kasaya HAR 框架
- ✅ Rust + HarmonyOS 全栈
- ❌ ~~AI-Native IoT~~
- ❌ ~~又一个智能家居 App~~

---

## 应用内叙事对齐

| 页面 | 旧文案 | 新文案 |
|------|-------|-------|
| 启动页 | "Step 4: 运行时测试" | "设备上下文记忆 · AI 主动式智能家居" |
| 首页 Hero | "✦ 3D 吉祥物 · 小鹿 ✦" | "360° 设备拓扑实时视图" |
| Ctrl4U 入口 | "Ctrl4U 安全控制台" | "Ctrl4U · AI 安全驾驶舱" |
| 设备列表 | 无口号 | "您的设备 · 您的记忆" |
