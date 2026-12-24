import { createDefaultWidget, normalizeWidgetDsl, WidgetDsl, WidgetTemplate } from '../widget/model/WidgetDsl';

/**
 * 模拟数据模式：不依赖任何 LLM Key，用本地规则引擎模拟 Tool Calling 全流程。
 * 用于 UI/UX 打磨、演示与 computer-use 自动化测试。
 */

export class MockToolStep {
  delayMs: number = 0;
  toolName: string = '';
  argsJson: string = '';
}

export class MockPlan {
  reply: string = '';
  steps: MockToolStep[] = [];
}

const THEME_BY_KEYWORD: Record<string, string> = {
  '暖橙': 'warm_orange',
  '橙色': 'warm_orange',
  '午夜': 'midnight_blue',
  '蓝': 'midnight_blue',
  '森林': 'forest_green',
  '绿': 'forest_green',
  '奶油': 'cream_white',
  '白': 'cream_white',
  '灰': 'minimal_gray',
  '紫': 'plum_glass'
};

const TARGET_RE = /(\d+)\s*(杯|页|步|次|分钟|小时|天|公里|km|个|本)/;
// 打卡量：显式数字（可带负号撤销）或中文数字 + 量词
const LOG_VALUE_RE = /(-?\d+|[零一两二三四五六七八九十])\s*(杯|页|步|次|分钟|小时|公里|km|个|本)/;
const CN_NUM: Record<string, number> = {
  '零': 0, '一': 1, '两': 2, '二': 2, '三': 3, '四': 4, '五': 5, '六': 6, '七': 7, '八': 8, '九': 9, '十': 10
};
const TITLE_RE = /(?:帮我做个|帮我做|做个|做一个|做了个|来个|创建|生成)([^，。,.\s的]{1,8}?)卡片/;

function pickTheme(text: string): string {
  const keys = Object.keys(THEME_BY_KEYWORD);
  for (let i = 0; i < keys.length; i++) {
    if (text.indexOf(keys[i]) >= 0) {
      return THEME_BY_KEYWORD[keys[i]];
    }
  }
  return 'plum_glass';
}

function matchTarget(text: string): number {
  const m = TARGET_RE.exec(text);
  if (m !== null) {
    return parseInt(m[1], 10);
  }
  return 0;
}

function matchTitle(text: string): string {
  const m = TITLE_RE.exec(text);
  if (m !== null) {
    // 防御：清洗残留的助词前缀（如"个喝水" -> "喝水"）
    return m[1].replace(/^(个|一张|一个)/, '');
  }
  return '';
}

function isCatFeed(text: string): boolean {
  return /(猫咪|猫猫|喂猫|猫粮|猫主子|毛孩子|猫咪喂食|宠物喂食)/.test(text);
}

function extractFeedTimes(text: string): string[] {
  const out: string[] = [];
  // 匹配 “8点/12点半/18:00/早上8点/晚上6点” 等表达
  const re = /(\d{1,2})(?:[:：](\d{1,2})|点(半)?)/g;
  let m = re.exec(text);
  while (m !== null && out.length < 6) {
    let h = parseInt(m[1], 10);
    const min = m[2] !== undefined ? parseInt(m[2], 10) : (m[3] === '半' ? 30 : 0);
    if (/(晚上|傍晚|下午|晚餐|晚饭)/.test(text) && h < 12) {
      h += 12;
    }
    if (h < 24 && min < 60) {
      const hs = h < 10 ? `0${h}` : `${h}`;
      const ms = min < 10 ? `0${min}` : `${min}`;
      const ts = `${hs}:${ms}`;
      if (out.indexOf(ts) < 0) {
        out.push(ts);
      }
    }
    m = re.exec(text);
  }
  return out.length > 0 ? out : ['08:00', '12:00', '18:00'];
}

function isJournalIntent(text: string): boolean {
  return /(手帐|手账|便签|贴纸卡|day to day|daytoday)/i.test(text);
}

function matchTemplate(text: string): WidgetTemplate {
  if (isJournalIntent(text)) {
    return 'journal_sticker';
  }
  if (isCatFeed(text)) {
    return 'ring_counter';
  }
  if (/(趋势|统计|一周|每周|7\s*天|变化)/.test(text)) {
    return 'trend_bars';
  }
  if (/(天气|带伞|穿衣|简报|日程|会议|通勤)/.test(text)) {
    return 'brief_insight';
  }
  if (/(咖啡|吃药|打卡|倒数|倒计时|戒)/.test(text)) {
    return 'quick_metric';
  }
  return 'ring_counter';
}

function matchUnit(text: string, template: WidgetTemplate): string {
  const m = /(杯|页|步|次|分钟|小时|天|公里|km|个|本)/.exec(text);
  if (m !== null) {
    return m[1];
  }
  if (template === 'brief_insight') {
    return '';
  }
  return '次';
}

function matchDataSource(text: string): string {
  if (/(步数|计步|走了\s*\d+\s*步|运动|热量|健身)/.test(text)) {
    return 'health_steps';
  }
  if (/(日程|会议|日历)/.test(text)) {
    return 'calendar_next';
  }
  if (/(天气|带伞|穿衣|通勤)/.test(text)) {
    return 'weather_commute';
  }
  return 'manual';
}

export class MockAgentEngine {
  static buildPlan(userText: string, widgets: WidgetDsl[], granted: string[]): MockPlan {
    const plan = new MockPlan();
    const text = userText.trim();

    const wantsCreate = /(做个|做一个|做了个|来个|创建|帮我做|生成|新建).*(卡片|widget)|(卡片|widget).*(做个|做一个|做了个|来个|创建|生成|新建)/i.test(text)
      || TITLE_RE.test(text)
      || (isCatFeed(text) && /(提醒|做|建|来一个)/.test(text));
    const targetWidget = widgets.length > 0 ? widgets[0] : null;
    const theme = pickTheme(text);

    // 0) 明确是“新建”的意图直接走创建分支（避免被打卡/换色截胡），颜色作为 theme_preset 保留
    if (wantsCreate) {
      return MockAgentEngine.buildCreatePlan(text, granted);
    }

    // 1) 换色 / 改目标 / 改尺寸 → update_widget（要求有修改动词，且不是在建新卡）
    if (theme !== 'plum_glass' && targetWidget !== null && /(换|改|调|变成|换成)/.test(text)) {
      const args: Record<string, Object> = { 'widget_id': targetWidget.widgetId, 'theme_preset': theme };
      plan.steps.push(MockAgentEngine.step('update_widget', args, 600));
      plan.reply = `换成${Object.keys(THEME_BY_KEYWORD)[Object.values(THEME_BY_KEYWORD).indexOf(theme)]}啦 ✨，桌面已经同步～`;
      return plan;
    }

    // 2) 对话打卡 → log_widget_progress（必须带量词，避免“做个喝水卡片”里的“做了”被误判）
    const undoWords = /(撤销|减|退回|少了|扣)/.test(text);
    const logMatch = /(喝了|读了|走了|吃了|做了|记一下|加了|撤销|减|退回|少了|扣)\s*(-?\d+|[零一两二三四五六七八九十])?\s*(杯|页|步|次|分钟|小时|公里|km|个|本)/.exec(text);
    if (logMatch !== null && targetWidget !== null) {
      let value = 1;
      const numPart = LOG_VALUE_RE.exec(text);
      if (numPart !== null) {
        if (/^-?\d+$/.test(numPart[1])) {
          value = parseInt(numPart[1], 10);
        } else {
          value = CN_NUM[numPart[1]] ?? 1;
        }
      }
      if (undoWords && value > 0) {
        value = -value;
      }
      const args: Record<string, Object> = { 'widget_id': targetWidget.widgetId, 'mode': 'increment', 'value': value };
      plan.steps.push(MockAgentEngine.step('log_widget_progress', args, 500));
      plan.reply = `记下了 ✅，现在是 +${value}，继续保持～`;
      return plan;
    }

    // 3) 新建卡片（没有显式新建词时也允许：不含打卡量词、不含修改动词）
    return MockAgentEngine.buildCreatePlan(text, granted);
  }

  private static buildCreatePlan(text: string, granted: string[] = []): MockPlan {
    const plan = new MockPlan();
    if (isCatFeed(text)) {
      const times = extractFeedTimes(text);
      const args: Record<string, Object> = {
        'bot_id': 'bot_cat',
        'template': 'ring_counter',
        'size': '2x2',
        'title': '猫咪喂食',
        'theme_preset': 'cream_white',
        'data_source': 'manual',
        'target': times.length,
        'unit': '顿',
        'reset_cycle': 'daily',
        'step': 1,
        'remind_times': times
      };
      plan.steps.push(MockAgentEngine.step('create_widget', args, 1100));
      plan.reply = `猫咪喂食卡做好啦 🐱🐟，按每天 ${times.join('、')} 提醒你加粮 ⏰；喂完点一下卡片 +1 就能记一顿。`;
      return plan;
    }
    if (isJournalIntent(text)) {
      const size = /(小卡|小方卡|正方形|2x2|2×2)/.test(text) ? '2x2' : '2x4';
      const args: Record<string, Object> = {
        'bot_id': 'bot_calendar',
        'template': 'journal_sticker',
        'size': size,
        'title': size === '2x2' ? '晴天手帐' : '今日手帐',
        'theme_preset': 'sunset_paper',
        'data_source': 'manual',
        'target': 5,
        'unit': '件',
        'reset_cycle': 'daily',
        'step': 1
      };
      plan.steps.push(MockAgentEngine.step('create_widget', args, 900));
      plan.reply = size === '2x2'
        ? '手帐小卡做好啦 ☀️✨ 放桌面点一下就帮你勾掉一件事～'
        : '手帐便签卡做好啦 ✨📝 带手绘小贴纸，点一下事项就能划线打勾，做完的会收到底部～';
      return plan;
    }
    const template = matchTemplate(text);
    const dataSource = matchDataSource(text);
    const needPerm = dataSource !== 'manual';
    if (needPerm && granted.indexOf(
      dataSource === 'health_steps' ? 'health' : (dataSource === 'calendar_next' ? 'calendar' : 'location')
    ) < 0) {
      const args: Record<string, Object> = {
        'permissions': [dataSource === 'health_steps' ? 'health' : (dataSource === 'calendar_next' ? 'calendar' : 'location')],
        'reason': dataSource === 'health_steps'
          ? '连接运动健康后，迈步就能实时帮你追踪步数'
          : (dataSource === 'calendar_next' ? '连接日历后，日程 Bot 才能读取下一场会议' : '开启定位后，晴雨才能给你精准的天气提醒')
      };
      plan.steps.push(MockAgentEngine.step('request_system_permission', args, 500));
      plan.reply = '先授权一下系统数据 🔐，我马上帮你把卡片做出来 ✨～';
      return plan;
    }

    const title = matchTitle(text).length > 0 ? matchTitle(text) : MockAgentEngine.defaultTitle(template);
    const target = matchTarget(text) > 0 ? matchTarget(text) : MockAgentEngine.defaultTarget(template);
    const unit = matchUnit(text, template);
    const args: Record<string, Object> = {
      'bot_id': dataSource === 'health_steps' ? 'bot_fitness' : (dataSource === 'weather_commute' ? 'bot_weather' : (dataSource === 'calendar_next' ? 'bot_calendar' : 'bot_habit')),
      'template': template,
      'size': (template === 'trend_bars' || template === 'brief_insight') ? '2x4' : '2x2',
      'title': title,
      'theme_preset': pickTheme(text),
      'data_source': dataSource,
      'target': target,
      'unit': unit,
      'reset_cycle': 'daily',
      'step': 1
    };
    plan.steps.push(MockAgentEngine.step('create_widget', args, 900));
    plan.reply = MockAgentEngine.replyFor(template, title);
    return plan;
  }

  private static step(name: string, args: Record<string, Object>, delay: number): MockToolStep {
    const s = new MockToolStep();
    s.toolName = name;
    s.argsJson = JSON.stringify(args);
    s.delayMs = delay;
    return s;
  }

  private static defaultTitle(template: WidgetTemplate): string {
    switch (template) {
      case 'journal_sticker':
        return '今日手帐';
      case 'trend_bars':
        return '阅读趋势';
      case 'brief_insight':
        return '今日简报';
      case 'quick_metric':
        return '今日打卡';
      default:
        return '喝水打卡';
    }
  }

  private static defaultTarget(template: WidgetTemplate): number {
    switch (template) {
      case 'journal_sticker':
        return 5;
      case 'trend_bars':
        return 50;
      case 'brief_insight':
        return 1;
      default:
        return 8;
    }
  }

  private static replyFor(template: WidgetTemplate, title: string): string {
    switch (template) {
      case 'journal_sticker':
        return `「${title}」手帐卡做好啦 ✨，点事项就能划线打勾。`;
      case 'journal_sticker':
        return `「${title}」手帐卡做好啦 ✨，点事项就能划线打勾。`;
      case 'trend_bars':
        return `「${title}」做好啦 📊，点下方按钮放到桌面，每周趋势一眼就能看到。`;
      case 'brief_insight':
        return `「${title}」生成好了 ☀️，每天早上会自动更新一句话建议。`;
      case 'quick_metric':
        return `「${title}」已就绪 ✅，整张卡都能点，打一下卡超方便。`;
      default:
        return `「${title}」做好啦 💧，放到桌面后点右下角 +1 就能记一笔。`;
    }
  }

  /**
   * 预置演示卡片（首次进入 App 时写入），保证卡片 Tab 与对话上下文非空。
   */
  static seedWidgets(): WidgetDsl[] {
    const water = normalizeWidgetDsl('{"widget_id":"w_demo_water","bot_id":"bot_habit","template":"ring_counter","size":"2x2","title":"喝水打卡","theme":{"preset":"plum_glass","accent_color":"#D946EF"},"data":{"source":"manual","current":5,"target":8,"unit":"杯","reset_cycle":"daily"},"action":{"type":"increment","step":1}}', 'w_demo_water');
    const coffee = normalizeWidgetDsl('{"widget_id":"w_demo_coffee","bot_id":"bot_habit","template":"quick_metric","size":"2x2","title":"咖啡","theme":{"preset":"warm_orange","accent_color":""},"data":{"source":"manual","current":2,"target":3,"unit":"杯","reset_cycle":"daily","subtitle":"今天别超过 3 杯"},"action":{"type":"increment","step":1}}', 'w_demo_coffee');
    const read = normalizeWidgetDsl('{"widget_id":"w_demo_read","bot_id":"bot_habit","template":"trend_bars","size":"2x4","title":"阅读趋势","theme":{"preset":"midnight_blue","accent_color":""},"data":{"source":"manual","current":14,"target":50,"unit":"页","reset_cycle":"daily","trend_values":[12,18,9,22,15,26,14]},"action":{"type":"increment","step":1}}', 'w_demo_read');
    const brief = normalizeWidgetDsl('{"widget_id":"w_demo_brief","bot_id":"bot_weather","template":"brief_insight","size":"2x4","title":"今日简报","theme":{"preset":"cream_white","accent_color":"#D97706"},"data":{"source":"manual","current":3,"target":1,"unit":"件事","reset_cycle":"daily","subtitle":"9:30 产品评审 · 带伞","insight":"下午有雨，出门记得带伞；比昨天低 4°C，加件外套。"},"action":{"type":"refresh","step":1}}', 'w_demo_brief');
    const journal = createDefaultWidget('w_demo_journal', 'journal_sticker');
    return [journal, water, coffee, read, brief];
  }
}

export function defaultWidgetFor(template: WidgetTemplate, id: string): WidgetDsl {
  return createDefaultWidget(id, template);
}
