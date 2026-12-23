import { promptAction } from '@kit.ArkUI';
import { PinTokens } from '../../design/PinTokens';
import { RotateCcwIcon, BellIcon, ClockIcon, SparklesIcon, MicIcon } from '../../design/AnimatedIcons';

export class RoutineItem {
  key: string = '';
  title: string = '';
  desc: string = '';
  enabled: boolean = false;
  kind: string = '';
}

/**
 * Routines Tab：统一使用 animateicons 矢量动效图标。
 * 点击开关或图标本身时都会播放对应动效，图标容器颜色随开启状态联动。
 */
@Component
export struct RoutinesTab {
  @State items: RoutineItem[] = [];
  @State triggers: number[] = [0, 0, 0, 0, 0, 0];

  aboutToAppear(): void {
    this.items = [
      this.mk('r1', 'reset', '每日 0 点自动归零', '喝水、咖啡等每日计数自动清零', true),
      this.mk('r2', 'remind', '喝水提醒', '每 2 小时提醒一次', false),
      this.mk('r3', 'brief', '早 8 点通勤简报', '晴雨 · 天气与穿衣建议', true),
      this.mk('r4', 'cal', '下一场会议前提醒', '日程 Bot · 提前 15 分钟提醒', false),
      this.mk('r5', 'voice', '小艺语音快捷指令', '“小艺，喝了一杯水”直接打卡', false)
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

  private idxOf(key: string): number {
    for (let i = 0; i < this.items.length; i++) {
      if (this.items[i].key === key) {
        return i;
      }
    }
    return 0;
  }

  private bumpTrigger(key: string): void {
    const idx = this.idxOf(key);
    if (idx < 0 || idx >= this.triggers.length) {
      return;
    }
    const next = this.triggers.slice();
    next[idx] += 1;
    this.triggers = next;
  }

  private setEnabled(item: RoutineItem, enabled: boolean): void {
    const next: RoutineItem[] = [];
    for (let i = 0; i < this.items.length; i++) {
      const it = this.items[i];
      next.push(it.key === item.key ? this.mk(it.key, it.kind, it.title, it.desc, enabled) : it);
    }
    this.items = next;
    // 开关切换时播放图标动效反馈
    this.bumpTrigger(item.key);
    promptAction.showToast({ message: enabled ? '已开启' : '已关闭' });
  }

  @Builder
  private kindIcon(item: RoutineItem, index: number) {
    Column() {
      if (item.kind === 'reset') {
        RotateCcwIcon({ color: item.enabled ? '#7C3AED' : '#8E8A86', dim: 20, strokeW: 2, trigger: this.triggers[index] })
      } else if (item.kind === 'remind' || item.kind === 'cal') {
        BellIcon({ color: item.enabled ? '#7C3AED' : '#8E8A86', dim: 20, strokeW: 2, trigger: this.triggers[index] })
      } else if (item.kind === 'brief') {
        ClockIcon({ color: item.enabled ? '#7C3AED' : '#8E8A86', dim: 20, strokeW: 2, trigger: this.triggers[index] })
      } else {
        MicIcon({ color: item.enabled ? '#7C3AED' : '#8E8A86', dim: 20, strokeW: 2, trigger: this.triggers[index] })
      }
    }
    .width(40)
    .height(40)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .backgroundColor(item.enabled ? '#F3EEFF' : '#F5F4F0')
    .borderRadius(12)
    .onClick(() => {
      this.bumpTrigger(item.key);
    })
  }

  build() {
    Column() {
      Text('Routines')
        .fontSize(28)
        .fontWeight(FontWeight.Bold)
        .fontColor(PinTokens.textPrimary)
        .width('100%')
        .padding({ left: 20, top: 20, bottom: 6 })
      Text('保持卡片新鲜，无需打开 App。')
        .fontSize(13)
        .fontColor(PinTokens.textSecondary)
        .width('100%')
        .padding({ left: 20, bottom: 18 })

      List({ space: 10 }) {
        ForEach(this.items, (item: RoutineItem, index: number) => {
          ListItem() {
            Row({ space: 12 }) {
              this.kindIcon(item, index)
              Column({ space: 4 }) {
                Text(item.title)
                  .fontSize(15)
                  .fontColor(PinTokens.textPrimary)
                  .fontWeight(FontWeight.Medium)
                Text(item.desc)
                  .fontSize(13)
                  .fontColor(PinTokens.textSecondary)
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)
              Toggle({ type: ToggleType.Switch, isOn: item.enabled })
                .selectedColor('#241E24')
                .switchPointColor('#FFFFFF')
                .onChange((isOn: boolean) => this.setEnabled(item, isOn))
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
