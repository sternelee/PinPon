import { FormExtensionAbility, formBindingData, formInfo, formProvider } from '@kit.FormKit';
import { Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { preferences } from '@kit.ArkData';
import { WidgetRepository } from '../data/WidgetRepository';
import { createDefaultWidget, WidgetDsl, WidgetTemplate } from '../model/WidgetDsl';
import { toBindingPayload } from '../sdui/ThemePalette';

const TAG = 'PinCardFormAbility';
const DOMAIN = 0x0F01;

// 系统加桌 Want 标准参数 Key
const KEY_FORM_IDENTITY = 'ohos.extra.param.key.form_identity';
const KEY_FORM_NAME = 'ohos.extra.param.key.form_name';
const KEY_FORM_DIMENSION = 'ohos.extra.param.key.form_dimension';
const KEY_FORM_CUSTOMIZE = 'ohos.extra.param.key.form_customize';

function readWantString(want: Want, key: string, fallback: string = ''): string {
  const params = want.parameters as Record<string, Object> | undefined;
  if (params !== undefined && params !== null) {
    const v = params[key];
    if (typeof v === 'string' && v.length > 0) {
      return v;
    }
    if (typeof v === 'number') {
      return String(v);
    }
  }
  return fallback;
}

/**
 * 读取业务 widget_id：优先官方自定义通道 PARAM_FORM_CUSTOMIZE_KEY（值为对象），
 * 兼容早期裸 'widget_id' key。
 */
function readWidgetId(want: Want): string {
  const params = want.parameters as Record<string, Object> | undefined;
  if (params === undefined || params === null) {
    return '';
  }
  const custom = params[KEY_FORM_CUSTOMIZE];
  if (custom !== undefined && custom !== null && typeof custom === 'object') {
    const rec = custom as Record<string, Object>;
    const wid = rec['widget_id'];
    if (typeof wid === 'string' && wid.length > 0) {
      return wid;
    }
  }
  // 兼容字符串化 JSON（部分版本会把对象序列化）
  if (typeof custom === 'string' && custom.indexOf('{') === 0) {
    try {
      const rec = JSON.parse(custom) as Record<string, Object>;
      const wid = rec['widget_id'];
      if (typeof wid === 'string' && wid.length > 0) {
        return wid;
      }
    } catch (e) {
      // ignore
    }
  }
  const raw = params['widget_id'];
  if (typeof raw === 'string' && raw.length > 0) {
    return raw;
  }
  return '';
}

function templateFromFormName(formName: string): WidgetTemplate {
  const lower = formName.toLowerCase();
  if (lower.indexOf('journal') >= 0) {
    return 'journal_sticker';
  }
  if (lower.indexOf('brief') >= 0) {
    return 'brief_insight';
  }
  if (lower.indexOf('2x4') >= 0 || lower.indexOf('wide') >= 0) {
    return 'trend_bars';
  }
  return 'ring_counter';
}

/**
 * 卡片进程内事件队列：同一 formId 的 message 事件串行执行，避免连点并发读-改-写丢更新。
 */
class FormEventQueue {
  private chains: Map<string, Promise<void>> = new Map<string, Promise<void>>();

  enqueue(formId: string, task: () => Promise<void>): void {
    const prev = this.chains.get(formId) ?? Promise.resolve();
    const next = prev.then(task).catch((e: Error) => {
      hilog.error(DOMAIN, TAG, 'queue task failed formId=%{public}s %{public}s', formId, e.message);
    });
    this.chains.set(formId, next);
    next.then(() => {
      if (this.chains.get(formId) === next) {
        this.chains.delete(formId);
      }
    });
  }
}

export default class PinCardFormAbility extends FormExtensionAbility {
  // formId -> widgetId 内存兜底映射：异步落库窗口期内 / 落库失败时仍能响应点击
  private static formWidgetMemory: Map<string, string> = new Map<string, string>();
  private static queue: FormEventQueue = new FormEventQueue();

  /**
   * 用户把卡片拖上桌面：必须同步返回非空首帧（避免卡片进程超时/白屏），
   * 随后异步从 RDB 读取真实 widget 数据并 updateForm 补帧。
   */
  onAddForm(want: Want): formBindingData.FormBindingData {
    const formId = readWantString(want, KEY_FORM_IDENTITY, '');
    const formName = readWantString(want, KEY_FORM_NAME, '');
    const widgetId = readWidgetId(want);
    const template = this.templateForWant(want, formName);

    const isJournalCard = template === 'journal_sticker';
    const sizeOverride = isJournalCard && formName === 'PinCardJournal' ? this.sizeOverrideForWant(want) : undefined;
    const firstFrame = createDefaultWidget(widgetId || `demo_${template}`, template, sizeOverride);
    if (formId.length > 0) {
      const resolvedId = widgetId.length > 0 ? widgetId : `demo_${template}`;
      PinCardFormAbility.formWidgetMemory.set(formId, resolvedId);
      this.hydrateForm(formId, widgetId, template);
    } else {
      hilog.warn(DOMAIN, TAG, 'onAddForm missing formId');
    }
    return formBindingData.createFormBindingData(toBindingPayload(firstFrame));
  }

  /**
   * 模板与上屏尺寸强匹配：用户从系统卡片图库以 2x2 尺寸加桌时，
   * 不把 2x4 模板（trend_bars / brief_insight）塞进 2x2 容器。
   */
  private sizeOverrideForWant(want: Want): string {
    const dimRaw = readWantString(want, KEY_FORM_DIMENSION, '');
    let dim = parseInt(dimRaw, 10);
    if (!Number.isFinite(dim)) {
      const params = want.parameters as Record<string, Object> | undefined;
      if (params !== undefined && typeof params[KEY_FORM_DIMENSION] === 'number') {
        dim = params[KEY_FORM_DIMENSION] as number;
      }
    }
    if (dim === formInfo.FormDimension.Dimension_2_2) {
      return '2x2';
    }
    return '2x4';
  }

  private readActiveJournalPref(): string {
    try {
      const p = preferences.getPreferencesSync(this.context, { name: 'llm_settings' });
      return p.getSync('active_journal_id', '') as string;
    } catch (e) {
      return '';
    }
  }

  private writeActiveJournalPref(widgetId: string): void {
    try {
      const p = preferences.getPreferencesSync(this.context, { name: 'llm_settings' });
      p.putSync('active_journal_id', widgetId);
      p.flush();
    } catch (e) {
      // ignore
    }
  }

  private templateForWant(want: Want, formName: string): WidgetTemplate {
    const dimRaw = readWantString(want, KEY_FORM_DIMENSION, '');
    const byName = templateFromFormName(formName);
    let dim = 0;
    if (dimRaw.length > 0) {
      dim = parseInt(dimRaw, 10);
    } else {
      const params = want.parameters as Record<string, Object> | undefined;
      if (params !== undefined && typeof params[KEY_FORM_DIMENSION] === 'number') {
        dim = params[KEY_FORM_DIMENSION] as number;
      }
    }
    const isWide = dim === formInfo.FormDimension.Dimension_2_4
      || dim === formInfo.FormDimension.Dimension_4_4;
    if (byName === 'journal_sticker') {
      return 'journal_sticker';
    }
    if (!isWide && (byName === 'trend_bars' || byName === 'brief_insight')) {
      return 'quick_metric';
    }
    return byName;
  }

  private async hydrateForm(formId: string, widgetId: string, template: WidgetTemplate): Promise<void> {
    try {
      const repo = WidgetRepository.getInstance(this.context);
      // 手帐专属卡片从图库直接添加时：优先绑定最近使用的手帐卡（或新建默认手帐）
      let targetWidgetId = widgetId;
      if (template === 'journal_sticker' && targetWidgetId.length === 0) {
        targetWidgetId = this.readActiveJournalPref();
        if (targetWidgetId.length > 0) {
          const found = await repo.getWidget(targetWidgetId);
          if (found === null || found.template !== 'journal_sticker') {
            targetWidgetId = '';
          }
        }
      }
      const dsl = await repo.bindForm(formId, targetWidgetId, template);
      if (template === 'journal_sticker') {
        this.writeActiveJournalPref(dsl.widgetId);
      }
      PinCardFormAbility.formWidgetMemory.set(formId, dsl.widgetId);
      await this.pushUpdate(formId, dsl);
    } catch (e) {
      hilog.error(DOMAIN, TAG, 'hydrateForm failed: %{public}s', JSON.stringify(e));
    }
  }

  private async pushUpdate(formId: string, dsl: WidgetDsl): Promise<void> {
    await formProvider.updateForm(formId, formBindingData.createFormBindingData(toBindingPayload(dsl)));
  }

  /**
   * 定时刷新（form_config.json scheduledUpdateTime 触发）：顺带完成跨日归零。
   */
  onUpdateForm(formId: string): void {
    const repo = WidgetRepository.getInstance(this.context);
    repo.getWidgetByFormId(formId, PinCardFormAbility.formWidgetMemory.get(formId) ?? '')
      .then(async (dsl: WidgetDsl | null) => {
        if (dsl !== null) {
          await this.pushUpdate(formId, dsl);
        }
      })
      .catch((e: Error) => {
        hilog.error(DOMAIN, TAG, 'onUpdateForm error: %{public}s', e.message);
      });
  }

  /**
   * 卡片内 postCardAction({ action: 'message', params: {...} }) 回调。
   * 收到后直接改 RDB 并 updateForm，全程不拉起主 App。
   */
  onFormEvent(formId: string, message: string): void {
    hilog.info(DOMAIN, TAG, 'onFormEvent formId=%{public}s msg=%{public}s', formId, message);
    let action = 'increment';
    let step = 1;
    let taskId = '';
    try {
      const parsed = JSON.parse(message) as Record<string, Object>;
      let body: Record<string, Object> = parsed;
      if (parsed !== null && typeof parsed['params'] === 'object' && parsed['params'] !== null) {
        body = parsed['params'] as Record<string, Object>;
      }
      const tidVal = body['taskId'];
      if (typeof tidVal === 'string') {
        taskId = tidVal;
      }
      const actVal = body['action'];
      if (typeof actVal === 'string' && actVal.length > 0) {
        action = actVal;
      }
      const stepVal = body['step'];
      if (typeof stepVal === 'number' && stepVal > 0) {
        step = stepVal;
      } else if (typeof stepVal === 'string' && Number.isFinite(Number(stepVal)) && Number(stepVal) > 0) {
        step = Number(stepVal);
      }
    } catch (e) {
      hilog.warn(DOMAIN, TAG, 'parse message fallback to increment');
    }

    const memoryId = PinCardFormAbility.formWidgetMemory.get(formId) ?? '';
    PinCardFormAbility.queue.enqueue(formId, async () => {
      const repo = WidgetRepository.getInstance(this.context);
      const dsl = await repo.applyActionByFormId(formId, action, step, memoryId, taskId);
      if (dsl !== null) {
        PinCardFormAbility.formWidgetMemory.set(formId, dsl.widgetId);
        await this.pushUpdate(formId, dsl);
      } else {
        hilog.warn(DOMAIN, TAG, 'applyAction no widget for formId=%{public}s', formId);
      }
    });
  }

  onCastToNormalForm(formId: string): void {
    hilog.info(DOMAIN, TAG, 'onCastToNormalForm %{public}s', formId);
  }

  onChangeFormVisibility(newStatus: Record<string, number>): void {
    hilog.info(DOMAIN, TAG, 'onChangeFormVisibility keys=%{public}d', Object.keys(newStatus).length);
  }

  onRemoveForm(formId: string): void {
    PinCardFormAbility.formWidgetMemory.delete(formId);
    const repo = WidgetRepository.getInstance(this.context);
    repo.removeForm(formId).catch((e: Error) => {
      hilog.error(DOMAIN, TAG, 'removeForm error: %{public}s', e.message);
    });
  }
}
