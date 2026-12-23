/**
 * PinCard 设计 Token（参考 SmallWorks 视觉气质）：
 * 奶油白底 + 柔和渐变光晕 + 极简纯文本对话 + 深紫大圆角卡片 + 胶囊按钮。
 */

export class BotProfile {
  id: string = '';
  name: string = '';
  tagline: string = '';
  emoji: string = '';
  persona: string = '';
  color: string = '';
  bgTop: string = '';
  bgBottom: string = '';
  quote: string = '';

  constructor(id: string, name: string, tagline: string, emoji: string, persona: string, color: string,
    bgTop: string = '#FBE9D0', bgBottom: string = '#FFFFFF', quote: string = '今天也来点变化？') {
    this.id = id;
    this.name = name;
    this.tagline = tagline;
    this.emoji = emoji;
    this.persona = persona;
    this.color = color;
    this.bgTop = bgTop;
    this.bgBottom = bgBottom;
    this.quote = quote;
  }
}

export const BOTS: BotProfile[] = [
  new BotProfile('bot_habit', 'Pip', 'Daily habits', '💧', '温暖、干脆、懂你生活习惯的打卡搭子', '#C96A2B',
    '#F9DFC0', '#FDFBF8', 'One glass of water at a time?'),
  new BotProfile('bot_fitness', 'Milo', 'Fitness', '👟', '活力满满、爱催你起来走两步的运动伙伴', '#4C7DF0',
    '#D9E9FF', '#F8FBFF', 'Let\'s get those steps in.'),
  new BotProfile('bot_weather', '晴雨', 'Weather', '☂️', '操心你出门带不带伞的贴心预报员', '#9B6BEF',
    '#ECE4FF', '#FBFAFF', 'Should I take an umbrella today?'),
  new BotProfile('bot_calendar', '日程', 'Calendar', '📅', '严谨、简洁、永远知道你下一场会在哪', '#F59E0B',
    '#FFF0D4', '#FFFCF6', 'How does my day look?'),
  new BotProfile('bot_cat', '喵呜', 'Cat care', '🐱', '操心猫主子一日三餐的猫咪喂食管家', '#F59E0B',
    '#FEF3C7', '#FFFBEB', 'Meow! 该给主子添粮了吗？')
];

export function botById(id: string): BotProfile {
  for (let i = 0; i < BOTS.length; i++) {
    if (BOTS[i].id === id) {
      return BOTS[i];
    }
  }
  return BOTS[0];
}

export class PinTokens {
  static readonly radiusCard: number = 30;
  static readonly radiusChip: number = 20;
  static readonly bgPage: string = '#FBF9F6';
  static readonly bgCard: string = '#FFFFFF';
  static readonly bgWarmSoft: string = '#F7F4F0';
  static readonly textPrimary: string = '#1C1A19';
  static readonly textSecondary: string = '#8E8A86';
  static readonly textTertiary: string = '#C4C0BC';
  static readonly divider: string = '#EFECE8';
  static readonly accent: string = '#8B5CF6';
  static readonly accentSoft: string = '#F1EAFF';
  static readonly actionBlue: string = '#2FA8F5';
  static readonly success: string = '#22C55E';
  static readonly warn: string = '#D97706';
  // 参考视频中的深紫卡片配色
  static readonly plumTop: string = '#6B1148';
  static readonly plumMid: string = '#4E0A38';
  static readonly plumBottom: string = '#260520';
}

export function gradientForPreset(preset: string, accent: string): [ResourceColor, number][] {
  let start = '#6B1148';
  let end = '#2A0624';
  switch (preset) {
    case 'warm_orange':
      start = '#FB923C';
      end = '#9A3412';
      break;
    case 'minimal_gray':
      start = '#E4E4E7';
      end = '#A1A1AA';
      break;
    case 'midnight_blue':
      start = '#1E3A8A';
      end = '#0F172A';
      break;
    case 'forest_green':
      start = '#166534';
      end = '#052E16';
      break;
    case 'cream_white':
      start = '#FEF3C7';
      end = '#FBBF24';
      break;
    default:
      start = '#6B1148';
      end = '#2A0624';
      break;
  }
  // accent 仅作点缀色使用，不覆盖预设渐变端色（否则换色时残留的默认紫 accent 会把暖橙染成粉紫）
  return [[start, 0.0], [end, 1.0]];
}

export function isDarkPreset(preset: string): boolean {
  // 暖橙/奶油白/浅灰都属于浅色底，使用深色文字确保对比度
  return preset === 'plum_glass' || preset === 'midnight_blue' || preset === 'forest_green';
}
