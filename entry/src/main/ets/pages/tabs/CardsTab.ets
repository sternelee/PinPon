import { common } from '@kit.AbilityKit';
import { SystemPermissionGateway } from '../../ai/permission/SystemPermissionGateway';
import { pickPhotoUri, createFrameWithPhoto } from '../../widget/data/PhotoFrameService';
import { Transitions, AnimPreset } from '../../design/AnimTokens';
import { promptAction } from '@kit.ArkUI';
import { formBindingData, formProvider } from '@kit.FormKit';
import { WidgetDsl, createDefaultWidget, WidgetPatch, WidgetTemplate } from '../../widget/model/WidgetDsl';
import { WidgetRepository } from '../../widget/data/WidgetRepository';
import { WidgetPreview } from '../../widget/components/WidgetPreview';
import { PinToDesktopButton } from '../../widget/components/PinToDesktopButton';
import { JournalPushButton } from '../../widget/components/JournalPushButton';
import { toBindingPayload, buildFormBinding } from '../../widget/sdui/ThemePalette';
import { PinTokens } from '../../design/PinTokens';
import { BotCharacter } from '../../design/BotCharacters';
import {
  ArrowLeftIcon, PlusIcon, PencilIcon, BotIcon, SquarePlusIcon, EllipsisIcon
} from '../../design/AnimatedIcons';

export class CardListItem {
  key: string = '';
  dsl: WidgetDsl | null = null;
  onScreen: boolean = false;
}

/**
 * Widgets Tab：全部使用 animateicons 矢量动效图标（无 emoji / 无字符图标）。
 * 详情页支持真实操作：+1、Edit 微调（换色/改目标）、Link bot 换绑 Bot、Home Screen 一键加桌、··· 重置进度。
 */
@Component
export struct CardsTab {
  @State items: CardListItem[] = [];
  @State selected: WidgetDsl | null = null;
  @State plusTrigger: number = 0;
  @State editTrigger: number = 0;
  @State botTrigger: number = 0;
  @State moreTrigger: number = 0;
  @State homeTrigger: number = 0;
  @State showEditPopup: boolean = false;
  private listEntered: boolean = false;
  @State previewSize: string = '2x2';
  @State confirmDelete: boolean = false;
  @State showBotPopup: boolean = false;
  @State showHomePopup: boolean = false;
  @State homeSc: number = 1;
  @State homeRot: number = 0;
  @Prop bundleName: string = '';
  @Prop @Watch('onActiveChange') active: boolean = false;
  private reloading: boolean = false;
  private version: number = 0;

  aboutToAppear(): void {
    this.ensureTemplateDemos();
  }

  /** 组件树 DSL 演示：通勤卡（电车跑动 + 到站信息 + 带伞按钮） */
  private demoCustomSpecJson(): string {
    return '{"title":"通勤","bg":["#3A9BE8","#6FB8F0"],"children":[{"type":"row","gap":12,"children":[{"type":"sticker","sticker":"train","dim":72,"motion":"slide_loop"},{"type":"column","gap":4,"children":[{"type":"text","text":"2 站后到达","size":18,"weight":"bold","color":"#FFFFFF"},{"type":"text","text":"08:02 发车 · 2 号站台","size":12,"color":"#CFE6FF"}]}]},{"type":"spacer"},{"type":"row","gap":8,"children":[{"type":"sticker","sticker":"umbrella","dim":28,"motion":"float_loop"},{"type":"text","text":"今天有雨，记得带伞","size":13,"color":"#FFFFFF"}]},{"type":"row","gap":8,"children":[{"type":"button","text":"已上车","bg":"#1E6FD0","color":"#FFFFFF","action":"increment"},{"type":"button","text":"带伞了","bg":"#34A853","color":"#FFFFFF","action":"increment"}]}]}';
  }

  /** 新模板演示卡（awe0_io 风格）：不存在时插入，方便直接看到新模板效果 */
  private async ensureTemplateDemos(): Promise<void> {
    const repo = WidgetRepository.getInstance(this.ctx());
    const demoIds: string[] = ['demo_umbrella', 'demo_queue', 'demo_bath', 'demo_store', 'demo_laundry', 'demo_lamp', 'demo_train', 'demo_custom', 'demo_schedule', 'demo_steps', 'demo_brief'];
    const demoTemplates: WidgetTemplate[] = ['umbrella_weather', 'queue_number', 'bath_temp', 'store_receipt', 'laundry_timer', 'night_light', 'train_arrival', 'custom_card', 'daily_schedule', 'daily_steps', 'daily_brief'];
    for (let i = 0; i < demoIds.length; i++) {
      const existing = await repo.getWidget(demoIds[i]);
      if (existing === null) {
        const dsl = createDefaultWidget(demoIds[i], demoTemplates[i]);
        if (demoIds[i] === 'demo_custom') {
          dsl.data.customSpecJson = this.demoCustomSpecJson();
        }
        if (demoIds[i] === 'demo_schedule') {
          dsl.data.source = 'calendar_next';
        }
        if (demoIds[i] === 'demo_steps') {
          dsl.data.source = 'health_steps';
          dsl.data.target = 8000;
        }
        if (demoIds[i] === 'demo_brief') {
          dsl.data.source = 'daily_brief';
        }
        await repo.saveWidget(dsl);
      } else {
        // 旧版本创建的演示卡可能 title 为空或缺 particleType，补齐
        let needSave = false;
        if (existing!.title.length === 0) {
          const fresh = createDefaultWidget(demoIds[i], demoTemplates[i]);
          existing!.title = fresh.title;
          needSave = true;
        }
        if (demoIds[i] === 'demo_lamp' && existing!.data.particleType === 'none') {
          existing!.data.particleType = 'stars';
          needSave = true;
        }
        if (demoIds[i] === 'demo_umbrella' && existing!.data.particleType === 'none') {
          existing!.data.particleType = 'rain';
          needSave = true;
        }
        if (needSave) {
          await repo.saveWidget(existing!);
        }
      }
      if (demoIds[i] === 'demo_custom' && existing!.data.customSpecJson.length === 0) {
        // 旧版本 demo_custom 没存上 spec，补齐
        existing!.data.customSpecJson = this.demoCustomSpecJson();
        await repo.saveWidget(existing!);
      }
    }
    // 天气/日报需要定位权限：先检查，未授予则申请一次（仅首次）
    try {
      const granted = await SystemPermissionGateway.checkGranted(this.ctx(), ['location']);
      if (granted.indexOf('location') < 0) {
        await SystemPermissionGateway.requestFromUser(this.ctx() as common.UIAbilityContext, ['location']);
      }
    } catch (e) {
      // 权限申请失败不阻断，天气会走兜底
    }
    // 数据卡创建后立即采集一次真实设备数据（日程/步数）
    await repo.refreshWidgetData('demo_schedule');
    await repo.refreshWidgetData('demo_steps');
    await repo.refreshWidgetData('demo_brief');
    this.reload();
  }

  private onActiveChange(): void {
    if (this.active) {
        this.reload();
    }
  }

  private ctx(): common.Context {
    return this.getUIContext().getHostContext() as common.Context;
  }

  private async reload(): Promise<void> {
    if (this.reloading) {
      return;
    }
    this.reloading = true;
    try {
      const repo = WidgetRepository.getInstance(this.ctx());
      const list = await repo.listWidgets();
      const onScreenIds = await repo.listOnScreenIds();
      const items: CardListItem[] = [];
      for (let i = 0; i < list.length; i++) {
        const it = new CardListItem();
        this.version += 1;
        it.key = `${list[i].widgetId}_${this.version}`;
        it.dsl = list[i];
        it.onScreen = onScreenIds.indexOf(list[i].widgetId) >= 0;
        items.push(it);
      }
      items.sort((a: CardListItem, b: CardListItem) => (b.onScreen ? 1 : 0) - (a.onScreen ? 1 : 0));
      this.items = items;
      if (this.selected !== null) {
        for (let i = 0; i < items.length; i++) {
          if (items[i].dsl?.widgetId === this.selected!.widgetId) {
            this.selected = items[i].dsl;
          }
        }
      }
    } catch (e) {
      // ignore
    } finally {
      this.reloading = false;
    }
  }

  /** 更新卡片后同步推送到已上屏的所有桌面实例 */
  private async persistAndSync(updated: WidgetDsl, hint: string): Promise<void> {
    const repo = WidgetRepository.getInstance(this.ctx());
    await repo.saveWidget(updated);
    const ids = await repo.getBoundFormIds(updated.widgetId);
    const binding = buildFormBinding(updated);
    for (let i = 0; i < ids.length; i++) {
      try {
        await formProvider.updateForm(ids[i], binding);
      } catch (e) {
        // ignore
      }
    }
    this.selected = updated;
    await this.reload();
    promptAction.showToast({ message: hint });
  }

  private async addOne(w: WidgetDsl): Promise<void> {
    this.plusTrigger += 1;
    const repo = WidgetRepository.getInstance(this.ctx());
    const updated = await repo.logProgress(w.widgetId, 'increment', 1);
    if (updated !== null) {
      this.selected = updated;
      await this.reload();
    }
  }

  private async applyJournalStyle(): Promise<void> {
    if (this.selected === null) {
      return;
    }
    const repo = WidgetRepository.getInstance(this.ctx());
    const updated = await repo.convertToJournal(this.selected.widgetId);
    if (updated !== null) {
      await this.persistAndSync(updated, '已切换为手帐便签样式 ✨');
    }
  }

  private async applyThemePreset(preset: string): Promise<void> {
    if (this.selected === null) {
      return;
    }
    const repo = WidgetRepository.getInstance(this.ctx());
    const updated = await repo.applyPatch(this.selected.widgetId, { preset: preset } as WidgetPatch);
    if (updated !== null) {
      await this.persistAndSync(updated, '已切换配色');
    }
  }

  private async applyTargetDelta(delta: number): Promise<void> {
    if (this.selected === null) {
      return;
    }
    const repo = WidgetRepository.getInstance(this.ctx());
    const newTarget = Math.max(1, this.selected.data.target + delta);
    const updated = await repo.applyPatch(this.selected.widgetId, { target: newTarget } as WidgetPatch);
    if (updated !== null) {
      await this.persistAndSync(updated, `目标已改为 ${newTarget}`);
    }
  }

  private async applyBot(botId: string, botName: string): Promise<void> {
    if (this.selected === null) {
      return;
    }
    const updated: WidgetDsl = JSON.parse(JSON.stringify(this.selected)) as WidgetDsl;
    updated.botId = botId;
    await this.persistAndSync(updated, `已关联到 ${botName}`);
  }

  /** 删除当前选中卡片（含桌面映射），返回列表并刷新 */
  private async deleteSelected(): Promise<void> {
    if (this.selected === null) {
      return;
    }
    const repo = WidgetRepository.getInstance(this.ctx());
    await repo.deleteWidget(this.selected.widgetId);
    this.selected = null;
    this.confirmDelete = false;
    await this.reload();
  }

  /** 跳转到对话页，让 AI 二次修改这张卡片（通过 AppStorage 共享聚焦 ID） */
  private editWithAI(): void {
    if (this.selected === null) {
      return;
    }
    AppStorage.setOrCreate('pincard_ai_edit_widget', this.selected.widgetId);
    AppStorage.setOrCreate('pincard_ai_edit_title', this.selected.title);
    AppStorage.setOrCreate('pincard_switch_tab', 0);
  }

  /** +相框：选图直接建卡（默认拍立得），样式在编辑里改 */
  private async createPhotoFrame(): Promise<void> {
    const uri = await pickPhotoUri(this.ctx() as common.UIAbilityContext);
    if (uri.length > 0) {
      const id = await createFrameWithPhoto(this.ctx() as common.UIAbilityContext, uri, 'polaroid');
      if (id.length > 0) {
        await this.reload();
      }
    }
  }

  /** 相框编辑：切换样式（拍立得/海报/台历） */
  private async updateFrameStyle(frame: string): Promise<void> {
    if (this.selected === null) { return; }
    const repo = WidgetRepository.getInstance(this.ctx());
    const w = this.cloneWidget(this.selected);
    w.data.photoFrame = frame;
    w.title = frame === 'poster' ? '照片海报' : (frame === 'desk_calendar' ? '照片台历' : '照片相框');
    await repo.saveWidget(w);
    this.selected = w;
  }

  /** 深拷贝卡片（ArkUI @Prop 只认引用变化，改字段后必须换新对象才刷新） */
  private cloneWidget(w: WidgetDsl): WidgetDsl {
    return JSON.parse(JSON.stringify(w)) as WidgetDsl;
  }

  /** 相框编辑：调整图片缩放 */
  private async updateImageZoom(zoom: number): Promise<void> {
    if (this.selected === null) { return; }
    const repo = WidgetRepository.getInstance(this.ctx());
    const w = this.cloneWidget(this.selected);
    w.data.imageZoom = zoom;
    console.info('[PinCat] updateImageZoom zoom=' + zoom);
    await repo.saveWidget(w);
    this.selected = w;
  }

  /** 相框编辑：切换裁剪模式 */
  private async updateImageFit(fit: string): Promise<void> {
    if (this.selected === null) { return; }
    const repo = WidgetRepository.getInstance(this.ctx());
    const w = this.cloneWidget(this.selected);
    w.data.imageFit = fit;
    console.info('[PinCat] updateImageFit fit=' + fit);
    await repo.saveWidget(w);
    this.selected = w;
  }

  /** 相框编辑：重新选图 */
  private async repickPhoto(): Promise<void> {
    if (this.selected === null) { return; }
    const uri = await pickPhotoUri(this.ctx() as common.UIAbilityContext);
    if (uri.length > 0) {
      const repo = WidgetRepository.getInstance(this.ctx());
      const w = this.cloneWidget(this.selected);
      w.data.photoUri = uri;
      await repo.saveWidget(w);
      this.selected = null;
      this.selected = w;
    }
  }

  private async resetProgress(): Promise<void> {
    if (this.selected === null) {
      return;
    }
    const repo = WidgetRepository.getInstance(this.ctx());
    const updated = await repo.logProgress(this.selected.widgetId, 'set', 0);
    if (updated !== null) {
      await this.persistAndSync(updated, '进度已清零');
    }
  }

  @Builder
  private tile(item: CardListItem) {
    Column({ space: 8 }) {
      WidgetPreview({ dsl: item.dsl, compact: true, showPinHint: false, forceSquare: true })
      Row({ space: 6 }) {
        Circle({ width: 6, height: 6 })
          .fill(item.onScreen ? '#22C55E' : '#D6D3D1')
        Text(item.onScreen ? '已上屏' : '草稿')
          .fontSize(12)
          .fontColor(item.onScreen ? PinTokens.success : PinTokens.textTertiary)
        Blank()
        Text(item.dsl!.size)
          .fontSize(12)
          .fontColor(PinTokens.textTertiary)
      }
      .width('100%')
      .padding({ left: 4, right: 4 })
    }
    .width('100%')
    .onClick(() => {
      this.selected = item.dsl;
    })
  }

  @Builder
  private detailPage(w: WidgetDsl) {
    Stack({ alignContent: Alignment.Bottom }) {
      Column() {
        // 顶部导航：左箭头 / 标题 / Bot 角色 / 更多三点
        Row({ space: 8 }) {
          Row() {
            ArrowLeftIcon({ color: PinTokens.textPrimary, dim: 24, strokeW: 2.2 })
          }
          .width(40).height(40)
          .justifyContent(FlexAlign.Center)
          .onClick(() => {
            this.selected = null;
          })

          Text(this.selected!.title)
            .fontSize(16)
            .fontWeight(FontWeight.Medium)
            .fontColor(PinTokens.textPrimary)
          Blank()

          Row() {
            BotCharacter({ botId: this.selected!.botId, dim: 30 })
          }
          .width(36).height(36)
          .justifyContent(FlexAlign.Center)
          .onTouch((event: TouchEvent) => {
            if (event.type === TouchType.Down) {
              this.botTrigger += 1;
            }
          })

          Row() {
            EllipsisIcon({ color: PinTokens.textSecondary, dim: 22, strokeW: 2, trigger: this.moreTrigger })
          }
          .width(40).height(40)
          .justifyContent(FlexAlign.Center)
          .bindMenu(this.moreMenu(this.selected!))
          .onTouch((event: TouchEvent) => {
            if (event.type === TouchType.Down) {
              this.moreTrigger += 1;
            }
          })
        }
        .width('100%')
        .padding({ left: 12, right: 14, top: 12, bottom: 6 })

        // 尺寸切换 Tab（2x2 / 2x4 双尺寸预览）
        Row({ space: 0 }) {
          Row() {
            Text('2x2')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.previewSize === '2x2' ? '#2F2A25' : '#8B8478')
          }
          .padding({ left: 20, right: 20, top: 8, bottom: 8 })
          .backgroundColor(this.previewSize === '2x2' ? '#FFFFFF' : 'transparent')
          .borderRadius(16)
          .onClick(() => {
            this.previewSize = '2x2';
          })
          Row() {
            Text('2x4')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.previewSize === '2x4' ? '#2F2A25' : '#8B8478')
          }
          .padding({ left: 20, right: 20, top: 8, bottom: 8 })
          .backgroundColor(this.previewSize === '2x4' ? '#FFFFFF' : 'transparent')
          .borderRadius(16)
          .onClick(() => {
            this.previewSize = '2x4';
          })
        }
        .backgroundColor('#F0EBE3')
        .borderRadius(20)
        .margin({ bottom: 8 })

        // 居中大卡片 + + Add 1（按选中尺寸渲染）
        Column({ space: 22 }) {
          Column() {
            WidgetPreview({ dsl: this.selected!, compact: false, showPinHint: false, forceSquare: this.previewSize === '2x2', previewSize: this.previewSize })
          }
          .id('pincard_detail_preview')
          .width(this.selected!.template === 'journal_sticker' ? '88%' : '72%')

          Row({ space: 8 }) {
            PlusIcon({ color: PinTokens.textPrimary, dim: 18, strokeW: 2.2, trigger: this.plusTrigger })
            Text('Add 1').fontSize(14).fontColor(PinTokens.textPrimary).fontWeight(FontWeight.Medium)
          }
          .padding({ left: 22, right: 22, top: 12, bottom: 12 })
          .backgroundColor('#FFFFFF')
          .borderRadius(22)
          .shadow({ radius: 18, color: '#14000000', offsetX: 0, offsetY: 6 })
          .onClick(() => this.addOne(w))
        }
        .alignItems(HorizontalAlign.Center)
        .justifyContent(FlexAlign.Center)
        .layoutWeight(1)
        .width('100%')

        // 底部三动作：受控 onClick 播动效 + 白色气泡菜单（不被系统 bindMenu 冲掉动画）
        Row() {
          Column({ space: 6 }) {
            PencilIcon({ color: PinTokens.textPrimary, dim: 20, strokeW: 2, trigger: this.editTrigger })
            Text('Edit').fontSize(12).fontColor(PinTokens.textSecondary)
          }
          .layoutWeight(1)
          .height(52)
          .justifyContent(FlexAlign.Center)
          .onClick(() => {
            this.editTrigger += 1;
            this.showBotPopup = false;
            this.showEditPopup = !this.showEditPopup;
          })

          Column({ space: 6 }) {
            BotIcon({ color: PinTokens.textPrimary, dim: 20, strokeW: 2, trigger: this.botTrigger })
            Text('Link bot').fontSize(12).fontColor(PinTokens.textSecondary)
          }
          .layoutWeight(1)
          .height(52)
          .justifyContent(FlexAlign.Center)
          .onClick(() => {
            this.botTrigger += 1;
            this.showEditPopup = false;
            this.showBotPopup = !this.showBotPopup;
          })

          Column({ space: 6 }) {
            SquarePlusIcon({ color: PinTokens.actionBlue, dim: 20, strokeW: 2, trigger: this.homeTrigger })
            Text('Home Screen').fontSize(12).fontColor(PinTokens.actionBlue)
          }
          .layoutWeight(1)
          .height(52)
          .justifyContent(FlexAlign.Center)
          .onClick(() => {
            
            this.homeTrigger += 1;
            this.showEditPopup = false;
            this.showBotPopup = false;
            this.showHomePopup = !this.showHomePopup;
          })
        }
        .width('100%')
        .padding({ bottom: 30, top: 8 })
      }
      .width('100%')
      .height('100%')
      .backgroundColor(PinTokens.bgPage)
      .transition(Transitions.pageFromRight())

      // 自绘气泡菜单：遮罩与菜单卡片是兄弟节点（避免父子 onClick 互相抢占）
      // 删除确认弹窗
      if (this.confirmDelete) {
        Column() {
          Column({ space: 16 }) {
            Text('删除这张卡片？')
              .fontSize(16)
              .fontWeight(FontWeight.Medium)
              .fontColor(PinTokens.textPrimary)
            Text('将同时移除桌面映射，操作不可撤销')
              .fontSize(12)
              .fontColor(PinTokens.textSecondary)
            Row({ space: 12 }) {
              Text('取消')
                .fontSize(14)
                .fontColor(PinTokens.textSecondary)
                .padding({ left: 20, right: 20, top: 8, bottom: 8 })
                .onClick(() => {
                  this.confirmDelete = false;
                })
              Text('删除')
                .fontSize(14)
                .fontColor('#FFFFFF')
                .backgroundColor('#E8623A')
                .borderRadius(16)
                .padding({ left: 20, right: 20, top: 8, bottom: 8 })
                .onClick(() => {
                  this.deleteSelected();
                })
            }
          }
          .padding(24)
          .backgroundColor('#FFFFFF')
          .borderRadius(20)
          .shadow({ radius: 24, color: 'rgba(0,0,0,0.18)', offsetX: 0, offsetY: 8 })
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)
        .backgroundColor('rgba(0,0,0,0.35)')
        .onClick(() => {
          this.confirmDelete = false;
        })
      }

      if (this.showEditPopup || this.showBotPopup || this.showHomePopup) {
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor('#0A000000')
          .onClick(() => {
            this.showEditPopup = false;
            this.showBotPopup = false;
            this.showHomePopup = false;
          })

        Column() {
          Column() {
            if (this.showEditPopup && this.selected !== null && this.selected.template === 'photo_frame') {
              // 相框卡专属：图片缩放 / 裁剪模式 / 换样式 / 重新选图
              Text('图片调整').fontSize(14).fontWeight(FontWeight.Medium).fontColor(PinTokens.textPrimary)
                .width('100%').padding({ bottom: 8 })
              // 缩放滑杆
              Row({ space: 10 }) {
                Text('缩放').fontSize(12).fontColor(PinTokens.textSecondary)
                Slider({ value: this.selected.data.imageZoom * 100, min: 60, max: 200, step: 10 })
                  .layoutWeight(1)
                  .onChange((v: number) => {
                    this.updateImageZoom(v / 100);
                  })
                Text(`${Math.round(this.selected.data.imageZoom * 100)}%`).fontSize(12).fontColor(PinTokens.textSecondary)
              }
              .width('100%')
              // 裁剪模式
              Row({ space: 12 }) {
                Text('裁剪').fontSize(12).fontColor(PinTokens.textSecondary)
                ForEach([['cover', '填满'], ['contain', '完整']], (opt: string[]) => {
                  Text(opt[1])
                    .fontSize(12)
                    .fontColor(this.selected!.data.imageFit === opt[0] ? '#FFFFFF' : PinTokens.textSecondary)
                    .backgroundColor(this.selected!.data.imageFit === opt[0] ? PinTokens.actionBlue : '#F0F2F7')
                    .borderRadius(10)
                    .padding({ left: 12, right: 12, top: 5, bottom: 5 })
                    .onClick(() => {
                      this.updateImageFit(opt[0]);
                    })
                }, (opt: string[]) => opt[0])
                Blank()
                Text('重新选图')
                  .fontSize(12)
                  .fontColor(PinTokens.actionBlue)
                  .onClick(() => {
                    this.repickPhoto();
                  })
              }
              .width('100%')
              .margin({ top: 8, bottom: 8 })
              // 相框样式切换
              Row({ space: 10 }) {
                Text('样式').fontSize(12).fontColor(PinTokens.textSecondary)
                ForEach([['polaroid', '拍立得'], ['poster', '海报'], ['desk_calendar', '台历']], (opt: string[]) => {
                  Text(opt[1])
                    .fontSize(12)
                    .fontColor(this.selected!.data.photoFrame === opt[0] ? '#FFFFFF' : PinTokens.textSecondary)
                    .backgroundColor(this.selected!.data.photoFrame === opt[0] ? '#8F6A42' : '#F5F1E6')
                    .borderRadius(10)
                    .padding({ left: 12, right: 12, top: 5, bottom: 5 })
                    .onClick(() => {
                      this.updateFrameStyle(opt[0]);
                    })
                }, (opt: string[]) => opt[0])
              }
              .width('100%')
              .margin({ bottom: 8 })
            }

            if (this.showEditPopup) {
              Text('快速微调').fontSize(14).fontWeight(FontWeight.Medium).fontColor(PinTokens.textPrimary)
                .width('100%').padding({ bottom: 8 })
              ForEach(['手帐便签样式', '目标 + 5', '目标 - 5', '配色：暖橙玻璃', '配色：深邃午夜蓝', '配色：森林绿', '配色：奶油白', '配色：深紫渐变'], (label: string) => {
                Text(label)
                  .fontSize(14).fontColor(PinTokens.textPrimary).width('100%')
                  .padding({ top: 9, bottom: 9, left: 4, right: 4 })
                  .onClick(() => {
                    if (label === '手帐便签样式') this.applyJournalStyle();
                    else if (label === '目标 + 5') this.applyTargetDelta(5);
                    else if (label === '目标 - 5') this.applyTargetDelta(-5);
                    else if (label.indexOf('暖橙') >= 0) this.applyThemePreset('warm_orange');
                    else if (label.indexOf('午夜') >= 0) this.applyThemePreset('midnight_blue');
                    else if (label.indexOf('森林') >= 0) this.applyThemePreset('forest_green');
                    else if (label.indexOf('奶油') >= 0) this.applyThemePreset('cream_white');
                    else this.applyThemePreset('plum_glass');
                    this.showEditPopup = false;
                  })
              }, (label: string) => label)
            } else if (this.showBotPopup) {
              Text('关联到 Bot').fontSize(14).fontWeight(FontWeight.Medium).fontColor(PinTokens.textPrimary)
                .width('100%').padding({ bottom: 8 })
              ForEach(['滴答（习惯 Bot）', '迈步（运动 Bot）', '晴雨（通勤 Bot）', '日程（效率 Bot）', '喵呜（猫咪 Bot）'], (label: string) => {
                Text(label)
                  .fontSize(14).fontColor(PinTokens.textPrimary).width('100%')
                  .padding({ top: 9, bottom: 9, left: 4, right: 4 })
                  .onClick(() => {
                    const mapIds = ['bot_habit', 'bot_fitness', 'bot_weather', 'bot_calendar', 'bot_cat'];
                    const labels = ['滴答（习惯 Bot）', '迈步（运动 Bot）', '晴雨（通勤 Bot）', '日程（效率 Bot）', '喵呜（猫咪 Bot）'];
                    const idx = labels.indexOf(label);
                    this.applyBot(mapIds[idx], label.split('（')[0]);
                    this.showBotPopup = false;
                  })
              }, (label: string) => label)
            } else if (this.showHomePopup) {
              Text('添加到桌面').fontSize(13).fontWeight(FontWeight.Medium).fontColor(PinTokens.textPrimary)
                .margin({ bottom: 8 })
              Column({ space: 8 }) {
                if (this.selected !== null) {
                  PinToDesktopButton({
                    widgetId: this.selected.widgetId,
                    widgetSize: this.selected.size,
                    bundleName: this.bundleName,
                    dsl: this.selected,
                    previewId: 'pincard_detail_preview',
                    label: '添加至主屏幕',
                    compact: true
                  })
                  JournalPushButton({ widgetId: this.selected.widgetId, buttonText: '推到桌面卡片' })
                }
                Text('若上方按钮无反应：\n回桌面长按 PinCat 图标 →「卡片」，\n选「PinCat 手帐」即可添加这张')
                  .fontSize(10.5)
                  .lineHeight(16)
                  .fontColor(PinTokens.textTertiary)
                  .margin({ top: 2 })
              }
              .alignItems(HorizontalAlign.Start)
            }
          }
          .padding(12)
          .backgroundColor('#FFFFFF')
          .borderRadius(18)
          .shadow({ radius: 20, color: '#22000000', offsetY: 6 })
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.End)
        .alignItems(this.showEditPopup ? HorizontalAlign.Start : (this.showBotPopup ? HorizontalAlign.Center : HorizontalAlign.End))
        .padding({
          left: this.showEditPopup ? 20 : 0,
          right: this.showHomePopup ? 20 : 0,
          bottom: 86
        })
        .hitTestBehavior(HitTestMode.Transparent)
      }
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  private moreMenu(w: WidgetDsl) {
    Menu() {
      MenuItem({ content: '✨ AI 修改' })
        .onClick(() => this.editWithAI())
      MenuItem({ content: '重置今日进度为 0' })
        .onClick(() => this.resetProgress())
      MenuItem({ content: '恢复默认配色' })
        .onClick(() => this.applyThemePreset('plum_glass'))
      MenuItem({ content: `查看 ID：${w.widgetId.substring(0, 12)}…` })
      MenuItem({ content: '🗑 删除卡片' })
        .onClick(() => {
          this.confirmDelete = true;
        })
    }
  }

  build() {
    Stack() {
      Column() {
        Row() {
          Text('Widgets')
            .fontSize(28)
            .fontWeight(FontWeight.Bold)
            .fontColor(PinTokens.textPrimary)
          Blank()
          Text('+ 相框')
            .fontSize(13)
            .fontColor(PinTokens.actionBlue)
            .padding({ left: 10, right: 10, top: 4, bottom: 4 })
            .onClick(() => {
              this.createPhotoFrame();
            })
          Text(`${this.items.length} saved`)
            .fontSize(13)
            .fontColor(PinTokens.textSecondary)
            .margin({ left: 10 })
        }
        .width('100%')
        .padding({ left: 20, right: 20, top: 20, bottom: 16 })

        if (this.items.length === 0) {
          Column() {
            Text('还没有卡片，去对话里创建一张吧')
              .fontSize(14)
              .fontColor(PinTokens.textSecondary)
          }
          .layoutWeight(1)
          .width('100%')
          .justifyContent(FlexAlign.Center)
        } else {
          Grid() {
            ForEach(this.items, (item: CardListItem, index: number) => {
              GridItem() {
                this.tile(item)
              }
            }, (item: CardListItem) => item.key)
          }
          .columnsTemplate('1fr 1fr')
          .columnsGap(14)
          .rowsGap(14)
          .width('100%')
          .layoutWeight(1)
          .padding({ left: 16, right: 16, bottom: 16 })
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(PinTokens.bgPage)

      if (this.selected !== null) {
        this.detailPage(this.selected!)
      }
    }
    .width('100%')
    .height('100%')
  }
}
