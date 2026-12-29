import { describe, it, expect } from '@ohos/hypium';
import { createDefaultWidget, normalizeWidgetDsl, parseJournalItems, toggleJournalTasksJson } from '../main/ets/widget/model/WidgetDsl';
import { buildOpenAiTools, buildSystemPrompt, buildToolsJson, PromptContext } from '../main/ets/ai/prompt/WidgetPromptAndTools';
import { resolveThemePalette } from '../main/ets/widget/sdui/ThemePalette';
import { MockAgentEngine } from '../main/ets/mock/MockAgentEngine';
import { computeNextFeedAt, formatRemainText } from '../main/ets/pet/CatReminderService';
import { parseStickerTokens, stripStickerSyntax } from '../main/ets/design/RichStickerText';
import { resolveStickerKey } from '../main/ets/design/StickerArt';
import { normalizeStickerSpec } from '../main/ets/design/AiStickerArt';
import { normalizeCustomCard } from '../main/ets/widget/sdui/CustomCardDsl';
import { registerAiSticker, aiStickerKey, isRenderableSticker, aiSpecKeyOf, clearAiStickers } from '../main/ets/design/AiStickerRegistry';

export default function localUnitTest() {
  describe('PinCardDslAndLlmUnit', () => {
    it('toolsJson_parsesAs4ValidFunctions', 0, () => {
      const tools = buildOpenAiTools();
      expect(tools.length).assertEqual(4);
      const parsed = JSON.parse(buildToolsJson()) as Object[];
      const first = parsed[0] as Record<string, Object>;
      const fn = first['function'] as Record<string, Object>;
      expect(fn['name']).assertEqual('create_widget');
      const params = fn['parameters'] as Record<string, Object>;
      const props = params['properties'] as Record<string, Object>;
      const presetProp = props['theme_preset'] as Record<string, Object>;
      const enumArr = presetProp['enum'] as string[];
      expect(enumArr.length).assertEqual(7);
      expect(enumArr[1]).assertEqual('warm_orange');
      expect(enumArr[6]).assertEqual('sunset_paper');
    });

    it('systemPrompt_injectsContextAndUsesHarmonyOSOnly', 0, () => {
      const ctx: PromptContext = {
        activeBotName: '迈步',
        activeBotPersona: '活力运动伙伴',
        grantedPermissions: ['health'],
        focusedWidgetId: 'w_run_01',
        existingWidgetsSummaryJson: '[{"widget_id":"w_run_01"}]'
      };
      const prompt = buildSystemPrompt(ctx);
      expect(prompt).assertContain('迈步');
      expect(prompt).assertContain('w_run_01');
      expect(prompt).assertContain('health');
      expect(prompt.indexOf('iPhone')).assertEqual(-1);
    });

    it('dsl_forcesTemplateSizeAndAliasesAndHexFallback', 0, () => {
      const raw = `{"widget_id":"w_t","template":"trend_bars","size":"2x2","title":"阅读趋势","theme":{"preset":"sunset_orange","accent_color":"not-a-color"},"data":{"current":5,"target":0}}`;
      const dsl = normalizeWidgetDsl(raw, 'fallback');
      expect(dsl.size).assertEqual('2x4'); // trend_bars 强制 2x4
      expect(dsl.theme.preset).assertEqual('warm_orange'); // 旧别名自动映射
      expect(dsl.theme.accentColor).assertEqual('#D946EF'); // 非法色值回退
      expect(dsl.data.target).assertEqual(1); // target 非正数兜底最小为 1
      expect(dsl.data.current).assertEqual(5); // 保留当前进度

      const palette = resolveThemePalette(dsl.theme.preset, dsl.theme.accentColor);
      expect(palette.textPrimary.length).assertEqual(7);
    });

    it('mockEngine_createsWaterCardAndPreservesProgressOnThemeChange', 0, () => {
      const seeds = MockAgentEngine.seedWidgets();
      expect(seeds.length).assertEqual(5);

      // 未授权 health 时请求步数卡片 -> 先出权限卡而不是建卡
      const permPlan = MockAgentEngine.buildPlan('做一个步数卡片', seeds, []);
      expect(permPlan.steps[0].toolName).assertEqual('request_system_permission');

      // 授权后 -> create_widget
      const stepPlan = MockAgentEngine.buildPlan('做一个步数卡片', seeds, ['health']);
      expect(stepPlan.steps[0].toolName).assertEqual('create_widget');

      // 喝水卡片 -> create_widget ring_counter target 8
      const waterPlan = MockAgentEngine.buildPlan('帮我做个喝水卡片，每天8杯', seeds, []);
      expect(waterPlan.steps[0].toolName).assertEqual('create_widget');
      expect(waterPlan.steps[0].argsJson).assertContain('"target":8');

      // 打卡 -> log_widget_progress，不误建新卡
      const logPlan = MockAgentEngine.buildPlan('刚喝了一杯水，帮我记一下', seeds, []);
      expect(logPlan.steps[0].toolName).assertEqual('log_widget_progress');

      // 换色 -> update_widget，不新建
      const colorPlan = MockAgentEngine.buildPlan('换个暖橙色', seeds, []);
      expect(colorPlan.steps[0].toolName).assertEqual('update_widget');
      expect(colorPlan.steps[0].argsJson).assertContain('warm_orange');
    });

    it('mockEngine_intentPriorityAndEdgeCases', 0, () => {
      const seeds = MockAgentEngine.seedWidgets();

      // “做个喝水卡片，刚喝了一杯”：新建意图优先，不被打卡截胡
      const mixed = MockAgentEngine.buildPlan('做个喝水卡片，刚喝了一杯', seeds, []);
      expect(mixed.steps[0].toolName).assertEqual('create_widget');

      // “今天做了个喝水卡片”：含“做个…卡片” → 新建
      const made = MockAgentEngine.buildPlan('今天做了个喝水卡片', seeds, []);
      expect(made.steps[0].toolName).assertEqual('create_widget');

      // “做个蓝色阅读卡片，每天50页”：新建 + 蓝色主题保留，而不是把现有卡改色
      const blue = MockAgentEngine.buildPlan('做个蓝色阅读卡片，每天50页', seeds, []);
      expect(blue.steps[0].toolName).assertEqual('create_widget');
      expect(blue.steps[0].argsJson).assertContain('midnight_blue');
      expect(blue.steps[0].argsJson).assertContain('"target":50');

      // “换个暖橙色”仍走 update
      const color = MockAgentEngine.buildPlan('换个暖橙色', seeds, []);
      expect(color.steps[0].toolName).assertEqual('update_widget');

      // “撤销一杯” → 负数 increment
      const undo = MockAgentEngine.buildPlan('撤销一杯', seeds, []);
      expect(undo.steps[0].toolName).assertEqual('log_widget_progress');
      expect(undo.steps[0].argsJson).assertContain('-1');

      // “喝了三杯” → 中文数字 3
      const three = MockAgentEngine.buildPlan('喝了三杯', seeds, []);
      expect(three.steps[0].toolName).assertEqual('log_widget_progress');
      expect(three.steps[0].argsJson).assertContain('"value":3');

      // “做个跑步卡片，每天10公里”：不应把“跑步”当成步数数据源
      const run = MockAgentEngine.buildPlan('做个跑步卡片，每天10公里', seeds, []);
      expect(run.steps[0].toolName).assertEqual('create_widget');
      expect(run.steps[0].argsJson).assertContain('"data_source":"manual"');
    });

    it('catFeed_nextTriggerAndFormatAndMockIntent', 0, () => {
      const noon = new Date(2026, 11, 23, 11, 0, 0).getTime();
      // 11 点最近一顿是 12:00
      const next = computeNextFeedAt(['08:00', '12:00', '18:00'], noon);
      const nd = new Date(next);
      expect(nd.getHours()).assertEqual(12);
      expect(nd.getDate()).assertEqual(23);

      // 19 点今天的点都过了 -> 明天 08:00
      const night = new Date(2026, 11, 23, 19, 0, 0).getTime();
      const tomorrow = computeNextFeedAt(['08:00', '12:00', '18:00'], night);
      const td = new Date(tomorrow);
      expect(td.getDate()).assertEqual(24);
      expect(td.getHours()).assertEqual(8);

      // 剩余时间格式化
      expect(formatRemainText(2 * 3600000 + 15 * 60000)).assertEqual('2h15m 后');
      expect(formatRemainText(0)).assertEqual('该喂饭啦');

      // Mock 意图：猫咪喂食提醒走 create_widget 且带 remind_times
      const plan = MockAgentEngine.buildPlan('做个猫咪喂食卡片，每天8点12点18点提醒', [], []);
      expect(plan.steps[0].toolName).assertEqual('create_widget');
      expect(plan.steps[0].argsJson).assertContain('"bot_id":"bot_cat"');
      expect(plan.steps[0].argsJson).assertContain('08:00');
      expect(plan.steps[0].argsJson).assertContain('18:00');
    });

    it('stickerTokens_parsesDslDirectivesAndEmojiWithoutLeakingSyntax', 0, () => {
      // 1) pi-bunny 的 :sticker[...] DSL 与同义词映射
      const t1 = parseStickerTokens('喝水打卡 :sticker[water] 完成啦 :sticker[done]');
      expect(t1.length).assertEqual(4);
      expect(t1[0].kind).assertEqual('text');
      expect(t1[1].kind).assertEqual('sticker');
      expect(t1[1].value).assertEqual('water');
      expect(t1[2].value).assertContain('完成啦');
      expect(t1[3].kind).assertEqual('sticker');
      expect(t1[3].value).assertEqual('check');

      // 2) 直接输出 emoji 映射为矢量贴纸 key（不保留原始 emoji 字形）
      const t2 = parseStickerTokens('喝水 💧 喂猫 🐱 加粮 ⏰');
      const stickerVals = t2.filter((t) => t.kind === 'sticker').map((t) => t.value);
      expect(stickerVals.length).assertEqual(3);
      expect(stickerVals[0]).assertEqual('water');
      expect(stickerVals[1]).assertEqual('cat');
      expect(stickerVals[2]).assertEqual('clock');
      const remainingText = t2.filter((t) => t.kind === 'text').map((t) => t.value).join('');
      expect(remainingText.indexOf('💧')).assertEqual(-1);
      expect(remainingText.indexOf('🐱')).assertEqual(-1);

      // 3) 未闭合流式片段保持原样文本，不误吞后面的内容
      const t3 = parseStickerTokens('正在画 :sticker[wat');
      expect(t3.length).assertEqual(1);
      expect(t3[0].kind).assertEqual('text');
      expect(t3[0].value).assertEqual('正在画 :sticker[wat');

      // 4) 解析失败时兜底不返回未知原始 key
      expect(resolveStickerKey(':sticker[totally_unknown_key_123]')).assertEqual(null);
    });

    it('journalSticker_cardDslSizesThemesAndToggleTasksWork', 0, () => {
      // 默认手帐卡：2x4 + sunset_paper + 5 件事
      const d = createDefaultWidget('w_j1', 'journal_sticker');
      expect(d.size).assertEqual('2x4');
      expect(d.theme.preset).assertEqual('sunset_paper');
      const items = parseJournalItems(d.data.tasksJson);
      expect(items.length).assertEqual(5);

      // 手帐 2x2 保持 2x2，不被强制成 2x4
      const raw = '{"widget_id":"w_j2","template":"journal_sticker","size":"2x2","theme":{"preset":"sunset_paper"}}';
      const d2 = normalizeWidgetDsl(raw, 'w_j2');
      expect(d2.size).assertEqual('2x2');
      expect(d2.theme.preset).assertEqual('sunset_paper');

      // 点选切换打勾：第一次切换「给妈妈打电话」后 current + 1
      const beforeDone = items.filter((x) => x.done).length;
      const r1 = toggleJournalTasksJson(d.data.tasksJson, 'j_plan_1');
      expect(r1.current).assertEqual(beforeDone + 1);
      expect(r1.target).assertEqual(5);
      const afterItems = parseJournalItems(r1.json);
      const found = afterItems.find((x) => x.id === 'j_plan_1');
      expect(found?.done).assertEqual(true);

      // Mock 意图：手帐便签卡 -> journal_sticker + 2x4；小卡 -> 2x2
      const planWide = MockAgentEngine.buildPlan('帮我做一张手帐便签卡片', [], []);
      expect(planWide.steps[0].toolName).assertEqual('create_widget');
      expect(planWide.steps[0].argsJson).assertContain('"template":"journal_sticker"');
      expect(planWide.steps[0].argsJson).assertContain('"theme_preset":"sunset_paper"');
      expect(planWide.steps[0].argsJson).assertContain('"size":"2x4"');
      const planSmall = MockAgentEngine.buildPlan('做个手帐小卡 2x2', [], []);
      expect(planSmall.steps[0].argsJson).assertContain('"size":"2x2"');
    });

    it('aiStickerSpec_normalizesValidPathsAndDropsInvalid', 0, () => {
      // 合法：圆脸 + 围巾
      const valid = '{"key":"scarf_cat","paths":[{"fill":"#F5A623","stroke":"#C47F0E","lw":1.6,"ops":[[5,12,11,8,8,0,6.2832],[7]]},{"fill":"#E8613A","stroke":"#B23A2C","lw":1.2,"ops":[[6,5,14,14,4],[7]]}]}';
      const spec = normalizeStickerSpec(valid, 'fallback');
      expect(spec !== null).assertTrue();
      if (spec !== null) {
        expect(spec.key).assertEqual('scarf_cat');
        expect(spec.paths.length).assertEqual(2);
        expect(spec.paths[0].ops.length).assertEqual(2);
      }
      // 非法：空 paths 返回 null
      expect(normalizeStickerSpec('{"key":"x","paths":[]}', 'fb')).assertNull();
      // 非法：JSON 解析失败返回 null
      expect(normalizeStickerSpec('not json', 'fb')).assertNull();
      // 非法指令被丢弃，仅保留合法路径
      const mixed = '{"key":"m","paths":[{"fill":"#FF0000","stroke":"#000000","lw":1,"ops":[[1,12,12],[99,1,2],[2,14,14]]}]}';
      const m = normalizeStickerSpec(mixed, 'fb');
      expect(m !== null).assertTrue();
      if (m !== null) {
        // [99,...] 非法指令被丢弃，剩 moveTo + lineTo
        expect(m.paths[0].ops.length).assertEqual(2);
      }
      // 坐标超界被 clamp
      const clamped = '{"key":"c","paths":[{"fill":"#FF0000","stroke":"#000000","lw":1,"ops":[[1,999,-999]]}]}';
      const c = normalizeStickerSpec(clamped, 'fb');
      expect(c !== null).assertTrue();
      if (c !== null) {
        expect(c.paths[0].ops[0][1]).assertEqual(32);
        expect(c.paths[0].ops[0][2]).assertEqual(-32);
      }
    });

    it('customCardDsl_normalizesTreeAndEnforcesLimits', 0, () => {
      const valid = '{"title":"通勤","bg":["#3A9BE8","#6FB8F0"],"children":[{"type":"row","gap":12,"children":[{"type":"sticker","sticker":"train","dim":72,"motion":"slide_loop"},{"type":"text","text":"2 站后到达","size":18,"weight":"bold","color":"#FFFFFF"}]}]}';
      const spec = normalizeCustomCard(valid);
      expect(spec !== null).assertTrue();
      if (spec !== null) {
        expect(spec.title).assertEqual('通勤');
        expect(spec.bgTop).assertEqual('#3A9BE8');
        expect(spec.children.length).assertEqual(1);
        expect(spec.children[0].type).assertEqual('row');
        expect(spec.children[0].children.length).assertEqual(2);
        expect(spec.children[0].children[0].motion).assertEqual('slide_loop');
      }
      // 非法节点类型被跳过
      const badType = '{"title":"x","children":[{"type":"hack","text":"bad"},{"type":"text","text":"ok"}]}';
      const b = normalizeCustomCard(badType);
      expect(b !== null).assertTrue();
      if (b !== null) {
        expect(b.children.length).assertEqual(1);
        expect(b.children[0].type).assertEqual('text');
      }
      // 空 children 返回 null
      expect(normalizeCustomCard('{"title":"x","children":[]}')).assertNull();
      // 非法 motion 回退 none
      const badMotion = '{"title":"x","children":[{"type":"text","text":"hi","motion":"fly_away"}]}';
      const bm = normalizeCustomCard(badMotion);
      expect(bm !== null).assertTrue();
      if (bm !== null) {
        expect(bm.children[0].motion).assertEqual('none');
      }
      // 非法 JSON 返回 null
      expect(normalizeCustomCard('broken')).assertNull();
    });

    it('aiSticker_registryWiresIntoRichTextParsing', 0, () => {
      clearAiStickers();
      const specJson = '{"key":"scarf_cat","paths":[{"fill":"#F5A623","stroke":"#C47F0E","lw":1.6,"ops":[[5,12,11,8,8,0,6.2832],[7]]}]}';

      // 注册前：:ai[key] 不吞字，原样保留（流式中途/未注册场景）
      const before = parseStickerTokens('新贴纸 :ai[scarf_cat] 来啦');
      expect(before.length).assertEqual(1);
      expect(before[0].kind).assertEqual('text');
      expect(before[0].value).assertEqual('新贴纸 :ai[scarf_cat] 来啦');
      expect(isRenderableSticker('ai:scarf_cat')).assertFalse();

      // 注册后：变成 sticker token，key 带 ai: 前缀
      const key = registerAiSticker(specJson, 'fallback');
      expect(key).assertEqual('ai:scarf_cat');
      expect(aiStickerKey('scarf_cat')).assertEqual('ai:scarf_cat');
      expect(aiSpecKeyOf('ai:scarf_cat')).assertEqual('scarf_cat');
      expect(aiSpecKeyOf('sun')).assertEqual('sun');

      const tokens = parseStickerTokens('新贴纸 :ai[scarf_cat] 来啦');
      expect(tokens.length).assertEqual(3);
      expect(tokens[0].kind).assertEqual('text');
      expect(tokens[1].kind).assertEqual('sticker');
      expect(tokens[1].value).assertEqual('ai:scarf_cat');
      expect(tokens[2].value).assertEqual(' 来啦');
      expect(stripStickerSyntax('新贴纸 :ai[scarf_cat] 来啦')).assertEqual('新贴纸  来啦');

      // 非法 JSON / 空串不注册，返回 null
      expect(registerAiSticker('not json', 'x')).assertNull();
      expect(registerAiSticker('', 'x')).assertNull();
      expect(isRenderableSticker('ai:nonexistent')).assertFalse();

      clearAiStickers();
      expect(isRenderableSticker('ai:scarf_cat')).assertFalse();
    });
  });
}
