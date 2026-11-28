import assert from 'node:assert/strict';
import test from 'node:test';
import {
  BattleHeroAnimationClock,
  BattleHeroAnimationManifest,
} from '../entry/src/main/ets/game/heroAnimationClock';

function manifest(): BattleHeroAnimationManifest {
  const frames = [0, 1, 2].map((index) => ({
    atlas: 'idle.png',
    x: index * 32,
    y: 0,
    width: 32,
    height: 32,
  }));
  return {
    heroId: 'hero_10',
    fps: 2,
    frameSize: 32,
    anchor: { x: 16, y: 20 },
    drawScale: { x: 1, y: 1 },
    clips: {
      idle: { duration: 1.5, loop: true, frames },
      attack: { duration: 1, loop: false, frames },
      fall: { duration: 1, loop: false, frames },
    },
  };
}

test('battle hero idle loops at the packaged frame rate', () => {
  const clock = new BattleHeroAnimationClock();
  clock.setManifest(manifest());
  assert.equal(clock.currentFrame?.x, 0);
  clock.update(0.6);
  assert.equal(clock.currentFrame?.x, 32);
  clock.update(1);
  assert.equal(clock.currentFrame?.x, 0);
});

test('skill attack plays once and returns to idle', () => {
  const clock = new BattleHeroAnimationClock();
  clock.setManifest(manifest());
  assert.equal(clock.play('attack'), true);
  clock.update(0.6);
  assert.equal(clock.currentState, 'attack');
  assert.equal(clock.currentFrame?.x, 32);
  clock.update(0.5);
  assert.equal(clock.currentState, 'idle');
  assert.equal(clock.currentFrame?.x, 0);
});

test('fall holds its final frame instead of looping', () => {
  const clock = new BattleHeroAnimationClock();
  clock.setManifest(manifest());
  clock.play('fall');
  clock.update(5);
  assert.equal(clock.currentState, 'fall');
  assert.equal(clock.currentFrame?.x, 64);
});

test('reset returns a restarted battle to the first idle frame', () => {
  const clock = new BattleHeroAnimationClock();
  clock.setManifest(manifest());
  clock.play('attack');
  clock.update(0.6);
  clock.reset();
  assert.equal(clock.currentState, 'idle');
  assert.equal(clock.currentFrame?.x, 0);
});

test('missing animation metadata falls back without throwing', () => {
  const clock = new BattleHeroAnimationClock();
  clock.setManifest(undefined);
  assert.equal(clock.play('attack'), false);
  clock.update(1);
  assert.equal(clock.currentFrame, undefined);
});
