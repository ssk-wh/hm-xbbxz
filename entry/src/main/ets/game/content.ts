import {
  AttackEffect,
  BackgroundTransform,
  BUFF_FROZEN,
  BUFF_INC_DMG,
  BUFF_POISON,
  BUFF_SLOW,
  EnemyDefinition,
  HeroDefinition,
  LevelDefinition,
  MAX_SKILL_ENERGY,
  Point,
  SkillDefinition,
  SlotDefinition,
  SpawnGroup,
  TowerDefinition,
} from './model';
import {
  originalActiveSkills,
  originalChapters,
  originalEnemies,
  originalHeroes,
  originalLevels,
  originalMaps,
  OriginalEnemy,
  OriginalLevel,
  originalTowerAttributes,
  originalTowerCards,
} from './originalData';

// The original tower loop gates firing at AF * 0.05s.
const TOWER_ATTACK_INTERVAL_SCALE = 0.05;
const MAP_PROJECTION_SCALE = 225 / 56;
const ATTACK_RANGE_SCALE = MAP_PROJECTION_SCALE * 0.1;
const ENEMY_SPEED_SCALE = 6;
const ENEMY_INTERVAL_DIST = 6;
const LEVEL_HP_BASE_ATK = 30;
const LEVEL_HP_MAX_DEC = 9000;
const VALUE_LV_UP = 1.5;
const TOWER_ASSET_ROOT = 'game_assets/towers';
const TOWER_ATTACK_DELAYS: Record<number, number> = {
  12: 0.3,
  13: 0.6,
  14: 0.4,
  15: 0.3,
  16: 0.6,
  21: 0.2,
  22: 0.2,
  23: 0.2,
  24: 0.2,
  25: 0.2,
  26: 0.2,
  33: 0.1,
  34: 0.8,
  36: 0.8,
};
const TOWER_ATTACK_WARNING_IDS = new Set([32, 35, 36]);
const TOWER_FIXED_TURRET_IDS = new Set([3, 14, 34]);
const TOWER_SUPPRESSED_ATTACK_IDS = new Set([1, 3, 4, 6, 32, 35]);
const ENEMY_ASSETS: Record<string, string> = {
  'enemy/tank': 'enemy_01_tank_preview.png',
  'enemy/feiting': 'enemy_02_feiting_preview.png',
  'enemy/shibing_small': 'enemy_03_soldier_preview.png',
  'enemy/shibing_big': 'enemy_04_armored_soldier_preview.png',
  'enemy/Motuoche': 'enemy_05_motorcycle_preview.png',
  'enemy/feixingbing': 'enemy_06_flying_soldier_preview.png',
  'enemy/zhishengji': 'enemy_07_helicopter_preview.png',
  'enemy/feiji': 'enemy_08_aircraft_preview.png',
  'enemy/car': 'enemy_09_transport_vehicle_preview.png',
  'enemy/jixiegou': 'enemy_10_mechanical_dog_preview.png',
  'enemy/bazhuayu': 'enemy_11_monitor_preview.png',
  'enemy/xiongmao': 'enemy_12_panda_knight_preview.png',
  'enemy/zhihuiguan': 'enemy_13_evil_doctor_preview.png',
};
const SKILL_ASSETS: Record<number, string> = {
  100: 'game_assets/skills/skill_lightning_icon.png',
  200: 'game_assets/skills/skill_nuclear_icon.png',
  300: 'game_assets/skills/skill_frozen_icon.png',
  400: 'game_assets/skills/skill_watergun_icon.png',
};

function luaModulo(value: number, divisor: number): number {
  return ((value % divisor) + divisor) % divisor;
}

export function calculateOriginalEnemyHp(
  source: OriginalLevel,
  enemy: OriginalEnemy,
  constructorLevel: number = 1,
  normalHpDec: number = 0,
  bossHpDec: number = 0,
): number {
  const constructorFactor = constructorLevel > 528
    ? constructorLevel
    : (443 - constructorLevel) / 443;
  const levelProgress = luaModulo(
    constructorFactor - 1 + source.lvAdjust / 100,
    VALUE_LV_UP,
  );
  const attackCount = source.atkCount * source.difficultyAdjust;
  const hpRate = attackCount / source.sequence.length *
    (source.adjust / 100) *
    (source.starAdjust / 100) *
    (source.buffAdjust / 100) *
    (source.chipAdjust / 100);
  const baseHp = LEVEL_HP_BASE_ATK * levelProgress * hpRate;
  const hpDec = Math.min(source.type === 1 ? bossHpDec : normalHpDec, LEVEL_HP_MAX_DEC);
  const levelHp = Math.floor((1 - hpDec * 0.0001) * baseHp);
  return levelHp * enemy.hpAdjust / 100;
}

function createTowerAttackEffects(cardId: number, type: number, rows: number[][]): AttackEffect[][] {
  return rows.map((row, index) => {
    const effects: AttackEffect[] = [];
    if (type === 3) {
      effects.push({ buffId: BUFF_POISON, duration: 2.6, value: row[3] });
    } else if (cardId === 31 || cardId === 32 || cardId === 35) {
      effects.push({ buffId: BUFF_SLOW, duration: 2, value: 20 });
    } else if (cardId === 33 || cardId === 34 || cardId === 36) {
      effects.push({ buffId: BUFF_FROZEN, duration: 0.2 });
      if (cardId === 36 && index >= 4) {
        effects.push({ buffId: BUFF_INC_DMG, duration: 0.5, value: 0.2 });
      }
    }
    return effects;
  });
}

function createTowerDefinitions(): TowerDefinition[] {
  return originalTowerCards.map((card, index) => {
    const rows = originalTowerAttributes[index];
    const first = rows[0];
    const damageGrowth: number[] = [];
    const rangeGrowth: number[] = [];
    for (let level = 1; level < rows.length; level++) {
      damageGrowth.push(rows[level][0] - rows[level - 1][0]);
      rangeGrowth.push((rows[level][2] - rows[level - 1][2]) * ATTACK_RANGE_SCALE);
    }
    return {
      id: `tower_${card.id}`,
      name: card.name,
      description: card.description,
      damage: first[0],
      damageType: card.type === 3 || card.type === 4 ? 'magic' : 'physical',
      range: first[2] * ATTACK_RANGE_SCALE,
      attackInterval: first[1] * TOWER_ATTACK_INTERVAL_SCALE,
      projectileSpeed: card.type === 2 ? 360 : 560,
      targetMode: card.type === 2 ? 'strong' : 'first',
      targetsFlying: true,
      splashRadius: card.splashRange * MAP_PROJECTION_SCALE,
      critChance: card.critChance,
      critBonus: card.critBonus,
      attackEffectsByLevel: createTowerAttackEffects(card.id, card.type, rows),
      maxLevel: rows.length,
      damageGrowth,
      rangeGrowth,
      asset: `${TOWER_ASSET_ROOT}/${card.model.split('/').pop()}_preview.png`,
      projectileAsset: '',
      sourceId: card.id,
      series: card.type,
      attackDelay: TOWER_ATTACK_DELAYS[card.id] ?? 0,
      attackWarning: TOWER_ATTACK_WARNING_IDS.has(card.id),
      fixedTurret: TOWER_FIXED_TURRET_IDS.has(card.id),
      playsAttackAnimation: !TOWER_SUPPRESSED_ATTACK_IDS.has(card.id),
    };
  });
}

function createEnemyDefinitions(): EnemyDefinition[] {
  return originalEnemies.map((enemy) => {
    const boss = enemy.type === 1;
    return {
      id: `enemy_${enemy.id}`,
      name: enemy.name,
      hp: 0,
      speed: enemy.speed * ENEMY_SPEED_SCALE,
      flying: enemy.flying,
      lineType: enemy.lineType,
      leakDamage: enemy.id === 14 ? 5 : boss ? 2 : 1,
      asset: ENEMY_ASSETS[enemy.model]
        ? `game_assets/enemies/${ENEMY_ASSETS[enemy.model]}`
        : '',
      scale: Math.max(0.8, Math.min(1.8, enemy.radius * 0.45 + 0.5)),
      energy: enemy.energy,
      boss,
      frozenTime: enemy.frozenTime === null ? undefined : enemy.frozenTime,
    };
  });
}

function createHeroAttackEffects(heroId: number): AttackEffect[] {
  if (heroId >= 7001 && heroId <= 7006) {
    return [{ buffId: BUFF_POISON, duration: 2.6 }];
  }
  if (heroId === 8001 || heroId === 8003 || heroId === 8005) {
    return [{ buffId: BUFF_FROZEN, duration: 0.2 }];
  }
  if (heroId === 8002 || heroId === 8004 || heroId === 8006) {
    return [{ buffId: BUFF_SLOW, duration: 2, value: 20 }];
  }
  return [];
}

function createHeroDefinitions(): HeroDefinition[] {
  return originalHeroes.map((hero) => ({
    id: `hero_${hero.id}`,
    name: hero.name,
    damage: hero.attack,
    damageType: hero.id >= 7000 ? 'magic' : 'physical',
    range: hero.range * ATTACK_RANGE_SCALE,
    attackInterval: hero.attackDelay > 0 ? hero.attackDelay : hero.attackFrequency * 0.1,
    projectileSpeed: 620,
    splashRadius: hero.splashRange * MAP_PROJECTION_SCALE,
    critChance: hero.critChance,
    critBonus: hero.critBonus,
    effectDamage: hero.effectDamage,
    attackEffects: createHeroAttackEffects(hero.id),
    asset: `game_assets/heroes/hero_${hero.id}.png`,
    sourceId: hero.id,
  }));
}

function createSkills(): SkillDefinition[] {
  const ids: Record<number, string> = {
    100: 'lightning',
    200: 'nuclear',
    300: 'ice',
    400: 'seaking',
  };
  return originalActiveSkills.map((skill) => ({
    id: ids[skill.sourceId] ?? `skill_${skill.sourceId}`,
    name: skill.name,
    description: skill.description,
    kind: skill.sourceId === 300 ? 'stun' : 'damage',
    cooldown: 0,
    value: 0,
    radius: skill.sourceId === 200 ? 20 * MAP_PROJECTION_SCALE : 0,
    duration: skill.sourceId === 300 ? 2 : 0,
    asset: SKILL_ASSETS[skill.sourceId] ?? '',
    energyCost: MAX_SKILL_ENERGY,
    unlockLevel: skill.unlockLevel,
    damageRate: skill.damageRate / 10000,
    bossDamageRate: skill.bossDamageRate / 10000,
  }));
}

interface ChapterLayout {
  id: number;
  name: string;
  backgroundAsset: string;
  path: Point[];
  airPath: Point[];
  branchPath: Point[];
  pathWidth: number;
  slots: SlotDefinition[];
  startLives: number;
  /** 背景图对齐到关卡坐标系的校准（见 `BackgroundTransform`）。 */
  backgroundTransform?: BackgroundTransform;
}

function createSlots(points: Point[]): SlotDefinition[] {
  return points.map((point, index) => ({
    id: String.fromCharCode(97 + index),
    x: point.x,
    y: point.y,
  }));
}

const MAP_LAYOUTS: ChapterLayout[] = [
  {
    id: 1,
    name: '海岛',
    backgroundAsset: 'game_assets/maps/island1_preview.png',
    path: [
      { x: 445.9, y: 114.5 }, { x: 515.3, y: 159.7 }, { x: 401.7, y: 229.2 },
      { x: 373.3, y: 245.4 }, { x: 430.1, y: 287.1 }, { x: 466.5, y: 260.8 },
      { x: 515.3, y: 228.4 }, { x: 572.1, y: 263.6 }, { x: 533.8, y: 288.8 },
      { x: 508.0, y: 316.5 }, { x: 458.5, y: 346.4 }, { x: 515.3, y: 380.9 },
      { x: 572.1, y: 347.0 }, { x: 600.5, y: 364.4 },
    ],
    airPath: [
      { x: 445.9, y: 91.8 }, { x: 515.3, y: 134.3 }, { x: 401.7, y: 203.8 },
      { x: 600.5, y: 325.5 },
    ],
    branchPath: [],
    pathWidth: 42,
    slots: createSlots([
      { x: 430.1, y: 237.5 }, { x: 515.3, y: 257.4 }, { x: 515.3, y: 335.5 },
      { x: 458.5, y: 159.6 }, { x: 486.9, y: 195.9 }, { x: 401.7, y: 183.4 },
      { x: 458.5, y: 298.9 }, { x: 572.1, y: 362.3 },
    ]),
    startLives: 10,
    backgroundTransform: { scale: 1.04, dx: -42, dy: 42 },
  },
  {
    id: 3,
    name: '森林',
    backgroundAsset: 'game_assets/maps/forest2_preview.png',
    path: [
      { x: 362.8, y: 87.3 }, { x: 380.7, y: 97.4 }, { x: 397.0, y: 118.4 },
      { x: 433.8, y: 140.9 }, { x: 519.0, y: 88.7 }, { x: 575.9, y: 123.5 },
      { x: 548.6, y: 140.2 }, { x: 523.6, y: 169.3 }, { x: 377.0, y: 259.0 },
      { x: 396.3, y: 270.8 }, { x: 405.8, y: 281.5 }, { x: 490.6, y: 333.4 },
      { x: 547.4, y: 298.6 }, { x: 490.6, y: 263.9 }, { x: 511.4, y: 251.2 },
      { x: 528.0, y: 231.6 }, { x: 547.4, y: 219.7 }, { x: 604.3, y: 254.5 },
    ],
    airPath: [
      { x: 362.5, y: 65.1 }, { x: 490.3, y: 143.4 }, { x: 376.7, y: 212.9 },
      { x: 433.5, y: 247.7 }, { x: 547.2, y: 178.1 }, { x: 604.0, y: 212.9 },
    ],
    branchPath: [],
    pathWidth: 38,
    slots: createSlots([
      { x: 490.6, y: 290.6 }, { x: 433.8, y: 254.1 }, { x: 547.4, y: 319.0 },
      { x: 405.4, y: 192.6 }, { x: 547.4, y: 251.5 }, { x: 490.6, y: 211.6 },
      { x: 547.4, y: 173.9 }, { x: 604.3, y: 214.7 }, { x: 519.0, y: 118.4 },
      { x: 462.2, y: 158.2 }, { x: 405.4, y: 308.7 }, { x: 462.2, y: 340.5 },
    ]),
    startLives: 10,
  },
  {
    id: 5,
    name: '荒野',
    backgroundAsset: 'game_assets/maps/desert2_preview.png',
    path: [
      { x: 379.3, y: 78.2 }, { x: 408.2, y: 101.1 }, { x: 456.2, y: 130.5 },
      { x: 513.1, y: 95.7 }, { x: 626.7, y: 165.3 }, { x: 569.9, y: 200.0 },
      { x: 541.5, y: 182.7 }, { x: 514.1, y: 199.4 }, { x: 502.9, y: 212.5 },
      { x: 459.6, y: 235.2 }, { x: 448.8, y: 239.6 }, { x: 427.8, y: 252.4 },
      { x: 456.2, y: 269.8 }, { x: 399.4, y: 304.5 }, { x: 513.1, y: 374.1 },
      { x: 569.9, y: 339.3 }, { x: 626.7, y: 374.1 },
    ],
    airPath: [
      { x: 379.3, y: 55.5 }, { x: 569.9, y: 172.1 }, { x: 456.2, y: 241.6 },
      { x: 626.7, y: 345.9 },
    ],
    branchPath: [
      { x: 379.3, y: 78.2 }, { x: 408.2, y: 101.1 }, { x: 456.2, y: 130.5 },
      { x: 513.1, y: 95.7 }, { x: 626.7, y: 165.3 }, { x: 569.9, y: 200.0 },
      { x: 598.3, y: 217.6 }, { x: 484.7, y: 287.2 }, { x: 456.2, y: 269.8 },
      { x: 399.4, y: 304.5 }, { x: 513.1, y: 374.1 }, { x: 569.9, y: 339.3 },
      { x: 626.7, y: 374.1 },
    ],
    pathWidth: 38,
    slots: createSlots([
      { x: 484.7, y: 241.8 }, { x: 541.5, y: 207.0 }, { x: 484.7, y: 175.1 },
      { x: 427.8, y: 205.3 }, { x: 541.5, y: 276.0 }, { x: 598.3, y: 244.6 },
      { x: 456.2, y: 296.7 }, { x: 513.1, y: 328.7 }, { x: 427.8, y: 348.9 },
      { x: 569.9, y: 363.5 }, { x: 569.9, y: 157.7 }, { x: 513.1, y: 122.9 },
    ]),
    startLives: 12,
  },
  {
    id: 2,
    name: '海岛',
    backgroundAsset: 'game_assets/maps/map02_island2.png',
    path: [
      { x: 469.9, y: 108.5 }, { x: 526.7, y: 143.2 }, { x: 583.6, y: 178.0 },
      { x: 612.0, y: 195.4 }, { x: 555.1, y: 230.2 }, { x: 498.3, y: 195.4 },
      { x: 478.6, y: 183.3 }, { x: 458.0, y: 160.8 }, { x: 441.5, y: 149.2 },
      { x: 384.7, y: 184.5 }, { x: 441.5, y: 223.2 }, { x: 498.3, y: 259.6 },
      { x: 441.5, y: 294.3 }, { x: 384.7, y: 329.1 }, { x: 404.0, y: 340.9 },
      { x: 426.0, y: 368.1 }, { x: 441.5, y: 377.7 }, { x: 498.3, y: 342.9 },
      { x: 526.7, y: 325.6 }, { x: 597.8, y: 369.0 },
    ],
    airPath: [
      { x: 469.9, y: 84.3 }, { x: 555.1, y: 136.4 }, { x: 413.1, y: 223.3 },
      { x: 599.6, y: 337.4 },
    ],
    branchPath: [],
    pathWidth: 42,
    slots: createSlots([
      { x: 555.1, y: 192.9 }, { x: 498.3, y: 216.5 }, { x: 441.5, y: 182.9 },
      { x: 498.3, y: 145.2 }, { x: 384.7, y: 215.8 }, { x: 441.5, y: 250.8 },
      { x: 498.3, y: 289.1 }, { x: 441.5, y: 320.5 }, { x: 612.0, y: 228.7 },
      { x: 384.7, y: 283.3 }, { x: 526.7, y: 341.9 }, { x: 583.6, y: 308.6 },
    ]),
    startLives: 10,
  },
  {
    id: 4,
    name: '森林',
    backgroundAsset: 'game_assets/maps/map04_forest3.png',
    path: [
      { x: 455.1, y: 78.3 }, { x: 511.9, y: 113.1 }, { x: 568.8, y: 147.8 },
      { x: 639.8, y: 191.3 }, { x: 583.0, y: 234.7 }, { x: 469.3, y: 165.2 },
      { x: 412.5, y: 200.0 }, { x: 469.3, y: 244.8 }, { x: 412.5, y: 279.5 },
      { x: 469.3, y: 314.3 }, { x: 554.5, y: 262.1 }, { x: 611.4, y: 296.9 },
      { x: 526.1, y: 349.1 }, { x: 611.4, y: 410.5 },
    ],
    airPath: [
      { x: 455.1, y: 57.2 }, { x: 583.0, y: 135.5 }, { x: 469.3, y: 205.0 },
      { x: 583.0, y: 274.5 }, { x: 526.1, y: 309.3 }, { x: 611.4, y: 361.4 },
    ],
    branchPath: [],
    pathWidth: 38,
    slots: createSlots([
      { x: 583.0, y: 183.0 }, { x: 554.5, y: 285.3 }, { x: 469.3, y: 192.1 },
      { x: 611.4, y: 242.7 }, { x: 526.1, y: 228.2 }, { x: 526.1, y: 147.0 },
      { x: 469.3, y: 113.5 }, { x: 412.5, y: 148.2 }, { x: 469.3, y: 270.9 },
      { x: 412.5, y: 222.0 }, { x: 497.7, y: 319.7 }, { x: 583.0, y: 335.7 },
    ]),
    startLives: 10,
  },
  {
    id: 6,
    name: '荒野',
    backgroundAsset: 'game_assets/maps/map06_desert3.png',
    path: [
      { x: 423.3, y: 68.9 }, { x: 508.6, y: 121.0 }, { x: 565.4, y: 86.2 },
      { x: 622.2, y: 121.0 }, { x: 611.1, y: 127.8 }, { x: 591.1, y: 153.9 },
      { x: 508.6, y: 204.4 }, { x: 451.7, y: 169.7 }, { x: 394.9, y: 204.4 },
      { x: 409.8, y: 213.6 }, { x: 428.1, y: 231.6 }, { x: 508.6, y: 280.8 },
      { x: 565.4, y: 246.0 }, { x: 622.2, y: 280.8 }, { x: 565.4, y: 315.6 },
      { x: 622.2, y: 350.3 }, { x: 565.4, y: 385.1 }, { x: 451.7, y: 315.6 },
      { x: 397.4, y: 348.8 },
    ],
    airPath: [
      { x: 423.3, y: 47.8 }, { x: 565.4, y: 134.7 }, { x: 451.7, y: 204.2 },
      { x: 508.6, y: 239.0 }, { x: 397.4, y: 307.0 },
    ],
    branchPath: [],
    pathWidth: 38,
    slots: createSlots([
      { x: 508.6, y: 143.8 }, { x: 565.4, y: 266.9 }, { x: 451.7, y: 197.9 },
      { x: 565.4, y: 109.0 }, { x: 565.4, y: 336.1 }, { x: 508.6, y: 301.3 },
      { x: 451.7, y: 262.6 }, { x: 394.9, y: 232.6 }, { x: 508.6, y: 232.2 },
      { x: 565.4, y: 191.2 }, { x: 451.7, y: 109.0 }, { x: 451.7, y: 334.0 },
    ]),
    startLives: 12,
  },
  {
    id: 7,
    name: '雪地',
    backgroundAsset: 'game_assets/maps/map07_slowfield.png',
    path: [
      { x: 456.5, y: 98.4 }, { x: 541.8, y: 150.5 }, { x: 558.1, y: 160.6 },
      { x: 584.0, y: 189.1 }, { x: 627.0, y: 215.4 }, { x: 570.2, y: 250.2 },
      { x: 456.5, y: 180.6 }, { x: 399.7, y: 215.4 }, { x: 365.6, y: 194.5 },
      { x: 1650.1, y: 258.0 }, { x: 636.1, y: 314.1 }, { x: 598.6, y: 337.1 },
      { x: 519.3, y: 288.6 }, { x: 502.4, y: 272.3 }, { x: 456.5, y: 244.2 },
      { x: 399.7, y: 279.0 }, { x: 442.5, y: 305.2 }, { x: 461.5, y: 322.8 },
      { x: 513.4, y: 354.5 }, { x: 442.3, y: 397.9 }, { x: 401.3, y: 372.8 },
    ],
    airPath: [
      { x: 456.5, y: 80.8 }, { x: 570.2, y: 150.4 }, { x: 456.5, y: 219.9 },
      { x: 513.4, y: 254.7 }, { x: 386.6, y: 332.2 },
    ],
    branchPath: [],
    pathWidth: 38,
    slots: createSlots([
      { x: 456.5, y: 265.6 }, { x: 570.2, y: 201.2 }, { x: 513.4, y: 301.1 },
      { x: 570.2, y: 334.1 }, { x: 456.5, y: 335.9 }, { x: 513.4, y: 161.9 },
      { x: 570.2, y: 117.2 }, { x: 428.1, y: 147.4 }, { x: 399.7, y: 231.2 },
      { x: 570.2, y: 268.4 }, { x: 513.4, y: 232.2 }, { x: 456.5, y: 197.3 },
    ]),
    startLives: 10,
  },
  {
    id: 8,
    name: '雪地',
    backgroundAsset: 'game_assets/maps/map08_slowfield2.png',
    path: [
      { x: 408.7, y: 52.1 }, { x: 493.2, y: 107.4 }, { x: 521.6, y: 124.7 },
      { x: 407.9, y: 194.3 }, { x: 464.8, y: 229.0 }, { x: 592.6, y: 150.8 },
      { x: -1191.0, y: 257.9 }, { x: 393.7, y: 358.9 }, { x: 578.4, y: 246.0 },
      { x: 635.2, y: 280.7 }, { x: 521.6, y: 350.2 }, { x: 578.4, y: 385.0 },
      { x: 608.7, y: 366.5 },
    ],
    airPath: [
      { x: 408.7, y: 28.9 }, { x: 521.6, y: 97.9 }, { x: 407.9, y: 167.4 },
      { x: 578.4, y: 271.7 }, { x: 550.0, y: 289.1 }, { x: 606.8, y: 323.9 },
    ],
    branchPath: [],
    pathWidth: 38,
    slots: createSlots([
      { x: 521.6, y: 299.0 }, { x: 521.6, y: 143.0 }, { x: 521.6, y: 218.7 },
      { x: 464.8, y: 178.3 }, { x: 464.8, y: 108.6 }, { x: 578.4, y: 184.2 },
      { x: 464.8, y: 254.1 }, { x: 407.9, y: 214.7 }, { x: 578.4, y: 264.4 },
      { x: 464.8, y: 336.8 }, { x: 521.6, y: 368.5 }, { x: 578.4, y: 340.4 },
    ]),
    startLives: 10,
  },
  {
    id: 9,
    name: '火山',
    backgroundAsset: 'game_assets/maps/map09_volcano.png',
    path: [
      { x: 423.9, y: 65.9 }, { x: 487.8, y: 108.4 }, { x: 509.1, y: 125.0 },
      { x: 565.9, y: 90.3 }, { x: 565.9, y: 90.3 }, { x: 588.6, y: 107.4 },
      { x: 622.7, y: 128.3 }, { x: 537.5, y: 180.8 }, { x: 594.3, y: 219.2 },
      { x: 423.9, y: 327.9 }, { x: 480.7, y: 366.3 }, { x: 565.9, y: 314.4 },
      { x: 617.6, y: 346.0 },
    ],
    airPath: [
      { x: 395.4, y: 59.9 }, { x: 537.5, y: 146.8 }, { x: 452.3, y: 198.9 },
      { x: 615.1, y: 298.5 },
    ],
    branchPath: [
      { x: 367.0, y: 101.1 }, { x: 427.6, y: 140.7 }, { x: 452.3, y: 159.6 },
      { x: 395.4, y: 194.4 }, { x: 417.2, y: 211.6 }, { x: 452.3, y: 233.1 },
      { x: 537.5, y: 180.8 }, { x: 594.3, y: 218.7 }, { x: 423.9, y: 328.5 },
      { x: 480.7, y: 366.3 }, { x: 565.9, y: 314.4 }, { x: 617.6, y: 346.0 },
    ],
    pathWidth: 38,
    slots: createSlots([
      { x: 452.3, y: 114.1 }, { x: 509.1, y: 148.9 }, { x: 537.5, y: 201.0 },
      { x: 480.7, y: 314.8 }, { x: 537.5, y: 278.5 }, { x: 452.3, y: 187.3 },
      { x: 565.9, y: 114.3 }, { x: 594.3, y: 171.0 }, { x: 480.7, y: 236.1 },
      { x: 423.9, y: 270.9 }, { x: 594.3, y: 236.3 }, { x: 537.5, y: 344.8 },
    ]),
    startLives: 10,
  },
  {
    id: 10,
    name: '火山',
    backgroundAsset: 'game_assets/maps/map10_volcano2.png',
    path: [
      { x: 429.0, y: 84.1 }, { x: 447.9, y: 95.7 }, { x: 464.1, y: 110.8 },
      { x: 542.3, y: 158.6 }, { x: 485.5, y: 193.4 }, { x: 428.7, y: 156.2 },
      { x: 371.9, y: 193.4 }, { x: 485.5, y: 262.9 }, { x: 570.7, y: 210.2 },
      { x: 627.6, y: 245.0 }, { x: 602.5, y: 263.3 }, { x: 542.3, y: 301.2 },
      { x: 599.2, y: 337.4 }, { x: 587.9, y: 340.7 }, { x: 542.3, y: 368.4 },
      { x: 599.7, y: 401.1 },
    ],
    airPath: [
      { x: 429.0, y: 56.2 }, { x: 542.3, y: 125.5 }, { x: 428.7, y: 195.0 },
      { x: 542.3, y: 264.6 }, { x: 485.5, y: 299.3 }, { x: 603.1, y: 371.3 },
    ],
    branchPath: [
      { x: 429.0, y: 84.1 }, { x: 447.8, y: 95.6 }, { x: 464.1, y: 110.7 },
      { x: 542.3, y: 158.6 }, { x: 485.5, y: 193.4 }, { x: 428.7, y: 156.3 },
      { x: 371.9, y: 193.4 }, { x: 485.5, y: 262.9 }, { x: 400.3, y: 314.5 },
      { x: 457.1, y: 349.3 }, { x: 542.3, y: 301.2 }, { x: 599.2, y: 337.4 },
      { x: 587.8, y: 340.7 }, { x: 542.3, y: 368.4 }, { x: 599.3, y: 400.8 },
    ],
    pathWidth: 38,
    slots: createSlots([
      { x: 485.5, y: 137.8 }, { x: 513.9, y: 261.7 }, { x: 457.1, y: 296.5 },
      { x: 570.7, y: 227.0 }, { x: 485.5, y: 204.3 }, { x: 542.3, y: 178.1 },
      { x: 428.7, y: 244.9 }, { x: 428.7, y: 176.2 }, { x: 542.3, y: 313.9 },
      { x: 485.5, y: 348.6 }, { x: 400.3, y: 331.2 }, { x: 428.7, y: 110.8 },
    ]),
    startLives: 10,
  },
  {
    id: 11,
    name: '火山基地',
    backgroundAsset: 'game_assets/maps/map11_base.png',
    path: [
      { x: 337.9, y: 120.9 }, { x: 357.2, y: 132.7 }, { x: 367.7, y: 143.0 },
      { x: 390.4, y: 156.9 }, { x: 400.8, y: 166.9 }, { x: 448.9, y: 196.3 },
      { x: 460.6, y: 198.5 }, { x: 471.7, y: 206.6 }, { x: 448.2, y: 224.6 },
      { x: 378.8, y: 267.0 }, { x: 358.1, y: 276.1 }, { x: 379.6, y: 293.5 },
      { x: 479.5, y: 354.6 }, { x: 500.1, y: 363.0 }, { x: 521.3, y: 354.1 },
      { x: 617.2, y: 295.4 }, { x: 642.2, y: 276.1 }, { x: 618.8, y: 265.6 },
      { x: 551.6, y: 224.5 }, { x: 528.5, y: 206.6 }, { x: 549.5, y: 197.4 },
      { x: 614.3, y: 155.3 },
    ],
    airPath: [
      { x: 337.9, y: 100.2 }, { x: 357.2, y: 112.0 }, { x: 367.7, y: 118.5 },
      { x: 390.4, y: 132.4 }, { x: 400.8, y: 138.7 }, { x: 448.9, y: 168.1 },
      { x: 460.6, y: 175.3 }, { x: 471.7, y: 182.1 }, { x: 448.2, y: 196.5 },
      { x: 378.8, y: 238.9 }, { x: 358.1, y: 251.6 }, { x: 379.6, y: 264.8 },
      { x: 479.5, y: 325.9 }, { x: 500.1, y: 338.5 }, { x: 521.3, y: 325.6 },
      { x: 617.2, y: 266.9 }, { x: 642.2, y: 251.6 }, { x: 618.8, y: 237.3 },
      { x: 551.6, y: 196.2 }, { x: 528.5, y: 182.1 }, { x: 549.5, y: 169.3 },
      { x: 614.3, y: 129.6 },
    ],
    branchPath: [],
    pathWidth: 42,
    slots: createSlots([
      { x: 500.1, y: 212.8 }, { x: 443.3, y: 150.1 }, { x: 414.9, y: 202.2 },
      { x: 414.9, y: 265.0 }, { x: 386.5, y: 317.1 }, { x: 443.3, y: 351.9 },
      { x: 500.1, y: 317.1 }, { x: 556.9, y: 351.9 }, { x: 613.8, y: 317.1 },
      { x: 585.3, y: 265.0 }, { x: 585.3, y: 202.2 }, { x: 556.9, y: 150.0 },
    ]),
    startLives: 10,
  },
  createFestivalLayout(12, '海岛', 'game_assets/maps/island1_preview.png'),
  createFestivalLayout(13, '海岛', 'game_assets/maps/island1_preview.png'),
  createFestivalLayout(14, '海岛', 'game_assets/maps/island1_preview.png'),
  {
    id: 15,
    name: '竞技场',
    backgroundAsset: '',
    path: [],
    airPath: [],
    branchPath: [],
    pathWidth: 0,
    slots: createSlots([
      { x: 403.2, y: 254.5 }, { x: 465.8, y: 254.5 }, { x: 534.2, y: 254.5 },
      { x: 596.8, y: 254.5 }, { x: 403.2, y: 225.2 }, { x: 465.8, y: 225.2 },
      { x: 534.2, y: 225.2 }, { x: 596.8, y: 225.2 }, { x: 403.2, y: 197.5 },
      { x: 465.8, y: 197.5 }, { x: 534.2, y: 197.5 }, { x: 596.8, y: 197.5 },
      { x: 403.2, y: 349.0 }, { x: 465.8, y: 349.0 }, { x: 534.2, y: 349.0 },
      { x: 596.8, y: 349.0 }, { x: 403.2, y: 380.0 }, { x: 465.8, y: 380.0 },
      { x: 534.2, y: 380.0 }, { x: 596.8, y: 380.0 }, { x: 403.2, y: 409.5 },
      { x: 465.8, y: 409.5 }, { x: 534.2, y: 409.5 }, { x: 596.8, y: 409.5 },
    ]),
    startLives: 10,
  },
];

function createFestivalLayout(id: number, name: string, backgroundAsset: string): ChapterLayout {
  return {
    id,
    name,
    backgroundAsset,
    path: [
      { x: 349.1, y: 218.1 }, { x: 501.8, y: 323.4 },
      { x: 651.1, y: 220.5 }, { x: 463.4, y: 91.0 },
    ],
    airPath: [
      { x: 349.1, y: 199.8 }, { x: 501.8, y: 305.1 },
      { x: 651.1, y: 202.2 }, { x: 463.4, y: 72.7 },
    ],
    branchPath: [],
    pathWidth: 42,
    slots: createSlots([
      { x: 502.1, y: 264.7 }, { x: 537.9, y: 240.0 }, { x: 573.4, y: 215.5 },
      { x: 475.6, y: 246.4 }, { x: 511.4, y: 222.0 }, { x: 546.9, y: 197.5 },
      { x: 449.0, y: 228.4 }, { x: 484.8, y: 203.7 }, { x: 520.4, y: 179.2 },
      { x: 422.5, y: 210.1 }, { x: 458.3, y: 185.4 }, { x: 493.9, y: 160.9 },
    ]),
    startLives: 10,
  };
}

const CHAPTER_NAMES = [
  '海岛', '森林', '荒野', '雪地', '火山', '海岛', '森林', '荒野',
  '雪地', '火山', '海岛', '森林', '荒野', '雪地', '火山', '火山',
];

function createChapterLayouts(): ChapterLayout[] {
  return originalChapters.map((chapter) => {
    const map = originalMaps.find((item) => item.id === chapter.mapId);
    const mapId = map?.id ?? 1;
    const template = MAP_LAYOUTS.find((item) => item.id === mapId) ?? MAP_LAYOUTS[0];
    return {
      id: chapter.id,
      name: CHAPTER_NAMES[chapter.id - 1] ?? `第${chapter.id}章`,
      backgroundAsset: template.backgroundAsset,
      path: template.path,
      airPath: template.airPath,
      branchPath: template.branchPath,
      pathWidth: template.pathWidth,
      slots: template.slots,
      startLives: chapter.id <= 3 ? template.startLives : 10,
    };
  });
}

const CHAPTER_LAYOUTS: ChapterLayout[] = createChapterLayouts();

function createSpawnGroups(source: OriginalLevel): SpawnGroup[] {
  const groups: SpawnGroup[] = [];
  let startTime = 0;
  let previousEnemy: OriginalEnemy | undefined;
  for (const symbol of source.sequence) {
    const monsterIndex = symbol.charCodeAt(0) - 97;
    const sourceEnemyId = symbol === 's'
      ? source.bossId
      : source.monsterIds[monsterIndex];
    if (!sourceEnemyId) {
      continue;
    }
    const enemy = originalEnemies.find((item) => item.id === sourceEnemyId);
    if (!enemy) {
      continue;
    }
    if (previousEnemy) {
      startTime += (ENEMY_INTERVAL_DIST + previousEnemy.radius + enemy.radius) / previousEnemy.speed;
    }
    groups.push({
      enemyId: `enemy_${enemy.id}`,
      count: 1,
      startTime,
      interval: 0,
    });
    if (symbol !== 's') {
      previousEnemy = enemy;
    }
  }
  return groups;
}

function createEnemyHpTable(source: OriginalLevel): Record<string, number> {
  const table: Record<string, number> = {};
  const enemyIds = source.monsterIds.slice();
  if (source.bossId > 0) {
    enemyIds.push(source.bossId);
  }
  for (const enemyId of enemyIds) {
    const enemy = originalEnemies.find((item) => item.id === enemyId);
    const definitionId = `enemy_${enemyId}`;
    if (enemy && table[definitionId] === undefined) {
      table[definitionId] = calculateOriginalEnemyHp(source, enemy);
    }
  }
  return table;
}

function createLevelDefinitions(): LevelDefinition[] {
  return originalLevels.map((source) => {
    const layout = CHAPTER_LAYOUTS[source.chapter - 1];
    const bossLevel = source.type === 1 || source.bossId > 0;
    const groups = createSpawnGroups(source);
    const enemyHp = createEnemyHpTable(source);
    const waves = groups.length > 0
      ? [{
        id: '1',
        name: bossLevel ? '敌将决战' : '敌军来袭',
        groups,
      }]
      : [];
    const definition: LevelDefinition = {
      id: `level${source.id}`,
      name: `第 ${source.id} 关`,
      description: `${layout.name}防线 · ${bossLevel ? '阻止敌将突破' : '守住据点'}`,
      width: 1000,
      height: 600,
      backgroundAsset: layout.backgroundAsset,
      path: layout.path,
      airPath: layout.airPath,
      branchPath: layout.branchPath,
      pathWidth: layout.pathWidth,
      slots: layout.slots.slice(0, source.fortNum),
      backgroundTransform: layout.backgroundTransform,
      startingCoins: 25,
      coinGain: source.gain,
      coinCost: source.cost,
      startLives: layout.startLives,
      waves,
      recommendedPower: Math.round(source.lvAdjust * source.difficultyAdjust),
      chapter: source.chapter,
      originalLevelId: source.id,
      bossLevel,
      enemyHint: source.enemyHint ?? undefined,
      enemyHp,
    };
    return definition;
  });
}

export const towerDefinitions: TowerDefinition[] = createTowerDefinitions();
export const enemyDefinitions: EnemyDefinition[] = createEnemyDefinitions();
export const heroDefinitions: HeroDefinition[] = createHeroDefinitions();
export const skills: SkillDefinition[] = createSkills();
export const levels: LevelDefinition[] = createLevelDefinitions();

export interface ChapterSummary {
  id: number;
  name: string;
  startLevel: number;
  endLevel: number;
  backgroundAsset: string;
}

export const chapters: ChapterSummary[] = originalChapters.map((chapter, index) => ({
  id: chapter.id,
  name: CHAPTER_LAYOUTS[index].name,
  startLevel: index === 0 ? 1 : originalChapters[index - 1].endLevel + 1,
  endLevel: chapter.endLevel,
  backgroundAsset: CHAPTER_LAYOUTS[index].backgroundAsset,
}));
