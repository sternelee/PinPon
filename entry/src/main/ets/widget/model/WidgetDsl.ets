/**
 * PinCard 统一卡片 DSL（对应产品方案第四节）
 * 端侧所有卡片数据落库、上屏渲染前都必须先经过 normalizeWidgetDsl 兜底校验。
 */

export type WidgetTemplate = 'ring_counter' | 'quick_metric' | 'trend_bars' | 'brief_insight';
export type WidgetSize = '2x2' | '2x4';
export type ThemePreset =
  'plum_glass' | 'warm_orange' | 'minimal_gray' | 'midnight_blue' | 'forest_green' | 'cream_white';

export interface WidgetThemeSpec {
  preset: ThemePreset;
  accentColor: string;
}

export interface WidgetDataSpec {
  source: string;
  current: number;
  target: number;
  unit: string;
  resetCycle: string;
  subtitle: string;
  insight: string;
  trendValues: number[];
  feedTimes: string[];      // 定时喂食时间点（如 ["08:00","12:00","18:00"]）
  nextTriggerAt: number;    // 下一次喂食毫秒时间戳
  reminderIds: number[];    // 已注册的系统代理提醒 ID（用于取消/重排）
}

export interface WidgetActionSpec {
  type: string;
  step: number;
}

export interface WidgetDsl {
  widgetId: string;
  botId: string;
  template: WidgetTemplate;
  size: WidgetSize;
  title: string;
  theme: WidgetThemeSpec;
  data: WidgetDataSpec;
  action: WidgetActionSpec;
}

const TEMPLATES: string[] = ['ring_counter', 'quick_metric', 'trend_bars', 'brief_insight'];
const SIZES: string[] = ['2x2', '2x4'];
const PRESETS: string[] = [
  'plum_glass', 'warm_orange', 'minimal_gray', 'midnight_blue', 'forest_green', 'cream_white'
];
const HEX_COLOR_RE = /^#[0-9A-Fa-f]{6}$/;
const MAX_TREND_POINTS = 7;

function asRecord(value: Object | null | undefined): Record<string, Object> {
  if (value === null || value === undefined || typeof value !== 'object') {
    return {} as Record<string, Object>;
  }
  return value as Record<string, Object>;
}

function readString(obj: Record<string, Object>, key: string, fallback: string): string {
  const v = obj[key];
  if (typeof v === 'string' && v.trim().length > 0) {
    return v;
  }
  return fallback;
}

function readNumber(obj: Record<string, Object>, key: string, fallback: number): number {
  const v = obj[key];
  if (typeof v === 'number' && Number.isFinite(v)) {
    return v;
  }
  return fallback;
}

function readStrList(obj: Record<string, Object>, key: string): string[] {
  const v = obj[key];
  const out: string[] = [];
  if (Array.isArray(v)) {
    const arr = v as Object[];
    for (let i = 0; i < arr.length && out.length < 12; i++) {
      if (typeof arr[i] === 'string') {
        out.push(arr[i] as string);
      }
    }
  }
  return out;
}

function readNumList(obj: Record<string, Object>, key: string): number[] {
  const v = obj[key];
  const out: number[] = [];
  if (Array.isArray(v)) {
    const arr = v as Object[];
    for (let i = 0; i < arr.length && out.length < 20; i++) {
      if (typeof arr[i] === 'number') {
        out.push(arr[i] as number);
      }
    }
  }
  return out;
}

function readStringArray(obj: Record<string, Object>, key: string): number[] {
  const v = obj[key];
  if (Array.isArray(v)) {
    const arr = v as Object[];
    const result: number[] = [];
    for (let i = 0; i < arr.length && result.length < MAX_TREND_POINTS; i++) {
      const item: Object = arr[i];
      if (typeof item === 'number' && Number.isFinite(item) && item >= 0) {
        result.push(item);
      } else {
        result.push(0);
      }
    }
    while (result.length < MAX_TREND_POINTS) {
      result.push(0);
    }
    return result;
  }
  return [0, 0, 0, 0, 0, 0, 0];
}

function normalizeTemplate(raw: string): WidgetTemplate {
  if (TEMPLATES.indexOf(raw) >= 0) {
    return raw as WidgetTemplate;
  }
  return 'ring_counter';
}

function normalizeSize(raw: string, template: WidgetTemplate): WidgetSize {
  if (SIZES.indexOf(raw) >= 0) {
    // 模板与尺寸强绑定，避免 2x4 模板塞进 2x2 导致截断
    if (template === 'trend_bars' || template === 'brief_insight') {
      return '2x4';
    }
    return '2x2';
  }
  if (template === 'trend_bars' || template === 'brief_insight') {
    return '2x4';
  }
  return '2x2';
}

function normalizePreset(raw: string): ThemePreset {
  // 兼容早期工具描述里的别名枚举
  if (raw === 'sunset_orange') {
    return 'warm_orange';
  }
  if (raw === 'minimal_mist') {
    return 'minimal_gray';
  }
  if (PRESETS.indexOf(raw) >= 0) {
    return raw as ThemePreset;
  }
  return 'plum_glass';
}

export function createDefaultWidget(widgetId: string, template: WidgetTemplate = 'ring_counter'): WidgetDsl {
  const isWide = template === 'trend_bars' || template === 'brief_insight';
  const defaultTitle = template === 'ring_counter' ? '喝水打卡'
    : (template === 'quick_metric' ? '今日打卡'
    : (template === 'trend_bars' ? '阅读趋势' : '今日简报'));
  const defaultUnit = template === 'ring_counter' ? '杯'
    : (template === 'trend_bars' ? '页' : (template === 'brief_insight' ? '条' : '次'));
  return {
    widgetId: widgetId,
    botId: 'bot_habit',
    template: template,
    size: isWide ? '2x4' : '2x2',
    title: defaultTitle,
    theme: {
      preset: 'plum_glass',
      accentColor: '#D946EF'
    },
    data: {
      source: 'manual',
      current: 4,
      target: 8,
      unit: defaultUnit,
      resetCycle: 'daily',
      subtitle: '点一下，记一笔',
      insight: '下午多喝水，状态会更好。',
      trendValues: [2, 4, 3, 6, 5, 7, 4],
      feedTimes: [],
      nextTriggerAt: 0,
      reminderIds: []
    },
    action: {
      type: 'increment',
      step: 1
    }
  };
}

/**
 * 将 LLM 或本地存储产出的不可信 JSON 收敛为合法 WidgetDsl。
 * 原则：字段缺失补默认值、非法色值回退主题色、模板与尺寸强匹配，绝不抛异常。
 */
export function normalizeWidgetDsl(rawJson: string, fallbackWidgetId: string): WidgetDsl {
  let parsed: Object | null = null;
  try {
    parsed = JSON.parse(rawJson) as Object;
  } catch (e) {
    return createDefaultWidget(fallbackWidgetId);
  }

  const root = asRecord(parsed);
  const id = readString(root, 'widget_id', fallbackWidgetId);
  const base = createDefaultWidget(id, 'ring_counter');

  const template = normalizeTemplate(readString(root, 'template', base.template));
  const size = normalizeSize(readString(root, 'size', base.size), template);

  const themeRaw = asRecord(root['theme']);
  const dataRaw = asRecord(root['data']);
  const actionRaw = asRecord(root['action']);

  const preset = normalizePreset(readString(themeRaw, 'preset', base.theme.preset));
  let accent = readString(themeRaw, 'accent_color', base.theme.accentColor);
  if (!HEX_COLOR_RE.test(accent)) {
    accent = base.theme.accentColor;
  }

  const current = Math.max(0, readNumber(dataRaw, 'current', base.data.current));
  const target = Math.max(1, readNumber(dataRaw, 'target', base.data.target));
  const step = Math.min(100, Math.max(1, readNumber(actionRaw, 'step', 1)));

  let title = readString(root, 'title', base.title);
  if (title.length > 12) {
    title = title.substring(0, 12);
  }

  return {
    widgetId: id,
    botId: readString(root, 'bot_id', base.botId),
    template: template,
    size: size,
    title: title,
    theme: {
      preset: preset,
      accentColor: accent
    },
    data: {
      source: readString(dataRaw, 'source', 'manual'),
      current: current,
      target: target,
      unit: readString(dataRaw, 'unit', '次'),
      resetCycle: readString(dataRaw, 'reset_cycle', 'daily'),
      subtitle: readString(dataRaw, 'subtitle', '坚持就是胜利'),
      insight: readString(dataRaw, 'insight', base.data.insight),
      trendValues: readStringArray(dataRaw, 'trend_values'),
      feedTimes: readStrList(dataRaw, 'feed_times'),
      nextTriggerAt: readNumber(dataRaw, 'next_trigger_at', 0),
      reminderIds: readNumList(dataRaw, 'reminder_ids')
    },
    action: {
      type: readString(actionRaw, 'type', 'increment'),
      step: step
    }
  };
}

/**
 * 与卡片尺寸规范保持一致的渲染结构，同时携带 formId 供卡片内 message 交互回传。
 */
export interface WidgetPatch {
  template?: string;
  size?: string;
  title?: string;
  preset?: string;
  accentColor?: string;
  target?: number;
  unit?: string;
  resetCycle?: string;
  step?: number;
}

export interface CardBindingPayload {
  widgetId: string;
  botId: string;
  template: string;
  size: string;
  title: string;
  preset: string;
  accentColor: string;
  current: number;
  target: number;
  unit: string;
  subtitle: string;
  insight: string;
  trendJson: string;
  actionType: string;
  step: number;
  updatedAt: number;
}
