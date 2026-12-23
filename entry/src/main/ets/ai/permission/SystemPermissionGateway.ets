import { abilityAccessCtrl, bundleManager, common, Permissions } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const TAG = 'SystemPermissionGateway';
const DOMAIN = 0x0F02;

// 逻辑数据源 -> 鸿蒙系统权限列表。
// 注意：health 不在此表中 —— Health Kit 数据权限属 ACL 级且需在 AGC 单独申请，
// 未声明时调用 requestPermissionsFromUser 会抛错且无弹窗；正式接入前 health 视为“不可授予”。
const LOGICAL_TO_SYSTEM: Record<string, string[]> = {
  'calendar': ['ohos.permission.READ_CALENDAR'],
  'location': ['ohos.permission.APPROXIMATELY_LOCATION', 'ohos.permission.LOCATION']
};

export class SystemPermissionGateway {
  static requiredForDataSource(dataSource: string): string {
    if (dataSource === 'health_steps' || dataSource === 'health_calories') {
      return 'health';
    }
    if (dataSource === 'calendar_next') {
      return 'calendar';
    }
    if (dataSource === 'weather_commute') {
      return 'location';
    }
    return '';
  }

  static async checkGranted(context: common.Context, logicalList: string[]): Promise<string[]> {
    const granted: string[] = [];
    let tokenId = 0;
    try {
      tokenId = bundleManager.getBundleInfoForSelfSync(
        bundleManager.BundleFlag.GET_BUNDLE_INFO_WITH_APPLICATION
      ).appInfo.accessTokenId;
    } catch (e) {
      return granted;
    }
    const atManager = abilityAccessCtrl.createAtManager();
    for (let i = 0; i < logicalList.length; i++) {
      const key = logicalList[i];
      const perms = LOGICAL_TO_SYSTEM[key];
      if (perms === undefined) {
        continue;
      }
      let allOk = true;
      for (let j = 0; j < perms.length; j++) {
        try {
          const status = atManager.checkAccessTokenSync(tokenId, perms[j] as Permissions);
          if (status !== abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED) {
            allOk = false;
          }
        } catch (e) {
          allOk = false;
        }
      }
      if (allOk) {
        granted.push(key);
      }
    }
    return granted;
  }

  static canRequest(logical: string): boolean {
    return LOGICAL_TO_SYSTEM[logical] !== undefined;
  }

  /**
   * 必须在 UIAbility 上下文中调用（不可在 FormExtensionAbility 中弹权限框）。
   * 返回值：本次请求中真正被授予的逻辑权限（空数组 = 一个都没授予，UI 据此提示不同文案）。
   */
  static async requestFromUser(uiContext: common.UIAbilityContext, logicalList: string[]): Promise<string[]> {
    const atManager = abilityAccessCtrl.createAtManager();
    const requestables: string[] = [];
    for (let i = 0; i < logicalList.length; i++) {
      if (SystemPermissionGateway.canRequest(logicalList[i])) {
        requestables.push(logicalList[i]);
      } else {
        hilog.warn(DOMAIN, TAG, 'skip non-requestable permission %{public}s (needs Health Kit ACL)', logicalList[i]);
      }
    }
    const before = await SystemPermissionGateway.checkGranted(uiContext, requestables);
    for (let i = 0; i < requestables.length; i++) {
      const key = requestables[i];
      const perms = LOGICAL_TO_SYSTEM[key];
      try {
        const sysPerms: Permissions[] = [];
        for (let j = 0; j < perms.length; j++) {
          sysPerms.push(perms[j] as Permissions);
        }
        const result = await atManager.requestPermissionsFromUser(uiContext, sysPerms);
        const allGranted = result.authResults.every((code: number) =>
          code === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED
        );
        hilog.info(DOMAIN, TAG, 'request %{public}s result=%{public}s', key, `${allGranted}`);
      } catch (e) {
        hilog.error(DOMAIN, TAG, 'request permission error for %{public}s', key);
      }
    }
    // 重新查一次实际授权状态（与系统设置保持同步），只返回本次请求范围内的
    const after = await SystemPermissionGateway.checkGranted(uiContext, requestables);
    const newlyGranted: string[] = [];
    for (let i = 0; i < after.length; i++) {
      if (before.indexOf(after[i]) < 0) {
        newlyGranted.push(after[i]);
      }
    }
    return newlyGranted;
  }
}
