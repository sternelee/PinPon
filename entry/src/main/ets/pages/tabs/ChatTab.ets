import { common } from '@kit.AbilityKit';
import { promptAction } from '@kit.ArkUI';
import { preferences } from '@kit.ArkData';
import { inputMethod } from '@kit.IMEKit';
import { ChatMessage, LlmConfig, OpenAiToolClient } from '../../ai/llm/OpenAiToolClient';
import { PromptContext } from '../../ai/prompt/WidgetPromptAndTools';
import { ToolCallExecutor, PermissionCardData } from '../../ai/tools/ToolCallExecutor';
import { SystemPermissionGateway } from '../../ai/permission/SystemPermissionGateway';
import { WidgetRepository } from '../../widget/data/WidgetRepository';
import { WidgetDsl } from '../../widget/model/WidgetDsl';
import { PinToDesktopButton } from '../../widget/components/PinToDesktopButton';
import { WidgetPreview } from '../../widget/components/WidgetPreview';
import { BOTS, PinTokens, botById } from '../../design/PinTokens';
import { BotCharacter } from '../../design/BotCharacters';
import { ThinkingParticles } from '../../design/ThinkingParticles';
import { SendHorizontalIcon, PlusIcon, MenuIcon, SlidersHorizontalIcon, MicIcon, CloseIcon, SquarePlusIcon, SparklesIcon } from '../../design/AnimatedIcons';
import { MockAgentEngine } from '../../mock/MockAgentEngine';

export class ChatBubble {
  id: string = '';
  role: string = ''; // user | assistant | tool
  text: string = '';
  widget: WidgetDsl | null = null;
  permCard: PermissionCardData | null = null;
}

/**
 * 对话 Tab（参考 SmallWorks 视觉）：
 * - 顶部可滑动 Bot 角色栏（角色名 + Daily habits 副标题）
 * - 对话采用极简纯文本旁白，用户指令是深黑色右对齐胶囊
 * - 卡片生成时整页覆盖点阵粒子 Thinking 动效
 * - 底部白色胶囊输入框 + 黑色胶囊激活态的三段 Tab
 */
@Component
export struct ChatTab {
  @State bubbles: ChatBubble[] = [];
  @State sending: boolean = false;
  @State thinking: boolean = false;
  @State thinkingTool: string = '';
  @State menuTrigger: number = 0;
  @State slidersTrigger: number = 0;
  @State plusTrigger: number = 0;
  @State sendTrigger: number = 0;
  @State streamingReply: string = '';
  @State grantedPerms: string[] = [];
  @State mockMode: boolean = true;
  @State showBotSheet: boolean = false;
  @State showSettings: boolean = false;
  @State selectedBotId: string = 'all'; // all = PinCard 总控，或具体 bot_habit / bot_fitness ...
  @State apiKey: string = '';
  @State baseUrl: string = 'https://api.deepseek.com/v1';
  @State model: string = 'deepseek-chat';
  @State inputDraft: string = '';
  @State sheetWidget: WidgetDsl | null = null;
  @Prop bundleName: string = '';
  @Prop currentTab: number = 0;
  onSwitchTab: (idx: number) => void = () => {};
  onWidgetCreated: (dsl: WidgetDsl) => void = () => {};
  private history: ChatMessage[] = [];
  private focusedWidgetId: string = '';
  private listScroller: ListScroller = new ListScroller();
  // 取消：置 cancelFlag，runMock/runLlm 每步检查后中止，不再 push 气泡
  private cancelRequested: boolean = false;

  aboutToAppear(): void {
    this.pushBubble('assistant',
      'Ask me anything. I can check with your other bots, make a widget, or set up a new bot.', null, null);
    this.loadLlmSettings();
    this.refreshPermissions();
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

  private dismissKeyboard(): void {
    // 1) 清除输入框焦点（让系统彻底结束当前编辑会话并隐藏工具栏）
    try {
      this.getUIContext().getFocusController().clearFocus();
    } catch (e) {
      // ignore
    }
    // 2) 主动停止输入法输入会话
    try {
      inputMethod.getController().stopInputSession().catch(() => {});
    } catch (e) {
      // ignore
    }
  }

  private cancelThinking(): void {
    this.cancelRequested = true;
    this.thinking = false;
    this.streamingReply = '';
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
      return botById('bot_weather'); // 总控紫色软泥角色占位
    }
    return botById(this.selectedBotId);
  }

  private headerTitle(): string {
    if (this.selectedBotId === 'all') {
      return 'PinCat';
    }
    const b = this.activeBotProfile();
    return b.id === 'bot_habit' ? 'Pip' : (b.id === 'bot_fitness' ? 'Milo' : b.name);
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
    this.inputDraft = '';
    this.pushBubble('user', text, null, null);
    this.sending = true;
    this.cancelRequested = false;
    // 延迟 380ms 再切全屏 Thinking 粒子层，给纸飞机起飞/用户胶囊入场上屏留出可见时间
    this.thinking = false;
    setTimeout(() => {
      if (this.sending && !this.cancelRequested) {
        this.thinking = true;
        this.thinkingTool = this.mockMode ? '' : 'reasoning';
      }
    }, 380);

    try {
      if (this.mockMode) {
        await this.runMock(text);
      } else {
        await this.runLlm(text);
      }
    } catch (e) {
      this.thinking = false;
      const msg = (e as Error).message || '请求失败';
      this.pushBubble('assistant', `出了点小状况：${msg}\n检查一下 API Key 和网络，或者切回模拟模式继续体验～`, null, null);
    } finally {
      this.sending = false;
      this.thinking = false;
      this.streamingReply = '';
    }
  }

  private async runMock(text: string): Promise<void> {
    const repo = WidgetRepository.getInstance(this.ctx());
    const widgets = await repo.listWidgets();
    const plan = MockAgentEngine.buildPlan(text, widgets, this.grantedPerms);
    // 参考视频里 thinking 至少 1.2s，保证点阵动效有足够展示时间
    const startAt = Date.now();
    let lastResultWidget: WidgetDsl | null = null;
    let lastPerm: PermissionCardData | null = null;
    let realStatusHint = '';
    for (let i = 0; i < plan.steps.length; i++) {
      const step = plan.steps[i];
      this.thinkingTool = step.toolName;
      await this.sleep(Math.max(700, step.delayMs));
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
    if (elapsed < 2200) {
      await this.sleep(2200 - elapsed);
    }
    if (this.cancelRequested) {
      return;
    }
    this.thinking = false;
    let replyText = plan.reply;
    // 若工具实际执行结果带有真实提醒状态（如代理提醒降级到日历提醒或失败），用真实结果替代模拟话术，避免误导
    if (realStatusHint.indexOf('已生成') >= 0) {
      const sep = realStatusHint.indexOf('，');
      if (sep >= 0) {
        const tail = realStatusHint.substring(sep + 1);
        // 用真实执行结果生成回复
        replyText = `「${lastResultWidget?.title ?? '猫咪喂食'}」做好啦！${tail}。`;
      }
    }
    this.pushBubble('assistant', replyText, lastResultWidget, lastPerm);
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
    const bot = this.activeBotProfile();
    const promptCtx: PromptContext = {
      activeBotName: bot.name,
      activeBotPersona: bot.persona,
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
          // 真正的正文到了才收起 Thinking；reasoning 阶段没有 content，不会走到这里
          this.thinking = false;
          this.streamingReply += delta;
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
          // 打卡只保留文字确认，避免误显 "Make widget" 动作行；生成/微调才给预览入口
          const isCardAction = hint.indexOf('已生成') >= 0 || hint.indexOf('已微调') >= 0;
          this.pushBubble('tool', isCardAction ? hint : '', isCardAction ? w : null, perm);
        }
      }
    });
    if (this.cancelRequested) {
      return;
    }
    const reply = result.finalReply.length > 0 ? result.finalReply
      : (this.streamingReply.length > 0 ? this.streamingReply : 'Happy to! Your idea is ready.');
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

  @Builder
  private topBotBar() {
    Column({ space: 4 }) {
      Row({ space: 14 }) {
        Row() {
          MenuIcon({ color: '#1C1A19', dim: 20, strokeW: 2.2, trigger: this.menuTrigger })
        }
        .width(40)
        .height(40)
        .borderRadius(12)
        .backgroundColor('rgba(255,255,255,0.7)')
        .justifyContent(FlexAlign.Center)
        .onClick(() => {
          this.menuTrigger += 1;
          this.showBotSheet = !this.showBotSheet;
        })
        Blank()
        // 三个可切换的 Bot 图腾
        Row({ space: 12 }) {
          this.miniBotChip('bot_fitness', 'Milo')
          this.miniBotChip('all', 'PinCat')
          this.miniBotChip('bot_habit', 'Pip')
        }
        Blank()
        Row() {
          SlidersHorizontalIcon({
            color: this.mockMode ? '#8E8A86' : '#7C3AED',
            dim: 21,
            strokeW: 2.2,
            trigger: this.slidersTrigger
          })
        }
        .width(40).height(40)
        .justifyContent(FlexAlign.Center)
        .backgroundColor(this.mockMode ? 'rgba(255,255,255,0.7)' : '#F3EEFF')
        .borderRadius(12)
        .onClick(() => {
          this.slidersTrigger += 1;
          this.showSettings = !this.showSettings;
        })
      }
      .width('100%')
      if (this.showSettings) {
        this.settingsPopover()
      }

      if (this.selectedBotId !== 'all') {
        Text(`${this.headerTitle()}  ·  ${this.activeBotProfile().tagline}`)
          .fontSize(12)
          .fontColor(PinTokens.textSecondary)
      }
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 12, bottom: 6 })
  }

  @Builder
  private miniBotChip(botId: string, label: string) {
    Column() {
      BotCharacter({ botId: botId === 'all' ? 'bot_weather' : botId, dim: this.selectedBotId === botId ? 38 : 30 })
      if (this.selectedBotId === botId) {
        Text(label)
          .fontSize(11)
          .fontColor(PinTokens.textPrimary)
          .margin({ top: -2 })
      }
    }
    .opacity(this.selectedBotId === 'all' || this.selectedBotId === botId ? 1 : 0.55)
    .onClick(() => {
      this.selectedBotId = botId;
    })
  }

  @Builder
  private widgetActionRow(w: WidgetDsl) {
    Row({ space: 8 }) {
      SquarePlusIcon({ color: PinTokens.textPrimary, dim: 17, strokeW: 2 })
      Text('Make widget')
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor(PinTokens.textPrimary)
      Text('· ' + w.title)
        .fontSize(13)
        .fontColor(PinTokens.textSecondary)
      Blank()
      Text('›')
        .fontSize(16)
        .fontColor(PinTokens.textTertiary)
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 12, bottom: 12 })
    .backgroundColor(PinTokens.bgCard)
    .borderRadius(14)
    .margin({ top: 4, bottom: 2 })
    .onClick(() => {
      this.sheetWidget = w;
    })
  }

  @Builder
  private yourWidgetSheet(w: WidgetDsl) {
    Stack({ alignContent: Alignment.Bottom }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#33000000')
        .onClick(() => {
          this.sheetWidget = null;
        })
      Column() {
        // 半屏把手
        Row()
          .width(38).height(4).borderRadius(2)
          .backgroundColor('#D6D3D1')
          .margin({ top: 10, bottom: 12 })

        Row() {
          Row({ space: 6 }) {
            SparklesIcon({ color: PinTokens.accent, dim: 16, strokeW: 2 })
            Text('PinCat').fontSize(12).fontWeight(FontWeight.Medium).fontColor(PinTokens.textSecondary)
          }
          Blank()
          Row() {
            CloseIcon({ color: PinTokens.textSecondary, dim: 20, strokeW: 2 })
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
          .fontColor(PinTokens.textPrimary)
          .margin({ top: 6 })
          .width('88%')
        Text('Check your cards any time in PinCat.')
          .fontSize(12)
          .fontColor(PinTokens.textSecondary)
          .margin({ top: 6, bottom: 20 })
          .width('88%')

        // 居中深紫大卡片预览
        Column() {
          WidgetPreview({ dsl: w, compact: false, showPinHint: false })
            .width('72%')
        }
        .id('pincard_sheet_preview')
        .width('100%')
        .alignItems(HorizontalAlign.Center)

        // 轮播圆点
        Row({ space: 5 }) {
          Circle().width(6).height(6).backgroundColor(PinTokens.textPrimary)
          Circle().width(6).height(6).backgroundColor('#D6D3D1')
          Circle().width(6).height(6).backgroundColor('#D6D3D1')
        }
        .margin({ top: 24, bottom: 20 })

        // 截图目标必须是可见组件（不可见时 componentSnapshot.get 报 100001，加桌直接中止）：
        // 把 previewId 直接指向可见大卡片容器，加桌弹窗与缩放动画就用这张真实卡片
        PinToDesktopButton({
          widgetId: w.widgetId,
          widgetSize: w.size,
          bundleName: this.bundleName,
          dsl: w,
          previewId: 'pincard_sheet_preview',
          label: 'Add widget',
          filled: true
        })
          .width('88%')
          .margin({ bottom: 28 })
      }
      .width('100%')
      .backgroundColor(PinTokens.bgPage)
      .borderRadius({ topLeft: 28, topRight: 28 })
      .alignItems(HorizontalAlign.Center)
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  private permissionCardInline(perm: PermissionCardData) {
    Column({ space: 10 }) {
      Row() {
        Text('PinCat wants access').fontSize(15).fontWeight(FontWeight.Medium).fontColor(PinTokens.textPrimary)
        Blank()
        CloseIcon({ color: PinTokens.textSecondary, dim: 18, strokeW: 2 })
          .onClick(() => {
            this.bubbles = this.bubbles.filter((b: ChatBubble) => b.permCard !== perm);
          })
      }
      .width('100%')
      Text(perm.reason).fontSize(14).fontColor(PinTokens.textSecondary)
      Row({ space: 8 }) {
        ForEach(perm.permissions, (p: string) => {
          Text(p === 'health' ? 'Health' : (p === 'calendar' ? 'Calendar' : 'Location'))
            .fontSize(11)
            .padding({ left: 8, right: 8, top: 5, bottom: 5 })
            .backgroundColor(PinTokens.bgWarmSoft)
            .borderRadius(10)
          .fontColor('#1C1A19')
        }, (p: string) => p)
      }
      Button('Connect')
        .fontSize(13)
        .height(30)
        .backgroundColor('#1C1A19')
        .fontColor('#FFFFFF')
        .borderRadius(15)
        .onClick(() => this.grantPermission(perm.permissions))
    }
    .width('100%')
    .padding(14)
    .backgroundColor(PinTokens.bgCard)
    .borderRadius(22)
    .shadow({ radius: 20, color: '#0F000000', offsetX: 0, offsetY: 8 })
    .margin({ top: 10 })
  }

  @Builder
  private bubbleRow(item: ChatBubble) {
    if (item.role === 'user') {
      Row() {
        Blank()
        Text(item.text)
          .fontSize(14)
          .fontColor('#FFFFFF')
          .padding({ left: 15, right: 15, top: 10, bottom: 10 })
          .backgroundColor('#241E24')
          .borderRadius(16)
      }
      .width('100%')
      .padding({ left: 16, right: 16 })
    } else {
      Column({ space: 6 }) {
        if (item.text.length > 0) {
          Text(item.text)
            .fontSize(15)
            .lineHeight(23)
            .fontColor(PinTokens.textPrimary)
            .width('100%')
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
      .padding({ left: 16, right: 16 })
    }
  }

  @Builder
  private botPickerOverlay() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#66000000')
        .onClick(() => {
          this.showBotSheet = false;
        })
      Column({ space: 12 }) {
        Row() {
          Text('切换 Bot')
            .fontSize(17)
            .fontWeight(FontWeight.Bold)
            .fontColor('#1C1A19')
          Blank()
          CloseIcon({ color: '#71717A', dim: 20, strokeW: 2.2 })
        }
        .width('100%')
        .margin({ bottom: 4 })

        Text('不同 Bot 负责不同场景，总控 PinCat 会自动协调。')
          .fontSize(13)
          .fontColor('#71717A')
          .width('100%')
          .margin({ bottom: 6 })

        ForEach(['all', 'bot_habit', 'bot_fitness', 'bot_weather', 'bot_calendar', 'bot_cat'], (id: string) => {
          Row({ space: 12 }) {
            BotCharacter({ botId: id === 'all' ? 'bot_weather' : id, dim: 40 })
            Column({ space: 3 }) {
              Text(id === 'all' ? 'PinCat（总控）' : (id === 'bot_habit' ? 'Pip' : (id === 'bot_fitness' ? 'Milo' : botById(id).name)))
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor('#1C1A19')
              Text(id === 'all' ? '综合协调所有 Bot 与卡片' : botById(id).tagline)
                .fontSize(13)
                .fontColor('#71717A')
            }
            .layoutWeight(1)
            .alignItems(HorizontalAlign.Start)
            if (this.selectedBotId === id) {
              Text('✓')
                .fontSize(16)
                .fontWeight(FontWeight.Bold)
                .fontColor('#7C3AED')
            }
          }
          .width('100%')
          .padding(12)
          .backgroundColor(this.selectedBotId === id ? '#F3EEFF' : '#F8F7F5')
          .borderRadius(16)
          .onClick(() => {
            this.selectedBotId = id;
            this.showBotSheet = false;
          })
        }, (id: string) => id)
      }
      .width('88%')
      .padding(20)
      .backgroundColor('#FFFFFF')
      .borderRadius(26)
      .margin({ left: 22, top: 90 })
      .shadow({ radius: 30, color: '#33000000', offsetY: 10 })
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  private settingsPopover() {
    Column({ space: 8 }) {
      Row() {
        Text('AI 连接').fontSize(14).fontWeight(FontWeight.Medium).fontColor(PinTokens.textPrimary)
        Blank()
        Row({ space: 6 }) {
          Text('模拟').fontSize(13).fontColor(this.mockMode ? PinTokens.textPrimary : PinTokens.textTertiary)
          Toggle({ type: ToggleType.Switch, isOn: !this.mockMode })
            .selectedColor(PinTokens.accent)
            .onChange((on: boolean) => {
              this.mockMode = !on;
              this.saveLlmSettings();
            })
          Text('在线').fontSize(13).fontColor(this.mockMode ? PinTokens.textTertiary : PinTokens.textPrimary)
        }
      }
      .width('100%')
      if (!this.mockMode) {
        Button('使用本机测试模型 (group/auto)')
          .fontSize(11)
          .height(30)
          .width('100%')
          .backgroundColor(PinTokens.accentSoft)
          .fontColor(PinTokens.accent)
          .borderRadius(12)
          .onClick(() => {
            this.baseUrl = 'http://192.168.31.227:3425/v1'; // 局域网调试：本机局域网 IP
            this.model = 'group/auto';
            this.saveLlmSettings();
          })
        TextInput({ text: this.baseUrl, placeholder: 'Base URL（如 http://192.168.31.227:3425/v1）' })
          .fontSize(13)
          .fontColor('#18181B')
          .placeholderColor('#A1A1AA')
          .backgroundColor('#F5F4F0')
          .borderRadius(10)
          .padding({ left: 10, right: 10 })
          .height(36)
          .onChange((v: string) => { this.baseUrl = v; this.saveLlmSettings(); })
        TextInput({ text: this.apiKey, placeholder: 'API Key' })
          .type(InputType.Password)
          .fontSize(13)
          .fontColor('#18181B')
          .placeholderColor('#A1A1AA')
          .backgroundColor('#F5F4F0')
          .borderRadius(10)
          .padding({ left: 10, right: 10 })
          .height(36)
          .onChange((v: string) => { this.apiKey = v; this.saveLlmSettings(); })
        TextInput({ text: this.model, placeholder: 'Model（如 group/auto）' })
          .fontSize(13)
          .fontColor('#18181B')
          .placeholderColor('#A1A1AA')
          .backgroundColor('#F5F4F0')
          .borderRadius(10)
          .padding({ left: 10, right: 10 })
          .height(36)
          .onChange((v: string) => { this.model = v; this.saveLlmSettings(); })
      }
    }
    .width('94%')
    .padding(12)
    .backgroundColor('#FFFFFF')
    .borderRadius(16)
    .shadow({ radius: 20, color: '#14000000', offsetY: 6 })
    .margin({ top: 4, bottom: 4 })
  }

  @Builder
  private bottomBar() {
    Column({ space: 12 }) {
      // 白色胶囊输入框（+ 号、占位文字、麦克风）
      Row({ space: 10 }) {
        PlusIcon({ color: '#8E8A86', dim: 20, strokeW: 2, trigger: this.plusTrigger })
        TextInput({ text: this.inputDraft, placeholder: 'Message PinCat...' })
          .layoutWeight(1)
          .height(38)
          .fontSize(14)
          .fontColor('#1C1A19')
          .placeholderColor('#A1A1AA')
          .backgroundColor('#00000000')
          .padding(0)
          .enterKeyType(EnterKeyType.Send)
          .onChange((v: string) => this.inputDraft = v)
          .onSubmit(() => {
            this.dismissKeyboard();
            this.send(this.inputDraft);
          })
        if (this.inputDraft.trim().length > 0) {
          Row() {
            SendHorizontalIcon({
              color: '#FFFFFF',
              dim: 17,
              strokeW: 2.2,
              trigger: this.sendTrigger
            })
          }
          .width(32)
          .height(32)
          .justifyContent(FlexAlign.Center)
          .borderRadius(16)
          .backgroundColor('#241E24')
          .onClick(() => {
            this.dismissKeyboard();
            this.sendTrigger += 1;
            this.send(this.inputDraft);
          })
        } else {
          MicIcon({ color: '#8E8A86', dim: 20, strokeW: 2 })
        }
      }
      .width('94%')
      .height(52)
      .padding({ left: 14, right: 14 })
        .backgroundColor(PinTokens.bgCard)
      .borderRadius(26)
      .shadow({ radius: 16, color: '#0D000000', offsetX: 0, offsetY: 4 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
    .padding({ top: 6, bottom: 4 })
    .backgroundColor(PinTokens.bgPage)
  }

  build() {
    Stack() {
      Column() {
        this.topBotBar()

        List({ space: 14, scroller: this.listScroller }) {
          ForEach(this.bubbles, (item: ChatBubble) => {
            ListItem() {
              this.bubbleRow(item)
            }
          }, (item: ChatBubble) => item.id)

          if (this.streamingReply.length > 0) {
            ListItem() {
              Text(this.streamingReply).fontSize(15).padding({ left: 16, right: 16 })
              .fontColor('#1C1A19')
            }
          }
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
        .onClick(() => {
          this.dismissKeyboard();
        })

        // 快捷意图胶囊（只展示 3 个动态胶囊，更贴近方案）
        Scroll() {
          Row({ space: 8 }) {
            ForEach(['Make a water tracker widget', '今日喝水卡片', '换个暖橙色'], (chip: string, index: number) => {
              Text(chip)
                .fontSize(13)
                .fontColor('#4B4642')
                .padding({ left: 14, right: 14, top: 9, bottom: 9 })
                .backgroundColor('#FFFFFF')
                .borderRadius(16)
                .border({ width: 1, color: PinTokens.divider })
                .onClick(() => {
                  this.dismissKeyboard();
                  this.send(index === 0 ? '帮我做个喝水卡片，每天8杯' : chip);
                })
            }, (chip: string) => chip)
          }
          .padding({ left: 16, right: 16 })
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .width('100%')

        this.bottomBar()
      }
      .width('100%')
      .height('100%')
      .linearGradient({
        angle: 180,
        colors: [['#F6F1FA', 0.0], ['#FBF9F6', 0.35], ['#FBF9F6', 1.0]]
      })

      // 点阵粒子 Thinking 覆盖层（参考视频：白底 + 中央点阵 + Thinking it through + 左上 Cancel）
      if (this.thinking) {
        Column() {
          Row() {
            Text('←')
              .fontSize(18).fontColor(PinTokens.textPrimary)
              .width(32)
              .onClick(() => this.cancelThinking())
            Text('Cancel').fontSize(13).fontColor(PinTokens.textPrimary)
              .onClick(() => this.cancelThinking())
            Blank()
          }
          .width('100%')
          .padding({ left: 16, top: 14 })

          Blank()
          ThinkingParticles({
            dim: 210,
            label: this.thinkingTool === 'create_widget' ? '正在把想法变成卡片…'
              : (this.thinkingTool === 'update_widget' ? '正在给卡片换个样子…'
              : (this.thinkingTool === 'log_widget_progress' ? '正在记录你的进度…'
              : (this.thinkingTool === 'request_system_permission' ? '正在准备授权…'
              : 'Thinking it through')))
          })
          Blank()
          Blank()
        }
        .width('100%')
        .height('100%')
        .backgroundColor('#FDFCFB')
      }

      if (this.showBotSheet) {
        this.botPickerOverlay()
      }
      if (this.sheetWidget !== null) {
        this.yourWidgetSheet(this.sheetWidget!)
      }
    }
    .width('100%')
    .height('100%')
  }
}
