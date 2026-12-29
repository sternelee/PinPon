import { common } from '@kit.AbilityKit';
import { promptAction } from '@kit.ArkUI';
import { preferences } from '@kit.ArkData';
import { http } from '@kit.NetworkKit';
import { inputMethod } from '@kit.IMEKit';
import { ChatMessage, LlmConfig, OpenAiToolClient } from '../../ai/llm/OpenAiToolClient';
import { PromptContext } from '../../ai/prompt/WidgetPromptAndTools';
import { ToolCallExecutor, PermissionCardData } from '../../ai/tools/ToolCallExecutor';
import { SystemPermissionGateway } from '../../ai/permission/SystemPermissionGateway';
import { pickPhotoUri } from '../../widget/data/PhotoFrameService';
import { Transitions, AnimPreset } from '../../design/AnimTokens';
import { WidgetRepository } from '../../widget/data/WidgetRepository';
import { WidgetDsl , createDefaultWidget } from '../../widget/model/WidgetDsl';
import { PinToDesktopButton } from '../../widget/components/PinToDesktopButton';
import { JournalPushButton } from '../../widget/components/JournalPushButton';
import { WidgetPreview } from '../../widget/components/WidgetPreview';
import { botById } from '../../design/PinTokens';
import { personaThemeOf, PERSONA_THEMES, PersonaTheme, QuickChip } from '../../design/PersonaTheme';
import { PinMascot, MiniBotFace } from '../../design/PinMascot';
import { RichStickerText } from '../../design/RichStickerText';
import { ensureAiSticker } from '../../design/AiStickerRegistry';
import {
  PlusIcon, SlidersHorizontalIcon, CloseIcon,
  SquarePlusIcon, SparklesIcon, ArrowUpIcon, ArrowLeftIcon
, EyeIcon } from '../../design/AnimatedIcons';
import { MockAgentEngine } from '../../mock/MockAgentEngine';

export class ChatBubble {
  id: string = '';
  role: string = ''; // user | assistant | tool
  text: string = '';
  widget: WidgetDsl | null = null;
  permCard: PermissionCardData | null = null;
}

/** 天空里的星光尘埃：单状态驱动错相闪烁 */
@Component
struct StarDust {
  private motes: number[][] = [
    [8, 8, 2.2], [21, 5, 1.6], [33, 14, 2.6], [46, 6, 1.5],
    [57, 11, 2.1], [68, 4, 1.8], [79, 13, 2.4], [91, 7, 1.5],
    [14, 20, 1.7], [27, 25, 2.3], [41, 19, 1.4], [63, 22, 1.9],
    [74, 27, 1.5], [86, 16, 2.2], [5, 31, 1.4], [94, 30, 1.6]
  ];
  @State tw: number = 0;

  aboutToAppear(): void {
    animateTo({ duration: 2100, iterations: -1, playMode: PlayMode.Alternate, curve: Curve.EaseInOut }, () => {
      this.tw = 1;
    });
  }

  build() {
    Stack() {
      ForEach(this.motes, (m: number[], idx: number) => {
        Circle()
          .width(m[2])
          .height(m[2])
          .fill('#FFFFFF')
          .position({ x: `${m[0]}%`, y: `${m[1]}%` })
          .opacity(0.18 + (((idx * 29) % 60) / 100) * this.tw)
      }, (m: number[], idx: number) => `${idx}`)
    }
    .width('100%')
    .height('44%')
    .hitTestBehavior(HitTestMode.Transparent)
  }
}

/** 思考状态前的呼吸脉冲圆点 */
@Component
struct PulseDot {
  @Prop color: string = '#4BA3FF';
  @State sc: number = 0.7;

  aboutToAppear(): void {
    animateTo({ duration: 700, iterations: -1, playMode: PlayMode.Alternate, curve: Curve.EaseInOut }, () => {
      this.sc = 1.25;
    });
  }

  build() {
    Circle()
      .width(6)
      .height(6)
      .fill(this.color)
      .scale({ x: this.sc, y: this.sc })
  }
}

/**
 * 对话 Tab —— 参考 pi-bunny (Ledger) 重新设计：
 * 1) Bot 界面（首屏人格大厅）：角色主题色天空渐变 + 星光 + 光晕吉祥物漂浮
 *    + 大号问候与专属 blurb + 右侧悬浮深色 Persona Dock（可拉出/收起）
 * 2) Chat 界面（对话流）：玻璃圆按钮 Header（返回大厅 / 中央小吉祥物回复跳动 /
 *    新建对话 / 设置）+ 不对称圆角浅灰用户气泡 + 纯文本回复与发光竖线光标
 *    + 行内脉冲小点思考状态 + 双层/紧凑两种形态的白色 Composer。
 */
@Component
export struct ChatTab {
  @State bubbles: ChatBubble[] = [];
  @State sending: boolean = false;
  @State thinking: boolean = false;
  @State thinkingTool: string = '';
  @State plusTrigger: number = 0;
  @State showPlusMenu: boolean = false;
  @State sendTrigger: number = 0;
  @State sendPressed: boolean = false;
  @State newChatTrigger: number = 0;
  @State settingsTrigger: number = 0;
  @State streamingReply: string = '';
  @State streamingThinking: string = '';
  @State thinkingExpanded: boolean = false;
  @State drawingWidget: WidgetDsl | null = null;
  @State drawProgress: number = 0;
  @State grantedPerms: string[] = [];
  @State mockMode: boolean = true;
  @State showSettings: boolean = false;
  @State selectedBotId: string = 'all';
  @State apiKey: string = '';
  @State showApiKey: boolean = false;
  @State testingConn: boolean = false;
  @State connTestResult: string = '';
  @State connTestOk: boolean = false;
  @State baseUrl: string = 'https://api.deepseek.com/v1';
  @State model: string = 'deepseek-chat';
  @State inputDraft: string = '';
  @State sheetWidget: WidgetDsl | null = null;

  // 新增视觉与 Bot 切换状态
  @State screenMode: string = 'home';        // home = Bot 人格大厅, chat = 对话流
  @State dockOpen: boolean = true;           // 右侧 Bot 抽屉（首屏默认展开，一眼看到 Bot 切换）
  @State composerFocused: boolean = false;   // 键盘/输入框聚焦时切换紧凑布局
  @State mascotHop: number = 0;              // 回复落地吉祥物弹跳计数
  @State cursorBright: boolean = true;       // 流式光标闪烁

  @Prop bundleName: string = '';
  @Prop @Watch('onCurrentTabChange') currentTab: number = 0;
  onSwitchTab: (idx: number) => void = () => {};
  onWidgetCreated: (dsl: WidgetDsl) => void = () => {};
  registerBackHandler: (handler: () => boolean) => void = () => {};

  private history: ChatMessage[] = [];
  private focusedWidgetId: string = '';
  private listScroller: ListScroller = new ListScroller();
  private cancelRequested: boolean = false;
  private cursorTimer: number = -1;

  aboutToAppear(): void {
    this.loadLlmSettings();
    this.refreshPermissions();
    this.startCursorTimer();
    this.registerBackHandler(() => this.handleBackPress());
    this.warmUpAiStickers();
  }

  /**
   * 把已落库卡片的 AI 贴纸预热进进程级注册表。
   * 注册表是内存态，主进程重启后 LLM 在历史/新回复里引用 :ai[key] 会因未注册而显示成纯文本，
   * 所以进页时从 RDB 全量恢复一次（仅有 stickerSpecJson 的卡片，数量很小）。
   */
  private warmUpAiStickers(): void {
    WidgetRepository.getInstance(this.ctx()).listWidgets().then((list: WidgetDsl[]) => {
      for (let i = 0; i < list.length; i++) {
        const spec = list[i].data.stickerSpecJson;
        if (spec !== undefined && spec.length > 0) {
          ensureAiSticker(spec, '');
        }
      }
    }).catch(() => {
      // 预热失败不影响对话，仅失去内联贴纸能力
    });
  }

  aboutToDisappear(): void {
    this.stopCursorTimer();
  }

  private startCursorTimer(): void {
    if (this.cursorTimer >= 0) {
      return;
    }
    this.cursorTimer = setInterval(() => {
      this.cursorBright = !this.cursorBright;
    }, 520);
  }

  private stopCursorTimer(): void {
    if (this.cursorTimer >= 0) {
      clearInterval(this.cursorTimer);
      this.cursorTimer = -1;
    }
  }

  // 切到非 Chat Tab 时：收起残留键盘与浮层，暂停光标定时器
  private onCurrentTabChange(): void {
    if (this.currentTab !== 0) {
      this.dismissKeyboard();
      this.showSettings = false;
      this.dockOpen = false;
      this.stopCursorTimer();
    } else {
      this.startCursorTimer();
      this.consumeAiEditRequest();
    }
  }

  /** 处理来自 Widgets 详情页的「AI 修改」请求：聚焦该卡并预填修改指令 */
  private consumeAiEditRequest(): void {
    const targetId = AppStorage.get<string>('pincard_ai_edit_widget') || '';
    if (targetId.length === 0) {
      return;
    }
    const title = AppStorage.get<string>('pincard_ai_edit_title') || '这张卡片';
    this.focusedWidgetId = targetId;
    this.inputDraft = `帮我修改「${title}」：`;
    // 清除标记，避免重复触发
    AppStorage.setOrCreate('pincard_ai_edit_widget', '');
    AppStorage.setOrCreate('pincard_ai_edit_title', '');
  }

  // 系统返回链：键盘 -> 卡片 Sheet -> 设置面板 -> 对话页 Dock -> 返回人格大厅
  private handleBackPress(): boolean {
    if (this.composerFocused) {
      this.dismissKeyboard();
      return true;
    }
    if (this.sheetWidget !== null) {
      this.sheetWidget = null;
      return true;
    }
    if (this.showSettings) {
      this.showSettings = false;
      return true;
    }
    if (this.dockOpen && this.screenMode === 'chat') {
      this.dockOpen = false;
      return true;
    }
    if (this.screenMode === 'chat') {
      this.screenMode = 'home';
      this.dockOpen = true;
      return true;
    }
    return false;
  }

  private theme(): PersonaTheme {
    return personaThemeOf(this.selectedBotId);
  }

  private hexToRgba(hex: string, alpha: number): string {
    const clean = hex.replace('#', '');
    const r = parseInt(clean.substring(0, 2), 16);
    const g = parseInt(clean.substring(2, 4), 16);
    const b = parseInt(clean.substring(4, 6), 16);
    return `rgba(${r},${g},${b},${alpha})`;
  }

  private ctx(): common.UIAbilityContext {
    return this.getUIContext().getHostContext() as common.UIAbilityContext;
  }

  private prefs(): preferences.Preferences {
    return preferences.getPreferencesSync(this.ctx(), { name: 'llm_settings' });
  }

  private loadLlmSettings(): void {
    try {
      const p = this.prefs();
      this.baseUrl = p.getSync('baseUrl', this.baseUrl) as string;
      this.apiKey = p.getSync('apiKey', '') as string;
      this.model = p.getSync('model', this.model) as string;
      this.mockMode = p.getSync('mockMode', true) as boolean;
      this.selectedBotId = p.getSync('selectedBotId', 'all') as string;
    } catch (e) {
      // ignore
    }
  }

  private saveLlmSettings(): void {
    try {
      const p = this.prefs();
      p.putSync('baseUrl', this.baseUrl);
      p.putSync('apiKey', this.apiKey);
      p.putSync('model', this.model);
      p.putSync('mockMode', this.mockMode);
      p.flush();
    } catch (e) {
      // ignore
    }
  }

  /** 测试 AI 连接：向 /models 发一次轻量 GET，验证 Base URL/Key/Model 是否可用 */
  private testConnection(): void {
    if (this.testingConn) {
      return;
    }
    this.testingConn = true;
    this.connTestResult = '';
    const base = this.baseUrl.trim().replace(/\/+$/, '');
    const url = base.endsWith('/v1') ? `${base}/models` : `${base}/v1/models`;
    const req = http.createHttp();
    const timeout = setTimeout(() => {
      this.testingConn = false;
      this.connTestOk = false;
      this.connTestResult = '连接超时，检查 Base URL 与网络';
      try {
        req.destroy();
      } catch (ignore) {
        // ignore
      }
    }, 12000);
    req.request(url, {
      method: http.RequestMethod.GET,
      header: { 'Authorization': `Bearer ${this.apiKey.trim()}`, 'Content-Type': 'application/json' },
      connectTimeout: 10000,
      readTimeout: 10000
    }).then((res) => {
      clearTimeout(timeout);
      this.testingConn = false;
      if (res.responseCode === 200) {
        // 尝试校验 model 是否在列表里
        let modelFound = false;
        try {
          const body = JSON.parse(res.result as string) as Record<string, Object>;
          const data = body['data'] as Object[];
          if (Array.isArray(data)) {
            for (let i = 0; i < data.length; i++) {
              const m = data[i] as Record<string, Object>;
              if (m['id'] === this.model.trim()) {
                modelFound = true;
                break;
              }
            }
          }
        } catch (ignore) {
          // 解析失败也算连接成功
        }
        this.connTestOk = true;
        this.connTestResult = modelFound
          ? `连接成功，已找到模型 ${this.model.trim()}`
          : '连接成功（模型名未在列表确认，可直接对话验证）';
      } else if (res.responseCode === 401 || res.responseCode === 403) {
        this.connTestOk = false;
        this.connTestResult = `密钥无效（${res.responseCode}），检查 API Key`;
      } else {
        this.connTestOk = false;
        this.connTestResult = `服务返回 ${res.responseCode}，检查 Base URL`;
      }
      req.destroy();
    }).catch((err: Error) => {
      clearTimeout(timeout);
      this.testingConn = false;
      this.connTestOk = false;
      this.connTestResult = '网络错误，检查 Base URL 与网络连接';
      req.destroy();
    });
  }

  private dismissKeyboard(): void {
    try {
      this.getUIContext().getFocusController().clearFocus();
    } catch (e) {
      // ignore
    }
    try {
      inputMethod.getController().stopInputSession().catch(() => {});
    } catch (e) {
      // ignore
    }
    this.composerFocused = false;
  }

  private cancelThinking(): void {
    this.cancelRequested = true;
    this.thinking = false;
    this.streamingReply = '';
    this.streamingThinking = '';
    if (this.drawTimer >= 0) {
      clearInterval(this.drawTimer);
      this.drawTimer = -1;
    }
    this.drawingWidget = null;
    this.drawProgress = 0;
    this.sending = false;
    this.thinkingTool = '';
  }

  private async refreshPermissions(): Promise<void> {
    try {
      this.grantedPerms = await SystemPermissionGateway.checkGranted(this.ctx(), ['health', 'calendar', 'location']);
    } catch (e) {
      this.grantedPerms = [];
    }
  }

  private activeBotProfile() {
    if (this.selectedBotId === 'all') {
      return botById('bot_weather');
    }
    return botById(this.selectedBotId);
  }

  private pushBubble(role: string, text: string, widget: WidgetDsl | null, perm: PermissionCardData | null): void {
    const b = new ChatBubble();
    b.id = `${Date.now()}_${Math.random().toString(36).substring(2, 8)}`;
    b.role = role;
    b.text = text;
    b.widget = widget;
    b.permCard = perm;
    this.bubbles = this.bubbles.concat([b]);
    this.scrollDown();
    if (role === 'assistant') {
      this.mascotHop += 1;
    }
  }

  private scrollDown(): void {
    setTimeout(() => {
      this.listScroller.scrollEdge(Edge.Bottom);
    }, 50);
  }

  private sleep(ms: number): Promise<void> {
    return new Promise<void>((resolve) => setTimeout(resolve, ms));
  }

  private async send(raw: string): Promise<void> {
    const text = raw.trim();
    if (text.length === 0 || this.sending) {
      return;
    }
    this.dismissKeyboard();
    this.dockOpen = false;
    if (this.screenMode !== 'chat') {
      // 从 Bot 人格大厅首次发消息 → 平滑进入对话流（若之前大厅已经聊过，保留历史）
      if (this.bubbles.length === 0) {
        // 第一条直接进入对话，不塞多余的开场白，保持 pi-bunny 干净对话感
      }
      this.screenMode = 'chat';
    }
    this.inputDraft = '';
    this.pushBubble('user', text, null, null);
    this.sending = true;
    this.cancelRequested = false;
    this.thinking = true;
    this.thinkingTool = this.mockMode ? 'planning' : 'reasoning';
    this.scrollDown();

    try {
      if (this.mockMode) {
        await this.runMock(text);
      } else {
        await this.runLlm(text);
      }
    } catch (e) {
      this.thinking = false;
      const msg = (e as Error).message || '请求失败';
      this.pushBubble('assistant', `出了点小状况：${msg}\n检查一下 API Key 和网络，或者点右上角设置切回「模拟」模式继续体验～`, null, null);
    } finally {
      this.sending = false;
      this.thinking = false;
      this.streamingReply = '';
      this.streamingThinking = '';
      this.scrollDown();
    }
  }

  private async runMock(text: string): Promise<void> {
    const repo = WidgetRepository.getInstance(this.ctx());
    const widgets = await repo.listWidgets();
    const plan = MockAgentEngine.buildPlan(text, widgets, this.grantedPerms);
    const startAt = Date.now();
    let lastResultWidget: WidgetDsl | null = null;
    let lastPerm: PermissionCardData | null = null;
    let realStatusHint = '';
    for (let i = 0; i < plan.steps.length; i++) {
      const step = plan.steps[i];
      this.thinkingTool = step.toolName;
      await this.sleep(Math.min(900, Math.max(550, Math.round(step.delayMs * 0.6))));
      if (this.cancelRequested) {
        return;
      }
      const exec = await ToolCallExecutor.execute(this.ctx(), `mock_${i}`, step.toolName, step.argsJson, this.grantedPerms);
      if (exec.widget !== null && step.toolName !== 'log_widget_progress') {
        this.focusedWidgetId = exec.widget.widgetId;
        lastResultWidget = exec.widget;
      }
      if (exec.permRequest !== null) {
        lastPerm = exec.permRequest;
      }
      realStatusHint = exec.statusHint;
    }
    const elapsed = Date.now() - startAt;
    if (elapsed < 1400) {
      await this.sleep(1400 - elapsed);
    }
    if (this.cancelRequested) {
      return;
    }
    this.thinking = false;
    let replyText = plan.reply;
    if (realStatusHint.indexOf('已生成') >= 0) {
      const sep = realStatusHint.indexOf('，');
      if (sep >= 0) {
        const tail = realStatusHint.substring(sep + 1);
        replyText = `「${lastResultWidget?.title ?? '猫咪喂食'}」做好啦！${tail}。`;
      }
    }
    // 有新建卡片时先走「画布绘制」动画，再插入正式气泡
    if (lastResultWidget !== null && realStatusHint.indexOf('已生成') >= 0) {
      this.pushBubble('assistant', replyText, null, lastPerm);
      this.startDrawing(lastResultWidget, realStatusHint, lastPerm);
    } else {
      this.pushBubble('assistant', replyText, lastResultWidget, lastPerm);
    }
    await this.refreshPermissions();
  }

  private async runLlm(text: string): Promise<void> {
    if (this.apiKey.trim().length === 0) {
      this.thinking = false;
      this.showSettings = true;
      this.pushBubble('assistant', '还没填 API Key 呢。在弹出的面板里填一下，或者切回「模拟」模式直接体验～', null, null);
      return;
    }
    const repo = WidgetRepository.getInstance(this.ctx());
    const isAllBot = this.selectedBotId === 'all';
    const bot = isAllBot ? null : this.activeBotProfile();
    const promptCtx: PromptContext = {
      activeBotName: isAllBot ? 'PinCat（总控）' : bot!.name,
      activeBotPersona: isAllBot
        ? '温暖、简洁、靠谱的全能卡片助手 PinCat 总控，统筹日常习惯、运动、天气、日程与猫咪照料等场景，负责协调各个专业 Bot 并帮用户把想法变成桌面小组件'
        : bot!.persona,
      grantedPermissions: this.grantedPerms,
      focusedWidgetId: this.focusedWidgetId,
      existingWidgetsSummaryJson: await repo.buildSummaryJson()
    };
    const config: LlmConfig = { baseUrl: this.baseUrl, apiKey: this.apiKey, model: this.model };
    const result = await OpenAiToolClient.runAgent(config, this.ctx(), this.history, text, promptCtx, {
      onToolCallStart: (toolName: string) => {
        this.thinking = true;
        this.thinkingTool = toolName;
      },
      onContentDelta: (delta: string) => {
        if (!this.cancelRequested) {
          this.thinking = false;
          this.streamingReply += delta;
          this.scrollDown();
        }
      },
      onReasoningDelta: (delta: string) => {
        if (!this.cancelRequested) {
          this.streamingThinking += delta;
          this.scrollDown();
        }
      },
      onToolExecuted: (w: WidgetDsl | null, perm: PermissionCardData | null, hint: string) => {
        if (this.cancelRequested) {
          return;
        }
        if (w !== null) {
          this.focusedWidgetId = w.widgetId;
        }
        if (w !== null || perm !== null) {
          const isCardAction = hint.indexOf('已生成') >= 0 || hint.indexOf('已微调') >= 0;
          if (isCardAction && w !== null) {
            // 卡片先以「画布绘制中」的形式出现，绘制完成后转为正式卡片气泡
            this.startDrawing(w, hint, perm);
          } else {
            this.pushBubble('tool', '', null, perm);
          }
        }
      }
    });
    if (this.cancelRequested) {
      return;
    }
    const reply = result.finalReply.length > 0 ? result.finalReply
      : (this.streamingReply.length > 0 ? this.streamingReply : '好呀，卡片已经帮你准备好啦～');
    this.streamingReply = '';
    this.pushBubble('assistant', reply, null, null);
    this.history.push(ChatMessage.user(text));
    this.history.push(ChatMessage.assistant(reply, []));
    if (this.history.length > 12) {
      this.history = this.history.slice(this.history.length - 12);
    }
    await this.refreshPermissions();
  }

  private async grantPermission(perms: string[]): Promise<void> {
    const newly = await SystemPermissionGateway.requestFromUser(this.ctx(), perms);
    this.grantedPerms = await SystemPermissionGateway.checkGranted(this.ctx(), ['health', 'calendar', 'location']);
    if (newly.length > 0) {
      promptAction.showToast({ message: '已授权，再跟我说一次需求吧～' });
    } else if (this.grantedPerms.length > 0) {
      promptAction.showToast({ message: '权限此前已授予，直接再说一次需求即可' });
    } else {
      promptAction.showToast({ message: '未完成授权；如已拒绝过请到系统设置里开启' });
    }
  }

  private switchBot(id: string): void {
    if (this.selectedBotId === id) {
      return;
    }
    this.selectedBotId = id;
    this.saveBotChoice(id);
  }

  private saveBotChoice(id: string): void {
    try {
      this.prefs().putSync('selectedBotId', id);
      this.prefs().flush();
    } catch (e) {
      // ignore
    }
  }

  /** 卡片绘制动画：画布上慢慢绘制出来，完成后转为正式卡片气泡 */
  private drawingHint: string = '';
  private drawingPerm: PermissionCardData | null = null;
  private drawTimer: number = -1;

  private startDrawing(w: WidgetDsl, hint: string, perm: PermissionCardData | null): void {
    this.drawingHint = hint;
    this.drawingPerm = perm;
    this.drawingWidget = w;
    this.drawProgress = 0;
    this.scrollDown();
    // 进度 0→1，约 1.6 秒，分 16 帧
    let frame = 0;
    this.drawTimer = setInterval(() => {
      frame += 1;
      this.drawProgress = Math.min(1, frame / 16);
      if (frame >= 16) {
        clearInterval(this.drawTimer);
        this.drawTimer = -1;
        // 绘制完成：插入正式卡片气泡，清除画布状态
        this.pushBubble('tool', this.drawingHint, this.drawingWidget, this.drawingPerm);
        this.drawingWidget = null;
        this.drawProgress = 0;
        this.scrollDown();
      }
    }, 100);
  }

  /** 卡片画布：边框勾勒 → 内容淡入 → 进度条，像被慢慢画出来 */
  @Builder
  private drawingCanvas() {
    Column({ space: 8 }) {
      // 画布框（虚线感边框 + 进度透明度的卡片预览）
      Column() {
        if (this.drawingWidget !== null) {
          WidgetPreview({
            dsl: this.safeDrawingWidget(),
            compact: true,
            showPinHint: false,
            forceSquare: false
          })
            .opacity(0.15 + this.drawProgress * 0.85)
        }
      }
      .width('100%')
      .borderRadius(20)
      .border({ width: 1.5, color: `rgba(120,140,180,${0.25 + this.drawProgress * 0.4})` })
      .padding(6)
      .clip(true)

      // 绘制状态行：进度条 + 文案
      Row({ space: 8 }) {
        Text(this.drawProgress < 1 ? '正在绘制卡片…' : '绘制完成')
          .fontSize(12)
          .fontColor('#93A0B4')
        Blank()
        Text(`${Math.round(this.drawProgress * 100)}%`)
          .fontSize(11)
          .fontColor('#B0B8C8')
      }
      .width('100%')

      // 进度条
      Row() {
        Row()
          .width(`${this.drawProgress * 100}%`)
          .height(4)
          .backgroundColor(this.theme().accent)
          .borderRadius(2)
      }
      .width('100%')
      .height(4)
      .backgroundColor('rgba(160,170,190,0.18)')
      .borderRadius(2)
      .clip(true)
    }
    .width('100%')
    .alignItems(HorizontalAlign.Start)
  }

  private safeDrawingWidget(): WidgetDsl {
    if (this.drawingWidget !== null) {
      return this.drawingWidget as WidgetDsl;
    }
    // 理论上不会走到（Builder 有 if 守卫），给个默认卡片防崩
    return createDefaultWidget('drawing_fallback', 'ring_counter');
  }

  /** Thinking 折叠显示：取最近 60 字符、单行，随流式实时更新 */
  private latestThinking(): string {
    const tail = this.streamingThinking.length > 60
      ? this.streamingThinking.substring(this.streamingThinking.length - 60)
      : this.streamingThinking;
    return tail.replace(/\n+/g, ' ').trim();
  }

  /** +号按钮：选素材图片发给 AI（作为对话素材，让 AI 基于图片创作，与相框无关） */
  @State attachedImageUri: string = '';

  private async pickPhotoForFrame(): Promise<void> {
    const uri = await pickPhotoUri(this.ctx() as common.UIAbilityContext);
    if (uri.length > 0) {
      this.attachedImageUri = uri;
      this.inputDraft = '看看这张图片，';
      // 聚焦输入框让用户继续描述想让 AI 做什么
    }
  }

  private thinkingLabel(): string {
    switch (this.thinkingTool) {
      case 'create_widget':
        return '正在把想法变成桌面卡片…';
      case 'update_widget':
        return '正在给卡片换个新样子…';
      case 'log_widget_progress':
        return '正在帮你记下这一笔…';
      case 'request_system_permission':
        return '正在准备权限申请…';
      case 'reasoning':
        return '正在整理思路…';
      default:
        return '正在为你规划卡片…';
    }
  }

  // ==================== 背景氛围（人格天空 + 星光） ====================

  @Builder
  private ambienceBackground() {
    Stack() {
      ForEach(PERSONA_THEMES, (p: PersonaTheme) => {
        Column()
          .width('100%')
          .height((this.screenMode === 'home') ? '74%' : '46%')
          .linearGradient({
            angle: 180,
            colors: [
              [this.hexToRgba(p.top, (this.screenMode === 'home') ? 0.95 : 0.7), 0.0],
              [this.hexToRgba(p.top, (this.screenMode === 'home') ? 0.52 : 0.36), 0.2],
              [this.hexToRgba(p.soft, (this.screenMode === 'home') ? 0.42 : 0.3), 0.54],
              ['rgba(255,255,255,0)', 0.92]
            ]
          })
          .opacity(this.selectedBotId === p.id ? ((this.screenMode === 'home') ? 1 : 0.85) : 0)
          .animation({ duration: 720, curve: Curve.EaseInOut })
      }, (p: PersonaTheme) => `${p.id}_${(this.screenMode === 'home')}`)
      StarDust()
    }
    .width('100%')
    .height('100%')
    .alignContent(Alignment.Top)
    .hitTestBehavior(HitTestMode.Transparent)
  }

  // ==================== 右侧悬浮深色 Bot Dock ====================

  @Builder
  private personaDock() {
    // ===== 贴边 Dock（参考 pi-bunny）：整条左圆右直胶囊 + 选中项向左微凸形成缩腰感 =====
    Column({ space: 0 }) {
      ForEach(PERSONA_THEMES, (p: PersonaTheme) => {
        Column({ space: 1 }) {
          MiniBotFace({ botId: p.id, dim: 26, trigger: 0 })
          Text(p.shortName)
            .fontSize(p.shortName.length > 5 ? 7.5 : 8.5)
            .fontWeight(this.selectedBotId === p.id ? FontWeight.Bold : FontWeight.Medium)
            .fontColor(this.selectedBotId === p.id ? '#FFFFFF' : 'rgba(255,255,255,0.55)')
            .maxLines(1)
        }
        .width(52)
        .height(48)
        .justifyContent(FlexAlign.Center)
        // 选中项向左微凸 6vp，左右圆角胶囊；未选中不凸出
        .margin({ left: this.selectedBotId === p.id ? -4 : 0, right: 2 })
        .borderRadius(24)
        .backgroundColor(this.selectedBotId === p.id ? 'rgba(255,255,255,0.18)' : 'rgba(255,255,255,0)')
        .animation({ duration: 260, curve: Curve.EaseInOut })
        .onClick(() => {
          this.switchBot(p.id);
        })
      }, (p: PersonaTheme) => p.id)
    }
    .width(62)
    .padding({ top: 8, bottom: 8, left: 6, right: 0 })
    .backgroundColor('rgba(9,14,22,0.90)')
    // 上下两端超大圆角（左侧），右侧平齐贴屏
    .borderRadius({ topLeft: 34, bottomLeft: 34, topRight: 0, bottomRight: 0 })
    .position({ x: '100%', y: '46%' })
    .markAnchor({ x: 62, y: 158 })
    .translate({ x: this.dockOpen ? 0 : 76 })
    .opacity(this.dockOpen ? 1 : 0)
    .enabled(this.dockOpen)
    .animation({ duration: 420, curve: Curve.EaseOut })
    .zIndex(26)

    // ===== 收起后的右侧细拉手 =====
    Row() {
      Column()
        .width(4)
        .height(46)
        .borderRadius({ topLeft: 3, bottomLeft: 3 })
        .backgroundColor('rgba(16,22,32,0.30)')
    }
    .width(18)
    .height(60)
    .justifyContent(FlexAlign.End)
    .alignItems(VerticalAlign.Center)
    .position({ x: '100%', y: '46%' })
    .markAnchor({ x: 18, y: 30 })
    .opacity(this.dockOpen ? 0 : 1)
    .enabled(!this.dockOpen)
    .onClick(() => {
      this.dockOpen = true;
    })
    .animation({ duration: 300, curve: Curve.EaseInOut })
    .zIndex(25)
  }

  // ==================== 顶部模型状态胶囊 ====================

  @Builder
  private agentPill() {
    Row({ space: 6 }) {
      Circle()
        .width(7)
        .height(7)
        .fill(this.mockMode ? '#A2AAB8' : '#3BB273')
      Text(this.mockMode ? 'Demo script' : (this.model.length > 14 ? this.model.substring(0, 14) : this.model))
        .fontSize(11.5)
        .fontWeight(FontWeight.Medium)
        .fontColor('#101625')
    }
    .padding({ left: 12, right: 12, top: 7, bottom: 7 })
    .borderRadius(999)
    .backgroundColor('rgba(255,255,255,0.78)')
    .border({ width: 1, color: 'rgba(255,255,255,0.92)' })
    .shadow({ radius: 16, color: 'rgba(11,18,32,0.1)', offsetY: 5 })
    .onClick(() => {
      this.settingsTrigger += 1;
      this.showSettings = !this.showSettings;
    })
  }

  // ==================== Composer 输入框（展开态 / 紧凑态） ====================

  @Builder
  private composer() {
    Column() {
      Row({ space: (this.composerFocused || this.screenMode === 'chat') ? 8 : 10 }) {
        // 左侧圆形 + 按钮
        Row() {
          PlusIcon({ color: '#6E7686', dim: (this.composerFocused || this.screenMode === 'chat') ? 16 : 17, strokeW: 2.2, trigger: this.plusTrigger })
        }
        .width((this.composerFocused || this.screenMode === 'chat') ? 32 : 32)
        .height((this.composerFocused || this.screenMode === 'chat') ? 32 : 32)
        .borderRadius(16)
        .backgroundColor('#F2F4F8')
        .justifyContent(FlexAlign.Center)
        .onClick(() => {
          this.plusTrigger += 1;
          this.pickPhotoForFrame();
        })

        TextInput({ text: this.inputDraft, placeholder: this.theme().placeholder })
          .layoutWeight(1)
          .height((this.composerFocused || this.screenMode === 'chat') ? 38 : 32)
          .fontSize((this.composerFocused || this.screenMode === 'chat') ? 15 : 15.5)
          .fontColor('#101625')
          .placeholderColor('#B9C1CE')
          .backgroundColor('#00000000')
          .padding(0)
          .caretColor(this.theme().accent)
          .enterKeyType(EnterKeyType.Send)
          .onFocus(() => {
            this.composerFocused = true;
            this.dockOpen = false;
          })
          .onBlur(() => {
            this.composerFocused = false;
          })
          .onChange((v: string) => this.inputDraft = v)
          .onSubmit(() => {
            this.dismissKeyboard();
            this.send(this.inputDraft);
          })

        if ((this.composerFocused || this.screenMode === 'chat') || this.inputDraft.trim().length > 0) {
          // 紧凑态（或已有输入时）：右侧直接放黑色圆发送按钮
          Row() {
            ArrowUpIcon({ color: '#FFFFFF', dim: 17, strokeW: 2.6, trigger: this.sendTrigger })
          }
          .width(34)
          .height(34)
          .borderRadius(17)
          .backgroundColor('#101625')
          .justifyContent(FlexAlign.Center)
          .onClick(() => {
            this.dismissKeyboard();
            this.sendTrigger += 1;
            this.send(this.inputDraft);
          })
        }
      }
      .width('100%')
      .alignItems(VerticalAlign.Center)

      // 非紧凑态：第二行左侧麦克风 + 右侧黑色圆发送按钮
      if (!(this.composerFocused || this.screenMode === 'chat')) {
        Row() {
          // 语音输入按钮已移除（系统输入法已支持语音输入）
          Blank()
          Row() {
            ArrowUpIcon({ color: '#FFFFFF', dim: 18, strokeW: 2.6, trigger: this.sendTrigger })
          }
          .width(38)
          .height(38)
          .borderRadius(19)
          .backgroundColor('#101625')
          .justifyContent(FlexAlign.Center)
          .scale({ x: this.sendPressed ? 0.9 : 1.0, y: this.sendPressed ? 0.9 : 1.0 })
          .animation({ duration: 140, curve: Curve.EaseOut })
          .onTouch((event: TouchEvent) => {
            if (event.type === TouchType.Down) {
              this.sendPressed = true;
            } else if (event.type === TouchType.Up || event.type === TouchType.Cancel) {
              this.sendPressed = false;
            }
          })
          .onClick(() => {
            this.dismissKeyboard();
            this.sendTrigger += 1;
            this.send(this.inputDraft);
          })
        }
        .width('100%')
        .margin({ top: 10 })
      }
    }
    .width('100%')
    .padding({
      left: (this.composerFocused || this.screenMode === 'chat') ? 10 : 16,
      right: (this.composerFocused || this.screenMode === 'chat') ? 10 : 16,
      top: (this.composerFocused || this.screenMode === 'chat') ? 6 : 12,
      bottom: (this.composerFocused || this.screenMode === 'chat') ? 6 : 12
    })
    .backgroundColor('#FFFFFF')
    .borderRadius((this.composerFocused || this.screenMode === 'chat') ? 27 : 30)
    .border({ width: 1, color: '#F0F2F7' })
    .shadow({ radius: (this.composerFocused || this.screenMode === 'chat') ? 22 : 34, color: 'rgba(11,18,32,0.11)', offsetY: (this.composerFocused || this.screenMode === 'chat') ? 8 : 12 })
    .margin({
      left: (this.composerFocused || this.screenMode === 'chat') ? 14 : 18,
      right: (this.composerFocused || this.screenMode === 'chat') ? 14 : 18
    })
    .animation({ duration: 260, curve: Curve.EaseOut })
  }

  // ==================== 对话流组件 ====================

  @Builder
  private glassBtn(kind: string) {
    Row() {
      if (kind === 'back') {
        ArrowLeftIcon({ color: '#1E2736', dim: 17, strokeW: 2.3 })
      } else if (kind === 'plus') {
        PlusIcon({ color: '#1E2736', dim: 16, strokeW: 2.4, trigger: this.newChatTrigger })
      } else {
        SlidersHorizontalIcon({ color: '#1E2736', dim: 16, strokeW: 2, trigger: this.settingsTrigger })
      }
    }
    .width(35)
    .height(35)
    .borderRadius(17.5)
    .backgroundColor('rgba(255,255,255,0.48)')
    .border({ width: 1, color: 'rgba(255,255,255,0.68)' })
    .shadow({ radius: 12, color: 'rgba(11,18,32,0.1)', offsetY: 3 })
    .justifyContent(FlexAlign.Center)
    .onClick(() => {
      if (kind === 'back') {
        this.dismissKeyboard();
        this.cancelThinking();
        this.screenMode = 'home';
        this.dockOpen = true;
      } else if (kind === 'plus') {
        this.dismissKeyboard();
        this.cancelThinking();
        this.newChatTrigger += 1;
        this.bubbles = [];
        this.history = [];
        this.focusedWidgetId = '';
        this.screenMode = 'home';
        this.dockOpen = true;
      } else {
        this.settingsTrigger += 1;
        this.showSettings = !this.showSettings;
      }
    })
  }

  @Builder
  private widgetActionRow(w: WidgetDsl) {
    Row({ space: 10 }) {
      Row() {
        SquarePlusIcon({ color: this.theme().accent, dim: 18, strokeW: 2 })
      }
      .width(34)
      .height(34)
      .borderRadius(11)
      .backgroundColor(this.hexToRgba(this.theme().soft, 0.7))
      .justifyContent(FlexAlign.Center)

      Column({ space: 2 }) {
        Text('Make widget')
          .fontSize(14)
          .fontWeight(FontWeight.Bold)
          .fontColor('#101625')
        Text(w.title)
          .fontSize(12)
          .fontColor('#8B93A2')
          .maxLines(1)
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      Text('›')
        .fontSize(20)
        .fontColor('#B9C1CE')
    }
    .width('100%')
    .padding({ left: 12, right: 14, top: 12, bottom: 12 })
    .backgroundColor('#FFFFFF')
    .borderRadius(22)
    .shadow({ radius: 24, color: 'rgba(11,18,32,0.08)', offsetY: 8 })
    .margin({ top: 10 })
    .onClick(() => {
      this.sheetWidget = w;
    })
  }

  @Builder
  private permissionCardInline(perm: PermissionCardData) {
    Column({ space: 10 }) {
      Row() {
        Text('需要系统权限').fontSize(15).fontWeight(FontWeight.Bold).fontColor('#101625')
        Blank()
        Row() {
          CloseIcon({ color: '#9AA3B2', dim: 18, strokeW: 2 })
        }
        .width(28).height(28).justifyContent(FlexAlign.Center)
        .onClick(() => {
          this.bubbles = this.bubbles.filter((b: ChatBubble) => b.permCard !== perm);
        })
      }
      .width('100%')
      Text(perm.reason).fontSize(14).lineHeight(20).fontColor('#6E7686').width('100%')
      Row({ space: 8 }) {
        ForEach(perm.permissions, (p: string) => {
          Text(p === 'health' ? 'Health' : (p === 'calendar' ? 'Calendar' : 'Location'))
            .fontSize(11)
            .fontColor('#4A5261')
            .padding({ left: 9, right: 9, top: 5, bottom: 5 })
            .backgroundColor('#F3F5F8')
            .borderRadius(10)
        }, (p: string) => p)
        Blank()
        Button('Connect')
          .fontSize(13)
          .height(32)
          .backgroundColor('#101625')
          .fontColor('#FFFFFF')
          .borderRadius(16)
          .onClick(() => this.grantPermission(perm.permissions))
      }
      .width('100%')
    }
    .width('100%')
    .padding(16)
    .backgroundColor('#FFFFFF')
    .borderRadius(22)
    .shadow({ radius: 24, color: 'rgba(11,18,32,0.08)', offsetY: 8 })
    .margin({ top: 10 })
  }

  @Builder
  private bubbleRow(item: ChatBubble) {
    if (item.role === 'user') {
      Row() {
        Blank()
        Text(item.text)
          .fontSize(15)
          .lineHeight(21)
          .fontColor('#101625')
          .padding({ left: 14, right: 14, top: 10, bottom: 10 })
          .backgroundColor('#F2F4F7')
          .borderRadius({ topLeft: 20, topRight: 20, bottomLeft: 20, bottomRight: 7 })
          .constraintSize({ maxWidth: '78%' })
      }
      .width('100%')
      .justifyContent(FlexAlign.End)
      .transition(Transitions.fadeSlideUp())
    } else {
      Column({ space: 6 }) {
        if (item.text.length > 0) {
          RichStickerText({
            text: item.text,
            fontSize: 15.5,
            lineHeight: 24,
            fontColor: '#101625',
            stickerScale: 1.32
          })
        }
        if (item.widget !== null) {
          this.widgetActionRow(item.widget!)
        }
        if (item.permCard !== null) {
          this.permissionCardInline(item.permCard!)
        }
      }
      .width('100%')
      .alignItems(HorizontalAlign.Start)
      .constraintSize({ maxWidth: '90%' })
    }
  }

  // ==================== 你的卡片半屏预览（保留完整加桌能力） ====================

  @Builder
  private yourWidgetSheet(w: WidgetDsl) {
    Stack({ alignContent: Alignment.Bottom }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('rgba(0,0,0,0.25)')
        .onClick(() => {
          this.sheetWidget = null;
        })
      Column() {
        Row()
          .width(38).height(4).borderRadius(2)
          .backgroundColor('#D6D3D1')
          .margin({ top: 10, bottom: 12 })

        Row() {
          Row({ space: 6 }) {
            SparklesIcon({ color: this.theme().accent, dim: 16, strokeW: 2 })
            Text('PinCat').fontSize(12).fontWeight(FontWeight.Medium).fontColor('#8B93A2')
          }
          Blank()
          Row() {
            CloseIcon({ color: '#8B93A2', dim: 20, strokeW: 2 })
          }
          .width(32).height(32)
          .justifyContent(FlexAlign.Center)
          .onClick(() => {
            this.sheetWidget = null;
          })
        }
        .width('100%')
        .padding({ left: 22, right: 22 })

        Text('Your widget')
          .fontSize(24)
          .fontWeight(FontWeight.Bold)
          .fontColor('#101625')
          .margin({ top: 6 })
          .width('88%')
        Text('Check your cards any time in PinCat.')
          .fontSize(12)
          .fontColor('#8B93A2')
          .margin({ top: 6, bottom: 20 })
          .width('88%')

        Column() {
          WidgetPreview({ dsl: w, compact: false, showPinHint: false })
            .width(w.template === 'journal_sticker' ? '88%' : '72%')
        }
        .id('pincard_sheet_preview')
        .width('100%')
        .alignItems(HorizontalAlign.Center)
        .transition(Transitions.cardScaleIn())

        // 单张卡片预览，无需轮播锚点
        Blank().height(8)

        PinToDesktopButton({
          widgetId: w.widgetId,
          widgetSize: w.size,
          bundleName: this.bundleName,
          dsl: w,
          previewId: 'pincard_sheet_preview',
          label: '添加至主屏幕',
          filled: true
        })
          .width('86%')
          .margin({ bottom: 10 })
        JournalPushButton({
          widgetId: w.widgetId,
          buttonText: w.template === 'journal_sticker' ? '立即推到主屏幕（更新桌面卡片）' : '推送到桌面已有卡片'
        })
          .margin({ bottom: 8 })
        Text('在 Widgets 页查看 ›')
          .fontSize(13)
          .fontColor('#8B93A2')
          .padding({ top: 8, bottom: 14, left: 20, right: 20 })
          .onClick(() => {
            this.sheetWidget = null;
            this.onSwitchTab(1);
          })
      }
      .width('100%')
      .backgroundColor('#FFFFFF')
      .borderRadius({ topLeft: 28, topRight: 28 })
      .transition(Transitions.sheetFromBottom())
    }
    .width('100%')
    .height('100%')
  }

  // ==================== 设置浮层（保留完整 LLM 配置） ====================

  @Builder
  private settingsOverlay() {
    Stack({ alignContent: Alignment.TopEnd }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('rgba(0,0,0,0.08)')
        .onClick(() => {
          this.showSettings = false;
        })

      Column({ space: 10 }) {
        Row() {
          Text('AI 连接设置').fontSize(14).fontWeight(FontWeight.Bold).fontColor('#101625')
          Blank()
          Row({ space: 6 }) {
            Text('模拟').fontSize(12).fontColor(this.mockMode ? '#101625' : '#9AA3B2')
            Toggle({ type: ToggleType.Switch, isOn: !this.mockMode })
              .selectedColor('#3BB273')
              .onChange((on: boolean) => {
                this.mockMode = !on;
                this.saveLlmSettings();
              })
            Text('在线').fontSize(12).fontColor(this.mockMode ? '#9AA3B2' : '#101625')
          }
        }
        .width('100%')

        if (!this.mockMode) {
          Button('使用局域网测试模型 (group/auto)')
            .fontSize(11)
            .height(30)
            .width('100%')
            .backgroundColor('#EEF5FF')
            .fontColor('#2E7CD6')
            .borderRadius(12)
            .onClick(() => {
              this.baseUrl = 'http://192.168.31.227:3425/v1';
              this.model = 'group/auto';
              this.saveLlmSettings();
            })
          TextInput({ text: this.baseUrl, placeholder: 'Base URL' })
            .fontSize(13)
            .fontColor('#101625')
            .backgroundColor('#F5F6F8')
            .borderRadius(10)
            .height(38)
            .onChange((v: string) => {
              this.baseUrl = v;
              this.saveLlmSettings();
            })
          // API Key：普通输入框（方便粘贴）+ 右侧眼睛切换可见性
          Row({ space: 6 }) {
            TextInput({ text: this.apiKey, placeholder: 'API Key' })
              .type(this.showApiKey ? InputType.Normal : InputType.Password)
              .fontSize(13)
              .fontColor('#101625')
              .backgroundColor('#F5F6F8')
              .borderRadius(10)
              .height(38)
              .layoutWeight(1)
              .onChange((v: string) => {
                this.apiKey = v;
                this.saveLlmSettings();
              })
            Row() {
              EyeIcon({ color: '#5A6472', dim: 17, on: this.showApiKey })
            }
            .width(34)
            .height(38)
            .justifyContent(FlexAlign.Center)
            .backgroundColor('#F5F6F8')
            .borderRadius(10)
            .onClick(() => {
              this.showApiKey = !this.showApiKey;
            })
          }
          .width('100%')
          TextInput({ text: this.model, placeholder: 'Model' })
            .fontSize(13)
            .fontColor('#101625')
            .backgroundColor('#F5F6F8')
            .borderRadius(10)
            .height(38)
            .onChange((v: string) => {
              this.model = v;
              this.saveLlmSettings();
            })

          // 测试连接按钮 + 结果反馈
          Row({ space: 8 }) {
            Text(this.testingConn ? '测试中…' : '测试连接')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor('#FFFFFF')
              .backgroundColor(this.testingConn ? '#9AA5B5' : '#4BA3FF')
              .borderRadius(10)
              .padding({ left: 16, right: 16, top: 8, bottom: 8 })
              .onClick(() => {
                this.testConnection();
              })
            if (this.connTestResult.length > 0) {
              Text(this.connTestOk ? '✓' : '✗')
                .fontSize(14)
                .fontColor(this.connTestOk ? '#34A853' : '#E8623A')
            }
          }
          .width('100%')
          .margin({ top: 4 })

          if (this.connTestResult.length > 0) {
            Text(this.connTestResult)
              .fontSize(11)
              .lineHeight(16)
              .fontColor(this.connTestOk ? '#34A853' : '#E8623A')
              .width('100%')
          }
        } else {
          Text('当前使用本地模拟脚本，无需 Key 即可体验建卡、打卡与提醒。')
            .fontSize(12)
            .lineHeight(18)
            .fontColor('#8B93A2')
            .width('100%')
        }
      }
      .width('88%')
      .padding(16)
      .margin({ top: 62, right: 14 })
      .backgroundColor('#FFFFFF')
      .borderRadius(22)
      .border({ width: 1, color: '#F0F2F7' })
      .shadow({ radius: 30, color: 'rgba(11,18,32,0.14)', offsetY: 10 })
      .zIndex(60)
    }

    // +号功能菜单浮层（新建卡片/上传图片/快捷指令）
    if (this.showPlusMenu) {
      Column() {
        Column({ space: 4 }) {
          ForEach([
            ['新建追踪卡片', 'card'],
            ['上传照片做相框', 'photo'],
            ['做个喝水卡片', 'water'],
            ['手帐便签卡', 'journal']
          ], (item: string[]) => {
            Row({ space: 10 }) {
              Text(item[0])
                .fontSize(15)
                .fontColor('#101625')
            }
            .width('100%')
            .padding({ left: 16, top: 12, bottom: 12, right: 16 })
            .onClick(() => {
              this.showPlusMenu = false;
              if (item[1] === 'card') {
                this.send('帮我做一个新的追踪卡片');
              } else if (item[1] === 'photo') {
                // 上传照片做相框：跳转到 Widgets 页用相框入口
                AppStorage.setOrCreate('pincard_switch_tab', 1);
                AppStorage.setOrCreate('pincard_open_frame_picker', true);
              } else if (item[1] === 'water') {
                this.send('做个喝水卡片');
              } else if (item[1] === 'journal') {
                this.send('帮我做一张手帐便签卡片');
              }
            })
          }, (item: string[]) => item[0])
        }
        .width(220)
        .backgroundColor('#FFFFFF')
        .borderRadius(18)
        .padding({ top: 6, bottom: 6 })
        .shadow({ radius: 24, color: 'rgba(11,18,32,0.18)', offsetY: 8 })
      }
      .width('100%')
      .height('100%')
      .alignItems(HorizontalAlign.Start)
      .justifyContent(FlexAlign.End)
      .padding({ left: 16, bottom: 120 })
      .backgroundColor('rgba(0,0,0,0.25)')
      .onClick(() => {
        this.showPlusMenu = false;
      })
      .zIndex(70)
    }
  }

  // ==================== 主构建：人格大厅（Bot 界面） 与 对话流（Chat 界面） ====================

  build() {
    Stack() {
      this.ambienceBackground()
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('transparent')

      if (this.screenMode === 'home') {
        // ---------- Bot 人格大厅 ----------
        Column() {
          Row() {
            Blank()
            this.agentPill()
          }
          .width('100%')
          .padding({ top: 16, right: 18 })

          // 吉祥物区（键盘聚焦时缩小上移）
          Column() {
            PinMascot({ botId: this.selectedBotId, dim: 176, bobbing: true, hopTrigger: this.mascotHop })
          }
          .layoutWeight(1)
          .width('100%')
          .justifyContent(FlexAlign.Center)
          .alignItems(HorizontalAlign.Center)
          .scale({
            x: this.composerFocused ? 0.56 : 1,
            y: this.composerFocused ? 0.56 : 1
          })
          .translate({ y: this.composerFocused ? -16 : 0 })
          .animation({ duration: 300, curve: Curve.EaseInOut })
          .onClick(() => {
            this.dismissKeyboard();
            this.dockOpen = false;
          })

          // 问候与台词（键盘升起时淡出收起）
          Column({ space: 10 }) {
            Text(this.theme().hello)
              .fontSize(31)
              .fontWeight(FontWeight.Bold)
              .fontColor('#101625')
              .letterSpacing(-0.6)
              .width('100%')
            Column() {
              RichStickerText({
                text: this.theme().blurb,
                fontSize: 15.5,
                lineHeight: 24,
                fontColor: '#6E7787',
                stickerScale: 1.32
              })
            }
            .width('78%')
            .alignItems(HorizontalAlign.Start)
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)
          .padding({ left: 26, right: 24 })
          .opacity(this.composerFocused ? 0 : 1)
          .height(this.composerFocused ? 0 : 92)
          .animation({ duration: 280, curve: Curve.EaseInOut })

          // 当前 Bot 专属建议胶囊
          if (!this.composerFocused) {
            Scroll() {
              Row({ space: 8 }) {
                ForEach(this.theme().chips, (chip: QuickChip) => {
                  Text(chip.label)
                    .fontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .fontColor('#3A4252')
                    .padding({ left: 14, right: 14, top: 8, bottom: 8 })
                    .backgroundColor('rgba(255,255,255,0.78)')
                    .borderRadius(999)
                    .border({ width: 1, color: 'rgba(255,255,255,0.95)' })
                    .onClick(() => {
                      this.dismissKeyboard();
                      this.send(chip.prompt);
                    })
                }, (chip: QuickChip) => `${this.selectedBotId}_${chip.label}`)
              }
              .padding({ left: 24, right: 24 })
            }
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .width('100%')
            .height(42)
            .margin({ top: 4, bottom: 14 })
          }

          this.composer()

          Text('PinCat keeps your desktop growing · 对话生成动态卡片')
            .fontSize(10.5)
            .fontColor('#B9C1CE')
            .margin({ top: 10, bottom: this.composerFocused ? 8 : 14 })
            .opacity(this.composerFocused ? 0 : 1)
            .height(this.composerFocused ? 0 : 'auto')
        }
        .width('100%')
        .height('100%')
      } else {
        // ---------- Chat 对话流 ----------
        Column() {
          // 玻璃质感导航栏
          Row() {
            this.glassBtn('back')
            Blank()
            Column() {
              PinMascot({ botId: this.selectedBotId, dim: 48, bobbing: false, hopTrigger: this.mascotHop })
            }
            .width(54)
            .height(48)
            .justifyContent(FlexAlign.Center)
            .alignItems(HorizontalAlign.Center)
            .onClick(() => {
              this.dockOpen = !this.dockOpen;
            })
            Blank()
            Row({ space: 9 }) {
              this.glassBtn('plus')
              this.glassBtn('settings')
            }
          }
          .width('100%')
          .height(56)
          .padding({ left: 14, right: 14 })

          List({ space: 16, scroller: this.listScroller }) {
            ForEach(this.bubbles, (item: ChatBubble) => {
              ListItem() {
                this.bubbleRow(item)
              }
            }, (item: ChatBubble) => item.id)

            // Thinking 内容：默认折叠一行（点击展开，展开限最大高度可滚动）
            if (this.streamingThinking.length > 0) {
              ListItem() {
                Column({ space: 4 }) {
                  Row({ space: 6 }) {
                    PulseDot({ color: '#B0A6C8' })
                    Text('Thinking')
                      .fontSize(11)
                      .fontWeight(FontWeight.Medium)
                      .fontColor('#9A8FB5')
                    Blank()
                    Text(this.thinkingExpanded ? '收起' : '展开')
                      .fontSize(10)
                      .fontColor('#B0A6C8')
                  }
                  .width('100%')

                  if (this.thinkingExpanded) {
                    // 展开：限最大高度 160vp，超出可滚动，显示完整思考内容
                    Scroll() {
                      Text(this.streamingThinking)
                        .fontSize(12)
                        .lineHeight(18)
                        .fontColor('#8A93A8')
                        .width('100%')
                    }
                    .width('100%')
                    .constraintSize({ maxHeight: 160 })
                    .scrollBar(BarState.Auto)
                  } else {
                    // 折叠：一行 + 最新片段
                    Text(this.latestThinking())
                      .fontSize(12)
                      .fontColor('#9A93B0')
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                      .width('100%')
                  }
                }
                .width('100%')
                .padding({ left: 10, top: 6, bottom: 6, right: 10 })
                .backgroundColor('rgba(176,166,200,0.08)')
                .borderRadius(10)
                .onClick(() => {
                  this.thinkingExpanded = !this.thinkingExpanded;
                })
              }
            }


            if (this.streamingReply.length > 0) {
              ListItem() {
                Column({ space: 2 }) {
                  RichStickerText({
                    text: this.streamingReply,
                    fontSize: 15.5,
                    lineHeight: 24,
                    fontColor: '#101625',
                    stickerScale: 1.32
                  })
                  if (this.sending) {
                    Row()
                      .width(3)
                      .height(16)
                      .borderRadius(1.5)
                      .backgroundColor(this.cursorBright ? this.theme().accent : 'rgba(160,170,190,0.15)')
                      .margin({ left: 2 })
                  }
                }
                .alignItems(HorizontalAlign.Start)
                .constraintSize({ maxWidth: '90%' })
              }
            }

            // 卡片画布绘制中（卡片像被慢慢画出来）
            if (this.drawingWidget !== null) {
              ListItem() {
                this.drawingCanvas()
              }
            }

            if (this.thinking) {
              ListItem() {
                Row() {
                  Row({ space: 8 }) {
                    PulseDot({ color: this.theme().accent })
                    Text(this.thinkingLabel())
                      .fontSize(13.5)
                      .fontColor('#93A0B4')
                  }
                  Blank()
                  Text('Cancel')
                    .fontSize(12)
                    .fontColor('#9AA3B2')
                    .padding({ left: 10, right: 4, top: 4, bottom: 4 })
                    .onClick(() => this.cancelThinking())
                }
                .width('100%')
                .padding({ left: 2, top: 2 })
              }
            }
          }
          .width('100%')
          .layoutWeight(1)
          .scrollBar(BarState.Off)
          .padding({ left: 16, right: 16, top: 8, bottom: 12 })
          .onClick(() => {
            this.dismissKeyboard();
            if (this.dockOpen) {
              this.dockOpen = false;
            }
          })

          // 对话页建议胶囊（非忙碌且非键盘输入时展示当前 Bot 快捷指令）
          if (!this.sending && !this.composerFocused && this.inputDraft.length === 0) {
            Scroll() {
              Row({ space: 8 }) {
                ForEach(this.theme().chips, (chip: QuickChip) => {
                  Text(chip.label)
                    .fontSize(12.5)
                    .fontWeight(FontWeight.Medium)
                    .fontColor('#4A5261')
                    .padding({ left: 12, right: 12, top: 8, bottom: 8 })
                    .backgroundColor('rgba(243,245,248,0.9)')
                    .borderRadius(999)
                    .border({ width: 1, color: '#EDF0F5' })
                    .onClick(() => {
                      this.dismissKeyboard();
                      this.send(chip.prompt);
                    })
                }, (chip: QuickChip) => `chat_${this.selectedBotId}_${chip.label}`)
              }
              .padding({ left: 16, right: 16 })
            }
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .width('100%')
            .height(38)
            .margin({ bottom: 8 })
          }

          this.composer()
          Row().height(12).width('100%')
        }
        .width('100%')
        .height('100%')
      }

      // 右侧 Bot Dock（两种模式共用；对话页默认收起，点右缘拉手或顶部吉祥物拉出）
      this.personaDock()

      if (this.showSettings) {
        this.settingsOverlay()
      }
      if (this.sheetWidget !== null) {
        this.yourWidgetSheet(this.sheetWidget!)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FFFFFF')
  }
}
