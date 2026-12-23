import { common } from '@kit.AbilityKit';
import { promptAction } from '@kit.ArkUI';
import { WidgetDsl } from '../../widget/model/WidgetDsl';
import { WidgetRepository } from '../../widget/data/WidgetRepository';
import { WidgetPreview } from '../../widget/components/WidgetPreview';
import { PinToDesktopButton } from '../../widget/components/PinToDesktopButton';
import { PinTokens, botById } from '../../design/PinTokens';

export class CardListItem {
  key: string = '';
  dsl: WidgetDsl | null = null;
  onScreen: boolean = false;
}

/**
 * Widgets Tab：极简 2 列卡片流 + 单卡详情（参考视频风格）。
 * 审查修正：
 *  - 上屏状态直接用 widgets.on_screen 列（listWidgets 一次带回），不再逐卡 getBoundFormIds；
 *  - 去掉 onVisibleAreaChange（每次比例跨越都触发），改为父组件传入 active + @Watch 只在切到本 Tab 时刷新；
 *  - 轮播 key 加 onScreen/版本号，确保 WaterFlow 复用时 onScreen 标签能刷新。
 */
@Component
export struct CardsTab {
  @State items: CardListItem[] = [];
  @State selected: WidgetDsl | null = null;
  @Prop bundleName: string = '';
  @Prop @Watch('onActiveChange') active: boolean = false;
  @Prop refreshTick: number = 0;
  private reloading: boolean = false;
  private version: number = 0;

  aboutToAppear(): void {
    this.reload();
  }

  private onActiveChange(): void {
    if (this.active) {
      this.reload();
    }
  }

  private ctx(): common.Context {
    return this.getUIContext().getHostContext() as common.Context;
  }

  private async reload(): Promise<void> {
    if (this.reloading) {
      return;
    }
    this.reloading = true;
    try {
      const repo = WidgetRepository.getInstance(this.ctx());
      const list = await repo.listWidgets();
      const items: CardListItem[] = [];
      // 已上屏的排前面
      const onScreenIds = await repo.listOnScreenIds();
      for (let i = 0; i < list.length; i++) {
        const it = new CardListItem();
        this.version += 1;
        it.key = `${list[i].widgetId}_${this.version}`;
        it.dsl = list[i];
        it.onScreen = onScreenIds.indexOf(list[i].widgetId) >= 0;
        items.push(it);
      }
      items.sort((a: CardListItem, b: CardListItem) => (b.onScreen ? 1 : 0) - (a.onScreen ? 1 : 0));
      this.items = items;
      if (this.selected !== null) {
        for (let i = 0; i < items.length; i++) {
          if (items[i].dsl?.widgetId === this.selected!.widgetId) {
            this.selected = items[i].dsl;
          }
        }
      }
    } catch (e) {
      // ignore
    } finally {
      this.reloading = false;
    }
  }

  @Builder
  private tile(item: CardListItem) {
    Column({ space: 8 }) {
      WidgetPreview({ dsl: item.dsl, compact: true, showPinHint: false, forceSquare: true })
      Row({ space: 6 }) {
        Text(item.onScreen ? '● On screen' : 'Draft')
          .fontSize(10)
          .fontColor(item.onScreen ? PinTokens.success : PinTokens.textTertiary)
        Blank()
        Text(botById(item.dsl!.botId).name + ' · ' + item.dsl!.size)
          .fontSize(10)
          .fontColor(PinTokens.textTertiary)
      }
      .width('100%')
      .padding({ left: 4, right: 4 })
    }
    .width('100%')
    .onClick(() => {
      this.selected = item.dsl;
    })
  }

  @Builder
  private detailPage(w: WidgetDsl) {
    Column() {
      // 顶部导航：← 标题（右侧 ···）
      Row() {
        Text('‹')
          .fontSize(28)
          .fontWeight(FontWeight.Lighter)
          .fontColor(PinTokens.textPrimary)
          .width(32)
          .onClick(() => {
            this.selected = null;
          })
        Text(w.title)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(PinTokens.textPrimary)
        Blank()
        Text(botById(w.botId).emoji)
          .fontSize(15)
        Text('···')
          .fontSize(15)
          .fontColor(PinTokens.textSecondary)
          .margin({ left: 14 })
      }
      .width('100%')
      .padding({ left: 14, right: 18, top: 14, bottom: 10 })

      // 居中大卡片 + + Add 1
      Column({ space: 22 }) {
        Column() {
          WidgetPreview({ dsl: w, compact: false, showPinHint: false })
        }
        .id('pincard_detail_preview')
        .width('72%')

        Row({ space: 6 }) {
          Text('+').fontSize(16).fontColor(PinTokens.textPrimary)
          Text('Add 1').fontSize(13).fontColor(PinTokens.textPrimary).fontWeight(FontWeight.Medium)
        }
        .padding({ left: 20, right: 20, top: 11, bottom: 11 })
        .backgroundColor('#FFFFFF')
        .borderRadius(22)
        .shadow({ radius: 18, color: '#14000000', offsetX: 0, offsetY: 6 })
        .onClick(async () => {
          const repo = WidgetRepository.getInstance(this.ctx());
          const updated = await repo.logProgress(w.widgetId, 'increment', 1);
          if (updated !== null) {
            this.selected = updated;
            await this.reload();
          }
        })
      }
      .alignItems(HorizontalAlign.Center)
      .justifyContent(FlexAlign.Center)
      .layoutWeight(1)
      .width('100%')

      // 底部三动作：Edit / Link bot / Home Screen
      Row() {
        this.bottomAction('▦', 'Edit', '去对话里说“换成暖橙色”即可微调')
        this.bottomAction('🔗', 'Link bot', `当前关联：${botById(w.botId).name}`)
        Column({ space: 6 }) {
          PinToDesktopButton({
            widgetId: w.widgetId,
            widgetSize: w.size,
            bundleName: this.bundleName,
            dsl: w,
            previewId: 'pincard_detail_preview',
            label: 'Home Screen',
            filled: false,
            buttonColor: PinTokens.actionBlue
          })
            .height(24)
          Text('Home Screen').fontSize(11).fontColor(PinTokens.actionBlue)
        }
        .layoutWeight(1)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)
      .padding({ bottom: 32, top: 8 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(PinTokens.bgPage)
  }

  @Builder
  private bottomAction(icon: string, label: string, hint: string) {
    Column({ space: 6 }) {
      Text(icon).fontSize(17).fontColor(PinTokens.textPrimary).height(24)
      Text(label).fontSize(11).fontColor(PinTokens.textSecondary)
    }
    .layoutWeight(1)
    .onClick(() => {
      promptAction.showToast({ message: hint });
    })
  }

  build() {
    Stack() {
      Column() {
        Row() {
          Text('Widgets')
            .fontSize(28)
            .fontWeight(FontWeight.Bold)
            .fontColor(PinTokens.textPrimary)
          Blank()
          Text(`${this.items.length} saved`)
            .fontSize(11)
            .fontColor(PinTokens.textSecondary)
        }
        .width('100%')
        .padding({ left: 20, right: 20, top: 20, bottom: 16 })

        if (this.items.length === 0) {
          Column() {
            Text('No widgets yet').fontSize(14).fontColor(PinTokens.textSecondary)
          }
          .layoutWeight(1)
          .width('100%')
          .justifyContent(FlexAlign.Center)
        } else {
          Grid() {
            ForEach(this.items, (item: CardListItem) => {
              GridItem() {
                this.tile(item)
              }
            }, (item: CardListItem) => item.key)
          }
          .columnsTemplate('1fr 1fr')
          .columnsGap(14)
          .rowsGap(14)
          .width('100%')
          .layoutWeight(1)
          .padding({ left: 16, right: 16, bottom: 16 })
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(PinTokens.bgPage)

      if (this.selected !== null) {
        this.detailPage(this.selected!)
      }
    }
    .width('100%')
    .height('100%')
  }
}
