/**
 * 组件树 DSL（路径 B）：LLM 输出「组件树 + 样式 + 动效声明」JSON，
 * 端侧用通用渲染器递归渲染，让 AI 能创造全新卡片布局（不再局限于预置模板）。
 *
 * 节点格式（CardNode）：
 * {
 *   "type": "column" | "row" | "text" | "sticker" | "spacer" | "divider" | "button",
 *   // 容器（column/row）
 *   "children": CardNode[],
 *   "gap": number,                 // 子节点间距 vp
 *   // 文本
 *   "text": string,
 *   "size": number,                // 字号
 *   "weight": "normal" | "medium" | "bold",
 *   "color": string,               // HEX
 *   // 贴纸
 *   "sticker": string,             // 已有贴纸 key（sun/duck/train/...）
 *   "dim": number,                 // 贴纸尺寸 vp
 *   // 通用样式
 *   "bg": string,                  // 背景色 HEX
 *   "radius": number,              // 圆角
 *   "pad": number,                 // 内边距（四边统一）
 *   "w": number | "full",          // 宽度 vp 或 full
 *   "h": number,                   // 高度 vp
 *   "align": "start" | "center" | "end",  // 交叉轴对齐
 *   // 按钮
 *   "action": "increment",         // 点击行为（目前仅 increment 打卡）
 *   // 动效
 *   "motion": "slide_loop" | "rotate_loop" | "float_loop" | "pulse_loop" | "blink_loop"
 * }
 *
 * 卡片根（CustomCardSpec）：
 * { "title": string, "bg": [c1, c2], "children": CardNode[] }
 *
 * 所有数值均有上限、颜色必须 HEX、深度/节点数有限制，非法节点直接跳过。
 */

export type NodeMotion = 'none' | 'slide_loop' | 'rotate_loop' | 'float_loop' | 'pulse_loop' | 'blink_loop';

export interface CardNode {
  type: string;
  children: CardNode[];
  gap: number;
  text: string;
  size: number;
  weight: string;
  color: string;
  sticker: string;
  dim: number;
  bg: string;
  radius: number;
  pad: number;
  w: number;        // -1 表示 full
  h: number;        // -1 表示未指定
  align: string;
  action: string;
  motion: NodeMotion;
}

export interface CustomCardSpec {
  title: string;
  bgTop: string;
  bgBottom: string;
  children: CardNode[];
}

const MAX_DEPTH = 5;
const MAX_CHILDREN = 10;
const MAX_TEXT_LEN = 60;
const HEX_RE = /^#([0-9A-Fa-f]{3}|[0-9A-Fa-f]{6}|[0-9A-Fa-f]{8})$/;
const NODE_TYPES: string[] = ['column', 'row', 'text', 'sticker', 'spacer', 'divider', 'button'];
const MOTIONS: string[] = ['none', 'slide_loop', 'rotate_loop', 'float_loop', 'pulse_loop', 'blink_loop'];

function clamp(v: number, lo: number, hi: number): number {
  return v < lo ? lo : (v > hi ? hi : v);
}

function num(obj: Record<string, Object>, key: string, fallback: number): number {
  const v = obj[key];
  return typeof v === 'number' && Number.isFinite(v) ? v as number : fallback;
}

function str(obj: Record<string, Object>, key: string, fallback: string): string {
  const v = obj[key];
  return typeof v === 'string' ? v as string : fallback;
}

function colorOf(obj: Record<string, Object>, key: string, fallback: string): string {
  const v = str(obj, key, fallback);
  return HEX_RE.test(v) ? v : fallback;
}

function emptyNode(type: string): CardNode {
  return {
    type: type, children: [], gap: 6, text: '', size: 13, weight: 'normal',
    color: '#2B3442', sticker: '', dim: 40, bg: '', radius: 0, pad: 0,
    w: -2, h: -1, align: 'start', action: '', motion: 'none'
  };
}

function normalizeNode(raw: Object, depth: number): CardNode | null {
  if (depth > MAX_DEPTH || raw === null || typeof raw !== 'object') {
    return null;
  }
  const obj = raw as Record<string, Object>;
  const type = str(obj, 'type', '');
  if (NODE_TYPES.indexOf(type) < 0) {
    return null;
  }
  const node = emptyNode(type);
  node.gap = clamp(num(obj, 'gap', 6), 0, 32);
  node.text = str(obj, 'text', '').substring(0, MAX_TEXT_LEN);
  node.size = clamp(num(obj, 'size', 13), 8, 64);
  const weight = str(obj, 'weight', 'normal');
  node.weight = weight === 'bold' || weight === 'medium' ? weight : 'normal';
  node.color = colorOf(obj, 'color', '#2B3442');
  node.sticker = str(obj, 'sticker', '').replace(/[^a-zA-Z0-9_]/g, '').substring(0, 24);
  node.dim = clamp(num(obj, 'dim', 40), 12, 120);
  node.bg = colorOf(obj, 'bg', '');
  node.radius = clamp(num(obj, 'radius', 0), 0, 40);
  node.pad = clamp(num(obj, 'pad', 0), 0, 32);
  const wRaw = obj['w'];
  node.w = wRaw === 'full' ? -1 : (typeof wRaw === 'number' ? clamp(wRaw as number, 8, 400) : -2);
  node.h = clamp(num(obj, 'h', -1), -1, 400);
  const align = str(obj, 'align', 'start');
  node.align = align === 'center' || align === 'end' ? align : 'start';
  node.action = str(obj, 'action', '') === 'increment' ? 'increment' : '';
  const motion = str(obj, 'motion', 'none');
  node.motion = (MOTIONS.indexOf(motion) >= 0 ? motion : 'none') as NodeMotion;

  const childrenRaw = obj['children'];
  if (Array.isArray(childrenRaw)) {
    const arr = childrenRaw as Object[];
    for (let i = 0; i < arr.length && node.children.length < MAX_CHILDREN; i++) {
      const child = normalizeNode(arr[i], depth + 1);
      if (child !== null) {
        node.children.push(child);
      }
    }
  }
  return node;
}

/** 把 LLM 输出的原始 JSON 收敛为合法 CustomCardSpec，失败返回 null */
export function normalizeCustomCard(rawJson: string): CustomCardSpec | null {
  let parsed: Object | null = null;
  try {
    parsed = JSON.parse(rawJson) as Object;
  } catch (e) {
    return null;
  }
  if (parsed === null || typeof parsed !== 'object') {
    return null;
  }
  const root = parsed as Record<string, Object>;
  const childrenRaw = root['children'];
  if (!Array.isArray(childrenRaw)) {
    return null;
  }
  const children: CardNode[] = [];
  const arr = childrenRaw as Object[];
  for (let i = 0; i < arr.length && children.length < MAX_CHILDREN; i++) {
    const child = normalizeNode(arr[i], 0);
    if (child !== null) {
      children.push(child);
    }
  }
  if (children.length === 0) {
    return null;
  }
  // bg 支持字符串数组 [c1, c2] 或单色字符串
  let bgTop = '#F7F9FB';
  let bgBottom = '#FFFFFF';
  const bgRaw = root['bg'];
  if (Array.isArray(bgRaw)) {
    const bgArr = bgRaw as Object[];
    if (bgArr.length >= 2 && typeof bgArr[0] === 'string' && typeof bgArr[1] === 'string') {
      const c1 = bgArr[0] as string;
      const c2 = bgArr[1] as string;
      if (HEX_RE.test(c1) && HEX_RE.test(c2)) {
        bgTop = c1;
        bgBottom = c2;
      }
    }
  } else if (typeof bgRaw === 'string' && HEX_RE.test(bgRaw as string)) {
    bgTop = bgRaw as string;
    bgBottom = bgRaw as string;
  }
  return {
    title: str(root, 'title', '自定义卡片').substring(0, 12),
    bgTop: bgTop,
    bgBottom: bgBottom,
    children: children
  };
}
