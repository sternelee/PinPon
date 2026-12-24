/**
 * 动效图标组件库（矢量路径与动画关键帧参数源自开源 https://animateicons.in 的 Lucide 系列）
 * 实现：ArkUI Shape.viewPort 矢量映射 + Path 绘制 + animateTo 关键帧动画（60fps 原生流畅）。
 */

@Component
export struct SendHorizontalIcon {
  @Prop color: string = '#1C1A19';
  @Prop dim: number = 22;
  @Prop strokeW: number = 2;
  @Prop @Watch('onPropTrigger') trigger: number = 0;
  @State planeX: number = 0;
  @State planeOpacity: number = 1;

  onPropTrigger(): void {
    this.onPlay();
  }

  onPlay(): void {
    animateTo({ duration: 360, curve: Curve.EaseIn }, () => {
      this.planeX = 12;
      this.planeOpacity = 0;
    });
    setTimeout(() => {
      this.planeX = -12;
      animateTo({ duration: 495, curve: Curve.EaseOut }, () => {
        this.planeX = 0;
        this.planeOpacity = 1;
      });
    }, 370);
  }

  build() {
    Stack() {
      Path()
        .commands('M22 12 L3.8 3.2 L7.2 11.4 L3.8 20.8 L22 12 M7.2 12 L21 12')
        .width(px2vp(24)).height(px2vp(24))
        .fill('transparent')
        .stroke(this.color)
        .strokeWidth(this.strokeW * px2vp(24) / this.dim)
        .strokeLineCap(LineCapStyle.Round)
        .strokeLineJoin(LineJoinStyle.Round)
        .scale({ x: this.dim / px2vp(24), y: this.dim / px2vp(24) })
    }
    .hitTestBehavior(HitTestMode.None)
    .width(this.dim).height(this.dim)
    .translate({ x: this.planeX * (this.dim / 24) })
    .opacity(this.planeOpacity)
  }
}

@Component
export struct PlusIcon {
  @Prop color: string = '#1C1A19';
  @Prop dim: number = 20;
  @Prop strokeW: number = 2;
  @Prop @Watch('onPropTrigger') trigger: number = 0;
  @State rot: number = 0;
  @State sc: number = 1;

  onPropTrigger(): void {
    this.onPlay();
  }

  onPlay(): void {
    animateTo({ duration: 250, curve: Curve.EaseInOut }, () => {
      this.rot += 90;
      this.sc = 1.2;
    });
    setTimeout(() => {
      animateTo({ duration: 250, curve: Curve.EaseInOut }, () => {
        this.sc = 1;
      });
    }, 250);
  }

  build() {
    Stack() {
      Path()
        .commands('M5 12h14M12 5v14')
        .width(px2vp(24)).height(px2vp(24))
        .fill('transparent')
        .stroke(this.color)
        .strokeWidth(this.strokeW * px2vp(24) / this.dim)
        .strokeLineCap(LineCapStyle.Round)
        .scale({ x: this.dim / px2vp(24), y: this.dim / px2vp(24) })
    }
    .hitTestBehavior(HitTestMode.None)
    .width(this.dim).height(this.dim)
    .rotate({ angle: this.rot, centerX: '50%', centerY: '50%' })
    .scale({ x: this.sc, y: this.sc })
  }
}

@Component
export struct MenuIcon {
  @Prop color: string = '#1C1A19';
  @Prop dim: number = 22;
  @Prop strokeW: number = 2.2;
  @Prop @Watch('onPropTrigger') trigger: number = 0;
  @State s1: number = 1;
  @State s2: number = 1;
  @State s3: number = 1;

  onPropTrigger(): void {
    this.onPlay();
  }

  onPlay(): void {
    const targets = [0.8, 0.6, 0.4];
    const delays = [0, 60, 120];
    for (let i = 0; i < 3; i++) {
      setTimeout(() => {
        animateTo({ duration: 300, curve: Curve.EaseInOut }, () => {
          if (i === 0) this.s1 = targets[i];
          if (i === 1) this.s2 = targets[i];
          if (i === 2) this.s3 = targets[i];
        });
        setTimeout(() => {
          animateTo({ duration: 300, curve: Curve.EaseInOut }, () => {
            if (i === 0) this.s1 = 1;
            if (i === 1) this.s2 = 1;
            if (i === 2) this.s3 = 1;
          });
        }, 300);
      }, delays[i]);
    }
  }

  build() {
    Column({ space: (this.dim * 6) / 24 }) {
      Row().width((this.dim * 16) / 24).height(this.strokeW).backgroundColor(this.color).borderRadius(2).scale({ x: this.s1 })
      Row().width((this.dim * 16) / 24).height(this.strokeW).backgroundColor(this.color).borderRadius(2).scale({ x: this.s2 })
      Row().width((this.dim * 16) / 24).height(this.strokeW).backgroundColor(this.color).borderRadius(2).scale({ x: this.s3 })
    }
    .alignItems(HorizontalAlign.Center)
    .justifyContent(FlexAlign.Center)
    .width(this.dim)
    .height(this.dim)
    .hitTestBehavior(HitTestMode.None)
  }
}

@Component
export struct MessageCircleIcon {
  @Prop color: string = '#1C1A19';
  @Prop dim: number = 20;
  @Prop strokeW: number = 2;
  @Prop @Watch('onPropTrigger') trigger: number = 0;
  @State sc: number = 1;

  onPropTrigger(): void {
    this.onPlay();
  }

  onPlay(): void {
    animateTo({ duration: 227, curve: Curve.EaseInOut }, () => {
      this.sc = 0.7;
    });
    setTimeout(() => {
      animateTo({ duration: 260, curve: Curve.EaseInOut }, () => {
        this.sc = 1.05;
      });
    }, 230);
    setTimeout(() => {
      animateTo({ duration: 160, curve: Curve.EaseInOut }, () => {
        this.sc = 1;
      });
    }, 490);
  }

  build() {
    Stack() {
      Circle({ width: this.dim * 0.78, height: this.dim * 0.78 })
        .fill('transparent')
        .stroke(this.color)
        .strokeWidth(this.strokeW)
        .offset({ x: 0, y: -this.dim * 0.04 })
      Path()
        .commands('M5 14 L3.2 20.8 L10.5 19')
        .width(px2vp(24)).height(px2vp(24))
        .fill('transparent')
        .stroke(this.color)
        .strokeWidth(this.strokeW * px2vp(24) / this.dim)
        .strokeLineCap(LineCapStyle.Round)
        .strokeLineJoin(LineJoinStyle.Round)
        .scale({ x: this.dim / px2vp(24), y: this.dim / px2vp(24) })
    }
    .hitTestBehavior(HitTestMode.None)
    .width(this.dim).height(this.dim)
    .scale({ x: this.sc, y: this.sc })
  }
}

@Component
export struct LayoutGridIcon {
  @Prop color: string = '#1C1A19';
  @Prop dim: number = 20;
  @Prop strokeW: number = 2;
  @Prop @Watch('onPropTrigger') trigger: number = 0;
  @State s1: number = 1;
  @State s2: number = 1;
  @State s3: number = 1;
  @State s4: number = 1;

  onPropTrigger(): void {
    this.onPlay();
  }

  onPlay(): void {
    const delays = [0, 40, 80, 120];
    for (let i = 0; i < 4; i++) {
      setTimeout(() => {
        animateTo({ duration: 175, curve: Curve.EaseInOut }, () => {
          if (i === 0) this.s1 = 1.22;
          if (i === 1) this.s2 = 1.22;
          if (i === 2) this.s3 = 1.22;
          if (i === 3) this.s4 = 1.22;
        });
        setTimeout(() => {
          animateTo({ duration: 100, curve: Curve.EaseInOut }, () => {
            if (i === 0) this.s1 = 0.96;
            if (i === 1) this.s2 = 0.96;
            if (i === 2) this.s3 = 0.96;
            if (i === 3) this.s4 = 0.96;
          });
        }, 175);
        setTimeout(() => {
          animateTo({ duration: 150, curve: Curve.EaseInOut }, () => {
            if (i === 0) this.s1 = 1;
            if (i === 1) this.s2 = 1;
            if (i === 2) this.s3 = 1;
            if (i === 3) this.s4 = 1;
          });
        }, 275);
      }, delays[i]);
    }
  }

  @Builder
  private oneTile(sc: number) {
    Column()
      .width((this.dim * 7) / 24)
      .height((this.dim * 7) / 24)
      .borderRadius((this.dim * 1.5) / 24)
      .border({ width: this.strokeW, color: this.color })
      .scale({ x: sc, y: sc })
  }

  build() {
    Column({ space: (this.dim * 3) / 24 }) {
      Row({ space: (this.dim * 3) / 24 }) {
        this.oneTile(this.s1)
        this.oneTile(this.s2)
      }
      .justifyContent(FlexAlign.Center)
      Row({ space: (this.dim * 3) / 24 }) {
        this.oneTile(this.s4)
        this.oneTile(this.s3)
      }
      .justifyContent(FlexAlign.Center)
    }
    .width(this.dim).height(this.dim)
    .justifyContent(FlexAlign.Center)
    .hitTestBehavior(HitTestMode.None)
  }
}

@Component
export struct ClockIcon {
  @Prop color: string = '#1C1A19';
  @Prop dim: number = 20;
  @Prop strokeW: number = 2;
  @Prop @Watch('onPropTrigger') trigger: number = 0;
  @State rot: number = 0;

  onPropTrigger(): void {
    this.onPlay();
  }

  onPlay(): void {
    animateTo({ duration: 900, curve: Curve.EaseInOut }, () => {
      this.rot += 360;
    });
  }

  build() {
    Stack() {
      Circle({ width: this.dim - this.strokeW * 2, height: this.dim - this.strokeW * 2 })
        .fill('transparent')
        .stroke(this.color)
        .strokeWidth(this.strokeW)
      Stack() {
        Path()
          .commands('M12 6V12')
          .width(px2vp(24)).height(px2vp(24))
          .fill('transparent')
          .stroke(this.color)
          .strokeWidth(this.strokeW * px2vp(24) / this.dim)
          .strokeLineCap(LineCapStyle.Round)
          .scale({ x: this.dim / px2vp(24), y: this.dim / px2vp(24) })
        Path()
          .commands('M12 12L16 14')
          .width(px2vp(24)).height(px2vp(24))
          .fill('transparent')
          .stroke(this.color)
          .strokeWidth(this.strokeW * px2vp(24) / this.dim)
          .strokeLineCap(LineCapStyle.Round)
          .scale({ x: this.dim / px2vp(24), y: this.dim / px2vp(24) })
      }
      .width(this.dim).height(this.dim)
      .rotate({ angle: this.rot, centerX: '50%', centerY: '50%' })
    }
    .hitTestBehavior(HitTestMode.None)
    .width(this.dim).height(this.dim)
  }
}

@Component
export struct SparklesIcon {
  @Prop color: string = '#1C1A19';
  @Prop dim: number = 20;
  @Prop strokeW: number = 2;
  @Prop @Watch('onPropTrigger') trigger: number = 0;
  @State bigRot: number = 0;
  @State bigSc: number = 1;
  @State plusRot: number = 0;
  @State plusSc: number = 1;

  onPropTrigger(): void {
    this.onPlay();
  }

  onPlay(): void {
    animateTo({ duration: 280, curve: Curve.EaseInOut }, () => {
      this.bigRot = 14;
      this.bigSc = 1.1;
    });
    setTimeout(() => {
      animateTo({ duration: 280, curve: Curve.EaseInOut }, () => {
        this.bigRot = -8;
        this.bigSc = 0.95;
      });
    }, 280);
    setTimeout(() => {
      animateTo({ duration: 240, curve: Curve.EaseInOut }, () => {
        this.bigRot = 0;
        this.bigSc = 1;
      });
    }, 560);
    setTimeout(() => {
      animateTo({ duration: 300, curve: Curve.EaseInOut }, () => {
        this.plusRot = 45;
        this.plusSc = 1.3;
      });
    }, 120);
    setTimeout(() => {
      animateTo({ duration: 300, curve: Curve.EaseInOut }, () => {
        this.plusRot = 0;
        this.plusSc = 1;
      });
    }, 420);
  }

  build() {
    Stack() {
      Stack() {
        Path()
          .commands('M11.017 2.814a1 1 0 0 1 1.966 0l1.051 5.558a2 2 0 0 0 1.594 1.594l5.558 1.051a1 1 0 0 1 0 1.966l-5.558 1.051a2 2 0 0 0-1.594 1.594l-1.051 5.558a1 1 0 0 1-1.966 0l-1.051-5.558a2 2 0 0 0-1.594-1.594l-5.558-1.051a1 1 0 0 1 0-1.966l5.558-1.051a2 2 0 0 0 1.594-1.594z')
          .width(px2vp(24)).height(px2vp(24))
          .fill('transparent').stroke(this.color).strokeWidth(this.strokeW * px2vp(24) / this.dim).strokeLineJoin(LineJoinStyle.Round)
          .scale({ x: this.dim / px2vp(24), y: this.dim / px2vp(24) })
      }
      .width(this.dim).height(this.dim)
      .rotate({ angle: this.bigRot })
      .scale({ x: this.bigSc, y: this.bigSc })

      Stack() {
        Path()
          .commands('M20 2v4 M22 4h-4')
          .width(px2vp(24)).height(px2vp(24))
          .fill('transparent').stroke(this.color).strokeWidth(this.strokeW * px2vp(24) / this.dim).strokeLineCap(LineCapStyle.Round)
          .scale({ x: this.dim / px2vp(24), y: this.dim / px2vp(24) })
      }
      .width(this.dim).height(this.dim)
      .rotate({ angle: this.plusRot, centerX: (this.dim * 20) / 24, centerY: (this.dim * 4) / 24 })
      .scale({ x: this.plusSc, y: this.plusSc })

      Path()
        .commands('M6 20a2 2 0 1 1-4 0a2 2 0 1 1 4 0')
        .width(px2vp(24)).height(px2vp(24))
        .fill('transparent').stroke(this.color).strokeWidth(this.strokeW * px2vp(24) / this.dim)
        .scale({ x: this.dim / px2vp(24), y: this.dim / px2vp(24) })
    }
    .hitTestBehavior(HitTestMode.None)
    .width(this.dim).height(this.dim)
  }
}

@Component
export struct SlidersHorizontalIcon {
  @Prop color: string = '#1C1A19';
  @Prop dim: number = 20;
  @Prop strokeW: number = 2;
  @Prop @Watch('onPropTrigger') trigger: number = 0;
  @State x1: number = 0;
  @State x2: number = 0;
  @State x3: number = 0;
  @State op: number = 1;

  onPropTrigger(): void {
    this.onPlay();
  }

  onPlay(): void {
    const shifts = [3, -3, 3];
    for (let i = 0; i < 3; i++) {
      setTimeout(() => {
        animateTo({ duration: 350, curve: Curve.EaseInOut }, () => {
          if (i === 0) this.x1 = shifts[i];
          if (i === 1) this.x2 = shifts[i];
          if (i === 2) this.x3 = shifts[i];
        });
        setTimeout(() => {
          animateTo({ duration: 350, curve: Curve.EaseInOut }, () => {
            if (i === 0) this.x1 = 0;
            if (i === 1) this.x2 = 0;
            if (i === 2) this.x3 = 0;
          });
        }, 350);
      }, i * 50);
    }
    animateTo({ duration: 300, curve: Curve.EaseInOut }, () => {
      this.op = 0.6;
    });
    setTimeout(() => {
      animateTo({ duration: 300, curve: Curve.EaseInOut }, () => {
        this.op = 1;
      });
    }, 300);
  }

  build() {
    Stack() {
      Stack() {
        Path()
          .commands('M3 5h9 M21 5h-5 M3 12h5 M12 12h9 M3 19h7 M16 19h5')
          .width(px2vp(24)).height(px2vp(24))
          .fill('transparent').stroke(this.color).strokeWidth(this.strokeW * px2vp(24) / this.dim).strokeLineCap(LineCapStyle.Round)
          .scale({ x: this.dim / px2vp(24), y: this.dim / px2vp(24) })
      }
      .width(this.dim).height(this.dim)
      .opacity(this.op)

      Stack() {
        Path().commands('M14 3v4').width(px2vp(24)).height(px2vp(24)).fill('transparent').stroke(this.color).strokeWidth(this.strokeW * px2vp(24) / this.dim).strokeLineCap(LineCapStyle.Round).scale({ x: this.dim / px2vp(24), y: this.dim / px2vp(24) })
      }
      .width(this.dim).height(this.dim)
      .translate({ x: this.x1 * (this.dim / 24) })

      Stack() {
        Path().commands('M8 10v4').width(px2vp(24)).height(px2vp(24)).fill('transparent').stroke(this.color).strokeWidth(this.strokeW * px2vp(24) / this.dim).strokeLineCap(LineCapStyle.Round).scale({ x: this.dim / px2vp(24), y: this.dim / px2vp(24) })
      }
      .width(this.dim).height(this.dim)
      .translate({ x: this.x2 * (this.dim / 24) })

      Stack() {
        Path().commands('M16 17v4').width(px2vp(24)).height(px2vp(24)).fill('transparent').stroke(this.color).strokeWidth(this.strokeW * px2vp(24) / this.dim).strokeLineCap(LineCapStyle.Round).scale({ x: this.dim / px2vp(24), y: this.dim / px2vp(24) })
      }
      .width(this.dim).height(this.dim)
      .translate({ x: this.x3 * (this.dim / 24) })
    }
    .hitTestBehavior(HitTestMode.None)
    .width(this.dim).height(this.dim)
  }
}

@Component
export struct MicIcon {
  @Prop color: string = '#1C1A19';
  @Prop dim: number = 20;
  @Prop strokeW: number = 2;
  @Prop @Watch('onPropTrigger') trigger: number = 0;
  @State capSc: number = 1;
  @State standSc: number = 1;

  onPropTrigger(): void {
    this.onPlay();
  }

  onPlay(): void {
    animateTo({ duration: 210, curve: Curve.EaseInOut }, () => {
      this.capSc = 1.1;
      this.standSc = 1.06;
    });
    setTimeout(() => {
      animateTo({ duration: 210, curve: Curve.EaseInOut }, () => {
        this.capSc = 0.96;
        this.standSc = 0.97;
      });
    }, 210);
    setTimeout(() => {
      animateTo({ duration: 180, curve: Curve.EaseInOut }, () => {
        this.capSc = 1;
        this.standSc = 1;
      });
    }, 420);
  }

  build() {
    Stack() {
      Stack() {
        Path().commands('M9 5a3 3 0 0 1 6 0v7a3 3 0 0 1-6 0V5z')
          .width(px2vp(24)).height(px2vp(24))
          .fill('transparent').stroke(this.color).strokeWidth(this.strokeW * px2vp(24) / this.dim)
          .scale({ x: this.dim / px2vp(24), y: this.dim / px2vp(24) })
      }
      .width(this.dim).height(this.dim)
      .scale({ x: this.capSc, y: this.capSc })

      Stack() {
        Path().commands('M12 19v3 M19 10v2a7 7 0 0 1-14 0v-2')
          .width(px2vp(24)).height(px2vp(24))
          .fill('transparent').stroke(this.color).strokeWidth(this.strokeW * px2vp(24) / this.dim).strokeLineCap(LineCapStyle.Round)
          .scale({ x: this.dim / px2vp(24), y: this.dim / px2vp(24) })
      }
      .width(this.dim).height(this.dim)
      .scale({ x: this.standSc, y: this.standSc })
    }
    .hitTestBehavior(HitTestMode.None)
    .width(this.dim).height(this.dim)
  }
}


/** 眼睛图标（lucide eye / eye-off）：on=false 时叠加斜线表示隐藏 */
@Component
export struct EyeIcon {
  @Prop color: string = '#1C1A19';
  @Prop dim: number = 18;
  @Prop strokeW: number = 2;
  @Prop on: boolean = true;

  build() {
    Stack() {
      // 眼睛外轮廓（椭圆弧线）
      Path().commands('M2 12C4.5 7 8 4.5 12 4.5C16 4.5 19.5 7 22 12C19.5 17 16 19.5 12 19.5C8 19.5 4.5 17 2 12Z')
        .width(px2vp(24)).height(px2vp(24))
        .fill('transparent').stroke(this.color).strokeWidth(this.strokeW * px2vp(24) / this.dim).strokeLineCap(LineCapStyle.Round)
        .scale({ x: this.dim / px2vp(24), y: this.dim / px2vp(24) })
      // 瞳孔
      Circle({ width: px2vp(5.5), height: px2vp(5.5) })
        .fill('transparent')
        .stroke(this.color)
        .strokeWidth(this.strokeW * px2vp(24) / this.dim)
        .scale({ x: this.dim / px2vp(24), y: this.dim / px2vp(24) })
      // 隐藏时的斜线（eye-off）
      if (!this.on) {
        Path().commands('M3 3L21 21')
          .width(px2vp(24)).height(px2vp(24))
          .fill('transparent').stroke(this.color).strokeWidth(this.strokeW * px2vp(24) / this.dim).strokeLineCap(LineCapStyle.Round)
          .scale({ x: this.dim / px2vp(24), y: this.dim / px2vp(24) })
      }
    }
    .hitTestBehavior(HitTestMode.None)
    .width(this.dim).height(this.dim)
  }
}

@Component
export struct CloseIcon {
  @Prop color: string = '#1C1A19';
  @Prop dim: number = 18;
  @Prop strokeW: number = 2;

  build() {
    Stack() {
      Path().commands('M18 6L6 18M6 6l12 12')
        .width(px2vp(24)).height(px2vp(24))
        .fill('transparent').stroke(this.color).strokeWidth(this.strokeW * px2vp(24) / this.dim).strokeLineCap(LineCapStyle.Round)
        .scale({ x: this.dim / px2vp(24), y: this.dim / px2vp(24) })
    }
    .hitTestBehavior(HitTestMode.None)
    .width(this.dim).height(this.dim)
  }
}

@Component
export struct RotateCcwIcon {
  @Prop color: string = '#1C1A19';
  @Prop dim: number = 20;
  @Prop strokeW: number = 2;
  @Prop @Watch('onPropTrigger') trigger: number = 0;
  @State rot: number = 0;
  @State sc: number = 1;

  onPropTrigger(): void {
    this.onPlay();
  }

  onPlay(): void {
    // spinVariants: rotate [0, -360], scale [1, 0.9, 1], duration 0.8s easeInOut
    animateTo({ duration: 400, curve: Curve.EaseInOut }, () => {
      this.rot -= 180;
      this.sc = 0.9;
    });
    setTimeout(() => {
      animateTo({ duration: 400, curve: Curve.EaseInOut }, () => {
        this.rot -= 180;
        this.sc = 1;
      });
    }, 400);
  }

  build() {
    Stack() {
      Path()
        .commands('M3.00 12.00 L3.42 14.71 L4.63 17.16 L6.52 19.14 L8.92 20.46 L11.61 20.99 L14.33 20.69 L16.84 19.59 L18.89 17.79 L20.31 15.44 L20.97 12.78 L20.79 10.05 L19.79 7.50 L18.08 5.36 L15.80 3.84 L13.17 3.08 L10.44 3.14 L7.84 4.02 L5.64 5.64 M3.2 3.2 L3.2 8.2 L8.2 8.2')
        .width(px2vp(24)).height(px2vp(24))
        .fill('transparent')
        .stroke(this.color)
        .strokeWidth(this.strokeW * px2vp(24) / this.dim)
        .strokeLineCap(LineCapStyle.Round)
        .strokeLineJoin(LineJoinStyle.Round)
        .scale({ x: this.dim / px2vp(24), y: this.dim / px2vp(24) })
    }
    .hitTestBehavior(HitTestMode.None)
    .width(this.dim).height(this.dim)
    .rotate({ angle: this.rot, centerX: '50%', centerY: '50%' })
    .scale({ x: this.sc, y: this.sc })
  }
}

@Component
export struct BellIcon {
  @Prop color: string = '#1C1A19';
  @Prop dim: number = 20;
  @Prop strokeW: number = 2;
  @Prop @Watch('onPropTrigger') trigger: number = 0;
  @State rot: number = 0;
  @State clapX: number = 0;

  onPropTrigger(): void {
    this.onPlay();
  }

  onPlay(): void {
    // bellVariants: rotate [0, -12, 10.2, -6, 3, 0], duration 1.1s easeInOut（顶部中心摆动衰减）
    const angles = [-12, 10.2, -6, 3, 0];
    const claps = [1.7, -1.4, 0.8, -0.4, 0];
    for (let i = 0; i < angles.length; i++) {
      setTimeout(() => {
        animateTo({ duration: 220, curve: Curve.EaseInOut }, () => {
          this.rot = angles[i];
          this.clapX = claps[i];
        });
      }, i * 220);
    }
  }

  build() {
    Stack() {
      Path()
        .commands('M3.4 15.8 L5.8 11.0 L6.29 6.65 L6.80 5.50 L7.54 4.49 L8.47 3.65 L9.56 3.02 L10.75 2.63 L12.00 2.50 L13.25 2.63 L14.44 3.02 L15.53 3.65 L16.46 4.49 L17.20 5.50 L17.71 6.65 L18.2 11.0 L20.6 15.8 L3.4 15.8')
        .width(px2vp(24)).height(px2vp(24))
        .fill('transparent')
        .stroke(this.color)
        .strokeWidth(this.strokeW * px2vp(24) / this.dim)
        .strokeLineCap(LineCapStyle.Round)
        .strokeLineJoin(LineJoinStyle.Round)
        .scale({ x: this.dim / px2vp(24), y: this.dim / px2vp(24) })
    }
    .hitTestBehavior(HitTestMode.None)
    .width(this.dim).height(this.dim)
    .rotate({ angle: this.rot, centerX: '50%', centerY: (this.dim * 3) / 24 })
    // 铃舌（单独摆动 + 随主体微旋近似即可）
  }
}

@Component
export struct ArrowLeftIcon {
  @Prop color: string = '#1C1A19';
  @Prop dim: number = 24;
  @Prop strokeW: number = 2;
  @Prop @Watch('onPropTrigger') trigger: number = 0;
  @State x: number = 0;

  onPropTrigger(): void {
    this.onPlay();
  }

  onPlay(): void {
    // nudgeVariants: x [0, 2, -4, 0], times [0, 0.2, 0.6, 1], duration 0.6s
    animateTo({ duration: 120, curve: Curve.EaseInOut }, () => {
      this.x = 2 * (this.dim / 24);
    });
    setTimeout(() => {
      animateTo({ duration: 240, curve: Curve.EaseInOut }, () => {
        this.x = -4 * (this.dim / 24);
      });
    }, 120);
    setTimeout(() => {
      animateTo({ duration: 240, curve: Curve.EaseInOut }, () => {
        this.x = 0;
      });
    }, 360);
  }

  build() {
    Stack() {
      Path()
        .commands('M12 19 L5 12 L12 5 M19 12 L5 12')
        .width(px2vp(24)).height(px2vp(24))
        .fill('transparent')
        .stroke(this.color)
        .strokeWidth(this.strokeW * px2vp(24) / this.dim)
        .strokeLineCap(LineCapStyle.Round)
        .strokeLineJoin(LineJoinStyle.Round)
        .scale({ x: this.dim / px2vp(24), y: this.dim / px2vp(24) })
    }
    .hitTestBehavior(HitTestMode.None)
    .width(this.dim).height(this.dim)
    .translate({ x: this.x })
  }
}

@Component
@Component
export struct PencilIcon {
  @Prop color: string = '#1C1A19';
  @Prop dim: number = 20;
  @Prop strokeW: number = 2;
  @Prop @Watch('onPropTrigger') trigger: number = 0;
  @State rot: number = 0;
  @State dy: number = 0;

  onPropTrigger(): void {
    this.onPlay();
  }

  onPlay(): void {
    // 书写动作：铅笔向右倾斜并下压，再左倾抬起，幅度肉眼清晰可见
    const angles = [-16, 14, -10, 0];
    const dys = [2.2, -1.8, 1.5, 0];
    for (let i = 0; i < angles.length; i++) {
      setTimeout(() => {
        animateTo({ duration: 160, curve: Curve.EaseInOut }, () => {
          this.rot = angles[i];
          this.dy = dys[i] * (this.dim / 24);
        });
      }, i * 160);
    }
  }

  build() {
    Stack() {
      Path()
        .commands('M4 20 L15.5 4.5 L19.5 8.5 L8 19 L4 20 M14.5 5.5 L18.5 9.5')
        .width(px2vp(24)).height(px2vp(24))
        .fill('transparent')
        .stroke(this.color)
        .strokeWidth(this.strokeW * px2vp(24) / this.dim)
        .strokeLineCap(LineCapStyle.Round)
        .strokeLineJoin(LineJoinStyle.Round)
        .scale({ x: this.dim / px2vp(24), y: this.dim / px2vp(24) })
    }
    .hitTestBehavior(HitTestMode.None)
    .width(this.dim).height(this.dim)
    .rotate({ angle: this.rot, centerX: (this.dim * 3) / 24, centerY: (this.dim * 21) / 24 })
    .translate({ y: this.dy })
  }
}

@Component
export struct BotIcon {
  @Prop color: string = '#1C1A19';
  @Prop dim: number = 20;
  @Prop strokeW: number = 2;
  @Prop @Watch('onPropTrigger') trigger: number = 0;
  @State headY: number = 0;
  @State eyeSc: number = 1;

  onPropTrigger(): void {
    this.onPlay();
  }

  onPlay(): void {
    // headVariants: y [0, -1.5, 0, -0.75, 0] duration 0.8s；eyeVariants: 眨眼 scaleY [1, 0.1, 0.1, 1]
    const ys = [-3.5, 0, -1.8, 0];
    for (let i = 0; i < ys.length; i++) {
      setTimeout(() => {
        animateTo({ duration: 200, curve: Curve.EaseInOut }, () => {
          this.headY = ys[i] * (this.dim / 24) * 2;
        });
      }, i * 200);
    }
    setTimeout(() => {
      animateTo({ duration: 180 }, () => {
        this.eyeSc = 0.1;
      });
    }, 120);
    setTimeout(() => {
      animateTo({ duration: 220 }, () => {
        this.eyeSc = 1;
      });
    }, 520);
  }

  build() {
    Stack() {
      // 身体圆角矩形（x4..20, y8..20 对应缩放）
      Column()
        .width(this.dim * 16 / 24)
        .height(this.dim * 12 / 24)
        .borderRadius(this.dim * 2.5 / 24)
        .border({ width: this.strokeW, color: this.color })
        .margin({ top: this.dim * 2 / 24 })
      // 触角（头顶竖线 + 顶部左折）
      Path()
        .commands('M12 8 L12 4 L8 4')
        .width(px2vp(24)).height(px2vp(24))
        .fill('transparent')
        .stroke(this.color)
        .strokeWidth(this.strokeW * px2vp(24) / this.dim)
        .strokeLineCap(LineCapStyle.Round)
        .strokeLineJoin(LineJoinStyle.Round)
        .scale({ x: this.dim / px2vp(24), y: this.dim / px2vp(24) })
      // 左右耳朵横线
      Path()
        .commands('M2 14 L4 14 M20 14 L22 14')
        .width(px2vp(24)).height(px2vp(24))
        .fill('transparent')
        .stroke(this.color)
        .strokeWidth(this.strokeW * px2vp(24) / this.dim)
        .strokeLineCap(LineCapStyle.Round)
        .scale({ x: this.dim / px2vp(24), y: this.dim / px2vp(24) })
      // 两只眼睛（眨眼）
      Row({ space: (this.dim * 4) / 24 }) {
        Column().width(this.strokeW).height(this.dim * 2 / 24).backgroundColor(this.color).borderRadius(1)
        Column().width(this.strokeW).height(this.dim * 2 / 24).backgroundColor(this.color).borderRadius(1)
      }
      .margin({ top: this.dim * 4 / 24 })
      .scale({ x: 1, y: this.eyeSc })
    }
    .hitTestBehavior(HitTestMode.None)
    .width(this.dim).height(this.dim)
    .translate({ y: this.headY })
  }
}

@Component
export struct EllipsisIcon {
  @Prop color: string = '#1C1A19';
  @Prop dim: number = 20;
  @Prop strokeW: number = 2;
  @Prop @Watch('onPropTrigger') trigger: number = 0;
  @State y1: number = 0;
  @State y2: number = 0;
  @State y3: number = 0;

  onPropTrigger(): void {
    this.onPlay();
  }

  onPlay(): void {
    const delays = [0, 66, 132];
    for (let i = 0; i < 3; i++) {
      setTimeout(() => {
        animateTo({ duration: 130, curve: Curve.EaseInOut }, () => {
          if (i === 0) this.y1 = -3 * (this.dim / 24);
          if (i === 1) this.y2 = -3 * (this.dim / 24);
          if (i === 2) this.y3 = -3 * (this.dim / 24);
        });
        setTimeout(() => {
          animateTo({ duration: 200, curve: Curve.EaseInOut }, () => {
            if (i === 0) this.y1 = 0;
            if (i === 1) this.y2 = 0;
            if (i === 2) this.y3 = 0;
          });
        }, 130);
      }, delays[i]);
    }
  }

  build() {
    Row({ space: (this.dim * 5) / 24 }) {
      Column().width(this.dim * 3 / 24).height(this.dim * 3 / 24).borderRadius(this.dim * 2 / 24).backgroundColor(this.color).translate({ y: this.y1 })
      Column().width(this.dim * 3 / 24).height(this.dim * 3 / 24).borderRadius(this.dim * 2 / 24).backgroundColor(this.color).translate({ y: this.y2 })
      Column().width(this.dim * 3 / 24).height(this.dim * 3 / 24).borderRadius(this.dim * 2 / 24).backgroundColor(this.color).translate({ y: this.y3 })
    }
    .width(this.dim).height(this.dim)
    .justifyContent(FlexAlign.Center)
  }
}

@Component
export struct SquarePlusIcon {
  @Prop color: string = '#1C1A19';
  @Prop dim: number = 20;
  @Prop strokeW: number = 2;
  @Prop @Watch('onPropTrigger') trigger: number = 0;
  @State sc: number = 1;
  @State plusRot: number = 0;

  onPropTrigger(): void {
    this.onPlay();
  }

  onPlay(): void {
    // 外框弹动放大，内部加号旋转 45° 再转回原位（避免旋转对称看不出动效）
    animateTo({ duration: 220, curve: Curve.EaseInOut }, () => {
      this.sc = 1.25;
      this.plusRot += 45;
    });
    setTimeout(() => {
      animateTo({ duration: 220, curve: Curve.EaseInOut }, () => {
        this.sc = 0.94;
      });
    }, 220);
    setTimeout(() => {
      animateTo({ duration: 260, curve: Curve.EaseInOut }, () => {
        this.sc = 1;
        this.plusRot += 45;
      });
    }, 440);
  }

  build() {
    Stack() {
      Column()
        .width(this.dim * 18 / 24)
        .height(this.dim * 18 / 24)
        .borderRadius(this.dim * 4 / 24)
        .border({ width: this.strokeW, color: this.color })
        .scale({ x: this.sc, y: this.sc })
      Path()
        .commands('M8 12 L16 12 M12 8 L12 16')
        .width(px2vp(24)).height(px2vp(24))
        .fill('transparent')
        .stroke(this.color)
        .strokeWidth(this.strokeW * px2vp(24) / this.dim)
        .strokeLineCap(LineCapStyle.Round)
        .scale({ x: this.dim / px2vp(24), y: this.dim / px2vp(24) })
        .rotate({ angle: this.plusRot, centerX: '50%', centerY: '50%' })
    }
    .hitTestBehavior(HitTestMode.None)
    .width(this.dim).height(this.dim)
  }
}

@Component
export struct ArrowUpIcon {
  @Prop color: string = '#FFFFFF';
  @Prop dim: number = 20;
  @Prop strokeW: number = 2.4;
  @Prop @Watch('onPropTrigger') trigger: number = 0;
  @State y: number = 0;

  onPropTrigger(): void {
    this.onPlay();
  }

  onPlay(): void {
    animateTo({ duration: 160, curve: Curve.EaseOut }, () => {
      this.y = -3 * (this.dim / 24);
    });
    setTimeout(() => {
      animateTo({ duration: 320, curve: Curve.EaseInOut }, () => {
        this.y = 0;
      });
    }, 160);
  }

  build() {
    Stack() {
      Path()
        .commands('M12 19 L12 5 M5 12 L12 5 L19 12')
        .width(px2vp(24)).height(px2vp(24))
        .fill('transparent')
        .stroke(this.color)
        .strokeWidth(this.strokeW * px2vp(24) / this.dim)
        .strokeLineCap(LineCapStyle.Round)
        .strokeLineJoin(LineJoinStyle.Round)
        .scale({ x: this.dim / px2vp(24), y: this.dim / px2vp(24) })
    }
    .hitTestBehavior(HitTestMode.None)
    .width(this.dim).height(this.dim)
    .translate({ y: this.y })

    .hitTestBehavior(HitTestMode.None)
  }
}
