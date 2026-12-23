# PinCat（原代号 PinCard）

> 通过自然语言对话，让 AI 帮你生成、微调并添加到鸿蒙桌面的动态服务卡片助手。
> 桌面端支持卡片内直接交互（+1 / 刷新），无需拉起主 App；本地支持 RDB 持久化与系统提醒联动。

本仓库基于 HarmonyOS NEXT（Stage 模型，ArkTS）开发，面向 `compatibleSdkVersion: 6.1.1(24)`，`targetSdkVersion: 26.0.1`。

> 说明：内部模块/类名仍保留 `PinCard` 标识（如 `PinCardFormAbility`、卡片 `form_name: PinCard2x2` 与 `bundleName: com.example.pincard`），以避免破坏已签名的调试 Profile 与已上屏卡片的 `formId` 映射；**面向用户的应用名称与 UI 品牌均已更新为 `PinCat`**。

---

## 一、产品定位与核心闭环

PinCat 的目标是用一句话把用户的追踪/提醒需求变成桌面上「能点、好看、会更新」的动态服务卡片：

```text
用户一句话需求
   ↓ （Tool Calling / 本地模拟引擎）
生成卡片 DSL（统一 JSON Schema）
   ↓ （端侧强校验 normalizeWidgetDsl）
落库 RDB → 对话流展示「Make widget」入口 → 「Your widget」半屏预览
   ↓
添加到桌面（官方 AddFormMenuItem / 系统卡片中心）并绑定 formId ↔ widget_id
   ↓
桌面直接点 +1 静默改库刷新（不拉起 App）  ⇄  App 内对话打卡/微调实时推送桌面
```

---

## 二、当前功能与开发进度

### 2.1 已完成（且通过编译、单测、模拟器或真机验证）

| 模块 | 进度 | 说明与验证情况 |
|---|---|---|
| **卡片 DSL 与校验** | ✅ 已完成 | `WidgetDsl.ets` 定义 4 套模板 × 2 种尺寸 × 6 套预设色板；`normalizeWidgetDsl` 自动补齐默认值、色值校验回退、模板与尺寸强绑定、主题别名兼容 |
| **FormExtensionAbility** | ✅ 已完成（模拟器+真机实测） | `PinCardFormAbility`：`onAddForm` 同步返回兜底首帧防白屏 + 异步补帧；`onFormEvent` 处理 `message` 消息不拉起 App 刷新；`onUpdateForm` 定时刷新与跨日归零；按 `formId` 串行化事件队列 + 内存映射兜底，**实测 0.76 秒内连点 5 次 +5 零丢失** |
| **SDUI 渲染器** | ✅ 已完成 | `SduiTemplates.ets` 4 套原子模板：`ring_counter`、`quick_metric`、`trend_bars`、`brief_insight`；卡片入口 `WidgetCard2x2` / `WidgetCard2x4` 带**容器尺寸模板白名单** |
| **RDB 数据仓储** | ✅ 已完成 | `WidgetRepository` 两张表（`widgets` 存 DSL 与上屏/重置日状态，`form_widget_map` 存 `formId↔widgetId`）；事务保护读写、增量 Patch 保留 `current`、跨天自动归零、`on_screen` 移除回写、消除 N+1 |
| **加桌链路** | ⚠️ 部分受限（见「三、已知限制」） | 已封装官方 `AddFormMenuItem`（在 `bindMenu` 的 `MenuItem` 容器中）+ 官方自定义参数通道 `PARAM_FORM_CUSTOMIZE_KEY`；桌面长按图标 → 卡片图库添加在**模拟器与真机均实测通过** |
| **LLM Tool Calling 层** | ✅ 已完成（本地 LLM 模拟器+真机端到端通过） | 标准 OpenAI 兼容工具定义（`create_widget` / `update_widget` / `log_widget_progress` / `request_system_permission`）与 System Prompt；`requestInStream` SSE 流式解析、`reasoning_content` 首片即触发 Thinking（消除思考空窗）、增量 `tool_calls` 按 `index` 合并、`tool_call_id` 归一化、HTTP 4xx/5xx 与流内 error 透传 UI、空闲超时看门狗 |
| **模拟数据引擎** | ✅ 已完成 | `MockAgentEngine` 无需 API Key 即可体验建卡、换色、打卡、权限申请与猫咪喂食提醒；新建意图优先于打卡/换色，支持中文数字与「撤销」 |
| **UI/UX 视觉** | ✅ 持续打磨中（真机多轮验证） | 参考 SmallWorks 风格：奶油白底、Onboarding（欢迎卡片墙 + 选 Bot 页）、极简对话流 + 深色胶囊指令、Canvas 点阵粒子 Thinking（圆环→水滴→柱状图循环）、半屏「Your widget」Sheet、卡片详情页、Routines 页 |
| **动效图标体系** | ✅ 已完成 | `AnimatedIcons.ets` 基于 [animateicons.in](https://animateicons.in) 原版矢量与关键帧参数，用 ArkUI 原生 `Path` / `Circle` + `animateTo` 实现 15+ 个动效图标（Tab、菜单、滑杆、纸飞机、麦克风、铅笔、机器人、铃铛、重置箭头等）；修复了缺失 `@State` 与对称旋转不可见问题 |
| **猫咪喂食提醒场景** | ✅ 已完成（双引擎实测通过） | `bot_cat`（喵呜）专属卡片与 Canvas 猫咪画像；`reminderAgentManager` 优先、配额受限时自动降级写入 **Calendar Kit 日历事件提醒**（普通 `WRITE_CALENDAR` 权限无需白名单，真机实测写入成功） |
| **LLM 配置持久化** | ✅ 已完成 | 基于 `Preferences` 本地持久化 Base URL / API Key / Model / 在线模拟开关，重启不丢 |

### 2.2 进行中 / 尚未实现

- **首发 Bot 矩阵真实数据源接入（部分未完成）**：
  - 习惯/打卡（`manual`）与猫咪提醒已跑通；
  - 步数/热量（Health Service Kit）、通勤天气（Location Kit + 天气 API）、日程读取（Calendar Kit 读取）在卡片刷新链路中**仍为接口占位**，`data_source` 字段已预留。
- **「例程（Routines）」页的主动提醒开关**：UI 与开关状态反馈已完成，开关与具体通知调度任务的绑定尚未接通（猫咪定时提醒已在建卡时通过 `CatReminderService` 落地）。
- **一键加桌在 HarmonyOS 7 设备上的系统兼容兜底**：计划接入点击失败后引导「桌面长按添加」的交互。
- **单元测试覆盖**：当前本地单测 6 项（DSL 校验、Prompt/工具 JSON、Mock 意图边界、猫咪喂食时间计算）全部通过，后续补充仓储与 SDUI 映射测试。

---

## 三、已知限制与平台踩坑记录（重要）

1. **App 内一键加桌弹窗在 HarmonyOS 7（模拟器 + Mate 60 Pro 真机）上被系统拦截**
   - 现象：点 `Add widget` →「添加至桌面」后菜单关闭但系统确认框未弹出。
   - 日志定位：`form_publish_adapter` 先查 Dialog 服务未命中（`DSM141 not find`），随后硬编码查询 `com.ohos.sceneboard` 的 **`entry`** 模块 `MainAbility`；而 HarmonyOS 7 桌面 `MainAbility` 实际在 **`phone_sceneboard`** 模块且 `action.form.publish` 缺少 `entity.system.default`，导致 `StartAbility` 失败。
   - **这是系统侧配置问题，非 App 代码问题**；「桌面长按图标 → 卡片」路径在模拟器与真机上均实测可用。
2. **代理提醒 `reminderAgentManager` 配额白名单**
   - 未在白名单的应用即使 `getAllValidReminders() = 0`、`PUBLISH_AGENT_REMINDER` 已通过，仍会返回 `1700002 - The number of reminders exceeds the limit`（日历型和倒计时型均如此）。
   - PinCat 已实现自动降级到日历事件提醒（需用户授权 `WRITE_CALENDAR`，且必须使用应用自有本地日历账户而非系统默认日历，否则会报 `201`）。
3. **ArkUI 开发中的关键约束（已在代码中规避）**
   - `Image` 不支持 Base64 SVG；卡片内动效用 `Canvas` 或原生 `Path`/`Circle` 实现。
   - `Path.commands` 坐标单位为物理 px（非 vp），且对小写 `a`（相对椭圆弧）与 `Z`（闭合）指令支持不佳——图标统一使用纯直线多边形 + 原生 `Circle` 并通过 `px2vp(24)` 精确换算。
   - `animateTo` 必须修改 `@State` 变量才能触发重绘；旋转对称图形（如 `+` 转 90°）不宜单独作为动效。
   - 弹出自定义菜单建议直接在页面 `build()` 树中自绘（`bindPopup` 传 `@Builder` 函数引用存在 `this` 丢失导致闪退的坑）。

---

## 四、工程结构与模块说明

```text
entry/src/main/ets/
├── entryability/EntryAbility.ets            # 主入口（开启 KeyboardAvoidMode.RESIZE 键盘高度避让）
├── pages/
│   ├── Index.ets                            # Onboarding + 3 Tab 容器（visibility 切换保留状态）
│   └── tabs/
│       ├── ChatTab.ets                      # 对话页（LLM/模拟引擎、点阵 Thinking、半屏 Sheet）
│       ├── CardsTab.ets                     # Widgets 页（Grid 列表 + 详情页 + 自绘气泡微调菜单）
│       └── RoutinesTab.ets                  # 例程页（动效图标 + 开关）
├── widget/
│   ├── model/WidgetDsl.ets                  # 统一卡片 DSL、强校验、WidgetPatch
│   ├── data/WidgetRepository.ets            # RDB 仓储、事务、增量 Patch、上屏映射
│   ├── extension/PinCardFormAbility.ets     # 卡片扩展 Ability（生命周期、事件队列、静默刷新）
│   ├── sdui/                                # 6 套主题色板（ThemePalette）+ 4 套 SDUI 模板（SduiTemplates）
│   ├── pages/                               # WidgetCard2x2 / WidgetCard2x4 卡片入口（@LocalStorageProp）
│   └── components/                          # PinToDesktopButton（官方加桌封装）、WidgetPreview（App 内预览）
├── ai/
│   ├── llm/OpenAiToolClient.ets             # OpenAI 兼容流式 SSE 客户端 + 多轮 Tool Calling Agent 循环
│   ├── prompt/WidgetPromptAndTools.ets      # System Prompt（动态上下文注入）+ 4 个工具 JSON Schema
│   ├── tools/ToolCallExecutor.ets           # 工具落库、增量 Patch、桌面推送、权限与提醒联动
│   └── permission/SystemPermissionGateway.ets # 权限检查与申请网关
├── pet/CatReminderService.ets               # 代理提醒 + 日历提醒双引擎、下次喂食纯函数
├── mock/MockAgentEngine.ets                 # 本地规则模拟引擎（免 Key 演示）
└── design/                                  # PinTokens 色板、BotCharacter/CatPortrait Canvas 角色、AnimatedIcons 动效图标
```

---

## 五、构建与真机调试指南

1. 环境：DevEco Studio（本工程在 DevEco 26 上构建），SDK API 24+。
2. 签名：在 DevEco 中 **File → Project Structure → Signing Configs** 勾选自动签名（确保连接真机 UDID 已加入调试 Profile）。DevEco 会把签名材料写到 `.sign/sign-config.json5`（已加入 `.gitignore`，请勿提交到公开仓库）。
3. 命令行编译与测试：
   ```bash
   # 构建签名包（有 .sign/sign-config.json5 时自动产出 signed.hap）
   hvigorw assembleHap --mode module -p product=default -p module=entry@default
   # 运行本地单元测试
   hvigorw test --mode module -p product=default -p module=entry@default
   ```
4. 连接本地 LLM（OpenAI 兼容 Tool Calling）：
   - 真机访问局域网服务：确保服务端监听 `0.0.0.0`（而非仅 `127.0.0.1`），在对话页右上角滑杆图标设置面板填入局域网 `Base URL`（如 `http://192.168.x.x:3425/v1`）、有效 API Key 和 Model，切到「在线」模式（配置自动持久化）。
   - 模拟器访问宿主机回环服务：可用反向端口转发 `hdc rport tcp:3425 tcp:3425`，再填 `http://127.0.0.1:3425/v1`。
   - 无 Key 体验：保持「模拟」模式（默认开启），点击快捷胶囊即可。
5. 安装到桌面卡片：当前 HarmonyOS 7 设备上推荐**桌面长按 PinCat 图标 →「卡片」→ 选择 2×2 或 2×4 卡片添加**。

## 六、相关文档

- `docs/widget-sdui-skeleton.md`：卡片与 SDUI 骨架说明、历次审查与模拟器/真机实测记录
- `docs/llm-integration.md`：LLM 接入与各厂商 Base URL 配置说明
- `docs/cat-feeding-reminder.md`：猫咪喂食场景方案（SVG/Canvas 边界、代理提醒配额实测、倒计时方案）
- `docs/ui-design-polish.md`：参考视觉打磨记录
- `docs/ui-mockup.html`：浏览器可直接打开的交互原型
