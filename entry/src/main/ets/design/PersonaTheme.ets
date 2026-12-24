/**
 * PinCat 人格（Bot）主题配置 —— 参考 pi-bunny（Ledger）的四人格视觉语言：
 * 每个 Bot 拥有专属天空渐变（top/soft）、吉祥物球体配色（color/deep）、
 * 心情配饰（mood）与专属台词（blurb），右侧深色 Dock 可拉出切换。
 */

export type MascotMood = 'happy' | 'sprout' | 'firm' | 'calm' | 'plan' | 'cat';

export interface QuickChip {
  label: string;
  prompt: string;
}

export class PersonaTheme {
  id: string = '';
  shortName: string = '';     // 右侧深色 Dock 中显示的名字
  hello: string = '';        // 大厅大号问候标题
  blurb: string = '';        // 问候下方两行专属文案
  intro: string = '';        // 新会话开场白
  placeholder: string = '';  // 输入框占位文字
  color: string = '';        // 球体主色
  deep: string = '';         // 球体暗部色
  soft: string = '';         // 天空柔雾色
  top: string = '';          // 天空顶色
  accent: string = '';       // 流式光标 / 脉冲点强调色
  mood: MascotMood = 'happy';
  chips: QuickChip[] = [];
}

const ALL_THEME: PersonaTheme = {
  id: 'all',
  shortName: 'PinCat',
  hello: '嗨，我是 PinCat',
  blurb: '想记录点什么，还是做个桌面卡片 ✨？告诉我一句话就好。',
  intro: '嗨！我是你的总控 PinCat，可以协调所有 Bot，帮你把想法变成桌面卡片～',
  placeholder: 'Ask PinCat anything...',
  color: '#4BA3FF',
  deep: '#1E6FD0',
  soft: '#CFE7FF',
  top: '#38A2FF',
  accent: '#38A2FF',
  mood: 'happy',
  chips: [
    { label: '做个喝水卡片', prompt: '帮我做个喝水卡片，每天8杯' },
    { label: '手帐便签卡', prompt: '帮我做一张手帐便签卡片' },
    { label: '猫咪喂食提醒', prompt: '帮我做个猫咪喂食提醒，每6小时提醒我喂猫' },
    { label: '换个暖橙色', prompt: '换个暖橙色' }
  ]
};

export const PERSONA_THEMES: PersonaTheme[] = [
  ALL_THEME,
  {
    id: 'bot_habit',
    shortName: 'Pip',
    hello: '嗨，我是 Pip',
    blurb: '一天八杯水 💧、早睡 🌙 和阅读 📚，我都陪你一点点坚持下来。',
    intro: '我是 Pip，你的习惯搭子。想打卡喝水、阅读还是运动，直接跟我说～',
    placeholder: '和 Pip 聊聊习惯…',
    color: '#7C8CF8',
    deep: '#4C5BD4',
    soft: '#D8DCFF',
    top: '#8C9BFF',
    accent: '#6C7CF8',
    mood: 'sprout',
    chips: [
      { label: '今日喝水打卡', prompt: '我刚喝了一杯水' },
      { label: '做个阅读页数卡片', prompt: '帮我做一个阅读页数打卡卡片，目标30页' },
      { label: '换个森林绿', prompt: '换个森林绿配色' }
    ]
  },
  {
    id: 'bot_fitness',
    shortName: 'Milo',
    hello: '嗨，我是 Milo',
    blurb: '别久坐啦！起来跑两步 👟、拉伸一下，进度我帮你记着 ✅',
    intro: 'Milo 报到！今天想跑个 5 公里，还是做个步数追踪卡片？',
    placeholder: '和 Milo 聊聊运动…',
    color: '#FF6B6B',
    deep: '#D64545',
    soft: '#FFD9D6',
    top: '#FF7A6E',
    accent: '#FF6B6B',
    mood: 'firm',
    chips: [
      { label: '做个运动打卡卡片', prompt: '帮我做一个运动次数打卡卡片，目标20次' },
      { label: '今天走了 5000 步', prompt: '我今天走了5000步' },
      { label: '换个午夜蓝', prompt: '换个午夜蓝配色' }
    ]
  },
  {
    id: 'bot_weather',
    shortName: '晴雨',
    hello: '嗨，我是晴雨',
    blurb: '出门前看一眼我就知道要不要带伞 ☂️，下雨 🌧️ 也会提前唠叨你。',
    intro: '我是晴雨，出门前记得问我天气和穿衣建议哦～',
    placeholder: '问问晴雨天气…',
    color: '#2DD4BF',
    deep: '#0D9488',
    soft: '#CCFBF1',
    top: '#14B8A6',
    accent: '#14B8A6',
    mood: 'calm',
    chips: [
      { label: '做个通勤天气卡片', prompt: '帮我做个今日通勤天气与带伞提示卡片' },
      { label: '做个出门清单卡片', prompt: '帮我做一个出门备忘卡片，目标5项' },
      { label: '换个森林绿', prompt: '换个森林绿配色' }
    ]
  },
  {
    id: 'bot_calendar',
    shortName: '日程',
    hello: '嗨，我是日程管家',
    blurb: '今天的会议 📅、下午的提醒 ⏰，我都排得明明白白。',
    intro: '我是日程管家，帮你梳理今日安排、做简报卡片。',
    placeholder: '问问今日日程…',
    color: '#C084FC',
    deep: '#7E22CE',
    soft: '#F3E8FF',
    top: '#A855F7',
    accent: '#A855F7',
    mood: 'plan',
    chips: [
      { label: '手帐便签卡', prompt: '帮我做一张手帐便签卡片' },
      { label: '今日日程摘要卡片', prompt: '帮我做一个今日日程简报卡片' },
      { label: '安排喝水提醒', prompt: '帮我做个喝水提醒卡片，每2小时提醒我喝水' },
      { label: '换个暖橙色', prompt: '换个暖橙色' }
    ]
  },
  {
    id: 'bot_cat',
    shortName: '喵呜',
    hello: '嗨，我是喵呜',
    blurb: '主子的猫粮 🐟、换水 💧 时间，我会掐着点 🔔 提醒你～',
    intro: '喵～我是喵呜！该给猫主子添粮换水了吗？我可以按时提醒你哦。',
    placeholder: '和喵呜聊聊主子…',
    color: '#FFA94D',
    deep: '#E07A1F',
    soft: '#FFE6C7',
    top: '#FFB25C',
    accent: '#F59E0B',
    mood: 'cat',
    chips: [
      { label: '每 6 小时喂猫提醒', prompt: '帮我做个猫咪喂食提醒，每6小时提醒一次' },
      { label: '主子刚吃过了', prompt: '刚喂过猫了，帮我记一下' },
      { label: '换成奶油白', prompt: '换个奶油白配色' }
    ]
  }
];

export function personaThemeOf(id: string): PersonaTheme {
  for (let i = 0; i < PERSONA_THEMES.length; i++) {
    if (PERSONA_THEMES[i].id === id) {
      return PERSONA_THEMES[i];
    }
  }
  return ALL_THEME;
}
