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

  async load(paths: string[]): Promise<void> {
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
          pixelMap = await source.createPixelMap();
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
