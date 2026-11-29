import assert from 'node:assert/strict';
import test from 'node:test';
import { ENGINE_TRAY_CAPACITY, GameEngine } from '../entry/src/main/ets/game/engine';
import { TRAY_CAPACITY } from '../entry/src/main/ets/ui/trayLayout';
import { LevelDefinition, TowerDefinition } from '../entry/src/main/ets/game/model';
import { level as baseLevel } from './fixtures';

function towerDefinition(id: string, series: number): TowerDefinition {
  return {
    id: id,
    name: id,
    description: '',
    damage: 20,
    damageType: 'physical',
    range: 160,
    attackInterval: 0.5,
    projectileSpeed: 600,
    targetMode: 'first',
    targetsFlying: false,
    splashRadius: 0,
    critChance: 0,
    critBonus: 0,
    attackEffectsByLevel: [[], [], []],
    maxLevel: 3,
    damageGrowth: [15, 25],
    rangeGrowth: [10, 15],
    asset: '',
    projectileAsset: '',
    series: series,
  };
}

const machineA = towerDefinition('machine_a', 1);
const machineB = towerDefinition('machine_b', 1);
const sprayA = towerDefinition('spray_a', 2);
const definitions: TowerDefinition[] = [machineA, machineB, sprayA];

const level: LevelDefinition = { ...baseLevel, coinCost: 5, startingCoins: 200 };

function engineFor(): GameEngine {
  return new GameEngine(level, definitions, [], []);
}

test('slot tray capacity matches the UI layout', () => {
  assert.equal(ENGINE_TRAY_CAPACITY, TRAY_CAPACITY);
  assert.equal(TRAY_CAPACITY, 15);
});

test('build button spends coins and adds a level 1 card of the first series', () => {
  const engine = engineFor();
  engine.gold = 100;
  assert.equal(engine.createTowerCard(), true);
  assert.equal(engine.cards.length, 1);
  assert.equal(engine.cards[0].level, 1);
  assert.equal(engine.cards[0].definitionId, machineA.id);
  assert.equal(engine.gold, 95);
});

test('a series always builds the same tower type even after cycling round', () => {
  const engine = engineFor();
  engine.gold = 1000;
  for (let index = 0; index < 4; index++) {
    assert.equal(engine.createTowerCard(), true);
  }
  const seriesOneCards = engine.cards.filter((card) => card.definitionId.startsWith('machine'));
  assert.ok(seriesOneCards.length >= 2);
  const ids = new Set(seriesOneCards.map((card) => card.definitionId));
  assert.deepEqual([...ids], [machineA.id], '同一系列只能出同一种塔');
  // 第二个系列照常出它自己的塔
  assert.ok(engine.cards.some((card) => card.definitionId === sprayA.id));
});

test('build refuses when coins are not enough and does not spend', () => {
  const engine = engineFor();
  engine.gold = 4;
  assert.equal(engine.createTowerCard(), false);
  assert.equal(engine.cards.length, 0);
  assert.equal(engine.gold, 4);
});

test('build refuses when the tray is full', () => {
  const engine = engineFor();
  engine.gold = 100000;
  for (let index = 0; index < ENGINE_TRAY_CAPACITY; index++) {
    assert.equal(engine.createTowerCard(), true);
  }
  assert.equal(engine.cards.length, ENGINE_TRAY_CAPACITY);
  assert.equal(engine.createTowerCard(), false);
  assert.equal(engine.cards.length, ENGINE_TRAY_CAPACITY);
});

test('dropping a card on an empty slot builds a tower there', () => {
  const engine = engineFor();
  engine.gold = 100;
  assert.equal(engine.createTowerCard(), true);
  const card = engine.cards[0];
  const slot = level.slots[0];
  assert.equal(engine.beginCardDrag(card.id, slot.x, slot.y), true);
  assert.equal(engine.dropCardAt(slot.id), true);
  assert.equal(engine.cards.length, 0);
  const tower = engine.getTowerAt(slot.id);
  assert.equal(tower?.definitionId, card.definitionId);
  assert.equal(tower?.level, 1);
  assert.equal(engine.cardDrag, undefined);
});

test('dropping a same type and level card merges into level 2', () => {
  const engine = engineFor();
  engine.gold = 1000;
  const slot = level.slots[0];
  // 轮换两圈拿到两张机枪卡
  for (let index = 0; index < 6; index++) {
    engine.createTowerCard();
  }
  const machineCards = (): string[] => engine.cards
    .filter((card) => card.definitionId === machineA.id)
    .map((card) => card.id);
  const first = machineCards()[0];
  assert.equal(engine.beginCardDrag(first, slot.x, slot.y), true);
  assert.equal(engine.dropCardAt(slot.id), true);
  assert.equal(engine.getTowerAt(slot.id)?.level, 1);

  const second = machineCards()[0];
  assert.equal(engine.beginCardDrag(second, slot.x, slot.y), true);
  assert.equal(engine.dropCardAt(slot.id), true);
  assert.equal(engine.getTowerAt(slot.id)?.level, 2);
  assert.equal(engine.cards.some((card) => card.id === second), false);
});

test('dropping a different type card is refused and the card stays in the tray', () => {
  const engine = engineFor();
  engine.gold = 1000;
  const slot = level.slots[0];
  engine.createTowerCard();
  const machineCard = engine.cards[0].id;
  assert.equal(engine.beginCardDrag(machineCard, slot.x, slot.y), true);
  assert.equal(engine.dropCardAt(slot.id), true);

  engine.createTowerCard();
  engine.createTowerCard();
  const sprayCard = engine.cards.find((card) => card.definitionId === sprayA.id);
  assert.ok(sprayCard);
  assert.equal(engine.beginCardDrag(sprayCard!.id, slot.x, slot.y), true);
  assert.equal(engine.dropCardAt(slot.id), false);
  assert.equal(engine.cards.some((card) => card.id === sprayCard!.id), true);
  assert.equal(engine.getTowerAt(slot.id)?.level, 1);
  assert.equal(engine.cardDrag, undefined);
});

test('cancel keeps the card in the tray', () => {
  const engine = engineFor();
  engine.gold = 100;
  assert.equal(engine.createTowerCard(), true);
  const card = engine.cards[0];
  assert.equal(engine.beginCardDrag(card.id, 0, 0), true);
  engine.cancelCardDrag();
  assert.equal(engine.cardDrag, undefined);
  assert.equal(engine.cards.length, 1);
});
