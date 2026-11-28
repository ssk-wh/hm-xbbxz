import { common } from '@kit.AbilityKit';
import { image } from '@kit.ImageKit';

export class GameAssets {
  private readonly bitmaps: Map<string, ImageBitmap> = new Map();

  constructor(private readonly context: common.Context) {}

  async load(paths: string[]): Promise<void> {
    const manager = this.context.resourceManager;
    for (const path of paths) {
      if (path.length === 0 || this.bitmaps.has(path)) {
        continue;
      }
      try {
        const data = await manager.getRawFileContent(path);
        const source = image.createImageSource(data.buffer as ArrayBuffer);
        const pixelMap = await source.createPixelMap();
        this.bitmaps.set(path, new ImageBitmap(pixelMap));
        pixelMap.close();
        source.release();
      } catch (error) {
        console.warn(`Unable to load local asset: ${path}`);
      }
    }
  }

  get(path: string): ImageBitmap | undefined {
    return this.bitmaps.get(path);
  }

  release(): void {
    for (const bitmap of this.bitmaps.values()) {
      bitmap.close();
    }
    this.bitmaps.clear();
  }
}
