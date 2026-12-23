import { describe, it, expect } from '@ohos/hypium';
import { normalizeWidgetDsl } from '../main/ets/widget/model/WidgetDsl';
import { buildOpenAiTools, buildSystemPrompt, buildToolsJson, PromptContext } from '../main/ets/ai/prompt/WidgetPromptAndTools';
import { resolveThemePalette } from '../main/ets/widget/sdui/ThemePalette';
import { MockAgentEngine } from '../main/ets/mock/MockAgentEngine';
import { computeNextFeedAt, formatRemainText } from '../main/ets/pet/CatReminderService';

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
      expect(enumArr.length).assertEqual(6);
      expect(enumArr[1]).assertEqual('warm_orange');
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
      expect(seeds.length).assertEqual(4);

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
  });
}
