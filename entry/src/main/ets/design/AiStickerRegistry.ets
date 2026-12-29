/**
 * AI 贴纸注册表：把 LLM 生成的 StickerSpec 挂到一个进程级 key 空间，
 * 让 StickerGlyph / RichStickerText / CustomCardRenderer 都能像内置贴纸一样按 key 取图。
 *
 * key 规则：ai:<spec.key>。内置贴纸 key 永远不带冒号，两者互不冲突。
 * 同名 AI 贴纸后写覆盖（LLM 重新生成同形象时自然替换）。
 */

import { StickerSpec, getSpecPixelMap, normalizeStickerSpec } from './AiStickerArt';
import { getStickerPixelMap, isStickerKey } from './StickerArt';

const AI_PREFIX = 'ai:';
const REGISTRY: Record<string, StickerSpec> = {};

export function aiStickerKey(specKey: string): string {
  return `${AI_PREFIX}${specKey}`;
}

export function isAiStickerKey(key: string): boolean {
  return key.startsWith(AI_PREFIX);
}

/** 原始 specKey（去掉 ai: 前缀）；非 AI key 原样返回 */
export function aiSpecKeyOf(key: string): string {
  return isAiStickerKey(key) ? key.substring(AI_PREFIX.length) : key;
}

/**
 * 把 LLM 输出的 StickerSpec JSON 字符串注册进表。
 * 非法 JSON 返回 null（调用方忽略即可，不影响卡片创建）。
 */
export function registerAiSticker(rawJson: string, fallbackKey: string = 'ai_sticker'): string | null {
  if (!rawJson || rawJson.trim().length === 0) {
    return null;
  }
  const spec = normalizeStickerSpec(rawJson, fallbackKey);
  if (spec === null) {
    return null;
  }
  REGISTRY[aiStickerKey(spec.key)] = spec;
  return aiStickerKey(spec.key);
}

/**
 * 从 DSL 的 stickerSpecJson + stickerSpecKey 恢复（卡片刷新/桌面端进程重启后）。
 * 注册成功返回 AI key；否则返回 null 让调用方回落到内置贴纸。
 */
export function ensureAiSticker(specJson: string, specKey: string): string | null {
  if (!specJson || specJson.length === 0) {
    return null;
  }
  const key = specKey.length > 0 ? aiSpecKeyOf(specKey) : '';
  if (key.length > 0 && REGISTRY[aiStickerKey(key)] !== undefined) {
    return aiStickerKey(key);
  }
  return registerAiSticker(specJson, key.length > 0 ? key : 'ai_sticker');
}

/** 统一取图入口：AI 贴纸走 getSpecPixelMap，内置走 getStickerPixelMap。 */
export function stickerPixelMapFor(key: string, dimVp: number): PixelMap | null {
  if (isAiStickerKey(key)) {
    const spec = REGISTRY[key];
    return spec !== undefined ? getSpecPixelMap(spec, dimVp) : null;
  }
  return getStickerPixelMap(key, dimVp);
}

/** 是否为可渲染的贴纸 key（内置或已注册的 AI）；纯查表，不触发光栅化 */
export function isRenderableSticker(key: string): boolean {
  if (isAiStickerKey(key)) {
    return REGISTRY[key] !== undefined;
  }
  return isStickerKey(key);
}

/** 测试辅助：清空注册表 */
export function clearAiStickers(): void {
  const keys = Object.keys(REGISTRY);
  for (let i = 0; i < keys.length; i++) {
    delete REGISTRY[keys[i]];
  }
}
