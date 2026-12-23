import { reminderAgentManager } from '@kit.BackgroundTasksKit';
import { notificationManager } from '@kit.NotificationKit';
import { calendarManager } from '@kit.CalendarKit';
import { abilityAccessCtrl, common, Permissions } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const TAG = 'CatReminderService';
const DOMAIN = 0x0F05;

export class CatScheduleResult {
  reminderIds: number[] = [];       // 代理提醒 ID
  calendarEventIds: number[] = [];  // 降级方案：日历事件 ID
  nextTriggerAt: number = 0;        // 下次喂食的毫秒时间戳
  scheduledCount: number = 0;
  notificationGranted: boolean = false;
  mode: string = 'none';            // 'agent' | 'calendar' | 'none'
  errorHint: string = '';

  describe(): string {
    if (this.mode === 'agent' && this.scheduledCount > 0) {
      return this.notificationGranted ? '已设置系统定时提醒' : '提醒已排程（需开启通知权限）';
    }
    if (this.mode === 'calendar' && this.scheduledCount > 0) {
      return '已写入系统日历并开启准点提醒';
    }
    return this.errorHint.length > 0 ? `提醒未注册（${this.errorHint}）` : '提醒未注册';
  }
}

/**
 * 纯函数：计算下一次喂食时间点（毫秒时间戳）。
 */
export function computeNextFeedAt(times: string[], fromMs: number): number {
  const valid: number[] = [];
  for (let i = 0; i < times.length; i++) {
    const m = /^(\d{1,2}):(\d{2})$/.exec(times[i].trim());
    if (m !== null) {
      const h = parseInt(m[1], 10);
      const min = parseInt(m[2], 10);
      if (h >= 0 && h < 24 && min >= 0 && min < 60) {
        const d = new Date(fromMs);
        d.setHours(h, min, 0, 0);
        valid.push(d.getTime());
      }
    }
  }
  if (valid.length === 0) {
    const d = new Date(fromMs);
    d.setHours(8, 0, 0, 0);
    valid.push(d.getTime());
  }
  valid.sort((a: number, b: number) => a - b);
  for (let i = 0; i < valid.length; i++) {
    if (valid[i] > fromMs) {
      return valid[i];
    }
  }
  return valid[0] + 24 * 60 * 60 * 1000;
}

export function formatRemainText(remainMs: number): string {
  if (remainMs <= 0) {
    return '该喂饭啦';
  }
  const totalMin = Math.floor(remainMs / 60000);
  const h = Math.floor(totalMin / 60);
  const m = totalMin % 60;
  if (h > 0 && m > 0) {
    return `${h}h${m}m 后`;
  }
  if (h > 0) {
    return `${h}h 后`;
  }
  return `${Math.max(1, m)}m 后`;
}

/**
 * 提醒双引擎：
 *  1. 首选 reminderAgentManager（后台代理提醒）：system_grant normal 权限，系统服务直接弹通知，但服务端有配额白名单限制（未在白名单返回 1700002）。
 *  2. 自动降级到 Calendar Kit（日历事件提醒）：WRITE_CALENDAR 为普通 user_grant 权限（无白名单门槛），写入每日重复事件 + reminderTime=[0]，
 *     由系统日历应用负责准点提醒，App 杀掉也不受影响。
 */
export class CatReminderService {
  static async isNotificationGranted(): Promise<boolean> {
    try {
      return await notificationManager.isNotificationEnabled();
    } catch (e) {
      return false;
    }
  }

  static async ensureNotificationGranted(context: common.Context): Promise<boolean> {
    if (await CatReminderService.isNotificationGranted()) {
      return true;
    }
    try {
      await notificationManager.requestEnableNotification(context as common.UIAbilityContext);
    } catch (e) {
      hilog.warn(DOMAIN, TAG, 'requestEnableNotification not supported in this context');
    }
    return CatReminderService.isNotificationGranted();
  }

  static async ensureCalendarWriteGranted(context: common.Context): Promise<boolean> {
    const at = abilityAccessCtrl.createAtManager();
    try {
      const res = await at.requestPermissionsFromUser(context as common.UIAbilityContext,
        ['ohos.permission.WRITE_CALENDAR' as Permissions]);
      return res.authResults.every((c: number) => c === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED);
    } catch (e) {
      hilog.warn(DOMAIN, TAG, 'request WRITE_CALENDAR not supported in context');
      return false;
    }
  }

  /**
   * 普通三方应用（WRITE_CALENDAR 权限）只能访问自己创建的日历账户，不能访问系统默认日历（否则报 201 GetCalendar error）。
   */
  private static async getOwnCalendar(context: common.Context): Promise<calendarManager.Calendar> {
    const cm = calendarManager.getCalendarManager(context);
    const account: calendarManager.CalendarAccount = {
      name: 'PinCardCatReminder',
      type: calendarManager.CalendarType.LOCAL,
      displayName: 'PinCard 猫咪提醒'
    };
    try {
      return await cm.getCalendar(account);
    } catch (e) {
      // 账户不存在则创建
      return await cm.createCalendar(account);
    }
  }

  static async scheduleDailyFeeds(context: common.Context, catTitle: string,
    feedTimes: string[], existingIds: number[] = []): Promise<CatScheduleResult> {
    const result = new CatScheduleResult();
    const now = Date.now();
    result.nextTriggerAt = computeNextFeedAt(feedTimes, now);

    // 清理旧代理提醒
    for (let i = 0; i < existingIds.length; i++) {
      try {
        await reminderAgentManager.cancelReminder(existingIds[i]);
      } catch (e) {
        // ignore
      }
    }

    // 1) 先尝试 reminderAgentManager
    let lastErrCode = -1;
    for (let i = 0; i < feedTimes.length; i++) {
      const m = /^(\d{1,2}):(\d{2})$/.exec(feedTimes[i].trim());
      if (m === null) {
        continue;
      }
      const hour = parseInt(m[1], 10);
      const minute = parseInt(m[2], 10);
      if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
        continue;
      }
      const d = new Date(computeNextFeedAt([feedTimes[i]], now));
      try {
        const req: reminderAgentManager.ReminderRequestCalendar = {
          reminderType: reminderAgentManager.ReminderType.REMINDER_TYPE_CALENDAR,
          dateTime: {
            year: d.getFullYear(), month: d.getMonth() + 1, day: d.getDate(),
            hour: hour, minute: minute, second: 0
          },
          daysOfWeek: [1, 2, 3, 4, 5, 6, 7],
          title: `🐱 ${catTitle}`,
          content: `到饭点啦！该给毛孩子添粮换水啦（${feedTimes[i]}）`,
          notificationId: (now % 100000) + i,
          slotType: notificationManager.SlotType.SERVICE_INFORMATION,
          ringDuration: 0
        };
        const id = await reminderAgentManager.publishReminder(req);
        result.reminderIds.push(id);
        result.scheduledCount += 1;
      } catch (e) {
        const err = e as BusinessError;
        lastErrCode = err.code ?? -1;
      }
    }

    if (result.scheduledCount > 0) {
      result.mode = 'agent';
      result.notificationGranted = await CatReminderService.ensureNotificationGranted(context);
      return result;
    }

    // 2) 降级方案：日历事件提醒（普通权限即可用）
    hilog.warn(DOMAIN, TAG, 'agent reminder unavailable (lastCode=%{public}d), fallback to Calendar Kit', lastErrCode);
    const hasWrite = await CatReminderService.ensureCalendarWriteGranted(context);
    if (!hasWrite) {
      result.errorHint = `代理提醒受限(${lastErrCode})，且未授予日历写入权限`;
      return result;
    }

    try {
      const cm = calendarManager.getCalendarManager(context);
      const cal = await CatReminderService.getOwnCalendar(context);
      for (let i = 0; i < feedTimes.length; i++) {
        const m = /^(\d{1,2}):(\d{2})$/.exec(feedTimes[i].trim());
        if (m === null) {
          continue;
        }
        const hour = parseInt(m[1], 10);
        const minute = parseInt(m[2], 10);
        if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
          continue;
        }
        const startMs = computeNextFeedAt([feedTimes[i]], now);
        const ev: calendarManager.Event = {
          type: calendarManager.EventType.NORMAL,
          title: `🐱 ${catTitle}（${feedTimes[i]}）`,
          description: 'PinCard 猫咪喂食提醒：该给毛孩子添粮换水啦',
          startTime: startMs,
          endTime: startMs + 15 * 60 * 1000,
          isAllDay: false,
          recurrenceRule: {
            recurrenceFrequency: calendarManager.RecurrenceFrequency.DAILY
          },
          reminderTime: [0]
        };
        const eid = await cal.addEvent(ev);
        result.calendarEventIds.push(eid);
        result.scheduledCount += 1;
      }
      if (result.scheduledCount > 0) {
        result.mode = 'calendar';
        result.notificationGranted = await CatReminderService.isNotificationGranted();
      } else {
        result.errorHint = '未写入任何日历提醒';
      }
    } catch (e) {
      const err = e as BusinessError;
      hilog.error(DOMAIN, TAG, 'calendar fallback failed code=%{public}s msg=%{public}s',
        `${err.code ?? -1}`, err.message ?? '');
      result.errorHint = `日历提醒写入失败(${err.code ?? -1})`;
    }
    return result;
  }

  static async cancelAll(reminderIds: number[], calendarEventIds: number[] = [], context?: common.Context): Promise<void> {
    for (let i = 0; i < reminderIds.length; i++) {
      try {
        await reminderAgentManager.cancelReminder(reminderIds[i]);
      } catch (e) {
        // ignore
      }
    }
    if (context !== undefined && calendarEventIds.length > 0) {
      try {
        const cm = calendarManager.getCalendarManager(context);
        const cal = await CatReminderService.getOwnCalendar(context);
        for (let i = 0; i < calendarEventIds.length; i++) {
          await cal.deleteEvent(calendarEventIds[i]);
        }
      } catch (e) {
        // ignore
      }
    }
  }
}
