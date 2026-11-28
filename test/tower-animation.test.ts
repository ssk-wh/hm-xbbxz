import assert from 'node:assert/strict';
import test from 'node:test';
import {
  BattleTowerAnimationClock,
  BattleTowerAnimationDirection,
  BattleTowerAnimationManifest,
} from '../entry/src/main/ets/game/towerAnimationClock';

function direction(angle: number, prepare: boolean = true): BattleTowerAnimationDirection {
  const frames = [0, 1, 2].map((index) => ({
    atlas: `${angle}.png`,
    x: index * 32,
    y: 0,
    width: 32,
    height: 32,
  }));
  const clips: BattleTowerAnimationDirection['clips'] = {
    idle: { duration: 1.5, loop: true, frames },
    attack: { duration: 1, loop: false, frames },
  };
  if (prepare) {
    clips.prepare = { duration: 1, loop: true, frames };
  }
  return { angle, clips };
}

function manifest(): BattleTowerAnimationManifest {
  return {
    towerId: 'tower_32',
    fps: 2,
    frameSize: 32,
    anchor: { x: 16, y: 20 },
    drawScale: { x: 0.9375, y: 1 },
    directions: [
      direction(0),
      direction(Math.PI / 2),
      direction(Math.PI),
      direction(Math.PI * 1.5),
    ],
  };
}

test('battle tower idle loops at the packaged frame rate', () => {
  const clock = new BattleTowerAnimationClock();
  clock.setManifest(manifest());
  assert.equal(clock.currentFrame?.x, 0);
  clock.update(0.6);
  assert.equal(clock.currentFrame?.x, 32);
  clock.update(1);
  assert.equal(clock.currentFrame?.x, 0);
});

test('battle tower selects the nearest direction across the angle wrap', () => {
  const clock = new BattleTowerAnimationClock();
  clock.setManifest(manifest());
  clock.setDirection(-Math.PI / 2);
  assert.equal(clock.currentDirectionIndex, 3);
  assert.equal(clock.currentFrame?.atlas, `${Math.PI * 1.5}.png`);
  clock.setDirection(Math.PI + 0.1);
  assert.equal(clock.currentDirectionIndex, 2);
  clock.resetDirection();
  assert.equal(clock.currentDirectionIndex, 0);
});

test('attack warning loops while a target remains in range', () => {
  const clock = new BattleTowerAnimationClock();
  clock.setManifest(manifest());
  assert.equal(clock.setTargeting(true), undefined);
  assert.equal(clock.currentState, 'prepare');
  clock.update(0.6);
  assert.equal(clock.currentFrame?.x, 32);
  clock.update(0.6);
  assert.equal(clock.currentFrame?.x, 0);
});

test('warning tower returns from attack to prepare while still targeting', () => {
  const clock = new BattleTowerAnimationClock();
  clock.setManifest(manifest());
  clock.setTargeting(true);
  assert.equal(clock.play('attack'), true);
  clock.update(0.6);
  assert.equal(clock.currentState, 'attack');
  assert.equal(clock.currentFrame?.x, 32);
  clock.update(0.5);
  assert.equal(clock.currentState, 'prepare');
  assert.equal(clock.currentFrame?.x, 0);
});

test('leaving warning returns to idle and ordinary attack also returns to idle', () => {
  const clock = new BattleTowerAnimationClock();
  clock.setManifest(manifest());
  clock.setTargeting(true);
  clock.setTargeting(false);
  assert.equal(clock.currentState, 'idle');
  clock.play('attack');
  clock.setTargeting(false);
  assert.equal(clock.currentState, 'idle');
  clock.play('attack');
  clock.update(1);
  assert.equal(clock.currentState, 'idle');
});

test('towers without a warning clip keep their idle pose while targeting', () => {
  const warningManifest = manifest();
  warningManifest.directions = warningManifest.directions.map((item) => direction(item.angle, false));
  const clock = new BattleTowerAnimationClock();
  clock.setManifest(warningManifest);
  clock.setTargeting(true);
  assert.equal(clock.currentState, 'idle');
});

test('missing tower animation metadata falls back without throwing', () => {
  const clock = new BattleTowerAnimationClock();
  clock.setManifest(undefined);
  clock.setDirection(1);
  clock.setTargeting(true);
  assert.equal(clock.play('attack'), false);
  clock.update(1);
  assert.equal(clock.currentFrame, undefined);
});
