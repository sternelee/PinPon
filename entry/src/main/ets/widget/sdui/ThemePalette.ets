import { ThemePreset, WidgetDsl } from '../model/WidgetDsl';
import { formatRemainText } from '../../pet/CatReminderService';
import { formBindingData } from '@kit.FormKit';
import { fileIo } from '@kit.CoreFileKit';

export interface ThemePalette {
  bgStart: string;
  bgEnd: string;
  cardBg: string;
  textPrimary: string;
  textSecondary: string;
  accent: string;
  trackColor: string;
  buttonBg: string;
  buttonText: string;
}

/**
 * 6 套原生感预设色板：AI 只能指定 preset + accentColor，
 * 前景色、轨道色、按钮文字色全部由端侧固定映射，保证对比度可读。
 */
export function resolveThemePalette(preset: string, accentOverride: string): ThemePalette {
  switch (preset as ThemePreset) {
    case 'sunset_paper':
      return {
        bgStart: '#FFFDF8',
        bgEnd: '#FFD08B',
        cardBg: '#40FFFFFF',
        textPrimary: '#2F2A25',
        textSecondary: '#7E756B',
        accent: '#D48B1C',
        trackColor: '#33D48B1C',
        buttonBg: '#D48B1C',
        buttonText: '#FFFFFF'
      };
    case 'warm_orange':
      return {
        bgStart: '#FFF3E0',
        bgEnd: '#FFE0B2',
        cardBg: '#33FFFFFF',
        textPrimary: '#3E2723',
        textSecondary: '#8D6E63',
        accent: '#F97316',
        trackColor: '#33FB923C',
        buttonBg: '#EA580C',
        buttonText: '#FFFFFF'
      };
    case 'minimal_gray':
      return {
        bgStart: '#F7F7F8',
        bgEnd: '#ECECEF',
        cardBg: '#66FFFFFF',
        textPrimary: '#18181B',
        textSecondary: '#71717A',
        accent: accentOverride || '#52525B',
        trackColor: '#1A18181B',
        buttonBg: '#27272A',
        buttonText: '#FFFFFF'
      };
    case 'midnight_blue':
      return {
        bgStart: '#0F172A',
        bgEnd: '#1E3A8A',
        cardBg: '#26FFFFFF',
        textPrimary: '#F8FAFC',
        textSecondary: '#94A3B8',
        accent: accentOverride || '#38BDF8',
        trackColor: '#26FFFFFF',
        buttonBg: '#38BDF8',
        buttonText: '#0F172A'
      };
    case 'forest_green':
      return {
        bgStart: '#052E16',
        bgEnd: '#14532D',
        cardBg: '#26FFFFFF',
        textPrimary: '#F0FDF4',
        textSecondary: '#86EFAC',
        accent: accentOverride || '#4ADE80',
        trackColor: '#2EFFFFFF',
        buttonBg: '#4ADE80',
        buttonText: '#052E16'
      };
    case 'cream_white':
      return {
        bgStart: '#FFFBEB',
        bgEnd: '#FEF3C7',
        cardBg: '#80FFFFFF',
        textPrimary: '#422006',
        textSecondary: '#92400E',
        accent: accentOverride || '#D97706',
        trackColor: '#26D97706',
        buttonBg: '#B45309',
        buttonText: '#FFFFFF'
      };
    case 'plum_glass':
    default:
      return {
        bgStart: '#6B1148',
        bgEnd: '#2A0624',
        cardBg: '#2EFFFFFF',
        textPrimary: '#FFFFFF',
        textSecondary: '#D8BFD8',
        accent: '#FFFFFF',
        trackColor: '#33FFFFFF',
        buttonBg: '#2FA8F5',
        buttonText: '#FFFFFF'
      };
  }
}

/**
 * 将校验后的 DSL 拍平为可序列化原语集合，作为 createFormBindingData / updateForm 载荷。
 * 注意：所有字段都是 string / number，确保 ArkTS 卡片 LocalStorage 订阅稳定。
 */
export function toBindingPayload(dsl: WidgetDsl, extraFields: Record<string, Object> = {}): Record<string, Object> {
  const payload: Record<string, Object> = {
    'widgetId': dsl.widgetId,
    'botId': dsl.botId,
    'template': dsl.template,
    'size': dsl.size,
    'cardSize': dsl.size,
    'title': dsl.title,
    'preset': dsl.theme.preset,
    'accentColor': dsl.theme.accentColor,
    'current': dsl.data.current,
    'target': dsl.data.target,
    'unit': dsl.data.unit,
    'subtitle': dsl.data.subtitle,
    'insight': dsl.data.insight,
    'trendJson': JSON.stringify(dsl.data.trendValues),
    'actionType': dsl.action.type,
    'step': dsl.action.step,
    'nextTriggerAt': dsl.data.nextTriggerAt,
    'nextTriggerText': dsl.data.nextTriggerAt > 0 ? formatRemainText(dsl.data.nextTriggerAt - Date.now()) : '',
    'tasksJson': dsl.data.tasksJson,
    'photoUri': dsl.data.photoUri,
    'photoFrame': dsl.data.photoFrame,
    'imageZoom': dsl.data.imageZoom,
    'imageFit': dsl.data.imageFit,
    'customSpecJson': dsl.data.customSpecJson,
    'stickerSpecJson': dsl.data.stickerSpecJson,
    'stickerSpecJson': dsl.data.stickerSpecJson,
    'motionType': dsl.data.motionType,
    'particleType': dsl.data.particleType,
    'weatherTitle': dsl.data.weatherTitle,
    'weatherIcon': dsl.data.weatherIcon,
    'leadText': dsl.data.leadText,
    'planText': dsl.data.planText,
    'laterText': dsl.data.laterText,
    'updatedAt': Date.now()
  };
  const keys = Object.keys(extraFields);
  for (let i = 0; i < keys.length; i++) {
    payload[keys[i]] = extraFields[keys[i]];
  }
  return payload;
}

/**
 * 构造可推到桌面的 FormBindingData：在 toBindingPayload 基础上，
 * 若卡片带本地照片（photo_frame），把文件描述符塞进 formImages，
 * 桌面 Form 进程用 Image('memory://photo') 加载（跨进程读应用沙箱无权限）。
 */
export function buildFormBinding(dsl: WidgetDsl): formBindingData.FormBindingData {
  const payload = toBindingPayload(dsl);
  const uri = dsl.data.photoUri;
  if (uri !== undefined && uri !== null && uri.length > 0) {
    try {
      const path = uri.startsWith('file://') ? uri.substring(7) : uri;
      const file = fileIo.openSync(path, fileIo.OpenMode.READ_ONLY);
      const images: Record<string, number> = { 'photo': (file as fileIo.File).fd };
      payload['formImages'] = images;
      // 桌面端用 memory://photo 引用，覆盖原沙箱路径
      payload['photoUri'] = 'memory://photo';
    } catch (e) {
      // 打开失败则保留原路径，桌面端显示占位
    }
  }
  return formBindingData.createFormBindingData(payload);
}
