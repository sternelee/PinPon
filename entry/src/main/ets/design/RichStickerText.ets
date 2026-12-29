import {
  resolveStickerKey, stickerKeyForEmoji, splitEmojiRuns
} from './StickerArt';
import { aiStickerKey, isRenderableSticker, stickerPixelMapFor } from './AiStickerRegistry';

export class StickerToken {
  kind: string = '';   // 'text' | 'sticker'
  value: string = '';  // 文本内容或贴纸 key
  constructor(kind: string, value: string) {
    this.kind = kind;
    this.value = value;
  }
}

/**
 * 把任意文本解析成 RichToken[]：
 * - 支持 `:sticker[sun]` / `sticker[water]` 显式指令（pi-bunny 的 DSL 写法）
 * - 支持 `:ai[key]` 显式指令：引用 LLM 生成的贴纸（须已通过 registerAiSticker 注册，未注册则原样保留文本）
 * - 支持直接出现的 emoji 字符（如 💧🐱☀️🌧️🏃✅），自动映射到矢量贴纸
 * - 未闭合的 `:sticker[...`（流式中途）暂不吞字，等闭合后再解析
 */
export function parseStickerTokens(input: string): StickerToken[] {
  const out: StickerToken[] = [];
  if (!input || input.length === 0) {
    return out;
  }

  let i = 0;
  const n = input.length;
  let textBuf = '';

  const flushText = (): void => {
    if (textBuf.length === 0) {
      return;
    }
    const runs = splitEmojiRuns(textBuf);
    for (let r = 0; r < runs.length; r++) {
      const run = runs[r];
      if (!run.isEmoji) {
        if (run.value.length > 0) {
          out.push(new StickerToken('text', run.value));
        }
      } else {
        // 可能是复合 emoji 或连续 emoji：先按整个 emoji 簇解析；若是多个独立 emoji 连写，拆成多个贴纸
        const whole = stickerKeyForEmoji(run.value);
        const chars = Array.from(run.value);
        // 判断是不是「多个独立 emoji 拼接」（例如 💧💧 或 🌧️⛱️）：简单启发式——含 VS16 或长度>2 且无 ZWJ 时逐簇处理
        if (run.value.indexOf('\u200d') < 0 && resolveStickerKey(run.value) === null && run.value.length >= 2) {
          // 重新按非合并方式扫描：每个 emoji 字符带尾随修饰符(不含 ZWJ 连接的下一个 emoji)
          const sub = splitEmojiRunsLoose(run.value);
          for (let k = 0; k < sub.length; k++) {
            const sk = resolveStickerKey(sub[k]) ?? 'dot';
            out.push(new StickerToken('sticker', sk));
          }
        } else {
          out.push(new StickerToken('sticker', whole));
        }
      }
    }
    textBuf = '';
  };

  while (i < n) {
    // 匹配 :ai[key] —— AI 生成贴纸（仅已注册时生效，流式中途/未注册不吞字）
    if (input[i] === ':' && input.substring(i, i + 4) === ':ai[') {
      const aiClose = input.indexOf(']', i + 4);
      if (aiClose > i + 4 && aiClose - i <= 40 && input.substring(i + 4, aiClose).indexOf('\n') < 0) {
        const aiKey = aiStickerKey(input.substring(i + 4, aiClose).trim());
        if (isRenderableSticker(aiKey)) {
          flushText();
          out.push(new StickerToken('sticker', aiKey));
          i = aiClose + 1;
          continue;
        }
      }
    }
    // 匹配 :sticker[xxx] 或 sticker[xxx]
    const isColon = input[i] === ':' && input.substring(i, i + 9) === ':sticker[';
    const isBare = input[i] === 's' && input.substring(i, i + 8) === 'sticker[' &&
      (i === 0 || input[i - 1] === ' ' || input[i - 1] === '\n');
    if (isColon || isBare) {
      const openIdx = input.indexOf('[', i);
      const closeIdx = input.indexOf(']', openIdx + 1);
      // 防止跨行或超长误吞普通文字（如数组下标）
      if (closeIdx > openIdx && closeIdx - openIdx <= 40 && input.substring(openIdx + 1, closeIdx).indexOf('\n') < 0) {
        const inner = input.substring(openIdx + 1, closeIdx).trim();
        const key = resolveStickerKey(inner);
        if (key !== null) {
          flushText();
          out.push(new StickerToken('sticker', key));
          i = closeIdx + 1;
          continue;
        }
      }
    }
    textBuf += input[i];
    i += 1;
  }
  flushText();
  return out;
}

function splitEmojiRunsLoose(chunk: string): string[] {
  // chunk 不含 ZWJ（外层已判断），只需把每个码元连同紧跟的 VS16(0xFE0F)/键帽(0x20E3) 归为一个 emoji
  const res: string[] = [];
  let i = 0;
  while (i < chunk.length) {
    const c = chunk.charCodeAt(i);
    const isSurrogatePair = c >= 0xD800 && c <= 0xDBFF && i + 1 < chunk.length;
    const step = isSurrogatePair ? 2 : 1;
    let unit = chunk.substring(i, i + step);
    i += step;
    while (i < chunk.length) {
      const m = chunk.charCodeAt(i);
      if (m === 0xFE0F || m === 0x20E3 || (m >= 0x1F3FB && m <= 0x1F3FF)) {
        unit += chunk[i];
        i += 1;
      } else {
        break;
      }
    }
    res.push(unit);
  }
  return res;
}

/**
 * RichStickerText —— 用单个原生 Text 把文字 Span 与贴纸 ImageSpan 混合排版。
 * 贴纸作为行内盒模型随文字一起换行，垂直方向与文字行居中（ImageSpanAlignment.CENTER）。
 */
@Component
export struct RichStickerText {
  @Prop @Watch('rebuild') text: string = '';
  @Prop fontSize: number = 15.5;
  @Prop lineHeight: number = 23;
  @Prop fontColor: string = '#101625';
  @Prop fontWeight: FontWeight = FontWeight.Normal;
  @Prop letterSpacing: number = 0;
  @Prop stickerScale: number = 1.3; // 贴纸边长相对字号的倍数
  @Prop maxLines: number = 100;

  @State tokens: StickerToken[] = [];
  @State pixels: (PixelMap | null)[] = [];

  aboutToAppear(): void {
    this.rebuild();
  }

  rebuild(): void {
    const list = parseStickerTokens(this.text);
    const dim = this.fontSize * this.stickerScale;
    const pms: (PixelMap | null)[] = [];
    for (let i = 0; i < list.length; i++) {
      if (list[i].kind === 'sticker') {
        pms.push(stickerPixelMapFor(list[i].value, dim));
      } else {
        pms.push(null);
      }
    }
    this.tokens = list;
    this.pixels = pms;
  }

  build() {
    Text() {
      ForEach(this.tokens, (t: StickerToken, idx: number) => {
        if (t.kind === 'text') {
          Span(t.value)
            .fontSize(this.fontSize)
            .fontColor(this.fontColor)
            .fontWeight(this.fontWeight)
            .letterSpacing(this.letterSpacing)
        } else {
          if (this.pixels[idx] !== null) {
            ImageSpan(this.pixels[idx]!)
              .width(this.fontSize * this.stickerScale)
              .height(this.fontSize * this.stickerScale)
              .verticalAlign(ImageSpanAlignment.CENTER)
              .margin({ left: 2.5, right: 2.5 })
          }
        }
      }, (t: StickerToken, idx: number) => `${idx}_${t.kind}_${t.value}`)
    }
    .fontSize(this.fontSize)
    .lineHeight(this.lineHeight)
    .fontColor(this.fontColor)
    .fontWeight(this.fontWeight)
    .width('100%')
    .maxLines(this.maxLines)
  }
}

/**
 * 纯文本转义版本（用于 Text 拼接或不可直接混排处）：把已知 emoji / :sticker[x] 移除或转为中文可读词，供测试校验。
 */
export function stripStickerSyntax(text: string): string {
  const tokens = parseStickerTokens(text);
  return tokens.filter((t) => t.kind === 'text').map((t) => t.value).join('');
}
