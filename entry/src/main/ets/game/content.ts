import {
  EnemyDefinition,
  HeroDefinition,
  LevelDefinition,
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
  originalTowerAttributes,
  originalTowerCards,
} from './originalData';

// The original AF unit is not recovered; ten seconds preserves its relative cadence.
const ATTACK_FREQUENCY_WINDOW = 10;
const ENEMY_SPEED_SCALE = 6;
const SPAWN_INTERVAL = 0.65;
const TOWER_ASSET_ROOT = 'game_assets/towers';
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

const BASE_ENEMY_HP: Record<number, number> = {
  1: 220,
  2: 180,
  3: 55,
  4: 160,
  5: 70,
  6: 85,
  7: 240,
  8: 260,
  9: 190,
  10: 75,
  11: 280,
  12: 210,
  13: 320,
  14: 420,
};

function createTowerDefinitions(): TowerDefinition[] {
  return originalTowerCards.map((card, index) => {
    const rows = originalTowerAttributes[index];
    const first = rows[0];
    const damageGrowth: number[] = [];
    const rangeGrowth: number[] = [];
    for (let level = 1; level < rows.length; level++) {
      damageGrowth.push(rows[level][0] - rows[level - 1][0]);
      rangeGrowth.push(rows[level][2] - rows[level - 1][2]);
    }
    const effectId = first[4];
    const effectValue = first[5];
    const splashRadius = card.id === 14
      ? 1000
      : card.type === 2 || card.id === 24 || card.id === 26 || card.id === 34 || card.id === 36
        ? 70
        : 0;
    return {
      id: `tower_${card.id}`,
      name: card.name,
      description: card.description,
      cost: 0,
      damage: first[0],
      damageType: card.type === 3 || card.type === 4 ? 'magic' : 'physical',
      range: first[2],
      attackInterval: ATTACK_FREQUENCY_WINDOW / Math.max(1, first[1]),
      projectileSpeed: card.type === 2 ? 360 : 560,
      targetMode: card.type === 2 ? 'strong' : 'first',
      targetsFlying: true,
      splashRadius,
      slowRatio: effectId === 101 ? Math.max(0.1, 1 - effectValue / 100) : 1,
      slowDuration: effectId === 101 ? 2 : 0,
      poisonDamage: effectId === 51 && card.type === 3 ? first[3] : 0,
      poisonDuration: effectId === 51 && card.type === 3 ? 1 : 0,
      stunDuration: effectId === 51 && card.type === 4 ? effectValue / 100 : 0,
      maxLevel: rows.length,
      upgradeCosts: [],
      damageGrowth,
      rangeGrowth,
      asset: `${TOWER_ASSET_ROOT}/${card.model.split('/').pop()}_preview.png`,
      projectileAsset: '',
      sourceId: card.id,
      series: card.type,
    };
  });
}

function createEnemyDefinitions(): EnemyDefinition[] {
  return originalEnemies.map((enemy) => {
    const boss = enemy.type === 1 || enemy.id === 7 || enemy.id === 8 || enemy.id === 11 ||
      enemy.id === 13 || enemy.id === 14;
    return {
      id: `enemy_${enemy.id}`,
      name: enemy.name,
      hp: Math.round((BASE_ENEMY_HP[enemy.id] ?? 100) * enemy.hpAdjust / 100),
      speed: enemy.speed * ENEMY_SPEED_SCALE,
      reward: enemy.energy,
      armor: enemy.type === 1 ? 35 : enemy.id === 4 || enemy.id === 12 ? 25 : 5,
      magicResist: enemy.type === 1 ? 25 : 0,
      flying: enemy.flying,
      lineType: enemy.lineType,
      leakDamage: enemy.id === 14 ? 5 : boss ? 2 : 1,
      asset: ENEMY_ASSETS[enemy.model]
        ? `game_assets/enemies/${ENEMY_ASSETS[enemy.model]}`
        : '',
      scale: Math.max(0.8, Math.min(1.8, enemy.radius * 0.45 + 0.5)),
      energy: enemy.energy,
      boss,
    };
  });
}

function createHeroDefinitions(): HeroDefinition[] {
  return originalHeroes.map((hero) => ({
    id: `hero_${hero.id}`,
    name: hero.name,
    damage: hero.attack,
    damageType: hero.id >= 7000 ? 'magic' : 'physical',
    range: hero.range,
    attackInterval: ATTACK_FREQUENCY_WINDOW / Math.max(1, hero.attackFrequency),
    projectileSpeed: 620,
    asset: '',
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
    radius: skill.sourceId === 200 ? 220 : 0,
    duration: skill.sourceId === 300 ? 2 : 0,
    asset: SKILL_ASSETS[skill.sourceId] ?? '',
    energyCost: 100,
    unlockLevel: skill.unlockLevel,
    damageRate: skill.damageRate / 10000,
    bossDamageRate: skill.bossDamageRate / 10000,
    minionInstantKill: true,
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
];

const CHAPTER_NAMES = [
  '海岛', '森林', '荒野', '雪地', '火山', '海岛', '森林', '荒野',
  '雪地', '火山', '海岛', '森林', '荒野', '雪地', '火山', '火山',
];

function createChapterLayouts(): ChapterLayout[] {
  return originalChapters.map((chapter) => {
    const map = originalMaps.find((item) => item.id === chapter.mapId);
    const mapId = map?.id ?? 1;
    const template = MAP_LAYOUTS.find((item) => item.id === mapId) ?? MAP_LAYOUTS[
      mapId === 3 || mapId === 4 || mapId === 7 || mapId === 8
        ? 1
        : mapId === 5 || mapId === 6 || mapId === 9 || mapId === 10 || mapId === 11 ? 2 : 0
    ];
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

function createSpawnGroups(enemyId: string, count: number, boss: boolean): SpawnGroup[] {
  if (count <= 0) {
    return [];
  }
  return [{
    enemyId,
    count,
    startTime: 0,
    interval: boss ? 1 : SPAWN_INTERVAL,
  }];
}

function createLevelDefinitions(): LevelDefinition[] {
  return originalLevels.map((source) => {
    const layout = CHAPTER_LAYOUTS[source.chapter - 1];
    const bossLevel = source.type === 1 || source.bossId > 0;
    const enemyId = bossLevel ? `enemy_${source.bossId}` : `enemy_${source.monsterId}`;
    const enemySourceId = bossLevel ? source.bossId : source.monsterId;
    const enemy = originalEnemies.find((item) => item.id === enemySourceId);
    const hpScale = (enemy?.hpAdjust ?? 100) / 100 * source.lvAdjust / 100;
    const groups = createSpawnGroups(enemyId, source.sequence.length, bossLevel);
    const waves = groups.length > 0
      ? [{
        id: '1',
        name: bossLevel ? '敌将决战' : '敌军来袭',
        groups,
        clearReward: source.gain,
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
      startGold: 0,
      startLives: layout.startLives,
      waves,
      recommendedPower: Math.round(source.lvAdjust * source.difficultyAdjust),
      chapter: source.chapter,
      originalLevelId: source.id,
      bossLevel,
      enemyHpScale: hpScale,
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
