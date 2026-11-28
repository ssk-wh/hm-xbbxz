import assert from 'node:assert/strict';
import { existsSync } from 'node:fs';
import test from 'node:test';
import {
  calculateOriginalEnemyHp,
  chapters,
  enemyDefinitions,
  heroDefinitions,
  levels,
  skills,
  towerDefinitions,
} from '../entry/src/main/ets/game/content';
import { originalEnemies, originalHeroes, originalLevels, originalTowerAttributes } from '../entry/src/main/ets/game/originalData';
import { GameEngine } from '../entry/src/main/ets/game/engine';
import { BUFF_FROZEN, BUFF_INC_DMG, BUFF_POISON, BUFF_SLOW, LevelDefinition } from '../entry/src/main/ets/game/model';

function twoSlotLevel(): LevelDefinition {
  return {
    ...levels[0],
    slots: [
      { id: 'a', x: 150, y: 210 },
      { id: 'b', x: 410, y: 220 },
    ],
  };
}

test('ships the verified sixteen chapters and original roster', () => {
  assert.equal(levels.length, 1800);
  assert.equal(chapters.length, 16);
  assert.equal(towerDefinitions.length, 24);
  assert.equal(enemyDefinitions.length, 63);
  assert.equal(heroDefinitions.length, 24);
  assert.equal(levels[0].waves[0].groups.length, 10);
  assert.ok(levels[0].waves[0].groups.every((group) => group.count === 1));
  assert.equal(levels[0].slots.length, 1);
  assert.equal(levels[4].bossLevel, true);
  assert.equal(levels[4].waves[0].groups[0].enemyId, 'enemy_1');
  assert.equal(levels[50].chapter, 2);
  assert.equal(levels[125].chapter, 3);
  assert.equal(levels[224].originalLevelId, 225);
  assert.equal(levels[1799].originalLevelId, 1800);
  assert.equal(levels[1799].chapter, 16);
  assert.equal(towerDefinitions[0].maxLevel, 40);
  assert.equal(towerDefinitions[3].maxLevel, 20);
  assert.ok(towerDefinitions.every((tower) => tower.targetsFlying));
  assert.ok(towerDefinitions.every((tower) => existsSync(`entry/src/main/resources/rawfile/${tower.asset}`)));
  assert.equal(new Set(enemyDefinitions.map((enemy) => enemy.asset).filter((asset) => asset.length > 0)).size, 13);
  assert.ok(enemyDefinitions.every((enemy) => enemy.asset.length === 0 ||
    existsSync(`entry/src/main/resources/rawfile/${enemy.asset}`)));
  assert.ok(skills.every((skill) => existsSync(`entry/src/main/resources/rawfile/${skill.asset}`)));
});

test('ships distinct original battle artwork for every hero', () => {
  assert.equal(new Set(heroDefinitions.map((hero) => hero.asset)).size, 24);
  for (const hero of heroDefinitions) {
    assert.equal(hero.asset, `game_assets/heroes/hero_${hero.sourceId}.png`);
    assert.ok(existsSync(`entry/src/main/resources/rawfile/${hero.asset}`), hero.asset);
  }
});

test('expands mixed enemy sequences with original distance based timing', () => {
  const groups = levels[30].waves[0].groups;
  const motor = originalEnemies.find((enemy) => enemy.id === 5)!;
  const soldier = originalEnemies.find((enemy) => enemy.id === 3)!;
  assert.deepEqual(groups.slice(0, 4).map((group) => group.enemyId), [
    'enemy_5', 'enemy_5', 'enemy_5', 'enemy_5',
  ]);
  assert.deepEqual(groups.slice(4).map((group) => group.enemyId),
    Array<string>(8).fill('enemy_3'));
  assert.ok(groups.every((group) => group.count === 1));
  assert.equal(groups[0].startTime, 0);
  const motorInterval = (6 + motor.radius + motor.radius) / motor.speed;
  assert.ok(Math.abs(groups[1].startTime - motorInterval) < 0.000001);
  assert.ok(Math.abs(groups[3].startTime - motorInterval * 3) < 0.000001);
  const transition = groups[3].startTime + (6 + motor.radius + soldier.radius) / motor.speed;
  assert.ok(Math.abs(groups[4].startTime - transition) < 0.000001);
  const soldierInterval = (6 + soldier.radius + soldier.radius) / soldier.speed;
  assert.ok(Math.abs(groups[11].startTime - transition - soldierInterval * 7) < 0.000001);
});

test('creates one spawn per recovered sequence character', () => {
  for (let index = 0; index < originalLevels.length; index++) {
    const expected = originalLevels[index].sequence.replace(/[^abcds]/g, '').length;
    assert.equal(levels[index].waves[0].groups.length, expected, `level ${index + 1}`);
  }
  const bossGroups = levels[4].waves[0].groups;
  assert.equal(bossGroups.length, 1);
  assert.equal(bossGroups[0].enemyId, 'enemy_1');
  assert.equal(bossGroups[0].startTime, 0);
});

test('keeps original land air and branch identities in mixed sequences', () => {
  const airGroups = levels[110].waves[0].groups;
  assert.equal(airGroups[0].enemyId, 'enemy_6');
  assert.equal(airGroups[1].enemyId, 'enemy_3');
  assert.equal(enemyDefinitions.find((enemy) => enemy.id === 'enemy_6')?.lineType, 1);
  assert.equal(enemyDefinitions.find((enemy) => enemy.id === 'enemy_3')?.lineType, 0);
  const branchGroups = levels[125].waves[0].groups;
  assert.equal(branchGroups[0].enemyId, 'enemy_5');
  assert.equal(branchGroups[1].enemyId, 'enemy_23');
  assert.equal(enemyDefinitions.find((enemy) => enemy.id === 'enemy_23')?.lineType, 2);
});

test('uses the original level HP formula without a second HPAdjust multiplication', () => {
  const soldier = originalEnemies.find((enemy) => enemy.id === 3)!;
  const firstBoss = originalEnemies.find((enemy) => enemy.id === 1)!;
  const secondBoss = originalEnemies.find((enemy) => enemy.id === 2)!;
  assert.equal(calculateOriginalEnemyHp(originalLevels[0], soldier), 24);
  assert.equal(calculateOriginalEnemyHp(originalLevels[1], soldier), 9);
  assert.equal(calculateOriginalEnemyHp(originalLevels[4], firstBoss), 436);
  assert.equal(calculateOriginalEnemyHp(originalLevels[19], secondBoss), 629.4);
  assert.equal(calculateOriginalEnemyHp(originalLevels[49], secondBoss), 3726);
  assert.equal(levels[0].enemyHp?.['enemy_3'], 24);
  assert.equal(levels[19].enemyHp?.['enemy_2'], 629.4);
  for (const level of levels) {
    for (const group of level.waves[0]?.groups ?? []) {
      assert.notEqual(level.enemyHp?.[group.enemyId], undefined, `level ${level.originalLevelId}`);
    }
  }
});

test('applies constructor progression and capped HP tech reduction before enemy adjustment', () => {
  const soldier = originalEnemies.find((enemy) => enemy.id === 3)!;
  const secondBoss = originalEnemies.find((enemy) => enemy.id === 2)!;
  assert.equal(calculateOriginalEnemyHp(originalLevels[0], soldier, 100), 21);
  assert.equal(calculateOriginalEnemyHp(originalLevels[0], soldier, 528), 5);
  assert.equal(calculateOriginalEnemyHp(originalLevels[0], soldier, 529), 0);
  assert.equal(calculateOriginalEnemyHp(originalLevels[0], soldier, 1, 5000), 12);
  assert.equal(calculateOriginalEnemyHp(originalLevels[19], secondBoss, 1, 0, 1234), 552);
  assert.equal(calculateOriginalEnemyHp(originalLevels[19], secondBoss, 1, 0, 9000), 62.4);
  assert.equal(calculateOriginalEnemyHp(originalLevels[19], secondBoss, 1, 0, 12000), 62.4);
});

test('spawns enemies with exact fractional HP from their level table', () => {
  const engine = new GameEngine(levels[19], [], enemyDefinitions, []);
  engine.startWave();
  engine.update(0.05);
  assert.equal(engine.enemies.length, 1);
  assert.equal(engine.enemies[0].hp, 629.4);
  assert.equal(engine.enemies[0].maxHp, 629.4);
});

test('uses the recovered starting coins level rewards and full skill energy', () => {
  assert.equal(levels[0].startingCoins, 25);
  assert.equal(levels[0].coinGain, 1);
  assert.equal(levels[0].coinCost, 5);
  assert.ok(skills.every((skill) => skill.energyCost === 1000));
});

test('uses recovered attack cadence ranges and hero delays', () => {
  const tower = towerDefinitions[0];
  const towerRow = originalTowerAttributes[0][0];
  assert.equal(tower.attackInterval, towerRow[1] * 0.05);
  assert.ok(Math.abs(tower.range - towerRow[2] * 0.1 * 225 / 56) < 0.000001);
  assert.equal(heroDefinitions[0].attackInterval, originalHeroes[0].attackDelay);
  assert.ok(Math.abs(heroDefinitions[0].range - originalHeroes[0].range * 0.1 * 225 / 56) < 0.000001);
});

test('preserves original tower warning delay and aiming semantics', () => {
  const tower = (id: number) => towerDefinitions.find((item) => item.sourceId === id)!;
  assert.deepEqual(
    towerDefinitions.filter((item) => item.attackWarning).map((item) => item.sourceId),
    [32, 35, 36],
  );
  assert.deepEqual(
    towerDefinitions.filter((item) => item.fixedTurret).map((item) => item.sourceId),
    [3, 14, 34],
  );
  assert.deepEqual(
    towerDefinitions.filter((item) => !item.playsAttackAnimation).map((item) => item.sourceId),
    [1, 3, 4, 6, 32, 35],
  );
  assert.equal(tower(12).attackDelay, 0.3);
  assert.equal(tower(16).attackDelay, 0.6);
  assert.equal(tower(21).attackDelay, 0.2);
  assert.equal(tower(33).attackDelay, 0.1);
  assert.equal(tower(34).attackDelay, 0.8);
  assert.equal(tower(36).attackDelay, 0.8);
  assert.equal(tower(2).attackDelay, 0);
});

test('uses original critical splash and attack effect tables', () => {
  const projectionScale = 225 / 56;
  const tower = (id: number) => towerDefinitions.find((item) => item.sourceId === id)!;
  const hero = (id: number) => heroDefinitions.find((item) => item.sourceId === id)!;
  assert.ok(towerDefinitions.every((item) => item.critChance === 500 && item.critBonus === 5000));
  assert.ok(heroDefinitions.every((item) => item.critChance === 500 && item.critBonus === 5000));
  assert.equal(tower(13).splashRadius, 9 * projectionScale);
  assert.equal(tower(14).splashRadius, 15 * projectionScale);
  assert.equal(tower(16).splashRadius, 9 * projectionScale);
  assert.equal(hero(7).splashRadius, 9 * projectionScale);
  assert.equal(hero(12).splashRadius, 12 * projectionScale);
  assert.deepEqual(tower(21).attackEffectsByLevel[0], [
    { buffId: BUFF_POISON, duration: 2.6, value: 15 },
  ]);
  assert.deepEqual(tower(31).attackEffectsByLevel[0], [
    { buffId: BUFF_SLOW, duration: 2, value: 20 },
  ]);
  assert.deepEqual(tower(33).attackEffectsByLevel[0], [
    { buffId: BUFF_FROZEN, duration: 0.2 },
  ]);
  assert.deepEqual(tower(36).attackEffectsByLevel[3], [
    { buffId: BUFF_FROZEN, duration: 0.2 },
  ]);
  assert.deepEqual(tower(36).attackEffectsByLevel[4], [
    { buffId: BUFF_FROZEN, duration: 0.2 },
    { buffId: BUFF_INC_DMG, duration: 0.5, value: 0.2 },
  ]);
  assert.deepEqual(hero(7).attackEffects, []);
  assert.deepEqual(hero(7001).attackEffects, [
    { buffId: BUFF_POISON, duration: 2.6 },
  ]);
  assert.equal(hero(7001).effectDamage, 4000);
  assert.deepEqual(hero(8001).attackEffects, [
    { buffId: BUFF_FROZEN, duration: 0.2 },
  ]);
  assert.deepEqual(hero(8002).attackEffects, [
    { buffId: BUFF_SLOW, duration: 2, value: 20 },
  ]);
});

test('uses recovered original map geometry and backgrounds', () => {
  const island = levels[0];
  const forest = levels[50];
  const desert = levels[125];
  const mapBackgrounds = [
    'game_assets/maps/island1_preview.png',
    'game_assets/maps/map02_island2.png',
    'game_assets/maps/forest2_preview.png',
    'game_assets/maps/map04_forest3.png',
    'game_assets/maps/desert2_preview.png',
    'game_assets/maps/map06_desert3.png',
    'game_assets/maps/map07_slowfield.png',
    'game_assets/maps/map08_slowfield2.png',
    'game_assets/maps/map09_volcano.png',
    'game_assets/maps/map10_volcano2.png',
    'game_assets/maps/map11_base.png',
    'game_assets/maps/map12_chunjie.png',
  ];
  assert.equal(new Set(mapBackgrounds).size, 12);
  assert.ok(mapBackgrounds.every((asset) => existsSync(`entry/src/main/resources/rawfile/${asset}`)));
  assert.deepEqual(island.path[0], { x: 445.9, y: 114.5 });
  assert.deepEqual(island.slots[0], { id: 'a', x: 430.1, y: 237.5 });
  assert.deepEqual(forest.slots[0], { id: 'a', x: 490.6, y: 290.6 });
  assert.equal(desert.branchPath?.length, 13);
  assert.equal(desert.airPath?.length, 4);
  assert.equal(island.backgroundAsset, mapBackgrounds[0]);
  assert.equal(forest.backgroundAsset, mapBackgrounds[2]);
  assert.equal(desert.backgroundAsset, mapBackgrounds[4]);
  assert.equal(levels[425].backgroundAsset, mapBackgrounds[1]);
  assert.equal(levels[550].backgroundAsset, mapBackgrounds[3]);
  assert.equal(levels[675].backgroundAsset, mapBackgrounds[5]);
  assert.equal(levels[800].backgroundAsset, mapBackgrounds[7]);
  assert.equal(levels[925].backgroundAsset, mapBackgrounds[9]);
  assert.equal(levels[1675].backgroundAsset, mapBackgrounds[10]);
  assert.ok(levels.every((level) => level.backgroundAsset.length === 0 ||
    existsSync(`entry/src/main/resources/rawfile/${level.backgroundAsset}`)));
  assert.equal(enemyDefinitions.find((enemy) => enemy.id === 'enemy_2')?.lineType, 1);
  assert.equal(enemyDefinitions.find((enemy) => enemy.id === 'enemy_20')?.lineType, 2);
});

test('uses each recovered chapter route instead of theme fallbacks', () => {
  const expected = [
    { index: 225, first: { x: 456.5, y: 98.4 }, path: 21, air: 5, branch: 0 },
    { index: 325, first: { x: 423.9, y: 65.9 }, path: 13, air: 4, branch: 12 },
    { index: 425, first: { x: 469.9, y: 108.5 }, path: 20, air: 4, branch: 0 },
    { index: 550, first: { x: 455.1, y: 78.3 }, path: 14, air: 6, branch: 0 },
    { index: 675, first: { x: 423.3, y: 68.9 }, path: 19, air: 5, branch: 0 },
    { index: 800, first: { x: 408.7, y: 52.1 }, path: 13, air: 6, branch: 0 },
    { index: 925, first: { x: 429.0, y: 84.1 }, path: 16, air: 6, branch: 15 },
    { index: 1675, first: { x: 337.9, y: 120.9 }, path: 22, air: 22, branch: 0 },
  ];
  for (const item of expected) {
    const level = levels[item.index];
    assert.deepEqual(level.path[0], item.first);
    assert.equal(level.path.length, item.path);
    assert.equal(level.airPath?.length, item.air);
    assert.equal(level.branchPath?.length, item.branch);
  }
  assert.deepEqual(levels[225].path[9], { x: 1650.1, y: 258.0 });
  assert.deepEqual(levels[800].path[6], { x: -1191.0, y: 257.9 });
  assert.deepEqual(levels[425].slots[0], { id: 'a', x: 555.1, y: 192.9 });
  assert.deepEqual(levels[325].slots[0], { id: 'a', x: 452.3, y: 114.1 });
});

test('merges identical same-level towers without charging gold', () => {
  const engine = new GameEngine(twoSlotLevel(), towerDefinitions, enemyDefinitions, skills);
  engine.selectBuild('tower_1');
  assert.equal(engine.tapSlot('a'), true);
  assert.equal(engine.tapSlot('b'), true);
  assert.equal(engine.gold, 25);
  assert.equal(engine.moveOrMerge('a', 'b'), true);
  assert.equal(engine.towers.length, 1);
  assert.equal(engine.towers[0].slotId, 'b');
  assert.equal(engine.towers[0].level, 2);
  assert.equal(engine.gold, 25);
});

test('moves towers to empty slots and swaps different towers', () => {
  const engine = new GameEngine(twoSlotLevel(), towerDefinitions, enemyDefinitions, skills);
  engine.selectBuild('tower_1');
  engine.tapSlot('a');
  assert.equal(engine.moveOrMerge('a', 'b'), true);
  assert.equal(engine.getTowerAt('a'), undefined);
  assert.equal(engine.getTowerAt('b')?.definitionId, 'tower_1');
  engine.selectBuild('tower_2');
  engine.tapSlot('a');
  assert.equal(engine.moveOrMerge('a', 'b'), true);
  assert.equal(engine.getTowerAt('a')?.definitionId, 'tower_1');
  assert.equal(engine.getTowerAt('b')?.definitionId, 'tower_2');
});

test('original active skills require level unlocks and collected energy', () => {
  const engine = new GameEngine(levels[0], towerDefinitions, enemyDefinitions, skills);
  engine.skillEnergy = 999;
  engine.startWave();
  assert.equal(engine.castSkill('lightning'), false);
  const unlocked = new GameEngine(levels[59], towerDefinitions, enemyDefinitions, skills);
  unlocked.skillEnergy = 1000;
  unlocked.startWave();
  assert.equal(unlocked.castSkill('lightning'), true);
  assert.equal(unlocked.skillEnergy, 0);
});

test('selected hero attacks enemies automatically', () => {
  const events: string[] = [];
  const engine = new GameEngine(
    twoSlotLevel(),
    towerDefinitions,
    enemyDefinitions,
    skills,
    (event) => events.push(event.kind),
    heroDefinitions[0],
  );
  engine.startWave();
  for (let index = 0; index < 80; index++) {
    engine.update(0.05);
  }
  assert.ok(events.includes('shoot'));
  assert.ok(events.includes('hit'));
});
