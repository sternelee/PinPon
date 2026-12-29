import { resolveThemePalette, ThemePalette } from './ThemePalette';
import { CatPortrait } from '../../design/CatPortrait';
import { JournalStickerCard, StickerGlyph } from './JournalStickerCard';
import { CustomCardRenderer } from './CustomCardRenderer';
import { PhotoFrameCard } from './PhotoFrameCard';
import { ParticleCanvas } from '../../design/ParticleCanvas';
import { CatPlayingBall } from '../../design/CatPlayingBall';
import { ensureAiSticker } from '../../design/AiStickerRegistry';

/** 根据卡片 Bot/标题推导一个最贴切的手绘贴纸 key */
export function stickerForWidget(botId: string, title: string, template: string): string {
  const t = `${botId} ${title}`;
  if (/cat|猫|喵|喂/.test(t)) {
    return 'cat';
  }
  if (/water|水|喝/.test(t)) {
    return 'water';
  }
  if (/coffee|咖啡|茶/.test(t)) {
    return 'coffee';
  }
  if (/fitness|跑|步|运动|健身/.test(t)) {
    return 'sneaker';
  }
  if (/weather|天气|雨|伞|晴/.test(t)) {
    return 'rain';
  }
  if (/calendar|日程|会议/.test(t)) {
    return 'calendar';
  }
  if (/read|阅读|书|页/.test(t)) {
    return 'book';
  }
  if (/sleep|睡/.test(t)) {
    return 'sleep';
  }
  if (/pill|药/.test(t)) {
    return 'heart';
  }
  if (template === 'brief_insight') {
    return 'sun';
  }
  if (template === 'trend_bars') {
    return 'star';
  }
  return 'spark';
}

function sendCardAction(owner: Object, actionType: string, step: number): void {
  postCardAction(owner, {
    action: 'message',
    params: {
      action: actionType,
      step: step
    }
  });
}

function openMainApp(owner: Object, widgetId: string): void {
  postCardAction(owner, {
    action: 'router',
    abilityName: 'EntryAbility',
    params: {
      fromWidget: true,
      widget_id: widgetId
    }
  });
}

/**
 * 模板 1：ring_counter（2×2）进度圆环 + 当前/目标 + 右下角 +1
 */
@Component
export struct RingCounterCard {
  @Prop title: string = '';
  @Prop current: number = 0;
  @Prop target: number = 8;
  @Prop unit: string = '杯';
  @Prop preset: string = 'plum_glass';
  @Prop botId: string = '';
  @Prop nextTriggerText: string = '';
  @Prop accentColor: string = '';
  @Prop actionType: string = 'increment';
  @Prop step: number = 1;

  private palette(): ThemePalette {
    return resolveThemePalette(this.preset, this.accentColor);
  }

  build() {
    if (this.botId === 'bot_cat') {
      // 猫咪喂食专属卡：左侧/上方猫咪画像 + 喂食进度 + 下次饭点倒计时
      Column() {
        Row() {
          StickerGlyph({ stickerKey: 'fish', dim: 18 })
          Text(this.title)
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.palette().textPrimary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
          Text(this.nextTriggerText.length > 0 ? this.nextTriggerText : '待排期')
            .fontSize(11)
            .fontColor(this.palette().textSecondary)
        }
        .width('100%')

        Row() {
          CatPortrait({ dim: 62, furColor: '#F59E0B', hungry: true, showBowl: true })
          Column({ space: 2 }) {
            Row() {
              Text(`${this.current}`).fontSize(32).fontWeight(FontWeight.Bold).fontColor(this.palette().textPrimary)
              Text(` / ${this.target} 顿`).fontSize(12).fontColor(this.palette().textSecondary)
            }
            Text('今日已喂').fontSize(11).fontColor(this.palette().textSecondary).maxLines(1)
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
          .margin({ left: 8 })
        }
        .layoutWeight(1)
        .width('100%')
        .alignItems(VerticalAlign.Center)

        Row() {
          Text(this.current >= this.target ? '吃够啦' : '还差一顿')
            .fontSize(11)
            .fontColor(this.palette().textSecondary)
          Blank()
          Text('+')
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette().buttonText)
            .textAlign(TextAlign.Center)
            .width(34)
            .height(30)
            .borderRadius(15)
            .backgroundColor(this.palette().buttonBg)
            .onClick(() => {
              sendCardAction(this, this.actionType, this.step);
            })
        }
        .width('100%')
      }
      .width('100%')
      .height('100%')
      .padding(14)
    } else {
    Column() {
      Row({ space: 6 }) {
        StickerGlyph({ stickerKey: stickerForWidget(this.botId, this.title, 'ring_counter'), dim: 18 })
        Text(this.title)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.palette().textPrimary)
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .alignItems(VerticalAlign.Center)
      .alignSelf(ItemAlign.Start)

      Stack() {
        Progress({ value: this.current, total: Math.max(1, this.target), type: ProgressType.Ring })
          .width(86)
          .height(86)
          .color(this.palette().accent)
          .style({ strokeWidth: 9 })
          .backgroundColor(this.palette().trackColor)
        Column() {
          Text(`${this.current}`)
            .fontSize(24)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette().textPrimary)
          Text(`/ ${this.target} ${this.unit}`)
            .fontSize(10)
            .fontColor(this.palette().textSecondary)
        }
      }
      .layoutWeight(1)

      Row() {
        Text('目标进度')
          .fontSize(11)
          .fontColor(this.palette().textSecondary)
        Blank()
        Text('+')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette().buttonText)
          .textAlign(TextAlign.Center)
          .width(34)
          .height(30)
          .borderRadius(15)
          .backgroundColor(this.palette().buttonBg)
          .onClick(() => {
            sendCardAction(this, this.actionType, this.step);
          })
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)
    }
    .width('100%')
    .height('100%')
    .padding(14)
    }
  }
}

/**
 * 模板 2：quick_metric（2×2）超大数字 + 整卡点击 +1
 */
@Component
export struct QuickMetricCard {
  @Prop botId: string = '';
  @Prop title: string = '';
  @Prop current: number = 0;
  @Prop unit: string = '次';
  @Prop subtitle: string = '';
  @Prop preset: string = 'minimal_gray';
  @Prop accentColor: string = '';
  @Prop actionType: string = 'increment';
  @Prop step: number = 1;
  @Prop widgetId: string = '';

  private palette(): ThemePalette {
    return resolveThemePalette(this.preset, this.accentColor);
  }

  build() {
    Column() {
      Row() {
        StickerGlyph({ stickerKey: stickerForWidget(this.botId, this.title, 'quick_metric'), dim: 18 })
        Text(this.title)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.palette().textSecondary)
          .margin({ left: 4 })
          .maxLines(1)
      }
      .width('100%')
      .justifyContent(FlexAlign.Start)
      .alignItems(VerticalAlign.Center)

      Row() {
        Text(`${this.current}`)
          .fontSize(56)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.palette().textPrimary)
        Text(this.unit)
          .fontSize(16)
          .fontColor(this.palette().textSecondary)
          .margin({ left: 6, top: 24 })
          .alignSelf(ItemAlign.End)
      }
      .layoutWeight(1)
      .alignItems(VerticalAlign.Center)

      Text(this.subtitle)
        .fontSize(12)
        .fontColor(this.palette().textSecondary)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .alignSelf(ItemAlign.Start)
    }
    .width('100%')
    .height('100%')
    .padding(16)
    .onClick(() => {
      sendCardAction(this, this.actionType, this.step);
    })
  }
}

/**
 * 模板 3：trend_bars（2×4）左侧大数值与目标 + 右侧 7 天柱状图 + +1
 */
@Component
export struct TrendBarsCard {
  @Prop botId: string = '';
  @Prop title: string = '';
  @Prop current: number = 0;
  @Prop target: number = 50;
  @Prop unit: string = '页';
  @Prop trendJson: string = '[0,0,0,0,0,0,0]';
  @Prop preset: string = 'midnight_blue';
  @Prop accentColor: string = '';
  @Prop step: number = 1;

  private palette(): ThemePalette {
    return resolveThemePalette(this.preset, this.accentColor);
  }

  private cachedBars: number[] = [0, 0, 0, 0, 0, 0, 0];
  private cachedBarsJson: string = '';

  private bars(): number[] {
    // ForEach 里每根柱都会调用，缓存一次避免重复 JSON.parse
    if (this.cachedBarsJson === this.trendJson) {
      return this.cachedBars;
    }
    let result: number[] = [0, 0, 0, 0, 0, 0, 0];
    try {
      const arr = JSON.parse(this.trendJson) as number[];
      if (Array.isArray(arr) && arr.length > 0) {
        result = arr;
      }
    } catch (e) {
      // 兜底走默认空柱
    }
    this.cachedBars = result;
    this.cachedBarsJson = this.trendJson;
    return result;
  }

  private barHeight(value: number, items: number[]): number {
    let max = 1;
    for (let i = 0; i < items.length; i++) {
      if (items[i] > max) {
        max = items[i];
      }
    }
    const ratio = Math.min(1, Math.max(0, value / max));
    return Math.max(6, Math.round(ratio * 72));
  }

  build() {
    Row() {
      Column() {
        Row({ space: 6 }) {
          StickerGlyph({ stickerKey: stickerForWidget(this.botId, this.title, 'trend_bars'), dim: 18 })
          Text(this.title)
            .fontSize(13)
            .fontColor(this.palette().textSecondary)
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
        }
        .alignItems(VerticalAlign.Center)
        .alignSelf(ItemAlign.Start)
        Row() {
          Text(`${this.current}`)
            .fontSize(38)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.palette().textPrimary)
          Text(` / ${this.target}${this.unit}`)
            .fontSize(11)
            .fontColor(this.palette().textSecondary)
            .margin({ bottom: 7, left: 4 })
        }
        .layoutWeight(1)
        .alignItems(VerticalAlign.Bottom)

        Button('+1 记录')
          .fontSize(12)
          .fontColor(this.palette().buttonText)
          .backgroundColor(this.palette().buttonBg)
          .height(30)
          .borderRadius(15)
          .alignSelf(ItemAlign.Start)
          .onClick(() => {
            sendCardAction(this, 'increment', this.step);
          })
      }
      .layoutWeight(1)
      .height('100%')
      .margin({ right: 14 })

      Column() {
        Text('近 7 天')
          .fontSize(11)
          .fontColor(this.palette().textSecondary)
          .margin({ bottom: 8 })
          .alignSelf(ItemAlign.End)
        Row({ space: 8 }) {
          ForEach(this.bars(), (val: number, index: number) => {
            Column() {
              Rect({ width: 14, height: this.barHeight(val, this.bars()) })
                .backgroundColor(val > 0 ? this.palette().accent : this.palette().trackColor)
                .radius(7)
            }
            .height(78)
            .justifyContent(FlexAlign.End)
          }, (val: number, index: number) => `${index}_${val}`)
        }
        .alignItems(VerticalAlign.Bottom)
        .width('100%')
        .justifyContent(FlexAlign.End)
      }
      .layoutWeight(1.3)
      .height('100%')
    }
    .width('100%')
    .height('100%')
    .padding(16)
  }
}

/**
 * 模板 4：brief_insight（2×4）Bot 身份 + AI 一句话建议 + 2 条关键数据 + 手动刷新
 */
@Component
export struct BriefInsightCard {
  @Prop title: string = '';
  @Prop botId: string = '';
  @Prop insight: string = '';
  @Prop subtitle: string = '';
  @Prop unit: string = '';
  @Prop current: number = 0;
  @Prop preset: string = 'cream_white';
  @Prop accentColor: string = '';
  @Prop widgetId: string = '';

  private palette(): ThemePalette {
    return resolveThemePalette(this.preset, this.accentColor);
  }

  build() {
    Column() {
      Row() {
        StickerGlyph({ stickerKey: stickerForWidget(this.botId, this.title, 'brief_insight'), dim: 20 })
        Text(this.title)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.palette().textPrimary)
          .margin({ left: 6 })
        Blank()
        Text('刷新')
          .fontSize(11)
          .fontColor(this.palette().accent)
          .padding({ left: 10, right: 10, top: 4, bottom: 4 })
          .backgroundColor(this.palette().trackColor)
          .borderRadius(10)
          .onClick(() => {
            sendCardAction(this, 'refresh', 1);
          })
      }
      .width('100%')

      Row({ space: 4 }) {
        StickerGlyph({ stickerKey: stickerForWidget(this.botId, this.title, 'brief_insight'), dim: 18 })
        Text(this.insight)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.palette().textPrimary)
          .maxLines(2)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
      }
      .width('100%')
      .alignItems(VerticalAlign.Top)
      .margin({ top: 10 })
      .layoutWeight(1)

      Row({ space: 16 }) {
        Text(`当前 ${this.current} ${this.unit}`)
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.palette().textSecondary)
        Text(this.subtitle)
          .fontSize(11)
          .fontColor(this.palette().textSecondary)
          .maxLines(1)
      }
      .width('100%')
    }
    .width('100%')
    .height('100%')
    .padding(16)
    .onClick(() => {
      openMainApp(this, this.widgetId);
    })
  }
}


/**
 * 出门前天气卡（参考 awe0_io「在日本的一天」）：雨伞插画 + 降水概率 + 带伞确认。
 */
@Component
export struct UmbrellaWeatherCard {
  @Prop title: string = '出门前';
  @Prop current: number = 80;        // 降水概率 %
  @Prop weatherTitle: string = '小雨';
  @Prop weatherIcon: string = 'rain';
  @Prop subtitle: string = '';       // 确认状态（如「带上了」）
  @Prop accentColor: string = '#F7C948';
  @Prop motionType: string = 'auto';
  @Prop particleType: string = 'none';
  @State brought: boolean = false;
  @State swayAngle: number = -5;
  @State rainY: number = 0;

  aboutToAppear(): void {
    if (this.motionType === 'none') { return; }
    // 雨伞轻摆（-5° ~ 5° 往返）
    animateTo({ duration: 2200, iterations: -1, curve: Curve.EaseInOut, playMode: PlayMode.Alternate }, () => {
      this.swayAngle = 5;
    });
    // 雨滴下落（0 → 26 循环）
    animateTo({ duration: 1400, iterations: -1, curve: Curve.Linear, playMode: PlayMode.Normal }, () => {
      this.rainY = 26;
    });
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      // 粒子层：雨天背景（不影响布局）
      if (this.motionType !== 'none' && (this.particleType === 'rain' || this.particleType === 'none')) {
        ParticleCanvas({ type: this.particleType === 'none' ? 'rain' : this.particleType, density: 0.4, color: '#7A9ABF' })
          .width('100%')
          .height('100%')
          .position({ x: 0, y: 0 })
      }
      Column({ space: 0 }) {
      // 顶部：标题 + 时间
      Row() {
        Text(this.title)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor('#4A5768')
        Blank()
        Text('07:30')
          .fontSize(11)
          .fontColor('#8A93A3')
      }
      .width('100%')

      // 中部：雨伞插画 + 降水概率
      Row({ space: 8 }) {
        // 雨伞（手绘贴纸 + 轻摆 + 雨滴下落）
        Column() {
          // 雨滴（3 滴，从伞上方下落）
          Row({ space: 8 }) {
            ForEach([0, 1, 2], (i: number) => {
              Text('💧')
                .fontSize(9)
                .opacity(0.7)
                .translate({ y: this.rainY - (i * 8) })
            }, (i: number) => `${i}`)
          }
          .height(20)
          StickerGlyph({ stickerKey: 'umbrella', dim: 64 })
            .rotate({ angle: this.swayAngle })
        }
        .width(76)
        .height(88)
        .justifyContent(FlexAlign.Center)

        Column({ space: 0 }) {
          Text(`${this.current}%`)
            .fontSize(34)
            .fontWeight(FontWeight.Bold)
            .fontColor('#2B3442')
          Text('降水概率')
            .fontSize(11)
            .fontColor('#7A8494')
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
      }
      .width('100%')
      .margin({ top: 6 })

      // 底部：天气词 + 带伞确认按钮
      Row() {
        Text(this.weatherTitle)
          .fontSize(12)
          .fontColor('#4A5768')
          .layoutWeight(1)
        Text(this.brought || this.subtitle === '带上了' ? '带上了 ✓' : '带上了')
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor('#FFFFFF')
          .backgroundColor(this.brought || this.subtitle === '带上了' ? '#34A853' : '#7BAF8E')
          .borderRadius(14)
          .padding({ left: 12, right: 12, top: 5, bottom: 5 })
          .onClick(() => {
            this.brought = !this.brought;
          })
      }
      .width('100%')
      .margin({ top: 8 })
    }
    .width('100%')
    .height('100%')
    .padding(14)
    .alignItems(HorizontalAlign.Start)
    .linearGradient({ angle: 160, colors: [['#EAF4FF', 0.0], ['#F7FAFF', 1.0]] })
    }
  }
}

/**
 * 拉面叫号卡（参考 awe0_io）：翻牌大数字 + 我的号便签 + 排队状态。
 */
@Component
export struct QueueNumberCard {
  @Prop title: string = '拉面叫号';
  @Prop current: number = 42;        // 当前号码
  @Prop subtitle: string = '排队中'; // 状态：排队中 / 叫到我了，去端面
  @Prop accentColor: string = '#E8623A';
  @Prop motionType: string = 'auto';
  @State flipScaleY: number = 1.0;
  private flipTimer: number = -1;

  aboutToAppear(): void {
    if (this.motionType === 'none') { return; }
    // 每 2.6s 翻一次牌：压扁 → 弹开（模拟翻牌器）
    this.flipTimer = setInterval(() => {
      animateTo({ duration: 320, curve: Curve.EaseIn }, () => {
        this.flipScaleY = 0.06;
      });
      setTimeout(() => {
        animateTo({ duration: 360, curve: Curve.EaseOut }, () => {
          this.flipScaleY = 1.0;
        });
      }, 320);
    }, 2600);
  }

  aboutToDisappear(): void {
    if (this.flipTimer >= 0) {
      clearInterval(this.flipTimer);
      this.flipTimer = -1;
    }
  }

  build() {
    Column({ space: 0 }) {
      // 顶部：标题 + 时间
      Row() {
        Text(this.title)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor('#FFF4EC')
        Blank()
        Text('12:10')
          .fontSize(11)
          .fontColor('rgba(255,244,236,0.75)')
      }
      .width('100%')

      // 中部：翻牌数字（两块黑底数字牌 + 我的号便签）
      Row({ space: 10 }) {
        // 数字牌（两位数字，拆成两块）
        Row({ space: 4 }) {
          ForEach(this.current.toString().padStart(2, '0').split(''), (digit: string) => {
            Column() {
              Text(digit)
                .fontSize(40)
                .fontWeight(FontWeight.Bold)
                .fontColor('#FFFFFF')
                .textAlign(TextAlign.Center)
              // 翻牌器中缝
              Divider()
                .color('rgba(255,255,255,0.18)')
                .strokeWidth(1)
                .width('100%')
                .position({ y: '50%' })
            }
            .width(40)
            .height(56)
            .justifyContent(FlexAlign.Center)
            .backgroundColor('#20242B')
            .borderRadius(8)
            .scale({ y: this.flipScaleY })
          }, (d: string, i: number) => `${d}_${i}`)
        }

        // 我的号便签（奶黄小标签，微倾斜）
        Column({ space: 2 }) {
          Text('我的号')
            .fontSize(10)
            .fontColor('#8A6D3B')
          Text(`${this.current}`)
            .fontSize(20)
            .fontWeight(FontWeight.Bold)
            .fontColor('#3A2E12')
        }
        .padding({ left: 10, right: 10, top: 6, bottom: 6 })
        .backgroundColor('#FFF3D6')
        .borderRadius(8)
        .rotate({ angle: -6 })
        .shadow({ radius: 6, color: 'rgba(0,0,0,0.18)', offsetX: 0, offsetY: 3 })
      }
      .width('100%')
      .margin({ top: 12 })

      // 底部：状态文案
      Text(this.subtitle)
        .fontSize(13)
        .fontWeight(FontWeight.Medium)
        .fontColor('#FFF4EC')
        .margin({ top: 12 })
    }
    .width('100%')
    .height('100%')
    .padding(14)
    .alignItems(HorizontalAlign.Start)
    .linearGradient({ angle: 160, colors: [['#F2704A', 0.0], ['#E14E2A', 1.0]] })
  }
}


/** 泡澡水温卡：42° 大数字 + 小黄鸭 + 水波 + 状态 */
@Component
export struct BathTempCard {
  @Prop title: string = '泡澡';
  @Prop current: number = 42;
  @Prop subtitle: string = '水放好了，去泡吧';
  @Prop motionType: string = 'auto';
  @State duckY: number = -4;
  @State waveOpacity: number = 0.75;

  aboutToAppear(): void {
    if (this.motionType === 'none') { return; }
    animateTo({ duration: 1800, iterations: -1, curve: Curve.EaseInOut, playMode: PlayMode.Alternate }, () => {
      this.duckY = 4;
    });
    animateTo({ duration: 2400, iterations: -1, curve: Curve.EaseInOut, playMode: PlayMode.Alternate }, () => {
      this.waveOpacity = 1.0;
    });
  }

  build() {
    Column({ space: 0 }) {
      Row() {
        Text(this.title).fontSize(13).fontWeight(FontWeight.Medium).fontColor('#2B4A5C')
        Blank()
        Text('21:15').fontSize(11).fontColor('#6A8A9C')
      }.width('100%')

      Row({ space: 10 }) {
        Text(`${this.current}°`)
          .fontSize(44)
          .fontWeight(FontWeight.Bold)
          .fontColor('#1E3A4C')
          .layoutWeight(1)
        StickerGlyph({ stickerKey: 'duck', dim: 56 })
          .translate({ y: this.duckY })
      }
      .width('100%')
      .margin({ top: 10 })

      // 水波（两层半圆波）
      Column() {
        Row().width('100%').height(10)
          .linearGradient({ angle: 90, colors: [['#7FC4E8', 0.0], ['#A8DCF5', 1.0]] })
          .borderRadius({ topLeft: 20, topRight: 20 })
        Text(this.subtitle)
          .fontSize(12)
          .fontColor('#FFFFFF')
          .width('100%')
          .textAlign(TextAlign.Center)
          .padding({ top: 4, bottom: 8 })
          .backgroundColor('#6FB8DF')
          .opacity(this.waveOpacity)
      }
      .width('100%')
      .margin({ top: 8 })
      .borderRadius(12)
      .clip(true)
    }
    .width('100%')
    .height('100%')
    .padding(14)
    .alignItems(HorizontalAlign.Start)
    .linearGradient({ angle: 160, colors: [['#E4F4FD', 0.0], ['#F0FAFF', 1.0]] })
  }
}

/** 便利店账单卡：购物清单 + 合计 + 底部商品插画 */
@Component
export struct StoreReceiptCard {
  @Prop title: string = '便利店';
  @Prop current: number = 506;    // 合计金额
  @Prop subtitle: string = '饭团148 肉包160 布丁198';

  build() {
    Column({ space: 0 }) {
      Row() {
        Text(this.title).fontSize(13).fontWeight(FontWeight.Medium).fontColor('#6B4E12')
        Blank()
        Text('18:40').fontSize(11).fontColor('#A08334')
      }.width('100%')

      // 白色小票
      Column({ space: 4 }) {
        ForEach(this.subtitle.split(' '), (item: string) => {
          Row() {
            Text(item.replace(/[0-9]/g, ''))
              .fontSize(12)
              .fontColor('#4A3A18')
              .layoutWeight(1)
            Text(`¥${item.replace(/[^0-9]/g, '')}`)
              .fontSize(12)
              .fontColor('#4A3A18')
          }.width('100%')
        }, (item: string, i: number) => `${item}_${i}`)
        Divider().color('#D8C48A').strokeWidth(1).margin({ top: 4, bottom: 2 })
        Row() {
          Text('合计').fontSize(13).fontWeight(FontWeight.Bold).fontColor('#3A2E12').layoutWeight(1)
          Text(`¥${this.current}`).fontSize(16).fontWeight(FontWeight.Bold).fontColor('#3A2E12')
        }.width('100%')
      }
      .width('100%')
      .padding(12)
      .backgroundColor('#FFFDF4')
      .borderRadius(10)
      .margin({ top: 8 })
      .shadow({ radius: 6, color: 'rgba(120,90,20,0.18)', offsetX: 0, offsetY: 3 })

      // 底部商品插画
      Row({ space: 14 }) {
        StickerGlyph({ stickerKey: 'onigiri', dim: 34 })
        StickerGlyph({ stickerKey: 'coffee', dim: 34 })
        StickerGlyph({ stickerKey: 'gift', dim: 34 })
      }
      .width('100%')
      .justifyContent(FlexAlign.Center)
      .margin({ top: 10 })
    }
    .width('100%')
    .height('100%')
    .padding(14)
    .alignItems(HorizontalAlign.Start)
    .linearGradient({ angle: 160, colors: [['#FFE9A8', 0.0], ['#FFD94D', 1.0]] })
  }
}

/** 洗衣机倒计时卡：滚筒插画 + 倒计时 + 状态 */
@Component
export struct LaundryTimerCard {
  @Prop title: string = '洗衣机';
  @Prop current: number = 0;      // 剩余分钟
  @Prop subtitle: string = '洗好了';
  @Prop motionType: string = 'auto';
  @State drumAngle: number = 0;

  aboutToAppear(): void {
    if (this.motionType === 'none') { return; }
    // 滚筒持续旋转（洗好了就慢速，洗涤中快速）
    animateTo({ duration: this.current === 0 ? 5200 : 1800, iterations: -1, curve: Curve.Linear, playMode: PlayMode.Normal }, () => {
      this.drumAngle = 360;
    });
  }

  build() {
    Column({ space: 0 }) {
      Row() {
        Text(this.title).fontSize(13).fontWeight(FontWeight.Medium).fontColor('#4A5768')
        Blank()
        Text('20:30').fontSize(11).fontColor('#8A93A3')
      }.width('100%')

      Row({ space: 10 }) {
        StickerGlyph({ stickerKey: 'washer', dim: 62 })
          .rotate({ angle: this.drumAngle })
        Column({ space: 2 }) {
          Text(`0:${this.current.toString().padStart(2, '0')}`)
            .fontSize(30)
            .fontWeight(FontWeight.Bold)
            .fontColor('#2B3442')
          Text(this.subtitle)
            .fontSize(12)
            .fontColor(this.current === 0 ? '#34A853' : '#7A8494')
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
      }
      .width('100%')
      .margin({ top: 12 })
    }
    .width('100%')
    .height('100%')
    .padding(14)
    .alignItems(HorizontalAlign.Start)
    .linearGradient({ angle: 160, colors: [['#F7F9FB', 0.0], ['#FFFFFF', 1.0]] })
  }
}

/** 小夜灯开关卡：台灯插画 + 开关 toggle */
@Component
export struct NightLightCard {
  @Prop title: string = '小夜灯';
  @Prop subtitle: string = '晚安';
  @Prop motionType: string = 'auto';
  @Prop particleType: string = 'none';
  @State lightOn: boolean = false;
  @State glowOpacity: number = 0.55;

  aboutToAppear(): void {
    if (this.motionType === 'none') { return; }
    animateTo({ duration: 2000, iterations: -1, curve: Curve.EaseInOut, playMode: PlayMode.Alternate }, () => {
      this.glowOpacity = 1.0;
    });
  }

  build() {
    Column({ space: 0 }) {
      Row() {
        Text(this.title)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.lightOn ? '#6B4E12' : '#8A8578')
        Blank()
        Text('23:30').fontSize(11).fontColor('#A09A88')
      }.width('100%')

      Row({ space: 10 }) {
        CatPlayingBall({ dim: 72, motionType: this.motionType })
          .opacity(this.lightOn ? this.glowOpacity : 0.45)
          .scale({ x: this.lightOn ? 1.0 + (this.glowOpacity - 0.55) * 0.08 : 1.0, y: this.lightOn ? 1.0 + (this.glowOpacity - 0.55) * 0.08 : 1.0 })
        Column({ space: 6 }) {
          Text(this.lightOn ? '晚安' : this.subtitle === '晚安' ? '早安' : this.subtitle)
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.lightOn ? '#6B4E12' : '#6E6A5E')
          // 开关
          Row() {
            Blank()
            Row()
              .width(16)
              .height(16)
              .borderRadius(8)
              .backgroundColor('#FFFFFF')
              .shadow({ radius: 3, color: 'rgba(0,0,0,0.2)', offsetX: 0, offsetY: 1 })
              .margin({ left: this.lightOn ? 16 : 2 })
              .animation({ duration: 200, curve: Curve.EaseOut })
          }
          .width(40)
          .height(22)
          .borderRadius(11)
          .backgroundColor(this.lightOn ? '#F2B84B' : '#D8D2C4')
          .onClick(() => {
            this.lightOn = !this.lightOn;
          })
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
      }
      .width('100%')
      .margin({ top: 14 })
    }
    .width('100%')
    .height('100%')
    .padding(14)
    .alignItems(HorizontalAlign.Start)
    .linearGradient({ angle: 160, colors: [['#F5F1E6', 0.0], ['#EFE9DA', 1.0]] })
  }
}

/** 电车到站卡：LED 字幕 + 电车插画 + 站台号 */
@Component
export struct TrainArrivalCard {
  @Prop title: string = '电车到站';
  @Prop current: number = 2;        // 站台号
  @Prop subtitle: string = '已到站 请上车';
  @Prop motionType: string = 'auto';
  @State trainX: number = -26;
  @State ledOpacity: number = 1.0;

  aboutToAppear(): void {
    if (this.motionType === 'none') { return; }
    animateTo({ duration: 2600, iterations: -1, curve: Curve.EaseInOut, playMode: PlayMode.Alternate }, () => {
      this.trainX = 26;
    });
    animateTo({ duration: 850, iterations: -1, curve: Curve.Linear, playMode: PlayMode.Alternate }, () => {
      this.ledOpacity = 0.5;
    });
  }

  build() {
    Column({ space: 0 }) {
      // LED 字幕屏（闪烁）
      Row() {
        Text(this.subtitle)
          .fontSize(15)
          .fontWeight(FontWeight.Bold)
          .fontColor('#7CFC9A')
          .maxLines(1)
          .opacity(this.ledOpacity)
      }
      .width('100%')
      .padding({ left: 10, right: 10, top: 6, bottom: 6 })
      .backgroundColor('#12202E')
      .borderRadius(8)
      .justifyContent(FlexAlign.Center)

      Row() {
        Text('08:02').fontSize(11).fontColor('#CFE6FF')
        Blank()
        Text(`${this.current} 号站台`).fontSize(11).fontColor('#CFE6FF')
      }
      .width('100%')
      .margin({ top: 6 })

      // 电车插画（左右跑动）
      Row() {
        StickerGlyph({ stickerKey: 'train', dim: 96 })
          .translate({ x: this.trainX })
      }
      .width('100%')
      .justifyContent(FlexAlign.Center)
      .margin({ top: 8 })
    }
    .width('100%')
    .height('100%')
    .padding(14)
    .alignItems(HorizontalAlign.Start)
    .linearGradient({ angle: 160, colors: [['#3A9BE8', 0.0], ['#6FB8F0', 1.0]] })
  }
}


/** 今日日程卡：日历贴纸 + 下一场日程 + 今日数量（数据源 calendar_next） */
@Component
export struct DailyScheduleCard {
  @Prop title: string = '今日日程';
  @Prop current: number = 0;        // 今日日程数
  @Prop subtitle: string = '';      // 下一场（timeText + title）
  @Prop insight: string = '';       // 地点
  @Prop motionType: string = 'auto';
  @Prop cardSize: string = '2x2';
  @Prop particleType: string = 'none';
  @State bellOpacity: number = 0.6;

  aboutToAppear(): void {
    if (this.motionType === 'none') { return; }
    animateTo({ duration: 2000, iterations: -1, curve: Curve.EaseInOut, playMode: PlayMode.Alternate }, () => {
      this.bellOpacity = 1.0;
    });
  }

  build() {
    Column({ space: 0 }) {
      Row() {
        Text(this.title).fontSize(13).fontWeight(FontWeight.Medium).fontColor('#3A4A6B')
        Blank()
        Text(`${this.current} 场`).fontSize(11).fontColor('#7A8AAB')
      }.width('100%')

      Row({ space: 10 }) {
        StickerGlyph({ stickerKey: 'calendar', dim: 52 })
          .opacity(this.bellOpacity)
        Column({ space: 3 }) {
          if (this.subtitle.length > 0) {
            Text(this.subtitle)
              .fontSize(15)
              .fontWeight(FontWeight.Bold)
              .fontColor('#22304A')
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          } else {
            Text('今天没有日程')
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .fontColor('#7A8AAB')
          }
          if (this.insight.length > 0) {
            Text(this.insight)
              .fontSize(11)
              .fontColor('#8A97B5')
              .maxLines(1)
          }
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
      }
      .width('100%')
      .margin({ top: 12 })
    }
    .width('100%')
    .height('100%')
    .padding(14)
    .alignItems(HorizontalAlign.Start)
    .linearGradient({ angle: 160, colors: [['#E8EEFF', 0.0], ['#F4F7FF', 1.0]] })
  }
}

/** 今日步数卡：运动鞋贴纸 + 步数大数字 + 目标进度（数据源 health_steps） */
@Component
export struct DailyStepsCard {
  @Prop title: string = '今日步数';
  @Prop current: number = 0;
  @Prop target: number = 8000;
  @Prop subtitle: string = '';
  @Prop motionType: string = 'auto';
  @Prop cardSize: string = '2x2';
  @Prop particleType: string = 'none';
  @State shoeAngle: number = -8;

  aboutToAppear(): void {
    if (this.motionType === 'none') { return; }
    animateTo({ duration: 900, iterations: -1, curve: Curve.EaseInOut, playMode: PlayMode.Alternate }, () => {
      this.shoeAngle = 8;
    });
  }

  build() {
    Column({ space: 0 }) {
      Row() {
        Text(this.title).fontSize(13).fontWeight(FontWeight.Medium).fontColor('#2B4A3A')
        Blank()
        Text(`目标 ${this.target}`).fontSize(11).fontColor('#6A8A7A')
      }.width('100%')

      Row({ space: 10 }) {
        StickerGlyph({ stickerKey: 'sneaker', dim: 52 })
          .rotate({ angle: this.shoeAngle })
        Column({ space: 2 }) {
          Text(`${this.current}`)
            .fontSize(36)
            .fontWeight(FontWeight.Bold)
            .fontColor('#1E3A2C')
          Text('步')
            .fontSize(12)
            .fontColor('#6A8A7A')
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
      }
      .width('100%')
      .margin({ top: 10 })

      // 进度条
      Row() {
        Row()
          .width(`${Math.min(100, this.target > 0 ? (this.current / this.target) * 100 : 0)}%`)
          .height(6)
          .backgroundColor('#4CAF7D')
          .borderRadius(3)
      }
      .width('100%')
      .height(6)
      .backgroundColor('#D8E8DE')
      .borderRadius(3)
      .margin({ top: 10 })
      .clip(true)
    }
    .width('100%')
    .height('100%')
    .padding(14)
    .alignItems(HorizontalAlign.Start)
    .linearGradient({ angle: 160, colors: [['#E4F5EA', 0.0], ['#F0FAF3', 1.0]] })
  }
}


/** 今日日报卡：日程 + 步数 + 天气三合一（数据源 daily_brief），奶油纸感 + 分区贴纸 */
@Component
export struct DailyBriefCard {
  @Prop title: string = '今日日报';
  @Prop current: number = 0;        // 日程数
  @Prop target: number = 0;         // 步数
  @Prop subtitle: string = '';      // 下一场日程
  @Prop insight: string = '';       // 天气与降水
  @Prop tasksJson: string = '';     // 今日日程标题
  @Prop weatherIcon: string = 'sun';
  @Prop motionType: string = 'auto';
  @Prop cardSize: string = '2x2';
  @Prop particleType: string = 'none';       // 2x2 紧凑版：标题+下一场+步数；2x4 完整版：含日程列表
  @State floatY: number = -3;

  aboutToAppear(): void {
    if (this.motionType === 'none') { return; }
    animateTo({ duration: 2400, iterations: -1, curve: Curve.EaseInOut, playMode: PlayMode.Alternate }, () => {
      this.floatY = 3;
    });
  }

  private eventTitles(): string[] {
    try {
      const arr = JSON.parse(this.tasksJson) as Object[];
      return arr.map((t: Object) => t as string).slice(0, 2);
    } catch (e) {
      return [];
    }
  }

  build() {
    Column({ space: 0 }) {
      // 顶部：标题 + 天气贴纸
      Row() {
        Text(this.title).fontSize(14).fontWeight(FontWeight.Bold).fontColor('#4A3A28')
        Blank()
        Row({ space: 4 }) {
          StickerGlyph({ stickerKey: this.weatherIcon.length > 0 ? this.weatherIcon : 'sun', dim: 22 })
          Text(this.insight).fontSize(10).fontColor('#8A6D4A')
        }
      }.width('100%')

      // 中部：下一场日程（高亮）
      Row({ space: 8 }) {
        StickerGlyph({ stickerKey: 'calendar', dim: 30 })
          .translate({ y: this.floatY })
        Column({ space: 2 }) {
          Text(this.subtitle.length > 0 ? this.subtitle : '今日无日程')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor('#3A2E18')
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
          Text(`${this.current} 场日程`)
            .fontSize(11)
            .fontColor('#8A6D4A')
        }
        .alignItems(HorizontalAlign.Start)
        .layoutWeight(1)
      }
      .width('100%')
      .margin({ top: 10 })

      // 今日日程标题（仅 2x4 显示，2x2 空间不够）
      if (this.cardSize === '2x4') {
        ForEach(this.eventTitles(), (t: string, i: number) => {
          Row({ space: 6 }) {
            Text('·').fontSize(12).fontColor('#B09A78')
            Text(t).fontSize(12).fontColor('#6B5232').maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
          }.width('100%')
        }, (t: string, i: number) => `${i}_${t}`)
      }

      // 底部：步数
      Row({ space: 6 }) {
        StickerGlyph({ stickerKey: 'sneaker', dim: this.cardSize === '2x4' ? 22 : 18 })
        Text(this.target > 0 ? `已走 ${this.target} 步` : '还没走动')
          .fontSize(this.cardSize === '2x4' ? 12 : 11)
          .fontColor('#6B5232')
      }
      .width('100%')
      .margin({ top: this.cardSize === '2x4' ? 10 : 6 })
    }
    .width('100%')
    .height('100%')
    .padding(14)
    .alignItems(HorizontalAlign.Start)
    .linearGradient({ angle: 160, colors: [['#FFF8EC', 0.0], ['#FFEFD6', 1.0]] })
  }
}

/**
 * SDUI 分发器：卡片入口组件只负责接收 LocalStorage 原始字段，再交给对应原子模板。
 * 后续接入 LLM 新模板时，只需扩展 WidgetTemplate + 在此注册分支。
 */
@Component
export struct WidgetSduiRenderer {
  @Prop template: string = 'ring_counter';
  @Prop widgetId: string = '';
  @Prop botId: string = '';
  @Prop nextTriggerText: string = '';
  @Prop title: string = '喝水打卡';
  @Prop preset: string = 'plum_glass';
  @Prop accentColor: string = '';
  @Prop current: number = 0;
  @Prop target: number = 8;
  @Prop unit: string = '杯';
  @Prop subtitle: string = '';
  @Prop insight: string = '';
  @Prop trendJson: string = '[0,0,0,0,0,0,0]';
  @Prop actionType: string = 'increment';
  @Prop step: number = 1;
  @Prop tasksJson: string = '';
  @Prop weatherTitle: string = '晴天';
  @Prop weatherIcon: string = 'sun';
  @Prop leadText: string = '今天是';
  @Prop planText: string = '还有：';
  @Prop laterText: string = '别忘了：';
  @Prop forceWide: boolean = false;
  @Prop lockedWide: boolean = false;
  @Prop cardSize: string = '2x2';
  @Prop particleType: string = 'none';
  @Prop motionType: string = 'auto';
  @Prop customSpecJson: string = '';
  @Prop stickerSpecJson: string = '';
  @Prop photoUri: string = '';
  @Prop photoFrame: string = 'polaroid';
  @Prop imageZoom: number = 1.0;
  @Prop imageFit: string = 'cover';

  aboutToAppear(): void {
    // 任意模板携带 AI 贴纸时先注册，供 StickerGlyph 按 ai:key 取图。
    // 放在生命周期而非 build()：build 会被计数变化/动效反复触发，JSON 解析不应落在热路径。
    if (this.stickerSpecJson.length > 0) {
      ensureAiSticker(this.stickerSpecJson, '');
    }
  }

  build() {
    Column() {
      if (this.template === 'photo_frame') {
        PhotoFrameCard({ title: this.title, photoUri: this.photoUri, photoFrame: this.photoFrame, subtitle: this.subtitle, motionType: this.motionType, imageZoom: this.imageZoom, imageFit: this.imageFit })
      } else if (this.template === 'daily_brief') {
        DailyBriefCard({ title: this.title, current: this.current, target: this.target, subtitle: this.subtitle, insight: this.insight, tasksJson: this.tasksJson, weatherIcon: this.weatherIcon, motionType: this.motionType, cardSize: this.cardSize })
      } else if (this.template === 'daily_schedule') {
        DailyScheduleCard({ title: this.title, current: this.current, subtitle: this.subtitle, insight: this.insight, motionType: this.motionType, cardSize: this.cardSize })
      } else if (this.template === 'daily_steps') {
        DailyStepsCard({ title: this.title, current: this.current, target: this.target, subtitle: this.subtitle, motionType: this.motionType, cardSize: this.cardSize })
      } else if (this.template === 'custom_card') {
        CustomCardRenderer({ specJson: this.customSpecJson, widgetId: this.widgetId, stickerSpecJson: this.stickerSpecJson })
      } else if (this.template === 'journal_sticker') {
        JournalStickerCard({
          widgetId: this.widgetId,
          title: this.title,
          tasksJson: this.tasksJson,
          weatherTitle: this.weatherTitle,
          weatherIcon: this.weatherIcon,
          leadText: this.leadText,
          planText: this.planText,
          laterText: this.laterText,
          preset: this.preset,
          isWidgetCard: true,
          forceWide: this.forceWide,
          lockedWide: this.lockedWide
        })
      } else if (this.template === 'umbrella_weather') {
        UmbrellaWeatherCard({
          title: this.title,
          current: this.current,
          weatherTitle: this.weatherTitle,
          weatherIcon: this.weatherIcon,
          subtitle: this.subtitle,
          accentColor: this.accentColor,
          motionType: this.motionType
        })
      } else if (this.template === 'queue_number') {
        QueueNumberCard({
          title: this.title,
          current: this.current,
          subtitle: this.subtitle,
          accentColor: this.accentColor,
          motionType: this.motionType
        })
      } else if (this.template === 'bath_temp') {
        BathTempCard({ title: this.title, current: this.current, subtitle: this.subtitle, motionType: this.motionType })
      } else if (this.template === 'store_receipt') {
        StoreReceiptCard({ title: this.title, current: this.current, subtitle: this.subtitle })
      } else if (this.template === 'laundry_timer') {
        LaundryTimerCard({ title: this.title, current: this.current, subtitle: this.subtitle, motionType: this.motionType })
      } else if (this.template === 'night_light') {
        NightLightCard({ title: this.title, subtitle: this.subtitle, motionType: this.motionType, particleType: this.particleType })
      } else if (this.template === 'train_arrival') {
        TrainArrivalCard({ title: this.title, current: this.current, subtitle: this.subtitle, motionType: this.motionType })
      } else if (this.template === 'ring_counter') {
        RingCounterCard({
          title: this.title,
          botId: this.botId,
          nextTriggerText: this.nextTriggerText,
          current: this.current,
          target: this.target,
          unit: this.unit,
          preset: this.preset,
          accentColor: this.accentColor,
          actionType: this.actionType,
          step: this.step
        })
      } else if (this.template === 'quick_metric') {
        QuickMetricCard({
          title: this.title,
          botId: this.botId,
          current: this.current,
          unit: this.unit,
          subtitle: this.subtitle,
          preset: this.preset,
          accentColor: this.accentColor,
          actionType: this.actionType,
          step: this.step,
          widgetId: this.widgetId
        })
      } else if (this.template === 'trend_bars') {
        TrendBarsCard({
          title: this.title,
          botId: this.botId,
          current: this.current,
          target: this.target,
          unit: this.unit,
          trendJson: this.trendJson,
          preset: this.preset,
          accentColor: this.accentColor,
          step: this.step
        })
      } else {
        BriefInsightCard({
          title: this.title,
          botId: this.botId,
          insight: this.insight,
          subtitle: this.subtitle,
          unit: this.unit,
          current: this.current,
          preset: this.preset,
          accentColor: this.accentColor,
          widgetId: this.widgetId
        })
      }
    }
    .width('100%')
    .height('100%')
    .linearGradient({
      angle: this.preset === 'sunset_paper' ? 180 : 135,
      colors: this.preset === 'sunset_paper'
        ? [['#FFFDF8', 0.0], ['#FFF1C8', 0.52], ['#FFD08B', 1.0]]
        : [
          [resolveThemePalette(this.preset, this.accentColor).bgStart, 0.0],
          [resolveThemePalette(this.preset, this.accentColor).bgEnd, 1.0]
        ]
    })
  }
}
