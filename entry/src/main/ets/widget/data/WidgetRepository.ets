import { relationalStore } from '@kit.ArkData';
import { formBindingData, formProvider } from '@kit.FormKit';
import { preferences } from '@kit.ArkData';
import { fetchCalendarSummary, fetchTodaySteps, fetchAppUsageToday, formatDuration } from './DeviceDataService';
import { fetchWeather } from './WeatherService';
import { common } from '@kit.AbilityKit';
import {
  createDefaultWidget,
  normalizeWidgetDsl,
  ThemePreset,
  WidgetDsl,
  WidgetPatch,
  WidgetTemplate,
  toggleJournalTasksJson
} from '../model/WidgetDsl';
import { toBindingPayload, buildFormBinding } from '../sdui/ThemePalette';

const DB_NAME = 'pincard_widget.db';
const TABLE_WIDGETS = 'widgets';
const TABLE_FORM_MAP = 'form_widget_map';

/** 桌面上的一个壳子实例 */
export class BoundFormInfo {
  formId: string = '';
  widgetId: string = '';
  size: string = '2x2';
  title: string = '';
  template: string = '';
}

const SQL_CREATE_WIDGETS = `CREATE TABLE IF NOT EXISTS ${TABLE_WIDGETS} (
  widget_id TEXT PRIMARY KEY,
  dsl_json TEXT NOT NULL,
  on_screen INTEGER DEFAULT 0,
  reset_day INTEGER DEFAULT 0,
  updated_at INTEGER DEFAULT 0
)`;

const SQL_CREATE_MAP = `CREATE TABLE IF NOT EXISTS ${TABLE_FORM_MAP} (
  form_id TEXT PRIMARY KEY,
  widget_id TEXT NOT NULL,
  updated_at INTEGER DEFAULT 0
)`;

const SQL_CREATE_MAP_INDEX = `CREATE INDEX IF NOT EXISTS idx_form_map_widget ON ${TABLE_FORM_MAP}(widget_id)`;

class WidgetRow {
  id: string = '';
  json: string = '';
  day: number = 0;
  onScreen: number = 0;
}

function nextFeedAfter(times: string[], nowMs: number): number {
  let best = 0;
  for (let i = 0; i < times.length; i++) {
    const parts = times[i].split(':');
    if (parts.length !== 2) {
      continue;
    }
    const h = Number(parts[0]);
    const m = Number(parts[1]);
    if (!Number.isFinite(h) || !Number.isFinite(m)) {
      continue;
    }
    const d = new Date(nowMs);
    d.setHours(h, m, 0, 0);
    let t = d.getTime();
    if (t <= nowMs) {
      t += 24 * 60 * 60 * 1000;
    }
    if (best === 0 || t < best) {
      best = t;
    }
  }
  return best;
}

function todayKey(): number {
  const d = new Date();
  return d.getFullYear() * 10000 + (d.getMonth() + 1) * 100 + d.getDate();
}

function toStorageJson(dsl: WidgetDsl): string {
  const record: Record<string, Object> = {
    'widget_id': dsl.widgetId,
    'bot_id': dsl.botId,
    'template': dsl.template,
    'size': dsl.size,
    'title': dsl.title,
    'theme': {
      'preset': dsl.theme.preset,
      'accent_color': dsl.theme.accentColor
    } as Record<string, Object>,
    'data': {
      'source': dsl.data.source,
      'motion_type': dsl.data.motionType,
      'photo_uri': dsl.data.photoUri,
      'photo_frame': dsl.data.photoFrame,
      'image_zoom': dsl.data.imageZoom,
      'image_fit': dsl.data.imageFit,
      'custom_spec': dsl.data.customSpecJson,
      'sticker_spec': dsl.data.stickerSpecJson,
      'current': dsl.data.current,
      'target': dsl.data.target,
      'unit': dsl.data.unit,
      'reset_cycle': dsl.data.resetCycle,
      'subtitle': dsl.data.subtitle,
      'insight': dsl.data.insight,
      'trend_values': dsl.data.trendValues,
      'feed_times': dsl.data.feedTimes,
      'next_trigger_at': dsl.data.nextTriggerAt,
      'reminder_ids': dsl.data.reminderIds,
      'tasks_json': dsl.data.tasksJson,
      'weather_title': dsl.data.weatherTitle,
      'weather_icon': dsl.data.weatherIcon,
      'lead_text': dsl.data.leadText,
      'plan_text': dsl.data.planText,
      'later_text': dsl.data.laterText
    } as Record<string, Object>,
    'action': {
      'type': dsl.action.type,
      'step': dsl.action.step
    } as Record<string, Object>
  };
  return JSON.stringify(record);
}

/**
 * 主 App 与 FormExtensionAbility 共享的本地数据源。
 * 注意：二者默认运行在不同进程，各自持有本类实例与 RDB 连接；跨进程一致性依赖 RDB 文件锁。
 * 审查修正：
 *  - +1 走事务 + 读-改-写串行化（调用方 FormEventQueue 已按 formId 串行，此处再加事务保证与主进程并发安全）
 *  - saveWidget 不再无条件覆盖 reset_day（只在跨天归零时写该列）
 *  - listWidgets 单条 SQL 全取，消除 N+1
 *  - removeForm 回写 on_screen
 */
export class WidgetRepository {
  private static instance: WidgetRepository | null = null;
  private rdbPromise: Promise<relationalStore.RdbStore> | null = null;
  private context: common.Context;

  private constructor(context: common.Context) {
    // 存 application 级 context，避免静态单例强引用某个 UIAbility/FormExtension 实例
    this.context = context.getApplicationContext();
  }

  static getInstance(context: common.Context): WidgetRepository {
    if (WidgetRepository.instance === null) {
      WidgetRepository.instance = new WidgetRepository(context);
    }
    return WidgetRepository.instance;
  }

  private getStore(): Promise<relationalStore.RdbStore> {
    if (this.rdbPromise === null) {
      this.rdbPromise = relationalStore.getRdbStore(this.context, {
        name: DB_NAME,
        securityLevel: relationalStore.SecurityLevel.S1
      }).then(async (store) => {
        await store.executeSql(SQL_CREATE_WIDGETS);
        await store.executeSql(SQL_CREATE_MAP);
        await store.executeSql(SQL_CREATE_MAP_INDEX);
        return store;
      });
    }
    return this.rdbPromise;
  }

  /**
   * 保存 DSL。reset_day 只在跨天归零路径写入；业务保存不碰该列，
   * 避免把昨天的 current 与今天的 reset_day 一起写库导致归零永久失效。
   */
  async saveWidget(dsl: WidgetDsl): Promise<void> {
    const store = await this.getStore();
    await store.executeSql(
      `INSERT INTO ${TABLE_WIDGETS} (widget_id, dsl_json, on_screen, reset_day, updated_at)
       VALUES (?, ?, 0, ?, ?)
       ON CONFLICT(widget_id) DO UPDATE SET
         dsl_json = excluded.dsl_json,
         updated_at = excluded.updated_at`,
      [dsl.widgetId, toStorageJson(dsl), todayKey(), Date.now()]
    );
  }

  async getWidget(widgetId: string): Promise<WidgetDsl | null> {
    if (widgetId.length === 0) {
      return null;
    }
    const store = await this.getStore();
    const rs = await store.querySql(
      `SELECT dsl_json, reset_day FROM ${TABLE_WIDGETS} WHERE widget_id = ?`,
      [widgetId]
    );
    let dsl: WidgetDsl | null = null;
    let storedDay = 0;
    try {
      if (rs.goToNextRow()) {
        dsl = normalizeWidgetDsl(rs.getString(0), widgetId);
        storedDay = rs.getLong(1);
      }
    } finally {
      rs.close();
    }
    if (dsl !== null && dsl.data.resetCycle === 'daily' && storedDay !== todayKey()) {
      return this.resetDailyIfNeeded(store, dsl);
    }
    return dsl;
  }

  private async resetDailyIfNeeded(store: relationalStore.RdbStore, dsl: WidgetDsl): Promise<WidgetDsl> {
    dsl.data.current = 0;
    dsl.data.trendValues = [0, 0, 0, 0, 0, 0, 0];
    await store.executeSql(
      `UPDATE ${TABLE_WIDGETS} SET dsl_json = ?, reset_day = ?, updated_at = ? WHERE widget_id = ?`,
      [toStorageJson(dsl), todayKey(), Date.now(), dsl.widgetId]
    );
    return dsl;
  }

  /**
   * onAddForm 绑定：建立 formId <-> widgetId 映射；若 widget 不存在则按 template 兜底创建。
   */
  async bindForm(formId: string, widgetId: string, template: WidgetTemplate = 'ring_counter'): Promise<WidgetDsl> {
    const store = await this.getStore();
    let targetId = widgetId;
    if (targetId.length === 0 && template === 'journal_sticker') {
      targetId = `w_journal_${Date.now().toString(36)}`;
    }
    if (targetId.length === 0) {
      // 从系统卡片图库直接添加时不带业务参数：**新建独立卡片**，
      // 不复用已有 widget——否则多张桌面容器会绑到同一张卡，与「已上屏」列表对不上。
      // 用户后续可在 App 内对每张桌面卡独立编辑/换绑。
      targetId = `w_form_${Date.now().toString(36)}_${Math.floor(Math.random() * 1000)}`;
    }
    await store.executeSql(
      `INSERT OR REPLACE INTO ${TABLE_FORM_MAP} (form_id, widget_id, updated_at) VALUES (?, ?, ?)`,
      [formId, targetId, Date.now()]
    );
    let dsl = await this.getWidget(targetId);
    if (dsl === null) {
      dsl = createDefaultWidget(targetId, template);
      await this.saveWidget(dsl);
    }
    await store.executeSql(`UPDATE ${TABLE_WIDGETS} SET on_screen = 1 WHERE widget_id = ?`, [targetId]);
    return dsl;
  }

  /**
   * memoryWidgetId：FormExtensionAbility 的进程内兜底映射。
   * 落库窗口期内 map 表可能还没写进去，此时用内存映射直接定位 widget。
   */
  async getWidgetByFormId(formId: string, memoryWidgetId: string = ''): Promise<WidgetDsl | null> {
    const widgetId = await this.resolveWidgetId(formId, memoryWidgetId);
    if (widgetId.length === 0) {
      return null;
    }
    return this.getWidget(widgetId);
  }

  private async resolveWidgetId(formId: string, memoryWidgetId: string): Promise<string> {
    const store = await this.getStore();
    const rs = await store.querySql(
      `SELECT widget_id FROM ${TABLE_FORM_MAP} WHERE form_id = ?`,
      [formId]
    );
    let widgetId = '';
    try {
      if (rs.goToNextRow()) {
        widgetId = rs.getString(0);
      }
    } finally {
      rs.close();
    }
    if (widgetId.length > 0) {
      return widgetId;
    }
    if (memoryWidgetId.length > 0) {
      // 补写映射，后续不再依赖内存
      await store.executeSql(
        `INSERT OR REPLACE INTO ${TABLE_FORM_MAP} (form_id, widget_id, updated_at) VALUES (?, ?, ?)`,
        [formId, memoryWidgetId, Date.now()]
      );
      return memoryWidgetId;
    }
    return '';
  }

  /**
   * 卡片静默 +1 / toggle / refresh：事务内读-改-写，返回最新 DSL 供 updateForm 局部刷新。
   */
  async applyActionByFormId(formId: string, action: string, stepFallback: number,
    memoryWidgetId: string = '', taskId: string = ''): Promise<WidgetDsl | null> {
    const widgetId = await this.resolveWidgetId(formId, memoryWidgetId);
    if (widgetId.length === 0) {
      return null;
    }
    const store = await this.getStore();
    store.beginTransaction();
    try {
      // 先触发每日归零检查
      const current = await this.getWidget(widgetId);
      if (current === null) {
        store.commit();
        return null;
      }
      if (action === 'refresh') {
        // 按数据源采集真实设备数据后回写（取不到则保留原值）
        await this.hydrateFromDevice(current);
        await this.saveWidget(current);
        store.commit();
        return current;
      }
      if (action === 'toggle_journal_task') {
        const res = toggleJournalTasksJson(current.data.tasksJson, taskId);
        current.data.tasksJson = res.json;
        current.data.current = res.current;
        current.data.target = res.target;
        await this.saveWidget(current);
        store.commit();
        return current;
      }
      if (action === 'toggle_done') {
        current.data.current = current.data.current > 0 ? 0 : 1;
      } else {
        const cap = current.data.target * 10;
        current.data.current = Math.min(cap, current.data.current + Math.max(1, stepFallback));
        if (current.botId === 'bot_cat' && current.data.feedTimes.length > 0) {
          // 喂了一顿 -> 推进到下一个饭点时间点
          current.data.nextTriggerAt = nextFeedAfter(current.data.feedTimes, Date.now());
        }
      }
      await this.saveWidget(current);
      store.commit();
      return current;
    } catch (e) {
      try {
        store.rollBack();
      } catch (ignore) {
        // ignore
      }
      throw e as Error;
    }
  }

  /** 删除卡片：同时清掉 widgets 行与 form_widget_map 映射（桌面已上屏的卡片由系统侧管理生命周期） */
  async deleteWidget(widgetId: string): Promise<void> {
    const store = await this.getStore();
    store.beginTransaction();
    try {
      await store.executeSql(`DELETE FROM ${TABLE_WIDGETS} WHERE widget_id = ?`, [widgetId]);
      await store.executeSql(`DELETE FROM ${TABLE_FORM_MAP} WHERE widget_id = ?`, [widgetId]);
      store.commit();
    } catch (e) {
      try {
        store.rollBack();
      } catch (ignore) {
        // ignore
      }
      throw e as Error;
    }
  }

  async removeForm(formId: string): Promise<void> {
    const store = await this.getStore();
    // 先查出被移除卡片的 widgetId，再按剩余映射数回写 on_screen
    const rs = await store.querySql(
      `SELECT widget_id FROM ${TABLE_FORM_MAP} WHERE form_id = ?`,
      [formId]
    );
    let widgetId = '';
    try {
      if (rs.goToNextRow()) {
        widgetId = rs.getString(0);
      }
    } finally {
      rs.close();
    }
    await store.executeSql(`DELETE FROM ${TABLE_FORM_MAP} WHERE form_id = ?`, [formId]);
    if (widgetId.length > 0) {
      await store.executeSql(
        `UPDATE ${TABLE_WIDGETS} SET on_screen = (SELECT COUNT(*) > 0 FROM ${TABLE_FORM_MAP} WHERE widget_id = ?)
         WHERE widget_id = ?`,
        [widgetId, widgetId]
      );
    }
  }

  /**
   * 查询某张卡片当前所有已上屏的 formId，用于微调或对话打卡后同步刷新桌面。
   */
  async getBoundFormIds(widgetId: string): Promise<string[]> {
    const store = await this.getStore();
    const rs = await store.querySql(
      `SELECT form_id FROM ${TABLE_FORM_MAP} WHERE widget_id = ?`,
      [widgetId]
    );
    const ids: string[] = [];
    try {
      while (rs.goToNextRow()) {
        ids.push(rs.getString(0));
      }
    } finally {
      rs.close();
    }
    return ids;
  }

  /**
   * 列出桌面上所有 PinCat 壳子：formId + 当前绑定的 widgetId + 该卡的尺寸/标题。
   * 用于推送前让用户选择目标壳（方案 B：多壳时弹列表，不再无差别全推）。
   */
  async listBoundForms(): Promise<BoundFormInfo[]> {
    const store = await this.getStore();
    const rs = await store.querySql(`SELECT form_id, widget_id FROM ${TABLE_FORM_MAP}`);
    const out: BoundFormInfo[] = [];
    try {
      while (rs.goToNextRow()) {
        const info = new BoundFormInfo();
        info.formId = rs.getString(0);
        info.widgetId = rs.getString(1);
        out.push(info);
      }
    } finally {
      rs.close();
    }
    // 补上每张壳子当前显示内容的尺寸与标题
    for (let i = 0; i < out.length; i++) {
      const dsl = await this.getWidget(out[i].widgetId);
      if (dsl !== null) {
        out[i].size = dsl.size;
        out[i].title = dsl.title;
        out[i].template = dsl.template;
      }
    }
    return out;
  }

  /**
   * 以 form_widget_map 为唯一真相校正 on_screen。
   * 桌面实例被删除时 onRemoveForm 可能不触发（重装/旧版本），留下孤儿标记，
   * 所以每次查询前按「映射表里还有没有它」重算一遍。
   */
  async reconcileOnScreen(): Promise<void> {
    const store = await this.getStore();
    await store.executeSql(
      `UPDATE ${TABLE_WIDGETS} SET on_screen =
         CASE WHEN EXISTS (SELECT 1 FROM ${TABLE_FORM_MAP} m WHERE m.widget_id = ${TABLE_WIDGETS}.widget_id) THEN 1 ELSE 0 END
       WHERE on_screen <>
         CASE WHEN EXISTS (SELECT 1 FROM ${TABLE_FORM_MAP} m WHERE m.widget_id = ${TABLE_WIDGETS}.widget_id) THEN 1 ELSE 0 END`
    );
  }

  /**
   * 已上屏的 widget_id 列表（以 form_widget_map 为准，查询前先校正 on_screen）。
   */
  async listOnScreenIds(): Promise<string[]> {
    await this.reconcileOnScreen();
    const store = await this.getStore();
    const rs = await store.querySql(`SELECT widget_id FROM ${TABLE_WIDGETS} WHERE on_screen = 1`);
    const ids: string[] = [];
    try {
      while (rs.goToNextRow()) {
        ids.push(rs.getString(0));
      }
    } finally {
      rs.close();
    }
    return ids;
  }

  /**
   * 一次查询取回全部卡片（含 on_screen），消除 N+1。
   */
  async listWidgets(): Promise<WidgetDsl[]> {
    await this.reconcileOnScreen();
    const store = await this.getStore();
    const rs = await store.querySql(
      `SELECT widget_id, dsl_json, reset_day, on_screen FROM ${TABLE_WIDGETS} ORDER BY updated_at DESC LIMIT 50`
    );
    const rows: WidgetRow[] = [];
    try {
      while (rs.goToNextRow()) {
        const row = new WidgetRow();
        row.id = rs.getString(0);
        row.json = rs.getString(1);
        row.day = rs.getLong(2);
        row.onScreen = rs.getLong(3);
        rows.push(row);
      }
    } finally {
      rs.close();
    }
    const today = todayKey();
    const list: WidgetDsl[] = [];
    const staleIds: string[] = [];
    for (let i = 0; i < rows.length; i++) {
      const dsl = normalizeWidgetDsl(rows[i].json, rows[i].id);
      if (dsl.data.resetCycle === 'daily' && rows[i].day !== today) {
        dsl.data.current = 0;
        dsl.data.trendValues = [0, 0, 0, 0, 0, 0, 0];
        staleIds.push(dsl.widgetId);
      }
      list.push(dsl);
    }
    // 跨天归零一次性回写
    for (let i = 0; i < staleIds.length; i++) {
      const target = staleIds[i];
      for (let j = 0; j < list.length; j++) {
        if (list[j].widgetId === target) {
          await this.resetDailyIfNeeded(store, list[j]);
          break;
        }
      }
    }
    return list;
  }

  /**
   * 上下文压缩：只保留模型决策必需的字段，单卡约 20–30 Token。
   */
  async buildSummaryJson(): Promise<string> {
    const list = await this.listWidgets();
    const summaries: Record<string, Object>[] = [];
    for (let i = 0; i < list.length; i++) {
      const w = list[i];
      summaries.push({
        'widget_id': w.widgetId,
        'title': w.title,
        'template': w.template,
        'current': w.data.current,
        'target': w.data.target
      } as Record<string, Object>);
    }
    return JSON.stringify(summaries);
  }

  /**
   * 严格增量 Patch：仅合并非空字段，保留 current 当前进度，再统一过一遍 Schema 校验。
   */
  /** 把任意已有卡片转换/重置为手帐样式（保留 widgetId，若桌面已上屏会同步刷新） */
  async convertToJournal(widgetId: string, sizeOverride: string = ''): Promise<WidgetDsl | null> {
    const existing = await this.getWidget(widgetId);
    const base = createDefaultWidget(widgetId, 'journal_sticker', sizeOverride === '2x2' || sizeOverride === '2x4' ? sizeOverride : undefined);
    if (existing !== null) {
      base.botId = existing.botId;
      if (sizeOverride !== '2x2' && sizeOverride !== '2x4') {
        base.size = existing.size === '2x2' ? '2x2' : '2x4';
      }
    }
    await this.saveWidget(base);
    const ids = await this.getBoundFormIds(widgetId);
    if (ids.length > 0) {
      const binding = buildFormBinding(base);
      for (let i = 0; i < ids.length; i++) {
        formProvider.updateForm(ids[i], binding).catch(() => {});
      }
    }
    this.rememberActiveJournal(widgetId);
    return base;
  }

  private rememberActiveJournal(widgetId: string): void {
    try {
      const p = preferences.getPreferencesSync(this.context, { name: 'llm_settings' });
      p.putSync('active_journal_id', widgetId);
      p.flush();
    } catch (e) {
      // ignore
    }
  }

  /**
   * 一键把手帐卡片推送到主屏幕：
   * 优先走系统 AddFormMenuItem 加新卡；在 HarmonyOS 7 系统确认框被 sceneboard 拦截的机型上，
   * 直接把当前手帐卡片更新到桌面上所有已存在的 PinCat 卡片实例（无需拉起任何系统弹窗，立即生效）。
   * 返回成功更新的桌面卡片实例数（0 表示桌面还没有 PinCat 卡片）。
   */
  async pushWidgetToDesktop(widgetId: string, targetFormIds: string[] = []): Promise<number> {
    const dsl = await this.getWidget(widgetId);
    if (dsl === null) {
      return 0;
    }
    // 尺寸匹配：2x4 模板推到 2x2 壳子会被裁，过滤掉不匹配的壳子
    const allForms = await this.listBoundForms();
    const sizeOf = new Map<string, string>();
    for (let i = 0; i < allForms.length; i++) {
      sizeOf.set(allForms[i].formId, allForms[i].size);
    }
    this.rememberActiveJournal(widgetId);
    const store = await this.getStore();
    const formIds: string[] = [];
    if (targetFormIds.length > 0) {
      for (let i = 0; i < targetFormIds.length; i++) {
        formIds.push(targetFormIds[i]);
      }
    } else {
      const rs = await store.querySql(`SELECT form_id FROM ${TABLE_FORM_MAP}`);
      try {
        while (rs.goToNextRow()) {
          formIds.push(rs.getString(0));
        }
      } finally {
        rs.close();
      }
    }
    if (formIds.length === 0) {
      return 0;
    }
    const binding = buildFormBinding(dsl);
    let okCount = 0;
    for (let i = 0; i < formIds.length; i++) {
      // 尺寸不匹配跳过（2x4 模板推到 2x2 壳子会显示不全）
      const formSize = sizeOf.get(formIds[i]);
      if (formSize !== undefined && formSize !== dsl.size) {
        continue;
      }
      try {
        // 先改映射指向当前手帐 widgetId，保证后续桌面点事项划线直接写这张手帐
        await store.executeSql(
          `UPDATE ${TABLE_FORM_MAP} SET widget_id = ?, updated_at = ? WHERE form_id = ?`,
          [widgetId, Date.now(), formIds[i]]
        );
        await formProvider.updateForm(formIds[i], binding);
        okCount++;
      } catch (e) {
        // 桌面卡片可能已被用户移除：清理失效映射
        await store.executeSql(`DELETE FROM ${TABLE_FORM_MAP} WHERE form_id = ?`, [formIds[i]]);
      }
    }
    if (okCount > 0) {
      await store.executeSql(`UPDATE ${TABLE_WIDGETS} SET on_screen = 1 WHERE widget_id = ?`, [widgetId]);
    }
    return okCount;
  }

  async applyPatch(widgetId: string, patch: WidgetPatch): Promise<WidgetDsl | null> {
    const existing = await this.getWidget(widgetId);
    if (existing === null) {
      return null;
    }
    const merged: WidgetDsl = {
      widgetId: existing.widgetId,
      botId: existing.botId,
      template: patch.template !== undefined ? patch.template as WidgetTemplate : existing.template,
      size: patch.size !== undefined && (patch.size === '2x2' || patch.size === '2x4')
        ? patch.size as '2x2' | '2x4' : existing.size,
      title: patch.title !== undefined && patch.title.length > 0 ? patch.title : existing.title,
      theme: {
        preset: patch.preset !== undefined ? patch.preset as ThemePreset : existing.theme.preset,
        accentColor: patch.accentColor !== undefined
          ? patch.accentColor
          : (patch.preset !== undefined && patch.preset !== existing.theme.preset ? '' : existing.theme.accentColor)
      },
      data: {
        source: existing.data.source,
        photoUri: existing.data.photoUri,
        photoFrame: existing.data.photoFrame,
        imageZoom: existing.data.imageZoom,
        imageFit: existing.data.imageFit,
        customSpecJson: existing.data.customSpecJson,
        stickerSpecJson: existing.data.stickerSpecJson,
        motionType: existing.data.motionType,
        particleType: existing.data.particleType,
        current: existing.data.current,
        target: patch.target !== undefined && patch.target > 0 ? patch.target : existing.data.target,
        unit: patch.unit !== undefined && patch.unit.length > 0 ? patch.unit : existing.data.unit,
        resetCycle: patch.resetCycle !== undefined ? patch.resetCycle : existing.data.resetCycle,
        subtitle: existing.data.subtitle,
        insight: existing.data.insight,
        trendValues: existing.data.trendValues,
        feedTimes: existing.data.feedTimes,
        nextTriggerAt: existing.data.nextTriggerAt,
        reminderIds: existing.data.reminderIds,
        tasksJson: patch.tasksJson !== undefined && patch.tasksJson.length > 0 ? patch.tasksJson : existing.data.tasksJson,
        weatherTitle: existing.data.weatherTitle,
        weatherIcon: existing.data.weatherIcon,
        leadText: existing.data.leadText,
        planText: existing.data.planText,
        laterText: existing.data.laterText
      },
      action: {
        type: existing.action.type,
        step: patch.step !== undefined && patch.step >= 1 ? patch.step : existing.action.step
      }
    };
    const validated = normalizeWidgetDsl(toStorageJson(merged), widgetId);
    await this.saveWidget(validated);
    return validated;
  }

  /**
   * 对话打卡：支持 increment（含负数撤销）与 set 两种模式，最低不小于 0。
   */
  /** 按 widgetId 直接采集设备数据并保存（创建数据卡后立即调用，无需走 formId 映射） */
  async refreshWidgetData(widgetId: string): Promise<WidgetDsl | null> {
    const dsl = await this.getWidget(widgetId);
    if (dsl === null) {
      return null;
    }
    await this.hydrateFromDevice(dsl);
    await this.saveWidget(dsl);
    return dsl;
  }

  /** 按 data.source 采集设备数据并更新到 DSL（日历/步数/使用时长） */
  private async hydrateFromDevice(dsl: WidgetDsl): Promise<void> {
    const src = dsl.data.source;
    try {
      if (src === 'calendar_next') {
        const summary = await fetchCalendarSummary(this.context);
        dsl.data.current = summary.todayCount;
        if (summary.next !== null) {
          dsl.data.subtitle = `${summary.next.timeText} ${summary.next.title}`;
          dsl.data.insight = summary.next.location.length > 0 ? `地点：${summary.next.location}` : '';
        } else {
          dsl.data.subtitle = summary.todayCount > 0 ? '今日日程已结束' : '今天没有日程';
        }
        if (summary.todayTitles.length > 0) {
          dsl.data.tasksJson = JSON.stringify(summary.todayTitles);
        }
      } else if (src === 'health_steps') {
        const steps = await fetchTodaySteps();
        if (steps > 0) {
          dsl.data.current = steps;
        }
        dsl.data.subtitle = steps > 0 ? '今日已走步数' : '走起路来，数据就来了';
      } else if (src === 'daily_brief') {
        // 日报卡：同时采集日程 + 步数 + 天气，打包成结构化摘要
        const summary = await fetchCalendarSummary(this.context);
        const steps = await fetchTodaySteps();
        const w = await fetchWeather(this.context);
        dsl.data.current = summary.todayCount;
        dsl.data.target = steps;
        dsl.data.weatherTitle = w.weatherTitle;
        dsl.data.weatherIcon = w.weatherIcon;
        // subtitle 存下一场日程；insight 存天气与温度
        dsl.data.subtitle = summary.next !== null ? `${summary.next.timeText} ${summary.next.title}` : '今日无日程';
        dsl.data.insight = `${w.weatherTitle} ${w.temperature !== 0 ? w.temperature + '°' : ''} · 降水 ${w.rainProbability}%`;
        // tasksJson 存今日日程标题列表
        if (summary.todayTitles.length > 0) {
          dsl.data.tasksJson = JSON.stringify(summary.todayTitles);
        }
      } else if (src === 'weather_commute') {
        const w = await fetchWeather(this.context);
        dsl.data.current = w.rainProbability;
        dsl.data.weatherTitle = w.weatherTitle;
        dsl.data.weatherIcon = w.weatherIcon;
        dsl.data.subtitle = w.temperature !== 0 ? `${w.temperature}°C` : dsl.data.subtitle;
        dsl.data.insight = w.rainProbability >= 50 ? '记得带伞' : '出门顺利';
      } else if (src === 'app_usage') {
        const usage = await fetchAppUsageToday(this.context);
        dsl.data.current = Math.floor(usage / 60000);  // 分钟
        dsl.data.subtitle = `今日使用 ${formatDuration(usage)}`;
      }
    } catch (e) {
      // 采集失败保留原值，不阻断刷新
    }
  }

  async logProgress(widgetId: string, mode: string, value: number): Promise<WidgetDsl | null> {
    const store = await this.getStore();
    store.beginTransaction();
    try {
      const existing = await this.getWidget(widgetId);
      if (existing === null || !Number.isFinite(value)) {
        store.commit();
        return null;
      }
      if (mode === 'set') {
        existing.data.current = Math.max(0, value);
      } else {
        existing.data.current = Math.max(0, existing.data.current + value);
      }
      await this.saveWidget(existing);
      store.commit();
      return existing;
    } catch (e) {
      try {
        store.rollBack();
      } catch (ignore) {
        // ignore
      }
      throw e as Error;
    }
  }
}
