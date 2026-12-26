import { promptAction } from '@kit.ArkUI';
import { WidgetRepository, BoundFormInfo } from '../data/WidgetRepository';
import { SquarePlusIcon, CloseIcon } from '../../design/AnimatedIcons';

/**
 * 一键推送到桌面已有卡片（无需系统确认框，立即在桌面生效）。
 * 方案 B：
 *  - 桌面 0 个壳子 → 引导长按图标添加；
 *  - 桌面 1 个壳子 → 直接推；
 *  - 桌面 ≥2 个壳子 → 弹列表让用户选目标壳（只推选中的，不再无差别全推）。
 */
@Component
export struct JournalPushButton {
  @Prop widgetId: string = '';
  @Prop buttonText: string = '推送到桌面已有卡片';
  @State private busy: boolean = false;
  @State private showPicker: boolean = false;
  @State private forms: BoundFormInfo[] = [];
  @State private currentSize: string = '2x2';

  private async doPush(targetFormIds: string[]): Promise<void> {
    try {
      const repo = WidgetRepository.getInstance(this.getUIContext().getHostContext()!);
      const count = await repo.pushWidgetToDesktop(this.widgetId, targetFormIds);
      if (count > 0) {
        promptAction.showToast({ message: `已更新到桌面上 ${count} 张卡片，回主屏幕看看～` });
      } else {
        promptAction.showToast({ message: '推送失败：桌面卡片可能已被移除' });
      }
    } catch (e) {
      promptAction.showToast({ message: '推送失败：' + ((e as Error).message || '') });
    }
  }

  private async push(): Promise<void> {
    if (this.busy || this.widgetId.length === 0) {
      return;
    }
    this.busy = true;
    try {
      const repo = WidgetRepository.getInstance(this.getUIContext().getHostContext()!);
      const currentDsl = await repo.getWidget(this.widgetId);
      this.currentSize = currentDsl !== null ? currentDsl.size : '2x2';
      const forms = await repo.listBoundForms();
      if (forms.length === 0) {
        promptAction.showToast({ message: '桌面暂无卡片：长按 PinCat 图标 →「卡片」添加一个，再回来推送' });
      } else if (forms.length === 1) {
        await this.doPush([forms[0].formId]);
      } else {
        // 多个壳子：弹列表让用户选
        this.forms = forms;
        this.showPicker = true;
      }
    } catch (e) {
      promptAction.showToast({ message: '查询桌面卡片失败' });
    } finally {
      setTimeout(() => {
        this.busy = false;
      }, 600);
    }
  }

  @Builder
  pickerSheet() {
    Column() {
      // 标题栏（自绘，深色字，bindSheet 自带 title 是白色看不清）
      Row() {
        Text('推送到哪张桌面卡片？')
          .fontSize(17)
          .fontWeight(FontWeight.Bold)
          .fontColor('#2F2A25')
        Blank()
        Row() {
          CloseIcon({ color: '#8B8478', dim: 18, strokeW: 2 })
        }
        .width(32)
        .height(32)
        .justifyContent(FlexAlign.Center)
        .onClick(() => {
          this.showPicker = false;
        })
      }
      .width('100%')
      .padding({ left: 20, right: 16, top: 8, bottom: 12 })

      // 壳子列表（尺寸不匹配的置灰不可选）
      ForEach(this.forms, (form: BoundFormInfo, index: number) => {
        Row({ space: 12 }) {
          Column({ space: 4 }) {
            Text(`桌面卡片 ${index + 1}`)
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .fontColor('#2F2A25')
            Text(form.size !== this.currentSize
              ? `尺寸 ${form.size} · 与当前卡片 ${this.currentSize} 不匹配`
              : (form.title.length > 0 ? `当前：${form.title} · ${form.size}` : `尺寸 ${form.size}`))
              .fontSize(12)
              .fontColor(form.size !== this.currentSize ? '#C08497' : '#8B8478')
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)

          Text(form.size !== this.currentSize ? '不可推送' : '推送 ›')
            .fontSize(14)
            .fontColor(form.size !== this.currentSize ? '#C4BDB4' : '#D48B1C')
            .fontWeight(FontWeight.Medium)
        }
        .width('100%')
        .padding({ left: 20, right: 20, top: 14, bottom: 14 })
        .backgroundColor('#FFFFFF')
        .borderRadius(14)
        .margin({ left: 16, right: 16, bottom: 10 })
        .opacity(form.size !== this.currentSize ? 0.5 : 1.0)
        .onClick(() => {
          if (form.size !== this.currentSize) {
            promptAction.showToast({ message: '尺寸不匹配：请换一张同尺寸的桌面卡片' });
            return;
          }
          this.showPicker = false;
          this.doPush([form.formId]);
        })
      }, (form: BoundFormInfo) => form.formId)

      // 底部：推送到全部
      Row() {
        Text(`推送到全部 ${this.forms.length} 张`)
          .fontSize(13)
          .fontColor('#8B8478')
      }
      .justifyContent(FlexAlign.Center)
      .width('100%')
      .padding({ top: 8, bottom: 24 })
      .onClick(() => {
        this.showPicker = false;
        const all: string[] = [];
        for (let i = 0; i < this.forms.length; i++) {
          all.push(this.forms[i].formId);
        }
        this.doPush(all);
      })
    }
    .width('100%')
    .padding({ top: 8, bottom: 8 })
  }

  build() {
    Row({ space: 6 }) {
      SquarePlusIcon({ color: '#2F2A25', dim: 15, strokeW: 2.2 })
      Text(this.busy ? '正在推送…' : this.buttonText)
        .fontSize(13)
        .fontWeight(FontWeight.Medium)
        .fontColor('#2F2A25')
    }
    .justifyContent(FlexAlign.Center)
    .padding({ left: 14, right: 14, top: 9, bottom: 9 })
    .backgroundColor('#FFF2D6')
    .borderRadius(18)
    .border({ width: 1, color: '#F5DFAE' })
    .onClick(() => {
      this.push();
    })
    .bindSheet($$this.showPicker, this.pickerSheet(), {
      detents: [SheetSize.MEDIUM],
      backgroundColor: '#F7F3EC',
      showClose: false,
      radius: { topLeft: 16, topRight: 16 }
    })
  }
}
