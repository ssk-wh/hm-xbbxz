import { common } from '@kit.AbilityKit';
import { image } from '@kit.ImageKit';
import { util } from '@kit.ArkTS';

export class GameAssets {
  private readonly bitmaps: Map<string, ImageBitmap> = new Map();
  private readonly context: common.Context;
  private disposed: boolean = false;

  constructor(context: common.Context) {
    this.context = context;
  }

  /**
   * 批量加载位图。
   *
   * `maxWidth` > 0 时按「保持宽高比、宽度不超过 maxWidth」解码：4K 地图（3840×2160）
   * 直接解码成 RGBA 要 33MB，真机上会被系统回收导致战斗中途背景整块消失，
   * 因此地图按实际使用分辨率（竖屏可见宽度约 266 关卡单位，1920 宽足够）解码。
   */
  async load(paths: string[], maxWidth: number = 0): Promise<void> {
    if (this.disposed) {
      return;
    }
    const manager = this.context.resourceManager;
    for (const path of paths) {
      if (path.length === 0 || this.bitmaps.has(path)) {
        continue;
      }
      try {
        const data = await manager.getRawFileContent(path);
        if (this.disposed) {
          return;
        }
        const source = image.createImageSource(data.buffer as ArrayBuffer);
        let pixelMap: image.PixelMap | undefined;
        try {
          const options = this.decodingOptions(source, maxWidth);
          pixelMap = options ? await source.createPixelMap(options) : await source.createPixelMap();
          if (this.disposed) {
            return;
          }
          const bitmap = new ImageBitmap(pixelMap);
          pixelMap = undefined;
          this.bitmaps.set(path, bitmap);
        } finally {
          pixelMap?.release();
          source.release();
        }
      } catch (error) {
        console.warn(`Unable to load local asset: ${path}`);
      }
    }
  }

  /** 生成按宽度上限缩放的解码参数；不需要缩放时返回 undefined。 */
  private decodingOptions(source: image.ImageSource, maxWidth: number): image.DecodingOptions | undefined {
    if (maxWidth <= 0) {
      return undefined;
    }
    try {
      const info = source.getImageInfoSync();
      const width = info.size.width;
      const height = info.size.height;
      if (width <= maxWidth || height <= 0) {
        return undefined;
      }
      const options: image.DecodingOptions = {
        desiredSize: { width: maxWidth, height: Math.max(1, Math.round(maxWidth * height / width)) },
      };
      return options;
    } catch (error) {
      return undefined;
    }
  }

  async loadText(path: string): Promise<string | undefined> {
    if (this.disposed || path.length === 0) {
      return undefined;
    }
    try {
      const data = await this.context.resourceManager.getRawFileContent(path);
      if (this.disposed) {
        return undefined;
      }
      return new util.TextDecoder('utf-8').decodeToString(data);
    } catch (error) {
      console.warn(`Unable to load local text asset: ${path}`);
      return undefined;
    }
  }

  unload(paths: string[]): void {
    for (const path of paths) {
      const bitmap = this.bitmaps.get(path);
      if (bitmap) {
        bitmap.close();
        this.bitmaps.delete(path);
      }
    }
  }

  get(path: string): ImageBitmap | undefined {
    return this.bitmaps.get(path);
  }

  release(): void {
    this.disposed = true;
    for (const bitmap of this.bitmaps.values()) {
      bitmap.close();
    }
    this.bitmaps.clear();
  }
}
