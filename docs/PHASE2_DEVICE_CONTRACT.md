# YeDall 3.0.1 — 三端互操作契约 · Phase 2 设备域落地方案

> 版本：v2（2026-05-16）
> 状态：Flutter M1+M2 对齐完成
> 优先级：P0（CONSISTENCY_AUDIT.md 标定）

---

## 一、背景与目标

### 为什么叫「三端互操作契约」？

Phase 1 完成了鉴权一致（30/30），传统说法叫「三端一致性」——但 AI 时代，视觉一致不再是核心诉求。

**「三端互操作契约」的真正含义：**

> 同一个物理操作（开灯 / 查看状态 / 执行场景），在 Flutter、微信小程序、鸿蒙三端，必须产生**完全相同的 API 调用和状态变更**，让 AI Agent 和人都能可靠地控制设备。

Phase 2 就是把这个契约**落实到设备域**。

---

### 设备域的两套哲学

Tatha 架构下，设备不是扁平列表，而是两套**不同的信任模型**：

#### Person-device（与人相关）⭐

> **"设备即用户的身份延伸"**

| 设备类型 | 说明 |
|---------|------|
| phone | 用户的主身份终端 |
| tablet / 2in1 | 便携生产力设备 |
| car | 移动空间 + 驾驶意图 |
| wearable | 贴身感知（心率 / 步数 / 位置） |
| TV | 家庭共享大屏 |

**Tatha 映射**：
- 核心：Trust Loop（身份锚定 + 意图评估）
- 每次控制触发完整的身份链（`caller_did` → TrustEngine → 共识度）
- 设备状态 = 用户当前上下文（"我在车里" / "我在看电视"）

#### Thing-device（与物相关）⭐

> **"设备是环境的一部分，独立于用户存在"**

| 设备类型 | 说明 |
|---------|------|
| light | 环境照明 |
| thermostat / air_conditioner | 环境温控 |
| sensor（门磁 / 烟感） | 环境感知 |
| lock | 门禁控制 |
| actuator（窗帘 / 扫地机） | 执行器 |

**Tatha 映射**：
- 核心：Device Shadow（离线控制 + 状态同步）
- 离线也能下发指令到 shadow，设备上线后执行
- 允许 `source: ai | scene` 的自动化控制

---

### 三端契约的统一性

两套设备模型**共享同一套 API 契约**，这是三端互操作的基础：

```
三端不变：  POST /api/devices/{id}/control   ← 请求/响应结构完全一致
契约不变：  source: "user" | "ai" | "scene"
状态不变：  { code, success, data }
```

差异在后端**路由逻辑**，不在 API 表面：
- Person-device → Auth :3001 → Trust Loop（身份 + 意图）
- Thing-device → Device :3002 → Shadow（离线 + 状态）

---

## 二、设备域 API 契约（三端必须遵守）

基于 `docs/API.md`，设备域的完整 API 契约：

| 操作 | 方法 | 路径 | 所属服务 | 说明 |
|------|------|------|---------|------|
| 设备列表 | GET | `/api/devices/` | Auth :3001 | 三端首页第一屏 |
| 设备详情 | GET | `/api/devices/{id}/detail` | Auth :3001 | 进入控制页前加载 |
| 设备控制 | POST | `/api/devices/{id}/control` | Auth :3001 | **核心操作**，三端行为必须一致 |
| 设备状态 | GET | `/api/devices/{id}/status` | Auth :3001 | 轮询或 SSE |
| 设备影子（读） | GET | `/api/devices/{id}/shadow` | Device :3002 | 离线也可用 |
| 设备影子（写） | PUT | `/api/devices/{id}/shadow/desired` | Device :3002 | 期望状态同步 |
| 添加设备 | POST | `/api/devices/add` | Auth :3001 | Phase 2 配网流程 |
| 删除设备 | DELETE | `/api/devices/{id}` | Auth :3001 | — |

### 控制指令契约（三端统一）

`POST /api/devices/{id}/control` 请求体：

```json
{
  "action": "turn_on",          // 必须枚举，不允许自由文本
  "params": { "brightness": 80 },  // 设备特定参数
  "source": "user"              // user | ai | scene
}
```

响应体（与 `SHARED_CONVENTIONS.md` 错误结构对齐）：

```json
{
  "code": 200,
  "success": true,
  "data": { "status": "online", "power": "on", "brightness": 80 }
}
```

---

## 三、三端现状评估

> 最后更新：2026-05-16

| 端 | 设备列表页 | 设备详情/控制 | 影子读写 | 状态 |
|----|---------|------------|---------|------|
| **Flutter** | ✅ Thing-device 过滤 + 💡❄️🌡🔒🎛📡 图标 + 房间标签 + 空态文案 | ✅ `_sendControl` 三端契约 + 离线分发 + 空调模式/温度控件 + isSending 态 | ✅ `getShadow` + `setDesiredState` | **M1+M2 ✅** |
| **MiniProgram** | ✅ Thing-device 过滤 + 💡❄️🌡🔒🎛📡 图标 + 房间标签 | ✅ `sendControl` 三端契约 + 离线分发 + 空调模式/温度控件 | ✅ `getDeviceShadow` + `setDesiredState` | **M1+M2 ✅** |
| **HarmonyOS** | ✅ 组件存在 | ⚠️ ArkUI 状态绑定待完善 | ❌ 未实现 | Phase 2 待补全 |

**Flutter 端对齐目标**（本轮实施）：
- [x] M1 对齐：Thing-device 过滤 + 类型图标 + 房间标签 + 空态文案
- [x] M2 对齐：`sendControl(action, params, source)` + 离线分发 + 空调温控控件

**结论**：小程序 Milestone 1+2 已完成，作为三端对齐基准。Flutter 本轮对齐后，三端控制页 API 调用完全一致。

---

## 四、实施计划（Thing-device 先攻，Person-device 跟进）

> **Phase 2 聚焦 Thing-device（嵌入式 IoT）**。灯 + 空调是第一个 MVP，覆盖开关/调光/调温。Person-device（手机/车/手表）留 Phase 3。

### Milestone 1：Thing-device 列表对齐（3 天）

**目标**：三端设备列表页按设备类型过滤，只展示 Thing-device（`type` 字段标记）。

| 端 | 文件 | 任务 |
|----|------|------|
| Flutter | `lib/pages/devices/device_list_page.dart` | 接入 `device_service.dart`，过滤 `type in ['light','thermostat','air_conditioner']` |
| MiniProgram | `pages/devices/devices.js` | 已在 `/devices/` 对接 ✅，补全 Error 态和 Empty 态 |
| HarmonyOS | `views/DeviceListContent.ets` | 接入 `kasaya/ApiClient`，实现 `loadDevices()` |

**Device 类型枚举**（三端共享）：

```typescript
// 三端共用设备类型枚举
export const DeviceTypes = {
  // ===== Thing-device（环境设备，Phase 2）=====
  LIGHT:         'light',
  THERMOSTAT:    'thermostat',
  AIR_CONDITIONER: 'air_conditioner',
  SENSOR:        'sensor',
  LOCK:          'lock',
  ACTUATOR:      'actuator',
  // ===== Person-device（用户终端，Phase 3）=====
  PHONE:         'phone',
  TABLET:        'tablet',
  TWO_IN_ONE:    '2in1',
  CAR:           'car',
  WEARABLE:      'wearable',
  TV:            'tv',
} as const;
```

---

### Milestone 2：Thing-device 控制对齐（5 天）⭐ 核心

**目标**：三端控制页调用 `POST /api/devices/{id}/control`，请求/响应结构完全一致。支持影子离线回执（M2+M3 合并）。

| 端 | 文件 | 任务 |
|----|------|------|
| Flutter | `device_detail_page.dart` + `services/device_service.dart` | 实现 `controlDevice(action, params)` + `setDesiredState()` |
| MiniProgram | `device-detail/detail.js` + `utils/api.js` | 实现 `controlDevice()` + shadow desired，loading 态 + 超时处理 |
| HarmonyOS | `DeviceDetailPage.ets` + `kasaya/ApiClient` | 实现 `controlDevice()` + shadow，ArkUI 状态绑定 |

**控制指令枚举**（Thing-device 专用，Phase 2 MVP）：

```typescript
// Thing-device 指令集（三端共用，Phase 2 MVP）
export const ThingDeviceActions = {
  TURN_ON:         'turn_on',
  TURN_OFF:        'turn_off',
  SET_BRIGHTNESS:  'set_brightness',   // 灯：0-100
  SET_COLOR_TEMP:  'set_color_temp',  // 灯：2700K-6500K
  SET_TEMPERATURE: 'set_temperature', // 空调：16-30°C
  SET_MODE:        'set_mode',         // 空调：cool / heat / auto / fan
  LOCK:            'lock',             // 门锁
  UNLOCK:          'unlock',           // 门锁
} as const;
```

**影子离线控制流程**（三端统一）：

```
1. 检查设备 online/offline 状态
2. 如果 offline → 先 PUT /shadow/desired（写入期望状态）
3. 如果 online  → 直接 POST /control
4. 控制结果同步到 shadow/reported
```

---

### Milestone 3：签署契约 + 文档固化（1 天）

**目标**：宣告「三端互操作契约 · 设备域」生效。

| 文件 | 变更 |
|------|------|
| `CONSISTENCY_AUDIT.md` | Thing-device 行从 ❌ 占位 → ✅ 完成，更新达标率 |
| `SHARED_CONVENTIONS.md` | 添加「设备域契约」章节（DeviceTypes + ThingDeviceActions 枚举 + Shadow 读写约定） |
| `docs/API.md` | 补充 Thing-device 控制请求/响应示例，标注 Person-device（Phase 3）待扩展 |

---

## 五、拍板问题（已部分澄清）

~~1. **设备类型范围**：Phase 2 先覆盖哪几类设备？（建议：灯 + 空调，两类覆盖开关/调光/调温）~~

✅ **已澄清**：按设备哲学分两域：
- **Thing-device（嵌入式 IoT）**：灯、空调 → Phase 2 覆盖
- **Person-device（用户终端）**：手机、平板、车载 → Phase 3 扩展

2. **影子读写优先级**：Milestone 3 是否与 Milestone 2 合并？

✅ **已采纳**：合并为单一 Milestone 2，影子读写是 Thing-device 控制的组成部分。

3. **`kasaya` HAR 发版节奏**：每次改 HAR 都发版，还是攒一批一起发？

**建议：攒一批发版**。kasaya HAR 作为鸿蒙共享库，版本稳定性优先。

---

## 六、拍板问题（已全部澄清）

✅ **问题 1-3 已澄清**，见上文表格。

### 4. Person-device 的 Tatha 接入范围：分级 ✅ 采纳

**决策：按组织权限分级，不做全量触发。**

> 理由：Person-device 涉及敏感性信息，不同组织的访问权限不同，分级更符合隐私保护原则。

**实现路径**（Phase 3）：

```
控制请求
  → Auth 中间件查 org.access_tier
  → 设置 identity_level 上限 = min(VC.level, org.tier)
  → TrustEngine 按现有逻辑处理
```

| org_access_tier | 允许的 identity_level | 可获取信息 |
|----------------|---------------------|-----------|
| `TIER_BASIC` | 1 | 设备类型 / 在线状态 |
| `TIER_TRUSTED` | 2 | 运行时信息（电量 / 位置） |
| `TIER_INTERNAL` | 3 | 敏感信息（心率 / 行车数据） |

> **复杂度评估：低**。只需在 `Org` 表加一列 `access_tier`，复用现有的 `identity_level` 和 TrustEngine 逻辑，中间件加一行查表。无需新增权限系统。

### 5. Thing-device 跨设备场景联动：暂不支持 ⏸️

**决策：设计上预留，实现上等硬件 SDK 打通。**

> 理由：当前各硬件厂商 SDK 无共同遵守的契约，"万物互联"需要行业广泛响应。

- **API 层**：`desired` 状态可以包含跨设备联动语义（如 `"trigger_scene": "evening"`），但执行端需要厂商 SDK 支持
- **文档层**：标注为 `PENDING_HARDWARE_SDK`，后续设备 SDK 统一契约后启用
- **不要做空壳**：宁可现在不实现，也不要实现一个永远返回空结果的联动接口

---

## 七、Phase 3 预告：Person-device 接入 Trust Loop

**前置条件**：Auth 服务 `Org` 表新增 `access_tier` 字段（`TIER_BASIC` / `TIER_TRUSTED` / `TIER_INTERNAL`）。

| 设备 | Trust Loop 策略 | 特殊 API | access_tier 要求 |
|------|----------------|---------|----------------|
| phone / tablet | 分级触发（`min(VC.level, org.tier)`） | JWT 携带 VC | `TIER_TRUSTED+` |
| car | 分级 + 驾驶模式降级 | 车载专用控制子集 | `TIER_INTERNAL` |
| wearable | 被动上报为主（心率 / 步数） | 无 control，只有 observe | `TIER_BASIC` |
| TV | 共享场景（多用户共存） | 需 Tatha 多方共识 | `TIER_TRUSTED` |

**跨设备联动**：设计上预留 `trigger_scene` 语义，标注 `PENDING_HARDWARE_SDK`，暂不实现。

---

*本方案由「三端互操作契约」框架驱动，设备哲学映射到 Tatha 架构：Person-device = Trust Loop，Thing-device = Device Shadow。*
