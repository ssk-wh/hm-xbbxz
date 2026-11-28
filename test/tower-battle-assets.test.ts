import assert from 'node:assert/strict';
import { existsSync, readFileSync, readdirSync } from 'node:fs';
import path from 'node:path';
import test from 'node:test';

const ASSET_ROOT = path.join(process.cwd(), 'entry/src/main/resources/rawfile');
const ANIMATION_ROOT = path.join(ASSET_ROOT, 'game_assets/tower_battle_animations');
const TOWER_SOURCES: Record<number, string> = {
  1: 'tower_normal_a',
  2: 'tower_normal_b',
  3: 'tower_normal_c',
  4: 'tower_normal_s',
  5: 'tower_normal_s1',
  6: 'tower_normal_s2',
  11: 'tower_missile_a',
  12: 'tower_missile_b',
  13: 'tower_missile_c',
  14: 'tower_missile_s',
  15: 'tower_missile_s1',
  16: 'tower_missile_s2',
  21: 'tower_poison_a',
  22: 'tower_poison_b',
  23: 'tower_poison_c',
  24: 'tower_poison_s',
  25: 'tower_poison_s1',
  26: 'tower_poison_s2',
  31: 'tower_frozen_a',
  32: 'tower_frozen_b',
  33: 'tower_frozen_c',
  34: 'tower_frozen_s',
  35: 'tower_frozen_s1',
  36: 'tower_frozen_s2',
};
const TOWER_IDS = Object.keys(TOWER_SOURCES).map(Number);
const TOWER_VARIANTS: Record<string, { baseTowerId: number; bundle: string }> = {
  tower_frozen_s1_1: { baseTowerId: 35, bundle: 'res_tower.835676363' },
  tower_frozen_s2_1: { baseTowerId: 36, bundle: 'res_tower.835676363' },
  tower_frozen_s_1: { baseTowerId: 34, bundle: 'res_tower.835676363' },
  tower_missile_s1_1: { baseTowerId: 15, bundle: 'res_tower.835676363' },
  tower_missile_s2_1: { baseTowerId: 16, bundle: 'res_tower.835676363' },
  tower_missile_s_1: { baseTowerId: 14, bundle: 'res_tower.835676363' },
  tower_normal_s1_1: { baseTowerId: 5, bundle: 'res_tower.835676363' },
  tower_normal_s2_1: { baseTowerId: 6, bundle: 'res_tower.835676363' },
  tower_normal_s_1: { baseTowerId: 4, bundle: 'res_tower.835676363' },
  tower_poison_s1_1: { baseTowerId: 25, bundle: 'res_tower.835676363' },
  tower_poison_s2_1: { baseTowerId: 26, bundle: 'res_tower.835676363' },
  tower_poison_s_1: { baseTowerId: 24, bundle: 'res_tower.835676363' },
  tower_frozen_s2_2: { baseTowerId: 36, bundle: 'res_tower2.4278211076' },
  tower_missile_s2_2: { baseTowerId: 16, bundle: 'res_tower2.4278211076' },
  tower_normal_s2_2: { baseTowerId: 6, bundle: 'res_tower2.4278211076' },
  tower_poison_s2_2: { baseTowerId: 26, bundle: 'res_tower2.4278211076' },
};
const TOWER_PACKAGES = [
  ...TOWER_IDS.map((towerId) => ({
    id: `tower_${towerId}`,
    baseTowerId: towerId,
    source: TOWER_SOURCES[towerId],
    bundle: 'res_tower.835676363',
    variant: false,
  })),
  ...Object.entries(TOWER_VARIANTS).map(([id, variant]) => ({
    id,
    baseTowerId: variant.baseTowerId,
    source: id,
    bundle: variant.bundle,
    variant: true,
  })),
];
const FIXED_TOWER_IDS = new Set([3, 14, 34]);
const WARNING_TOWER_IDS = new Set([32, 35, 36]);
const WORLD_DIRECTION_ANGLES = [70, 0, 90, 180, 270];

function screenAngle(worldDegrees: number): number {
  const worldAngle = worldDegrees * Math.PI / 180;
  const x = Math.cos(worldAngle);
  const z = Math.sin(worldAngle);
  return Math.atan2(0.40557977 * (z - x), -Math.sqrt(0.5) * (x + z) * 0.9375);
}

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
  towerId: string;
  baseTowerId?: number;
  fps: number;
  frameSize: number;
  anchor: { x: number; y: number };
  drawScale: { x: number; y: number };
  directions: { angle: number; worldAngle: number; clips: Record<string, ClipRecord> }[];
  particles?: {
    affectedFrames: number;
    particleDraws: number;
    emitterCount: number;
    droppedParticles: number;
    warnings: string[];
    byState: Record<string, { affectedFrames: number; totalFrames: number; particleDraws: number }>;
  };
  source: {
    bundle: string;
    tower: string;
    projectionPixelsPerWorld: number;
    supersampling: number;
    groundOffset: number;
  };
}

function pngSize(file: string): { width: number; height: number } {
  const data = readFileSync(file);
  assert.deepEqual([...data.subarray(0, 8)], [137, 80, 78, 71, 13, 10, 26, 10]);
  return { width: data.readUInt32BE(16), height: data.readUInt32BE(20) };
}

test('ships the 24 default and 16 alternate original tower animation directories', () => {
  const entries = readdirSync(ANIMATION_ROOT, { withFileTypes: true });
  assert.ok(entries.every((entry) => entry.isDirectory()));
  assert.deepEqual(entries.map((entry) => entry.name).sort(),
    TOWER_PACKAGES.map((tower) => tower.id).sort());
});

test('bakes original particles into the five default towers that own particle systems', () => {
  const emitterCounts: Record<number, number> = { 3: 10, 23: 5, 24: 7, 32: 2, 34: 10 };
  for (const [towerId, emitterCount] of Object.entries(emitterCounts)) {
    const tower = `tower_${towerId}`;
    const manifestPath = path.join(ANIMATION_ROOT, tower, `${tower}.json`);
    const manifest = JSON.parse(readFileSync(manifestPath, 'utf8')) as ManifestRecord;
    assert.ok(manifest.particles, `${tower} particle metadata is missing`);
    assert.equal(manifest.particles!.emitterCount, emitterCount);
    assert.ok(manifest.particles!.affectedFrames > 0, `${tower} has no visible particle frames`);
    assert.ok(manifest.particles!.particleDraws >= manifest.particles!.affectedFrames);
    assert.equal(manifest.particles!.warnings.some((warning) => warning.includes('falls back to billboard quad')), false,
      `${tower} still has an unresolved particle mesh`);
    for (const direction of manifest.directions) {
      for (const state of Object.keys(direction.clips)) {
        const report = manifest.particles!.byState[state];
        assert.ok(report, `${tower} ${state} particle report is missing`);
        assert.ok(report.totalFrames > 0);
        if (tower === 'tower_23' && state === 'attack') {
          assert.equal(report.affectedFrames, 0, `${tower} attack aura should remain depth-occluded`);
          assert.equal(report.particleDraws, 0);
        } else {
          assert.ok(report.affectedFrames > 0, `${tower} ${state} has no visible particle frames`);
        }
        assert.ok(report.affectedFrames <= report.totalFrames);
      }
    }
  }
});

test('ships bounded directional battle atlases for all 40 original tower packages', () => {
  const pngSizes = new Map<string, { width: number; height: number }>();
  for (const towerPackage of TOWER_PACKAGES) {
    const { id: tower, baseTowerId, source, bundle, variant } = towerPackage;
    const directory = path.join(ANIMATION_ROOT, tower);
    const manifestPath = path.join(directory, `${tower}.json`);
    assert.equal(existsSync(manifestPath), true, `${tower} manifest is missing`);
    const manifest = JSON.parse(readFileSync(manifestPath, 'utf8')) as ManifestRecord;
    assert.equal(manifest.towerId, tower);
    assert.equal(manifest.baseTowerId, variant ? baseTowerId : undefined);
    assert.equal(manifest.fps, 15);
    assert.ok([96, 128, 160, 192, 256].includes(manifest.frameSize));
    assert.deepEqual(manifest.anchor, { x: manifest.frameSize / 2, y: manifest.frameSize / 2 });
    assert.deepEqual(manifest.drawScale, { x: 0.9375, y: 1 });
    assert.equal(manifest.source.bundle, bundle);
    assert.equal(manifest.source.tower, source);
    assert.ok(Math.abs(manifest.source.projectionPixelsPerWorld - 600 / 140) < 1e-9);
    assert.equal(manifest.source.supersampling, 2);
    assert.equal(manifest.source.groundOffset, 0.2);

    const expectedAngles = FIXED_TOWER_IDS.has(baseTowerId) ? [70] : WORLD_DIRECTION_ANGLES;
    assert.equal(manifest.directions.length, expectedAngles.length);
    const expectedFiles = new Set([`${tower}.json`]);
    for (const [directionIndex, direction] of manifest.directions.entries()) {
      assert.ok(Math.abs(direction.worldAngle * 180 / Math.PI - expectedAngles[directionIndex]) < 1e-6);
      assert.ok(Math.abs(direction.angle - screenAngle(expectedAngles[directionIndex])) < 1e-6);
      const expectedStates = WARNING_TOWER_IDS.has(baseTowerId)
        ? ['idle', 'attack', 'attack_enter', 'attack_idle', 'attack_leave']
        : ['idle', 'attack'];
      assert.deepEqual(Object.keys(direction.clips).sort(), expectedStates.sort());
      for (const [state, clip] of Object.entries(direction.clips)) {
        assert.ok(clip.duration > 0);
        assert.equal(clip.loop, state === 'idle' || state === 'attack_idle');
        assert.equal(clip.frames.length, Math.ceil(clip.duration * manifest.fps - 1e-6));
        for (const [frameIndex, frame] of clip.frames.entries()) {
          assert.equal(frame.atlas, `d${directionIndex}_${state}.png`);
          expectedFiles.add(frame.atlas);
          assert.equal(frame.width, manifest.frameSize);
          assert.equal(frame.height, manifest.frameSize);
          assert.equal(frame.x, frameIndex % 8 * manifest.frameSize);
          assert.equal(frame.y, Math.floor(frameIndex / 8) * manifest.frameSize);
          const atlasPath = path.join(directory, frame.atlas);
          assert.equal(existsSync(atlasPath), true, `${tower} ${frame.atlas} is missing`);
          if (!pngSizes.has(atlasPath)) {
            pngSizes.set(atlasPath, pngSize(atlasPath));
          }
          const size = pngSizes.get(atlasPath)!;
          assert.ok(frame.x + frame.width <= size.width);
          assert.ok(frame.y + frame.height <= size.height);
          assert.equal(size.width, 8 * manifest.frameSize);
          assert.equal(size.height, Math.ceil(clip.frames.length / 8) * manifest.frameSize);
        }
      }
    }
    assert.deepEqual(readdirSync(directory).sort(), [...expectedFiles].sort());
  }
});
