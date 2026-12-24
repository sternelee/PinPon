import { LengthMetricsUnit } from '@kit.ArkUI';

/**
 * StickerArt —— 参考 pi-bunny (src/rich-stickers.tsx) 的「emoji 转手绘贴纸」方案：
 * 不显示系统 emoji 字形、不加载外部位图，而是用原生 Canvas 在 24×24 网格上
 * 绘制统一笔画粗细的手绘小插画。
 *
 * 特征（与 pi-bunny 一致）：
 * 1) sketch() 双层绘制：先画一层加粗的纯白描边/填充作为「模切白边」，再画彩色本体；
 * 2) 每个贴纸按名字哈希带一个 -5°~+5° 的微倾斜角，排列起来有手贴上去的随意感；
 * 3) 自带柔和投影（用 Canvas 路径阴影实现，贴合轮廓而非方形盒子）；
 * 4) 离屏 Canvas 画好后导出 PixelMap 并做全局缓存，供 Text 内的 ImageSpan 内联排版使用。
 */

type PathBuilder = () => void;

type Cx = CanvasRenderer;

const BORDER = 3.4; // 白色模切边宽度（网格单位）——加粗让内联贴纸在彩色纸底上更醒目

function sketch(cx: Cx, build: PathBuilder, fill: string | null, stroke: string, lw: number = 1.8): void {
  // 1. 白色模切边
  cx.save();
  build();
  cx.lineCap = 'round';
  cx.lineJoin = 'round';
  cx.lineWidth = lw + BORDER;
  cx.strokeStyle = '#FFFFFF';
  if (fill !== null) {
    cx.fillStyle = '#FFFFFF';
    cx.fill();
  }
  cx.stroke();
  cx.restore();

  // 2. 彩色本体
  cx.save();
  build();
  cx.lineCap = 'round';
  cx.lineJoin = 'round';
  cx.lineWidth = lw;
  cx.strokeStyle = stroke;
  if (fill !== null) {
    cx.fillStyle = fill;
    cx.fill();
  }
  cx.stroke();
  cx.restore();
}

function stroke(cx: Cx, build: PathBuilder, color: string, lw: number = 1.6): void {
  cx.save();
  build();
  cx.lineCap = 'round';
  cx.lineJoin = 'round';
  cx.lineWidth = lw;
  cx.strokeStyle = color;
  cx.stroke();
  cx.restore();
}

function dot(cx: Cx, x: number, y: number, r: number, color: string): void {
  cx.save();
  cx.beginPath();
  cx.arc(x, y, r, 0, Math.PI * 2);
  cx.fillStyle = color;
  cx.fill();
  cx.restore();
}

/** 星形路径（4 角闪星） */
function sparklePath(cx: Cx, x: number, y: number, r: number): void {
  cx.beginPath();
  cx.moveTo(x, y - r);
  cx.quadraticCurveTo(x, y, x + r, y);
  cx.quadraticCurveTo(x, y, x, y + r);
  cx.quadraticCurveTo(x, y, x - r, y);
  cx.quadraticCurveTo(x, y, x, y - r);
  cx.closePath();
}

export const STICKER_NAMES: string[] = [
  'sun', 'check', 'phone', 'sneaker', 'gift', 'tooth', 'bell', 'coffee',
  'calendar', 'note', 'book', 'coin', 'heart', 'star', 'music', 'mail',
  'cart', 'water', 'task', 'dot',
  // PinCat 扩展品类（pi-bunny 中原本降级 emoji 的也画成同款矢量贴纸）
  'cat', 'fish', 'bowl', 'paw', 'rain', 'cloud', 'moon', 'spark',
  'flower', 'flame', 'leaf', 'clock', 'sleep', 'umbrella',
  'train', 'duck', 'washer', 'lamp', 'onigiri',
  'car_key', 'id_card', 'power_bank', 'watch', 'glasses', 'earbuds', 'bottle', 'wallet', 'key', 'phone_flat'
];

export function isStickerKey(name: string): boolean {
  return STICKER_NAMES.indexOf(name) >= 0;
}

/** 英文同义词映射（与 pi-bunny 的 SYNONYMS 对齐，并补充 PinCat 场景同义词） */
const SYNONYMS: Map<string, string> = new Map<string, string>([
  ["sun", "sun"],
  ["sunny", "sun"],
  ["weather", "sun"],
  ["clear", "sun"],
  ["check", "check"],
  ["done", "check"],
  ["tick", "check"],
  ["checkmark", "check"],
  ["ok", "check"],
  ["success", "check"],
  ["phone", "phone"],
  ["call", "phone"],
  ["mobile", "phone"],
  ["smartphone", "phone"],
  ["sneaker", "sneaker"],
  ["run", "sneaker"],
  ["running", "sneaker"],
  ["shoe", "sneaker"],
  ["sport", "sneaker"],
  ["exercise", "sneaker"],
  ["jog", "sneaker"],
  ["fitness", "sneaker"],
  ["steps", "sneaker"],
  ["gift", "gift"],
  ["present", "gift"],
  ["surprise", "gift"],
  ["tooth", "tooth"],
  ["dentist", "tooth"],
  ["dental", "tooth"],
  ["bell", "bell"],
  ["remind", "bell"],
  ["reminder", "bell"],
  ["alarm", "bell"],
  ["notify", "bell"],
  ["coffee", "coffee"],
  ["cafe", "coffee"],
  ["cup", "coffee"],
  ["tea", "coffee"],
  ["calendar", "calendar"],
  ["date", "calendar"],
  ["meeting", "calendar"],
  ["event", "calendar"],
  ["schedule", "calendar"],
  ["note", "note"],
  ["notes", "note"],
  ["memo", "note"],
  ["work", "note"],
  ["task", "task"],
  ["todo", "task"],
  ["list", "task"],
  ["book", "book"],
  ["read", "book"],
  ["reading", "book"],
  ["study", "book"],
  ["coin", "coin"],
  ["money", "coin"],
  ["budget", "coin"],
  ["savings", "coin"],
  ["heart", "heart"],
  ["health", "heart"],
  ["love", "heart"],
  ["star", "star"],
  ["favorite", "star"],
  ["music", "music"],
  ["song", "music"],
  ["mail", "mail"],
  ["email", "mail"],
  ["letter", "mail"],
  ["cart", "cart"],
  ["shop", "cart"],
  ["shopping", "cart"],
  ["water", "water"],
  ["drink", "water"],
  ["drop", "water"],
  ["dot", "dot"],
  ["cat", "cat"],
  ["kitty", "cat"],
  ["kitten", "cat"],
  ["meow", "cat"],
  ["fish", "fish"],
  ["snack", "fish"],
  ["treat", "fish"],
  ["bowl", "bowl"],
  ["food", "bowl"],
  ["feed", "bowl"],
  ["dinner", "bowl"],
  ["eat", "bowl"],
  ["paw", "paw"],
  ["paws", "paw"],
  ["rain", "rain"],
  ["rainy", "rain"],
  ["cloud", "cloud"],
  ["cloudy", "cloud"],
  ["overcast", "cloud"],
  ["moon", "moon"],
  ["night", "moon"],
  ["bedtime", "moon"],
  ["spark", "spark"],
  ["sparkle", "spark"],
  ["sparks", "spark"],
  ["flower", "flower"],
  ["bloom", "flower"],
  ["flame", "flame"],
  ["fire", "flame"],
  ["hot", "flame"],
  ["streak", "flame"],
  ["leaf", "leaf"],
  ["green", "leaf"],
  ["plant", "leaf"],
  ["nature", "leaf"],
  ["clock", "clock"],
  ["time", "clock"],
  ["timer", "clock"],
  ["sleep", "sleep"],
  ["sleeping", "sleep"],
  ["umbrella", "umbrella"]
]);

/** emoji 字符 → 手绘贴纸 key（用户或模型直接输出 emoji 时映射成矢量贴纸） */
// 出门物品同义词
const OBJECT_SYNONYMS: Array<[string, string]> = [
  ['car_key', 'car_key'], ['carkey', 'car_key'], ['车钥匙', 'car_key'],
  ['id_card', 'id_card'], ['idcard', 'id_card'], ['id', 'id_card'], ['身份证', 'id_card'], ['证件', 'id_card'],
  ['power_bank', 'power_bank'], ['powerbank', 'power_bank'], ['charger', 'power_bank'], ['充电宝', 'power_bank'], ['移动电源', 'power_bank'],
  ['watch', 'watch'], ['手表', 'watch'], ['智能手表', 'watch'],
  ['glasses', 'glasses'], ['眼镜', 'glasses'], ['墨镜', 'glasses'],
  ['earbuds', 'earbuds'], ['耳机', 'earbuds'], ['airpods', 'earbuds'],
  ['bottle', 'bottle'], ['水杯', 'bottle'], ['水瓶', 'bottle'], ['水壶', 'bottle'],
  ['wallet', 'wallet'], ['钱包', 'wallet'], ['皮夹', 'wallet'],
  ['key', 'key'], ['钥匙', 'key'],
  ['phone_flat', 'phone_flat'], ['手机', 'phone_flat'], ['phone', 'phone_flat']
];
const OBJECT_EMOJI: Array<[string, string]> = [
  ['🔑', 'key'], ['🚗', 'car_key'], ['🪪', 'id_card'], ['🔋', 'power_bank'],
  ['⌚', 'watch'], ['👓', 'glasses'], ['🕶️', 'glasses'], ['🎧', 'earbuds'],
  ['🍼', 'bottle'], ['👛', 'wallet'], ['📱', 'phone_flat']
];
for (let i = 0; i < OBJECT_SYNONYMS.length; i++) {
  SYNONYMS.set(OBJECT_SYNONYMS[i][0], OBJECT_SYNONYMS[i][1]);
}
const EMOJI_TO_KEY: Map<string, string> = new Map<string, string>([
  ["☀️", "sun"],
  ["☀", "sun"],
  ["🌞", "sun"],
  ["🌤️", "sun"],
  ["🌤", "sun"],
  ["⛅", "cloud"],
  ["✅", "check"],
  ["✔️", "check"],
  ["✔", "check"],
  ["☑️", "check"],
  ["☑", "check"],
  ["🟢", "check"],
  ["📱", "phone"],
  ["📞", "phone"],
  ["☎️", "phone"],
  ["👟", "sneaker"],
  ["🏃", "sneaker"],
  ["🏃‍♂️", "sneaker"],
  ["🏃‍♀️", "sneaker"],
  ["🚶", "sneaker"],
  ["👣", "paw"],
  ["🏋️", "sneaker"],
  ["💪", "sneaker"],
  ["🎁", "gift"],
  ["🦷", "tooth"],
  ["🔔", "bell"],
  ["🔕", "bell"],
  ["🚨", "bell"],
  ["☕", "coffee"],
  ["🍵", "coffee"],
  ["🥤", "coffee"],
  ["📅", "calendar"],
  ["📆", "calendar"],
  ["🗓️", "calendar"],
  ["📋", "task"],
  ["📝", "note"],
  ["📒", "note"],
  ["📓", "note"],
  ["📄", "note"],
  ["📚", "book"],
  ["📖", "book"],
  ["💰", "coin"],
  ["🪙", "coin"],
  ["💵", "coin"],
  ["❤️", "heart"],
  ["❤", "heart"],
  ["💕", "heart"],
  ["💖", "heart"],
  ["🧡", "heart"],
  ["💙", "heart"],
  ["💚", "heart"],
  ["⭐", "star"],
  ["✨", "spark"],
  ["🌟", "spark"],
  ["🎵", "music"],
  ["🎶", "music"],
  ["🎹", "music"],
  ["✉️", "mail"],
  ["✉", "mail"],
  ["📧", "mail"],
  ["🛒", "cart"],
  ["🛍️", "cart"],
  ["💧", "water"],
  ["💦", "water"],
  ["🚰", "water"],
  ["🥛", "water"],
  ["🐱", "cat"],
  ["🐈", "cat"],
  ["🐈‍⬛", "cat"],
  ["😺", "cat"],
  ["😻", "cat"],
  ["🐟", "fish"],
  ["🐠", "fish"],
  ["🐡", "fish"],
  ["🥣", "bowl"],
  ["🍚", "bowl"],
  ["🍽️", "bowl"],
  ["🥘", "bowl"],
  ["🐾", "paw"],
  ["🌧️", "rain"],
  ["🌧", "rain"],
  ["⛈️", "rain"],
  ["☔", "umbrella"],
  ["☂", "umbrella"],
  ["☂️", "umbrella"],
  ["☁️", "cloud"],
  ["☁", "cloud"],
  ["🌥️", "cloud"],
  ["🌙", "moon"],
  ["🌛", "moon"],
  ["🌃", "moon"],
  ["💫", "spark"],
  ["✦", "spark"],
  ["✧", "spark"],
  ["⚡", "spark"],
  ["🔆", "sun"],
  ["🌷", "flower"],
  ["🌸", "flower"],
  ["🌻", "flower"],
  ["🌼", "flower"],
  ["🔥", "flame"],
  ["🍃", "leaf"],
  ["🌿", "leaf"],
  ["🌱", "leaf"],
  ["⏰", "clock"],
  ["⏱️", "clock"],
  ["⌚", "clock"],
  ["🕐", "clock"],
  ["🕗", "clock"],
  ["⏳", "clock"],
  ["⌛", "clock"],
  ["😴", "sleep"],
  ["💤", "sleep"],
  ["🛌", "sleep"],
  ["🎉", "spark"],
  ["🎊", "spark"],
  ["🥳", "spark"],
  ["👍", "check"],
  ["👌", "check"],
  ["📍", "bell"],
  ["🍀", "leaf"],
  ["🌈", "sun"],
  ["🚀", "spark"],
  ["🎂", "gift"],
  ["🍎", "heart"],
  ["🥗", "leaf"],
  ["💤", "sleep"],
  ["🌸", "flower"]
]);

/** 名称（同义词、:sticker[...] 指令或 emoji 字符）解析成具体的贴纸 key；不认识的返回 null */
for (let i = 0; i < OBJECT_EMOJI.length; i++) {
  EMOJI_TO_KEY.set(OBJECT_EMOJI[i][0], OBJECT_EMOJI[i][1]);
}

export function resolveStickerKey(name: string): string | null {
  let s = (name || '').trim();
  if (s.length === 0) {
    return null;
  }
  if (s.startsWith(':sticker[')) {
    s = s.substring(':sticker['.length, s.endsWith(']') ? s.length - 1 : s.length);
  } else if (s.startsWith('sticker[')) {
    s = s.substring('sticker['.length, s.endsWith(']') ? s.length - 1 : s.length);
  }
  s = s.trim();
  if (isStickerKey(s.toLowerCase())) {
    return s.toLowerCase();
  }
  const low = s.toLowerCase().replace(/\s+/g, '');
  const synVal = SYNONYMS.get(low);
  if (synVal !== undefined) {
    return synVal;
  }
  const emVal = EMOJI_TO_KEY.get(s);
  if (emVal !== undefined) {
    return emVal;
  }
  return null;
}

/** 把单个 emoji 字符尽量解析成矢量贴纸 key；解析不了返回 'dot'（用于已识别出的 emoji 簇） */
export function stickerKeyForEmoji(emoji: string): string {
  const k = resolveStickerKey(emoji);
  return k !== null ? k : 'dot';
}

/** 判断单个 Unicode 字符（code point）是否属于 emoji / 符号表情区 */
export function isEmojiCodePoint(cp: number): boolean {
  return (
    (cp >= 0x1F000 && cp <= 0x1FAFF) ||
    (cp >= 0x2600 && cp <= 0x27BF) ||
    (cp >= 0x2B00 && cp <= 0x2BFF) ||
    (cp >= 0xFE00 && cp <= 0xFE0F) ||
    cp === 0x200D || // ZWJ 组合连接符
    (cp >= 0x2190 && cp <= 0x21FF) ||
    (cp >= 0x2300 && cp <= 0x23FF) ||
    cp === 0x203C || cp === 0x2049 || cp === 0x00A9 || cp === 0x00AE ||
    cp === 0x3030 || cp === 0x303D || cp === 0x3297 || cp === 0x3299 ||
    cp === 0x2728 || cp === 0x2705 || cp === 0x274C || cp === 0x2753 ||
    cp === 0x2754 || cp === 0x2757 || cp === 0x2B50 || cp === 0x2B55
  );
}

/**
 * 将一段文本按 emoji 拆分成普通文本片段与 emoji 簇片段。
 * 相邻的 emoji（含 VS16 / ZWJ / 数字键帽 / 国旗双码元）合并为一个 emoji 簇，
 * 既能解析复合 emoji（如 🏃‍♂️），也能连续识别多个表情。
 */
export class EmojiRun {
  isEmoji: boolean = false;
  value: string = '';
  constructor(isEmoji: boolean, value: string) {
    this.isEmoji = isEmoji;
    this.value = value;
  }
}

/**
 * 手写 UTF-16 码元解码，将文本切为 [码点值, 原始子串] 列表。
 * 完全不依赖 Array.from / codePointAt 在特定引擎上的代理对行为，100% 稳定。
 */
function decodeCodePoints(text: string): number[] {
  const out: number[] = [];
  for (let i = 0; i < text.length; i++) {
    const c = text.charCodeAt(i);
    if (c >= 0xD800 && c <= 0xDBFF && i + 1 < text.length) {
      const low = text.charCodeAt(i + 1);
      if (low >= 0xDC00 && low <= 0xDFFF) {
        out.push((c - 0xD800) * 0x400 + (low - 0xDC00) + 0x10000);
        i++;
        continue;
      }
    }
    out.push(c);
  }
  return out;
}

export function splitEmojiRuns(text: string): EmojiRun[] {
  const runs: EmojiRun[] = [];
  const cps = decodeCodePoints(text);
  let buf = '';
  let bufEmoji = false;
  let prevWasJoiner = false;

  const flush = (): void => {
    if (buf.length > 0) {
      runs.push(new EmojiRun(bufEmoji, buf));
      buf = '';
    }
  };

  for (let i = 0; i < cps.length; i++) {
    const cp = cps[i];
    const ch = cp > 0xFFFF
      ? String.fromCharCode(0xD800 + Math.floor((cp - 0x10000) / 0x400), 0xDC00 + ((cp - 0x10000) % 0x400))
      : String.fromCharCode(cp);

    const isKeycap = cp === 0x20E3;
    const isEmojiChar = isEmojiCodePoint(cp) || (cp >= 0x1F1E6 && cp <= 0x1F1FF) || isKeycap;

    if (isEmojiChar || prevWasJoiner) {
      if (!bufEmoji) {
        flush();
        bufEmoji = true;
      }
      buf += ch;
    } else {
      if (bufEmoji) {
        flush();
        bufEmoji = false;
      }
      buf += ch;
    }
    prevWasJoiner = cp === 0x200D;
  }
  flush();
  return runs;
}

function tiltFor(key: string): number {
  let h = 0;
  for (let i = 0; i < key.length; i++) {
    h = (h * 31 + key.charCodeAt(i)) % 1000;
  }
  const deg = (h % 11) - 5;
  return deg === 0 ? 3 : deg;
}

function drawKey(cx: Cx, key: string): void {
  switch (key) {
    case 'sun':
      for (let i = 0; i < 8; i++) {
        const a = (Math.PI * 2 * i) / 8 + 0.2;
        sketch(cx, () => {
          cx.beginPath();
          cx.moveTo(12 + Math.cos(a) * 7.0, 12 + Math.sin(a) * 7.0);
          cx.lineTo(12 + Math.cos(a) * 9.9, 12 + Math.sin(a) * 9.9);
        }, null, '#EDA51E', 2.1);
      }
      sketch(cx, () => {
        cx.beginPath();
        cx.ellipse(12, 12, 5.7, 5.5, -0.18, 0, Math.PI * 2);
        cx.closePath();
      }, '#FFD166', '#EDA51E', 1.8);
      break;

    case 'check':
      sketch(cx, () => {
        cx.beginPath();
        cx.ellipse(12, 12, 9.2, 9.0, 0.14, 0, Math.PI * 2);
        cx.closePath();
      }, '#3FCC6E', '#1B9E4B', 1.7);
      stroke(cx, () => {
        cx.beginPath();
        cx.moveTo(7.4, 12.4);
        cx.lineTo(10.5, 15.5);
        cx.lineTo(16.6, 8.6);
      }, '#FFFFFF', 2.5);
      break;

    case 'phone':
      sketch(cx, () => {
        cx.beginPath();
        cx.roundRect(7.2, 3.4, 9.6, 17.2, 2.6);
      }, '#9CC3FF', '#4B7BD6', 1.8);
      cx.save();
      cx.beginPath();
      cx.roundRect(9.1, 6.3, 5.8, 9.4, 1.0);
      cx.fillStyle = '#F4F8FF';
      cx.fill();
      cx.restore();
      dot(cx, 12, 18.0, 1.0, '#4B7BD6');
      break;

    case 'sneaker':
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(4.2, 15.2);
        cx.lineTo(4.6, 11.8);
        cx.quadraticCurveTo(5.2, 9.6, 7.2, 9.4);
        cx.lineTo(10.2, 11.6);
        cx.quadraticCurveTo(12.4, 8.4, 15.2, 10.4);
        cx.quadraticCurveTo(19.0, 12.4, 20.6, 15.2);
        cx.closePath();
      }, '#FF7A6E', '#C8463C', 1.7);
      sketch(cx, () => {
        cx.beginPath();
        cx.roundRect(3.2, 15.2, 17.6, 3.4, 1.7);
      }, '#FFFFFF', '#5B6472', 1.7);
      stroke(cx, () => {
        cx.beginPath();
        cx.moveTo(10.4, 11.4);
        cx.lineTo(12.0, 13.0);
        cx.moveTo(12.2, 11.6);
        cx.lineTo(13.8, 13.2);
      }, '#FFFFFF', 1.5);
      break;

    case 'gift':
      sketch(cx, () => {
        cx.beginPath();
        cx.roundRect(4.2, 10.6, 15.6, 10.2, 1.8);
      }, '#FFB84D', '#D4831C', 1.7);
      sketch(cx, () => {
        cx.beginPath();
        cx.roundRect(3.4, 7.4, 17.2, 3.8, 1.4);
      }, '#FFC96B', '#D4831C', 1.7);
      cx.save();
      cx.beginPath();
      cx.roundRect(10.6, 7.4, 2.8, 13.4, 0.8);
      cx.fillStyle = '#FF6B6B';
      cx.fill();
      cx.restore();
      sketch(cx, () => {
        cx.beginPath();
        cx.ellipse(8.4, 5.8, 2.6, 1.8, -0.5, 0, Math.PI * 2);
        cx.closePath();
      }, '#FF6B6B', '#C8463C', 1.5);
      sketch(cx, () => {
        cx.beginPath();
        cx.ellipse(15.6, 5.8, 2.6, 1.8, 0.5, 0, Math.PI * 2);
        cx.closePath();
      }, '#FF6B6B', '#C8463C', 1.5);
      break;

    case 'tooth':
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(6.0, 9.2);
        cx.quadraticCurveTo(6.4, 4.4, 12.0, 4.6);
        cx.quadraticCurveTo(17.6, 4.4, 18.0, 9.2);
        cx.quadraticCurveTo(18.2, 13.4, 16.4, 19.0);
        cx.quadraticCurveTo(15.6, 20.8, 14.4, 18.2);
        cx.lineTo(13.2, 14.8);
        cx.quadraticCurveTo(12.0, 13.4, 10.8, 14.8);
        cx.lineTo(9.6, 18.2);
        cx.quadraticCurveTo(8.4, 20.8, 7.6, 19.0);
        cx.quadraticCurveTo(5.8, 13.4, 6.0, 9.2);
        cx.closePath();
      }, '#FFFFFF', '#6BA8D6', 1.6);
      stroke(cx, () => {
        cx.beginPath();
        cx.moveTo(15.2, 7.0);
        cx.lineTo(15.2, 10.2);
        cx.moveTo(13.6, 8.6);
        cx.lineTo(16.8, 8.6);
      }, '#9CC3FF', 1.5);
      break;

    case 'bell':
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(5.0, 16.6);
        cx.quadraticCurveTo(7.2, 14.8, 7.2, 10.4);
        cx.quadraticCurveTo(7.2, 5.6, 12.0, 5.2);
        cx.quadraticCurveTo(16.8, 5.6, 16.8, 10.4);
        cx.quadraticCurveTo(16.8, 14.8, 19.0, 16.6);
        cx.closePath();
      }, '#FFC94D', '#CF8E1C', 1.7);
      sketch(cx, () => {
        cx.beginPath();
        cx.arc(12, 4.4, 1.3, 0, Math.PI * 2);
        cx.closePath();
      }, '#FFC94D', '#CF8E1C', 1.4);
      sketch(cx, () => {
        cx.beginPath();
        cx.arc(12, 18.4, 1.7, 0, Math.PI * 2);
        cx.closePath();
      }, '#E8A317', '#CF8E1C', 1.3);
      break;

    case 'coffee':
      stroke(cx, () => {
        cx.beginPath();
        cx.arc(18.6, 12.6, 2.9, -1.2, 1.2);
      }, '#8A5A2B', 1.7);
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(5.6, 8.8);
        cx.lineTo(18.4, 8.8);
        cx.lineTo(17.0, 19.4);
        cx.lineTo(7.0, 19.4);
        cx.closePath();
      }, '#FFFFFF', '#8A5A2B', 1.7);
      sketch(cx, () => {
        cx.beginPath();
        cx.roundRect(5.2, 6.4, 13.6, 2.6, 1.2);
      }, '#EADBC8', '#8A5A2B', 1.5);
      stroke(cx, () => {
        cx.beginPath();
        cx.moveTo(9.6, 5.2);
        cx.quadraticCurveTo(8.6, 3.4, 9.8, 2.2);
        cx.moveTo(13.4, 5.2);
        cx.quadraticCurveTo(12.4, 3.4, 13.6, 2.2);
      }, '#9AA3B2', 1.4);
      break;

    case 'calendar':
      sketch(cx, () => {
        cx.beginPath();
        cx.roundRect(3.8, 5.6, 16.4, 14.8, 2.2);
      }, '#FFFFFF', '#5B6472', 1.7);
      sketch(cx, () => {
        cx.beginPath();
        cx.roundRect(3.8, 5.6, 16.4, 4.6, 2.2);
      }, '#FF7A6E', '#C8463C', 1.5);
      stroke(cx, () => {
        cx.beginPath();
        cx.moveTo(8.2, 3.4);
        cx.lineTo(8.2, 6.8);
        cx.moveTo(15.8, 3.4);
        cx.lineTo(15.8, 6.8);
      }, '#5B6472', 1.8);
      for (let r = 0; r < 2; r++) {
        for (let c = 0; c < 3; c++) {
          dot(cx, 8.2 + c * 3.8, 13.0 + r * 3.2, 0.95, '#9AA3B2');
        }
      }
      break;

    case 'note':
      sketch(cx, () => {
        cx.beginPath();
        cx.roundRect(4.4, 4.2, 15.2, 15.6, 2.2);
      }, '#FFE28A', '#D9A520', 1.7);
      stroke(cx, () => {
        cx.beginPath();
        cx.moveTo(8.0, 9.2);
        cx.lineTo(16.0, 9.2);
        cx.moveTo(8.0, 12.6);
        cx.lineTo(15.0, 12.6);
        cx.moveTo(8.0, 16.0);
        cx.lineTo(12.6, 16.0);
      }, '#C68F12', 1.5);
      break;

    case 'book':
      sketch(cx, () => {
        cx.beginPath();
        cx.roundRect(4.6, 4.2, 14.8, 15.6, 1.8);
      }, '#8FA8FF', '#4C5BD4', 1.7);
      stroke(cx, () => {
        cx.beginPath();
        cx.moveTo(8.0, 4.4);
        cx.lineTo(8.0, 19.6);
      }, '#4C5BD4', 1.5);
      stroke(cx, () => {
        cx.beginPath();
        cx.moveTo(11.0, 9.0);
        cx.lineTo(16.0, 9.0);
        cx.moveTo(11.0, 12.6);
        cx.lineTo(16.0, 12.6);
      }, '#FFFFFF', 1.5);
      break;

    case 'coin':
      sketch(cx, () => {
        cx.beginPath();
        cx.ellipse(12, 12, 9.0, 8.8, 0.16, 0, Math.PI * 2);
        cx.closePath();
      }, '#FFD166', '#D9A520', 1.7);
      stroke(cx, () => {
        cx.beginPath();
        cx.ellipse(12, 12, 6.2, 6.0, 0.16, 0, Math.PI * 2);
        cx.closePath();
      }, '#E8B83A', 1.2);
      stroke(cx, () => {
        cx.beginPath();
        cx.moveTo(13.6, 9.0);
        cx.quadraticCurveTo(12.4, 8.0, 11.0, 8.6);
        cx.quadraticCurveTo(9.4, 9.4, 11.4, 11.4);
        cx.quadraticCurveTo(14.4, 12.2, 12.8, 14.2);
        cx.quadraticCurveTo(11.4, 15.4, 9.8, 14.2);
        cx.moveTo(12.0, 7.4);
        cx.lineTo(12.0, 16.4);
      }, '#B8860B', 1.9);
      break;

    case 'heart':
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(12, 19.2);
        cx.bezierCurveTo(4.8, 14.2, 3.6, 9.2, 6.4, 6.6);
        cx.bezierCurveTo(8.6, 4.6, 11.0, 5.8, 12, 7.8);
        cx.bezierCurveTo(13.0, 5.8, 15.4, 4.6, 17.6, 6.6);
        cx.bezierCurveTo(20.4, 9.2, 19.2, 14.2, 12, 19.2);
        cx.closePath();
      }, '#FF6B81', '#C84660', 1.6);
      break;

    case 'star': {
      const pts: number[] = [];
      for (let i = 0; i < 10; i++) {
        const r = i % 2 === 0 ? 9.2 : 4.2;
        const a = -Math.PI / 2 + (Math.PI * i) / 5;
        pts.push(12 + Math.cos(a) * r, 12 + Math.sin(a) * r);
      }
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(pts[0], pts[1]);
        for (let i = 2; i < pts.length; i += 2) {
          cx.lineTo(pts[i], pts[i + 1]);
        }
        cx.closePath();
      }, '#FFD166', '#D9A520', 1.6);
      break;
    }

    case 'music':
      sketch(cx, () => {
        cx.beginPath();
        cx.ellipse(8.2, 17.2, 2.6, 2.1, -0.35, 0, Math.PI * 2);
        cx.closePath();
      }, '#8FA8FF', '#4C5BD4', 1.5);
      stroke(cx, () => {
        cx.beginPath();
        cx.moveTo(10.4, 16.8);
        cx.lineTo(10.4, 5.8);
        cx.lineTo(18.2, 4.2);
        cx.lineTo(18.2, 15.0);
      }, '#4C5BD4', 1.8);
      sketch(cx, () => {
        cx.beginPath();
        cx.ellipse(15.8, 15.4, 2.4, 1.9, -0.35, 0, Math.PI * 2);
        cx.closePath();
      }, '#8FA8FF', '#4C5BD4', 1.5);
      break;

    case 'mail':
      sketch(cx, () => {
        cx.beginPath();
        cx.roundRect(3.6, 6.2, 16.8, 11.8, 2.0);
      }, '#FFFFFF', '#5B6472', 1.7);
      stroke(cx, () => {
        cx.beginPath();
        cx.moveTo(4.6, 7.6);
        cx.lineTo(12, 13.4);
        cx.lineTo(19.4, 7.6);
      }, '#5B6472', 1.5);
      break;

    case 'cart':
      stroke(cx, () => {
        cx.beginPath();
        cx.moveTo(3.2, 4.8);
        cx.lineTo(6.0, 4.8);
        cx.lineTo(8.4, 14.6);
        cx.lineTo(18.4, 14.6);
        cx.lineTo(20.2, 8.2);
        cx.lineTo(6.8, 8.2);
      }, '#4A5261', 1.8);
      dot(cx, 9.4, 18.2, 1.5, '#4A5261');
      dot(cx, 17.0, 18.2, 1.5, '#4A5261');
      break;

    case 'water':
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(12, 3.8);
        cx.bezierCurveTo(9.4, 8.2, 6.0, 11.8, 6.0, 15.4);
        cx.bezierCurveTo(6.0, 19.4, 8.8, 21.2, 12, 21.2);
        cx.bezierCurveTo(15.2, 21.2, 18.0, 19.4, 18.0, 15.4);
        cx.bezierCurveTo(18.0, 11.8, 14.6, 8.2, 12, 3.8);
        cx.closePath();
      }, '#5CB3FF', '#1E6FD0', 1.6);
      stroke(cx, () => {
        cx.beginPath();
        cx.moveTo(9.2, 14.8);
        cx.quadraticCurveTo(9.4, 17.4, 11.4, 18.2);
      }, '#FFFFFF', 1.6);
      break;

    case 'task':
      sketch(cx, () => {
        cx.beginPath();
        cx.roundRect(4.2, 4.2, 15.6, 15.6, 4.2);
      }, '#FFFFFF', '#A2AAB8', 1.8);
      break;

    case 'cat':
      // 两只三角小耳朵
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(4.8, 11.4);
        cx.lineTo(5.0, 3.6);
        cx.lineTo(10.2, 7.2);
        cx.closePath();
      }, '#FFB25C', '#D97706', 1.6);
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(19.2, 11.4);
        cx.lineTo(19.0, 3.6);
        cx.lineTo(13.8, 7.2);
        cx.closePath();
      }, '#FFB25C', '#D97706', 1.6);
      // 圆脸
      sketch(cx, () => {
        cx.beginPath();
        cx.ellipse(12, 13.2, 8.4, 7.8, 0, 0, Math.PI * 2);
        cx.closePath();
      }, '#FFC879', '#D97706', 1.7);
      // 眼睛
      dot(cx, 9.2, 12.6, 1.2, '#3A2412');
      dot(cx, 14.8, 12.6, 1.2, '#3A2412');
      // 鼻子与小嘴
      stroke(cx, () => {
        cx.beginPath();
        cx.moveTo(11.0, 15.0);
        cx.lineTo(13.0, 15.0);
        cx.moveTo(10.2, 16.4);
        cx.quadraticCurveTo(11.2, 17.5, 12, 16.4);
        cx.quadraticCurveTo(12.8, 17.5, 13.8, 16.4);
      }, '#9A4D1C', 1.3);
      break;

    case 'fish':
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(3.6, 12);
        cx.lineTo(7.8, 8.2);
        cx.lineTo(7.8, 15.8);
        cx.closePath();
      }, '#6EC3FF', '#1E6FD0', 1.6);
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(7.2, 12);
        cx.bezierCurveTo(11.0, 5.6, 17.6, 6.4, 20.2, 12);
        cx.bezierCurveTo(17.6, 17.6, 11.0, 18.4, 7.2, 12);
        cx.closePath();
      }, '#8FD4FF', '#1E6FD0', 1.6);
      dot(cx, 16.8, 11.2, 1.1, '#163B65');
      stroke(cx, () => {
        cx.beginPath();
        cx.moveTo(11.2, 9.4);
        cx.quadraticCurveTo(12.6, 12, 11.2, 14.6);
      }, '#4A9EE8', 1.2);
      break;

    case 'bowl':
      // 碗后冒出的粮粒小山
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(5.8, 11.8);
        cx.quadraticCurveTo(8.2, 6.4, 12, 6.4);
        cx.quadraticCurveTo(15.8, 6.4, 18.2, 11.8);
        cx.closePath();
      }, '#C47A3D', '#8A4B1C', 1.5);
      dot(cx, 10.0, 8.8, 0.9, '#F2C18D');
      dot(cx, 13.4, 8.4, 0.9, '#F2C18D');
      dot(cx, 12.0, 10.2, 0.9, '#F2C18D');
      // 碗身
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(3.2, 11.8);
        cx.lineTo(20.8, 11.8);
        cx.quadraticCurveTo(19.6, 19.4, 14.8, 20.0);
        cx.lineTo(9.2, 20.0);
        cx.quadraticCurveTo(4.4, 19.4, 3.2, 11.8);
        cx.closePath();
      }, '#FF8A7A', '#C8463C', 1.7);
      // 碗身小鱼纹
      stroke(cx, () => {
        cx.beginPath();
        cx.ellipse(11.8, 15.6, 2.2, 1.2, 0, 0, Math.PI * 2);
        cx.moveTo(9.6, 15.6);
        cx.lineTo(8.4, 14.6);
        cx.lineTo(8.4, 16.6);
        cx.lineTo(9.6, 15.6);
      }, '#FFFFFF', 1.2);
      break;

    case 'paw':
      sketch(cx, () => {
        cx.beginPath();
        cx.ellipse(12, 15.6, 5.6, 4.5, 0, 0, Math.PI * 2);
        cx.closePath();
      }, '#FF8FA3', '#C84660', 1.6);
      sketch(cx, () => {
        cx.beginPath();
        cx.arc(5.4, 9.6, 2.1, 0, Math.PI * 2);
        cx.closePath();
      }, '#FF8FA3', '#C84660', 1.5);
      sketch(cx, () => {
        cx.beginPath();
        cx.arc(9.8, 6.8, 2.1, 0, Math.PI * 2);
        cx.closePath();
      }, '#FF8FA3', '#C84660', 1.5);
      sketch(cx, () => {
        cx.beginPath();
        cx.arc(14.4, 6.8, 2.1, 0, Math.PI * 2);
        cx.closePath();
      }, '#FF8FA3', '#C84660', 1.5);
      sketch(cx, () => {
        cx.beginPath();
        cx.arc(18.8, 9.6, 2.1, 0, Math.PI * 2);
        cx.closePath();
      }, '#FF8FA3', '#C84660', 1.5);
      break;

    case 'cloud':
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(6.6, 18.4);
        cx.bezierCurveTo(2.6, 18.4, 2.2, 12.6, 6.0, 12.0);
        cx.bezierCurveTo(6.2, 7.2, 13.0, 5.6, 15.4, 9.4);
        cx.bezierCurveTo(20.0, 9.2, 21.4, 15.4, 17.8, 17.8);
        cx.closePath();
      }, '#F1F5FA', '#7C8BA1', 1.6);
      stroke(cx, () => {
        cx.beginPath();
        cx.moveTo(9.0, 11.4);
        cx.quadraticCurveTo(11.8, 9.6, 14.2, 11.2);
      }, '#FFFFFF', 1.5);
      break;

    case 'rain':
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(6.4, 14.6);
        cx.bezierCurveTo(2.8, 14.6, 2.6, 9.8, 6.0, 9.4);
        cx.bezierCurveTo(6.4, 5.2, 13.2, 4.0, 15.4, 7.4);
        cx.bezierCurveTo(19.6, 7.4, 20.6, 12.8, 17.4, 14.4);
        cx.closePath();
      }, '#DDE7F5', '#5B7396', 1.6);
      // 雨丝
      stroke(cx, () => {
        cx.beginPath();
        cx.moveTo(8.0, 16.4);
        cx.lineTo(6.8, 20.2);
        cx.moveTo(12.4, 16.4);
        cx.lineTo(11.2, 20.8);
        cx.moveTo(16.8, 16.4);
        cx.lineTo(15.6, 20.2);
      }, '#3B9BFF', 1.9);
      break;


    case 'train':
      // 车身（奶油色 + 红腰带）
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(3, 7);
        cx.quadraticCurveTo(3, 5.2, 5, 5.2);
        cx.lineTo(19, 5.2);
        cx.quadraticCurveTo(21, 5.2, 21, 7);
        cx.lineTo(21, 15.5);
        cx.quadraticCurveTo(21, 17, 19.5, 17);
        cx.lineTo(4.5, 17);
        cx.quadraticCurveTo(3, 17, 3, 15.5);
        cx.closePath();
      }, '#F6F1E7', '#8C7A5B', 1.5);
      // 红腰带
      sketch(cx, () => {
        cx.beginPath();
        cx.rect(3.2, 12.2, 17.6, 2.4);
        cx.closePath();
      }, '#E85D4A', '#B23A2C', 0.8);
      // 车窗
      for (let i = 0; i < 4; i++) {
        sketch(cx, () => {
          cx.beginPath();
          cx.rect(4.6 + i * 4.0, 6.8, 3.0, 4.0);
          cx.closePath();
        }, '#3A4A5C', '#22303E', 0.8);
      }
      // 车轮
      sketch(cx, () => { cx.beginPath(); cx.ellipse(7, 17.6, 1.7, 1.7, 0, 0, Math.PI * 2); cx.closePath(); }, '#5B6472', '#333B47', 1.1);
      sketch(cx, () => { cx.beginPath(); cx.ellipse(17, 17.6, 1.7, 1.7, 0, 0, Math.PI * 2); cx.closePath(); }, '#5B6472', '#333B47', 1.1);
      break;

    case 'duck':
      // 身体
      sketch(cx, () => {
        cx.beginPath();
        cx.ellipse(11.5, 14.2, 7.2, 5.6, 0, 0, Math.PI * 2);
        cx.closePath();
      }, '#FFD94D', '#D9A812', 1.6);
      // 头
      sketch(cx, () => {
        cx.beginPath();
        cx.ellipse(14.6, 8.2, 4.4, 4.2, 0, 0, Math.PI * 2);
        cx.closePath();
      }, '#FFE066', '#D9A812', 1.6);
      // 嘴
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(18.4, 8.0);
        cx.quadraticCurveTo(21.8, 8.6, 21.2, 10.0);
        cx.quadraticCurveTo(19.4, 10.8, 18.0, 9.8);
        cx.closePath();
      }, '#FF9F43', '#D9741A', 1.2);
      // 眼睛
      sketch(cx, () => { cx.beginPath(); cx.ellipse(14.6, 7.4, 0.85, 1.05, 0, 0, Math.PI * 2); cx.closePath(); }, '#2B3442', '#2B3442', 0.5);
      // 尾巴翘起
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(4.6, 13.2);
        cx.quadraticCurveTo(2.4, 10.6, 4.4, 9.6);
        cx.quadraticCurveTo(5.6, 11.4, 6.6, 12.0);
        cx.closePath();
      }, '#FFD94D', '#D9A812', 1.3);
      break;

    case 'washer':
      // 机身
      sketch(cx, () => {
        cx.beginPath();
        cx.rect(4.2, 3.6, 15.6, 16.8);
        cx.closePath();
      }, '#F2F5F8', '#8A96A5', 1.6);
      // 控制面板
      sketch(cx, () => {
        cx.beginPath();
        cx.rect(4.2, 3.6, 15.6, 3.4);
        cx.closePath();
      }, '#DDE5EC', '#8A96A5', 1.1);
      // 滚筒外圈
      sketch(cx, () => {
        cx.beginPath();
        cx.ellipse(12, 13.6, 5.4, 5.4, 0, 0, Math.PI * 2);
        cx.closePath();
      }, '#C9D6E2', '#6E7F92', 1.6);
      // 滚筒内衣物（彩色扇形）
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(12, 13.6);
        cx.arc(12, 13.6, 3.6, -0.4, 1.8);
        cx.closePath();
      }, '#7FB3E8', '#4A7FB5', 0.9);
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(12, 13.6);
        cx.arc(12, 13.6, 3.6, 1.8, 3.6);
        cx.closePath();
      }, '#F2A2C0', '#C25E85', 0.9);
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(12, 13.6);
        cx.arc(12, 13.6, 3.6, 3.6, 5.6);
        cx.closePath();
      }, '#9BD6A8', '#5C9A6C', 0.9);
      // 面板按钮
      sketch(cx, () => { cx.beginPath(); cx.ellipse(7.2, 5.3, 0.8, 0.8, 0, 0, Math.PI * 2); cx.closePath(); }, '#5B8DEF', '#3A63B0', 0.7);
      sketch(cx, () => { cx.beginPath(); cx.rect(12.4, 4.7, 5.4, 1.2); cx.closePath(); }, '#8A96A5', '#8A96A5', 0.5);
      break;

    case 'lamp':
      // 灯罩
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(7.2, 10.4);
        cx.lineTo(9.4, 4.2);
        cx.lineTo(14.6, 4.2);
        cx.lineTo(16.8, 10.4);
        cx.closePath();
      }, '#FFE3A3', '#D9A812', 1.6);
      // 灯杆
      stroke(cx, () => {
        cx.beginPath();
        cx.moveTo(12, 10.4);
        cx.lineTo(12, 17.6);
      }, '#8A96A5', 1.9);
      // 底座
      sketch(cx, () => {
        cx.beginPath();
        cx.ellipse(12, 18.6, 5.2, 1.6, 0, 0, Math.PI * 2);
        cx.closePath();
      }, '#C9D6E2', '#6E7F92', 1.4);
      // 灯光
      sketch(cx, () => sparklePath(cx, 19.0, 5.0, 2.0), '#FFF2B2', '#D9A812', 1.0);
      sketch(cx, () => sparklePath(cx, 4.8, 6.4, 1.6), '#FFF2B2', '#D9A812', 1.0);
      break;

    case 'onigiri':
      // 饭团（三角）
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(12, 4.0);
        cx.quadraticCurveTo(12.8, 4.0, 13.4, 5.0);
        cx.lineTo(20.0, 16.6);
        cx.quadraticCurveTo(20.8, 18.4, 18.8, 18.4);
        cx.lineTo(5.2, 18.4);
        cx.quadraticCurveTo(3.2, 18.4, 4.0, 16.6);
        cx.lineTo(10.6, 5.0);
        cx.quadraticCurveTo(11.2, 4.0, 12, 4.0);
        cx.closePath();
      }, '#FBF7EF', '#B9A98C', 1.6);
      // 海苔
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(8.6, 12.6);
        cx.lineTo(15.4, 12.6);
        cx.lineTo(16.6, 18.4);
        cx.lineTo(7.4, 18.4);
        cx.closePath();
      }, '#3E5C4B', '#263D31', 1.2);
      break;


    case 'car_key':
      // 钥匙头（圆角矩形）
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(6.4, 4.0);
        cx.lineTo(17.6, 4.0);
        cx.quadraticCurveTo(20.0, 4.0, 20.0, 6.4);
        cx.lineTo(20.0, 11.2);
        cx.quadraticCurveTo(20.0, 13.6, 17.6, 13.6);
        cx.lineTo(6.4, 13.6);
        cx.quadraticCurveTo(4.0, 13.6, 4.0, 11.2);
        cx.lineTo(4.0, 6.4);
        cx.quadraticCurveTo(4.0, 4.0, 6.4, 4.0);
        cx.closePath();
      }, '#4A5568', '#2B3442', 1.6);
      // 车钥匙按键（两个圆点）
      sketch(cx, () => { cx.beginPath(); cx.ellipse(8.6, 8.8, 1.5, 1.5, 0, 0, Math.PI * 2); cx.closePath(); }, '#9AA5B5', '#5B6472', 0.9);
      sketch(cx, () => { cx.beginPath(); cx.ellipse(14.4, 8.8, 1.5, 1.5, 0, 0, Math.PI * 2); cx.closePath(); }, '#9AA5B5', '#5B6472', 0.9);
      // 钥匙齿
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(10.4, 13.6);
        cx.lineTo(10.4, 19.6);
        cx.lineTo(13.6, 19.6);
        cx.lineTo(13.6, 13.6);
        cx.closePath();
      }, '#C9D6E2', '#6E7F92', 1.4);
      stroke(cx, () => {
        cx.beginPath();
        cx.moveTo(13.6, 16.4); cx.lineTo(15.6, 16.4);
        cx.moveTo(13.6, 18.4); cx.lineTo(15.2, 18.4);
      }, '#6E7F92', 1.1);
      break;

    case 'id_card':
      // 卡片
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(4.0, 5.6);
        cx.lineTo(20.0, 5.6);
        cx.quadraticCurveTo(21.2, 5.6, 21.2, 6.8);
        cx.lineTo(21.2, 17.2);
        cx.quadraticCurveTo(21.2, 18.4, 20.0, 18.4);
        cx.lineTo(4.0, 18.4);
        cx.quadraticCurveTo(2.8, 18.4, 2.8, 17.2);
        cx.lineTo(2.8, 6.8);
        cx.quadraticCurveTo(2.8, 5.6, 4.0, 5.6);
        cx.closePath();
      }, '#EAF2FB', '#7FA3CC', 1.6);
      // 头像（圆 + 肩）
      sketch(cx, () => { cx.beginPath(); cx.ellipse(8.0, 10.2, 2.1, 2.1, 0, 0, Math.PI * 2); cx.closePath(); }, '#B9CFE8', '#7FA3CC', 1.1);
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(4.8, 16.4);
        cx.quadraticCurveTo(8.0, 12.4, 11.2, 16.4);
        cx.closePath();
      }, '#B9CFE8', '#7FA3CC', 1.1);
      // 文字行
      stroke(cx, () => {
        cx.beginPath();
        cx.moveTo(13.6, 9.4); cx.lineTo(18.6, 9.4);
        cx.moveTo(13.6, 12.0); cx.lineTo(18.6, 12.0);
        cx.moveTo(13.6, 14.6); cx.lineTo(16.8, 14.6);
      }, '#7FA3CC', 1.2);
      break;

    case 'power_bank':
      // 机身
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(6.4, 3.6);
        cx.lineTo(17.6, 3.6);
        cx.quadraticCurveTo(19.6, 3.6, 19.6, 5.6);
        cx.lineTo(19.6, 18.4);
        cx.quadraticCurveTo(19.6, 20.4, 17.6, 20.4);
        cx.lineTo(6.4, 20.4);
        cx.quadraticCurveTo(4.4, 20.4, 4.4, 18.4);
        cx.lineTo(4.4, 5.6);
        cx.quadraticCurveTo(4.4, 3.6, 6.4, 3.6);
        cx.closePath();
      }, '#5B6472', '#333B47', 1.6);
      // 电量格
      for (let i = 0; i < 3; i++) {
        sketch(cx, () => {
          cx.beginPath();
          cx.rect(7.2, 6.0 + i * 2.0, 2.4, 1.2);
          cx.closePath();
        }, '#7CFC9A', '#4CAF6A', 0.7);
      }
      // 闪电标
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(12.8, 12.0);
        cx.lineTo(10.4, 16.4);
        cx.lineTo(12.4, 16.4);
        cx.lineTo(11.2, 19.6);
        cx.lineTo(14.4, 14.8);
        cx.lineTo(12.4, 14.8);
        cx.closePath();
      }, '#FFD94D', '#D9A812', 1.0);
      break;

    case 'watch':
      // 表带
      sketch(cx, () => {
        cx.beginPath();
        cx.rect(9.2, 1.8, 5.6, 5.0);
        cx.closePath();
      }, '#8A96A5', '#5B6472', 1.3);
      sketch(cx, () => {
        cx.beginPath();
        cx.rect(9.2, 17.2, 5.6, 5.0);
        cx.closePath();
      }, '#8A96A5', '#5B6472', 1.3);
      // 表盘
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(7.2, 6.4);
        cx.lineTo(16.8, 6.4);
        cx.quadraticCurveTo(18.8, 6.4, 18.8, 8.4);
        cx.lineTo(18.8, 15.6);
        cx.quadraticCurveTo(18.8, 17.6, 16.8, 17.6);
        cx.lineTo(7.2, 17.6);
        cx.quadraticCurveTo(5.2, 17.6, 5.2, 15.6);
        cx.lineTo(5.2, 8.4);
        cx.quadraticCurveTo(5.2, 6.4, 7.2, 6.4);
        cx.closePath();
      }, '#2B3442', '#141B28', 1.6);
      // 屏幕
      sketch(cx, () => {
        cx.beginPath();
        cx.rect(7.4, 8.6, 9.2, 6.8);
        cx.closePath();
      }, '#7FB3E8', '#4A7FB5', 0.9);
      // 时间
      stroke(cx, () => {
        cx.beginPath();
        cx.moveTo(12, 10.0); cx.lineTo(12, 12.0); cx.lineTo(13.8, 12.8);
      }, '#FFFFFF', 1.2);
      break;

    case 'glasses':
      // 左镜片
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(3.2, 9.6);
        cx.lineTo(9.6, 9.6);
        cx.quadraticCurveTo(10.4, 9.6, 10.4, 10.8);
        cx.lineTo(10.0, 15.2);
        cx.quadraticCurveTo(9.6, 17.6, 6.4, 17.6);
        cx.quadraticCurveTo(3.2, 17.6, 2.8, 15.2);
        cx.closePath();
      }, '#BFE3F5', '#4A7FB5', 1.5);
      // 右镜片
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(14.4, 9.6);
        cx.lineTo(20.8, 9.6);
        cx.lineTo(21.2, 15.2);
        cx.quadraticCurveTo(20.8, 17.6, 17.6, 17.6);
        cx.quadraticCurveTo(14.4, 17.6, 14.0, 15.2);
        cx.lineTo(13.6, 10.8);
        cx.quadraticCurveTo(13.6, 9.6, 14.4, 9.6);
        cx.closePath();
      }, '#BFE3F5', '#4A7FB5', 1.5);
      // 鼻梁 + 镜腿
      stroke(cx, () => {
        cx.beginPath();
        cx.moveTo(10.4, 10.4); cx.quadraticCurveTo(12, 9.2, 13.6, 10.4);
        cx.moveTo(3.2, 9.6); cx.lineTo(1.6, 7.6);
        cx.moveTo(20.8, 9.6); cx.lineTo(22.4, 7.6);
      }, '#4A7FB5', 1.4);
      break;

    case 'earbuds':
      // 左耳机
      sketch(cx, () => {
        cx.beginPath();
        cx.ellipse(7.6, 9.2, 3.2, 3.6, 0, 0, Math.PI * 2);
        cx.closePath();
      }, '#F2F5F8', '#8A96A5', 1.5);
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(7.6, 12.4);
        cx.lineTo(7.6, 18.4);
        cx.quadraticCurveTo(7.6, 20.0, 6.0, 20.0);
        cx.quadraticCurveTo(4.8, 20.0, 4.8, 18.4);
        cx.lineTo(4.8, 12.4);
        cx.closePath();
      }, '#F2F5F8', '#8A96A5', 1.5);
      // 右耳机
      sketch(cx, () => {
        cx.beginPath();
        cx.ellipse(16.4, 9.2, 3.2, 3.6, 0, 0, Math.PI * 2);
        cx.closePath();
      }, '#F2F5F8', '#8A96A5', 1.5);
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(16.4, 12.4);
        cx.lineTo(16.4, 18.4);
        cx.quadraticCurveTo(16.4, 20.0, 18.0, 20.0);
        cx.quadraticCurveTo(19.2, 20.0, 19.2, 18.4);
        cx.lineTo(19.2, 12.4);
        cx.closePath();
      }, '#F2F5F8', '#8A96A5', 1.5);
      // 出音孔
      sketch(cx, () => { cx.beginPath(); cx.ellipse(7.6, 9.2, 1.3, 1.3, 0, 0, Math.PI * 2); cx.closePath(); }, '#5B6472', '#333B47', 0.7);
      sketch(cx, () => { cx.beginPath(); cx.ellipse(16.4, 9.2, 1.3, 1.3, 0, 0, Math.PI * 2); cx.closePath(); }, '#5B6472', '#333B47', 0.7);
      break;

    case 'bottle':
      // 瓶盖
      sketch(cx, () => {
        cx.beginPath();
        cx.rect(9.6, 2.4, 4.8, 2.4);
        cx.closePath();
      }, '#7BAF8E', '#4A7A5C', 1.3);
      // 瓶身
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(8.4, 4.8);
        cx.lineTo(15.6, 4.8);
        cx.lineTo(16.4, 8.0);
        cx.lineTo(16.4, 19.2);
        cx.quadraticCurveTo(16.4, 20.8, 14.4, 20.8);
        cx.lineTo(9.6, 20.8);
        cx.quadraticCurveTo(7.6, 20.8, 7.6, 19.2);
        cx.lineTo(7.6, 8.0);
        cx.closePath();
      }, '#A8DCF5', '#5B9BC4', 1.5);
      // 水位线
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(7.6, 12.0);
        cx.quadraticCurveTo(10.0, 11.2, 12.0, 12.0);
        cx.quadraticCurveTo(14.0, 12.8, 16.4, 12.0);
        cx.lineTo(16.4, 19.2);
        cx.quadraticCurveTo(16.4, 20.8, 14.4, 20.8);
        cx.lineTo(9.6, 20.8);
        cx.quadraticCurveTo(7.6, 20.8, 7.6, 19.2);
        cx.closePath();
      }, '#6FB8DF', '#4A8AB0', 1.1);
      break;

    case 'wallet':
      // 钱包体
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(4.0, 6.4);
        cx.lineTo(20.0, 6.4);
        cx.quadraticCurveTo(21.2, 6.4, 21.2, 7.6);
        cx.lineTo(21.2, 17.6);
        cx.quadraticCurveTo(21.2, 18.8, 20.0, 18.8);
        cx.lineTo(4.0, 18.8);
        cx.quadraticCurveTo(2.8, 18.8, 2.8, 17.6);
        cx.lineTo(2.8, 7.6);
        cx.quadraticCurveTo(2.8, 6.4, 4.0, 6.4);
        cx.closePath();
      }, '#C89B6E', '#8F6A42', 1.6);
      // 翻盖
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(2.8, 9.6);
        cx.lineTo(21.2, 9.6);
        cx.lineTo(21.2, 7.6);
        cx.quadraticCurveTo(21.2, 6.4, 20.0, 6.4);
        cx.lineTo(4.0, 6.4);
        cx.quadraticCurveTo(2.8, 6.4, 2.8, 7.6);
        cx.closePath();
      }, '#D9B58A', '#8F6A42', 1.2);
      // 按扣
      sketch(cx, () => { cx.beginPath(); cx.ellipse(16.4, 13.2, 1.6, 1.6, 0, 0, Math.PI * 2); cx.closePath(); }, '#F5E6C8', '#8F6A42', 1.1);
      break;

    case 'key':
      // 钥匙环
      sketch(cx, () => {
        cx.beginPath();
        cx.ellipse(8.0, 8.0, 4.4, 4.4, 0, 0, Math.PI * 2);
        cx.closePath();
      }, '#FFD94D', '#D9A812', 1.6);
      sketch(cx, () => { cx.beginPath(); cx.ellipse(8.0, 8.0, 2.0, 2.0, 0, 0, Math.PI * 2); cx.closePath(); }, '#FFF3D6', '#D9A812', 1.0);
      // 钥匙杆 + 齿
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(10.8, 10.8);
        cx.lineTo(19.6, 19.6);
        cx.lineTo(21.2, 18.0);
        cx.lineTo(19.6, 16.4);
        cx.lineTo(18.4, 17.6);
        cx.lineTo(16.8, 16.0);
        cx.lineTo(18.0, 14.8);
        cx.lineTo(16.4, 13.2);
        cx.lineTo(12.4, 12.4);
        cx.closePath();
      }, '#FFD94D', '#D9A812', 1.4);
      break;

    case 'phone_flat':
      // 机身
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(7.2, 2.8);
        cx.lineTo(16.8, 2.8);
        cx.quadraticCurveTo(18.4, 2.8, 18.4, 4.4);
        cx.lineTo(18.4, 19.6);
        cx.quadraticCurveTo(18.4, 21.2, 16.8, 21.2);
        cx.lineTo(7.2, 21.2);
        cx.quadraticCurveTo(5.6, 21.2, 5.6, 19.6);
        cx.lineTo(5.6, 4.4);
        cx.quadraticCurveTo(5.6, 2.8, 7.2, 2.8);
        cx.closePath();
      }, '#4A5568', '#2B3442', 1.6);
      // 屏幕
      sketch(cx, () => {
        cx.beginPath();
        cx.rect(7.4, 5.4, 9.2, 12.4);
        cx.closePath();
      }, '#BFE3F5', '#7FA3CC', 1.0);
      // Home 键
      sketch(cx, () => { cx.beginPath(); cx.ellipse(12, 19.4, 1.2, 1.2, 0, 0, Math.PI * 2); cx.closePath(); }, '#9AA5B5', '#5B6472', 0.8);
      break;

    case 'umbrella':
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(3.2, 12.0);
        cx.quadraticCurveTo(5.2, 4.8, 12, 4.8);
        cx.quadraticCurveTo(18.8, 4.8, 20.8, 12.0);
        cx.quadraticCurveTo(18.8, 10.4, 16.8, 12.0);
        cx.quadraticCurveTo(14.4, 10.4, 12, 12.0);
        cx.quadraticCurveTo(9.6, 10.4, 7.2, 12.0);
        cx.quadraticCurveTo(5.2, 10.4, 3.2, 12.0);
        cx.closePath();
      }, '#5CB3FF', '#1E6FD0', 1.7);
      stroke(cx, () => {
        cx.beginPath();
        cx.moveTo(12, 12.0);
        cx.lineTo(12, 18.8);
        cx.quadraticCurveTo(12, 20.8, 9.8, 20.6);
      }, '#5B6472', 1.9);
      break;

    case 'moon':
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(15.8, 3.6);
        cx.bezierCurveTo(7.2, 4.6, 4.6, 13.8, 11.2, 18.6);
        cx.bezierCurveTo(14.4, 21.0, 19.6, 19.4, 20.4, 15.6);
        cx.bezierCurveTo(15.2, 16.4, 12.6, 10.0, 15.8, 3.6);
        cx.closePath();
      }, '#FFD97D', '#D49A1E', 1.7);
      sketch(cx, () => sparklePath(cx, 18.0, 6.2, 2.2), '#FFF2B2', '#D49A1E', 1.1);
      break;

    case 'spark':
      sketch(cx, () => sparklePath(cx, 11.4, 11.6, 9.2), '#FFD166', '#D99614', 1.6);
      sketch(cx, () => sparklePath(cx, 18.8, 5.6, 3.0), '#FFE699', '#D99614', 1.2);
      sketch(cx, () => sparklePath(cx, 19.2, 18.4, 2.4), '#FFE699', '#D99614', 1.2);
      break;

    case 'flower':
      for (let i = 0; i < 5; i++) {
        const a = -Math.PI / 2 + (Math.PI * 2 * i) / 5;
        const px = 12 + Math.cos(a) * 5.2;
        const py = 11.2 + Math.sin(a) * 5.2;
        sketch(cx, () => {
          cx.beginPath();
          cx.ellipse(px, py, 3.6, 3.6, 0, 0, Math.PI * 2);
          cx.closePath();
        }, '#FF9EBB', '#D9577E', 1.4);
      }
      sketch(cx, () => {
        cx.beginPath();
        cx.arc(12, 11.2, 3.1, 0, Math.PI * 2);
        cx.closePath();
      }, '#FFD166', '#D99614', 1.3);
      break;

    case 'flame':
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(12.4, 3.2);
        cx.bezierCurveTo(16.8, 8.0, 19.6, 11.4, 18.8, 15.6);
        cx.bezierCurveTo(18.0, 20.2, 6.0, 21.0, 5.2, 15.6);
        cx.bezierCurveTo(4.6, 12.2, 7.0, 10.0, 8.2, 7.8);
        cx.quadraticCurveTo(9.4, 10.0, 10.2, 10.2);
        cx.quadraticCurveTo(9.6, 6.4, 12.4, 3.2);
        cx.closePath();
      }, '#FF8A4C', '#D94E1F', 1.6);
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(12.0, 12.0);
        cx.bezierCurveTo(14.8, 14.4, 14.4, 18.2, 12.0, 18.6);
        cx.bezierCurveTo(9.6, 18.2, 9.2, 14.6, 12.0, 12.0);
        cx.closePath();
      }, '#FFE066', '#F59E0B', 1.2);
      break;

    case 'leaf':
      sketch(cx, () => {
        cx.beginPath();
        cx.moveTo(5.2, 18.8);
        cx.bezierCurveTo(3.4, 9.6, 10.4, 3.8, 19.2, 4.8);
        cx.bezierCurveTo(19.8, 13.6, 13.8, 20.4, 5.2, 18.8);
        cx.closePath();
      }, '#86E39A', '#2E9E5B', 1.7);
      stroke(cx, () => {
        cx.beginPath();
        cx.moveTo(4.4, 20.2);
        cx.quadraticCurveTo(9.6, 13.2, 16.2, 7.4);
      }, '#2E9E5B', 1.6);
      break;

    case 'clock':
      sketch(cx, () => {
        cx.beginPath();
        cx.arc(12, 12.4, 8.8, 0, Math.PI * 2);
        cx.closePath();
      }, '#FFFFFF', '#4B7BD6', 1.8);
      stroke(cx, () => {
        cx.beginPath();
        cx.moveTo(12, 12.4);
        cx.lineTo(12, 7.2);
        cx.moveTo(12, 12.4);
        cx.lineTo(15.8, 13.8);
      }, '#4B7BD6', 2.0);
      break;

    case 'sleep':
      sketch(cx, () => {
        cx.beginPath();
        cx.ellipse(9.2, 15.4, 5.2, 4.8, 0, 0, Math.PI * 2);
        cx.closePath();
      }, '#C7D8FF', '#5B73D4', 1.5);
      stroke(cx, () => {
        cx.beginPath();
        cx.moveTo(12.8, 10.6);
        cx.lineTo(19.4, 10.6);
        cx.lineTo(13.0, 16.8);
        cx.lineTo(19.6, 16.8);
      }, '#4C5BD4', 1.9);
      stroke(cx, () => {
        cx.beginPath();
        cx.moveTo(16.4, 3.2);
        cx.lineTo(20.4, 3.2);
        cx.lineTo(16.6, 7.0);
        cx.lineTo(20.6, 7.0);
      }, '#8FA8FF', 1.6);
      break;

    case 'dot':
      sketch(cx, () => {
        cx.beginPath();
        cx.arc(12, 12, 5.0, 0, Math.PI * 2);
        cx.closePath();
      }, '#C7CEDB', '#A2AAB8', 1.2);
      break;

    default:
      sketch(cx, () => {
        cx.beginPath();
        cx.arc(12, 12, 5.0, 0, Math.PI * 2);
        cx.closePath();
      }, '#C7CEDB', '#A2AAB8', 1.2);
      break;
  }
}

const PIXEL_CACHE: Record<string, PixelMap> = {};

/** 直接在任意 Canvas 上下文上绘制贴纸（供 App 与桌面 @form 卡片共用） */
export function drawStickerToCanvas(ctx: CanvasRenderingContext2D, key: string, dim: number): void {
  ctx.clearRect(0, 0, dim, dim);
  ctx.save();
  ctx.translate(dim / 2, dim / 2);
  ctx.rotate(tiltFor(key) * Math.PI / 180);
  ctx.translate(-dim / 2, -dim / 2);
  const pad = dim * 0.11;
  const k = (dim - pad * 2) / 24;
  ctx.translate(pad, pad);
  ctx.scale(k, k);
  // 柔和投影，让贴纸像真的贴在纸上
  ctx.save();
  ctx.shadowColor = 'rgba(60,40,10,0.20)';
  ctx.shadowBlur = 2.6;
  ctx.shadowOffsetY = 1.4;
  drawKey(ctx, key);
  ctx.restore();
  // 再画一遍干净本体，抵消阴影造成的发灰
  drawKey(ctx as CanvasRenderer, key);
  ctx.restore();
}

function roundRectPath(cx: Cx, x: number, y: number, w: number, h: number, r: number): void {
  cx.beginPath();
  cx.moveTo(x + r, y);
  cx.arcTo(x + w, y, x + w, y + h, r);
  cx.arcTo(x + w, y + h, x, y + h, r);
  cx.arcTo(x, y + h, x, y, r);
  cx.arcTo(x, y, x + w, y, r);
  cx.closePath();
}

/**
 * 获取某个贴纸 key 的透明底 PixelMap（带白色模切边、微倾斜与轮廓投影）。
 * 离屏 Canvas 以 px 单位绘制以保证高清，结果按 key@sizePx 缓存，重复获取零开销。
 */
export function getStickerPixelMap(key: string, dimVp: number): PixelMap | null {
  try {
    const sizePx = Math.round(vp2px(dimVp));
    const cacheKey = `${key}@${sizePx}`;
    if (PIXEL_CACHE[cacheKey]) {
      return PIXEL_CACHE[cacheKey];
    }

    const off = new OffscreenCanvasRenderingContext2D(sizePx, sizePx, new RenderingContextSettings(true), LengthMetricsUnit.PX);
    // 使用 px 坐标绘制
    const cx = off;
    cx.clearRect(0, 0, sizePx, sizePx);

    cx.save();
    cx.translate(sizePx / 2, sizePx / 2);
    cx.rotate(tiltFor(key) * Math.PI / 180);
    cx.translate(-sizePx / 2, -sizePx / 2);

    // 留 6% 呼吸边距给白色模切边与阴影
    const pad = sizePx * 0.07;
    const k = (sizePx - pad * 2) / 24;
    cx.translate(pad, pad);
    cx.scale(k, k);

    // 投影（在 24 坐标系内给一点 y 偏移与柔化模糊）
    cx.save();
    cx.shadowColor = 'rgba(15,23,42,0.18)';
    cx.shadowBlur = 2.4;
    cx.shadowOffsetY = 1.3;
    drawKey(cx, key);
    cx.restore();

    // 再画一遍干净的彩色本体，抵消阴影叠加在内部造成的浑浊感
    drawKey(cx, key);
    cx.restore();

    const pm = cx.getPixelMap(0, 0, sizePx, sizePx);
    PIXEL_CACHE[cacheKey] = pm;
    return pm;
  } catch (e) {
    return null;
  }
}

export { tiltFor, drawKey };
