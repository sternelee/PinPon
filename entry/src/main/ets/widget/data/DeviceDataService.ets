/**
 * 设备数据采集层：把鸿蒙系统数据（日历日程、计步、使用时长）采集为卡片可用的结构化数据。
 *
 * 覆盖数据源：
 *  - calendar_next：今日/明日日程（Calendar Kit，READ_CALENDAR 已声明）
 *  - health_steps：今日步数（SensorServiceKit 计步传感器 PEDOMETER）
 *  - app_usage：本应用使用时长（bundleState.queryCurrentBundleActiveStates）
 *
 * 所有方法都是「取不到就返回兜底值」，绝不抛异常阻断卡片渲染。
 */

import { common } from '@kit.AbilityKit';
import { calendarManager } from '@kit.CalendarKit';
import { sensor } from '@kit.SensorServiceKit';
import { bundleState } from '@kit.BackgroundTasksKit';

export interface NextEventInfo {
  title: string;
  timeText: string;    // 「14:00」「明天 09:00」「全天」
  location: string;
  isToday: boolean;
}

export interface DailyEventsSummary {
  todayCount: number;
  next: NextEventInfo | null;
  todayTitles: string[];   // 今日日程标题（最多 3 条）
}

/** 采集今日与最近的日程 */
export async function fetchCalendarSummary(context: common.Context): Promise<DailyEventsSummary> {
  const fallback: DailyEventsSummary = { todayCount: 0, next: null, todayTitles: [] };
  try {
    const mgr: calendarManager.CalendarManager = calendarManager.getCalendarManager(context);
    const cal: calendarManager.Calendar = await mgr.getCalendar();
    const now = Date.now();
    const todayStart = new Date();
    todayStart.setHours(0, 0, 0, 0);
    const dayStart = todayStart.getTime();
    const dayEnd = dayStart + 36 * 3600 * 1000;  // 覆盖到明天中午，找「下一场」
    const filter = calendarManager.EventFilter.filterByTime(dayStart, dayEnd);
    const events: calendarManager.Event[] = await cal.getEvents(filter);
    if (!Array.isArray(events)) {
      return fallback;
    }
    const todayEnd = dayStart + 24 * 3600 * 1000;
    let nextEvent: NextEventInfo | null = null;
    let nextStart = Number.MAX_SAFE_INTEGER;
    const todayTitles: string[] = [];
    for (let i = 0; i < events.length; i++) {
      const ev = events[i];
      const title = (ev.title || '').trim();
      if (title.length === 0) {
        continue;
      }
      const start = ev.startTime;
      // 今日日程标题（最多 3 条）
      if (start < todayEnd && todayTitles.length < 3) {
        todayTitles.push(title);
      }
      // 下一场（现在之后最近的）
      if (start >= now && start < nextStart) {
        nextStart = start;
        const isToday = start < todayEnd;
        nextEvent = {
          title: title,
          timeText: formatEventTime(start, ev.isAllDay === true, isToday),
          location: (ev.location !== undefined && ev.location.location !== undefined) ? ev.location.location : '',
          isToday: isToday
        };
      }
    }
    return {
      todayCount: events.filter((e: calendarManager.Event) => e.startTime < todayEnd).length,
      next: nextEvent,
      todayTitles: todayTitles
    };
  } catch (e) {
    return fallback;
  }
}

function formatEventTime(startMs: number, isAllDay: boolean, isToday: boolean): string {
  if (isAllDay) {
    return isToday ? '今天 · 全天' : '明天 · 全天';
  }
  const d = new Date(startMs);
  const hh = d.getHours().toString().padStart(2, '0');
  const mm = d.getMinutes().toString().padStart(2, '0');
  return `${isToday ? '' : '明天 '}${hh}:${mm}`;
}

/** 采集今日步数（计步传感器，订阅一次取最新值后立刻退订） */
export function fetchTodaySteps(): Promise<number> {
  return new Promise<number>((resolve) => {
    let settled = false;
    const done = (steps: number): void => {
      if (settled) {
        return;
      }
      settled = true;
      resolve(steps);
    };
    // 5 秒拿不到就兜底 0（传感器可能不存在或无数据）
    const timer = setTimeout(() => {
      done(0);
    }, 5000);
    try {
      sensor.on(sensor.SensorId.PEDOMETER, (data: sensor.PedometerResponse) => {
        clearTimeout(timer);
        try {
          sensor.off(sensor.SensorId.PEDOMETER);
        } catch (ignore) {
          // ignore
        }
        done(Math.max(0, Math.round(data.steps)));
      }, { interval: 100000000 });
    } catch (e) {
      clearTimeout(timer);
      done(0);
    }
  });
}

/** 本应用今日前台使用时长（毫秒） */
export async function fetchAppUsageToday(context: common.Context): Promise<number> {
  try {
    const todayStart = new Date();
    todayStart.setHours(0, 0, 0, 0);
    const states: bundleState.BundleActiveState[] = await bundleState.queryCurrentBundleActiveStates(todayStart.getTime(), Date.now());
    if (!Array.isArray(states) || states.length === 0) {
      return 0;
    }
    // BundleActiveState 含 totalUsageTime（前台累计毫秒）
    const last = states[states.length - 1] as Record<string, Object>;
    const usage = last['totalUsageTime'];
    return typeof usage === 'number' ? usage : 0;
  } catch (e) {
    return 0;
  }
}

/** 把毫秒格式化为「X 小时 Y 分钟」 */
export function formatDuration(ms: number): string {
  const totalMin = Math.floor(ms / 60000);
  const h = Math.floor(totalMin / 60);
  const m = totalMin % 60;
  if (h > 0) {
    return `${h} 小时 ${m} 分`;
  }
  return `${m} 分钟`;
}
