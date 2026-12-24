import { bundleManager, Want } from '@kit.AbilityKit';
import { AddFormMenuItem, AddFormOptions } from '@kit.ArkUI';
import { formBindingData, formInfo } from '@kit.FormKit';
import { toBindingPayload } from '../sdui/ThemePalette';
import { createDefaultWidget, WidgetDsl } from '../model/WidgetDsl';
import { SquarePlusIcon } from '../../design/AnimatedIcons';
import { preferences } from '@kit.ArkData';
import { promptAction } from '@kit.ArkUI';

/**
 * 一键加桌（官方 AddFormMenuItem，API 12+）。
 * 审查修正：
 *  1. AddFormMenuItem 是 MenuItem，必须放在 Menu 容器里 —— 外层用 bindMenu 承载；
 *  2. 业务参数走官方自定义通道 formInfo.FormParam.PARAM_FORM_CUSTOMIZE_KEY（裸 key 会被系统过滤）；
 *  3. 首帧 formBindingData 用真实 DSL（之前恒为默认“喝水打卡”）；
 *  4. componentId 指向真实存在的预览容器，系统加桌弹窗的缩放动效才有快照来源。
 */
@Component
export struct PinToDesktopButton {
  @Prop widgetId: string = '';
  @Prop widgetSize: string = '2x2';
  @Prop bundleName: string = '';
  @Prop dsl: WidgetDsl | null = null;
  @Prop previewId: string = 'pincard_snapshot_target';
  @Prop label: string = '添加到主屏幕';
  @Prop filled: boolean = false;
  @Prop buttonColor: string = '#2FA8F5';

  private resolvedBundle(): string {
    if (this.bundleName.length > 0) {
      return this.bundleName;
    }
    return bundleManager.getBundleInfoForSelfSync(bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT).name;
  }

  private buildPinWant(): Want {
    const isJournal = this.dsl !== null && this.dsl!.template === 'journal_sticker';
    const isWide = this.widgetSize === '2x4';
    const params: Record<string, Object> = {
      'ohos.extra.param.key.form_name': isJournal ? 'PinCardJournal' : (isWide ? 'PinCard2x4' : 'PinCard2x2'),
      'ohos.extra.param.key.form_dimension': isWide
        ? formInfo.FormDimension.Dimension_2_4
        : formInfo.FormDimension.Dimension_2_2,
      'ohos.extra.param.key.module_name': 'entry'
    };
    // 官方自定义数据通道：值必须是一个对象
    const custom: Record<string, Object> = { 'widget_id': this.widgetId };
    params[formInfo.FormParam.PARAM_FORM_CUSTOMIZE_KEY] = custom;

    return {
      bundleName: this.resolvedBundle(),
      moduleName: 'entry',
      abilityName: 'PinCardFormAbility',
      parameters: params
    };
  }

  private firstFrame(): formBindingData.FormBindingData {
    const dsl: WidgetDsl = this.dsl !== null ? this.dsl : createDefaultWidget(this.widgetId);
    return formBindingData.createFormBindingData(toBindingPayload(dsl));
  }

  @Prop overlayOnly: boolean = false;
  @Prop compact: boolean = false;

  private rememberAsDefault(): void {
    try {
      const p = preferences.getPreferencesSync(this.getUIContext().getHostContext()!, { name: 'llm_settings' });
      p.putSync('active_journal_id', this.widgetId);
      p.flush();
    } catch (e) {
      // ignore
    }
  }

  build() {
    Column() {
      if (this.overlayOnly) {
        Row()
          .width('100%')
          .height(52)
          .backgroundColor('#01000000')
      } else if (this.compact) {
        Row({ space: 6 }) {
          SquarePlusIcon({ color: '#FFFFFF', dim: 15, strokeW: 2.2 })
          Text(this.label)
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
        }
        .justifyContent(FlexAlign.Center)
        .padding({ left: 14, right: 14, top: 8, bottom: 8 })
        .backgroundColor(this.buttonColor)
        .borderRadius(18)
      } else if (this.filled) {
        Row({ space: 8 }) {
          SquarePlusIcon({ color: '#FFFFFF', dim: 20, strokeW: 2 })
          Text(this.label)
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor('#FFFFFF')
        }
        .justifyContent(FlexAlign.Center)
        .width('100%')
        .height(52)
        .backgroundColor(this.buttonColor)
        .borderRadius(28)
      } else {
        Row({ space: 6 }) {
          SquarePlusIcon({ color: this.buttonColor, dim: 16, strokeW: 2 })
          Text(this.label)
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.buttonColor)
        }
        .padding({ left: 12, right: 12, top: 8, bottom: 8 })
        .backgroundColor('#FFFFFF')
        .borderRadius(18)
        .shadow({ radius: 10, color: '#12000000', offsetY: 3 })
      }
    }
    .width(this.filled || this.overlayOnly ? '100%' : 'auto')
    .onClick(() => {
      this.rememberAsDefault();
    })
    // MenuItem 必须在 Menu 内：点击按钮弹出只含一项的系统加桌菜单
    .bindMenu(this.addFormMenu)
  }

  @Builder
  addFormMenu() {
    MenuItem() {
      AddFormMenuItem(this.buildPinWant(), this.previewId, {
        formBindingData: this.firstFrame()
      } as AddFormOptions)
    }
  }
}
