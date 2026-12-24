import { personaThemeOf, PersonaTheme } from './PersonaTheme';

function hexToRgba(hex: string, alpha: number): string {
  const clean = hex.replace('#', '');
  const r = parseInt(clean.substring(0, 2), 16);
  const g = parseInt(clean.substring(2, 4), 16);
  const b = parseInt(clean.substring(4, 6), 16);
  return `rgba(${r},${g},${b},${alpha})`;
}

/**
 * PinMascot —— 参考 pi-bunny 的高质感光晕球吉祥物。
 * 用 Canvas 绘制多层径向渐变（暗部 rim、底部投影、球面高光、左上湿润反光）
 * 以及对应 mood 的配饰（星光 / 小绿芽 / 坚毅眉 / 腮红 / 圆框眼镜 / 猫耳腮红）。
 */
@Component
export struct PinMascot {
  @Prop @Watch('onChangeVisual') botId: string = 'all';
  @Prop @Watch('onChangeVisual') dim: number = 176;
  @Prop bobbing: boolean = false;
  @Prop @Watch('onHopTrigger') hopTrigger: number = 0;

  @State private bobY: number = 0;
  @State private scaleX: number = 1;
  @State private scaleY: number = 1;
  @State private hopOffset: number = 0;
  @State private squeeze: number = 1;

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private canvasReady: boolean = false;
  private firstAppear: boolean = true;
  private timers: number[] = [];

  aboutToAppear(): void {
    this.bobY = 0;
    if (this.bobbing) {
      animateTo({ duration: 2400, curve: Curve.EaseInOut, iterations: -1, playMode: PlayMode.Alternate }, () => {
        this.bobY = -7;
      });
    }
  }

  onChangeVisual(): void {
    if (this.canvasReady) {
      this.drawBlob();
    }
    if (!this.firstAppear) {
      this.jellyBounce();
    }
  }

  aboutToDisappear(): void {
    this.canvasReady = false;
    for (let i = 0; i < this.timers.length; i++) {
      clearTimeout(this.timers[i]);
    }
    this.timers = [];
  }

  onHopTrigger(): void {
    if (this.hopTrigger <= 0) {
      return;
    }
    this.jellyBounce();
    animateTo({ duration: 170, curve: Curve.EaseOut }, () => {
      this.hopOffset = -18 * (this.dim / 176);
    });
    this.timers.push(setTimeout(() => {
      animateTo({ duration: 300, curve: Curve.EaseInOut }, () => {
        this.hopOffset = 0;
      });
    }, 175));
  }

  private jellyBounce(): void {
    animateTo({ duration: 180, curve: Curve.EaseOut }, () => {
      this.scaleX = 1.12;
      this.scaleY = 0.9;
    });
    this.timers.push(setTimeout(() => {
      animateTo({ duration: 200, curve: Curve.EaseInOut }, () => {
        this.scaleX = 0.96;
        this.scaleY = 1.04;
      });
    }, 180));
    this.timers.push(setTimeout(() => {
      animateTo({ duration: 200, curve: Curve.EaseInOut }, () => {
        this.scaleX = 1;
        this.scaleY = 1;
      });
    }, 380));
  }

  private fillCircle(x: number, y: number, r: number): void {
    this.ctx.beginPath();
    this.ctx.arc(x, y, r, 0, Math.PI * 2);
    this.ctx.fill();
  }

  private fillEllipse(x: number, y: number, rx: number, ry: number, rotDeg: number = 0): void {
    const c = this.ctx;
    c.save();
    c.translate(x, y);
    c.rotate(rotDeg * Math.PI / 180);
    c.beginPath();
    c.ellipse(0, 0, rx, ry, 0, 0, Math.PI * 2);
    c.fill();
    c.restore();
  }

  private roundRect(x: number, y: number, w: number, h: number, r: number): void {
    const c = this.ctx;
    const rr = Math.min(r, w / 2, h / 2);
    c.beginPath();
    c.moveTo(x + rr, y);
    c.lineTo(x + w - rr, y);
    c.arcTo(x + w, y, x + w, y + rr, rr);
    c.lineTo(x + w, y + h - rr);
    c.arcTo(x + w, y + h, x + w - rr, y + h, rr);
    c.lineTo(x + rr, y + h);
    c.arcTo(x, y + h, x, y + h - rr, rr);
    c.lineTo(x, y + rr);
    c.arcTo(x, y, x + rr, y, rr);
    c.closePath();
    c.fill();
  }

  private drawSparkle(cx: number, cy: number, r: number, color: string): void {
    const c = this.ctx;
    c.save();
    c.fillStyle = color;
    c.beginPath();
    c.moveTo(cx, cy - r);
    c.quadraticCurveTo(cx, cy, cx + r, cy);
    c.quadraticCurveTo(cx, cy, cx, cy + r);
    c.quadraticCurveTo(cx, cy, cx - r, cy);
    c.quadraticCurveTo(cx, cy, cx, cy - r);
    c.closePath();
    c.fill();
    c.restore();
  }

  private drawBlob(): void {
    const p: PersonaTheme = personaThemeOf(this.botId);
    const c = this.ctx;
    const u = this.dim / 100;
    c.clearRect(0, 0, this.dim, this.dim);

    // 猫耳朵画在球体底层上方、球体后方（用同一主题色）
    if (p.mood === 'cat') {
      // 左耳
      c.save();
      c.fillStyle = p.deep;
      c.beginPath();
      c.moveTo(20 * u, 26 * u);
      c.quadraticCurveTo(18 * u, 4 * u, 29 * u, 9 * u);
      c.lineTo(40 * u, 17 * u);
      c.closePath();
      c.fill();
      // 右耳
      c.beginPath();
      c.moveTo(80 * u, 26 * u);
      c.quadraticCurveTo(82 * u, 4 * u, 71 * u, 9 * u);
      c.lineTo(60 * u, 17 * u);
      c.closePath();
      c.fill();
      // 耳朵内粉芯
      c.fillStyle = hexToRgba('#FF8FA3', 0.8);
      c.beginPath();
      c.moveTo(23.5 * u, 23 * u);
      c.quadraticCurveTo(22 * u, 10 * u, 29 * u, 13.5 * u);
      c.lineTo(35.5 * u, 18.5 * u);
      c.closePath();
      c.fill();
      c.beginPath();
      c.moveTo(76.5 * u, 23 * u);
      c.quadraticCurveTo(78 * u, 10 * u, 71 * u, 13.5 * u);
      c.lineTo(64.5 * u, 18.5 * u);
      c.closePath();
      c.fill();
      c.restore();
    }

    // 地面漂浮软阴影
    const groundGrad = c.createRadialGradient(50 * u, 93 * u, 2 * u, 50 * u, 93 * u, 30 * u);
    groundGrad.addColorStop(0, hexToRgba(p.deep, 0.24));
    groundGrad.addColorStop(1, hexToRgba(p.deep, 0));
    c.save();
    c.fillStyle = groundGrad;
    c.beginPath();
    c.ellipse(50 * u, 93 * u, 30 * u, 6.5 * u, 0, 0, Math.PI * 2);
    c.fill();
    c.restore();

    // 主体球体（裁剪区域内做多层径向渐变）
    c.save();
    c.beginPath();
    c.ellipse(50 * u, 48 * u, 36 * u, 35 * u, 0, 0, Math.PI * 2);
    c.clip();

    const baseGrad = c.createRadialGradient(44 * u, 36 * u, 6 * u, 50 * u, 50 * u, 40 * u);
    baseGrad.addColorStop(0, p.color);
    baseGrad.addColorStop(0.72, p.color);
    baseGrad.addColorStop(1, p.deep);
    c.fillStyle = baseGrad;
    c.fillRect(0, 0, 100 * u, 100 * u);

    // 底部暗部渐变
    const bottomGrad = c.createRadialGradient(60 * u, 78 * u, 2 * u, 60 * u, 78 * u, 30 * u);
    bottomGrad.addColorStop(0, hexToRgba(p.deep, 0.62));
    bottomGrad.addColorStop(0.7, hexToRgba(p.deep, 0));
    c.fillStyle = bottomGrad;
    c.fillRect(0, 0, 100 * u, 100 * u);

    // 外圈深色 rim 描边晕染
    const rimGrad = c.createRadialGradient(50 * u, 45 * u, 18 * u, 50 * u, 45 * u, 38 * u);
    rimGrad.addColorStop(0, hexToRgba(p.deep, 0));
    rimGrad.addColorStop(0.62, hexToRgba(p.deep, 0));
    rimGrad.addColorStop(1, hexToRgba(p.deep, 0.46));
    c.fillStyle = rimGrad;
    c.fillRect(0, 0, 100 * u, 100 * u);

    // 上半球柔光 sheen
    const sheenGrad = c.createRadialGradient(38 * u, 22 * u, 2 * u, 38 * u, 22 * u, 28 * u);
    sheenGrad.addColorStop(0, 'rgba(255,255,255,0.34)');
    sheenGrad.addColorStop(1, 'rgba(255,255,255,0)');
    c.fillStyle = sheenGrad;
    c.fillRect(0, 0, 100 * u, 100 * u);

    // 左上湿润高光椭圆
    c.save();
    c.translate(32 * u, 23 * u);
    c.rotate(-24 * Math.PI / 180);
    c.scale(1.35, 0.72);
    const glintGrad = c.createRadialGradient(0, 0, 0, 0, 0, 14 * u);
    glintGrad.addColorStop(0, 'rgba(255,255,255,0.85)');
    glintGrad.addColorStop(0.3, 'rgba(255,255,255,0.55)');
    glintGrad.addColorStop(0.65, 'rgba(255,255,255,0.18)');
    glintGrad.addColorStop(1, 'rgba(255,255,255,0)');
    c.fillStyle = glintGrad;
    c.beginPath();
    c.arc(0, 0, 14 * u, 0, Math.PI * 2);
    c.fill();
    c.restore();
    c.restore(); // 结束球体裁剪

    // 腮红（calm 与 cat 专属）
    if (p.mood === 'calm' || p.mood === 'cat') {
      this.ctx.fillStyle = '#FF7F8F';
      c.save();
      c.globalAlpha = 0.14;
      this.fillEllipse(31 * u, 54 * u, 8.5 * u, 5 * u, 0);
      this.fillEllipse(69 * u, 54 * u, 8.5 * u, 5 * u, 0);
      c.globalAlpha = 0.2;
      this.fillEllipse(31 * u, 54 * u, 6.5 * u, 3.8 * u, 0);
      this.fillEllipse(69 * u, 54 * u, 6.5 * u, 3.8 * u, 0);
      c.globalAlpha = 0.26;
      this.fillEllipse(31 * u, 54 * u, 4.5 * u, 2.6 * u, 0);
      this.fillEllipse(69 * u, 54 * u, 4.5 * u, 2.6 * u, 0);
      c.restore();
    }

    // 眼睛
    c.save();
    c.fillStyle = '#16202F';
    this.roundRect(40.2 * u, 43 * u, 5.4 * u, 9.8 * u, 2.7 * u);
    this.roundRect(54.4 * u, 43 * u, 5.4 * u, 9.8 * u, 2.7 * u);
    // 眼睛内高光点
    c.fillStyle = 'rgba(255,255,255,0.92)';
    this.fillCircle(43.5 * u, 45.8 * u, 1.25 * u);
    this.fillCircle(57.7 * u, 45.8 * u, 1.25 * u);
    c.restore();

    // 嘴巴与配饰
    if (p.mood === 'firm') {
      c.save();
      c.fillStyle = hexToRgba('#3A1B1B', 0.78);
      c.translate(42 * u, 37 * u);
      c.rotate(16 * Math.PI / 180);
      this.roundRect(-5.5 * u, -1.4 * u, 11 * u, 2.8 * u, 1.4 * u);
      c.restore();
      c.save();
      c.fillStyle = hexToRgba('#3A1B1B', 0.78);
      c.translate(58 * u, 37 * u);
      c.rotate(-16 * Math.PI / 180);
      this.roundRect(-5.5 * u, -1.4 * u, 11 * u, 2.8 * u, 1.4 * u);
      c.restore();

      c.fillStyle = hexToRgba('#20293A', 0.82);
      this.roundRect(46 * u, 59.5 * u, 8 * u, 3.6 * u, 1.8 * u);

      // 周围小闪星
      this.drawSparkle(85 * u, 20 * u, 3.6 * u, 'rgba(255,255,255,0.95)');
      this.drawSparkle(17 * u, 34 * u, 2.4 * u, 'rgba(255,255,255,0.8)');
    } else if (p.mood === 'plan') {
      // 圆框眼镜
      c.save();
      c.strokeStyle = '#131B28';
      c.lineWidth = 2.4 * u;
      c.beginPath();
      c.arc(42.2 * u, 48 * u, 8.2 * u, 0, Math.PI * 2);
      c.stroke();
      c.beginPath();
      c.arc(57.8 * u, 48 * u, 8.2 * u, 0, Math.PI * 2);
      c.stroke();
      c.beginPath();
      c.moveTo(50.4 * u, 47.5 * u);
      c.lineTo(49.6 * u, 47.5 * u);
      c.moveTo(49.2 * u, 47.5 * u);
      c.lineTo(50.8 * u, 47.5 * u);
      c.stroke();
      c.lineWidth = 2 * u;
      c.beginPath();
      c.moveTo(34 * u, 47 * u);
      c.lineTo(30 * u, 46 * u);
      c.moveTo(66 * u, 47 * u);
      c.lineTo(70 * u, 46 * u);
      c.stroke();
      c.restore();

      c.fillStyle = hexToRgba('#20293A', 0.8);
      this.roundRect(46.4 * u, 61 * u, 7.2 * u, 4 * u, 2 * u);

      this.drawSparkle(85 * u, 26 * u, 2.8 * u, 'rgba(255,255,255,0.85)');
    } else if (p.mood === 'sprout') {
      // Pip 头顶小绿芽
      c.save();
      c.strokeStyle = '#2E9E5B';
      c.lineWidth = 2.6 * u;
      c.lineCap = 'round';
      c.beginPath();
      c.moveTo(50 * u, 15 * u);
      c.quadraticCurveTo(50 * u, 8 * u, 50 * u, 5 * u);
      c.stroke();
      c.fillStyle = '#3BB273';
      this.fillEllipse(44.5 * u, 7.5 * u, 6 * u, 3.2 * u, -28);
      c.fillStyle = '#56C88A';
      this.fillEllipse(55.5 * u, 6.5 * u, 6 * u, 3.2 * u, 28);
      c.restore();

      // 微笑嘴
      c.save();
      c.strokeStyle = hexToRgba('#20293A', 0.85);
      c.lineWidth = 2.4 * u;
      c.lineCap = 'round';
      c.beginPath();
      c.arc(50 * u, 57.5 * u, 4.6 * u, 0.2 * Math.PI, 0.8 * Math.PI);
      c.stroke();
      c.restore();
    } else if (p.mood === 'cat') {
      // 猫咪小鼻 + ω 嘴
      c.fillStyle = hexToRgba('#9C4A1A', 0.85);
      c.beginPath();
      c.moveTo(47.8 * u, 58 * u);
      c.lineTo(52.2 * u, 58 * u);
      c.lineTo(50 * u, 60.2 * u);
      c.closePath();
      c.fill();

      c.save();
      c.strokeStyle = hexToRgba('#20293A', 0.85);
      c.lineWidth = 2 * u;
      c.lineCap = 'round';
      c.beginPath();
      c.arc(47.5 * u, 61 * u, 2.6 * u, 0, Math.PI);
      c.stroke();
      c.beginPath();
      c.arc(52.5 * u, 61 * u, 2.6 * u, 0, Math.PI);
      c.stroke();
      c.restore();
    } else {
      // happy / calm 微笑
      c.save();
      c.fillStyle = hexToRgba('#20293A', 0.82);
      if (p.mood === 'happy') {
        c.beginPath();
        c.arc(50 * u, 58 * u, 4.8 * u, 0, Math.PI);
        c.closePath();
        c.fill();
      } else {
        c.strokeStyle = hexToRgba('#20293A', 0.8);
        c.lineWidth = 2.2 * u;
        c.lineCap = 'round';
        c.beginPath();
        c.arc(50 * u, 58 * u, 4.4 * u, 0.15 * Math.PI, 0.85 * Math.PI);
        c.stroke();
      }
      c.restore();

      if (p.mood === 'happy') {
        this.drawSparkle(84 * u, 22 * u, 3.4 * u, 'rgba(255,255,255,0.92)');
        this.drawSparkle(16 * u, 36 * u, 2.2 * u, 'rgba(255,255,255,0.78)');
      }
    }
  }

  build() {
    Column() {
      Canvas(this.ctx)
        .width(this.dim)
        .height(this.dim)
        .onReady(() => {
          this.canvasReady = true;
          this.firstAppear = false;
          this.drawBlob();
        })
    }
    .width(this.dim)
    .height(this.dim)
    .translate({ y: this.bobY + this.hopOffset })
    .scale({ x: this.scaleX * this.squeeze, y: this.scaleY * this.squeeze })
  }
}

/**
 * 右侧深色 Dock 中的迷你圆球头像（尺寸小巧、带高光和双眼）
 */
@Component
export struct MiniBotFace {
  @Prop @Watch('onRedraw') botId: string = 'all';
  @Prop dim: number = 30;

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private canvasReady: boolean = false;

  @Prop @Watch('onRedraw') trigger: number = 0;

  onRedraw(): void {
    if (this.canvasReady) {
      this.draw();
    }
  }

  private draw(): void {
    const p = personaThemeOf(this.botId);
    const c = this.ctx;
    const s = this.dim;
    c.clearRect(0, 0, s, s);

    // 球体径向渐变
    const g = c.createRadialGradient(s * 0.36, s * 0.26, s * 0.05, s * 0.5, s * 0.55, s * 0.6);
    g.addColorStop(0, p.color);
    g.addColorStop(1, p.deep);
    c.fillStyle = g;
    c.beginPath();
    c.arc(s * 0.5, s * 0.5, s * 0.48, 0, Math.PI * 2);
    c.fill();

    // 左上高光
    const hg = c.createRadialGradient(s * 0.32, s * 0.24, 0.5, s * 0.32, s * 0.24, s * 0.24);
    hg.addColorStop(0, 'rgba(255,255,255,0.85)');
    hg.addColorStop(1, 'rgba(255,255,255,0)');
    c.fillStyle = hg;
    c.beginPath();
    c.arc(s * 0.32, s * 0.24, s * 0.24, 0, Math.PI * 2);
    c.fill();

    // 双眼
    c.fillStyle = '#16202F';
    c.beginPath();
    c.arc(s * 0.38, s * 0.52, s * 0.062, 0, Math.PI * 2);
    c.arc(s * 0.62, s * 0.52, s * 0.062, 0, Math.PI * 2);
    c.fill();
  }

  build() {
    Canvas(this.ctx)
      .width(this.dim)
      .height(this.dim)
      .onReady(() => {
        this.canvasReady = true;
        this.draw();
      })
  }
}
