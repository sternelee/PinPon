/**
 * PinCat 动画令牌：统一全 App 的过渡时长与曲线，避免各处动画各自为政。
 *
 * 设计原则（参考 iOS / Material 的克制感）：
 *  - 微交互快（120–200ms），页面过渡适中（280–360ms），氛围动画慢（600ms+）
 *  - 进入用减速曲线（EaseOut / 弹簧感），退出用加速曲线（EaseIn）
 *  - 弹性用 Friction 阻尼，不要过冲太夸张
 */

/** 时长令牌（ms） */
export class AnimDuration {
  static instant: number = 100;      // 即时反馈（按钮按下）
  static fast: number = 180;         // 微交互（hover/小图标）
  static normal: number = 280;       // 常规过渡（菜单/浮层）
  static page: number = 340;         // 页面级过渡（Tab/详情进出）
  static sheet: number = 380;        // 半屏 Sheet 弹起
  static slow: number = 600;         // 氛围（吉祥物入场）
}

/** 曲线令牌 */
export class AnimCurve {
  /** 标准减速（进入场景，最常用） */
  static decelerate: Curve = Curve.EaseOut;
  /** 加速（退出场景） */
  static accelerate: Curve = Curve.EaseIn;
  /** 平滑往返（悬浮/呼吸） */
  static smooth: Curve = Curve.EaseInOut;
  /** 弹性（卡片/Sheet 入场，轻微过冲） */
  static spring: Curve = Curve.Friction;
  /** 锐利的弹簧（小元素弹跳） */
  static bouncy: Curve = Curve.Rhythm;
}

/** 常用 animateTo 配置组合 */
export class AnimPreset {
  /** 浮层淡入 + 上移（菜单/弹窗） */
  static fadeSlideUp(): AnimateParam {
    return { duration: AnimDuration.normal, curve: AnimCurve.decelerate };
  }
  /** 页面进出（Tab/详情） */
  static pageTransition(): AnimateParam {
    return { duration: AnimDuration.page, curve: AnimCurve.decelerate };
  }
  /** Sheet 弹起（带一点弹性） */
  static sheetUp(): AnimateParam {
    return { duration: AnimDuration.sheet, curve: Curve.EaseOut };
  }
  /** 卡片入场（弹性缩放） */
  static cardIn(): AnimateParam {
    return { duration: AnimDuration.normal, curve: Curve.EaseOut };
  }
}

/** 过渡样式（配合 .transition 使用，组件挂载/卸载时触发） */
export class Transitions {
  /** 浮层：淡入 + 从下方 20vp 上移 */
  static fadeSlideUp(): TransitionEffect {
    return TransitionEffect.OPACITY
      .combine(TransitionEffect.translate({ y: 20 }))
      .animation({ duration: AnimDuration.normal, curve: AnimCurve.decelerate });
  }
  /** Sheet：从底部滑入 */
  static sheetFromBottom(): TransitionEffect {
    return TransitionEffect.translate({ y: 600 })
      .combine(TransitionEffect.OPACITY)
      .animation({ duration: AnimDuration.sheet, curve: Curve.EaseOut });
  }
  /** 卡片：缩放淡入（0.92 → 1） */
  static cardScaleIn(): TransitionEffect {
    return TransitionEffect.scale({ x: 0.92, y: 0.92 })
      .combine(TransitionEffect.OPACITY)
      .animation({ duration: AnimDuration.normal, curve: Curve.EaseOut });
  }
  /** 页面：横向滑入（详情页从右） */
  static pageFromRight(): TransitionEffect {
    return TransitionEffect.translate({ x: 400 })
      .combine(TransitionEffect.OPACITY)
      .animation({ duration: AnimDuration.page, curve: Curve.EaseOut });
  }
  /** 交错入场：按 index 依次延迟浮现（卡片列表） */
  static staggerIn(index: number): TransitionEffect {
    const delayMs = Math.min(index, 8) * 45;
    return TransitionEffect.OPACITY
      .combine(TransitionEffect.translate({ y: 24 }))
      .combine(TransitionEffect.scale({ x: 0.96, y: 0.96 }))
      .animation({ duration: AnimDuration.normal, delay: delayMs, curve: Curve.EaseOut });
  }

  /** 菜单：从触发点轻微放大 + 淡入 */
  static menuPop(): TransitionEffect {
    return TransitionEffect.scale({ x: 0.9, y: 0.9 })
      .combine(TransitionEffect.OPACITY)
      .combine(TransitionEffect.translate({ y: -8 }))
      .animation({ duration: AnimDuration.fast, curve: Curve.EaseOut });
  }
}

/**
 * 按压反馈：包裹任意内容，按下缩小到 0.94、松开回弹。
 * 用法：Pressable({ onPress: () => {...} }) { Text('点我') }
 * 用 @Builder 形式不便传内容，这里提供 onTouch 辅助 + scale 计算。
 */
@Component
export struct Pressable {
  @BuilderParam content: () => void = this.defaultContent;
  onPress: () => void = () => {};
  @State pressed: boolean = false;

  @Builder
  defaultContent() {}

  build() {
    Column() {
      this.content()
    }
    .scale({ x: this.pressed ? 0.94 : 1.0, y: this.pressed ? 0.94 : 1.0 })
    .animation({ duration: 140, curve: Curve.EaseOut })
    .onTouch((event: TouchEvent) => {
      if (event.type === TouchType.Down) {
        this.pressed = true;
      } else if (event.type === TouchType.Up) {
        this.pressed = false;
        this.onPress();
      } else if (event.type === TouchType.Cancel) {
        this.pressed = false;
      }
    })
  }
}
