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
| **卡片 DSL 与校验** | ✅ 已完成 | `WidgetDsl.ets` 定义 **17 套模板**（4 基础 + `journal_sticker` 手帐 + 7 张 awe0_io 场景卡 + `custom_card` 组件树 + `daily_schedule`/`daily_steps`/`daily_brief` 日程/步数/日报 + `photo_frame` 相框）× 2 种尺寸 × 7 套预设色板；`normalizeWidgetDsl` 自动补齐默认值、色值校验回退、模板与尺寸强绑定、主题别名兼容；`motion_type`、`tasks_json`、`custom_spec`、`sticker_spec`、`photo_*` 字段全链路（DSL → 绑定载荷 → 工具执行器） |
| **FormExtensionAbility** | ✅ 已完成（模拟器+真机实测） | `PinCardFormAbility`：`onAddForm` 同步返回兜底首帧防白屏 + 异步补帧；`onFormEvent` 处理 `message` 消息不拉起 App 刷新；`onUpdateForm` 定时刷新与跨日归零；按 `formId` 串行化事件队列 + 内存映射兜底，**实测 0.76 秒内连点 5 次 +5 零丢失**；`form_config.json` 注册 2×2 / 2×4 / 手帐（2×2+2×4）三个卡片入口 |
| **SDUI 渲染器** | ✅ 已完成 | `SduiTemplates.ets` + 专用渲染器覆盖全部 17 套模板：4 基础 + `journal_sticker` + 7 张场景卡（`umbrella_weather` / `queue_number` / `bath_temp` / `store_receipt` / `laundry_timer` / `night_light` / `train_arrival`）+ `daily_schedule` / `daily_steps` / `daily_brief` + `photo_frame`（`PhotoFrameCard`）+ `custom_card`（`CustomCardRenderer`）；卡片入口 `WidgetCard2x2` / `WidgetCard2x4` / `WidgetCardJournal` 带**容器尺寸模板白名单**；场景卡背景渐变收敛到组件内部保证任意入口风格统一 |
| **RDB 数据仓储** | ✅ 已完成 | `WidgetRepository` 两张表（`widgets` 存 DSL 与上屏/重置日状态，`form_widget_map` 存 `formId↔widgetId`）；事务保护读写、增量 Patch 保留 `current`、跨天自动归零、`on_screen` 移除回写、支持删除卡片；刷新链路按 `data_source` 分支拉取真实数据（`calendar_next` / `health_steps` / `weather_commute` / `app_usage` / `daily_brief`） |
| **加桌链路** | ⚠️ 部分受限（见「三、已知限制」） | 已封装官方 `AddFormMenuItem`（在 `bindMenu` 的 `MenuItem` 容器中）+ 官方自定义参数通道 `PARAM_FORM_CUSTOMIZE_KEY`；桌面长按图标 → 卡片图库添加在**模拟器与真机均实测通过** |
| **LLM Tool Calling 层** | ✅ 已完成（本地 LLM 模拟器+真机端到端通过） | 标准 OpenAI 兼容工具定义（`create_widget` / `update_widget` / `log_widget_progress` / `request_system_permission`）与 System Prompt（17 套模板与 5 类 `data_source` 使用指引、动态上下文注入）；`requestInStream` SSE 流式解析、`reasoning_content` 首片即触发 Thinking、增量 `tool_calls` 按 `index` 合并、`tool_call_id` 归一化、HTTP 4xx/5xx 与流内 error 透传 UI、空闲超时看门狗；设置面板支持在线/模拟切换、Base URL/Key/Model 持久化与「测试连接」 |
| **模拟数据引擎** | ✅ 已完成 | `MockAgentEngine` 无需 API Key 即可体验建卡、换色、打卡、权限申请与猫咪喂食提醒；新建意图优先于打卡/换色，支持中文数字与「撤销」 |
| **真实设备数据源** | ✅ 已完成 | `DeviceDataService`：Calendar Kit 读取今日日程与下一场（`calendar_next`）、SensorServiceKit 计步传感器今日步数（`health_steps`）、`bundleState` 统计本应用使用时长（`app_usage`）；`WeatherService`：Location Kit 定位 + Open-Meteo 免费 API（无需 Key）输出降水概率/天气词/温度；任一取数失败均返回兜底值不阻断渲染 |
| **路径 B 组件树 DSL** | ✅ 已完成 | `CustomCardDsl.ets` + `CustomCardRenderer.ets`：LLM 输出 `column`/`row`/`text`/`sticker`/`spacer`/`divider`/`button` 组件树（含样式与动效声明），端侧递归渲染；节点深度/数量/数值上下限与 HEX 色校验，非法节点丢弃 |
| **照片相框卡** | ✅ 已完成（选图链路真机验证中） | `PhotoFrameService` 调系统相册选图并复制到应用沙箱（永久路径）；`PhotoFrameCard` 支持拍立得/海报/台历三种样式；详情页支持图片缩放、裁剪模式切换、换样式与重新选图 |
| **AI 生成贴纸** | ✅ 已完成 | `AiStickerArt.ets` 定义矢量指令集 `StickerSpec`（M/L/Q/C/E/R/Z 指令）+ `normalizeStickerSpec` 端侧收敛 + Canvas/PixelMap 渲染与缓存；`AiStickerRegistry.ets` 进程级注册表把 LLM 生成的 spec 挂为 `ai:<key>`，`StickerGlyph`（所有卡片模板 + `custom_card` 贴纸节点）与 `RichStickerText`（对话内联 `:ai[key]` 语法）统一走 `stickerPixelMapFor` 取图；桌面端通过 `stickerSpecJson` 随 form binding 下发并在渲染前 `ensureAiSticker` 恢复（进程重启不丢图）；`ToolCallExecutor` 建卡时自动注册并把 `:ai[key]` 写入 `modelContent` 供对话气泡直接展示；有单测 |
| **UI/UX 视觉** | ✅ 持续打磨中（真机多轮验证） | 参考 SmallWorks 风格：奶油白底、Onboarding（欢迎卡片墙 + 选 Bot 页）、极简对话流 + 深色胶囊指令、Canvas 点阵粒子 Thinking（圆环→水滴→柱状图循环）、半屏「Your widget」Sheet、卡片详情页、Routines 页 |
| **动效图标体系** | ✅ 已完成 | `AnimatedIcons.ets` 基于 [animateicons.in](https://animateicons.in) 原版矢量与关键帧参数，用 ArkUI 原生 `Path` / `Circle` + `animateTo` 实现 15+ 个动效图标（Tab、菜单、滑杆、纸飞机、麦克风、铅笔、机器人、铃铛、重置箭头等）；修复了缺失 `@State` 与对称旋转不可见问题 |
| **猫咪喂食提醒场景** | ✅ 已完成（双引擎实测通过） | `bot_cat`（喵呜）专属卡片与 Canvas 猫咪画像；`reminderAgentManager` 优先、配额受限时自动降级写入 **Calendar Kit 日历事件提醒**（普通 `WRITE_CALENDAR` 权限无需白名单，真机实测写入成功） |
| **LLM 配置持久化** | ✅ 已完成 | 基于 `Preferences` 本地持久化 Base URL / API Key / Model / 在线模拟开关，重启不丢 |
| **手绘贴纸体系** | ✅ 已完成（真机验证） | `StickerArt.ets` **49 款** Canvas 矢量贴纸（含电车/小黄鸭/洗衣机/台灯/饭团及手机/钥匙/眼镜/充电宝/身份证/车钥匙/耳机/水杯/钱包等 10 款出门物品），白色模切边 + 微倾斜 + 投影；支持 emoji、同义词与 `:sticker[name]`，手写 UTF-16 代理对解码解决 ArkTS emoji 漏解析；`RichStickerText.ets` 用 `Text + Span + ImageSpan` 真内联，贴纸随文字换行 |
| **awe0_io 场景卡与动效** | ✅ 已完成（真机验证） | 参考 @awe0_io「在日本的一天」：出门前天气（雨伞+降水概率+带伞确认）、拉面叫号（翻牌大数字+我的号便签）、泡澡水温（小黄鸭+水波）、便利店账单（小票+合计）、洗衣机倒计时（滚筒旋转）、小夜灯开关（toggle）、电车到站（LED+站台号）；6 种动效原语全部上线 |
| **Chat/Bot 人格化** | ✅ 已完成（真机多轮验证） | 参考 pi-bunny 重做：六人格天空、Canvas 光晕吉祥物、右侧 Persona Dock（贴边深色胶囊 + 选中微凸）、玻璃 Header、行内思考可展开折叠、流式发光光标、键盘聚焦紧凑 Composer、+/素材图片发送；修复 18 个图标点击穿透、人设串台、回复双份闪现、取消竞态 |
| **Widgets 管理** | ✅ 已完成 | CardsTab 支持删除卡片、详情页 `···` 菜单「AI 修改」跳转对话聚焦该卡二次修改；`+ 相框` 入口选图直接建卡，相框卡专属编辑面板 |

### 2.2 进行中 / 尚未实现

- **AI 生成贴纸展示链路**：✅ 已完成（见 2.1）。Prompt 已引导 LLM 在建卡回复中带上 `:ai[key]`、后续对话可复用；`ChatTab` 进页时从 RDB 预热注册表，主进程重启后历史/新回复仍能内联渲染。
- **热量数据源**：`health_steps`（计步传感器）已接入；`health_calories` 仅在权限与枚举中预留，尚未接入真实数据源。
- **「例程（Routines）」页的主动提醒开关**：UI 与开关状态反馈已完成，但开关仅本地状态，未与通知调度任务绑定（猫咪定时提醒已在建卡时通过 `CatReminderService` 落地）。
- **一键加桌在 HarmonyOS 7 设备上的系统兼容兜底**：计划接入点击失败后引导「桌面长按添加」的交互。
- **单元测试覆盖**：本地单测 11 项，覆盖 Prompt/工具定义、DSL 校验、模拟引擎、猫咪提醒、贴纸解析、手帐、AI 贴纸指令集与注册表→富文本解析链路、组件树 DSL；仓储与 SDUI 渲染映射测试尚缺。
- **场景卡/相框卡桌面端上屏验证**：App 内预览与动效已验证，桌面端上屏（含动效在 FormExtension 进程的表现、相框图片跨进程读取）待手动加桌确认。
- **文档同步**：`docs/widget-sdui-skeleton.md` 等文档内容早于路径 B、相框卡与设备数据源。

---

## 三、AI 生成动态卡片技术方案

### 三条路径与选型

| 路径 | 思路 | 结论 |
|---|---|---|
| **A：模板库 + 参数化动效**（当前） | 端侧预置模板与动效原语，LLM 只「选模板 + 填参数 + 选动效」 | ✅ 已落地，稳定不崩、性能可控 |
| **B：通用组件树 DSL**（已落地，`custom_card`） | DSL 升级为「组件树 + 样式 + 动效声明」，LLM 输出整棵 JSON 树，端侧通用渲染器 + 动效解释器 | ✅ 已通过 `CustomCardDsl` + `CustomCardRenderer` 实现，节点类型与上限受控 |
| **C：AI 直接生成 ArkTS** | HarmonyOS 不支持动态加载执行 ArkTS | ❌ 排除 |

### 当前链路（路径 A）

```text
用户一句话（「拉面叫号 42 号，翻牌动效」）
   ↓ LLM Tool Calling
create_widget { template: 'queue_number', current: 42, subtitle: '排队中', motion_type: 'flip_loop' }
   ↓ ToolCallExecutor → normalizeWidgetDsl
落库 RDB → App 内预览 / 桌面卡片渲染
   ↓ WidgetSduiRenderer 按 template 分发 + motionType 驱动动效
数字翻牌（压扁弹开，每 2.6s 一次）
```

### 动效原语（motion_type）

| 类型 | 效果 | 实现 |
|---|---|---|
| `slide_loop` | 左右平移（电车跑动） | `animateTo` translate 往返 |
| `rotate_loop` | 旋转（洗衣机滚筒） | `animateTo` rotate 0→360 循环 |
| `float_loop` | 上下浮动（小黄鸭） | `animateTo` translateY 往返 |
| `pulse_loop` | 透明度/缩放脉冲（小夜灯） | `animateTo` opacity 往返 |
| `blink_loop` | 闪烁（LED 字幕） | `animateTo` opacity 快速往返 |
| `flip_loop` | 翻牌（数字牌） | 定时器 + scaleY 压扁弹开 |
| `auto` / `none` | 按模板自动 / 关闭动效 | 默认 auto |

### 贴纸素材

当前 49 款内置贴纸为 `StickerArt.ets` 代码写死的 Canvas 矢量（24×24 坐标系，白色模切边 + 描边 + 投影），并新增 AI 生成贴纸指令集 `AiStickerArt.ets`（LLM 输出矢量绘制指令 `StickerSpec`，端侧 Canvas 渲染并缓存 PixelMap，未走生图模型）；通过 `AiStickerRegistry.ets` 注册为 `ai:<key>` 后，卡片模板、`custom_card` 贴纸节点与对话富文本（`:ai[key]`）均可直接展示。

---

## 四、已知限制与平台踩坑记录（重要）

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

## 五、工程结构与模块说明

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
│   ├── extension/PinCardFormAbility.ets     # 卡片扩展 Ability（生命周期、事件队列、静默刷新）
│   ├── data/                                # WidgetRepository（RDB 仓储/事务/Patch/上屏映射）+ DeviceDataService（日历/步数/使用时长）+ WeatherService（定位+Open-Meteo）+ PhotoFrameService（选图入沙箱）
│   ├── sdui/                                # ThemePalette + SduiTemplates（17 套模板）+ JournalStickerCard + PhotoFrameCard + CustomCardDsl/Renderer（路径 B）
│   ├── pages/                               # WidgetCard2x2 / WidgetCard2x4 / WidgetCardJournal 卡片入口（@LocalStorageProp）
│   └── components/                          # PinToDesktopButton（官方加桌封装）、WidgetPreview（App 内预览）、JournalPushButton
├── ai/
│   ├── llm/OpenAiToolClient.ets             # OpenAI 兼容流式 SSE 客户端 + 多轮 Tool Calling Agent 循环
│   ├── prompt/WidgetPromptAndTools.ets      # System Prompt（动态上下文注入）+ 4 个工具 JSON Schema
│   ├── tools/ToolCallExecutor.ets           # 工具落库、增量 Patch、桌面推送、权限与提醒联动
│   └── permission/SystemPermissionGateway.ets # 权限检查与申请网关
├── pet/CatReminderService.ets               # 代理提醒 + 日历提醒双引擎、下次喂食纯函数
├── mock/MockAgentEngine.ets                 # 本地规则模拟引擎（免 Key 演示）
└── design/                                  # PinTokens 色板、StickerArt 49 款手绘贴纸、AiStickerArt AI 贴纸指令集、AiStickerRegistry AI 贴纸注册表、RichStickerText 内联贴纸文本、BotCharacters/CatPortrait/PinMascot/ThinkingParticles、PersonaTheme、AnimatedIcons 动效图标
```

---

## 六、构建与真机调试指南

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

## 七、相关文档

- `docs/widget-sdui-skeleton.md`：卡片与 SDUI 骨架说明、历次审查与模拟器/真机实测记录
- `docs/llm-integration.md`：LLM 接入与各厂商 Base URL 配置说明
- `docs/cat-feeding-reminder.md`：猫咪喂食场景方案（SVG/Canvas 边界、代理提醒配额实测、倒计时方案）
- `docs/ui-design-polish.md`：参考视觉打磨记录
- `docs/ui-mockup.html`：浏览器可直接打开的交互原型
