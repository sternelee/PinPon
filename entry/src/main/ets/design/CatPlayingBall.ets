/**
 * PinCat 小猫玩毛球：SVG/Path 骨骼动画。
 * 猫拆成可动部件（头/身/尾/爪），毛球独立滚动，animateTo 驱动关键帧。
 * 分镜：待机 → 伸爪 → 扑球 → 追球 → 抱住 → 循环。
 */

// 动画阶段
enum CatPhase {
  idle,      // 待机：尾巴轻摆
  reach,     // 伸爪：右爪抬起
  pounce,    // 扑球：猫身前倾，毛球滚动
  chase,     // 追球：猫头跟随
  hug,       // 抱住：尾巴快速摇摆
}

@Component
export struct CatPlayingBall {
  @Prop dim: number = 120;           // 整体尺寸
  @Prop motionType: string = 'auto'; // auto/none
  @State phase: number = 0;          // 当前阶段索引
  @State tailAngle: number = 0;      // 尾巴角度
  @State bodyLean: number = 0;       // 身体前倾
  @State headTurn: number = 0;       // 头部转动
  @State pawLift: number = 0;        // 爪子抬起高度
  @State ballX: number = 0;          // 毛球 X 偏移
  @State ballY: number = 0;          // 毛球 Y 偏移
  @State ballRotate: number = 0;     // 毛球滚动角度
  private timer: number = -1;

  aboutToAppear(): void {
    if (this.motionType === 'none') { return; }
    this.startAnimation();
  }

  aboutToDisappear(): void {
    if (this.timer >= 0) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }

  private startAnimation(): void {
    // 每 3 秒切换一个阶段，形成完整「玩球」叙事
    this.timer = setInterval(() => {
      this.nextPhase();
    }, 3000);
    // 立即进入第一阶段
    this.nextPhase();
  }

  private nextPhase(): void {
    this.phase = (this.phase + 1) % 5;
    switch (this.phase) {
      case 0: // idle：尾巴轻摆，身体回正
        animateTo({ duration: 800, curve: Curve.EaseInOut }, () => {
          this.bodyLean = 0;
          this.headTurn = 0;
          this.pawLift = 0;
          this.ballX = 0;
          this.ballY = 0;
          this.ballRotate = 0;
        });
        this.wagTail(0.5); // 慢速摆尾
        break;
      case 1: // reach：右爪抬起伸向毛球
        animateTo({ duration: 500, curve: Curve.EaseOut }, () => {
          this.pawLift = 1;
          this.headTurn = 0.2; // 头微微转向毛球
        });
        this.wagTail(0.3);
        break;
      case 2: // pounce：猫身前倾，毛球被拍飞
        animateTo({ duration: 300, curve: Curve.EaseIn }, () => {
          this.bodyLean = 0.4;
          this.pawLift = 0.6;
        });
        // 毛球滚动（物理感：先快后慢）
        animateTo({ duration: 1200, curve: Curve.EaseOut }, () => {
          this.ballX = 60;
          this.ballY = -10;
          this.ballRotate = 720; // 滚两圈
        });
        this.wagTail(0.8); // 快速摆尾（兴奋）
        break;
      case 3: // chase：猫头跟随毛球
        animateTo({ duration: 400, curve: Curve.EaseInOut }, () => {
          this.headTurn = 0.5;
          this.bodyLean = 0.2;
        });
        this.wagTail(0.6);
        break;
      case 4: // hug：猫抱住毛球，尾巴快速摇摆
        animateTo({ duration: 600, curve: Curve.EaseOut }, () => {
          this.bodyLean = 0;
          this.pawLift = 0.8; // 爪子抱住
          this.ballX = 0;
          this.ballY = 0;
          this.ballRotate = 0;
          this.headTurn = 0;
        });
        this.wagTail(1.0); // 最快速度（开心）
        break;
    }
  }

  private wagTail(intensity: number): void {
    // 尾巴摇摆：intensity 0-1 控制幅度和速度
    animateTo({
      duration: 600 / (intensity + 0.3),
      iterations: -1,
      curve: Curve.EaseInOut,
      playMode: PlayMode.Alternate
    }, () => {
      this.tailAngle = 15 * intensity;
    });
  }

  build() {
    Column() {
      Shape() {
        // ========== 毛球（独立滚动） ==========
        Path()
          .commands(this.ballPath())
          .fill('#E8A87C')
          .stroke('#D4956A')
          .strokeWidth(1.5)
          .translate({ x: 60 + this.ballX, y: 85 + this.ballY })
          .rotate({ angle: this.ballRotate, centerX: 60, centerY: 85 })

        // 毛线纹理（毛球上的线）
        Path()
          .commands('M 52 82 Q 60 78 68 82')
          .stroke('#D4956A')
          .strokeWidth(1)
          .fillOpacity(0)
          .translate({ x: this.ballX, y: this.ballY })
          .rotate({ angle: this.ballRotate, centerX: 60, centerY: 85 })
        Path()
          .commands('M 52 88 Q 60 84 68 88')
          .stroke('#D4956A')
          .strokeWidth(1)
          .fillOpacity(0)
          .translate({ x: this.ballX, y: this.ballY })
          .rotate({ angle: this.ballRotate, centerX: 60, centerY: 85 })

        // ========== 猫身（椭圆，前倾） ==========
        Path()
          .commands('M 40 55 Q 40 45 50 45 Q 60 45 60 55 Q 60 70 50 70 Q 40 70 40 55')
          .fill('#F5D0A9')
          .stroke('#E8B890')
          .strokeWidth(1.5)
          .translate({ x: this.bodyLean * 10, y: 0 })

        // ========== 猫头（圆形，可转动） ==========
        Path()
          .commands(this.headPath())
          .fill('#F5D0A9')
          .stroke('#E8B890')
          .strokeWidth(1.5)
          .translate({ x: this.headTurn * 8 + this.bodyLean * 6, y: -this.bodyLean * 3 })

        // 猫耳（左）
        Path()
          .commands('M 32 28 L 30 18 L 38 24 Z')
          .fill('#F5D0A9')
          .stroke('#E8B890')
          .strokeWidth(1)
          .translate({ x: this.headTurn * 8 + this.bodyLean * 6, y: -this.bodyLean * 3 })
        // 猫耳（右）
        Path()
          .commands('M 52 28 L 54 18 L 46 24 Z')
          .fill('#F5D0A9')
          .stroke('#E8B890')
          .strokeWidth(1)
          .translate({ x: this.headTurn * 8 + this.bodyLean * 6, y: -this.bodyLean * 3 })

        // 眼睛（随头部转动）
        Path()
          .commands('M 36 32 Q 37 30 38 32 Q 37 34 36 32')
          .fill('#2B3442')
          .translate({ x: this.headTurn * 8 + this.bodyLean * 6, y: -this.bodyLean * 3 })
        Path()
          .commands('M 46 32 Q 47 30 48 32 Q 47 34 46 32')
          .fill('#2B3442')
          .translate({ x: this.headTurn * 8 + this.bodyLean * 6, y: -this.bodyLean * 3 })

        // 鼻子
        Path()
          .commands('M 41 36 L 42 38 L 43 36 Z')
          .fill('#E8A87C')
          .translate({ x: this.headTurn * 8 + this.bodyLean * 6, y: -this.bodyLean * 3 })

        // ========== 尾巴（曲线，摇摆） ==========
        Path()
          .commands(this.tailPath())
          .stroke('#E8B890')
          .strokeWidth(3)
          .strokeLineCap(LineCapStyle.Round)
          .fillOpacity(0)
          .rotate({ angle: this.tailAngle, centerX: 58, centerY: 65 })

        // ========== 右爪（可抬起） ==========
        Path()
          .commands('M 55 58 Q 58 56 60 58 Q 58 60 55 58')
          .fill('#F5D0A9')
          .stroke('#E8B890')
          .strokeWidth(1)
          .translate({ x: this.bodyLean * 8, y: -this.pawLift * 8 })
          .rotate({ angle: -this.pawLift * 30, centerX: 55, centerY: 58 })

        // ========== 左爪（固定） ==========
        Path()
          .commands('M 42 58 Q 40 56 38 58 Q 40 60 42 58')
          .fill('#F5D0A9')
          .stroke('#E8B890')
          .strokeWidth(1)
          .translate({ x: this.bodyLean * 8, y: 0 })
      }
      .width(this.dim)
      .height(this.dim)
      .viewPort({ x: 0, y: 0, width: 120, height: 120 })
    }
  }

  private headPath(): string {
    return 'M 30 32 Q 30 24 42 24 Q 54 24 54 32 Q 54 42 42 42 Q 30 42 30 32';
  }

  private tailPath(): string {
    // 尾巴曲线：从身体右侧延伸，可摇摆
    return 'M 58 60 Q 68 55 72 45 Q 74 38 70 35';
  }

  private ballPath(): string {
    // 毛球：圆形 + 毛线纹理
    return 'M 50 85 Q 50 75 60 75 Q 70 75 70 85 Q 70 95 60 95 Q 50 95 50 85';
  }
}
