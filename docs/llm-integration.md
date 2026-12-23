# PinCard LLM 层接入说明（Tool Calling + 流式）

已通过 `assembleHap` 编译及 3 个本地单元测试（`hvigor test`，3/3 Pass）。

## 目录
- `ai/prompt/WidgetPromptAndTools.ets`
  - `buildSystemPrompt(ctx)`：动态注入活跃 Bot、人设、已授权权限、聚焦 `focusedWidget_id`、RDB 精简摘要（`widget_id/title/template/current/target`）。
  - 相比原始草稿的调整：
    1. 去掉文案中残留的 `iPhone/鸿蒙风格`，收敛为鸿蒙桌面卡片。
    2. `theme_preset` 枚举统一为端侧真实 6 套色板：`plum_glass / warm_orange / minimal_gray / midnight_blue / forest_green / cream_white`；端侧 `normalizePreset` 仍兼容旧别名 `sunset_orange` / `minimal_mist`。
  - `buildOpenAiTools()`：4 个标准 OpenAI tools（`create_widget`、`update_widget`、`log_widget_progress`、`request_system_permission`）。
- `ai/tools/ToolCallExecutor.ets`
  - `create_widget`：先检查 `data_source` 对应权限，未授权自动改发权限卡；否则走 `normalizeWidgetDsl` 统一兜底校验后落 RDB。
  - `update_widget`：只把非空字段组装为 `WidgetPatch` 增量合并（`current` 永不重置），并通过 `repo.getBoundFormIds()` 对所有已上屏的同 `widget_id` 实例调 `formProvider.updateForm`。
  - `log_widget_progress`：支持 `increment`（可为负数撤销）与 `set`，结果同步刷桌面。
  - `request_system_permission`：返回 `PermissionCardData`，由聊天流渲染原生授权卡片。
- `ai/permission/SystemPermissionGateway.ets`
  - 逻辑权限（`health / calendar / location`）与系统权限映射、查询（`checkAccessTokenSync`）及申请（`requestPermissionsFromUser`）。
  - `module.json5` 已声明 `INTERNET`、`READ_CALENDAR`、`APPROXIMATELY_LOCATION`、`LOCATION`。`health` 未写进 manifest（避免 ACL 权限无白名单导致安装失败），正式接步数时走 Health Service Kit 的数据范围授权流程。
- `ai/llm/OpenAiToolClient.ets`
  - 基于 `http.requestInStream` 的 SSE 流式解析（用 `dataEnd` 事件判定流结束，而非请求 Promise resolve；兼容网关强制返回非流式 JSON 的情况）。
  - Tool Call 首个增量分片到达（JSON 尚未闭合）立即回调 `onToolCallStart` → 页面切入 Thinking 提示（后续可替换为 ArkUI Canvas 粒子动效）。
  - 多轮工具循环（上限 4 轮）：模型流式输出 tool_calls → 本地执行 → 以 `role: 'tool'` + `tool_call_id` 回喂 → 拿到模型最终 1–2 句自然语言回复。

## 在 App 内实测（首页「AI 对话」Tab）
在输入框上方配置 Base URL / API Key / Model（API Key 仅保存在页面内存，不写 RDB 也不打日志）：

| 厂商 | Base URL | Model 示例 |
|---|---|---|
| DeepSeek | `https://api.deepseek.com/v1` | `deepseek-chat` |
| 通义千问（兼容模式） | `https://dashscope.aliyuncs.com/compatible-mode/v1` | `qwen-plus` |
| Gemini（OpenAI 兼容端点） | `https://generativelanguage.googleapis.com/v1beta/openai` | `gemini-2.0-flash` |
| OpenAI | `https://api.openai.com/v1` | `gpt-4o-mini` |

底部已预置 4 个快捷意图胶囊：「做个喝水卡片」「换个暖橙色」「刚喝了一杯」「做个一周阅读趋势」。
生成的卡片会出现在对话流中并附带一键加桌按钮；已上屏的卡再执行“换色 / 改目标 / 打卡”时会直接刷新桌面，无需重新加桌。
