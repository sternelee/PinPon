import { bundleManager } from '@kit.AbilityKit';
import { WidgetRepository } from '../widget/data/WidgetRepository';
import { WidgetDsl } from '../widget/model/WidgetDsl';
import { MockAgentEngine } from '../mock/MockAgentEngine';
import { ChatTab } from './tabs/ChatTab';
import { CardsTab } from './tabs/CardsTab';
import { RoutinesTab } from './tabs/RoutinesTab';
import { BOTS, PinTokens } from '../design/PinTokens';
import { BotCharacter } from '../design/BotCharacters';
import { MessageCircleIcon, LayoutGridIcon, ClockIcon } from '../design/AnimatedIcons';

/**
 * 主入口：
 * - 首次启动带轻量 Onboarding（欢迎页 + 选 Bot 页，支持跳过）
 * - 主界面 3 Tab：对话 / 卡片 / 例程，底部胶囊导航（选中黑色药丸）
 * - 三个 Tab 并列挂载，用 visibility 切换，避免切 Tab 时销毁重建导致对话历史与 LLM 配置丢失
 */
@Entry
@Component
struct Index {
  @State bundleName: string = '';
  @State currentTab: number = 0;
  private switchTabPoll: number = -1;
  @State onboardStep: number = -1; // -1 = 已完成；0 = 欢迎页；1 = 选 Bot
  @State selectedBotIdx: number = 0;
  @State selectedBotIds: string[] = ['bot_habit'];
  private seeded: boolean = false;
  private chatBackHandler: (() => boolean) | null = null;

  // 系统返回键/侧滑返回：优先交给 ChatTab 逐层关闭键盘、半屏 Sheet、设置面板或返回人格大厅
  onBackPress(): boolean {
    if (this.onboardStep === 1) {
      this.onboardStep = 0;
      return true;
    }
    if (this.onboardStep === 0) {
      this.onboardStep = -1;
      return true;
    }
    if (this.currentTab === 0 && this.chatBackHandler !== null) {
      return this.chatBackHandler();
    }
    return false;
  }

  aboutToAppear(): void {
    this.bundleName = bundleManager.getBundleInfoForSelfSync(
      bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT
    ).name;
    this.seed();
    // 监听来自 Widgets 详情页的「AI 修改」跳转到对话页请求
    this.switchTabPoll = setInterval(() => {
      const target = AppStorage.get<number>('pincard_switch_tab');
      if (target !== undefined && target >= 0 && target !== this.currentTab) {
        this.currentTab = target;
        AppStorage.setOrCreate('pincard_switch_tab', -1);
      }
    }, 300);
  }

  aboutToDisappear(): void {
    if (this.switchTabPoll >= 0) {
      clearInterval(this.switchTabPoll);
      this.switchTabPoll = -1;
    }
  }

  private async seed(): Promise<void> {
    if (this.seeded) {
      return;
    }
    this.seeded = true;
    try {
      const repo = WidgetRepository.getInstance(this.getUIContext().getHostContext()!);
      const existing = await repo.listWidgets();
      if (existing.length === 0) {
        const seeds = MockAgentEngine.seedWidgets();
        for (let i = 0; i < seeds.length; i++) {
          await repo.saveWidget(seeds[i]);
        }
      }
    } catch (e) {
      // 首次初始化失败时静默，用户可在卡片 Tab 重新进入时刷新
    }
  }

  private switchBot(id: string): void {
    const next: string[] = [];
    for (let i = 0; i < this.selectedBotIds.length; i++) {
      if (this.selectedBotIds[i] !== id) {
        next.push(this.selectedBotIds[i]);
      }
    }
    if (next.length === this.selectedBotIds.length) {
      next.push(id);
    }
    this.selectedBotIds = next;
  }

  private isPicked(id: string): boolean {
    return this.selectedBotIds.indexOf(id) >= 0;
  }

  @Builder
  private welcomeScreen() {
    Column() {
      Column() {
        Row({ space: 10 }) {
          this.wallTile('#E11D48', '♥')
          this.wallTile('#6B1148', '4/8')
          this.wallTile('#2563EB', '5.2 km')
        }
        .margin({ top: 64 })
        Row({ space: 10 }) {
          this.wallTile('#0EA5E9', '☂ 22°')
          this.wallTile('#F59E0B', '✦ Pip')
          this.wallTile('#16A34A', '9/10')
        }
        .margin({ top: 12 })
      }
      .width('100%')
      .alignItems(HorizontalAlign.Center)

      Blank()
      Column({ space: 12 }) {
        Text('Welcome to PinCat.')
          .fontSize(21)
          .fontWeight(FontWeight.Bold)
          .fontColor(PinTokens.textPrimary)
        Text('Choose your bots and tell them what to track. They\'ll help you build widgets on your desktop.')
          .fontSize(13)
          .lineHeight(20)
          .fontColor(PinTokens.textSecondary)
          .textAlign(TextAlign.Center)
          .width('80%')
      }
      Blank()
      Button('Continue')
        .width('86%')
        .height(50)
        .fontSize(15)
        .fontColor(PinTokens.textPrimary)
        .backgroundColor('#FFFFFF')
        .borderRadius(26)
        .shadow({ radius: 18, color: '#12000000', offsetY: 6 })
        .margin({ bottom: 44 })
        .onClick(() => {
          this.onboardStep = 1;
        })
    }
    .width('100%')
    .height('100%')
    .linearGradient({ angle: 180, colors: [['#F3F0FA', 0.0], ['#FFF6EF', 1.0]] })
  }

  @Builder
  private wallTile(color: string, label: string) {
    Text(label)
      .fontSize(14)
      .fontWeight(FontWeight.Medium)
      .fontColor('#FFFFFF')
      .textAlign(TextAlign.Center)
      .width(96)
      .height(76)
      .padding({ top: 24 })
      .backgroundColor(color)
      .borderRadius(20)
      .shadow({ radius: 14, color: '#22000000', offsetY: 8 })
  }

  @Builder
  private botSelectScreen() {
    Column() {
      Row() {
        Text('‹')
          .fontSize(26).fontWeight(FontWeight.Lighter).fontColor(PinTokens.textPrimary)
          .width(36)
          .onClick(() => this.onboardStep = 0)
        Blank()
        Text('Skip')
          .fontSize(12).fontColor(PinTokens.textSecondary)
          .onClick(() => {
            this.onboardStep = -1;
            this.currentTab = 0;
          })
      }
      .width('100%')
      .padding({ left: 16, right: 20, top: 14 })

      Column({ space: 6 }) {
        Text(BOTS[this.selectedBotIdx].id === 'bot_habit' ? 'Pip' : (BOTS[this.selectedBotIdx].id === 'bot_fitness' ? 'Milo' : BOTS[this.selectedBotIdx].name))
          .fontSize(42)
          .fontWeight(FontWeight.Bold)
          .fontColor(PinTokens.textPrimary)
          .lineHeight(46)
        Text(BOTS[this.selectedBotIdx].tagline)
          .fontSize(13)
          .fontColor(PinTokens.textSecondary)
      }
      .margin({ top: 24 })

      Blank()

      Text('“' + BOTS[this.selectedBotIdx].quote + '”')
        .fontSize(11)
        .fontColor(PinTokens.textSecondary)
        .padding({ left: 14, right: 14, top: 8, bottom: 8 })
        .backgroundColor('#CCFFFFFF')
        .borderRadius(16)

      Blank()

      BotCharacter({ botId: BOTS[this.selectedBotIdx].id, dim: 160 })

      Blank()

      Text(this.isPicked(BOTS[this.selectedBotIdx].id) ? '✓ Added' : '+ Add ' + BOTS[this.selectedBotIdx].name)
        .fontSize(13)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.isPicked(BOTS[this.selectedBotIdx].id) ? PinTokens.textPrimary : PinTokens.textSecondary)
        .padding({ left: 22, right: 22, top: 11, bottom: 11 })
        .backgroundColor(this.isPicked(BOTS[this.selectedBotIdx].id) ? '#EAE5DF' : '#E2DED8')
        .borderRadius(22)
        .onClick(() => this.switchBot(BOTS[this.selectedBotIdx].id))

      Text('Tap a bot to meet them. Pick as many as you like.')
        .fontSize(11)
        .fontColor(PinTokens.textSecondary)
        .margin({ top: 28, bottom: 12 })

      Row({ space: 16 }) {
        ForEach([0, 1, 2, 3], (idx: number) => {
          Column() {
            BotCharacter({ botId: BOTS[idx].id, dim: 34 })
          }
          .width(44)
          .height(44)
          .justifyContent(FlexAlign.Center)
          .borderRadius(22)
          .border({ width: this.selectedBotIdx === idx ? 2 : 0, color: PinTokens.textPrimary })
          .backgroundColor(this.selectedBotIdx === idx ? '#FFFFFF' : '#00000000')
          .onClick(() => {
            this.selectedBotIdx = idx;
          })
        }, (idx: number) => `${idx}`)
      }
      .margin({ bottom: 22 })

      Button('Done')
        .width('86%')
        .height(52)
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor('#FFFFFF')
        .backgroundColor('#241E24')
        .borderRadius(28)
        .margin({ bottom: 34 })
        .onClick(() => {
          this.onboardStep = -1;
          this.currentTab = 0;
        })
    }
    .width('100%')
    .height('100%')
    .linearGradient({
      angle: 180,
      colors: [[BOTS[this.selectedBotIdx].bgTop, 0.0], [BOTS[this.selectedBotIdx].bgBottom, 0.85], ['#FFFFFF', 1.0]]
    })
  }

  build() {
    Stack() {
      if (this.onboardStep === 0) {
        this.welcomeScreen()
      } else if (this.onboardStep === 1) {
        this.botSelectScreen()
      } else {
        Column() {
          Stack() {
            // 三个 Tab 并列挂载，visibility 切换：切 Tab 不销毁组件，保住对话历史与 LLM 配置
            Column() {
              ChatTab({
                bundleName: this.bundleName,
                currentTab: this.currentTab,
                onSwitchTab: (idx: number) => {
                  this.currentTab = idx;
                },
                registerBackHandler: (handler: () => boolean) => {
                  this.chatBackHandler = handler;
                }
              })
            }
            .width('100%')
            .height('100%')
            .visibility(this.currentTab === 0 ? Visibility.Visible : Visibility.None)

            Column() {
              CardsTab({ bundleName: this.bundleName, active: this.currentTab === 1 })
            }
            .width('100%')
            .height('100%')
            .visibility(this.currentTab === 1 ? Visibility.Visible : Visibility.None)

            Column() {
              RoutinesTab()
            }
            .width('100%')
            .height('100%')
            .visibility(this.currentTab === 2 ? Visibility.Visible : Visibility.None)
          }
          .width('100%')
          .layoutWeight(1)

          // 三段胶囊 Tab 轨道（animateicons 动效图标 + 文字，点击触发对应动效）
          Row({ space: 4 }) {
            this.segmentItem(0, 'Chat')
            this.segmentItem(1, 'Widgets')
            this.segmentItem(2, 'Routines')
          }
          .width('92%')
          .height(50)
          .padding(4)
          .backgroundColor('#F2F4F7')
          .borderRadius(22)
          .margin({ bottom: 14 })
        }
        .width('100%')
        .height('100%')
        .backgroundColor('#FFFFFF')
      }
    }
    .width('100%')
    .height('100%')
  }

  @State tabTriggers: number[] = [0, 0, 0];

  @Builder
  private segmentItem(index: number, label: string) {
    Row({ space: 6 }) {
      if (index === 0) {
        MessageCircleIcon({ color: this.currentTab === index ? '#FFFFFF' : '#8E8A86', dim: 17, strokeW: 2.2, trigger: this.tabTriggers[0] })
      } else if (index === 1) {
        LayoutGridIcon({ color: this.currentTab === index ? '#FFFFFF' : '#8E8A86', dim: 16, strokeW: 2, trigger: this.tabTriggers[1] })
      } else {
        ClockIcon({ color: this.currentTab === index ? '#FFFFFF' : '#8E8A86', dim: 17, strokeW: 2.2, trigger: this.tabTriggers[2] })
      }
      Text(label)
        .fontSize(13)
        .fontColor(this.currentTab === index ? '#FFFFFF' : '#8E8A86')
        .fontWeight(this.currentTab === index ? FontWeight.Medium : FontWeight.Normal)
        .textAlign(TextAlign.Center)
        .lineHeight(18)
    }
    .justifyContent(FlexAlign.Center)
    .alignItems(VerticalAlign.Center)
    .layoutWeight(1)
    .height('100%')
    .backgroundColor(this.currentTab === index ? '#101625' : '#00000000')
    .borderRadius(20)
    .onClick(() => {
      const next = this.tabTriggers.slice();
      next[index] += 1;
      this.tabTriggers = next;
      this.currentTab = index;
    })
  }
}
