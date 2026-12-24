/**
 * AI 生成贴纸：LLM 输出「矢量绘制指令集」JSON，端侧用通用 Canvas 渲染器画出来。
 *
 * 不走生图模型（局域网 LLM 不支持），而是让 LLM 直接生成绘制代码——
 * 纯文本、可缓存、与现有 39 款手绘贴纸风格统一（24×24 坐标系 + 白边 + 描边 + 投影）。
 *
 * 指令集格式（StickerSpec）：
 * {
 *   "key": "scarf_cat",
 *   "paths": [
 *     { "fill": "#F5A623", "stroke": "#C47F0E", "lw": 1.6,
 *       "ops": [ ["M",12,4], ["Q",18,4,18,10], ["L",18,16], ["Z"] ] },
 *     { "fill": "#E8613A", "stroke": "#B23A2C", "lw": 1.2,
 *       "ops": [ ["M",6,12], ["L",18,12], ["L",18,15], ["L",6,15], ["Z"] ] }
 *   ]
 * }
 *
 * ops 指令（24×24 坐标系）：
 *   ["M",x,y]            moveTo
 *   ["L",x,y]            lineTo
 *   ["Q",cx,cy,x,y]      quadraticCurveTo
 *   ["C",c1x,c1y,c2x,c2y,x,y]  bezierCurveTo
 *   ["A",x,y,rx,ry,rot,start,end]  ellipse（圆弧/圆，角度制）
 *   ["R",x,y,w,h]        rect
 *   ["Z"]                closePath
 */

import { LengthMetricsUnit } from '@kit.ArkUI';

export interface StickerPath {
  fill: string;        // 填充色（空串表示仅描边）
  stroke: string;      // 描边色
  lw: number;          // 描边宽度
  ops: number[][];     // 指令集（首元素为指令码的数字编码，见 OP 常量）
}

export interface StickerSpec {
  key: string;
  paths: StickerPath[];
}

// 指令码（用数字避免 ArkTS 字符串 union 类型麻烦）
export const OP_M = 1;   // moveTo x y
export const OP_L = 2;   // lineTo x y
export const OP_Q = 3;   // quadraticCurveTo cx cy x y
export const OP_C = 4;   // bezierCurveTo c1x c1y c2x c2y x y
export const OP_E = 5;   // ellipse x y rx ry startAngle endAngle（弧度）
export const OP_R = 6;   // rect x y w h
export const OP_Z = 7;   // closePath

const MAX_PATHS = 24;
const MAX_OPS_PER_PATH = 48;
const MAX_COORD = 32;   // 坐标上限（24 坐标系留边）

function clamp(v: number, lo: number, hi: number): number {
  return v < lo ? lo : (v > hi ? hi : v);
}

function isHexColor(s: string): boolean {
  return /^#([0-9A-Fa-f]{3}|[0-9A-Fa-f]{6}|[0-9A-Fa-f]{8})$/.test(s);
}

/**
 * 把 LLM 输出的原始 JSON 收敛为合法 StickerSpec。
 * 非法路径/指令直接丢弃，绝不抛异常；全部非法时返回 null（调用方回退到已有贴纸）。
 */
export function normalizeStickerSpec(rawJson: string, fallbackKey: string): StickerSpec | null {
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
  const keyRaw = root['key'];
  const key = typeof keyRaw === 'string' && keyRaw.trim().length > 0
    ? keyRaw.trim().replace(/[^a-zA-Z0-9_]/g, '_').substring(0, 32)
    : fallbackKey;
  const pathsRaw = root['paths'];
  if (!Array.isArray(pathsRaw)) {
    return null;
  }
  const paths: StickerPath[] = [];
  const arr = pathsRaw as Object[];
  for (let i = 0; i < arr.length && paths.length < MAX_PATHS; i++) {
    const item = arr[i] as Record<string, Object>;
    if (item === null || typeof item !== 'object') {
      continue;
    }
    const fillRaw = item['fill'];
    const strokeRaw = item['stroke'];
    const lwRaw = item['lw'];
    const opsRaw = item['ops'];
    const fill = typeof fillRaw === 'string' && isHexColor(fillRaw) ? fillRaw : '';
    const stroke = typeof strokeRaw === 'string' && isHexColor(strokeRaw) ? strokeRaw : '#333333';
    const lw = typeof lwRaw === 'number' && Number.isFinite(lwRaw) ? clamp(lwRaw, 0.4, 4) : 1.6;
    if (!Array.isArray(opsRaw)) {
      continue;
    }
    const ops: number[][] = [];
    const opsArr = opsRaw as Object[];
    for (let j = 0; j < opsArr.length && ops.length < MAX_OPS_PER_PATH; j++) {
      const op = opsArr[j];
      if (!Array.isArray(op)) {
        continue;
      }
      const nums = (op as Object[]).map((v: Object) => typeof v === 'number' && Number.isFinite(v) ? v as number : NaN);
      if (nums.length === 0 || nums.some((n: number) => Number.isNaN(n))) {
        continue;
      }
      const code = nums[0];
      // 按指令码校验参数个数并收敛坐标
      if (code === OP_Z) {
        ops.push([OP_Z]);
      } else if ((code === OP_M || code === OP_L) && nums.length >= 3) {
        ops.push([code, clamp(nums[1], -MAX_COORD, MAX_COORD), clamp(nums[2], -MAX_COORD, MAX_COORD)]);
      } else if (code === OP_Q && nums.length >= 5) {
        ops.push([code, clamp(nums[1], -MAX_COORD, MAX_COORD), clamp(nums[2], -MAX_COORD, MAX_COORD),
          clamp(nums[3], -MAX_COORD, MAX_COORD), clamp(nums[4], -MAX_COORD, MAX_COORD)]);
      } else if (code === OP_C && nums.length >= 7) {
        ops.push([code, clamp(nums[1], -MAX_COORD, MAX_COORD), clamp(nums[2], -MAX_COORD, MAX_COORD),
          clamp(nums[3], -MAX_COORD, MAX_COORD), clamp(nums[4], -MAX_COORD, MAX_COORD),
          clamp(nums[5], -MAX_COORD, MAX_COORD), clamp(nums[6], -MAX_COORD, MAX_COORD)]);
      } else if (code === OP_E && nums.length >= 7) {
        ops.push([code, clamp(nums[1], -MAX_COORD, MAX_COORD), clamp(nums[2], -MAX_COORD, MAX_COORD),
          clamp(Math.abs(nums[3]), 0.2, MAX_COORD), clamp(Math.abs(nums[4]), 0.2, MAX_COORD),
          nums[5], nums[6]]);
      } else if (code === OP_R && nums.length >= 5) {
        ops.push([code, clamp(nums[1], -MAX_COORD, MAX_COORD), clamp(nums[2], -MAX_COORD, MAX_COORD),
          clamp(Math.abs(nums[3]), 0.2, MAX_COORD), clamp(Math.abs(nums[4]), 0.2, MAX_COORD)]);
      }
    }
    if (ops.length > 0) {
      paths.push({ fill: fill, stroke: stroke, lw: lw, ops: ops });
    }
  }
  if (paths.length === 0) {
    return null;
  }
  return { key: key, paths: paths };
}

/** 把 StickerSpec 画到任意 Canvas 上下文（24×24 坐标系，调用方已完成缩放/倾斜/投影） */
export function drawStickerSpecToCanvas(cx: OffscreenCanvasRenderingContext2D, spec: StickerSpec): void {
  for (let i = 0; i < spec.paths.length; i++) {
    const p = spec.paths[i];
    cx.beginPath();
    for (let j = 0; j < p.ops.length; j++) {
      const op = p.ops[j];
      const code = op[0];
      if (code === OP_M) {
        cx.moveTo(op[1], op[2]);
      } else if (code === OP_L) {
        cx.lineTo(op[1], op[2]);
      } else if (code === OP_Q) {
        cx.quadraticCurveTo(op[1], op[2], op[3], op[4]);
      } else if (code === OP_C) {
        cx.bezierCurveTo(op[1], op[2], op[3], op[4], op[5], op[6]);
      } else if (code === OP_E) {
        cx.ellipse(op[1], op[2], op[3], op[4], 0, op[5], op[6]);
      } else if (code === OP_R) {
        cx.rect(op[1], op[2], op[3], op[4]);
      } else if (code === OP_Z) {
        cx.closePath();
      }
    }
    if (p.fill.length > 0) {
      cx.fillStyle = p.fill;
      cx.fill();
    }
    cx.strokeStyle = p.stroke;
    cx.lineWidth = p.lw;
    cx.lineJoin = 'round';
    cx.lineCap = 'round';
    cx.stroke();
  }
}

const SPEC_PIXEL_CACHE: Record<string, PixelMap> = {};

/** AI 贴纸的透明底 PixelMap（带微倾斜与轮廓投影），按 spec.key@sizePx 缓存 */
export function getSpecPixelMap(spec: StickerSpec, dimVp: number, tiltDeg: number = -4): PixelMap | null {
  try {
    const sizePx = Math.round(vp2px(dimVp));
    const cacheKey = `${spec.key}@${sizePx}`;
    if (SPEC_PIXEL_CACHE[cacheKey]) {
      return SPEC_PIXEL_CACHE[cacheKey];
    }
    const cx: OffscreenCanvasRenderingContext2D = new OffscreenCanvasRenderingContext2D(sizePx, sizePx, new RenderingContextSettings(true), LengthMetricsUnit.PX);
    cx.clearRect(0, 0, sizePx, sizePx);
    cx.save();
    cx.translate(sizePx / 2, sizePx / 2);
    cx.rotate(tiltDeg * Math.PI / 180);
    cx.translate(-sizePx / 2, -sizePx / 2);
    const pad = sizePx * 0.07;
    const k = (sizePx - pad * 2) / 24;
    cx.translate(pad, pad);
    cx.scale(k, k);
    cx.save();
    cx.shadowColor = 'rgba(15,23,42,0.18)';
    cx.shadowBlur = 2.4;
    cx.shadowOffsetY = 1.3;
    drawStickerSpecToCanvas(cx, spec);
    cx.restore();
    drawStickerSpecToCanvas(cx, spec);
    cx.restore();
    const pm = cx.getPixelMap(0, 0, sizePx, sizePx);
    SPEC_PIXEL_CACHE[cacheKey] = pm;
    return pm;
  } catch (e) {
    return null;
  }
}
