/**
 * PinCard 统一卡片 DSL（对应产品方案第四节）
 * 端侧所有卡片数据落库、上屏渲染前都必须先经过 normalizeWidgetDsl 兜底校验。
 */

export type WidgetTemplate = 'ring_counter' | 'quick_metric' | 'trend_bars' | 'brief_insight' | 'journal_sticker' | 'umbrella_weather' | 'queue_number' | 'bath_temp' | 'store_receipt' | 'laundry_timer' | 'night_light' | 'train_arrival' | 'custom_card' | 'daily_schedule' | 'daily_steps' | 'daily_brief' | 'photo_frame';
export type WidgetSize = '2x2' | '2x4';
export type ThemePreset =
  'plum_glass' | 'warm_orange' | 'minimal_gray' | 'midnight_blue' | 'forest_green' | 'cream_white' | 'sunset_paper';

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
  tasksJson: string;        // 手帐事项 JSON 数组（journal_sticker 模板使用）
  photoUri: string;         // 用户选择的照片 URI（photo_frame 模板）
  photoFrame: string;       // 相框样式：polaroid(拍立得)/poster(海报)/desk_calendar(台历)
  imageZoom: number;        // 图片缩放（相框编辑）
  imageFit: string;         // 裁剪模式：cover/contain
  customSpecJson: string;   // 组件树 DSL（custom_card 模板的 CustomCardSpec JSON）
  stickerSpecJson: string;  // AI 贴纸绘制指令集（StickerSpec JSON，配合 stickerSpecKey 使用）
  motionType: string;       // 动效类型：auto/none/slide_loop/rotate_loop/float_loop/pulse_loop/blink_loop/flip_loop
  particleType: string;     // 粒子效果：none/rain/snow/stars/bubbles（叠加在卡片背景上）
  weatherTitle: string;     // 天气词（如「晴天」）
  weatherIcon: string;      // 天气贴纸 key（如 sun / rain）
  leadText: string;         // 正文引导词（如「今天是」）
  planText: string;         // 计划引导词（如「还有：」）
  laterText: string;        // 备忘引导词（如「别忘了：」）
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

const TEMPLATES: string[] = ['ring_counter', 'quick_metric', 'trend_bars', 'brief_insight', 'journal_sticker', 'umbrella_weather', 'queue_number', 'bath_temp', 'store_receipt', 'laundry_timer', 'night_light', 'train_arrival', 'custom_card', 'daily_schedule', 'daily_steps', 'daily_brief', 'photo_frame'];
const SIZES: string[] = ['2x2', '2x4'];
const PRESETS: string[] = [
  'plum_glass', 'warm_orange', 'minimal_gray', 'midnight_blue', 'forest_green', 'cream_white', 'sunset_paper'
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

export interface JournalItem {
  id: string;
  label: string;
  icon: string;
  done: boolean;
  time: string;
  group: string; // 'plan' | 'later' | 'done'（done 组仅在底部已办汇总中展示）
}

/**
 * 手帐默认事项。注意：这仅是「未提供任何事项时的兜底占位」，
 * LLM 建手帐卡时应根据用户输入生成真实事项，而非依赖这套示例。
 */
export function defaultJournalItemsJson(): string {
  const list: JournalItem[] = [
    { id: 'j_done_0', label: '做完幻灯片', icon: 'note', done: true, time: '', group: 'done' },
    { id: 'j_plan_1', label: '给妈妈打电话', icon: 'phone', done: false, time: '', group: 'plan' },
    { id: 'j_plan_2', label: '跑步', icon: 'sneaker', done: false, time: '', group: 'plan' },
    { id: 'j_later_1', label: '给丽娜的礼物', icon: 'gift', done: false, time: '', group: 'later' },
    { id: 'j_later_2', label: '牙医', icon: 'tooth', done: false, time: '15:00', group: 'later' }
  ];
  return JSON.stringify(list);
}

export function parseJournalItems(tasksJson: string): JournalItem[] {
  if (!tasksJson || tasksJson.trim().length === 0) {
    return [];
  }
  try {
    const arr = JSON.parse(tasksJson) as Object[];
    if (!Array.isArray(arr)) {
      return [];
    }
    const out: JournalItem[] = [];
    for (let i = 0; i < arr.length && i < 12; i++) {
      const obj = arr[i] as Record<string, Object>;
      if (!obj || typeof obj !== 'object') {
        continue;
      }
      const labelRaw = obj['label'];
      const label = typeof labelRaw === 'string' ? labelRaw.trim() : '';
      if (label.length === 0) {
        continue;
      }
      const idRaw = obj['id'];
      const iconRaw = obj['icon'];
      const timeRaw = obj['time'];
      const groupRaw = obj['group'];
      const doneRaw = obj['done'];
      out.push({
        id: typeof idRaw === 'string' && idRaw.length > 0 ? idRaw : `j_${i}`,
        label: label.length > 14 ? label.substring(0, 14) : label,
        icon: typeof iconRaw === 'string' && iconRaw.length > 0 ? iconRaw : 'note',
        done: doneRaw === true,
        time: typeof timeRaw === 'string' ? timeRaw : '',
        group: typeof groupRaw === 'string' && groupRaw.length > 0 ? groupRaw : 'plan'
      });
    }
    return out;
  } catch (e) {
    return [];
  }
}

function countDoneItems(items: JournalItem[]): number {
  let n = 0;
  for (let i = 0; i < items.length; i++) {
    if (items[i].done) {
      n++;
    }
  }
  return n;
}

export interface JournalToggleResult {
  json: string;
  current: number;
  target: number;
}

/** 切换指定事项完成状态并同步 current/target；taskId 为空时循环切换第一个未完成任务（全完成则全部重置） */
export function toggleJournalTasksJson(tasksJson: string, taskId: string): JournalToggleResult {
  const items = parseJournalItems(tasksJson);
  if (items.length === 0) {
    const r: JournalToggleResult = { json: defaultJournalItemsJson(), current: 1, target: 5 };
    return r;
  }
  let hit = false;
  if (taskId.length > 0) {
    for (let i = 0; i < items.length; i++) {
      if (items[i].id === taskId) {
        items[i].done = !items[i].done;
        hit = true;
        break;
      }
    }
  }
  if (!hit) {
    let toggled = false;
    for (let i = 0; i < items.length; i++) {
      if (!items[i].done) {
        items[i].done = true;
        toggled = true;
        break;
      }
    }
    if (!toggled) {
      for (let i = 0; i < items.length; i++) {
        items[i].done = false;
      }
    }
  }
  const r: JournalToggleResult = { json: JSON.stringify(items), current: countDoneItems(items), target: Math.max(1, items.length) };
  return r;
}

function normalizeSize(raw: string, template: WidgetTemplate): WidgetSize {
  if (template === 'journal_sticker') {
    return raw === '2x2' ? '2x2' : '2x4';
  }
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
  if (raw === 'sunset_orange_paper' || raw === 'journal' || raw === 'day_to_day') {
    return 'sunset_paper';
  }
  if (PRESETS.indexOf(raw) >= 0) {
    return raw as ThemePreset;
  }
  return 'plum_glass';
}

function defaultCurrentFor(template: WidgetTemplate): number {
  if (template === 'umbrella_weather') { return 80; }
  if (template === 'queue_number') { return 42; }
  if (template === 'bath_temp') { return 42; }
  if (template === 'store_receipt') { return 506; }
  if (template === 'train_arrival') { return 2; }
  return 4;
}

function defaultSubtitleFor(template: WidgetTemplate): string {
  if (template === 'queue_number') { return '排队中'; }
  if (template === 'bath_temp') { return '水放好了，去泡吧'; }
  if (template === 'store_receipt') { return '饭团148 肉包160 布丁198'; }
  if (template === 'laundry_timer') { return '洗好了'; }
  if (template === 'train_arrival') { return '已到站 请上车'; }
  return '点一下，记一笔';
}

export function createDefaultWidget(widgetId: string, template: WidgetTemplate = 'ring_counter', sizeOverride?: string): WidgetDsl {
  const isJournal = template === 'journal_sticker';
  // 内容较高的模板默认 2x4：趋势/简报/日报（日程+步数+天气三块）/日程列表/步数趋势
  const isWide = template === 'trend_bars' || template === 'brief_insight'
    || template === 'daily_brief' || template === 'daily_schedule' || template === 'daily_steps'
    || (isJournal && sizeOverride !== '2x2');
  const titleMap: Record<string, string> = {
    'ring_counter': '喝水打卡', 'quick_metric': '今日打卡', 'journal_sticker': '今日手帐',
    'umbrella_weather': '出门前', 'queue_number': '拉面叫号', 'bath_temp': '泡澡',
    'store_receipt': '便利店', 'laundry_timer': '洗衣机', 'night_light': '小夜灯',
    'train_arrival': '电车到站', 'trend_bars': '阅读趋势', 'brief_insight': '今日简报', 'custom_card': '自定义卡片', 'daily_schedule': '今日日程', 'daily_steps': '今日步数', 'daily_brief': '今日日报', 'photo_frame': '照片相框'
  };
  const defaultTitle = titleMap[template] || '今日简报';
  const defaultUnit = template === 'ring_counter' ? '杯'
    : (template === 'trend_bars' ? '页' : (template === 'brief_insight' ? '条' : '次'));
  return {
    widgetId: widgetId,
    botId: 'bot_habit',
    template: template,
    size: sizeOverride === '2x2' || sizeOverride === '2x4' ? sizeOverride as WidgetSize : (isWide ? '2x4' : '2x2'),
    title: defaultTitle,
    theme: {
      preset: isJournal ? 'sunset_paper' : 'plum_glass',
      accentColor: isJournal ? '#D48B1C' : '#D946EF'
    },
    data: {
      source: 'manual',
      current: defaultCurrentFor(template),
      target: 8,
      unit: defaultUnit,
      resetCycle: 'daily',
      subtitle: defaultSubtitleFor(template),
      insight: '下午多喝水，状态会更好。',
      trendValues: [2, 4, 3, 6, 5, 7, 4],
      feedTimes: [],
      nextTriggerAt: 0,
      reminderIds: [],
      tasksJson: defaultJournalItemsJson(),
      photoUri: '',
      photoFrame: 'polaroid',
      imageZoom: 1.0,
      imageFit: 'cover',
      customSpecJson: '',
      stickerSpecJson: '',
      motionType: 'auto',
      particleType: 'none',
      weatherTitle: template === 'umbrella_weather' ? '小雨' : '晴天',
      weatherIcon: template === 'umbrella_weather' ? 'rain' : 'sun',
      leadText: '今天是',
      planText: '还有：',
      laterText: '别忘了：'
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
      reminderIds: readNumList(dataRaw, 'reminder_ids'),
      tasksJson: readString(dataRaw, 'tasks_json', base.data.tasksJson),
      photoUri: readString(dataRaw, 'photo_uri', base.data.photoUri),
      photoFrame: readString(dataRaw, 'photo_frame', base.data.photoFrame),
      imageZoom: readNumber(dataRaw, 'image_zoom', base.data.imageZoom),
      imageFit: readString(dataRaw, 'image_fit', base.data.imageFit),
      customSpecJson: readString(dataRaw, 'custom_spec', base.data.customSpecJson),
      stickerSpecJson: readString(dataRaw, 'sticker_spec', base.data.stickerSpecJson),
      motionType: readString(dataRaw, 'motion_type', base.data.motionType),
      particleType: readString(dataRaw, 'particle_type', base.data.particleType),
      weatherTitle: readString(dataRaw, 'weather_title', base.data.weatherTitle),
      weatherIcon: readString(dataRaw, 'weather_icon', base.data.weatherIcon),
      leadText: readString(dataRaw, 'lead_text', base.data.leadText),
      planText: readString(dataRaw, 'plan_text', base.data.planText),
      laterText: readString(dataRaw, 'later_text', base.data.laterText)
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
  tasksJson?: string;   // 手帐事项更新（journal_sticker 模板）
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
