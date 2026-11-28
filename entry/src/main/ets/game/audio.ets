import { common } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { audio } from '@kit.AudioKit';
import { media } from '@kit.MediaKit';
import { BattleEventKind } from './model';

const THROTTLE_MS = 45;

export class GameAudio {
  private pool?: media.SoundPool;
  private readonly soundIds: Map<string, number> = new Map();
  private readonly readySounds: Set<number> = new Set();
  private readonly lastPlayed: Map<string, number> = new Map();
  private enabled: boolean = true;
  private disposed: boolean = false;

  async initialize(context: common.Context, sounds: Map<string, string>): Promise<void> {
    if (this.disposed) {
      return;
    }
    const rendererInfo: audio.AudioRendererInfo = {
      usage: audio.StreamUsage.STREAM_USAGE_MUSIC,
      rendererFlags: 1,
    };
    const pool = await media.createSoundPool(16, rendererInfo);
    if (this.disposed) {
      await pool.release();
      return;
    }
    this.pool = pool;
    pool.on('loadComplete', (soundId: number) => {
      this.readySounds.add(soundId);
    });
    pool.on('error', (error: BusinessError) => {
      console.warn(`SoundPool error: ${error.code}`);
    });

    for (const name of sounds.keys()) {
      if (this.disposed) {
        return;
      }
      const path = sounds.get(name);
      if (path === undefined) {
        continue;
      }
      try {
        const descriptor = await context.resourceManager.getRawFd(path);
        if (this.disposed) {
          return;
        }
        const soundId = await pool.load(descriptor.fd, descriptor.offset, descriptor.length);
        if (this.disposed) {
          return;
        }
        this.soundIds.set(name, soundId);
      } catch (error) {
        console.warn(`Unable to load local sound: ${path}`);
      }
    }
  }

  setEnabled(enabled: boolean): void {
    this.enabled = enabled;
  }

  play(kind: BattleEventKind): void {
    if (!this.enabled || !this.pool) {
      return;
    }
    const now = Date.now();
    const last = this.lastPlayed.get(kind) ?? 0;
    if (now - last < THROTTLE_MS) {
      return;
    }
    const soundId = this.soundIds.get(kind);
    if (soundId === undefined || !this.readySounds.has(soundId)) {
      return;
    }
    const parameters: media.PlayParameters = {
      loop: 0,
      rate: 1,
      leftVolume: 0.7,
      rightVolume: 0.7,
      priority: 0,
    };
    this.pool.play(soundId, parameters, (error: BusinessError | undefined, streamId: number) => {
      if (error) {
        console.warn(`Unable to play sound: ${error.code}`);
      } else {
        this.lastPlayed.set(kind, now);
      }
    });
  }

  async release(): Promise<void> {
    this.disposed = true;
    const pool = this.pool;
    this.pool = undefined;
    this.soundIds.clear();
    this.readySounds.clear();
    this.lastPlayed.clear();
    if (!pool) {
      return;
    }
    pool.off('loadComplete');
    pool.off('error');
    await pool.release();
  }
}
