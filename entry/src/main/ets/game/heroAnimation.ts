export type BattleHeroAnimationState = 'idle' | 'attack' | 'fall';

export interface BattleHeroAnimationFrame {
  atlas: string;
  x: number;
  y: number;
  width: number;
  height: number;
}

export interface BattleHeroAnimationClip {
  duration: number;
  loop: boolean;
  frames: BattleHeroAnimationFrame[];
}

export interface BattleHeroAnimationPoint {
  x: number;
  y: number;
}

export interface BattleHeroAnimationManifest {
  heroId: string;
  fps: number;
  frameSize: number;
  anchor: BattleHeroAnimationPoint;
  drawScale: BattleHeroAnimationPoint;
  clips: Partial<Record<BattleHeroAnimationState, BattleHeroAnimationClip>>;
}

export class BattleHeroAnimationClock {
  private manifest: BattleHeroAnimationManifest | undefined;
  private state: BattleHeroAnimationState = 'idle';
  private elapsed: number = 0;

  setManifest(manifest: BattleHeroAnimationManifest | undefined): void {
    this.manifest = manifest;
    this.reset();
  }

  reset(): void {
    this.state = 'idle';
    this.elapsed = 0;
  }

  play(state: BattleHeroAnimationState): boolean {
    if (!this.manifest?.clips[state] || this.manifest.clips[state]?.frames.length === 0) {
      return false;
    }
    this.state = state;
    this.elapsed = 0;
    return true;
  }

  update(deltaSeconds: number): void {
    const clip = this.manifest?.clips[this.state];
    if (!clip || clip.frames.length === 0) {
      return;
    }
    this.elapsed += Math.max(0, deltaSeconds);
    if (clip.loop) {
      this.elapsed %= Math.max(clip.duration, 1 / this.manifest!.fps);
      return;
    }
    if (this.elapsed < clip.duration) {
      return;
    }
    if (this.state === 'attack') {
      this.state = 'idle';
      this.elapsed = 0;
      return;
    }
    this.elapsed = clip.duration;
  }

  get currentState(): BattleHeroAnimationState {
    return this.state;
  }

  get currentFrame(): BattleHeroAnimationFrame | undefined {
    const manifest = this.manifest;
    const clip = manifest?.clips[this.state];
    if (!manifest || !clip || clip.frames.length === 0) {
      return undefined;
    }
    const index = Math.min(clip.frames.length - 1, Math.floor(this.elapsed * manifest.fps));
    return clip.frames[Math.max(0, index)];
  }
}
