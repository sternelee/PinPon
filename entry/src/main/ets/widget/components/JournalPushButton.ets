import { promptAction } from '@kit.ArkUI';
import { WidgetRepository } from '../data/WidgetRepository';
import { SquarePlusIcon } from '../../design/AnimatedIcons';

/**
 * 一键推送到桌面已有卡片（无需系统确认框，立即在桌面生效）：
 * - 若桌面上已有任意 PinCat 卡片（2×2 或 2×4），将其内容原地更新为当前卡片；
 * - 若桌面还没有卡片，记住当前卡片为「当前手帐」，引导长按桌面图标添加「PinCat 手帐」后自动就是它。
 */
@Component
export struct JournalPushButton {
  @Prop widgetId: string = '';
  @Prop buttonText: string = '推送到桌面已有卡片';
  @State private busy: boolean = false;

  private async push(): Promise<void> {
    if (this.busy || this.widgetId.length === 0) {
      return;
    }
    this.busy = true;
    try {
      const repo = WidgetRepository.getInstance(this.getUIContext().getHostContext()!);
      const count = await repo.pushWidgetToDesktop(this.widgetId);
      if (count > 0) {
        promptAction.showToast({ message: `已更新到桌面上 ${count} 张卡片，回主屏幕看看～` });
      } else {
        promptAction.showToast({ message: '桌面暂无卡片：长按 PinCat 图标 →「卡片」添加「PinCat 手帐」即是这张' });
      }
    } catch (e) {
      promptAction.showToast({ message: '推送失败：' + ((e as Error).message || '') });
    } finally {
      setTimeout(() => {
        this.busy = false;
      }, 600);
    }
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
  }
}
