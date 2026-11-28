import { EnemyDefinition, LevelDefinition, SkillDefinition, TowerDefinition } from '../entry/src/main/ets/game/model';

export const tower: TowerDefinition = {
  id: 'archer',
  name: '弓箭手',
  description: '',
  cost: 50,
  damage: 20,
  damageType: 'physical',
  range: 160,
  attackInterval: 0.5,
  projectileSpeed: 600,
  targetMode: 'first',
  targetsFlying: false,
  splashRadius: 0,
  slowRatio: 1,
  slowDuration: 0,
  maxLevel: 3,
  upgradeCosts: [40, 70],
  damageGrowth: [15, 25],
  rangeGrowth: [10, 15],
  asset: '',
  projectileAsset: '',
};

export const enemy: EnemyDefinition = {
  id: 'grunt',
  name: '小兵',
  hp: 50,
  speed: 100,
  reward: 10,
  armor: 0,
  magicResist: 0,
  flying: false,
  leakDamage: 1,
  asset: '',
  scale: 1,
};

export const level: LevelDefinition = {
  id: 'test',
  name: '测试关卡',
  description: '',
  width: 1000,
  height: 600,
  backgroundAsset: '',
  path: [
    { x: 0, y: 300 },
    { x: 1000, y: 300 },
  ],
  pathWidth: 70,
  slots: [
    { id: 'a', x: 300, y: 220 },
    { id: 'b', x: 700, y: 380 },
  ],
  startGold: 100,
  startLives: 10,
  waves: [
    {
      id: '1',
      name: '第一波',
      clearReward: 20,
      groups: [{ enemyId: 'grunt', count: 2, startTime: 0, interval: 0.5 }],
    },
  ],
  recommendedPower: 1,
};

export const strike: SkillDefinition = {
  id: 'strike',
  name: '打击',
  description: '',
  kind: 'damage',
  cooldown: 5,
  value: 50,
  radius: 0,
  duration: 0,
  asset: '',
};
