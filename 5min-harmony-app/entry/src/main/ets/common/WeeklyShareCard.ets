/**
 * Brand-green weekly share image + system share (align Android / iOS).
 * Falls back to text share, then clipboard, when image/system share is unavailable.
 */
import { common } from '@kit.AbilityKit';
import { systemShare } from '@kit.ShareKit';
import { uniformTypeDescriptor as utd } from '@kit.ArkData';
import { fileIo, fileUri } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { pasteboard, BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const LOG_DOMAIN = 0x5f1d;
const LOG_TAG = 'WeeklyShareCard';
const CARD_W = 720;
const CARD_H = 420;

export class WeeklyShareCard {
  /**
   * Prefer image + system share; then text system share; then clipboard.
   * Returns: 'image' | 'text' | 'clipboard' | 'failed'
   */
  static async share(
    context: common.UIAbilityContext,
    title: string,
    body: string,
    brand: string = '5min.chat'
  ): Promise<string> {
    const lines = WeeklyShareCard.splitLines(body);
    const pngPath = await WeeklyShareCard.writeTempPng(context, title, lines, brand);
    if (pngPath.length > 0) {
      const ok = await WeeklyShareCard.showSystemShareImage(context, pngPath, title, body);
      if (ok) {
        return 'image';
      }
    }
    const textOk = await WeeklyShareCard.showSystemShareText(context, title, body);
    if (textOk) {
      return 'text';
    }
    const clipOk = await WeeklyShareCard.copyClipboard(body);
    return clipOk ? 'clipboard' : 'failed';
  }

  private static splitLines(body: string): string[] {
    const raw = body.split('\n');
    const out: string[] = [];
    for (let i = 0; i < raw.length; i++) {
      const line = raw[i].trim();
      if (line.length > 0) {
        out.push(line);
      }
    }
    return out;
  }

  private static async writeTempPng(
    context: common.UIAbilityContext,
    title: string,
    lines: string[],
    brand: string
  ): Promise<string> {
    try {
      const offscreen = new OffscreenCanvas(CARD_W, CARD_H);
      const ctx = offscreen.getContext('2d');
      if (!ctx) {
        return '';
      }
      const grad = ctx.createLinearGradient(0, 0, CARD_W, CARD_H);
      grad.addColorStop(0, '#EEF6F1');
      grad.addColorStop(1, '#DFF0E6');
      ctx.fillStyle = grad;
      ctx.fillRect(0, 0, CARD_W, CARD_H);

      ctx.fillStyle = '#1F2A24';
      ctx.font = '36px sans-serif';
      ctx.fillText(WeeklyShareCard.clip(title, 36), 48, 80);

      ctx.fillStyle = '#5F6F66';
      ctx.font = '22px sans-serif';
      let y = 140;
      const maxLines = Math.min(6, lines.length);
      for (let i = 0; i < maxLines; i++) {
        ctx.fillText(WeeklyShareCard.clip(lines[i], 48), 48, y);
        y += 36;
      }

      ctx.fillStyle = '#2F9A68';
      ctx.font = '20px sans-serif';
      ctx.fillText(WeeklyShareCard.clip(brand, 40), 48, 380);

      const pixelMap: image.PixelMap = ctx.getPixelMap(0, 0, CARD_W, CARD_H);
      const dir = `${context.cacheDir}/share`;
      try {
        fileIo.mkdirSync(dir);
      } catch (_) {
      }
      const path = `${dir}/5min-weekly-share.png`;
      try {
        fileIo.unlinkSync(path);
      } catch (_) {
      }
      let file: fileIo.File | undefined = undefined;
      try {
        file = fileIo.openSync(path, fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE);
        const packer = image.createImagePacker();
        const opts: image.PackingOption = { format: 'image/png', quality: 92 };
        await packer.packToFile(pixelMap, file.fd, opts);
      } finally {
        if (file) {
          fileIo.closeSync(file);
        }
        try {
          pixelMap.release();
        } catch (_) {
        }
      }
      return path;
    } catch (e) {
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'writeTempPng failed %{public}s', JSON.stringify(e));
      return '';
    }
  }

  private static clip(s: string, max: number): string {
    if (s.length <= max) {
      return s;
    }
    return s.substring(0, max);
  }

  private static async showSystemShareImage(
    context: common.UIAbilityContext,
    path: string,
    title: string,
    description: string
  ): Promise<boolean> {
    try {
      const utdTypeId = utd.getUniformDataTypeByFilenameExtension('.png', utd.UniformDataType.IMAGE);
      const uri = fileUri.getUriFromPath(path);
      const shareData = new systemShare.SharedData({
        utd: utdTypeId,
        uri: uri,
        title: title,
        description: description
      });
      const controller = new systemShare.ShareController(shareData);
      await controller.show(context, {
        selectionMode: systemShare.SelectionMode.SINGLE,
        previewMode: systemShare.SharePreviewMode.DETAIL
      });
      return true;
    } catch (e) {
      const err = e as BusinessError;
      hilog.warn(LOG_DOMAIN, LOG_TAG, `showSystemShareImage ${err.code} ${err.message}`);
      return false;
    }
  }

  private static async showSystemShareText(
    context: common.UIAbilityContext,
    title: string,
    body: string
  ): Promise<boolean> {
    try {
      const shareData = new systemShare.SharedData({
        utd: utd.UniformDataType.TEXT,
        content: body,
        title: title,
        description: body
      });
      const controller = new systemShare.ShareController(shareData);
      await controller.show(context, {
        selectionMode: systemShare.SelectionMode.SINGLE,
        previewMode: systemShare.SharePreviewMode.DETAIL
      });
      return true;
    } catch (e) {
      const err = e as BusinessError;
      hilog.warn(LOG_DOMAIN, LOG_TAG, `showSystemShareText ${err.code} ${err.message}`);
      return false;
    }
  }

  private static async copyClipboard(text: string): Promise<boolean> {
    try {
      const systemPasteboard = pasteboard.getSystemPasteboard();
      const pasteData = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text);
      await systemPasteboard.setData(pasteData);
      return true;
    } catch (_) {
      return false;
    }
  }
}
