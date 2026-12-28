/**
 * PinCat 粒子动画：Canvas 绘制，比组件动画性能更好（不占布局线程）。
 * 支持：雨、雪、星星闪烁、气泡上升。
 * 用法：ParticleCanvas({ type: 'rain' | 'snow' | 'stars' | 'bubbles', density: 0.5 })
 * 叠加在卡片背景上（.position({x:0,y:0}) + .hitTestBehavior(HitTestMode.None)）。
 */

export type ParticleType = 'rain' | 'snow' | 'stars' | 'bubbles' | 'none';

interface Particle {
  x: number;
  y: number;
  vx: number;
  vy: number;
  size: number;
  alpha: number;
  phase: number;  // 星星闪烁相位
}

@Component
export struct ParticleCanvas {
  @Prop type: ParticleType = 'none';
  @Prop density: number = 0.5;      // 0–1，粒子密度
  @Prop color: string = '#FFFFFF';  // 粒子主色
  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private particles: Particle[] = [];
  private timer: number = -1;
  private canvasW: number = 0;
  private canvasH: number = 0;

  aboutToAppear(): void {
    if (this.type === 'none') { return; }
    this.initParticles();
    this.startLoop();
  }

  aboutToDisappear(): void {
    this.stopLoop();
  }

  private initParticles(): void {
    this.particles = [];
    const count = Math.floor(this.density * 40) + 10;
    for (let i = 0; i < count; i++) {
      this.particles.push(this.makeParticle(true));
    }
  }

  private makeParticle(randomY: boolean): Particle {
    const w = this.canvasW > 0 ? this.canvasW : 300;
    const h = this.canvasH > 0 ? this.canvasH : 300;
    const p: Particle = {
      x: Math.random() * w,
      y: randomY ? Math.random() * h : -10,
      vx: 0,
      vy: 0,
      size: 2,
      alpha: 0.6,
      phase: Math.random() * Math.PI * 2
    };
    switch (this.type) {
      case 'rain':
        p.vy = 4 + Math.random() * 3;
        p.vx = -0.5;
        p.size = 1.5 + Math.random() * 1;
        p.alpha = 0.3 + Math.random() * 0.3;
        break;
      case 'snow':
        p.vy = 0.6 + Math.random() * 0.8;
        p.vx = (Math.random() - 0.5) * 0.6;
        p.size = 2 + Math.random() * 3;
        p.alpha = 0.5 + Math.random() * 0.5;
        break;
      case 'stars':
        p.vy = 0;
        p.vx = 0;
        p.size = 1.5 + Math.random() * 2;
        p.alpha = 0.3 + Math.random() * 0.7;
        break;
      case 'bubbles':
        p.vy = -(0.8 + Math.random() * 1.2);
        p.vx = (Math.random() - 0.5) * 0.4;
        p.size = 3 + Math.random() * 5;
        p.alpha = 0.2 + Math.random() * 0.3;
        p.y = randomY ? Math.random() * h : h + 10;
        break;
      default:
        break;
    }
    return p;
  }

  private startLoop(): void {
    this.timer = setInterval(() => {
      this.tick();
    }, 33); // ~30fps，省电
  }

  private stopLoop(): void {
    if (this.timer >= 0) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }

  private tick(): void {
    if (this.canvasW <= 0 || this.canvasH <= 0) { return; }
    const ctx = this.ctx;
    ctx.clearRect(0, 0, this.canvasW, this.canvasH);

    for (let i = 0; i < this.particles.length; i++) {
      const p = this.particles[i];
      p.x += p.vx;
      p.y += p.vy;
      p.phase += 0.05;

      // 出界回收
      if (this.type === 'bubbles') {
        if (p.y < -20) {
          this.particles[i] = this.makeParticle(false);
          continue;
        }
      } else {
        if (p.y > this.canvasH + 20) {
          this.particles[i] = this.makeParticle(false);
          continue;
        }
      }
      if (p.x < -20) { p.x = this.canvasW + 10; }
      if (p.x > this.canvasW + 20) { p.x = -10; }

      // 绘制
      let alpha = p.alpha;
      if (this.type === 'stars') {
        alpha = p.alpha * (0.5 + 0.5 * Math.sin(p.phase));
      }
      ctx.globalAlpha = alpha;
      ctx.fillStyle = this.color;

      if (this.type === 'rain') {
        // 雨：细线
        ctx.strokeStyle = this.color;
        ctx.lineWidth = p.size * 0.6;
        ctx.beginPath();
        ctx.moveTo(p.x, p.y);
        ctx.lineTo(p.x + p.vx * 3, p.y + p.vy * 3);
        ctx.stroke();
      } else {
        // 雪/星/气泡：圆点
        ctx.beginPath();
        ctx.arc(p.x, p.y, p.size, 0, Math.PI * 2);
        ctx.fill();
      }
    }
    ctx.globalAlpha = 1;
  }

  build() {
    Canvas(this.ctx)
      .width('100%')
      .height('100%')
      .onReady(() => {
        // Canvas 就绪后取实际尺寸
        this.canvasW = this.ctx.width;
        this.canvasH = this.ctx.height;
        this.initParticles();
      })
      .hitTestBehavior(HitTestMode.None)
  }
}
