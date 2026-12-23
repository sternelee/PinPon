# PinCard 动态卡片 FormExtensionAbility + SDUI 骨架

已通过 `hvigor assembleHap` 编译验证（SDK 6.1.1 / API 24）。

## 目录结构
- `entry/src/main/ets/widget/model/WidgetDsl.ets`
  - 4 套模板 × 2 种尺寸 × 6 套主题的 DSL 类型定义
  - `normalizeWidgetDsl(json, fallbackId)`：AI 输出端侧兜底校验（补默认值、色值正则回退、模板与尺寸强绑定、标题截断）
- `entry/src/main/ets/widget/data/WidgetRepository.ets`
  - RDB 两张表：`widgets(widget_id, dsl_json, on_screen, reset_day, updated_at)` 与 `form_widget_map(form_id, widget_id)`
  - 负责 formId ↔ widgetId 绑定、每日首次读取自动归零（`daily` 周期）、`+1` / `toggle_done` / `refresh`
- `entry/src/main/ets/widget/extension/PinCardFormAbility.ets`
  - `onAddForm`：同步返回兜底首帧（防系统加桌超时白屏），异步 `bindForm` 后 `formProvider.updateForm` 补真实帧
  - `onFormEvent`：处理卡片 `postCardAction({ action: 'message' })`，改 RDB 后直接 `updateForm` 局部刷新，不拉起主 App
  - `onUpdateForm`：响应定时刷新（`updateDuration: 1` = 30 分钟 + `scheduledUpdateTime: 00:10`），顺带触发跨日归零
- `entry/src/main/ets/widget/sdui/ThemePalette.ets`
  - 6 套预设主题色板（深紫、暖橙、浅灰、午夜蓝、森林绿、奶油白），前景/轨道/按钮文字色端侧写死保证对比度
  - `toBindingPayload(dsl)`：把 DSL 拍平为纯 `string/number` 字段供 `formBindingData` 下发
- `entry/src/main/ets/widget/sdui/SduiTemplates.ets`
  - `RingCounterCard`（2×2）、`QuickMetricCard`（2×2）、`TrendBarsCard`（2×4）、`BriefInsightCard`（2×4）
  - `WidgetSduiRenderer` 根据 `template` 字段分发渲染，背景统一走主题渐变
- 卡片入口：`widget/pages/WidgetCard2x2.ets`、`WidgetCard2x4.ets`（`@Entry(localStorage)` + `@LocalStorageProp`）

## 一键加桌实测（已封装官方 AddFormMenuItem）
- 首页 `Index.ets` 预置了方案原版 JSON（`w_pages_001` / `Pages read` / `plum_glass` / `current: 14` → `target: 50` / `unit: "页"`）。
- 页面内可直接修改 JSON（例如改成 `"template": "trend_bars"`、`"size": "2x4"`）→ 点「校验并保存到 RDB」→ 出现官方系统加桌按钮（`widget/components/PinToDesktopButton.ets`）→ 点击确认直接上屏。
- 加桌 Want 中透传 `widget_id` 以及系统要求的 `ohos.extra.param.key.form_name` / `form_dimension` / `module_name`。
- 上屏后点击 2×2 右下角 `+`（或 2×4 的「+1 记录」）：
  1. `postCardAction` 发送 `message` 事件
  2. `PinCardFormAbility.onFormEvent` 收到后调 `WidgetRepository.applyActionByFormId` 改 RDB（`14 → 15`）
  3. `formProvider.updateForm(formId, bindingData)` 推送新字段
  4. 卡片入口 `@LocalStorageProp` 监听到变化，触发 `WidgetSduiRenderer` 局部刷新，主 App 全程不启动

## 构建验证记录
- `hvigor assembleHap` 已通过（无编译错误）。
- 解包 HAP 已确认：`module.json` 含 `PinCardFormAbility(type=form)`、`resources/base/profile/form_config.json` 已打入、卡片专用字节码 `ets/widgets.abc` 与 `ets/widget/component_collection.json` 均已生成，`form_config.src` 路径与两个卡片入口一致。

## 关键协议

### 1. 加桌时绑定指定 widget
主 App 调用系统加桌能力时在 `want` 中附带业务参数（`PinCardFormAbility` 会自动解析）：
```
widget_id: "w_demo_water"   // 不传时回退到 demo_ring_counter / demo_trend_bars
```
系统会透传 `ohos.extra.param.key.form_identity`（即 formId）和 `ohos.extra.param.key.form_name`。

### 2. 卡片点击消息
```ts
postCardAction(this, {
  action: 'message',
  params: { action: 'increment', step: 1 } // 也支持 'refresh' / 'toggle_done'
});
```
`onFormEvent` 同时兼容平铺参数和 `{ params: {...} }` 嵌套两种解析。

### 3. 本地快速验证
1. 安装运行主 App，首页会自动写入 `demo_ring_counter` / `demo_trend_bars` 演示数据，也可点按钮写入其他模板样例。
2. 桌面长按 PinCard 图标 → 卡片 → 添加「PinCard 小组件」(2×2) 或「PinCard 趋势与洞察」(2×4)。
3. 点击 2×2 的 `+` 或 2×4 的「+1 记录」，观察桌面数字不拉起 App 直接增长。

## 下一步接入点
- LLM 生成卡片落库：拿到 LLM JSON 字符串后调用 `normalizeWidgetDsl(json, newId)` → `repo.saveWidget(dsl)`，随后在卡片预览页展示并引导加桌（传入对应 `widget_id`）。
- 步数/天气数据源：在 `applyActionByFormId` 的 `refresh` 分支或 `onUpdateForm` 中拉取 Health Service Kit / 天气 API 更新 `data.current` 与 `trendValues`。
- 数据库多实例性能：当前 `+1` 为「读-改-写」流程，MVP 单用户点击频率下足够；后续若要严格防连点竞态，可给 `widgets` 增加独立 `current_value` 列用 `current_value = current_value + ?` 原子自增。

## 审查修复记录（2026-12-23）
- **加桌绑定链路**：业务 `widget_id` 改走官方 `formInfo.FormParam.PARAM_FORM_CUSTOMIZE_KEY`（裸 key 不保证透传），`onAddForm` 双格式解析；`AddFormMenuItem` 移入 `bindMenu` 的 `MenuItem` 容器；首帧 `formBindingData` 使用真实 DSL；`componentId` 指向真实预览容器。
- **尺寸强匹配**：`onAddForm` 按 `form_dimension` 归一化模板，2x2 容器不再承载 2x4 模板。
- **并发与一致性**：`+1`/打卡走 RDB 事务，FormAbility 按 formId 串行化事件队列，并维护 formId→widgetId 进程内内存映射兜底异步落库窗口期；`removeForm` 回写 `on_screen`。
- **N+1 消除**：`listWidgets` 单条 SQL；新增 `listOnScreenIds`；`CardsTab` 不再逐卡 `getBoundFormIds`，去掉 `onVisibleAreaChange` 改 `@Watch('active')`。
- **配置**：`form_config` 刷新策略二选一（`scheduledUpdateTime: 00:00`，删除 `updateDuration`），去掉 `designWidth`/`autoDesignWidth` 冲突。
- **LLM 客户端**：HTTP 状态码只取自 `requestInStream` Promise（`headersReceive` 不含状态码），4xx/5xx 与 `{"error":...}` 均透出到 UI；`tool_call_id` 统一归一化；90s 墙钟改空闲看门狗 + 300s 硬上限；`settled` 后停止处理后续 SSE 行；tools 只解析一次。
- **UI 状态**：三个 Tab 改 `visibility` 切换（切 Tab 不丢对话历史与 Key）；`ThinkingParticles.onReady` 先清旧定时器；`BotCharacter` 加 `@Watch` 重绘；`RoutinesTab` Toggle 用回调值回写；`ChatTab` 接入设置面板入口、Cancel 真正中断生成、移除死 Builder；`Index` 移除死状态。
- **权限**：`health` 不再映射到未声明的 ACL 权限；`requestFromUser` 返回真正新授予的列表，UI 据此区分文案。
- **模拟引擎**：新建意图优先于打卡/换色；换色需带修改动词；打卡必须带量词；支持撤销（负数）与中文数字；`跑步` 不再误判为步数数据源。
- **单测**：5/5 通过（新增意图优先级/撤销/中文数字/数据源边界用例）。

## 模拟器真机实测记录（HarmonyOS 7.0 / API 26 模拟器，hdc 直装 debug HAP）

### 已验证通过的链路
- **App 内生成与持久化**：对话生成卡片 → `normalizeWidgetDsl` 校验 → RDB 落库 → 对话流显示 `Make widget` 动作行 → 点击弹出「Your widget」半屏预览。
- **桌面卡片上屏与静默交互**：通过桌面长按图标 →「卡片」→ 卡片图库添加到桌面：
  - 2×2 圆环卡：桌面点右下角 `+` 直接 `updateForm`，不拉起主 App，数值与圆环同步变化。
  - 防连点并发测试：0.76 秒内连续收到 5 次 `onFormEvent`，数值精确 +5（7→12），零丢失（串行队列 + 事务生效）。
  - 2×4 趋势卡：桌面显示 7 天柱状图 + `+1 记录` 按钮，点击后数值 4→7 精确刷新。
  - 反向同步（App → 桌面）：在主 App 对话里说「刚喝了一杯」，工具执行器 `pushToAllBoundForms` 把桌面卡片从 12 刷新到 13，即使随后杀掉主 App 进程桌面仍保持 13。
- **接入本地 LLM（magpie / group/auto）**：
  - 模拟器直连宿主机的 `hdc rport tcp:3425 tcp:3425` 反向端口转发即可让模拟器通过 `http://127.0.0.1:3425/v1` 访问只监听 loopback 的本地模型。
  - 对话页右上角 `Demo` 徽标 → 切到「在线」→ 点「使用本机测试模型」一键填入。
  - 实测：reasoning 阶段 1 秒内切入粒子 Thinking（`Thinking it through`）→ `create_widget` 落库出卡 → 模型自然语言回复；后续「换个暖橙色」自动作用于聚焦卡调用 `update_widget`，保留进度。

### 真机测试中发现并已修复的问题
1. 标题提取正则「帮我做个喝水卡片」匹配到「帮我做」导致标题变成「个喝水」→ 调整正则分支优先级并清洗助词前缀。
2. `AddFormMenuItem` 截图目标组件设了 `Visibility.None` 导致 `componentSnapshot.get` 报错 `100001` 直接中止加桌 → 截图 id 绑定到可见的大卡片预览容器上。
3. `Widgets` Tab 用 `WaterFlow` 时 `FlowItem` 宽度未自撑导致 2 列卡片互相重叠 → 改为 `Grid`（等比方形缩略）。
4. `AddFormMenuItem` 首帧/快照颜色：`ThemePalette` 的 `buttonBg` 与 `gradientForPreset` 被残留默认紫 accent 污染（橙粉渐变/紫粉按钮）→ `accent` 只作点缀，不覆盖背景渐变与按钮色。
5. `WidgetCard2x2` / `WidgetCard2x4` 入口组件加入**容器尺寸模板白名单**（防止绑定到异尺寸已有卡时把 2×2 模板渲染进 2×4 卡片）；`bindForm` 无 `widgetId` 时优先匹配同尺寸已有卡。
6. 输入框在键盘收起后缺少发送入口 → 输入有内容时右侧显示黑色 `↑` 发送圆钮。
7. 打卡对话误显示 `Make widget` 动作行 → 仅新建/微调显示卡片入口，打卡只保留文字确认。

### 已知环境限制（非 App 问题）
- **App 内一键加桌弹窗在这台 HarmonyOS 7 模拟器上系统侧失败**：日志显示系统 `form_publish_adapter` 先查 Dialog 服务未命中（`DSM141 not find`），回退硬编码查询 `com.ohos.sceneboard` 的 **`entry`** 模块 `MainAbility`；但本机 `sceneboard` 的 `MainAbility` 实际在 **`phone_sceneboard`** 模块下且 `action.form.publish` 仅声明 `entity.system.home` 缺 `entity.system.default`，导致 `StartAbility` 失败。属该模拟器系统镜像配置问题（任何 App 的 `AddFormMenuItem` 都走不通），真机或后续系统版本需复核；桌面长按图标添加卡片路径不受影响。
