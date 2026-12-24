/**
 * 相框卡选图服务：调系统相册选图，复制到应用沙箱（永久路径），创建 photo_frame 卡片。
 * 注意：PhotoViewPicker 返回的是临时授权 URI，必须复制到沙箱，否则桌面进程读不到。
 */

import { common } from '@kit.AbilityKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { fileIo } from '@kit.CoreFileKit';
import { WidgetRepository } from './WidgetRepository';
import { createDefaultWidget } from '../model/WidgetDsl';

/** 把选中的图片复制到应用沙箱 filesDir，返回永久路径（失败返回空串） */
function copyToSandbox(context: common.UIAbilityContext, uri: string): string {
  try {
    const src = fileIo.openSync(uri, fileIo.OpenMode.READ_ONLY);
    const fileName = `frame_${Date.now().toString(36)}.jpg`;
    const destPath = `${context.filesDir}/${fileName}`;
    const dst = fileIo.openSync(destPath, fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE);
    const buf = new ArrayBuffer(1024 * 1024);
    let readLen = 0;
    while ((readLen = fileIo.readSync(src.fd, buf)) > 0) {
      fileIo.writeSync(dst.fd, buf, { length: readLen });
    }
    fileIo.closeSync(src);
    fileIo.closeSync(dst);
    return destPath;
  } catch (e) {
    return '';
  }
}

/** 只选图：调系统相册选一张照片并复制到沙箱，返回永久路径（取消/失败返回空串） */
export async function pickPhotoUri(context: common.UIAbilityContext): Promise<string> {
  try {
    const picker = new photoAccessHelper.PhotoViewPicker();
    const options = new photoAccessHelper.PhotoSelectOptions();
    options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE;
    options.maxSelectNumber = 1;
    const result = await picker.select(options);
    if (result === null || result.photoUris === null || result.photoUris.length === 0) {
      return '';
    }
    return copyToSandbox(context, result.photoUris[0]);
  } catch (e) {
    return '';
  }
}

/** 用已选好的沙箱照片，按样式创建相框卡并返回 widgetId */
export async function createFrameWithPhoto(
  context: common.UIAbilityContext,
  sandboxPath: string,
  frame: string = 'polaroid'
): Promise<string> {
  if (sandboxPath.length === 0) {
    return '';
  }
  const repo = WidgetRepository.getInstance(context);
  const id = `w_photo_${Date.now().toString(36)}`;
  const dsl = createDefaultWidget(id, 'photo_frame');
  dsl.data.photoUri = sandboxPath;
  dsl.data.photoFrame = frame;
  dsl.title = frame === 'poster' ? '照片海报' : (frame === 'desk_calendar' ? '照片台历' : '照片相框');
  await repo.saveWidget(dsl);
  return id;
}

/** 兼容旧接口：选图 + 创建（保留以防其他调用方） */
export async function pickPhotoAndCreateFrame(
  context: common.UIAbilityContext,
  frame: string = 'polaroid'
): Promise<string> {
  const uri = await pickPhotoUri(context);
  return createFrameWithPhoto(context, uri, frame);
}
