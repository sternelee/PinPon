import { CatPortrait } from './CatPortrait';

/**
 * 程序化 Bot 角色：用 Canvas 绘制有圆润体积感的角色，不依赖外部图片资源。
 * pip  = 棕色小盆栽/水滴怪
 * milo = 蓝色哑铃怪
 * nova = 紫色软泥精灵（总控）
 */

interface BodyColor {
  main: string;
  light: string;
  dark: string;
}

@Component
export struct BotCharacter {
  @Prop @Watch('onVisualChange') botId: string = 'bot_habit';
  @Prop @Watch('onVisualChange') dim: number = 56;
  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private canvasReady: boolean = false;

  private onVisualChange(): void {
    if (this.canvasReady) {
      this.drawBody();
    }
  }

  private bodyColor(): BodyColor {
    if (this.botId === 'bot_fitness') {
      return { main: '#4C7DF0', light: '#8FB5FF', dark: '#2D55C4' };
    }
    if (this.botId === 'bot_weather') {
      return { main: '#9B6BEF', light: '#C9A8FF', dark: '#6D43C4' };
    }
    if (this.botId === 'bot_calendar') {
      return { main: '#F59E0B', light: '#FCD34D', dark: '#B45309' };
    }
    // 默认 Pip 棕色
    return { main: '#C96A2B', light: '#EC9957', dark: '#8C4014' };
  }

  private drawBody(): void {
    const c = this.ctx;
    const s = this.dim;
    const u = s / 100; // 归一化到 100 设计单位
    const col = this.bodyColor();
    c.clearRect(0, 0, s, s);

    // 底部柔和椭圆阴影
    c.save();
    c.fillStyle = 'rgba(0,0,0,0.08)';
    c.beginPath();
    c.ellipse(50 * u, 86 * u, 24 * u, 5 * u, 0, 0, Math.PI * 2);
    c.fill();
    c.restore();

    c.save();
    // 角色主体形状
    if (this.botId === 'bot_fitness') {
      // 哑铃：两端圆角柱 + 中间横杆 + 圆头
      c.fillStyle = col.dark;
      this.roundRect(12 * u, 26 * u, 18 * u, 48 * u, 9 * u);
      this.roundRect(70 * u, 26 * u, 18 * u, 48 * u, 9 * u);
      c.fillStyle = col.main;
      this.roundRect(20 * u, 43 * u, 60 * u, 14 * u, 7 * u);
      c.fillStyle = col.main;
      this.roundRect(18 * u, 22 * u, 20 * u, 56 * u, 10 * u);
      this.roundRect(62 * u, 22 * u, 20 * u, 56 * u, 10 * u);
      // 高光
      c.fillStyle = col.light;
      this.roundRect(23 * u, 27 * u, 7 * u, 36 * u, 4 * u);
      this.roundRect(67 * u, 27 * u, 7 * u, 36 * u, 4 * u);
      // 中间表情
      c.fillStyle = '#1E293B';
      this.circle(45 * u, 48 * u, 2.6 * u);
      this.circle(55 * u, 48 * u, 2.6 * u);
    } else if (this.botId === 'bot_weather') {
      // 紫色软泥 + 小芽
      const grad = c.createLinearGradient(30 * u, 20 * u, 70 * u, 85 * u);
      grad.addColorStop(0, col.light);
      grad.addColorStop(0.5, col.main);
      grad.addColorStop(1, col.dark);
      c.fillStyle = grad;
      c.beginPath();
      c.ellipse(50 * u, 52 * u, 30 * u, 32 * u, 0, 0, Math.PI * 2);
      c.fill();
      // 头顶小叶子
      c.fillStyle = '#A78BFA';
      c.beginPath();
      c.ellipse(53 * u, 18 * u, 8 * u, 4.5 * u, -0.5, 0, Math.PI * 2);
      c.fill();
      this.drawEyesAndMouth(42 * u, 50 * u, 58 * u, 56 * u);
    } else if (this.botId === 'bot_calendar') {
      // 暖橙小方怪
      c.fillStyle = col.main;
      this.roundRect(22 * u, 26 * u, 56 * u, 56 * u, 20 * u);
      c.fillStyle = col.light;
      this.roundRect(26 * u, 29 * u, 46 * u, 12 * u, 6 * u);
      this.drawEyesAndMouth(41 * u, 50 * u, 59 * u, 58 * u);
    } else {
      // Pip：棕色小盆栽/陶罐怪，头顶两片叶子
      // 叶子
      c.fillStyle = '#E8863C';
      c.save();
      c.translate(50 * u, 24 * u);
      c.rotate(-0.45);
      c.beginPath();
      c.ellipse(6 * u, 0, 13 * u, 6.5 * u, 0, 0, Math.PI * 2);
      c.fill();
      c.restore();
      c.fillStyle = '#D9732B';
      c.save();
      c.translate(46 * u, 24 * u);
      c.rotate(-0.1);
      c.beginPath();
      c.ellipse(8 * u, -2 * u, 12 * u, 6 * u, -0.5, 0, Math.PI * 2);
      c.fill();
      c.restore();

      // 陶罐身体（上宽下窄圆角梯形感）
      const grad = c.createLinearGradient(25 * u, 25 * u, 75 * u, 86 * u);
      grad.addColorStop(0, col.light);
      grad.addColorStop(0.35, col.main);
      grad.addColorStop(1, col.dark);
      c.fillStyle = grad;
      c.beginPath();
      c.moveTo(27 * u, 32 * u);
      c.lineTo(73 * u, 32 * u);
      c.bezierCurveTo(77 * u, 52 * u, 73 * u, 82 * u, 50 * u, 84 * u);
      c.bezierCurveTo(27 * u, 82 * u, 23 * u, 52 * u, 27 * u, 32 * u);
      c.closePath();
      c.fill();
      // 盆口沿
      c.fillStyle = col.light;
      this.roundRect(23 * u, 27 * u, 54 * u, 10 * u, 5 * u);
      // 腮红
      c.fillStyle = 'rgba(255,160,120,0.35)';
      this.circle(35 * u, 57 * u, 4.5 * u);
      this.circle(65 * u, 57 * u, 4.5 * u);
      this.drawEyesAndMouth(40 * u, 52 * u, 60 * u, 58 * u);
    }
    c.restore();
  }

  private drawEyesAndMouth(lx: number, ly: number, rx: number, my: number): void {
    const c = this.ctx;
    const u = this.dim / 100;
    c.fillStyle = '#1F130C';
    this.circle(lx, ly, 2.7 * u);
    this.circle(rx, ly, 2.7 * u);
    c.strokeStyle = '#1F130C';
    c.lineWidth = 2 * u;
    c.lineCap = 'round';
    c.beginPath();
    c.arc((lx + rx) / 2, my - 1.5 * u, 4 * u, 0.2, Math.PI - 0.2);
    c.stroke();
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
    if (this.botId === 'bot_cat') {
      CatPortrait({ dim: this.dim, furColor: '#F59E0B', hungry: true, showBowl: false })
    } else {
    Canvas(this.ctx)
      .width(this.dim)
      .height(this.dim)
      .onReady(() => {
        this.canvasReady = true;
        this.drawBody();
      })
    }
  }
}
