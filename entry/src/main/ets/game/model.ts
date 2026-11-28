export interface Point {
  x: number;
  y: number;
}

export interface SlotDefinition {
  id: string;
  x: number;
  y: number;
}

export type TargetMode = 'first' | 'strong' | 'near';
export type DamageType = 'physical' | 'magic' | 'true';

export interface TowerDefinition {
  id: string;
  name: string;
  description: string;
  cost: number;
  damage: number;
  damageType: DamageType;
  range: number;
  attackInterval: number;
  projectileSpeed: number;
  targetMode: TargetMode;
  targetsFlying: boolean;
  splashRadius: number;
  slowRatio: number;
  slowDuration: number;
  poisonDamage?: number;
  poisonDuration?: number;
  stunDuration?: number;
  maxLevel: number;
  upgradeCosts: number[];
  damageGrowth: number[];
  rangeGrowth: number[];
  asset: string;
  projectileAsset: string;
  sourceId?: number;
  series?: number;
}

export interface EnemyDefinition {
  id: string;
  name: string;
  hp: number;
  speed: number;
  reward: number;
  armor: number;
  magicResist: number;
  flying: boolean;
  lineType?: number;
  leakDamage: number;
  asset: string;
  scale: number;
  energy?: number;
  boss?: boolean;
}

export interface HeroDefinition {
  id: string;
  name: string;
  damage: number;
  damageType: DamageType;
  range: number;
  attackInterval: number;
  projectileSpeed: number;
  asset: string;
  sourceId?: number;
}

export interface SpawnGroup {
  enemyId: string;
  count: number;
  startTime: number;
  interval: number;
}

export interface WaveDefinition {
  id: string;
  name: string;
  groups: SpawnGroup[];
  clearReward: number;
}

export interface LevelDefinition {
  id: string;
  name: string;
  description: string;
  width: number;
  height: number;
  backgroundAsset: string;
  path: Point[];
  airPath?: Point[];
  branchPath?: Point[];
  pathWidth: number;
  slots: SlotDefinition[];
  startGold: number;
  startLives: number;
  waves: WaveDefinition[];
  recommendedPower: number;
  chapter?: number;
  originalLevelId?: number;
  bossLevel?: boolean;
  enemyHpScale?: number;
}

export type SkillKind = 'damage' | 'stun' | 'haste';

export interface SkillDefinition {
  id: string;
  name: string;
  description: string;
  kind: SkillKind;
  cooldown: number;
  value: number;
  radius: number;
  duration: number;
  asset: string;
  energyCost?: number;
  unlockLevel?: number;
  damageRate?: number;
  bossDamageRate?: number;
  minionInstantKill?: boolean;
}

export class Enemy {
  id: number = 0;
  definitionId: string = '';
  hp: number = 0;
  maxHp: number = 0;
  progress: number = 0;
  routeIndex: number = 0;
  pathLength: number = 0;
  x: number = 0;
  y: number = 0;
  angle: number = 0;
  slowRatio: number = 1;
  slowRemaining: number = 0;
  poisonDamage: number = 0;
  poisonRemaining: number = 0;
  stunRemaining: number = 0;
  hitFlash: number = 0;
  alive: boolean = true;

  constructor(id: number, definition: EnemyDefinition, start: Point) {
    this.id = id;
    this.definitionId = definition.id;
    this.hp = definition.hp;
    this.maxHp = definition.hp;
    this.x = start.x;
    this.y = start.y;
  }
}

export class Tower {
  slotId: string = '';
  definitionId: string = '';
  level: number = 1;
  cooldown: number = 0;
  targetId: number = -1;
  angle: number = 0;
  attackFlash: number = 0;
  investedGold: number = 0;

  get upgradeLevel(): number {
    return this.level + 1;
  }
}

export class Hero {
  definitionId: string = '';
  cooldown: number = 0;
  angle: number = 0;
  attackFlash: number = 0;
}

export class Projectile {
  id: number = 0;
  towerSlotId: string = '';
  targetId: number = -1;
  x: number = 0;
  y: number = 0;
  previousX: number = 0;
  previousY: number = 0;
  speed: number = 0;
  damage: number = 0;
  damageType: DamageType = 'physical';
  splashRadius: number = 0;
  slowRatio: number = 1;
  slowDuration: number = 0;
  poisonDamage?: number;
  poisonDuration?: number;
  stunDuration?: number;
  alive: boolean = true;
}

export class VisualEffect {
  id: number = 0;
  kind: 'hit' | 'explosion' | 'gold' | 'leak' | 'skill' | 'build' | 'merge' = 'hit';
  x: number = 0;
  y: number = 0;
  radius: number = 0;
  remaining: number = 0;
  duration: number = 0;
  text: string = '';
}

export interface SkillState {
  definitionId: string;
  cooldownRemaining: number;
}

export type BattlePhase = 'preparation' | 'running' | 'paused' | 'victory' | 'defeat';

export interface BattleSnapshot {
  phase: BattlePhase;
  gold: number;
  lives: number;
  waveIndex: number;
  totalWaves: number;
  enemiesRemaining: number;
  selectedSlotId: string;
  selectedBuildId: string;
  speed: number;
  elapsed: number;
  skillEnergy: number;
}

export type BattleEventKind =
  | 'build'
  | 'merge'
  | 'upgrade'
  | 'sell'
  | 'shoot'
  | 'hit'
  | 'kill'
  | 'leak'
  | 'wave'
  | 'skill'
  | 'victory'
  | 'defeat';

export interface BattleEvent {
  kind: BattleEventKind;
  x: number;
  y: number;
  value: number;
  text: string;
}
