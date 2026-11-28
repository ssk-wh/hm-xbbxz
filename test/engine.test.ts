import assert from 'node:assert/strict';
import test from 'node:test';
import { GameEngine } from '../entry/src/main/ets/game/engine';
import { enemy, level, strike, tower } from './fixtures';

function createEngine(): GameEngine {
  return new GameEngine(level, [tower], [enemy], [strike]);
}

function advance(engine: GameEngine, seconds: number): void {
  const steps = Math.ceil(seconds / 0.05);
  for (let index = 0; index < steps; index++) {
    engine.update(0.05);
  }
}

test('builds, attacks, rewards and completes a wave', () => {
  const engine = createEngine();
  engine.selectBuild('archer');
  assert.equal(engine.tapSlot('a'), true);
  assert.equal(engine.gold, 50);
  assert.equal(engine.startWave(), true);
  advance(engine, 12);
  assert.equal(engine.phase, 'victory');
  assert.equal(engine.lives, 10);
  assert.equal(engine.gold, 90);
});

test('upgrades and sells a tower with the expected economy', () => {
  const engine = createEngine();
  engine.selectBuild('archer');
  engine.tapSlot('a');
  engine.tapSlot('a');
  assert.equal(engine.upgradeSelected(), true);
  assert.equal(engine.gold, 10);
  assert.equal(engine.selectedTower?.level, 2);
  assert.equal(engine.sellSelected(), true);
  assert.equal(engine.gold, 73);
  assert.equal(engine.towers.length, 0);
});

test('pauses simulation and supports double speed', () => {
  const engine = createEngine();
  engine.startWave();
  engine.togglePause();
  advance(engine, 2);
  assert.equal(engine.enemies.length, 0);
  assert.equal(engine.elapsed, 0);
  engine.togglePause();
  engine.setSpeed(2);
  advance(engine, 0.5);
  assert.ok(engine.elapsed >= 0.99);
});

test('leaking enemies costs lives and can cause defeat', () => {
  const engine = createEngine();
  engine.level.startLives = 1;
  engine.lives = 1;
  engine.startWave();
  advance(engine, 12);
  assert.equal(engine.phase, 'defeat');
  assert.equal(engine.lives, 0);
});

test('active skill damages all enemies and starts cooldown', () => {
  const engine = createEngine();
  engine.startWave();
  advance(engine, 0.6);
  assert.equal(engine.enemies.length, 2);
  assert.equal(engine.castSkill('strike'), true);
  assert.equal(engine.enemies.length, 0);
  assert.equal(engine.castSkill('strike'), false);
  assert.equal(engine.phase, 'victory');
});
