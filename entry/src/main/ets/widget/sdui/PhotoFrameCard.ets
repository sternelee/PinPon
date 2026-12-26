/**
 * 照片相框卡：用户选的照片 + 手绘风相框（拍立得/海报/台历）。
 * 照片用 Image 加载 URI，边框用手绘贴纸与色块装饰，走 awe0_io 的可爱纸感路线。
 */

import { StickerGlyph } from './JournalStickerCard';

@Component
export struct PhotoFrameCard {
  @Prop title: string = '照片相框';
  @Prop photoUri: string = '';
  @Prop photoFrame: string = 'polaroid';   // polaroid/poster/desk_calendar
  @Prop subtitle: string = '';             // 照片配文（如「周末的猫」）
  @Prop motionType: string = 'auto';
  @Prop imageZoom: number = 1.0;        // 图片缩放（编辑调整）
  @Prop imageFit: string = 'cover';     // 裁剪模式：cover(裁剪填满)/contain(完整显示)
  @State tiltAngle: number = -2;

  aboutToAppear(): void {
    if (this.motionType === 'none') { return; }
    animateTo({ duration: 3200, iterations: -1, curve: Curve.EaseInOut, playMode: PlayMode.Alternate }, () => {
      this.tiltAngle = 2;
    });
  }

  build() {
    Column({ space: 0 }) {
      if (this.photoFrame === 'poster') {
        this.posterFrame()
      } else if (this.photoFrame === 'desk_calendar') {
        this.deskCalendarFrame()
      } else {
        this.polaroidFrame()
      }
    }
    .width('100%')
    .height('100%')
    .alignItems(HorizontalAlign.Center)
    .justifyContent(FlexAlign.Center)
    .linearGradient({ angle: 160, colors: this.frameBg() })
  }

  private frameBg(): Array<[string, number]> {
    if (this.photoFrame === 'poster') {
      return [['#F5E6D3', 0.0], ['#EDD9BE', 1.0]];
    }
    if (this.photoFrame === 'desk_calendar') {
      return [['#E8F0F5', 0.0], ['#DCE8EF', 1.0]];
    }
    // polaroid 拍立得：奶油白
    return [['#FFFDF6', 0.0], ['#FFF6E6', 1.0]];
  }

  /** 拍立得相框：白边厚底 + 微倾斜 + 手绘贴纸角标 + 底部配文 */
  @Builder
  private polaroidFrame() {
    Column({ space: 0 }) {
      // 照片区（白边相框）
      Column() {
        if (this.photoUri.length > 0) {
          Image(this.photoUri.startsWith('file://') || this.photoUri.startsWith('memory://') ? this.photoUri : `file://${this.photoUri}`)
            .width('100%')
            .aspectRatio(1.0)
            .objectFit(this.imageFit === 'contain' ? ImageFit.Contain : ImageFit.Cover)
            .scale({ x: this.imageZoom, y: this.imageZoom })
            .borderRadius(4)
        } else {
          Column({ space: 6 }) {
            StickerGlyph({ stickerKey: 'spark', dim: 40 })
            Text('选一张照片')
              .fontSize(13)
              .fontColor('#B0A48C')
          }
          .width('100%')
          .aspectRatio(1.0)
          .justifyContent(FlexAlign.Center)
          .backgroundColor('#F5EFE2')
          .borderRadius(4)
        }
      }
      .width('82%')
      .padding(8)
      .backgroundColor('#FFFFFF')
      .borderRadius(6)
      .shadow({ radius: 12, color: 'rgba(120,90,40,0.22)', offsetX: 0, offsetY: 5 })
      .rotate({ angle: this.tiltAngle })

      // 底部配文 + 手绘贴纸角标
      Row({ space: 6 }) {
        StickerGlyph({ stickerKey: 'heart', dim: 18 })
        Text(this.subtitle.length > 0 ? this.subtitle : this.title)
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor('#6B5232')
      }
      .margin({ top: 12 })
    }
    .alignItems(HorizontalAlign.Center)
  }

  /** 海报相框：顶部大标题 + 照片 + 底部装饰条 */
  @Builder
  private posterFrame() {
    Column({ space: 0 }) {
      // 顶部标题（海报风大写）
      Text(this.subtitle.length > 0 ? this.subtitle : this.title)
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor('#5A4230')
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .margin({ top: 14, bottom: 10 })

      // 照片
      Column() {
        if (this.photoUri.length > 0) {
          Image(this.photoUri.startsWith('file://') || this.photoUri.startsWith('memory://') ? this.photoUri : `file://${this.photoUri}`)
            .width('100%')
            .aspectRatio(1.1)
            .objectFit(this.imageFit === 'contain' ? ImageFit.Contain : ImageFit.Cover)
            .scale({ x: this.imageZoom, y: this.imageZoom })
            .borderRadius(8)
        } else {
          Column({ space: 6 }) {
            StickerGlyph({ stickerKey: 'spark', dim: 40 })
            Text('选一张照片')
              .fontSize(13)
              .fontColor('#B09A78')
          }
          .width('100%')
          .aspectRatio(1.1)
          .justifyContent(FlexAlign.Center)
          .backgroundColor('#EFE2CC')
          .borderRadius(8)
        }
      }
      .width('86%')
      .shadow({ radius: 14, color: 'rgba(120,80,40,0.25)', offsetX: 0, offsetY: 6 })

      // 底部装饰（手绘贴纸一排）
      Row({ space: 16 }) {
        StickerGlyph({ stickerKey: 'flower', dim: 24 })
        StickerGlyph({ stickerKey: 'leaf', dim: 24 })
        StickerGlyph({ stickerKey: 'sun', dim: 24 })
      }
      .margin({ top: 14, bottom: 12 })
    }
    .alignItems(HorizontalAlign.Center)
  }

  /** 台历相框：顶部装订环 + 照片 + 底部日期栏 */
  @Builder
  private deskCalendarFrame() {
    Column({ space: 0 }) {
      // 顶部装订环（两个金属环）
      Row({ space: 60 }) {
        ForEach([0, 1], (i: number) => {
          Column() {
            Row()
              .width(8)
              .height(8)
              .borderRadius(4)
              .backgroundColor('#8A96A5')
          }
          .width(14)
          .height(14)
          .borderRadius(7)
          .backgroundColor('#C9D6E2')
          .border({ width: 1.5, color: '#8A96A5' })
          .justifyContent(FlexAlign.Center)
        }, (i: number) => `${i}`)
      }
      .margin({ top: 8, bottom: -6 })
      .zIndex(2)

      // 台历主体（白卡）
      Column({ space: 0 }) {
        // 日期栏
        Row() {
          Text(this.todayText())
            .fontSize(13)
            .fontWeight(FontWeight.Bold)
            .fontColor('#4A5768')
          Blank()
          StickerGlyph({ stickerKey: 'calendar', dim: 18 })
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 8, bottom: 6 })

        // 照片
        if (this.photoUri.length > 0) {
          Image(this.photoUri.startsWith('file://') || this.photoUri.startsWith('memory://') ? this.photoUri : `file://${this.photoUri}`)
            .width('100%')
            .aspectRatio(1.3)
            .objectFit(this.imageFit === 'contain' ? ImageFit.Contain : ImageFit.Cover)
            .scale({ x: this.imageZoom, y: this.imageZoom })
        } else {
          Column({ space: 4 }) {
            StickerGlyph({ stickerKey: 'spark', dim: 32 })
            Text('选一张照片')
              .fontSize(12)
              .fontColor('#9AA5B5')
          }
          .width('100%')
          .aspectRatio(1.3)
          .justifyContent(FlexAlign.Center)
          .backgroundColor('#F0F4F8')
        }

        // 底部配文
        Text(this.subtitle.length > 0 ? this.subtitle : this.title)
          .fontSize(12)
          .fontColor('#6E7F92')
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .padding({ top: 8, bottom: 10 })
      }
      .width('84%')
      .backgroundColor('#FFFFFF')
      .borderRadius(10)
      .clip(true)
      .shadow({ radius: 12, color: 'rgba(60,80,100,0.2)', offsetX: 0, offsetY: 5 })
    }
    .alignItems(HorizontalAlign.Center)
  }

  private todayText(): string {
    const d = new Date();
    const week = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'][d.getDay()];
    return `${d.getMonth() + 1}月${d.getDate()}日 ${week}`;
  }
}
