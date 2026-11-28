import assert from 'node:assert/strict';
import test from 'node:test';
import { GameEngine } from '../entry/src/main/ets/game/engine';
import { BattleEvent, EnemyDefinition, LevelDefinition, SkillDefinition, TowerDefinition } from '../entry/src/main/ets/game/model';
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
  assert.equal(engine.gold, 25);
  assert.equal(engine.startWave(), true);
  advance(engine, 12);
  assert.equal(engine.phase, 'victory');
  assert.equal(engine.lives, 10);
  assert.equal(engine.gold, 39);
  assert.equal(engine.skillEnergy, 100);
});

test('merges and sells a tower with the original fixed refund', () => {
  const engine = createEngine();
  engine.selectBuild('archer');
  engine.tapSlot('a');
  engine.tapSlot('b');
  assert.equal(engine.moveOrMerge('a', 'b'), true);
  assert.equal(engine.gold, 25);
  assert.equal(engine.selectedTower?.level, 2);
  assert.equal(engine.sellSelected(), true);
  assert.equal(engine.gold, 28);
  assert.equal(engine.towers.length, 0);
});

test('caps collected skill energy without adding it to coins', () => {
  const energized: EnemyDefinition = { ...enemy, energy: 900 };
  const engine = new GameEngine(level, [tower], [energized], []);
  engine.selectBuild('archer');
  engine.tapSlot('a');
  engine.startWave();
  advance(engine, 12);
  assert.equal(engine.phase, 'victory');
  assert.equal(engine.gold, 39);
  assert.equal(engine.skillEnergy, 1000);
});

test('uses the persisted coin balance when starting a battle', () => {
  const engine = new GameEngine(level, [tower], [enemy], [], undefined, undefined, 72);
  assert.equal(engine.gold, 72);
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
  const singleEnemyLevel: LevelDefinition = {
    ...level,
    startLives: 1,
    waves: [{
      ...level.waves[0],
      groups: [{ enemyId: 'grunt', count: 1, startTime: 0, interval: 1 }],
    }],
  };
  const engine = new GameEngine(singleEnemyLevel, [tower], [enemy], []);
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
  engine.skillEnergy = 1000;
  assert.equal(engine.castSkill('strike'), true);
  assert.equal(engine.enemies.length, 0);
  assert.equal(engine.skillEnergy, 0);
  assert.equal(engine.castSkill('strike'), false);
  assert.equal(engine.phase, 'victory');
});

test('physical armor reduces damage according to the armor formula', () => {
  const armored: EnemyDefinition = { ...enemy, armor: 100 };
  const singleEnemyLevel: LevelDefinition = {
    ...level,
    waves: [{
      ...level.waves[0],
      groups: [{ enemyId: 'grunt', count: 1, startTime: 0, interval: 1 }],
    }],
  };
  const events: BattleEvent[] = [];
  const engine = new GameEngine(singleEnemyLevel, [tower], [armored], [], (event) => events.push(event));
  engine.selectBuild('archer');
  engine.tapSlot('a');
  engine.startWave();
  advance(engine, 12);
  assert.equal(engine.phase, 'victory');
  assert.equal(events.filter((event) => event.kind === 'hit').length, 5);
});

test('ground towers cannot target flying enemies', () => {
  const flying: EnemyDefinition = { ...enemy, flying: true };
  const singleEnemyLevel: LevelDefinition = {
    ...level,
    waves: [{
      ...level.waves[0],
      groups: [{ enemyId: 'grunt', count: 1, startTime: 0, interval: 1 }],
    }],
  };
  const engine = new GameEngine(singleEnemyLevel, [tower], [flying], []);
  engine.lives = 1;
  engine.selectBuild('archer');
  engine.tapSlot('a');
  engine.startWave();
  advance(engine, 12);
  assert.equal(engine.phase, 'defeat');
  assert.equal(engine.gold, 25);
});

test('splash damage can defeat a clustered group with one impact', () => {
  const splashTower: TowerDefinition = { ...tower, damage: 50, splashRadius: 80 };
  const clusteredLevel: LevelDefinition = {
    ...level,
    waves: [{
      ...level.waves[0],
      groups: [{ enemyId: 'grunt', count: 2, startTime: 0, interval: 0.1 }],
    }],
  };
  const events: BattleEvent[] = [];
  const engine = new GameEngine(clusteredLevel, [splashTower], [enemy], [], (event) => events.push(event));
  engine.selectBuild('archer');
  engine.tapSlot('a');
  engine.startWave();
  advance(engine, 12);
  assert.equal(engine.phase, 'victory');
  assert.equal(events.filter((event) => event.kind === 'shoot').length, 1);
});

test('spawns land air and branch enemies on their original routes', () => {
  const land: EnemyDefinition = { ...enemy, speed: 0 };
  const air: EnemyDefinition = { ...enemy, id: 'air', flying: true, lineType: 1, speed: 0 };
  const branch: EnemyDefinition = { ...enemy, id: 'branch', lineType: 2, speed: 0 };
  const routeLevel: LevelDefinition = {
    ...level,
    path: [{ x: 0, y: 0 }, { x: 100, y: 0 }],
    airPath: [{ x: 0, y: 100 }, { x: 100, y: 100 }],
    branchPath: [{ x: 0, y: 200 }, { x: 100, y: 200 }],
    waves: [{
      ...level.waves[0],
      groups: [
        { enemyId: 'grunt', count: 1, startTime: 0, interval: 1 },
        { enemyId: 'air', count: 1, startTime: 0, interval: 1 },
        { enemyId: 'branch', count: 1, startTime: 0, interval: 1 },
      ],
    }],
  };
  const engine = new GameEngine(routeLevel, [], [land, air, branch], []);
  engine.startWave();
  engine.update(0.05);
  assert.deepEqual(engine.enemies.map((item) => [item.definitionId, item.x, item.y]), [
    ['grunt', 0, 0],
    ['air', 0, 100],
    ['branch', 0, 200],
  ]);
});

test('teleports across original viewport-exit markers without travel time', () => {
  const teleportLevel: LevelDefinition = {
    ...level,
    path: [
      { x: 0, y: 0 },
      { x: 100, y: 0 },
      { x: 1500, y: 0 },
      { x: 200, y: 300 },
      { x: 200, y: 600 },
    ],
    waves: [{
      ...level.waves[0],
      groups: [{ enemyId: 'grunt', count: 1, startTime: 0, interval: 1 }],
    }],
  };
  const engine = new GameEngine(teleportLevel, [], [enemy], []);
  engine.startWave();
  advance(engine, 1.05);
  assert.equal(engine.enemies.length, 1);
  assert.equal(engine.enemies[0].x, 200);
  assert.ok(Math.abs(engine.enemies[0].y - 305) < 0.000001);
  assert.equal(engine.enemies[0].angle, Math.PI / 2);
  advance(engine, 2.95);
  assert.equal(engine.phase, 'victory');
  assert.equal(engine.lives, 9);
});

test('area skills center on the first enemy and use maximum health ratios', () => {
  const areaSkill: SkillDefinition = { ...strike, radius: 80, value: 10 };
  const bossSkill: SkillDefinition = {
    ...strike,
    damageRate: 1,
    bossDamageRate: 0.1,
    value: 0,
  };
  const areaLevel: LevelDefinition = {
    ...level,
    waves: [{
      ...level.waves[0],
      groups: [
        { enemyId: 'grunt', count: 1, startTime: 0, interval: 1 },
        { enemyId: 'grunt', count: 1, startTime: 1, interval: 1 },
      ],
    }],
  };
  const areaEngine = new GameEngine(areaLevel, [], [enemy], [areaSkill]);
  areaEngine.startWave();
  advance(areaEngine, 1.1);
  areaEngine.skillEnergy = 1000;
  assert.equal(areaEngine.castSkill('strike'), true);
  assert.equal(areaEngine.enemies[0].hp, 40);
  assert.equal(areaEngine.enemies[1].hp, 50);

  const boss: EnemyDefinition = { ...enemy, hp: 100, boss: true };
  const bossLevel: LevelDefinition = {
    ...level,
    waves: [{
      ...level.waves[0],
      groups: [{ enemyId: 'grunt', count: 1, startTime: 0, interval: 1 }],
    }],
  };
  const bossEngine = new GameEngine(bossLevel, [], [boss], [bossSkill]);
  bossEngine.startWave();
  bossEngine.update(0.05);
  bossEngine.skillEnergy = 1000;
  assert.equal(bossEngine.castSkill('strike'), true);
  assert.equal(bossEngine.enemies[0].hp, 90);
});

test('multiple waves return to preparation before the final victory', () => {
  const twoWaveLevel: LevelDefinition = {
    ...level,
    waves: [
      { ...level.waves[0], id: '1' },
      { ...level.waves[0], id: '2', name: '第二波' },
    ],
  };
  const engine = new GameEngine(twoWaveLevel, [tower], [enemy], []);
  engine.selectBuild('archer');
  engine.tapSlot('a');
  engine.startWave();
  advance(engine, 12);
  assert.equal(engine.phase, 'preparation');
  assert.equal(engine.currentWaveNumber, 2);
  assert.equal(engine.gold, 39);
  assert.equal(engine.startWave(), true);
  advance(engine, 12);
  assert.equal(engine.phase, 'victory');
  assert.equal(engine.gold, 53);
});
