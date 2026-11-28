import { GameAssets } from './assets';
import {
  BattleHeroAnimationClock,
  BattleHeroAnimationManifest,
  BattleHeroAnimationState,
} from './heroAnimationClock';

const BATTLE_HERO_ANIMATION_ROOT = 'game_assets/hero_battle_animations';
const ANIMATION_STATES: BattleHeroAnimationState[] = ['idle', 'attack', 'fall'];

export class BattleHeroAnimation {
  private readonly assets: GameAssets;
  private readonly clock: BattleHeroAnimationClock = new BattleHeroAnimationClock();
  private manifest: BattleHeroAnimationManifest | undefined;
  private atlasPaths: string[] = [];

  constructor(assets: GameAssets) {
    this.assets = assets;
  }

  async load(heroId: string): Promise<void> {
    this.release();
    const path = `${BATTLE_HERO_ANIMATION_ROOT}/${heroId}/${heroId}.json`;
    const text = await this.assets.loadText(path);
    if (!text) {
      return;
    }
    let manifest: BattleHeroAnimationManifest;
    try {
      manifest = JSON.parse(text) as BattleHeroAnimationManifest;
    } catch (error) {
      console.warn(`Unable to parse battle hero animation: ${path}`);
      return;
    }
    const paths: string[] = [];
    for (const state of ANIMATION_STATES) {
      const clip = manifest.clips[state];
      if (!clip) {
        continue;
      }
      for (const frame of clip.frames) {
        if (!paths.includes(frame.atlas)) {
          paths.push(frame.atlas);
        }
      }
    }
    await this.assets.load(paths);
    this.manifest = manifest;
    this.atlasPaths = paths;
    this.clock.setManifest(manifest);
  }

  update(deltaSeconds: number, active: boolean, speed: number): void {
    if (active) {
      this.clock.update(deltaSeconds * speed);
    }
  }

  play(state: BattleHeroAnimationState): void {
    this.clock.play(state);
  }

  reset(): void {
    this.clock.reset();
  }

  draw(context: CanvasRenderingContext2D, x: number, y: number, scale: number): boolean {
    const manifest = this.manifest;
    const frame = this.clock.currentFrame;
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
    if (this.atlasPaths.length > 0) {
      this.assets.unload(this.atlasPaths);
      this.atlasPaths = [];
    }
    this.manifest = undefined;
    this.clock.setManifest(undefined);
  }
}
