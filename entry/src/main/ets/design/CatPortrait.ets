/**
 * 猫咪插画渲染器（Canvas 参数化部件绘制，非 LLM 直接输出 SVG 代码）。
 * 设计思路：AI 只决定「毛色、花纹、表情、是否到饭点」等语义参数，
 * 端侧负责几何构图——既好看可控，又能直接跑在 @form 卡片里（Canvas 支持 @form）。
 */

@Component
export struct CatPortrait {
  @Prop @Watch('redraw') dim: number = 64;
  @Prop @Watch('redraw') furColor: string = '#F59E0B'; // 橘猫主色
  @Prop @Watch('redraw') hungry: boolean = true;      // 是否到饭点/期待喂食（睁圆眼+嘴馋）
  @Prop @Watch('redraw') showBowl: boolean = true;

  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private ready: boolean = false;

  private redraw(): void {
    if (this.ready) {
      this.draw();
    }
  }

  private draw(): void {
    const c = this.ctx;
    const s = this.dim;
    const u = s / 100;
    c.clearRect(0, 0, s, s);

    // 柔和底影
    c.fillStyle = 'rgba(0,0,0,0.10)';
    c.beginPath();
    c.ellipse(48 * u, 89 * u, 30 * u, 5 * u, 0, 0, Math.PI * 2);
    c.fill();

    // 耳朵（三角形圆角感）
    c.fillStyle = this.furColor;
    this.ear(24 * u, 34 * u, 22 * u, 14 * u, 38 * u, 22 * u);
    this.ear(76 * u, 34 * u, 78 * u, 14 * u, 62 * u, 22 * u);
    // 内耳粉
    c.fillStyle = '#F9A8D4';
    this.ear(28 * u, 30 * u, 25 * u, 17 * u, 35 * u, 25 * u);
    this.ear(72 * u, 30 * u, 75 * u, 17 * u, 65 * u, 25 * u);

    // 圆脑袋
    c.fillStyle = this.furColor;
    c.beginPath();
    c.ellipse(50 * u, 50 * u, 30 * u, 27 * u, 0, 0, Math.PI * 2);
    c.fill();

    // 头顶虎斑纹三道
    c.fillStyle = 'rgba(124,45,18,0.45)';
    this.roundRect(45 * u, 24 * u, 4 * u, 11 * u, 2 * u);
    this.roundRect(37 * u, 26 * u, 4 * u, 9 * u, 2 * u);
    this.roundRect(53 * u, 26 * u, 4 * u, 9 * u, 2 * u);

    // 眼睛
    if (this.hungry) {
      // 期待饭点的圆圆大眼睛
      c.fillStyle = '#1F130C';
      this.circle(38 * u, 48 * u, 4.8 * u);
      this.circle(62 * u, 48 * u, 4.8 * u);
      c.fillStyle = '#FFFFFF';
      this.circle(39.5 * u, 46.2 * u, 1.7 * u);
      this.circle(63.5 * u, 46.2 * u, 1.7 * u);
    } else {
      // 吃饱满足的眯眯眼 ^ ^
      c.strokeStyle = '#1F130C';
      c.lineWidth = 2.4 * u;
      c.lineCap = 'round';
      c.beginPath();
      c.arc(38 * u, 50 * u, 5 * u, Math.PI * 1.15, Math.PI * 1.85);
      c.stroke();
      c.beginPath();
      c.arc(62 * u, 50 * u, 5 * u, Math.PI * 1.15, Math.PI * 1.85);
      c.stroke();
    }

    // 腮红
    c.fillStyle = 'rgba(251,113,133,0.42)';
    this.circle(31 * u, 56 * u, 4.5 * u);
    this.circle(69 * u, 56 * u, 4.5 * u);

    // 小粉鼻 + 嘴巴
    c.fillStyle = '#FB7185';
    c.beginPath();
    c.moveTo(47 * u, 54 * u);
    c.lineTo(53 * u, 54 * u);
    c.lineTo(50 * u, 57.5 * u);
    c.closePath();
    c.fill();

    c.strokeStyle = '#1F130C';
    c.lineWidth = 1.8 * u;
    c.beginPath();
    if (this.hungry) {
      // 馋嘴小 o
      c.arc(50 * u, 61 * u, 2.8 * u, 0, Math.PI * 2);
    } else {
      c.moveTo(45 * u, 60 * u);
      c.quadraticCurveTo(48 * u, 63 * u, 50 * u, 60 * u);
      c.quadraticCurveTo(52 * u, 63 * u, 55 * u, 60 * u);
    }
    c.stroke();

    // 胡须
    c.strokeStyle = 'rgba(31,19,12,0.45)';
    c.lineWidth = 1.3 * u;
    c.beginPath();
    c.moveTo(14 * u, 52 * u); c.lineTo(26 * u, 54 * u);
    c.moveTo(14 * u, 59 * u); c.lineTo(26 * u, 59 * u);
    c.moveTo(86 * u, 52 * u); c.lineTo(74 * u, 54 * u);
    c.moveTo(86 * u, 59 * u); c.lineTo(74 * u, 59 * u);
    c.stroke();

    // 旁边小鱼干 / 粮碗装饰
    if (this.showBowl) {
      c.fillStyle = '#EF4444';
      c.beginPath();
      c.moveTo(72 * u, 76 * u);
      c.lineTo(96 * u, 76 * u);
      c.lineTo(91 * u, 89 * u);
      c.lineTo(77 * u, 89 * u);
      c.closePath();
      c.fill();
      c.fillStyle = '#FFFFFF';
      c.fillRect(73 * u, 76 * u, 22 * u, 3 * u);
      // 粮粒
      c.fillStyle = '#78350F';
      this.circle(80 * u, 73 * u, 2.6 * u);
      this.circle(86 * u, 72 * u, 2.8 * u);
      this.circle(90 * u, 74 * u, 2.4 * u);
    }
  }

  private ear(x1: number, y1: number, x2: number, y2: number, x3: number, y3: number): void {
    const c = this.ctx;
    c.beginPath();
    c.moveTo(x1, y1);
    c.lineTo(x2, y2);
    c.lineTo(x3, y3);
    c.closePath();
    c.fill();
  }

  private circle(x: number, y: number, r: number): void {
    const c = this.ctx;
    c.beginPath();
    c.arc(x, y, r, 0, Math.PI * 2);
    c.fill();
  }

  private roundRect(x: number, y: number, w: number, h: number, r: number): void {
    const c = this.ctx;
    c.beginPath();
    c.roundRect(x, y, w, h, r);
    c.fill();
  }

  build() {
    Canvas(this.ctx)
      .width(this.dim)
      .height(this.dim)
      .onReady(() => {
        this.ready = true;
        this.draw();
      })
  }
}
