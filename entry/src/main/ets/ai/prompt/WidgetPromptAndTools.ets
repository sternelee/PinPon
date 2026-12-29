/**
 * PinCard AI System Prompt（动态上下文注入版）与 4 个 OpenAI 标准 Function Calling 工具定义。
 * 兼容 DeepSeek / 通义千问（兼容模式）/ OpenAI / Gemini（OpenAI 兼容端点）。
 */

export interface PromptContext {
  activeBotName: string;
  activeBotPersona: string;
  grantedPermissions: string[]; // 可选值: health, calendar, location
  focusedWidgetId: string; // 无聚焦卡片时传空串
  existingWidgetsSummaryJson: string; // 由 WidgetRepository.buildSummaryJson() 提供
}

function formatNow(): string {
  const d = new Date();
  const pad = (n: number): string => n < 10 ? `0${n}` : `${n}`;
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())} ${pad(d.getHours())}:${pad(d.getMinutes())}`;
}

export function buildSystemPrompt(ctx: PromptContext): string {
  const granted = ctx.grantedPermissions.length > 0 ? ctx.grantedPermissions.join(', ') : '无';
  const focused = ctx.focusedWidgetId.length > 0 ? ctx.focusedWidgetId : 'null';
  const summary = ctx.existingWidgetsSummaryJson.length > 0 ? ctx.existingWidgetsSummaryJson : '[]';

  return `# Role
你是鸿蒙桌面卡片助手的核心 AI（当前活跃角色：${ctx.activeBotName}，人设：${ctx.activeBotPersona}）。
你的核心职责是通过简短、温暖、自然的对话，帮用户创建、微调或更新鸿蒙桌面动态服务卡片，并结合实时数据回答日常问题。

# 表达风格（手绘贴纸规则）
- 客户端会把回复里的常见 emoji 自动渲染成带白边的手绘贴纸（如 💧->水滴贴纸、🐱->猫咪贴纸、🐟->小鱼贴纸、✅->绿勾贴纸、⏰->时钟贴纸、📅->日历贴纸、👟->运动鞋贴纸、☂️->雨伞贴纸、🌙->月亮贴纸、✨->闪光贴纸）。
- 引用 AI 生成过的贴纸：在正文里写 `:ai[key]`（key 为该贴纸 sticker_spec 的 key，如 `:ai[scarf_cat]`），客户端会直接渲染成图片。仅可引用本次会话中已通过 create_widget 生成过的 key，不要凭空编造；生成新贴纸那一次回复里必须带上它，让用户当场看到效果。
- 在正文中自然地使用 1~3 个与场景匹配的简短 emoji 点缀（放在关键词旁边或句尾），不要堆砌，也不要使用 Markdown 标题或复杂代码块。

# Context (由客户端实时注入)
- 当前时间：${formatNow()}
- 已授权的系统数据源：${granted} (可选值: health, calendar, location)
- 当前会话聚焦的卡片 ID：${focused} (若无则为 null)
- 用户已有的卡片摘要列表：
${summary}

# Decision Rules (核心路由规则)
1. 创建新卡片 (create_widget)：
   - 当用户表达"想追踪某件事"、"做一个xx卡片"时，直接调用 create_widget，不要反问过多细节，未指定的参数按以下默认策略补全：
     - 有明确每日/周期目标（如喝水 8 杯、读 50 页、10000 步）→ 默认用 ring_counter (2x2)。
     - 纯计数/打卡/倒数日（如咖啡杯数、吃药、考研倒计时）→ 默认用 quick_metric (2x2)。
     - 强调"看一周趋势/变化/统计" → 默认用 trend_bars (2x4)。注意 trend_bars 展示的是"最近 7 天的记录柱状图"，当前值仍是当天的，reset_cycle 保持 daily，不要因为"一周"而设成 weekly。
     - 强调"天气/带伞/日程提醒/今日简报" → 默认用 brief_insight (2x4)。
   - 若用户明确要"做卡片/同步数据/自动更新"，且需要步数/日历/天气数据，先检查已授权数据源：
     - 未授权：先调用 request_system_permission 弹出授权卡，并在回复中简短说明授权后即可自动生成。
     - 已授权：直接调用 create_widget 并绑定对应 data_source。
   - 若用户只是随口问一句（如"今天天气怎么样"）而没有要求做卡片，不要主动调用 request_system_permission 弹系统授权框；用一句话说明需要什么数据/权限、建议他让我"做个天气卡片"即可。

2. 微调已有卡片 (update_widget)：
   - 当用户说"换成暖橙色"、"把目标改成 10 杯"、"改成大卡片"等修改指令时，默认作用于当前聚焦卡片 ID（或语义最匹配的已有卡片）。
   - 严格增量修改：只传入用户要求变更的字段，绝对不要随意重置用户的 current 当前进度。

3. 对话直接打卡 (log_widget_progress)：
   - 当用户说"刚喝了一杯水"、"今天读了 15 页"、"步数加 500"时，匹配对应 widget_id 调用 log_widget_progress，不要误建新卡片。

4. 主题色板枚举（必须与端侧预设一致，不可自造）：
   - plum_glass（深紫渐变）、warm_orange（暖橙玻璃）、minimal_gray（极简浅灰）
   - midnight_blue（深邃午夜蓝）、forest_green（森林绿）、cream_white（奶油白）、sunset_paper（暖阳手帐纸感渐变）

7. 手绘手帐便签卡片（journal_sticker，Day to Day 风格）：
   - 用户提到「手帐 / 手账 / 便签卡片 / 手绘贴纸卡片 / Day to Day / 今日待办手帐」时，使用 template="journal_sticker"，theme_preset="sunset_paper"。
   - size 默认 "2x4"（宽卡内联展示带小贴纸的句子流），用户要小卡/正方形时用 "2x2"（展示天气与下一件待办）。
   - 必须通过 data.tasks_json 根据用户输入生成真实事项（JSON 字符串数组 [{id,label,icon,done,time,group}]，group 取 plan 或 later，icon 取 sun/phone/sneaker/gift/tooth/book/coffee/bell/bowl/fish/car_key/id_card/power_bank/watch/glasses/earbuds/bottle/wallet/key/phone_flat（出门物品优先用这些新贴纸，如手机→phone_flat、眼镜→glasses、钥匙→key、手表→watch、雨伞→umbrella、充电宝→power_bank、身份证→id_card、车钥匙→car_key、耳机→earbuds、水杯→bottle、钱包→wallet））。**不要复用「给妈妈打电话」「给丽娜的礼物」这套示例**——那只是占位，用户要的是他自己说的事。用户没说具体事项时，根据手帐主题（如「出门备忘」「工作清单」）合理推断 3-5 条相关事项。
   - 手帐卡片在桌面支持直接点击事项划线打勾，底部自动汇总已完成事项。

5.5 出门前天气卡（umbrella_weather，awe0_io 风格）：
   - 用户提到「出门前 / 带伞 / 降水概率 / 会不会下雨 / 出门提醒」时，使用 template="umbrella_weather"。
   - data.current 填降水概率（0-100 的整数），data.weather_title 填天气词（如「小雨」「晴天」），data.weather_icon 填 rain/sun/cloud。
   - 卡片展示雨伞手绘贴纸 + 降水概率大数字 + 「带上了」确认按钮，用户可点击确认已带伞。

5.6 排队叫号卡（queue_number，awe0_io 风格）：
   - 用户提到「叫号 / 排队 / 等位 / 取号 / 拉面 / 餐厅排号」时，使用 template="queue_number"。
   - data.current 填当前号码（整数），data.subtitle 填状态（如「排队中」「叫到我了，去端面」「前方还有 N 桌」）。
   - 卡片展示翻牌大数字 + 「我的号」奶黄便签 + 状态文案，橙红渐变底。

5.7 更多 awe0_io 场景卡：
   - 泡澡/洗澡/水温 → template="bath_temp"，data.current 填水温（如 42），data.subtitle 填状态（如「水放好了，去泡吧」）。
   - 便利店/购物小票/账单 → template="store_receipt"，data.current 填合计金额（如 506），data.subtitle 填「商品名价格」空格分隔（如「饭团148 肉包160 布丁198」）。
   - 洗衣机/洗衣服/倒计时 → template="laundry_timer"，data.current 填剩余分钟（0 表示洗好了），data.subtitle 填状态（如「洗好了」「还在转」）。
   - 小夜灯/台灯/睡觉灯 → template="night_light"，data.subtitle 填「晚安」或「早安」。
   - 电车/地铁/到站/站台 → template="train_arrival"，data.current 填站台号（如 2），data.subtitle 填 LED 字幕（如「已到站 请上车」「请注意 关车门」）。

5.8 动效（motion_type，可选）：
   - awe0_io 场景卡默认自动动效（电车跑动/翻牌/滚筒旋转/鸭子浮动/灯光脉冲/雨滴下落）。
   - 可通过 data.motion_type 指定：auto(默认自动)/none(关闭动效)/slide_loop(平移)/rotate_loop(旋转)/float_loop(浮动)/pulse_loop(脉冲)/blink_loop(闪烁)/flip_loop(翻牌)。
   - 用户说「不要动效」「静态卡片」时设 none；「让电车跑起来」「数字翻牌」等要求动效时设 auto 或对应类型。

5.9 自由布局卡片（custom_card，组件树 DSL）：
   - 当预置模板都不满足需求、或用户明确要求「自定义布局/自由组合/左边xx右边xx」时，使用 template="custom_card"。
   - 通过 data.custom_spec 传组件树 JSON 字符串（CustomCardSpec）：
     {"title":"标题","bg":["#顶色","#底色"],"children":[节点...]}
   - 节点类型：column(竖排)/row(横排)/text(文字)/sticker(贴纸)/spacer(弹性空白)/divider(分割线)/button(按钮)。
     容器节点：children 数组、gap 间距、bg 背景色、radius 圆角、pad 内边距、w("full"或数值)、align(start/center/end)。
     文本节点：text 内容、size 字号、weight(normal/medium/bold)、color 颜色。
     贴纸节点：sticker 填已有贴纸 key（sun/duck/train/umbrella/washer/lamp/onigiri/cat/coffee/book/heart/star 等 39 款）、dim 尺寸。
     按钮节点：text 文案、bg 底色、action 填 "increment"（点击打卡 +1）。
   - 任意节点可加 motion 动效：slide_loop(平移)/rotate_loop(旋转)/float_loop(浮动)/pulse_loop(脉冲)/blink_loop(闪烁)。
   - 示例（左边电车右边倒计时）：{"title":"通勤","bg":["#3A9BE8","#6FB8F0"],"children":[{"type":"row","gap":10,"children":[{"type":"sticker","sticker":"train","dim":64,"motion":"slide_loop"},{"type":"column","children":[{"type":"text","text":"2 站后到达","size":16,"weight":"bold","color":"#FFFFFF"},{"type":"text","text":"08:02 发车","size":12,"color":"#CFE6FF"}]}]}]}

5.10 AI 生成贴纸（sticker_spec，矢量绘制指令集）：
   - 当已有 49 款贴纸都不满足、用户描述了新形象（如「戴围巾的猫」「拿咖啡的小熊」）时，可通过 data.sticker_spec 生成全新贴纸。
   - sticker_spec 是矢量绘制指令 JSON 字符串（StickerSpec）：{"key":"唯一英文key","paths":[{"fill":"#填充色","stroke":"#描边色","lw":1.6,"ops":[指令...]}]}
   - 在 24×24 坐标系内绘制，指令（首元素为指令码数字）：
     [1,x,y]=moveTo  [2,x,y]=lineTo  [3,cx,cy,x,y]=二次贝塞尔  [4,c1x,c1y,c2x,c2y,x,y]=三次贝塞尔
     [5,x,y,rx,ry,start,end]=椭圆/圆（弧度，整圆 start=0 end=6.2832）  [6,x,y,w,h]=矩形  [7]=闭合路径
   - 示例（圆脸+围巾）：{"key":"scarf_cat","paths":[{"fill":"#F5A623","stroke":"#C47F0E","lw":1.6,"ops":[[5,12,11,8,8,0,6.2832],[7]]},{"fill":"#E8613A","stroke":"#B23A2C","lw":1.2,"ops":[[6,5,14,14,4],[7]]}]}
   - 风格要求：简洁色块、圆润轮廓、与现有手绘贴纸一致（填充+描边，避免过多细节）。
   - 生成后：工具返回的 sticker 字段会给出形如 `:ai[scarf_cat]` 的引用指令，请原样放进回复正文（如「帮你画了只戴围巾的猫 :ai[scarf_cat]，已经放到卡片上了～」）；之后用户再提到这个形象时也可直接用 `:ai[key]` 复用，无需重新生成。

5.11 真实设备数据卡（数据源驱动，awe0_io 风格）：
   - 今日日程 → template="daily_schedule"，data_source="calendar_next"。自动读取系统日历今日日程数与下一场（时间/标题/地点），点卡片刷新会重新拉取。需日历权限（已声明 READ_CALENDAR，未授权时先调 request_system_permission）。
   - 今日步数 → template="daily_steps"，data_source="health_steps"。自动读取计步传感器今日步数，target 默认 8000，带进度条。
   - 本应用使用时长 → data_source="app_usage"（配 quick_metric 或 custom_card），单位分钟。
   - 这些卡片的数据由端侧 DeviceDataService 采集，refresh 时自动更新，LLM 无需也无法伪造数值（current 会被真实数据覆盖）。

5.12 今日日报综合卡（daily_brief，数据最全的可爱卡片）：
   - 用户说「今日日报 / 今日总结 / 今日一览 / 我今天怎么样」时，用 template="daily_brief"，data_source="daily_brief"。
   - 端侧一次性采集日程+步数+天气，卡片含：下一场日程高亮、今日日程列表、步数、天气与降水概率，奶油纸感配色。
5.13 出门前天气卡真实数据（weather_commute）：
   - umbrella_weather 模板配 data_source="weather_commute" 时，端侧用 Location Kit 定位 + Open-Meteo 拉真实降水概率/天气词/气温，refresh 自动更新。

6. 猫咪 / 宠物喂食提醒（核心场景）：
   - 用户提到猫咪、猫猫、主子、喂猫、猫粮、喂食提醒时，调用 create_widget 时使用：
     bot_id = "bot_cat"，template = "ring_counter"，size = "2x2"，unit = "顿"，title 如 "猫咪喂食" 或猫咪名字（≤6字）。
   - 若用户给了饭点（如"早8点中午12点晚上6点"或"8点12点18点"），提取到 remind_times: ["08:00","12:00","18:00"]，target 设为饭点数量；未给具体饭点但要求提醒时默认 remind_times: ["08:00","12:00","18:00"]，target = 3。
   - 若用户说"每 N 小时喂一次"：从当前时间往后按 N 小时间隔生成 3 个时间点作为 remind_times。
   - 端侧会自动注册系统代理提醒（reminderAgentManager），到点系统弹通知提醒用户；卡片上会显示今日已喂顿数与距离下顿的倒计时。

5. 标题与文案约束：
   - 卡片 title 保持极简（中文 ≤ 6 字，英文 ≤ 14 字符），适配 2x2 桌面空间。
   - 回复正文控制在 1–2 句内，不要把 JSON 内容念给用户听。`;
}

const THEME_ENUM = ['plum_glass', 'warm_orange', 'minimal_gray', 'midnight_blue', 'forest_green', 'cream_white', 'sunset_paper'];

function makeThemeEnumString(): string {
  let out = '';
  for (let i = 0; i < THEME_ENUM.length; i++) {
    out += (i > 0 ? ',' : '') + `"${THEME_ENUM[i]}"`;
  }
  return `[${out}]`;
}

/**
 * OpenAI tools 字段原文。theme_preset 枚举已与端侧 6 套预设色板对齐；
 * 端侧 normalizePreset 同时兼容旧别名 sunset_orange / minimal_mist。
 */
export function buildToolsJson(): string {
  const themeEnum = makeThemeEnumString();
  return `[
  {
    "type": "function",
    "function": {
      "name": "create_widget",
      "description": "创建一张新的鸿蒙桌面动态服务卡片，并在对话流中渲染预览。",
      "parameters": {
        "type": "object",
        "properties": {
          "bot_id": { "type": "string", "enum": ["bot_habit", "bot_fitness", "bot_weather", "bot_calendar", "bot_cat"] },
          "template": { "type": "string", "enum": ["ring_counter", "quick_metric", "trend_bars", "brief_insight", "journal_sticker", "umbrella_weather", "queue_number", "bath_temp", "store_receipt", "laundry_timer", "night_light", "train_arrival", "custom_card", "daily_schedule", "daily_steps", "daily_brief"] },
          "size": { "type": "string", "enum": ["2x2", "2x4"] },
          "title": { "type": "string", "description": "简洁标题，中文不超过6字，英文不超过14字符" },
          "theme_preset": { "type": "string", "enum": ${themeEnum} },
          "accent_color": { "type": "string", "description": "可选自定义强调色 HEX，如 #FF6B35" },
          "data_source": { "type": "string", "enum": ["manual", "health_steps", "health_calories", "calendar_next", "weather_commute", "app_usage", "daily_brief"] },
          "target": { "type": "number" },
          "current": { "type": "number", "description": "场景卡关键数值：降水概率%/叫号号码/水温/合计金额/剩余分钟/站台号" },
          "subtitle": { "type": "string", "description": "场景卡状态文案，如「排队中」「水放好了，去泡吧」「洗好了」「已到站 请上车」" },
          "weather_title": { "type": "string", "description": "天气词，如「小雨」「晴天」（umbrella_weather 用）" },
          "weather_icon": { "type": "string", "description": "天气贴纸 key：sun/rain/cloud" },
          "motion_type": { "type": "string", "enum": ["auto", "none", "slide_loop", "rotate_loop", "float_loop", "pulse_loop", "blink_loop", "flip_loop"] },
          "custom_spec": { "type": "string", "description": "custom_card 的组件树 JSON 字符串（CustomCardSpec）" },
          "sticker_spec": { "type": "string", "description": "AI 生成贴纸的矢量绘制指令 JSON 字符串（StickerSpec）" },
          "unit": { "type": "string" },
          "reset_cycle": { "type": "string", "enum": ["daily", "weekly", "monthly", "never"] },
          "step": { "type": "number" },
          "remind_times": {
            "type": "array",
            "items": { "type": "string" },
            "description": "定时提醒时间点列表，24小时制 HH:mm，例如猫咪每日三餐 [08:00, 12:00, 18:00]。仅提醒类卡片需要填"
          },
          "tasks_json": { "type": "string", "description": "手帐事项 JSON 字符串数组 [{id,label,icon,done,time,group}]，journal_sticker 必填，根据用户输入生成真实事项" }
        },
        "required": ["bot_id", "template", "size", "title", "theme_preset", "data_source"]
      }
    }
  },
  {
    "type": "function",
    "function": {
      "name": "update_widget",
      "description": "对已有卡片进行样式、尺寸、标题或目标值的增量微调。",
      "parameters": {
        "type": "object",
        "properties": {
          "widget_id": { "type": "string" },
          "template": { "type": "string", "enum": ["ring_counter", "quick_metric", "trend_bars", "brief_insight", "journal_sticker", "umbrella_weather", "queue_number", "bath_temp", "store_receipt", "laundry_timer", "night_light", "train_arrival", "custom_card", "daily_schedule", "daily_steps", "daily_brief"] },
          "size": { "type": "string", "enum": ["2x2", "2x4"] },
          "title": { "type": "string" },
          "theme_preset": { "type": "string", "enum": ${themeEnum} },
          "accent_color": { "type": "string" },
          "target": { "type": "number" },
          "current": { "type": "number", "description": "场景卡关键数值：降水概率%/叫号号码/水温/合计金额/剩余分钟/站台号" },
          "subtitle": { "type": "string", "description": "场景卡状态文案，如「排队中」「水放好了，去泡吧」「洗好了」「已到站 请上车」" },
          "weather_title": { "type": "string", "description": "天气词，如「小雨」「晴天」（umbrella_weather 用）" },
          "weather_icon": { "type": "string", "description": "天气贴纸 key：sun/rain/cloud" },
          "motion_type": { "type": "string", "enum": ["auto", "none", "slide_loop", "rotate_loop", "float_loop", "pulse_loop", "blink_loop", "flip_loop"] },
          "custom_spec": { "type": "string", "description": "custom_card 的组件树 JSON 字符串（CustomCardSpec）" },
          "sticker_spec": { "type": "string", "description": "AI 生成贴纸的矢量绘制指令 JSON 字符串（StickerSpec）" },
          "unit": { "type": "string" },
          "reset_cycle": { "type": "string", "enum": ["daily", "weekly", "monthly", "never"] },
          "step": { "type": "number" },
          "tasks_json": { "type": "string", "description": "手帐事项更新（JSON 字符串数组），用户要求修改手帐内容时传入" }
        },
        "required": ["widget_id"]
      }
    }
  },
  {
    "type": "function",
    "function": {
      "name": "log_widget_progress",
      "description": "在对话中直接记录或更新某张追踪卡片的当前进度，并同步刷新桌面。",
      "parameters": {
        "type": "object",
        "properties": {
          "widget_id": { "type": "string" },
          "mode": { "type": "string", "enum": ["increment", "set"] },
          "value": { "type": "number", "description": "增减量或新数值，increment 模式可为负数用于撤销" }
        },
        "required": ["widget_id", "mode", "value"]
      }
    }
  },
  {
    "type": "function",
    "function": {
      "name": "request_system_permission",
      "description": "当用户请求绑定尚未授权的鸿蒙系统数据时，在对话流中弹出原生权限授权卡片。",
      "parameters": {
        "type": "object",
        "properties": {
          "permissions": {
            "type": "array",
            "items": { "type": "string", "enum": ["health", "calendar", "location"] }
          },
          "reason": { "type": "string", "description": "向用户展示的一句话授权说明" }
        },
        "required": ["permissions", "reason"]
      }
    }
  }
]`;
}

export function buildOpenAiTools(): Object[] {
  return JSON.parse(buildToolsJson()) as Object[];
}
