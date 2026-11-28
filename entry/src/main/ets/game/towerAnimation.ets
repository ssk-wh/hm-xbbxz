import { GameAssets } from './assets';
import {
  BattleTowerAnimationClock,
  BattleTowerAnimationManifest,
  BattleTowerAnimationState,
} from './towerAnimationClock';

const BATTLE_TOWER_ANIMATION_ROOT = 'game_assets/tower_battle_animations';
const ANIMATION_STATES: BattleTowerAnimationState[] = [
  'idle',
  'attack',
  'attack_enter',
  'attack_idle',
  'attack_leave',
];

export class BattleTowerAnimation {
  private readonly assets: GameAssets;
  private manifest: BattleTowerAnimationManifest | undefined;
  private atlasPaths: string[] = [];
  private failed: boolean = false;
  private loadGeneration: number = 0;
  private readonly pendingAtlasPaths: Map<string, number> = new Map();

  constructor(assets: GameAssets) {
    this.assets = assets;
  }

  get ready(): boolean {
    return this.manifest !== undefined && this.manifest.directions.length > 0;
  }

  get animationManifest(): BattleTowerAnimationManifest | undefined {
    return this.manifest;
  }

  async load(towerId: string): Promise<void> {
    if (this.ready || this.failed) {
      return;
    }
    const generation = ++this.loadGeneration;
    this.failed = true;
    const path = `${BATTLE_TOWER_ANIMATION_ROOT}/${towerId}/${towerId}.json`;
    const text = await this.assets.loadText(path);
    if (generation !== this.loadGeneration) {
      return;
    }
    if (!text) {
      return;
    }
    let manifest: BattleTowerAnimationManifest;
    try {
      manifest = JSON.parse(text) as BattleTowerAnimationManifest;
    } catch (error) {
      console.warn(`Unable to parse battle tower animation: ${path}`);
      return;
    }
    if (manifest.fps <= 0 || manifest.directions.length === 0) {
      console.warn(`Invalid battle tower animation: ${path}`);
      return;
    }
    const paths: string[] = [];
    for (const direction of manifest.directions) {
      for (const state of ANIMATION_STATES) {
        const clip = direction.clips[state];
        if (!clip) {
          continue;
        }
        for (const frame of clip.frames) {
          frame.atlas = `${BATTLE_TOWER_ANIMATION_ROOT}/${towerId}/${frame.atlas}`;
          if (!paths.includes(frame.atlas)) {
            paths.push(frame.atlas);
          }
        }
      }
    }
    for (const atlasPath of paths) {
      this.pendingAtlasPaths.set(atlasPath, (this.pendingAtlasPaths.get(atlasPath) ?? 0) + 1);
    }
    try {
      await this.assets.load(paths);
    } finally {
      for (const atlasPath of paths) {
        const count = this.pendingAtlasPaths.get(atlasPath) ?? 0;
        if (count <= 1) {
          this.pendingAtlasPaths.delete(atlasPath);
        } else {
          this.pendingAtlasPaths.set(atlasPath, count - 1);
        }
      }
    }
    if (generation !== this.loadGeneration) {
      const retainedPaths = new Set<string>(this.atlasPaths);
      this.pendingAtlasPaths.forEach((_count: number, pendingPath: string) => {
        retainedPaths.add(pendingPath);
      });
      this.assets.unload(paths.filter((atlasPath) => !retainedPaths.has(atlasPath)));
      return;
    }
    this.manifest = manifest;
    this.atlasPaths = paths;
    this.failed = false;
  }

  createClock(): BattleTowerAnimationClock {
    const clock = new BattleTowerAnimationClock();
    clock.setManifest(this.manifest);
    return clock;
  }

  draw(
    context: CanvasRenderingContext2D,
    clock: BattleTowerAnimationClock,
    x: number,
    y: number,
    scale: number,
  ): boolean {
    const manifest = this.manifest;
    const frame = clock.currentFrame;
    if (!manifest || !frame) {
      return false;
    }
    const bitmap = this.assets.get(frame.atlas);
    if (!bitmap) {
      return false;
    }
    const scaleX = manifest.drawScale.x * scale;
    const scaleY = manifest.drawScale.y * scale;
    const drawX = x - manifest.anchor.x * scaleX;
    const drawY = y - manifest.anchor.y * scaleY;
    context.drawImage(bitmap, frame.x, frame.y, frame.width, frame.height,
      drawX, drawY, frame.width * scaleX, frame.height * scaleY);
    return true;
  }

  release(): void {
    this.loadGeneration++;
    if (this.atlasPaths.length > 0) {
      this.assets.unload(this.atlasPaths);
      this.atlasPaths = [];
    }
    this.manifest = undefined;
    this.failed = false;
  }
}
