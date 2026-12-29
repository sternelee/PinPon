import { common } from '@kit.AbilityKit';
import { formBindingData, formProvider } from '@kit.FormKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import {
  createDefaultWidget,
  normalizeWidgetDsl,
  defaultJournalItemsJson,
  WidgetDsl,
  WidgetPatch,
  WidgetTemplate
} from '../../widget/model/WidgetDsl';
import { WidgetRepository } from '../../widget/data/WidgetRepository';
import { toBindingPayload, buildFormBinding } from '../../widget/sdui/ThemePalette';
import { SystemPermissionGateway } from '../permission/SystemPermissionGateway';
import { CatReminderService, computeNextFeedAt } from '../../pet/CatReminderService';
import { registerAiSticker, aiSpecKeyOf } from '../../design/AiStickerRegistry';

const TAG = 'ToolCallExecutor';
const DOMAIN = 0x0F03;

export class PermissionCardData {
  permissions: string[] = [];
  reason: string = '';
}

export class ToolExecResult {
  toolCallId: string = '';
  toolName: string = '';
  ok: boolean = false;
  modelContent: string = '{}'; // 回填给模型 role:'tool' 的 content 字符串
  widget: WidgetDsl | null = null; // 非空时聊天流插入卡片预览 + 一键加桌
  permRequest: PermissionCardData | null = null; // 非空时聊天流插入原生权限授权卡
  statusHint: string = '';
}

function asRecord(v: Object | null | undefined): Record<string, Object> {
  if (v === null || v === undefined || typeof v !== 'object') {
    return {} as Record<string, Object>;
  }
  return v as Record<string, Object>;
}

function strField(obj: Record<string, Object>, key: string, fallback: string): string {
  const v = obj[key];
  return typeof v === 'string' && v.trim().length > 0 ? v : fallback;
}

function numField(obj: Record<string, Object>, key: string, fallback: number): number {
  const v = obj[key];
  return typeof v === 'number' && Number.isFinite(v) ? v : fallback;
}

function strListField(obj: Record<string, Object>, key: string): string[] {
  const v = obj[key];
  const out: string[] = [];
  if (Array.isArray(v)) {
    const arr = v as Object[];
    for (let i = 0; i < arr.length; i++) {
      if (typeof arr[i] === 'string') {
        out.push(arr[i] as string);
      }
    }
  }
  return out;
}

/**
 * 把某张卡片的最新状态推送到所有已上屏的桌面实例（同一 widget 可能被加到桌面多次）。
 */
async function pushToAllBoundForms(repo: WidgetRepository, dsl: WidgetDsl): Promise<number> {
  const formIds = await repo.getBoundFormIds(dsl.widgetId);
  let successCount = 0;
  const binding = buildFormBinding(dsl);
  for (let i = 0; i < formIds.length; i++) {
    try {
      await formProvider.updateForm(formIds[i], binding);
      successCount++;
    } catch (e) {
      hilog.warn(DOMAIN, TAG, 'updateForm failed formId=%{public}s', formIds[i]);
    }
  }
  return successCount;
}

export class ToolCallExecutor {
  static async execute(context: common.Context, toolCallId: string, name: string,
    argumentsJson: string, grantedPermissions: string[]): Promise<ToolExecResult> {
    const result = new ToolExecResult();
    result.toolCallId = toolCallId;
    result.toolName = name;

    let args: Record<string, Object> = {};
    try {
      const parsed = JSON.parse(argumentsJson) as Object;
      args = asRecord(parsed);
    } catch (e) {
      result.ok = false;
      result.modelContent = JSON.stringify({ error: 'arguments is not valid JSON' });
      return result;
    }

    const repo = WidgetRepository.getInstance(context);
    switch (name) {
      case 'create_widget':
        return ToolCallExecutor.handleCreate(context, repo, result, args, grantedPermissions);
      case 'update_widget':
        return ToolCallExecutor.handleUpdate(repo, result, args);
      case 'log_widget_progress':
        return ToolCallExecutor.handleLog(repo, result, args);
      case 'request_system_permission':
        return ToolCallExecutor.handlePermission(result, args);
      default:
        result.modelContent = JSON.stringify({ error: `unknown tool ${name}` });
        return result;
    }
  }

  private static async handleCreate(context: common.Context, repo: WidgetRepository, result: ToolExecResult,
    args: Record<string, Object>, grantedPermissions: string[]): Promise<ToolExecResult> {
    const dataSource = strField(args, 'data_source', 'manual');
    const needPerm = SystemPermissionGateway.requiredForDataSource(dataSource);

    // 防呆兜底：模型若跳过权限预检直接绑系统数据源，端侧拦截并改发权限申请卡
    if (needPerm.length > 0 && grantedPermissions.indexOf(needPerm) < 0) {
      const permArgs: Record<string, Object> = {
        'permissions': [needPerm],
        'reason': '授权对应系统数据后，就能自动生成并同步这张卡片啦'
      };
      return ToolCallExecutor.handlePermission(result, permArgs);
    }

    const newId = `w_${Date.now().toString(36)}_${Math.floor(Math.random() * 1000)}`;
    const botId = strField(args, 'bot_id', 'bot_habit');
    const template = strField(args, 'template', botId === 'bot_cat' ? 'ring_counter' : 'ring_counter');
    const defaults = createDefaultWidget(newId, template as WidgetTemplate);
    let remindTimes = strListField(args, 'remind_times');
    if (botId === 'bot_cat' && remindTimes.length === 0) {
      remindTimes = ['08:00', '12:00', '18:00'];
    }

    const isJournal = template === 'journal_sticker';
    let preset = strField(args, 'theme_preset', isJournal ? 'sunset_paper' : 'plum_glass');
    if (isJournal && preset === 'plum_glass') {
      preset = 'sunset_paper';
    }

    // 若模型传了自定义事项，优先使用；未传则用示例手帐事项
    let tasksJson = defaults.data.tasksJson;
    if (isJournal) {
      // 形式一：tasks_json（JSON 字符串，LLM 按系统提示传的标准形式）
      const tasksJsonRaw = args['tasks_json'];
      if (typeof tasksJsonRaw === 'string' && (tasksJsonRaw as string).trim().length > 0) {
        try {
          const parsed = JSON.parse(tasksJsonRaw as string) as Object;
          if (Array.isArray(parsed) && parsed.length > 0) {
            tasksJson = tasksJsonRaw as string;
          }
        } catch (e) {
          // 解析失败继续尝试 tasks 数组形式
        }
      }
      // 形式二：tasks（字符串数组，简洁形式）
      const rawTasks = args['tasks'];
      if (tasksJson === defaults.data.tasksJson && rawTasks !== undefined && Array.isArray(rawTasks)) {
        const arr = rawTasks as Object[];
        const items: Object[] = [];
        for (let i = 0; i < arr.length && i < 10; i++) {
          if (typeof arr[i] === 'string' && (arr[i] as string).trim().length > 0) {
            const t: Record<string, Object> = {
              'id': `j_${i}`,
              'label': (arr[i] as string).substring(0, 12),
              'icon': i % 3 === 0 ? 'phone' : (i % 3 === 1 ? 'sneaker' : 'note'),
              'done': false,
              'time': '',
              'group': i < 2 ? 'plan' : 'later'
            };
            items.push(t);
          }
        }
        if (items.length > 0) {
          tasksJson = JSON.stringify(items);
        }
      }
    }

    // 先走一遍统一 JSON Schema 校验（含模板尺寸强约束、主题别名映射、色值校验、标题长度收敛）
    const candidate: Record<string, Object> = {
      'widget_id': newId,
      'bot_id': botId,
      'template': template,
      'size': strField(args, 'size', defaults.size),
      'title': strField(args, 'title', isJournal ? '今日手帐' : '新卡片'),
      'theme': {
        'preset': preset,
        'accent_color': strField(args, 'accent_color', '')
      } as Record<string, Object>,
      'data': {
        'source': dataSource,
        'current': isJournal ? 0 : numField(args, 'current', 0),
        'target': isJournal ? 5 : Math.max(1, numField(args, 'target', botId === 'bot_cat' ? Math.max(1, remindTimes.length) : (template === 'ring_counter' ? 8 : defaults.data.target))),
        'unit': isJournal ? '件' : strField(args, 'unit', botId === 'bot_cat' ? '顿' : '次'),
        'reset_cycle': strField(args, 'reset_cycle', 'daily'),
        'subtitle': strField(args, 'subtitle', ''),
        'weather_title': strField(args, 'weather_title', ''),
        'weather_icon': strField(args, 'weather_icon', ''),
        'motion_type': strField(args, 'motion_type', 'auto'),
        'custom_spec': strField(args, 'custom_spec', ''),
        'sticker_spec': strField(args, 'sticker_spec', ''),
        'trend_values': [0, 0, 0, 0, 0, 0, 0],
        'feed_times': remindTimes,
        'tasks_json': isJournal ? tasksJson : defaultJournalItemsJson()
      } as Record<string, Object>,
      'action': {
        'type': 'increment',
        'step': Math.max(1, numField(args, 'step', 1))
      } as Record<string, Object>
    };

    let dsl = normalizeWidgetDsl(JSON.stringify(candidate), newId);
    let remindNote = '';
    let schedNotificationNote = '';
    if (dsl.botId === 'bot_cat' || dsl.data.feedTimes.length > 0) {
      const sched = await CatReminderService.scheduleDailyFeeds(context, dsl.title, dsl.data.feedTimes);
      dsl.data.reminderIds = sched.reminderIds;
      dsl.data.nextTriggerAt = sched.nextTriggerAt;
      remindNote = sched.describe();
      schedNotificationNote = remindNote;
      // 落库后再把排好的提醒信息带给预览卡
      const dataObj: Record<string, Object> = {
        'source': dsl.data.source, 'current': dsl.data.current, 'target': dsl.data.target,
        'unit': dsl.data.unit, 'reset_cycle': dsl.data.resetCycle, 'subtitle': dsl.data.subtitle,
        'insight': dsl.data.insight, 'trend_values': dsl.data.trendValues,
        'feed_times': dsl.data.feedTimes, 'next_trigger_at': dsl.data.nextTriggerAt,
        'reminder_ids': dsl.data.reminderIds, 'tasks_json': dsl.data.tasksJson,
        'weather_title': dsl.data.weatherTitle, 'weather_icon': dsl.data.weatherIcon,
        'lead_text': dsl.data.leadText, 'plan_text': dsl.data.planText, 'later_text': dsl.data.laterText,
        'custom_spec': dsl.data.customSpecJson, 'sticker_spec': dsl.data.stickerSpecJson
      };
      const rootObj: Record<string, Object> = {
        'widget_id': dsl.widgetId, 'bot_id': dsl.botId, 'template': dsl.template, 'size': dsl.size,
        'title': dsl.title, 'theme': dsl.theme, 'data': dataObj, 'action': dsl.action
      };
      dsl = normalizeWidgetDsl(JSON.stringify(rootObj), dsl.widgetId);
    }
    await repo.saveWidget(dsl);

    // AI 生成贴纸：注册到进程级表，卡片端按 ai:key 取图；并把内联指令写进 modelContent，
    // 让对话气泡直接显示新贴纸（RichStickerText 识别 :ai[key]）
    let aiStickerToken = '';
    if (dsl.data.stickerSpecJson.length > 0) {
      const aiKey = registerAiSticker(dsl.data.stickerSpecJson, `w_${dsl.widgetId.substring(0, 6)}`);
      if (aiKey !== null) {
        aiStickerToken = `:ai[${aiSpecKeyOf(aiKey)}]`;
      }
    }

    result.ok = true;
    result.widget = dsl;
    result.statusHint = remindNote.length > 0 ? `已生成「${dsl.title}」，${remindNote}` : `已生成「${dsl.title}」`;
    const replyBody: Record<string, Object> = {
      'status': 'ok',
      'widget_id': dsl.widgetId,
      'template': dsl.template,
      'size': dsl.size,
      'title': dsl.title
    };
    if (aiStickerToken.length > 0) {
      replyBody['sticker'] = aiStickerToken;
    }
    if (schedNotificationNote.length > 0) {
      replyBody['reminder_status'] = schedNotificationNote;
    }
    result.modelContent = JSON.stringify(replyBody);
    return result;
  }

  private static async handleUpdate(repo: WidgetRepository, result: ToolExecResult,
    args: Record<string, Object>): Promise<ToolExecResult> {
    const widgetId = strField(args, 'widget_id', '');
    if (widgetId.length === 0) {
      result.modelContent = JSON.stringify({ error: 'widget_id required' });
      return result;
    }
    // 仅提取非空字段做增量 Patch，current 不在 Patch 范围内，绝不重置进度
    const patch: WidgetPatch = {};
    if (typeof args['template'] === 'string') {
      patch.template = args['template'] as string;
    }
    if (typeof args['size'] === 'string') {
      patch.size = args['size'] as string;
    }
    if (typeof args['title'] === 'string') {
      patch.title = args['title'] as string;
    }
    if (typeof args['theme_preset'] === 'string') {
      patch.preset = args['theme_preset'] as string;
    }
    if (typeof args['accent_color'] === 'string') {
      patch.accentColor = args['accent_color'] as string;
    }
    if (typeof args['target'] === 'number') {
      patch.target = args['target'] as number;
    }
    if (typeof args['unit'] === 'string') {
      patch.unit = args['unit'] as string;
    }
    if (typeof args['reset_cycle'] === 'string') {
      patch.resetCycle = args['reset_cycle'] as string;
    }
    if (typeof args['step'] === 'number') {
      patch.step = args['step'] as number;
    }
    // 手帐事项更新：支持 tasks_json（JSON 字符串）与 tasks（字符串数组）两种形式
    if (typeof args['tasks_json'] === 'string' && (args['tasks_json'] as string).trim().length > 0) {
      patch.tasksJson = args['tasks_json'] as string;
    } else if (Array.isArray(args['tasks'])) {
      const arr = args['tasks'] as Object[];
      const items: Object[] = [];
      for (let i = 0; i < arr.length && i < 10; i++) {
        if (typeof arr[i] === 'string' && (arr[i] as string).trim().length > 0) {
          const t: Record<string, Object> = {
            'id': `j_${i}`, 'label': (arr[i] as string).substring(0, 12),
            'icon': 'note', 'done': false, 'time': '', 'group': i < 2 ? 'plan' : 'later'
          };
          items.push(t);
        }
      }
      if (items.length > 0) {
        patch.tasksJson = JSON.stringify(items);
      }
    }

    const updated = await repo.applyPatch(widgetId, patch);
    if (updated === null) {
      result.modelContent = JSON.stringify({ error: `widget ${widgetId} not found` });
      return result;
    }
    const pushed = await pushToAllBoundForms(repo, updated);
    result.ok = true;
    result.widget = updated;
    result.statusHint = `已微调「${updated.title}」`;
    const replyBody: Record<string, Object> = {
      'status': 'ok',
      'widget_id': updated.widgetId,
      'current_preserved': updated.data.current,
      'updated_on_screen_count': pushed
    };
    result.modelContent = JSON.stringify(replyBody);
    return result;
  }

  private static async handleLog(repo: WidgetRepository, result: ToolExecResult,
    args: Record<string, Object>): Promise<ToolExecResult> {
    const widgetId = strField(args, 'widget_id', '');
    const mode = strField(args, 'mode', 'increment');
    const value = numField(args, 'value', 1);
    const updated = await repo.logProgress(widgetId, mode, value);
    if (updated === null) {
      result.modelContent = JSON.stringify({ error: `widget ${widgetId} not found` });
      return result;
    }
    if (updated.botId === 'bot_cat' && updated.data.feedTimes.length > 0) {
      updated.data.nextTriggerAt = computeNextFeedAt(updated.data.feedTimes, Date.now() - 1000);
      // 若 feedTimes 里有恰在当前分钟的点，取下一个时间点
      for (let k = 0; k < updated.data.feedTimes.length + 1; k++) {
        const cand = computeNextFeedAt(updated.data.feedTimes, Date.now());
        updated.data.nextTriggerAt = cand;
        break;
      }
      await repo.saveWidget(updated);
    }
    const pushed = await pushToAllBoundForms(repo, updated);
    result.ok = true;
    result.widget = updated;
    result.statusHint = `已记录进度 → ${updated.data.current}${updated.data.unit}`;
    const replyBody: Record<string, Object> = {
      'status': 'ok',
      'widget_id': updated.widgetId,
      'current': updated.data.current,
      'updated_on_screen_count': pushed
    };
    result.modelContent = JSON.stringify(replyBody);
    return result;
  }

  private static handlePermission(result: ToolExecResult, args: Record<string, Object>): ToolExecResult {
    const perm = new PermissionCardData();
    perm.permissions = strListField(args, 'permissions');
    perm.reason = strField(args, 'reason', '开启对应权限后即可自动同步数据');
    result.permRequest = perm;
    result.ok = true;
    result.statusHint = '需要系统数据授权';
    const replyBody: Record<string, Object> = {
      'status': 'permission_card_shown',
      'permissions': perm.permissions
    };
    result.modelContent = JSON.stringify(replyBody);
    return result;
  }
}
