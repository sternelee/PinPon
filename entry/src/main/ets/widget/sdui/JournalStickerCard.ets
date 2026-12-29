import { getStickerPixelMap } from '../../design/StickerArt';
import { stickerPixelMapFor } from '../../design/AiStickerRegistry';
import { JournalItem, parseJournalItems, toggleJournalTasksJson } from '../model/WidgetDsl';

/**
 * 手帐内联片段：文字或贴纸。
 * 贴纸用 ImageSpan 嵌入 Text 文字流，跟文字一起换行（与参考图 Day to Day 卡片一致）。
 */
export class JournalSegment {
  kind: string = '';   // 'text' | 'sticker' | 'task'
  text: string = '';
  sticker: string = '';
  item: JournalItem | null = null;

  constructor(kind: string, text: string = '', sticker: string = '', item: JournalItem | null = null) {
    this.kind = kind;
    this.text = text;
    this.sticker = sticker;
    this.item = item;
  }
}

export interface JournalStyle {
  ink: string;
  soft: string;
  mutedDone: string;
}

function postJournalToggle(owner: Object, widgetId: string, taskId: string): void {
  postCardAction(owner, {
    action: 'message',
    params: {
      action: 'toggle_journal_task',
      taskId: taskId,
      widget_id: widgetId,
      step: 1
    }
  });
}

function weekdayLabel(date: Date): string {
  const names: string[] = ['星期日', '星期一', '星期二', '星期三', '星期四', '星期五', '星期六'];
  return names[date.getDay()];
}

/** 独立小贴纸组件（标题旁装饰用，卡片与 App 内预览共用）；stickerKey 支持内置 key 与 ai:xxx（LLM 生成） */
@Component
export struct StickerGlyph {
  @Prop stickerKey: string = 'dot';
  @Prop dim: number = 20;

  build() {
    Column() {
      if (this.pm() !== null) {
        ImageSpan(this.pm()!)
          .width(this.dim)
          .height(this.dim)
          .verticalAlign(ImageSpanAlignment.CENTER)
      }
    }
    .width(this.dim + 2)
    .height(this.dim + 2)
    .justifyContent(FlexAlign.Center)
    .hitTestBehavior(HitTestMode.None)
  }

  /** 内置与 AI 贴纸统一取图（两者均有 PixelMap 缓存，重复调用只是查表） */
  private pm(): PixelMap | null {
    return stickerPixelMapFor(this.stickerKey, this.dim);
  }
}

/**
 * 手绘风手帐卡片（对齐参考图 Day to Day）：
 * 整段正文是「一个 Text」，文字用 Span、贴纸用 ImageSpan 内联混排，随文字自然换行：
 *   今天是 ☀ 晴天。还有：📱 给妈妈打电话、👟 跑步。别忘了：🎁 给丽娜的礼物、🦷 牙医 15:00。
 *   ✅ 做完的：做完幻灯片
 * 点事项原地划线并变绿勾贴纸。
 */
@Component
export struct JournalStickerCard {
  @Prop widgetId: string = '';
  @Prop title: string = '今日手帐';
  @Prop tasksJson: string = '';
  @Prop weatherTitle: string = '晴天';
  @Prop weatherIcon: string = 'sun';
  @Prop leadText: string = '今天是';
  @Prop planText: string = '还有：';
  @Prop laterText: string = '别忘了：';
  @Prop preset: string = 'sunset_paper';
  @Prop isWidgetCard: boolean = true;
  @Prop forceWide: boolean = false;
  @Prop lockedWide: boolean = false;
  @Prop interactive: boolean = true;
  onToggle: (updatedTasksJson: string, current: number, target: number) => void = () => {};

  @State private items: JournalItem[] = [];
  @State private isWide: boolean = true;
  @State private dim: number = 20;

  aboutToAppear(): void {
    this.items = parseJournalItems(this.tasksJson);
    this.isWide = this.lockedWide ? this.forceWide : true;
  }

  private bodyTasks(group: string): JournalItem[] {
    const out: JournalItem[] = [];
    for (let i = 0; i < this.items.length; i++) {
      if (this.items[i].group === group) {
        out.push(this.items[i]);
      }
    }
    return out;
  }

  private doneItems(): JournalItem[] {
    const out: JournalItem[] = [];
    for (let i = 0; i < this.items.length; i++) {
      if (this.items[i].done) {
        out.push(this.items[i]);
      }
    }
    return out;
  }

  private doneCount(): number {
    return this.doneItems().length;
  }

  private focusTask(): JournalItem | null {
    for (let i = 0; i < this.items.length; i++) {
      if (!this.items[i].done) {
        return this.items[i];
      }
    }
    return this.items.length > 0 ? this.items[0] : null;
  }

  private handleToggle(taskId: string): void {
    if (!this.interactive) {
      return;
    }
    const next = toggleJournalTasksJson(this.tasksJson, taskId);
    this.items = parseJournalItems(next.json);
    if (this.isWidgetCard) {
      postJournalToggle(this, this.widgetId, taskId);
    } else {
      this.onToggle(next.json, next.current, next.target);
    }
  }

  private cInk(): string {
    return '#3A3128';
  }

  private cSoft(): string {
    return '#8C7F6F';
  }

  private cDone(): string {
    return '#A99B88';
  }

  build() {
    if (this.lockedWide ? this.forceWide : this.isWide) {
      this.wideLayout()
    } else {
      this.narrowLayout()
    }
  }

  /** 宽版：整段正文一个 Text，贴纸与文字内联混排 */
  @Builder
  private wideLayout() {
    Column() {
      Text(`${new Date().getMonth() + 1}月${new Date().getDate()}日 ${weekdayLabel(new Date())}`)
        .fontSize(10.5)
        .fontColor(this.cSoft())
        .width('100%')
        .height(14)
        .margin({ bottom: 2 })

      // ===== 正文句流 =====
      Text() {
        // 「今天是」
        Span(this.leadText)
          .fontSize(15.5)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.cSoft())
        // 天气贴纸
        ImageSpan(getStickerPixelMap(this.weatherIcon, this.dim)!)
          .width(this.dim)
          .height(this.dim)
          .verticalAlign(ImageSpanAlignment.CENTER)
          .margin({ left: 1.5, right: 1.5 })
        // 「晴天。」
        Span(this.weatherTitle + '。')
          .fontSize(16.5)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.cInk())

        // 「还有：」
        if (this.bodyTasks('plan').length > 0) {
          Span(this.planText)
            .fontSize(15.5)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.cSoft())
          this.taskGroup('plan')
        }

        // 「别忘了：」
        if (this.bodyTasks('later').length > 0) {
          Span(this.laterText)
            .fontSize(15.5)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.cSoft())
          this.taskGroup('later')
        }
      }
      .width('100%')
      .layoutWeight(1)
      .lineHeight(27)

      // ===== 底部已办汇总（同样内联贴纸） =====
      Text() {
        ImageSpan(getStickerPixelMap('check', 16)!)
          .width(16)
          .height(16)
          .verticalAlign(ImageSpanAlignment.CENTER)
          .margin({ right: 3 })
        Span('做完的：')
          .fontSize(11.5)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.cSoft())
        if (this.doneItems().length > 0) {
          Span(this.doneItems().slice(0, 3).map((d: JournalItem) => d.label).join('、'))
            .fontSize(11.5)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.cDone())
            .decoration({ type: TextDecorationType.LineThrough, color: this.cDone() })
        } else {
          Span('还没有，点上面的事项打勾')
            .fontSize(11.5)
            .fontColor(this.cSoft())
        }
      }
      .width('100%')
      .maxLines(1)
      .textOverflow({ overflow: TextOverflow.Ellipsis })
      .margin({ top: 2 })
    }
    .width('100%')
    .height('100%')
    .padding({ left: 16, right: 14, top: 10, bottom: 10 })
    .alignItems(HorizontalAlign.Start)
    .clip(true)
  }

  /** 一组事项：事项贴纸 + 可点文字（划线态用绿勾贴纸），以「、」或「。」分隔 */
  @Builder
  private taskGroup(group: string) {
    ForEach(this.bodyTasks(group), (it: JournalItem, idx: number) => {
      ImageSpan(getStickerPixelMap(it.done ? 'check' : it.icon, this.dim)!)
        .width(this.dim)
        .height(this.dim)
        .verticalAlign(ImageSpanAlignment.CENTER)
        .margin({ left: 1.5, right: 1 })
      Span(it.label + (it.time.length > 0 ? ' ' + it.time : ''))
        .fontSize(16)
        .fontWeight(it.done ? FontWeight.Medium : FontWeight.Bold)
        .fontColor(it.done ? this.cDone() : this.cInk())
        .decoration({
          type: it.done ? TextDecorationType.LineThrough : TextDecorationType.None,
          color: this.cDone()
        })
        .onClick(this.interactive ? () => {
          this.handleToggle(it.id);
        } : undefined)
      Span(idx === this.bodyTasks(group).length - 1 ? '。' : '、')
        .fontSize(16)
        .fontWeight(FontWeight.Bold)
        .fontColor(idx === this.bodyTasks(group).length - 1 ? this.cInk() : this.cSoft())
    }, (it: JournalItem) => `${it.id}_${it.done}_${it.time}`)
  }

  /** 窄版 2×2：天气贴纸 + 今日焦点事项 */
  @Builder
  private narrowLayout() {
    Column() {
      Text() {
        ImageSpan(getStickerPixelMap(this.weatherIcon, 30)!)
          .width(30)
          .height(30)
          .verticalAlign(ImageSpanAlignment.CENTER)
      }
      .width(36)
      .height(34)
      .alignSelf(ItemAlign.Start)

      Text() {
        Span('今天是')
          .fontSize(15.5)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.cSoft())
        Span(this.weatherTitle)
          .fontSize(16.5)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.cInk())
      }
      .width('100%')
      .margin({ top: 6 })

      Blank()

      Column({ space: 5 }) {
        Text() {
          if (this.focusTask() !== null) {
            ImageSpan(getStickerPixelMap(this.focusTask()!.done ? 'check' : this.focusTask()!.icon, 20)!)
              .width(20)
              .height(20)
              .verticalAlign(ImageSpanAlignment.CENTER)
              .margin({ right: 3 })
            Span(this.focusTask()!.label)
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.cInk())
          } else {
            Span('全部做完啦')
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor(this.cInk())
          }
        }
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        Row()
          .width('100%')
          .height(1.5)
          .backgroundColor('rgba(120,90,50,0.30)')
        Text() {
          Span(`${weekdayLabel(new Date())} · ${this.items.length} 件中做完 ${this.doneCount()} 件`)
            .fontSize(10)
            .fontColor('#8C7F6F')
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height('100%')
    .padding({ left: 16, right: 14, top: 14, bottom: 14 })
    .alignItems(HorizontalAlign.Start)
    .clip(true)
    .onClick(this.interactive
      ? () => {
        const targetId = this.focusTask() !== null ? this.focusTask()!.id : '';
        this.handleToggle(targetId);
      }
      : undefined)
  }
}
