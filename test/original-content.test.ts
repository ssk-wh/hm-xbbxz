import assert from 'node:assert/strict';
import { existsSync } from 'node:fs';
import test from 'node:test';
import { chapters, enemyDefinitions, heroDefinitions, levels, skills, towerDefinitions } from '../entry/src/main/ets/game/content';
import { originalHeroes, originalTowerAttributes } from '../entry/src/main/ets/game/originalData';
import { GameEngine } from '../entry/src/main/ets/game/engine';
import { LevelDefinition } from '../entry/src/main/ets/game/model';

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
  assert.equal(levels[0].waves[0].groups[0].count, 10);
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
  assert.ok(towerDefinitions.every((tower) => tower.cost === 0 && tower.targetsFlying));
  assert.ok(towerDefinitions.every((tower) => existsSync(`entry/src/main/resources/rawfile/${tower.asset}`)));
  assert.equal(new Set(enemyDefinitions.map((enemy) => enemy.asset).filter((asset) => asset.length > 0)).size, 13);
  assert.ok(enemyDefinitions.every((enemy) => enemy.asset.length === 0 ||
    existsSync(`entry/src/main/resources/rawfile/${enemy.asset}`)));
  assert.ok(skills.every((skill) => existsSync(`entry/src/main/resources/rawfile/${skill.asset}`)));
});

test('uses recovered attack cadence ranges and hero delays', () => {
  const tower = towerDefinitions[0];
  const towerRow = originalTowerAttributes[0][0];
  assert.equal(tower.attackInterval, towerRow[1] * 0.05);
  assert.ok(Math.abs(tower.range - towerRow[2] * 0.1 * 225 / 56) < 0.000001);
  assert.equal(heroDefinitions[0].attackInterval, originalHeroes[0].attackDelay);
  assert.ok(Math.abs(heroDefinitions[0].range - originalHeroes[0].range * 0.1 * 225 / 56) < 0.000001);
  assert.ok(enemyDefinitions.every((enemy) => enemy.armor === 0 && enemy.magicResist === 0));
});

test('uses recovered original map geometry and backgrounds', () => {
  const island = levels[0];
  const forest = levels[50];
  const desert = levels[125];
  assert.deepEqual(island.path[0], { x: 445.9, y: 114.5 });
  assert.deepEqual(island.slots[0], { id: 'a', x: 430.1, y: 237.5 });
  assert.deepEqual(forest.slots[0], { id: 'a', x: 490.6, y: 290.6 });
  assert.equal(desert.branchPath?.length, 13);
  assert.equal(desert.airPath?.length, 4);
  assert.equal(island.backgroundAsset, 'game_assets/maps/island1_preview.png');
  assert.equal(forest.backgroundAsset, 'game_assets/maps/forest2_preview.png');
  assert.equal(desert.backgroundAsset, 'game_assets/maps/desert2_preview.png');
  assert.ok(levels.every((level) => existsSync(`entry/src/main/resources/rawfile/${level.backgroundAsset}`)));
  assert.equal(enemyDefinitions.find((enemy) => enemy.id === 'enemy_2')?.lineType, 1);
  assert.equal(enemyDefinitions.find((enemy) => enemy.id === 'enemy_20')?.lineType, 2);
});

test('merges identical same-level towers without charging gold', () => {
  const engine = new GameEngine(twoSlotLevel(), towerDefinitions, enemyDefinitions, skills);
  engine.selectBuild('tower_1');
  assert.equal(engine.tapSlot('a'), true);
  assert.equal(engine.tapSlot('b'), true);
  assert.equal(engine.gold, 0);
  assert.equal(engine.moveOrMerge('a', 'b'), true);
  assert.equal(engine.towers.length, 1);
  assert.equal(engine.towers[0].slotId, 'b');
  assert.equal(engine.towers[0].level, 2);
  assert.equal(engine.gold, 0);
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
  engine.skillEnergy = 100;
  engine.startWave();
  assert.equal(engine.castSkill('lightning'), false);
  const unlocked = new GameEngine(levels[59], towerDefinitions, enemyDefinitions, skills);
  unlocked.skillEnergy = 100;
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
