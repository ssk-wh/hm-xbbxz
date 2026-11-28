import assert from 'node:assert/strict';
import { existsSync, readFileSync, statSync } from 'node:fs';
import path from 'node:path';
import test from 'node:test';

const ASSET_ROOT = path.join(process.cwd(), 'entry/src/main/resources/rawfile');
const HERO_IDS = [
  1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12,
  7001, 7002, 7003, 7004, 7005, 7006,
  8001, 8002, 8003, 8004, 8005, 8006,
];
const HERO_IDS_WITHOUT_PARTICLES = new Set([5, 7004]);

interface FrameRecord {
  atlas: string;
  x: number;
  y: number;
  width: number;
  height: number;
}

interface ClipRecord {
  duration: number;
  loop: boolean;
  frames: FrameRecord[];
}

interface ManifestRecord {
  heroId: string;
  fps: number;
  frameSize: number;
  anchor: { x: number; y: number };
  drawScale: { x: number; y: number };
  particles: {
    affectedFrames: number;
    particleDraws: number;
    emitterCount: number;
    droppedParticles: number;
    warnings: string[];
    byState: Record<string, { affectedFrames: number; totalFrames: number; particleDraws: number }>;
  };
  clips: Record<string, ClipRecord>;
}

function pngSize(file: string): { width: number; height: number } {
  const data = readFileSync(file);
  assert.deepEqual([...data.subarray(0, 8)], [137, 80, 78, 71, 13, 10, 26, 10]);
  return { width: data.readUInt32BE(16), height: data.readUInt32BE(20) };
}

test('ships bounded battle animation atlases for all 24 original heroes', () => {
  for (const heroId of HERO_IDS) {
    const hero = `hero_${heroId}`;
    const directory = path.join(ASSET_ROOT, 'game_assets/hero_battle_animations', hero);
    const manifestPath = path.join(directory, `${hero}.json`);
    assert.equal(existsSync(manifestPath), true, `${hero} manifest is missing`);
    const manifest = JSON.parse(readFileSync(manifestPath, 'utf8')) as ManifestRecord;
    assert.equal(manifest.heroId, hero);
    assert.equal(manifest.fps, 15);
    assert.ok(manifest.frameSize >= 192 && manifest.frameSize <= 320);
    assert.ok(manifest.anchor.x > 0 && manifest.anchor.x < manifest.frameSize);
    assert.ok(manifest.anchor.y > 0 && manifest.anchor.y < manifest.frameSize);
    assert.ok(Math.abs(manifest.drawScale.x - 0.9375) < 1e-6);
    assert.equal(manifest.drawScale.y, 1);
    assert.ok(manifest.particles, `${hero} particle report is missing`);
    assert.ok(manifest.particles.affectedFrames >= 0);
    assert.ok(manifest.particles.particleDraws >= 0);
    assert.ok(manifest.particles.emitterCount >= 0);
    assert.ok(manifest.particles.droppedParticles >= 0);
    assert.ok(Array.isArray(manifest.particles.warnings));
    assert.ok(manifest.particles.warnings.every((warning) => typeof warning === 'string'));
    if (HERO_IDS_WITHOUT_PARTICLES.has(heroId)) {
      assert.equal(manifest.particles.emitterCount, 0, `${hero} should not have particle emitters`);
    } else {
      assert.ok(manifest.particles.emitterCount > 0, `${hero} particle emitters are missing`);
      assert.ok(manifest.particles.affectedFrames > 0, `${hero} particle frames are missing`);
      assert.ok(manifest.particles.particleDraws > 0, `${hero} particle draws are missing`);
      if (heroId === 11) {
        assert.ok(manifest.particles.byState.attack.affectedFrames > 0, `${hero} attack burst particles are missing`);
      }
    }

    for (const state of ['idle', 'attack', 'fall']) {
      const clip = manifest.clips[state];
      assert.ok(clip, `${hero} ${state} clip is missing`);
      assert.equal(clip.loop, state === 'idle');
      assert.ok(clip.duration > 0);
      assert.equal(clip.frames.length, Math.ceil(clip.duration * manifest.fps - 1e-6));
      const atlasPath = path.join(ASSET_ROOT, clip.frames[0].atlas);
      assert.equal(clip.frames[0].atlas, `game_assets/hero_battle_animations/${hero}/${state}.png`);
      assert.equal(existsSync(atlasPath), true, `${hero} ${state} atlas is missing`);
      assert.ok(statSync(atlasPath).size > 1000);
      const size = pngSize(atlasPath);
      assert.equal(size.width, 8 * manifest.frameSize);
      assert.equal(size.height, Math.ceil(clip.frames.length / 8) * manifest.frameSize);
      for (const frame of clip.frames) {
        assert.equal(frame.atlas, clip.frames[0].atlas);
        assert.equal(frame.width, manifest.frameSize);
        assert.equal(frame.height, manifest.frameSize);
        assert.ok(frame.x >= 0 && frame.y >= 0);
        assert.ok(frame.x + frame.width <= size.width);
        assert.ok(frame.y + frame.height <= size.height);
      }
    }
  }
});
