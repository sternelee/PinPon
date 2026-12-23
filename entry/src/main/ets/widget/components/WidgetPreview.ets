import { WidgetDsl } from '../model/WidgetDsl';
import { gradientForPreset, isDarkPreset } from '../../design/PinTokens';
import { CatPortrait } from '../../design/CatPortrait';
import { formatRemainText } from '../../pet/CatReminderService';

/**
 * App 内卡片预览：与桌面 SDUI 同源 DSL。
 */
@Component
export struct WidgetPreview {
  @Prop dsl: WidgetDsl | null = null;
  @Prop compact: boolean = false;
  @Prop showPinHint: boolean = false;
  @Prop forceSquare: boolean = false;

  private fg(): string {
    return isDarkPreset(this.dsl?.theme.preset ?? 'plum_glass') ? '#FFFFFF' : '#1C1917';
  }

  private fgSecondary(): string {
    return isDarkPreset(this.dsl?.theme.preset ?? 'plum_glass') ? '#E9D5E9' : '#57534E';
  }

  build() {
    if (this.dsl !== null) {
      Column() {
        // 标题行
        Row() {
          Text(this.dsl!.title)
            .fontSize(this.compact ? 15 : 17)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.fg())
            .maxLines(1)
          Blank()
          if (this.dsl!.template === 'brief_insight') {
            Text('AI')
              .fontSize(11)
              .fontColor(this.fgSecondary())
          }
        }
        .width('100%')

        // 主体内容（三选一）
        Column() {
          if (this.dsl!.botId === 'bot_cat') {
            Row({ space: 10 }) {
              CatPortrait({ dim: this.compact ? 52 : 68, furColor: '#F59E0B', hungry: true, showBowl: true })
              Column({ space: 2 }) {
                Row() {
                  Text(`${this.dsl!.data.current}`)
                    .fontSize(this.compact ? 34 : 44)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.fg())
                  Text(` / ${this.dsl!.data.target} 顿`)
                    .fontSize(13)
                    .fontColor(this.fgSecondary())
                    .margin({ bottom: 5, left: 4 })
                }
                .alignItems(VerticalAlign.Bottom)
                Text(this.dsl!.data.nextTriggerAt > 0 ? '下顿 ' + formatRemainText(this.dsl!.data.nextTriggerAt - Date.now()) : '未排提醒')
                  .fontSize(11)
                  .fontColor(this.fgSecondary())
              }
              .alignItems(HorizontalAlign.Start)
            }
            .width('100%')
            .alignItems(VerticalAlign.Center)
          } else if (this.dsl!.template === 'brief_insight') {
            Text(this.dsl!.data.insight)
              .fontSize(this.compact ? 14 : 16)
              .fontColor(this.fg())
              .maxLines(3)
              .lineHeight(22)
              .width('100%')
          } else {
            Row() {
              Text(`${this.dsl!.data.current}`)
                .fontSize(this.compact ? 44 : 56)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.fg())
                .letterSpacing(2)
              Column() {
                Text('of')
                  .fontSize(11)
                  .fontColor(this.fgSecondary())
                  .lineHeight(14)
                Text(`${this.dsl!.data.target}`)
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.fgSecondary())
                  .lineHeight(15)
              }
              .alignItems(HorizontalAlign.Start)
              .margin({ left: 8, bottom: this.compact ? 8 : 10 })
            }
            .width('100%')
            .alignItems(VerticalAlign.Bottom)
          }
        }
        .layoutWeight(1)
        .width('100%')
        .justifyContent(FlexAlign.End)

        // 底部细进度条
        Progress({
          value: this.dsl!.template === 'brief_insight' ? 100 : this.dsl!.data.current,
          total: Math.max(1, this.dsl!.data.target)
        })
          .width('100%')
          .height(4)
          .color(isDarkPreset(this.dsl!.theme.preset) ? '#FFFFFF' : '#1C1917')
          .backgroundColor(isDarkPreset(this.dsl!.theme.preset) ? '#33FFFFFF' : '#1A000000')
          .margin({ top: this.compact ? 10 : 14 })
      }
      .width('100%')
      .aspectRatio(this.forceSquare || this.dsl!.size !== '2x4' ? 1.0 : 2.05)
      .padding(this.compact ? 18 : 24)
      .borderRadius(this.compact ? 26 : 32)
      .linearGradient({
        angle: 135,
        colors: gradientForPreset(this.dsl!.theme.preset, this.dsl!.theme.accentColor)
      })
      .shadow({ radius: 28, color: '#26000000', offsetX: 0, offsetY: 14 })
    }
  }
}
