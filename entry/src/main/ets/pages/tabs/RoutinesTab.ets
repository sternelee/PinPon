import { promptAction } from '@kit.ArkUI';
import { PinTokens } from '../../design/PinTokens';

export class RoutineItem {
  key: string = '';
  title: string = '';
  desc: string = '';
  enabled: boolean = false;
  kind: string = '';
}

/**
 * Routines Tab（参考视频暖白极简风）。
 */
@Component
export struct RoutinesTab {
  @State items: RoutineItem[] = [];

  aboutToAppear(): void {
    this.items = [
      this.mk('r1', 'reset', 'Daily reset at 00:00', '喝水、咖啡等每日计数自动归零', true),
      this.mk('r2', 'remind', 'Water reminder', '每 2 小时提醒一次', false),
      this.mk('r3', 'brief', '8:00 AM commute brief', '晴雨 · 天气与穿衣建议', true),
      this.mk('r4', 'cal', 'Before next meeting', '日程 Bot · 提前 15 分钟提醒', false),
      this.mk('r5', 'voice', 'XiaoYi shortcut', '“小艺，喝了一杯水”直接打卡', false)
    ];
  }

  private mk(key: string, kind: string, title: string, desc: string, enabled: boolean): RoutineItem {
    const r = new RoutineItem();
    r.key = key;
    r.title = title;
    r.desc = desc;
    r.enabled = enabled;
    r.kind = kind;
    return r;
  }

  private setEnabled(key: string, enabled: boolean): void {
    const next: RoutineItem[] = [];
    for (let i = 0; i < this.items.length; i++) {
      const it = this.items[i];
      next.push(it.key === key ? this.mk(it.key, it.kind, it.title, it.desc, enabled) : it);
    }
    this.items = next;
    promptAction.showToast({ message: enabled ? '已开启' : '已关闭' });
  }

  build() {
    Column() {
      Text('Routines')
        .fontSize(28)
        .fontWeight(FontWeight.Bold)
        .fontColor(PinTokens.textPrimary)
        .width('100%')
        .padding({ left: 20, top: 20, bottom: 6 })
      Text('Keep your cards fresh without opening the app.')
        .fontSize(12)
        .fontColor(PinTokens.textSecondary)
        .width('100%')
        .padding({ left: 20, bottom: 18 })

      List({ space: 10 }) {
        ForEach(this.items, (item: RoutineItem) => {
          ListItem() {
            Row({ space: 12 }) {
              Text(item.kind === 'reset' ? '↺' : (item.kind === 'voice' ? '🎙' : '◷'))
                .fontSize(18)
                .fontColor(PinTokens.textPrimary)
                .width(36)
                .height(36)
                .textAlign(TextAlign.Center)
                .backgroundColor(PinTokens.bgPage)
                .borderRadius(12)
              Column({ space: 3 }) {
                Text(item.title).fontSize(14).fontColor(PinTokens.textPrimary).fontWeight(FontWeight.Medium)
                Text(item.desc).fontSize(11).fontColor(PinTokens.textSecondary)
              }
              .layoutWeight(1)
              Toggle({ type: ToggleType.Switch, isOn: item.enabled })
                .selectedColor('#241E24')
                .onChange((isOn: boolean) => this.setEnabled(item.key, isOn))
            }
            .width('100%')
            .padding(14)
            .backgroundColor('#FFFFFF')
            .borderRadius(20)
          }
        }, (item: RoutineItem) => item.key)
      }
      .width('100%')
      .layoutWeight(1)
      .padding({ left: 16, right: 16 })
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(PinTokens.bgPage)
  }
}
