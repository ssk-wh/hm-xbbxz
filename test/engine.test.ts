import assert from 'node:assert/strict';
import test from 'node:test';
import { GameEngine, rollAttackDamage } from '../entry/src/main/ets/game/engine';
import {
  BattleEvent,
  BUFF_FROZEN,
  BUFF_INC_DMG,
  BUFF_POISON,
  BUFF_SLOW,
  EnemyDefinition,
  LevelDefinition,
  SkillDefinition,
  TowerDefinition,
} from '../entry/src/main/ets/game/model';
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

function advanceUntilHit(engine: GameEngine, events: BattleEvent[]): void {
  for (let index = 0; index < 100; index++) {
    engine.update(0.05);
    if (events.some((event) => event.kind === 'hit')) {
      return;
    }
  }
  assert.fail('projectile did not hit');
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

test('delays projectiles to the original millisecond timer without extending attack cooldown', () => {
  const delayedTower: TowerDefinition = { ...tower, range: 500, attackDelay: 0.2009, attackInterval: 0.3 };
  const stationary: EnemyDefinition = { ...enemy, hp: 10000, speed: 0 };
  const delayedLevel: LevelDefinition = {
    ...level,
    waves: [{
      ...level.waves[0],
      groups: [{ enemyId: 'grunt', count: 1, startTime: 0, interval: 1 }],
    }],
  };
  const events: BattleEvent[] = [];
  const engine = new GameEngine(delayedLevel, [delayedTower], [stationary], [],
    (event) => events.push(event));
  engine.selectBuild('archer');
  engine.tapSlot('a');
  engine.startWave();

  engine.update(0.05);
  assert.equal(events.filter((event) => event.kind === 'shoot').length, 1);
  assert.equal(engine.projectiles.length, 0);
  assert.ok(engine.towers[0].attackFlash > 0);

  for (let index = 0; index < 4; index++) {
    engine.update(0.05);
  }
  assert.equal(engine.projectiles.length, 1);
  assert.equal(events.filter((event) => event.kind === 'shoot').length, 1);

  for (let index = 0; index < 3; index++) {
    engine.update(0.05);
    if (events.filter((event) => event.kind === 'shoot').length === 2) {
      break;
    }
  }
  assert.equal(events.filter((event) => event.kind === 'shoot').length, 2);
  assert.equal(engine.projectiles.length, 1);
  assert.equal(engine.towers[0].cooldown, 0.3);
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

test('ordinary enemies die from any positive hit regardless of nominal HP', () => {
  const highHp: EnemyDefinition = { ...enemy, hp: 10000 };
  const events: BattleEvent[] = [];
  const engine = new GameEngine(level, [tower], [highHp], [], (event) => events.push(event));
  engine.selectBuild('archer');
  engine.tapSlot('a');
  engine.startWave();
  advance(engine, 12);
  assert.equal(engine.phase, 'victory');
  assert.equal(events.filter((event) => event.kind === 'hit').length, 2);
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

test('area skills center on the first enemy and bosses use maximum health ratios', () => {
  const stationary: EnemyDefinition = { ...enemy, speed: 0 };
  const areaSkill: SkillDefinition = { ...strike, radius: 80, value: 10 };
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
  const areaEngine = new GameEngine(areaLevel, [], [stationary], [areaSkill]);
  areaEngine.startWave();
  advance(areaEngine, 1.1);
  areaEngine.skillEnergy = 1000;
  assert.equal(areaEngine.castSkill('strike'), true);
  assert.equal(areaEngine.enemies.length, 0);

  const bossSkill: SkillDefinition = {
    ...strike,
    damageRate: 1,
    bossDamageRate: 0.1,
    value: 0,
  };
  const boss: EnemyDefinition = { ...enemy, hp: 100, boss: true, speed: 0 };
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

test('rolls original five percent critical hits with fifty percent bonus damage', () => {
  assert.deepEqual(rollAttackDamage(101, 500, 5000, () => 0), {
    amount: 151,
    critical: true,
  });
  assert.deepEqual(rollAttackDamage(101, 500, 5000, () => 0.0499), {
    amount: 151,
    critical: true,
  });
  assert.deepEqual(rollAttackDamage(101, 500, 5000, () => 0.05), {
    amount: 101,
    critical: false,
  });
  assert.deepEqual(rollAttackDamage(101, 500, 5000, () => 0.99), {
    amount: 101,
    critical: false,
  });
});

test('bosses take actual damage plus the current increase rate', () => {
  const boss: EnemyDefinition = { ...enemy, hp: 100, boss: true, speed: 0 };
  const engine = new GameEngine(level, [], [boss], [strike]);
  engine.startWave();
  engine.update(0.05);
  engine.enemies[0].incDamageRate = 0.2;
  engine.skillEnergy = 1000;
  assert.equal(engine.castSkill('strike'), true);
  assert.equal(engine.enemies[0].hp, 40);
});

test('splash victims roll critical damage independently', () => {
  const splashTower: TowerDefinition = {
    ...tower,
    damage: 100,
    attackInterval: 10,
    splashRadius: 80,
    critChance: 500,
    critBonus: 5000,
  };
  const boss: EnemyDefinition = { ...enemy, hp: 10000, boss: true };
  const clusteredLevel: LevelDefinition = {
    ...level,
    waves: [{
      ...level.waves[0],
      groups: [{ enemyId: 'grunt', count: 2, startTime: 0, interval: 0 }],
    }],
  };
  const events: BattleEvent[] = [];
  const rolls = [0, 0.99];
  const engine = new GameEngine(
    clusteredLevel,
    [splashTower],
    [boss],
    [],
    (event) => events.push(event),
    undefined,
    undefined,
    () => rolls.shift() ?? 0.99,
  );
  engine.selectBuild('archer');
  engine.tapSlot('a');
  engine.startWave();
  advanceUntilHit(engine, events);
  assert.deepEqual(engine.enemies.map((item) => item.hp), [9850, 9900]);
});

test('poison queues a half-second tick and rolls its own critical hit on the next frame', () => {
  const poisonTower: TowerDefinition = {
    ...tower,
    damage: 1,
    attackInterval: 10,
    critChance: 500,
    critBonus: 5000,
    attackEffectsByLevel: [
      [{ buffId: BUFF_POISON, duration: 2.6, value: 10 }],
      [],
      [],
    ],
  };
  const boss: EnemyDefinition = { ...enemy, hp: 1000, boss: true };
  const events: BattleEvent[] = [];
  const engine = new GameEngine(
    level,
    [poisonTower],
    [boss],
    [],
    (event) => events.push(event),
    undefined,
    undefined,
    () => 0,
  );
  engine.selectBuild('archer');
  engine.tapSlot('a');
  engine.startWave();
  advanceUntilHit(engine, events);
  assert.equal(engine.enemies[0].hp, 999);
  assert.equal(engine.enemies[0].poisonActive, true);
  assert.equal(engine.enemies[0].poisonRemaining, 2.6);
  for (let index = 0; index < 12 && !engine.enemies[0].poisonTriggered; index++) {
    const hpBeforeTick = engine.enemies[0].hp;
    engine.update(0.05);
    assert.equal(engine.enemies[0].hp, hpBeforeTick);
  }
  assert.equal(engine.enemies[0].poisonTriggered, true);
  advance(engine, 0.05);
  assert.equal(engine.enemies[0].hp, 984);
  assert.equal(engine.enemies[0].poisonTriggered, false);
});

test('refreshing poison preserves elapsed trigger progress', () => {
  const poisonTower: TowerDefinition = {
    ...tower,
    damage: 1,
    attackInterval: 1.1,
    projectileSpeed: 10000,
    attackEffectsByLevel: [
      [{ buffId: BUFF_POISON, duration: 2.6, value: 10 }],
      [],
      [],
    ],
  };
  const boss: EnemyDefinition = { ...enemy, hp: 100000, boss: true };
  const events: BattleEvent[] = [];
  const engine = new GameEngine(level, [poisonTower], [boss], [], (event) => events.push(event));
  engine.selectBuild('archer');
  engine.tapSlot('a');
  engine.startWave();
  advanceUntilHit(engine, events);

  let previousRemaining = 0;
  let previousLastTrigger = 0;
  let hitCount = 1;
  for (let index = 0; index < 40 && hitCount < 2; index++) {
    previousRemaining = engine.enemies[0].poisonRemaining;
    previousLastTrigger = engine.enemies[0].poisonLastTriggerRemaining;
    engine.update(0.05);
    hitCount = events.filter((event) => event.kind === 'hit').length;
  }
  assert.equal(hitCount, 2);
  assert.ok(
    Math.abs(
      engine.enemies[0].poisonLastTriggerRemaining -
      (previousLastTrigger - previousRemaining + 0.05 + 2.6),
    ) < 1e-9,
  );

  let hpAtQueue = engine.enemies[0].hp;
  for (let index = 0; index < 20 && !engine.enemies[0].poisonTriggered; index++) {
    hpAtQueue = engine.enemies[0].hp;
    engine.update(0.05);
    assert.equal(engine.enemies[0].hp, hpAtQueue);
  }
  assert.equal(engine.enemies[0].poisonTriggered, true);
  engine.update(0.05);
  assert.equal(engine.enemies[0].hp, hpAtQueue - 10);
});

test('refreshing poison does not cancel an already queued tick', () => {
  const poisonTower: TowerDefinition = {
    ...tower,
    damage: 1,
    attackInterval: 0.5,
    projectileSpeed: 10000,
    attackEffectsByLevel: [
      [{ buffId: BUFF_POISON, duration: 2.6, value: 10 }],
      [],
      [],
    ],
  };
  const boss: EnemyDefinition = { ...enemy, hp: 100000, boss: true };
  const events: BattleEvent[] = [];
  const engine = new GameEngine(level, [poisonTower], [boss], [], (event) => events.push(event));
  engine.selectBuild('archer');
  engine.tapSlot('a');
  engine.startWave();
  advanceUntilHit(engine, events);

  for (let index = 0; index < 40; index++) {
    engine.update(0.05);
    if (events.filter((event) => event.kind === 'hit').length >= 2) {
      break;
    }
  }
  assert.equal(events.filter((event) => event.kind === 'hit').length, 2);
  assert.equal(engine.enemies[0].poisonTriggered, true);
  const hpBeforeTick = engine.enemies[0].hp;
  engine.update(0.05);
  assert.equal(engine.enemies[0].hp, hpBeforeTick - 10);
});

test('applies slow freeze and extreme cold increase effects', () => {
  const boss: EnemyDefinition = { ...enemy, hp: 1000, boss: true };
  const effectTower = (effects: TowerDefinition['attackEffectsByLevel'][0]): TowerDefinition => ({
    ...tower,
    damage: 1,
    attackInterval: 10,
    attackEffectsByLevel: [effects, [], []],
  });
  const slowEvents: BattleEvent[] = [];
  const slowEngine = new GameEngine(
    level,
    [effectTower([{ buffId: BUFF_SLOW, duration: 2, value: 20 }])],
    [boss],
    [],
    (event) => slowEvents.push(event),
  );
  slowEngine.selectBuild('archer');
  slowEngine.tapSlot('a');
  slowEngine.startWave();
  advanceUntilHit(slowEngine, slowEvents);
  assert.equal(slowEngine.enemies[0].slowRatio, 0.8);
  assert.equal(slowEngine.enemies[0].slowRemaining, 2);

  const frozenEvents: BattleEvent[] = [];
  const frozenEngine = new GameEngine(
    level,
    [effectTower([
      { buffId: BUFF_FROZEN, duration: 0.2 },
      { buffId: BUFF_INC_DMG, duration: 0.5, value: 0.2 },
    ])],
    [boss],
    [],
    (event) => frozenEvents.push(event),
  );
  frozenEngine.selectBuild('archer');
  frozenEngine.tapSlot('a');
  frozenEngine.startWave();
  advanceUntilHit(frozenEngine, frozenEvents);
  assert.equal(frozenEngine.enemies[0].stunRemaining, 0.2);
  assert.equal(frozenEngine.enemies[0].incDamageRate, 0.2);
});

test('refreshes slow and freeze effects on later hits while they are active', () => {
  const boss: EnemyDefinition = { ...enemy, hp: 100000, boss: true };
  const effectTower = (
    effects: TowerDefinition['attackEffectsByLevel'][0],
    attackInterval: number,
  ): TowerDefinition => ({
    ...tower,
    damage: 1,
    attackInterval,
    projectileSpeed: 10000,
    attackEffectsByLevel: [effects, [], []],
  });
  const createEffectEngine = (definition: TowerDefinition): {
    engine: GameEngine;
    events: BattleEvent[];
  } => {
    const events: BattleEvent[] = [];
    const engine = new GameEngine(level, [definition], [boss], [], (event) => events.push(event));
    engine.selectBuild('archer');
    engine.tapSlot('a');
    engine.startWave();
    advanceUntilHit(engine, events);
    return { engine, events };
  };

  const slowed = createEffectEngine(
    effectTower([{ buffId: BUFF_SLOW, duration: 2, value: 20 }], 0.1),
  );
  const slowHitCount = slowed.events.filter((event) => event.kind === 'hit').length;
  for (let index = 0; index < 10; index++) {
    slowed.engine.update(0.05);
    if (slowed.events.filter((event) => event.kind === 'hit').length > slowHitCount) {
      break;
    }
  }
  assert.equal(slowed.engine.enemies[0].slowRemaining, 2);
  assert.equal(slowed.engine.enemies[0].slowRatio, 0.8);

  const frozen = createEffectEngine(
    effectTower([{ buffId: BUFF_FROZEN, duration: 0.2 }], 0.05),
  );
  frozen.engine.update(0.05);
  assert.ok(frozen.events.filter((event) => event.kind === 'hit').length >= 2);
  assert.equal(frozen.engine.enemies[0].stunRemaining, 0.2);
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
  // 第一波打完回到准备阶段，倒计时随即自动开第二波 —— 所以整个流程里
  // 会短暂经过 preparation，但最终一定会打完两波并胜利。
  advance(engine, 24);
  assert.equal(engine.phase, 'victory');
  assert.equal(engine.currentWaveNumber, 2);
  assert.equal(engine.gold, 53);
});

test('preparation counts down and starts the first wave on its own', () => {
  const engine = new GameEngine(level, [tower], [enemy], []);
  assert.equal(engine.phase, 'preparation');
  assert.ok(engine.preparationCountdown > 0, 'countdown starts armed');

  // 倒计时结束前不动。
  advance(engine, 1);
  assert.equal(engine.phase, 'preparation');

  // 到点自动开波。
  advance(engine, 6);
  assert.equal(engine.phase, 'running');
  assert.equal(engine.currentWaveNumber, 1);
});

test('clears floating effects when the battle ends so the result overlay stays clean', () => {
  const engine = createEngine();
  engine.selectBuild('archer');
  engine.tapSlot('a');
  engine.startWave();
  for (let index = 0; index < 100 && engine.effects.length === 0; index++) {
    engine.update(0.05);
  }
  assert.ok(engine.effects.length > 0, 'combat produces floating effects');

  advance(engine, 12);
  assert.equal(engine.phase, 'victory');
  assert.equal(engine.effects.length, 0, 'no damage numbers may freeze behind the result banner');
});
