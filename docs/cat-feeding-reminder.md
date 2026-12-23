# 场景方案与实测：猫咪喂食提醒卡片

已在 HarmonyOS 7 模拟器中实测跑通（单测 6/6 通过）。

## 1. 如何设计合适的猫咪卡片
- 采用 `ring_counter`（2×2）承载「今日已喂 `current` / 目标 `target` 顿」，扩展 DSL `data` 字段：
  - `feedTimes: string[]`（饭点时间表，如 `["08:00","12:00","18:00"]`）
  - `nextTriggerAt: number`（下次喂食毫秒时间戳）
  - `reminderIds: number[]`（代理提醒 ID）
- `bot_id` 新增 `"bot_cat"`（角色名「喵呜」）。卡片布局：上方标题 + `下顿 1h45m 后` 倒计时，中间左侧 Canvas 猫咪画像（带小粮碗）、右侧大字顿数，底部 `+` 按钮表示「喂一顿」。
- 桌面点 `+` 喂一顿后，直接更新 RDB 并把 `nextTriggerAt` 推进到下一个饭点，重新计算剩余时间文本下发，无需拉起 App。

## 2. AI 能生成 SVG 或 Canvas 画猫咪卡吗？（查证结论）
- **不能直接让 LLM 吐 SVG 字符串用 `Image` 渲染**：SDK `image.d.ts` 明确写着 `The Image component does not support loading SVG images in Base64 string format`——`Image` 不支持 base64 编码的 SVG；只有本地静态 `media/*.svg` 资源或 `PixelMap` 支持。
- **Canvas 在桌面卡片里是支持的**：SDK 标注 `@form [since 9]`（本次已在模拟器桌面卡片上实测绘制成功）。
- **推荐架构：LLM 出语义参数，端侧用 Canvas/SVG 部件渲染（Procedural Renderer）**：
  - 不让 LLM 凭空写 SVG `<path>` 坐标（几何崩坏率高、风格不稳定、卡片内执行任意绘制代码也有性能与安全风险）。
  - 端侧实现 `design/CatPortrait.ets`：AI 只需给出毛色、花纹、是否到饭点（`hungry`）等参数，端侧绘制圆耳、虎斑、眼睛（圆眼期待 / 眯眼满足）、胡须、粮碗。App 预览与桌面卡片共用同一组件，表现一致。
  - 若未来要支持 AI 生成的复杂 SVG 插画：在**主 App 进程**把 SVG 光栅化为 PNG/PixelMap（通过 `image.createImageSource` 或 Web 离屏转换）落到本地缓存文件，卡片里用 `Image(fileUri)` 读文件，既绕开 base64 SVG 限制，又不占用卡片每次刷新时的绘制性能。

## 3. 如何接入手机系统提醒服务？（实测踩坑重点）
### 首选方案：`reminderAgentManager`（后台代理提醒）
- **权限**：`ohos.permission.PUBLISH_AGENT_REMINDER` 是 `system_grant` + `normal`（声明在 `module.json5` 即自动授予，无弹窗）。
- **关键前置条件**：必须开启系统**通知权限**，否则抛 `1700001 - Notification is not enabled`。开启需 `notificationManager.requestEnableNotification(UIAbilityContext)`（只能在 UIAbility 上下文弹窗，Form 卡片扩展里弹不了）。
- **提醒类型**：
  - 每日定点规律喂食：`ReminderRequestCalendar`（`reminderType: REMINDER_TYPE_CALENDAR`，`daysOfWeek: [1..7]`），`dateTime` 必须是**下一次未来的触发时间**（不要传今天已过去的时刻）。
  - 一次性倒计时提醒：`ReminderRequestTimer`（`reminderType: REMINDER_TYPE_TIMER`，`triggerTimeInSeconds: 秒`）。
- **实测遇到的重大平台限制**：在这台 HarmonyOS 7 模拟器上（未签名 debug 包、未申请白名单），系统里 `getAllValidReminders()` 返回 `count = 0`，但**日历型和倒计时型 `publishReminder` 全部返回 `1700002 - The number of reminders exceeds the limit`**（不是 `201` 权限拒绝，权限检查是过的）。
  - 结论：`reminderAgentManager` 服务端有**配额白名单管控**，非白名单应用配额上限被设为 0，错误文案“exceeds the limit”具有误导性。正式商用需在 AGC 申请代理提醒白名单/配额。

### 自动降级方案（已在代码中实现并实测成功）：Calendar Kit 日历事件提醒
- **权限**：`ohos.permission.WRITE_CALENDAR` 是**普通 `normal` 级 `user_grant` 权限**，`module.json5` 声明后弹窗用户同意即可，**不需要任何白名单**。（注意 API 21+ 的 `WRITE_WHOLE_CALENDAR` 是 `system_basic` 级，普通应用不用它。）
- **关键细节**：普通三方应用**不能用 `cm.getCalendar()` 无参获取系统默认日历**（会报 `201 GetCalendar error`），必须传入自己的本地日历账户 `getCalendar({ name: 'PinCardCatReminder', type: CalendarType.LOCAL, displayName: 'PinCard 猫咪提醒' })`（不存在时 `getCalendar` 会自动创建，或 `createCalendar` 兜底）。
- **写入参数**：`Event` 设 `startTime`（下一次喂食毫秒时间戳）、`endTime`（+15 分钟）、`recurrenceRule: { recurrenceFrequency: RecurrenceFrequency.DAILY }` 每天重复、`reminderTime: [0]`（0 分钟前 = 准点提醒）。
- **触发方**：由系统「日历」App 到点弹通知提醒用户，不依赖我们的 App 进程存活，也不要求代理提醒白名单。

## 4. 倒计时如何实现？
分层处理，**绝不用定时器轮询刷新卡片走秒**（卡片定时刷新最快 30 分钟且每日有配额限制，高频刷新会被系统限流）：
- **提醒触发**：交给上面「代理提醒 / 系统日历」负责，系统级可靠。
- **桌面卡片上的倒计时显示**：**每次有事件刷新时计算剩余文本**（如 `1h45m 后`）随 `updateForm` 下发（`toBindingPayload` 里的 `nextTriggerText`）。优点是零漂移、零配额消耗；缺点是没有秒级跳动。
- **如果要卡片里显示秒级跳动的倒计时数字**：SDK 确认卡片支持 `TextTimer`（`@form [since 10]`），`TextTimerOptions` 的 `isCountDown: true` 和 `count`（单位毫秒，**最大 24 小时 86400000ms，超过会回退默认 60 秒**）都有 `@form`。
  - **但要注意 SDK 注释的坑**：组件不可见（锁屏 / 进后台）时绘制暂停，`count` 是按流逝时间本地递减的，切回桌面会产生偏差。
  - 若用 `TextTimer` 做卡片倒计时，应在每次收到 `updateForm` 时把 `count` 设为 `nextTriggerAt - Date.now()` 并用 `TextTimerController` 重新 `reset()` + `start()` 对齐；跨天超过 24h 时降级显示时刻（如“明天 08:00”）。
- **App 内详情页倒计时**：直接用 `TextTimer({ isCountDown: true, count: remainMs, controller })` 做秒级倒计时即可，主 App 无刷新配额限制。

## 实测中顺手修掉的 Bug
- Prompt 工具 JSON 字符串内转义引号 `\"` 在模板字符串中被吞，导致 `buildOpenAiTools()` JSON 解析直接抛错（改为单引号/中文表述，单测拦截）。
- Mock 提取时间拼接成 `"088:000"`（补零函数修正）。
- `WidgetPreview` 预览块重复插入猫咪 Row 导致出现两只猫（重写干净的 if/else 分支）。
- Mock 话术与实际提醒结果不一致（改为读取工具真实 `statusHint` 生成回复）。

## 核心文件
- `entry/src/main/ets/pet/CatReminderService.ets`：双引擎提醒 + `computeNextFeedAt` / `formatRemainText` 纯函数
- `entry/src/main/ets/design/CatPortrait.ets`：Canvas 猫咪部件渲染器（`@form` 兼容）
- `entry/src/main/ets/widget/sdui/SduiTemplates.ets`：`RingCounterCard` 的 `bot_cat` 专属版式
