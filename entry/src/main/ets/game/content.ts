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
  pathWidth: number;
  slots: SlotDefinition[];
  startLives: number;
}

const BASE_CHAPTER_LAYOUTS: ChapterLayout[] = [
  {
    id: 1,
    name: '海岛',
    backgroundAsset: '',
    path: [
      { x: -30, y: 300 },
      { x: 280, y: 300 },
      { x: 280, y: 130 },
      { x: 650, y: 130 },
      { x: 650, y: 470 },
      { x: 1030, y: 470 },
    ],
    pathWidth: 68,
    slots: [
      { id: 'a', x: 150, y: 210 },
      { id: 'b', x: 410, y: 220 },
      { id: 'c', x: 510, y: 380 },
      { id: 'd', x: 760, y: 360 },
      { id: 'e', x: 850, y: 500 },
      { id: 'f', x: 180, y: 400 },
      { id: 'g', x: 560, y: 245 },
      { id: 'h', x: 820, y: 210 },
    ],
    startLives: 10,
  },
  {
    id: 2,
    name: '森林',
    backgroundAsset: '',
    path: [
      { x: -30, y: 100 },
      { x: 200, y: 100 },
      { x: 200, y: 500 },
      { x: 480, y: 500 },
      { x: 480, y: 180 },
      { x: 760, y: 180 },
      { x: 760, y: 460 },
      { x: 1030, y: 460 },
    ],
    pathWidth: 64,
    slots: [
      { id: 'a', x: 320, y: 180 },
      { id: 'b', x: 330, y: 390 },
      { id: 'c', x: 580, y: 330 },
      { id: 'd', x: 650, y: 90 },
      { id: 'e', x: 870, y: 330 },
      { id: 'f', x: 900, y: 520 },
      { id: 'g', x: 120, y: 300 },
      { id: 'h', x: 600, y: 470 },
      { id: 'i', x: 650, y: 285 },
      { id: 'j', x: 880, y: 170 },
      { id: 'k', x: 370, y: 110 },
      { id: 'l', x: 870, y: 555 },
    ],
    startLives: 10,
  },
  {
    id: 3,
    name: '荒野',
    backgroundAsset: '',
    path: [
      { x: -30, y: 480 },
      { x: 180, y: 480 },
      { x: 180, y: 120 },
      { x: 420, y: 120 },
      { x: 420, y: 480 },
      { x: 660, y: 480 },
      { x: 660, y: 120 },
      { x: 840, y: 120 },
      { x: 840, y: 480 },
      { x: 1030, y: 480 },
    ],
    pathWidth: 60,
    slots: [
      { id: 'a', x: 290, y: 220 },
      { id: 'b', x: 300, y: 380 },
      { id: 'c', x: 530, y: 220 },
      { id: 'd', x: 540, y: 390 },
      { id: 'e', x: 750, y: 220 },
      { id: 'f', x: 750, y: 380 },
      { id: 'g', x: 930, y: 360 },
      { id: 'h', x: 90, y: 340 },
      { id: 'i', x: 300, y: 90 },
      { id: 'j', x: 530, y: 550 },
      { id: 'k', x: 660, y: 285 },
      { id: 'l', x: 930, y: 550 },
    ],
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
    const templateIndex = mapId === 3 || mapId === 4
      ? 1
      : mapId === 5 || mapId === 6 || mapId === 9 || mapId === 10 || mapId === 11 ? 2 : 0;
    const template = BASE_CHAPTER_LAYOUTS[templateIndex];
    return {
      id: chapter.id,
      name: CHAPTER_NAMES[chapter.id - 1] ?? `第${chapter.id}章`,
      backgroundAsset: '',
      path: template.path,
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
