import { WidgetDsl } from '../model/WidgetDsl';
import { gradientForPreset, isDarkPreset } from '../../design/PinTokens';
import { CatPortrait } from '../../design/CatPortrait';
import { formatRemainText } from '../../pet/CatReminderService';
import { JournalStickerCard, StickerGlyph } from '../sdui/JournalStickerCard';
import { stickerForWidget, WidgetSduiRenderer } from '../sdui/SduiTemplates';
import { CustomCardRenderer } from '../sdui/CustomCardRenderer';
import { PhotoFrameCard } from '../sdui/PhotoFrameCard';
import { WidgetRepository } from '../data/WidgetRepository';
import { formBindingData, formProvider } from '@kit.FormKit';
import { toBindingPayload, buildFormBinding } from '../sdui/ThemePalette';

/**
 * App 内卡片预览：与桌面 SDUI 同源 DSL。
 */
@Component
export struct WidgetPreview {
  @Prop dsl: WidgetDsl | null = null;
  @Prop compact: boolean = false;
  @Prop showPinHint: boolean = false;
  @Prop forceSquare: boolean = false;
  @Prop isWidgetCard: boolean = false;
  @Prop previewSize: string = '2x2';  // 详情页双尺寸预览：2x2 / 2x4

  private async handleJournalToggle(updatedTasksJson: string, current: number, target: number): Promise<void> {
    if (this.dsl === null) {
      return;
    }
    const updated: WidgetDsl = JSON.parse(JSON.stringify(this.dsl)) as WidgetDsl;
    updated.data.tasksJson = updatedTasksJson;
    updated.data.current = current;
    updated.data.target = target;
    this.dsl = updated;
    try {
      const repo = WidgetRepository.getInstance(this.getUIContext().getHostContext()!);
      await repo.saveWidget(updated);
      const formIds = await repo.getBoundFormIds(updated.widgetId);
      if (formIds.length > 0) {
        const binding = buildFormBinding(updated);
        for (let i = 0; i < formIds.length; i++) {
          formProvider.updateForm(formIds[i], binding).catch(() => {});
        }
      }
    } catch (e) {
      // 忽略落库异常，预览状态已即时更新
    }
  }

  /** awe0_io 场景模板背景渐变 */
  private sceneGradient(template: string): Array<[string, number]> {
    if (template === 'queue_number') {
      return [['#F2704A', 0.0], ['#E14E2A', 1.0]];
    }
    if (template === 'umbrella_weather') {
      return [['#EAF4FF', 0.0], ['#F7FAFF', 1.0]];
    }
    if (template === 'bath_temp') {
      return [['#E4F4FD', 0.0], ['#F0FAFF', 1.0]];
    }
    if (template === 'store_receipt') {
      return [['#FFE9A8', 0.0], ['#FFD94D', 1.0]];
    }
    if (template === 'laundry_timer') {
      return [['#F7F9FB', 0.0], ['#FFFFFF', 1.0]];
    }
    if (template === 'night_light') {
      return [['#F5F1E6', 0.0], ['#EFE9DA', 1.0]];
    }
    if (template === 'train_arrival') {
      return [['#3A9BE8', 0.0], ['#6FB8F0', 1.0]];
    }
    return [['#F7F9FB', 0.0], ['#FFFFFF', 1.0]];
  }

  private fg(): string {
    return isDarkPreset(this.dsl?.theme.preset ?? 'plum_glass') ? '#FFFFFF' : '#1C1917';
  }

  private fgSecondary(): string {
    return isDarkPreset(this.dsl?.theme.preset ?? 'plum_glass') ? '#E9D5E9' : '#57534E';
  }

  build() {
    if (this.dsl !== null && this.dsl!.template === 'journal_sticker') {
      Column() {
        JournalStickerCard({
          widgetId: this.dsl!.widgetId,
          title: this.dsl!.title,
          tasksJson: this.dsl!.data.tasksJson,
          weatherTitle: this.dsl!.data.weatherTitle,
          weatherIcon: this.dsl!.data.weatherIcon,
          leadText: this.dsl!.data.leadText,
          planText: this.dsl!.data.planText,
          laterText: this.dsl!.data.laterText,
          preset: this.dsl!.theme.preset,
          isWidgetCard: this.isWidgetCard,
          interactive: !this.compact,
          forceWide: !this.forceSquare && this.dsl!.size === '2x4',
          lockedWide: true,
          onToggle: (j: string, c: number, t: number) => {
            this.handleJournalToggle(j, c, t);
          }
        })
      }
      .width('100%')
      .aspectRatio(this.forceSquare || this.dsl!.size !== '2x4' ? 1.0 : 2.05)
      .clip(true)
      .borderRadius(this.compact ? 24 : 30)
      .linearGradient({
        angle: 180,
        colors: this.dsl!.theme.preset === 'sunset_paper'
          ? [['#FFFDF8', 0.0], ['#FFF1C8', 0.52], ['#FFD08B', 1.0]]
          : gradientForPreset(this.dsl!.theme.preset, this.dsl!.theme.accentColor)
      })
      .shadow({ radius: 20, color: '#1A8A5A0B', offsetX: 0, offsetY: 8 })
    } else if (this.dsl !== null && this.dsl!.template === 'photo_frame') {
      Column() {
        PhotoFrameCard({
          title: this.dsl!.title,
          photoUri: this.dsl!.data.photoUri,
          photoFrame: this.dsl!.data.photoFrame,
          subtitle: this.dsl!.data.subtitle,
          motionType: this.dsl!.data.motionType,
          imageZoom: this.dsl!.data.imageZoom,
          imageFit: this.dsl!.data.imageFit
        })
      }
      .width('100%')
      .aspectRatio(this.forceSquare || this.dsl!.size !== '2x4' ? 1.0 : 2.05)
      .clip(true)
      .borderRadius(this.compact ? 24 : 30)
      .shadow({ radius: 20, color: '#1A8A5A0B', offsetX: 0, offsetY: 8 })
    } else if (this.dsl !== null && (this.dsl!.template === 'daily_schedule' || this.dsl!.template === 'daily_steps' || this.dsl!.template === 'daily_brief')) {
      // 数据驱动卡（日程/步数）预览
      Column() {
        WidgetSduiRenderer({
          template: this.dsl!.template,
          widgetId: this.dsl!.widgetId,
          title: this.dsl!.title,
          current: this.dsl!.data.current,
          target: this.dsl!.data.target,
          subtitle: this.dsl!.data.subtitle,
          insight: this.dsl!.data.insight,
          tasksJson: this.dsl!.data.tasksJson,
          weatherIcon: this.dsl!.data.weatherIcon,
          motionType: this.dsl!.data.motionType,
          cardSize: this.previewSize,
          stickerSpecJson: this.dsl!.data.stickerSpecJson
        })
      }
      .width('100%')
      .aspectRatio(this.forceSquare || this.dsl!.size !== '2x4' ? 1.0 : 2.05)
      .clip(true)
      .borderRadius(this.compact ? 24 : 30)
      .shadow({ radius: 20, color: '#1A8A5A0B', offsetX: 0, offsetY: 8 })
    } else if (this.dsl !== null && this.dsl!.template === 'custom_card') {
      // 组件树 DSL 自由布局卡预览
      Column() {
        CustomCardRenderer({ specJson: this.dsl!.data.customSpecJson, widgetId: this.dsl!.widgetId, stickerSpecJson: this.dsl!.data.stickerSpecJson })
      }
      .width('100%')
      .aspectRatio(this.forceSquare || this.dsl!.size !== '2x4' ? 1.0 : 2.05)
      .clip(true)
      .borderRadius(this.compact ? 24 : 30)
      .shadow({ radius: 20, color: '#1A8A5A0B', offsetX: 0, offsetY: 8 })
    } else if (this.dsl !== null && ['umbrella_weather', 'queue_number', 'bath_temp', 'store_receipt', 'laundry_timer', 'night_light', 'train_arrival'].indexOf(this.dsl!.template) >= 0) {
      // awe0_io 场景模板预览（复用 WidgetSduiRenderer，按模板选背景渐变）
      Column() {
        WidgetSduiRenderer({
          template: this.dsl!.template,
          widgetId: this.dsl!.widgetId,
          botId: this.dsl!.botId,
          title: this.dsl!.title,
          preset: this.dsl!.theme.preset,
          accentColor: this.dsl!.theme.accentColor,
          current: this.dsl!.data.current,
          target: this.dsl!.data.target,
          unit: this.dsl!.data.unit,
          subtitle: this.dsl!.data.subtitle,
          weatherTitle: this.dsl!.data.weatherTitle,
          weatherIcon: this.dsl!.data.weatherIcon,
          motionType: this.dsl!.data.motionType
        })
      }
      .width('100%')
      .aspectRatio(this.forceSquare || this.dsl!.size !== '2x4' ? 1.0 : 2.05)
      .clip(true)
      .borderRadius(this.compact ? 24 : 30)
      .linearGradient({
        angle: 160,
        colors: this.dsl!.template === 'queue_number'
          ? [['#F2704A', 0.0], ['#E14E2A', 1.0]]
          : this.dsl!.template === 'umbrella_weather'
          ? [['#EAF4FF', 0.0], ['#F7FAFF', 1.0]]
          : this.dsl!.template === 'bath_temp'
          ? [['#E4F4FD', 0.0], ['#F0FAFF', 1.0]]
          : this.dsl!.template === 'store_receipt'
          ? [['#FFE9A8', 0.0], ['#FFD94D', 1.0]]
          : this.dsl!.template === 'night_light'
          ? [['#F5F1E6', 0.0], ['#EFE9DA', 1.0]]
          : this.dsl!.template === 'train_arrival'
          ? [['#3A9BE8', 0.0], ['#6FB8F0', 1.0]]
          : [['#F7F9FB', 0.0], ['#FFFFFF', 1.0]]
      })
      .shadow({ radius: 20, color: '#1A8A5A0B', offsetX: 0, offsetY: 8 })
    } else if (this.dsl !== null) {
      Column() {
        // 标题行（带手绘贴纸，与桌面卡片完全一致）
        Row({ space: 6 }) {
          StickerGlyph({
            stickerKey: stickerForWidget(this.dsl!.botId, this.dsl!.title, this.dsl!.template),
            dim: this.compact ? 18 : 22
          })
          Text(this.dsl!.title)
            .fontSize(this.compact ? 15 : 17)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.fg())
            .maxLines(1)
            .layoutWeight(1)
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
            Row({ space: 6 }) {
              StickerGlyph({
                stickerKey: stickerForWidget(this.dsl!.botId, this.dsl!.title, 'brief_insight'),
                dim: this.compact ? 18 : 22
              })
              Text(this.dsl!.data.insight)
                .fontSize(this.compact ? 14 : 16)
                .fontColor(this.fg())
                .maxLines(3)
                .lineHeight(22)
                .layoutWeight(1)
            }
            .width('100%')
            .alignItems(VerticalAlign.Top)
          } else {
            Row() {
              Text(`${this.dsl!.data.current}`)
                .fontSize(this.compact ? 44 : 56)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.fg())
                .letterSpacing(2)
              Text(`of ${this.dsl!.data.target}`)
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.fgSecondary())
                .margin({ bottom: this.compact ? 7 : 10 })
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
