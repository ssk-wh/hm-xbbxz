import assert from 'node:assert/strict';
import test from 'node:test';
import {
  BattleTowerAnimationClock,
  BattleTowerAnimationDirection,
  BattleTowerAnimationManifest,
} from '../entry/src/main/ets/game/towerAnimationClock';

function direction(angle: number, warning: boolean = true): BattleTowerAnimationDirection {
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
  if (warning) {
    clips.attack_enter = { duration: 1, loop: false, frames };
    clips.attack_idle = { duration: 1, loop: true, frames };
    clips.attack_leave = { duration: 1, loop: false, frames };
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

test('battle tower exposes the packaged initial direction for smooth aiming', () => {
  const clock = new BattleTowerAnimationClock();
  const towerManifest = manifest();
  towerManifest.directions[0].angle = 2.86;
  clock.setManifest(towerManifest);
  assert.equal(clock.initialDirectionAngle, 2.86);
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

test('attack warning enters and loops while a target remains in range', () => {
  const clock = new BattleTowerAnimationClock();
  clock.setManifest(manifest());
  clock.setWarning(true);
  assert.equal(clock.currentState, 'attack_enter');
  clock.update(0.6);
  assert.equal(clock.currentState, 'attack_enter');
  clock.update(0.5);
  assert.equal(clock.currentState, 'attack_idle');
  clock.update(0.6);
  assert.equal(clock.currentFrame?.x, 32);
  clock.update(0.6);
  assert.equal(clock.currentFrame?.x, 0);
});

test('warning tower holds the attack pose until its target leaves', () => {
  const clock = new BattleTowerAnimationClock();
  clock.setManifest(manifest());
  clock.setWarning(true);
  clock.play('attack');
  clock.update(0.6);
  assert.equal(clock.currentState, 'attack');
  assert.equal(clock.currentFrame?.x, 32);
  clock.update(0.5);
  assert.equal(clock.currentState, 'attack');
  assert.equal(clock.currentFrame?.x, 64);
  clock.update(1);
  assert.equal(clock.currentFrame?.x, 64);
});

test('leaving warning plays attack_leave and ordinary attack returns to idle', () => {
  const clock = new BattleTowerAnimationClock();
  clock.setManifest(manifest());
  clock.setWarning(true);
  clock.update(1);
  assert.equal(clock.currentState, 'attack_idle');
  clock.setWarning(false);
  assert.equal(clock.currentState, 'attack_leave');
  clock.update(1);
  assert.equal(clock.currentState, 'idle');
  clock.play('attack');
  clock.setWarning(false);
  assert.equal(clock.currentState, 'idle');
  clock.play('attack');
  clock.update(1);
  assert.equal(clock.currentState, 'idle');
});

test('towers without warning clips keep their idle pose while targeting', () => {
  const warningManifest = manifest();
  warningManifest.directions = warningManifest.directions.map((item) => direction(item.angle, false));
  const clock = new BattleTowerAnimationClock();
  clock.setManifest(warningManifest);
  clock.setWarning(true);
  assert.equal(clock.currentState, 'idle');
});

test('ordinary towers preserve idle and attack timing while warning remains false', () => {
  const warningManifest = manifest();
  warningManifest.directions = warningManifest.directions.map((item) => direction(item.angle, false));
  const clock = new BattleTowerAnimationClock();
  clock.setManifest(warningManifest);
  clock.update(0.6);
  assert.equal(clock.currentFrame?.x, 32);
  clock.setWarning(false);
  clock.update(0.1);
  assert.equal(clock.currentFrame?.x, 32);
  clock.play('attack');
  clock.setWarning(false);
  clock.setWarning(false);
  assert.equal(clock.currentState, 'attack');
  clock.update(0.6);
  assert.equal(clock.currentFrame?.x, 32);
  clock.update(0.5);
  assert.equal(clock.currentState, 'idle');
});

test('missing tower animation metadata falls back without throwing', () => {
  const clock = new BattleTowerAnimationClock();
  clock.setManifest(undefined);
  clock.setDirection(1);
  clock.setWarning(true);
  assert.equal(clock.play('attack'), false);
  clock.update(1);
  assert.equal(clock.currentFrame, undefined);
});
