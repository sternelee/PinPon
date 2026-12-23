import { PinTokens } from './PinTokens';

interface DotTarget {
  x: number;
  y: number;
}

/**
 * Thinking 点阵粒子动效（对应参考视频的 8 / 圆环点阵汇聚）：
 * 纯 Canvas 渲染，固定 48×48 网格点阵，粒子从随机散射位置平滑插值到目标轮廓。
 * 模式循环：圆环 -> 水滴 -> 柱状图。
 */
@Component
export struct ThinkingParticles {
  @Prop dim: number = 200;
  @Prop label: string = 'Thinking it through';
  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private timerId: number = -1;
  private progress: number = 0;
  private phase: number = 0;
  private ticks: number = 0;
  private targets: DotTarget[] = [];
  private starts: DotTarget[] = [];
  private cols: number = 40;
  private rows: number = 40;

  aboutToAppear(): void {
    this.buildTargets();
  }

  aboutToDisappear(): void {
    if (this.timerId !== -1) {
      clearInterval(this.timerId);
      this.timerId = -1;
    }
  }

  private buildTargets(): void {
    this.targets = [];
    this.starts = [];
    // 先生成当前模式的点阵轮廓
    const seedPoints: DotTarget[] = [];
    if (this.phase % 3 === 0) {
      // 圆环（带双环细节）
      for (let i = 0; i < 260; i++) {
        const angle = (i / 260) * Math.PI * 2;
        const r = i % 2 === 0 ? 14.5 : 12.5;
        const a = angle + (i % 2 === 0 ? 0 : 0.012);
        seedPoints.push({ x: 20 + Math.cos(a) * r, y: 20 + Math.sin(a) * r } as DotTarget);
      }
    } else if (this.phase % 3 === 1) {
      // 水滴轮廓
      for (let i = 0; i < 260; i++) {
        const t = (i / 260) * Math.PI * 2;
        // 水滴参数方程
        const x = 16 * Math.sin(t) * Math.pow(Math.sin(t / 2), 1.2);
        const y = -15 * Math.cos(t) + 5 * Math.cos(t / 2);
        seedPoints.push({ x: 20 + x * 0.95, y: 20 + y * 0.95 } as DotTarget);
      }
    } else {
      // 5 根柱状图
      const heights = [10, 18, 14, 25, 20];
      for (let bar = 0; bar < 5; bar++) {
        const h = heights[bar];
        const bx = 7 + bar * 5.5;
        for (let y = 34 - h; y <= 34; y += 1.1) {
          for (let dx = 0; dx < 3; dx += 1.2) {
            seedPoints.push({ x: bx + dx, y: y } as DotTarget);
          }
        }
      }
    }

    for (let i = 0; i < seedPoints.length; i++) {
      const sx = (Math.random() * 0.8 + 0.1) * this.cols;
      const sy = (Math.random() * 0.8 + 0.1) * this.rows;
      this.starts.push({ x: sx, y: sy } as DotTarget);
      this.targets.push(seedPoints[i]);
    }
  }

  private step(): void {
    this.ticks += 1;
    // 每 1.8 秒切换一个轮廓
    if (this.ticks % 36 === 0) {
      this.phase = (this.phase + 1) % 3;
      this.progress = 0;
      this.buildTargets();
      return;
    }
    this.progress = Math.min(1, this.progress + 0.045);
  }

  private render(): void {
    const c = this.ctx;
    const s = this.dim;
    const pad = s * 0.12;
    const gridW = s - pad * 2;
    const cell = gridW / this.cols;

    // 背景柔和点阵底纹（参考图中未激活的淡点）
    c.clearRect(0, 0, s, s);
    c.fillStyle = '#EDEDF0';
    for (let r = 4; r < this.rows - 3; r += 1) {
      for (let col = 4; col < this.cols - 3; col += 1) {
        const px = pad + col * cell;
        const py = pad + r * cell;
        c.beginPath();
        c.arc(px, py, 0.75, 0, Math.PI * 2);
        c.fill();
      }
    }

    // 缓动：easeOutCubic
    const e = 1 - Math.pow(1 - this.progress, 3);
    for (let i = 0; i < this.targets.length; i++) {
      const st = this.starts[i];
      const tg = this.targets[i];
      const x = pad + (st.x + (tg.x - st.x) * e) * cell;
      const y = pad + (st.y + (tg.y - st.y) * e) * cell;
      // 混一点暖紫色点，呼应参考视频粒子中的彩色点缀
      c.fillStyle = i % 17 === 0 ? '#B86BD6' : (i % 29 === 0 ? '#E5A84B' : '#2B2930');
      c.beginPath();
      c.arc(x, y, i % 11 === 0 ? 1.6 : 1.2, 0, Math.PI * 2);
      c.fill();
    }
  }

  build() {
    Column({ space: 18 }) {
      Canvas(this.ctx)
        .width(this.dim)
        .height(this.dim)
        .onReady(() => {
          // onReady 可能在尺寸变化/复用时重复触发，先清掉旧定时器避免泄漏
          if (this.timerId !== -1) {
            clearInterval(this.timerId);
          }
          this.progress = 0;
          this.buildTargets();
          this.render();
          this.timerId = setInterval(() => {
            this.step();
            this.render();
          }, 50);
        })
      Text(this.label)
        .fontSize(14)
        .fontColor(PinTokens.textSecondary)
    }
    .alignItems(HorizontalAlign.Center)
    .justifyContent(FlexAlign.Center)
  }
}
