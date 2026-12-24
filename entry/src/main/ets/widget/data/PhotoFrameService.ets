/**
 * 相框卡选图服务：调系统相册选图，创建 photo_frame 卡片。
 */

import { common } from '@kit.AbilityKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { WidgetRepository } from './WidgetRepository';
import { createDefaultWidget } from '../model/WidgetDsl';

/** 调系统相册选一张照片，创建相框卡并返回 widgetId（取消返回空串） */
export async function pickPhotoAndCreateFrame(
  context: common.UIAbilityContext,
  frame: string = 'polaroid'
): Promise<string> {
  try {
    const picker = new photoAccessHelper.PhotoViewPicker();
    const options = new photoAccessHelper.PhotoSelectOptions();
    options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
    options.maxSelectNumber = 1;
    const result = await picker.select(options);
    if (result === null || result.photoUris === null || result.photoUris.length === 0) {
      return '';
    }
    const uri = result.photoUris[0];
    const repo = WidgetRepository.getInstance(context);
    const id = `w_photo_${Date.now().toString(36)}`;
    const dsl = createDefaultWidget(id, 'photo_frame');
    dsl.data.photoUri = uri;
    dsl.data.photoFrame = frame;
    dsl.title = frame === 'poster' ? '照片海报' : (frame === 'desk_calendar' ? '照片台历' : '照片相框');
    await repo.saveWidget(dsl);
    return id;
  } catch (e) {
    return '';
  }
}
