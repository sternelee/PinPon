/**
 * 组件树 DSL 渲染器：把 CustomCardSpec 递归渲染成 ArkUI 组件树。
 * 让 AI 能自由组合布局（容器/文本/贴纸/按钮/动效），不再局限于预置模板。
 */

import { CardNode, CustomCardSpec, NodeMotion, normalizeCustomCard } from './CustomCardDsl';
import { StickerGlyph } from './JournalStickerCard';
import { WidgetRepository } from '../data/WidgetRepository';
import { ensureAiSticker } from '../../design/AiStickerRegistry';

@Component
export struct CustomCardRenderer {
  @Prop specJson: string = '';
  @Prop widgetId: string = '';
  @Prop stickerSpecJson: string = '';
  @State parsed: CustomCardSpec | null = null;
  @State motionValue: number = 0;

  aboutToAppear(): void {
    // 卡片携带 AI 贴纸时先注册（桌面进程重启后内存表为空，须从 DSL 恢复）
    if (this.stickerSpecJson.length > 0) {
      ensureAiSticker(this.stickerSpecJson, '');
    }
    // 必须走 normalizeCustomCard：裸 JSON.parse 的对象字段可能是 undefined
    // （如 row 节点没填 bg 时 node.bg.length 会抛 TypeError）
    this.parsed = normalizeCustomCard(this.specJson);
    // 统一动效驱动：0→1 往返循环，各节点按 motion 类型映射到不同变换
    animateTo({ duration: 2200, iterations: -1, curve: Curve.EaseInOut, playMode: PlayMode.Alternate }, () => {
      this.motionValue = 1;
    });
  }

  private bgColors(): Array<[string, number]> {
    if (this.parsed !== null) {
      return [[this.parsed!.bgTop, 0.0], [this.parsed!.bgBottom, 1.0]];
    }
    return [['#F7F9FB', 0.0], ['#FFFFFF', 1.0]];
  }

  private safeChildren(): CardNode[] {
    return this.parsed !== null ? this.parsed!.children : [];
  }

  private motionOffset(m: NodeMotion): number {
    if (m === 'slide_loop') {
      return (this.motionValue - 0.5) * 40;
    }
    if (m === 'float_loop') {
      return (this.motionValue - 0.5) * 12;
    }
    return 0;
  }

  private motionAngle(m: NodeMotion): number {
    return m === 'rotate_loop' ? this.motionValue * 360 : 0;
  }

  private motionOpacity(m: NodeMotion): number {
    if (m === 'pulse_loop') {
      return 0.55 + this.motionValue * 0.45;
    }
    if (m === 'blink_loop') {
      return this.motionValue > 0.5 ? 1.0 : 0.45;
    }
    return 1.0;
  }

  @Builder
  renderNode(node: CardNode) {
    if (node.type === 'text') {
      Text(node.text)
        .fontSize(node.size)
        .fontWeight(node.weight === 'bold' ? FontWeight.Bold : (node.weight === 'medium' ? FontWeight.Medium : FontWeight.Normal))
        .fontColor(node.color)
        .maxLines(3)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .opacity(this.motionOpacity(node.motion))
        .translate({ y: this.motionOffset(node.motion) })
    } else if (node.type === 'sticker') {
      if (node.sticker.length > 0) {
        StickerGlyph({ stickerKey: node.sticker, dim: node.dim })
          .translate({ x: this.motionOffset(node.motion), y: node.motion === 'float_loop' ? this.motionOffset(node.motion) : 0 })
          .rotate({ angle: this.motionAngle(node.motion) })
          .opacity(this.motionOpacity(node.motion))
      }
    } else if (node.type === 'spacer') {
      Blank()
        .layoutWeight(1)
    } else if (node.type === 'divider') {
      Divider()
        .color(node.color)
        .strokeWidth(1)
        .width('100%')
    } else if (node.type === 'button') {
      Text(node.text)
        .fontSize(node.size)
        .fontWeight(FontWeight.Medium)
        .fontColor(node.color)
        .backgroundColor(node.bg && node.bg.length > 0 ? node.bg : '#34A853')
        .borderRadius(node.radius > 0 ? node.radius : 14)
        .padding({ left: 14, right: 14, top: 6, bottom: 6 })
        .onClick(() => {
          if (node.action === 'increment' && this.widgetId.length > 0) {
            const repo = WidgetRepository.getInstance(this.getUIContext().getHostContext()!);
            repo.logProgress(this.widgetId, 'increment', 1);
          }
        })
    } else if (node.type === 'row') {
      Row({ space: node.gap }) {
        ForEach(node.children || [], (child: CardNode, idx: number) => {
          this.renderNode(child)
        }, (child: CardNode, idx: number) => `${idx}_${child.type}_${child.text}`)
      }
      .alignItems(node.align === 'center' ? VerticalAlign.Center : (node.align === 'end' ? VerticalAlign.Bottom : VerticalAlign.Top))
      .backgroundColor(node.bg && node.bg.length > 0 ? node.bg : Color.Transparent)
      .borderRadius(node.radius)
      .padding(node.pad)
      .width(node.w === -1 ? '100%' : (node.w > 0 ? node.w : '100%'))
      .opacity(this.motionOpacity(node.motion))
    } else {
      // column
      Column({ space: node.gap }) {
        ForEach(node.children || [], (child: CardNode, idx: number) => {
          this.renderNode(child)
        }, (child: CardNode, idx: number) => `${idx}_${child.type}_${child.text}`)
      }
      .alignItems(node.align === 'center' ? HorizontalAlign.Center : (node.align === 'end' ? HorizontalAlign.End : HorizontalAlign.Start))
      .backgroundColor(node.bg && node.bg.length > 0 ? node.bg : Color.Transparent)
      .borderRadius(node.radius)
      .padding(node.pad)
      .width(node.w === -1 ? '100%' : (node.w > 0 ? node.w : '100%'))
      .opacity(this.motionOpacity(node.motion))
    }
  }

  build() {
    Column({ space: 8 }) {
      ForEach(this.safeChildren(), (child: CardNode, idx: number) => {
        this.renderNode(child)
      }, (child: CardNode, idx: number) => `${idx}_${child.type}`)
    }
    .width('100%')
    .height('100%')
    .padding(14)
    .alignItems(HorizontalAlign.Start)
    .linearGradient({
      angle: 160,
      colors: this.bgColors()
    })
  }
}
