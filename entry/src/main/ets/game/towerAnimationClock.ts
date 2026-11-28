export type BattleTowerAnimationState =
  | 'idle'
  | 'attack'
  | 'attack_enter'
  | 'attack_idle'
  | 'attack_leave';

export interface BattleTowerAnimationFrame {
  atlas: string;
  x: number;
  y: number;
  width: number;
  height: number;
}

export interface BattleTowerAnimationClip {
  duration: number;
  loop: boolean;
  frames: BattleTowerAnimationFrame[];
}

export interface BattleTowerAnimationPoint {
  x: number;
  y: number;
}

export interface BattleTowerAnimationDirection {
  angle: number;
  clips: Partial<Record<BattleTowerAnimationState, BattleTowerAnimationClip>>;
}

export interface BattleTowerAnimationManifest {
  towerId: string;
  fps: number;
  frameSize: number;
  anchor: BattleTowerAnimationPoint;
  drawScale: BattleTowerAnimationPoint;
  directions: BattleTowerAnimationDirection[];
}

export class BattleTowerAnimationClock {
  private manifest: BattleTowerAnimationManifest | undefined;
  private state: BattleTowerAnimationState = 'idle';
  private elapsed: number = 0;
  private directionIndex: number = 0;
  private warning: boolean = false;

  setManifest(manifest: BattleTowerAnimationManifest | undefined): void {
    this.manifest = manifest;
    this.directionIndex = 0;
    this.reset();
  }

  reset(): void {
    this.state = 'idle';
    this.elapsed = 0;
    this.warning = false;
  }

  resetDirection(): void {
    this.directionIndex = 0;
  }

  setDirection(angle: number): void {
    const directions = this.manifest?.directions;
    if (!directions || directions.length === 0) {
      return;
    }
    let bestIndex = 0;
    let bestDistance = Number.POSITIVE_INFINITY;
    for (let index = 0; index < directions.length; index++) {
      const difference = Math.atan2(
        Math.sin(angle - directions[index].angle),
        Math.cos(angle - directions[index].angle),
      );
      const distance = Math.abs(difference);
      if (distance < bestDistance) {
        bestDistance = distance;
        bestIndex = index;
      }
    }
    this.directionIndex = bestIndex;
  }

  setWarning(warning: boolean): void {
    this.warning = warning;
    const clips = this.manifest?.directions[this.directionIndex]?.clips;
    const hasWarningClips = !!clips?.attack_enter || !!clips?.attack_idle;
    if (warning && (this.state === 'idle' || this.state === 'attack_leave')) {
      if (!this.play('attack_enter')) {
        this.play('attack_idle');
      }
      return;
    }
    if (!warning && (this.state === 'attack_enter' || this.state === 'attack_idle')) {
      if (!this.play('attack_leave')) {
        this.play('idle');
      }
      return;
    }
    if (!warning && this.state === 'attack' && hasWarningClips) {
      this.play('idle');
    }
  }

  play(state: BattleTowerAnimationState): boolean {
    const clip = this.manifest?.directions[this.directionIndex]?.clips[state];
    if (!clip || clip.frames.length === 0) {
      return false;
    }
    this.state = state;
    this.elapsed = 0;
    return true;
  }

  update(deltaSeconds: number): void {
    const manifest = this.manifest;
    const clip = manifest?.directions[this.directionIndex]?.clips[this.state];
    if (!manifest || !clip || clip.frames.length === 0) {
      return;
    }
    this.elapsed += Math.max(0, deltaSeconds);
    if (clip.loop) {
      this.elapsed %= Math.max(clip.duration, 1 / manifest.fps);
      return;
    }
    if (this.elapsed < clip.duration) {
      return;
    }
    if (this.state === 'attack_idle') {
      this.elapsed = clip.duration;
      return;
    }
    if (this.state === 'attack') {
      if (this.warning) {
        this.elapsed = clip.duration;
      } else {
        this.play('idle');
      }
      return;
    }
    if (this.state === 'attack_enter') {
      if (!this.play('attack_idle')) {
        this.play('idle');
      }
      return;
    }
    this.play('idle');
  }

  get currentState(): BattleTowerAnimationState {
    return this.state;
  }

  get currentDirectionIndex(): number {
    return this.directionIndex;
  }

  get initialDirectionAngle(): number | undefined {
    return this.manifest?.directions[0]?.angle;
  }

  get currentFrame(): BattleTowerAnimationFrame | undefined {
    const manifest = this.manifest;
    const direction = manifest?.directions[this.directionIndex];
    const clip = direction?.clips[this.state] ?? direction?.clips.idle;
    if (!manifest || !clip || clip.frames.length === 0) {
      return undefined;
    }
    const index = Math.min(clip.frames.length - 1, Math.floor(this.elapsed * manifest.fps));
    return clip.frames[Math.max(0, index)];
  }
}
