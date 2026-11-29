export const MAX_SKILL_ENERGY = 1000;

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

export const BUFF_POISON = 1;
export const BUFF_SLOW = 2;
export const BUFF_FROZEN = 3;
export const BUFF_INC_DMG = 10;
export const BUFF_TRIGGER_INTERVAL = 0.5;

export interface AttackEffect {
  buffId: number;
  duration: number;
  value?: number;
}

export interface TowerDefinition {
  id: string;
  name: string;
  description: string;
  damage: number;
  damageType: DamageType;
  range: number;
  attackInterval: number;
  projectileSpeed: number;
  targetMode: TargetMode;
  targetsFlying: boolean;
  splashRadius: number;
  critChance: number;
  critBonus: number;
  attackEffectsByLevel: AttackEffect[][];
  maxLevel: number;
  damageGrowth: number[];
  rangeGrowth: number[];
  asset: string;
  projectileAsset: string;
  sourceId?: number;
  series?: number;
  attackDelay?: number;
  attackWarning?: boolean;
  fixedTurret?: boolean;
  playsAttackAnimation?: boolean;
}

export interface EnemyDefinition {
  id: string;
  name: string;
  hp: number;
  speed: number;
  flying: boolean;
  lineType?: number;
  leakDamage: number;
  asset: string;
  scale: number;
  /** 原版 `prop.HPHeight`：模型根节点到血条锚点的世界坐标高度。缺省时按 scale 推算。 */
  hpHeight?: number;
  energy: number;
  boss?: boolean;
  frozenTime?: number;
}

export interface HeroDefinition {
  id: string;
  name: string;
  damage: number;
  damageType: DamageType;
  range: number;
  attackInterval: number;
  projectileSpeed: number;
  splashRadius: number;
  critChance: number;
  critBonus: number;
  effectDamage: number;
  attackEffects: AttackEffect[];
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
  startingCoins: number;
  coinGain: number;
  coinCost: number;
  startLives: number;
  waves: WaveDefinition[];
  recommendedPower: number;
  chapter?: number;
  originalLevelId?: number;
  /** 原版 `prop_level.Type == 1`：Boss 关，每 5 关一个。 */
  bossLevel?: boolean;
  /** 原版 `prop_level.EnemyHint`：非空才显示敌人预警，大部分关卡为 null。 */
  enemyHint?: number;
  enemyHp?: Record<string, number>;
  /**
   * 背景图的校准变换：把「场景相机渲染出来的地图图」对齐到关卡坐标系。
   *
   * 原版战斗用的是运行期透视相机，而地图 PNG 是用场景里的编辑器相机渲的，两者取景不同，
   * 于是同一套 world→level 投影下，图上的沙路会比敌人路线整体偏移。实测（1260×2844 真机
   * 截图 + 4K 底图双向拟合，沙路命中率 0.45→0.95）所需平移为 level 单位 (-45, +45)、缩放 1.04。
   */
  backgroundTransform?: BackgroundTransform;
}

/** 背景图校准：先把图放大 `scale`，再在关卡坐标系里平移 (dx, dy)。 */
export interface BackgroundTransform {
  scale: number;
  dx: number;
  dy: number;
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
  energyCost: number;
  unlockLevel?: number;
  damageRate?: number;
  bossDamageRate?: number;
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
  poisonActive: boolean = false;
  poisonRemaining: number = 0;
  poisonLastTriggerRemaining: number = 0;
  poisonTriggered: boolean = false;
  poisonCritChance: number = 0;
  poisonCritBonus: number = 0;
  stunRemaining: number = 0;
  incDamageRate: number = 0;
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
  critChance: number = 0;
  critBonus: number = 0;
  effectDamage: number = 0;
  attackEffects: AttackEffect[] = [];
  alive: boolean = true;
}

export class VisualEffect {
  id: number = 0;
  kind: 'hit' | 'explosion' | 'gold' | 'leak' | 'skill' | 'build' | 'merge'
    | 'damage' | 'critical' | 'star' = 'hit';
  x: number = 0;
  y: number = 0;
  radius: number = 0;
  remaining: number = 0;
  duration: number = 0;
  text: string = '';
  critical: boolean = false;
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
  | 'card'
  | 'merge'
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
