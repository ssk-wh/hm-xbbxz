import {
  AttackEffect,
  BattleEvent,
  BattlePhase,
  BattleSnapshot,
  BUFF_FROZEN,
  BUFF_INC_DMG,
  BUFF_POISON,
  BUFF_SLOW,
  BUFF_TRIGGER_INTERVAL,
  Enemy,
  EnemyDefinition,
  Hero,
  HeroDefinition,
  LevelDefinition,
  MAX_SKILL_ENERGY,
  Point,
  Projectile,
  SkillDefinition,
  SkillState,
  SlotDefinition,
  SpawnGroup,
  Tower,
  TowerDefinition,
  VisualEffect,
  WaveDefinition,
} from './model';

interface PendingSpawn {
  time: number;
  enemyId: string;
}

interface PendingProjectile {
  remaining: number;
  projectile: Projectile;
}

interface PathSegment {
  start: Point;
  end: Point;
  length: number;
  startDistance: number;
  teleport: boolean;
}

interface PathRoute {
  segments: PathSegment[];
  length: number;
  start: Point;
}

// Original viewport-exit markers project beyond 1000 units; normal recovered segments stay below 250.
const TELEPORT_SEGMENT_LENGTH = 1000;
/** 进场后的备战时间（秒）：原版没有「开始战斗」按钮，到点自动开波。 */
const PREPARATION_SECONDS = 3;
/** 浮动层时长（秒），对齐原版 combat.prefab 的 Dmg / Crt / star_up 动画。 */
const DAMAGE_EFFECT_SECONDS = 0.75;
const CRITICAL_EFFECT_SECONDS = 0.45;
const STAR_EFFECT_SECONDS = 0.7;
/** 血条缺省高度：原版未见 HPHeight 字段时按模型 scale 推算。 */
const DEFAULT_HP_HEIGHT = 33;
/** 伤害数字比血条再高一点，避免互相遮挡。 */
const DAMAGE_OFFSET_Y = 14;

/**
 * 炮塔槽栏容量（5 列 × 3 行），与 `ui/trayLayout.ts` 的 `TRAY_CAPACITY` 必须一致。
 * 引擎不 import UI 模块避免依赖倒挂，两处一致性由 `test/tower-cards.test.ts` 守护。
 */
export const ENGINE_TRAY_CAPACITY = 15;

/** 槽栏里的一张炮塔卡：建塔按钮生成，拖到地图底座上才变成真正的炮塔。 */
export interface TowerCard {
  id: string;
  definitionId: string;
  level: number;
}

/** 正在被拖动的卡与指针位置（关卡坐标），供渲染层画跟随手指的幽灵塔。 */
export interface CardDragState {
  cardId: string;
  x: number;
  y: number;
}

export interface AttackDamage {
  amount: number;
  critical: boolean;
}

export function rollAttackDamage(
  baseDamage: number,
  critChance: number,
  critBonus: number,
  randomSource: () => number = Math.random,
): AttackDamage {
  const critical = Math.floor(randomSource() * 10000) + 1 <= critChance;
  return {
    amount: critical
      ? Math.floor((1 + critBonus * 0.0001) * baseDamage)
      : baseDamage,
    critical,
  };
}

export function isTeleportSegment(start: Point, end: Point): boolean {
  return Math.hypot(end.x - start.x, end.y - start.y) > TELEPORT_SEGMENT_LENGTH;
}

export class GameEngine {
  readonly level: LevelDefinition;
  readonly towerDefinitions: TowerDefinition[];
  readonly enemyDefinitions: EnemyDefinition[];
  readonly skills: SkillDefinition[];
  readonly pathLength: number;

  phase: BattlePhase = 'preparation';
  gold: number;
  lives: number;
  waveIndex: number = -1;
  elapsed: number = 0;
  preparationElapsed: number = 0;
  speed: number = 1;
  selectedSlotId: string = '';
  selectedBuildId: string = '';
  /** 槽栏里的炮塔卡（按创建顺序）。 */
  readonly cards: TowerCard[] = [];
  /** 正在拖动的卡；undefined 表示没有拖拽。 */
  cardDrag: CardDragState | undefined = undefined;
  /** 系列 → 已锁定的塔种（原版每个系列同一时间只出一种塔）。 */
  private seriesLocks: Map<string, string> = new Map();
  /** 建塔按钮按系列轮换（机枪 → 喷射 → 剧毒 → 冰冻）。 */
  private seriesCursor: number = 0;
  private cardSequence: number = 0;
  enemies: Enemy[] = [];
  towers: Tower[] = [];
  projectiles: Projectile[] = [];
  effects: VisualEffect[] = [];
  skillStates: SkillState[] = [];
  skillEnergy: number = 0;
  hero: Hero = new Hero();
  draggingSlotId: string = '';
  dragX: number = 0;
  dragY: number = 0;

  private readonly routes: PathRoute[] = [];
  private readonly towerMap: Map<string, TowerDefinition> = new Map();
  private readonly enemyMap: Map<string, EnemyDefinition> = new Map();
  heroDefinition: HeroDefinition | undefined;
  private pendingSpawns: PendingSpawn[] = [];
  private pendingProjectiles: PendingProjectile[] = [];
  private spawnIndex: number = 0;
  private nextEnemyId: number = 1;
  private nextProjectileId: number = 1;
  private nextEffectId: number = 1;
  private hasteRemaining: number = 0;
  private readonly onEvent?: (event: BattleEvent) => void;
  private readonly randomSource: () => number;

  constructor(
    level: LevelDefinition,
    towerDefinitions: TowerDefinition[],
    enemyDefinitions: EnemyDefinition[],
    skills: SkillDefinition[],
    onEvent?: (event: BattleEvent) => void,
    heroDefinition?: HeroDefinition,
    startingCoins?: number,
    randomSource: () => number = Math.random,
  ) {
    this.level = level;
    this.towerDefinitions = towerDefinitions;
    this.enemyDefinitions = enemyDefinitions;
    this.skills = skills;
    this.gold = startingCoins ?? level.startingCoins;
    this.lives = level.startLives;
    this.onEvent = onEvent;
    this.randomSource = randomSource;
    if (heroDefinition) {
      this.heroDefinition = heroDefinition;
      this.hero.definitionId = heroDefinition.id;
    }
    this.skillStates = skills.map((skill) => ({
      definitionId: skill.id,
      cooldownRemaining: 0,
    }));

    for (const definition of towerDefinitions) {
      this.towerMap.set(definition.id, definition);
    }
    for (const definition of enemyDefinitions) {
      this.enemyMap.set(definition.id, definition);
    }

    const paths: Point[][] = [level.path, level.airPath ?? [], level.branchPath ?? []];
    for (const path of paths) {
      const segments: PathSegment[] = [];
      let total = 0;
      for (let index = 0; index < path.length - 1; index++) {
        const start = path[index];
        const end = path[index + 1];
        const length = Math.hypot(end.x - start.x, end.y - start.y);
        segments.push({ start, end, length, startDistance: total, teleport: isTeleportSegment(start, end) });
        total += length;
      }
      this.routes.push({
        segments,
        length: total,
        start: path[0] ?? { x: 0, y: 0 },
      });
    }
    this.pathLength = this.routes[0].length;
  }

  get currentWaveNumber(): number {
    if (this.phase === 'preparation') {
      return Math.min(this.waveIndex + 2, this.level.waves.length);
    }
    return this.waveIndex + 1;
  }

  get waveInProgress(): boolean {
    return this.phase === 'running' || this.phase === 'paused';
  }

  get selectedTower(): Tower | undefined {
    return this.towers.find((tower) => tower.slotId === this.selectedSlotId);
  }

  get selectedBuild(): TowerDefinition | undefined {
    return this.towerMap.get(this.selectedBuildId);
  }

  getSnapshot(): BattleSnapshot {
    return {
      phase: this.phase,
      gold: this.gold,
      lives: this.lives,
      waveIndex: this.waveIndex,
      totalWaves: this.level.waves.length,
      enemiesRemaining: this.enemies.length + (this.pendingSpawns.length - this.spawnIndex),
      selectedSlotId: this.selectedSlotId,
      selectedBuildId: this.selectedBuildId,
      speed: this.speed,
      elapsed: this.elapsed,
      skillEnergy: this.skillEnergy,
    };
  }

  getSlot(slotId: string): SlotDefinition | undefined {
    return this.level.slots.find((slot) => slot.id === slotId);
  }

  getTowerAt(slotId: string): Tower | undefined {
    return this.towers.find((tower) => tower.slotId === slotId);
  }

  selectBuild(definitionId: string): void {
    const definition = this.towerMap.get(definitionId);
    if (!definition) {
      return;
    }
    this.selectedBuildId = this.selectedBuildId === definitionId ? '' : definitionId;
    this.selectedSlotId = '';
  }

  clearSelection(): void {
    this.selectedBuildId = '';
    this.selectedSlotId = '';
    this.cancelDrag();
  }

  tapSlot(slotId: string): boolean {
    const slot = this.getSlot(slotId);
    if (!slot || this.phase === 'victory' || this.phase === 'defeat') {
      return false;
    }

    const existing = this.getTowerAt(slotId);
    if (existing) {
      if (this.selectedSlotId.length > 0 && this.selectedSlotId !== slotId && this.selectedTower) {
        const moved = this.moveOrMerge(this.selectedSlotId, slotId);
        this.selectedSlotId = moved ? slotId : this.selectedSlotId;
        return moved;
      }
      this.selectedSlotId = slotId;
      this.selectedBuildId = '';
      return true;
    }

    const definition = this.selectedBuild;
    if (!definition) {
      this.selectedSlotId = '';
      return false;
    }

    const tower = new Tower();
    tower.slotId = slotId;
    tower.definitionId = definition.id;
    this.towers.push(tower);
    this.selectedSlotId = '';
    this.addEffect('build', slot.x, slot.y, 46, 0.35);
    this.emit('build', slot.x, slot.y, 0, definition.name);
    return true;
  }

  canMerge(sourceSlotId: string, targetSlotId: string): boolean {
    const source = this.getTowerAt(sourceSlotId);
    const target = this.getTowerAt(targetSlotId);
    if (!source || !target || source === target || source.definitionId !== target.definitionId) {
      return false;
    }
    const definition = this.towerMap.get(source.definitionId);
    return !!definition && source.level === target.level && source.level < definition.maxLevel;
  }

  findMergeTarget(slotId: string): Tower | undefined {
    return this.towers.find((tower) => this.canMerge(slotId, tower.slotId));
  }

  moveOrMerge(sourceSlotId: string, targetSlotId: string): boolean {
    if (sourceSlotId === targetSlotId || this.phase === 'victory' || this.phase === 'defeat') {
      return false;
    }
    const source = this.getTowerAt(sourceSlotId);
    const target = this.getTowerAt(targetSlotId);
    const targetSlot = this.getSlot(targetSlotId);
    if (!source || !targetSlot) {
      return false;
    }
    if (!target) {
      source.slotId = targetSlotId;
      this.selectedSlotId = targetSlotId;
      return true;
    }
    if (this.canMerge(sourceSlotId, targetSlotId)) {
      target.level++;
      target.cooldown = Math.min(target.cooldown, source.cooldown);
      this.towers = this.towers.filter((item) => item.slotId !== sourceSlotId);
      this.selectedSlotId = targetSlotId;
      this.addEffect('merge', targetSlot.x, targetSlot.y, 58, 0.45);
      this.addEffect('star', targetSlot.x, targetSlot.y, 46, STAR_EFFECT_SECONDS, `${target.level}`);
      this.emit('merge', targetSlot.x, targetSlot.y, target.level, target.definitionId);
      return true;
    }
    source.slotId = target.slotId;
    target.slotId = sourceSlotId;
    this.selectedSlotId = sourceSlotId;
    return true;
  }

  beginDrag(slotId: string, x: number, y: number): boolean {
    const tower = this.getTowerAt(slotId);
    if (!tower || this.phase === 'victory' || this.phase === 'defeat') {
      return false;
    }
    this.draggingSlotId = slotId;
    this.dragX = x;
    this.dragY = y;
    this.selectedSlotId = slotId;
    this.selectedBuildId = '';
    return true;
  }

  updateDrag(x: number, y: number): void {
    if (this.draggingSlotId.length > 0) {
      this.dragX = x;
      this.dragY = y;
    }
  }

  endDrag(targetSlotId: string): boolean {
    const sourceSlotId = this.draggingSlotId;
    this.draggingSlotId = '';
    if (sourceSlotId.length === 0) {
      return false;
    }
    return this.moveOrMerge(sourceSlotId, targetSlotId);
  }

  cancelDrag(): void {
    this.draggingSlotId = '';
  }

  startWave(): boolean {
    if (this.phase !== 'preparation' || this.waveIndex >= this.level.waves.length - 1) {
      return false;
    }
    this.waveIndex++;
    const wave = this.level.waves[this.waveIndex];
    this.pendingSpawns = this.createSpawnQueue(wave);
    this.spawnIndex = 0;
    this.elapsed = 0;
    this.phase = 'running';
    this.clearSelection();
    this.emit('wave', 0, 0, this.waveIndex + 1, wave.name);
    return true;
  }

  /**
   * 准备阶段的倒计时（秒）。
   *
   * 原版没有「开始战斗」按钮 —— 敌人按 `prop_level.Enemys` 的批次自动涌来，
   * 玩家是在战斗过程中边打边造塔。所以进关后先给一小段备战时间再自动开波。
   */
  get preparationCountdown(): number {
    return Math.max(0, PREPARATION_SECONDS - this.preparationElapsed);
  }

  /** 推进准备阶段倒计时；归零后自动开波。 */
  private updatePreparation(deltaSeconds: number): void {
    if (this.phase !== 'preparation') {
      return;
    }
    this.preparationElapsed += deltaSeconds;
    if (this.preparationElapsed >= PREPARATION_SECONDS) {
      this.startWave();
    }
  }

  togglePause(): void {
    if (this.phase === 'running') {
      this.phase = 'paused';
    } else if (this.phase === 'paused') {
      this.phase = 'running';
    }
  }

  setSpeed(speed: number): void {
    if (speed === 1 || speed === 2) {
      this.speed = speed;
    }
  }

  /** 建一张卡需要的金币（原版建塔价 = 关卡基础金币）。 */
  get buildCost(): number {
    return this.level.coinCost;
  }

  /** 炮塔的系列键（原版 `card.type`，缺省当作同一个系列）。 */
  private seriesKeyOf(definition: TowerDefinition): string {
    return definition.series === undefined ? '' : `${definition.series}`;
  }

  /** 系列轮换顺序：按炮塔定义里首次出现的顺序取去重后的系列键。 */
  private seriesOrder(): string[] {
    const order: string[] = [];
    for (const definition of this.towerDefinitions) {
      const key = this.seriesKeyOf(definition);
      if (order.indexOf(key) < 0) {
        order.push(key);
      }
    }
    return order;
  }

  /** 某系列该造的塔种：已锁定就用锁定的，否则取该系列第一张。 */
  private definitionForSeries(series: string): TowerDefinition | undefined {
    const locked = this.seriesLocks.get(series);
    if (locked !== undefined) {
      return this.towerMap.get(locked);
    }
    for (const definition of this.towerDefinitions) {
      if (this.seriesKeyOf(definition) === series) {
        return definition;
      }
    }
    return undefined;
  }

  /** 当前轮到的系列。 */
  private currentSeries(): string {
    const order = this.seriesOrder();
    if (order.length === 0) {
      return '';
    }
    return order[this.seriesCursor % order.length];
  }

  /**
   * 建塔按钮：按当前系列生成一张 Lv.1 卡放进槽栏。
   *
   * 规则见 `openspec/changes/2026-11-29-tower-build-drag-merge`：
   * - 每个系列同一时间只出一种塔种，首次建该系列时锁定；
   * - 金币不足或槽栏已满都不生成、也不扣钱；
   * - 生成的仍是卡，拖到地图底座上才变成炮塔。
   */
  createTowerCard(): boolean {
    if (this.phase === 'victory' || this.phase === 'defeat') {
      return false;
    }
    if (this.cards.length >= ENGINE_TRAY_CAPACITY) {
      return false;
    }
    const series = this.currentSeries();
    const definition = series.length > 0 ? this.definitionForSeries(series) : undefined;
    if (!definition) {
      return false;
    }
    if (this.gold < this.buildCost) {
      return false;
    }
    this.gold -= this.buildCost;
    if (!this.seriesLocks.has(series)) {
      this.seriesLocks.set(series, definition.id);
    }
    this.cardSequence++;
    this.cards.push({ id: `card_${this.cardSequence}`, definitionId: definition.id, level: 1 });
    const order = this.seriesOrder();
    if (order.length > 0) {
      this.seriesCursor = (this.seriesCursor + 1) % order.length;
    }
    this.emit('card', 0, 0, 1, definition.name);
    return true;
  }

  /** 槽栏里某张卡；不存在返回 undefined。 */
  getCard(cardId: string): TowerCard | undefined {
    return this.cards.find((card) => card.id === cardId);
  }

  /** 开始拖动槽栏里的卡。 */
  beginCardDrag(cardId: string, x: number, y: number): boolean {
    if (this.phase === 'victory' || this.phase === 'defeat') {
      return false;
    }
    if (!this.getCard(cardId)) {
      return false;
    }
    this.cardDrag = { cardId: cardId, x: x, y: y };
    this.selectedSlotId = '';
    this.selectedBuildId = '';
    return true;
  }

  updateCardDrag(x: number, y: number): void {
    if (this.cardDrag) {
      this.cardDrag = { cardId: this.cardDrag.cardId, x: x, y: y };
    }
  }

  cancelCardDrag(): void {
    this.cardDrag = undefined;
  }

  /**
   * 松开拖动的卡，落在 `slotId` 上：
   * - 空底座 → 直接建塔（卡消失，塔等级 = 卡等级）；
   * - 同类型同等级且未满级 → 合并，目标等级 +1、卡消失；
   * - 其它情况 → 不处理，卡回到槽栏。
   */
  dropCardAt(slotId: string): boolean {
    const drag = this.cardDrag;
    if (!drag) {
      return false;
    }
    this.cardDrag = undefined;
    const card = this.getCard(drag.cardId);
    const slot = this.getSlot(slotId);
    if (!card || !slot) {
      return false;
    }
    const definition = this.towerMap.get(card.definitionId);
    if (!definition) {
      return false;
    }
    const existing = this.getTowerAt(slotId);
    if (existing) {
      const canMerge = existing.definitionId === card.definitionId
        && existing.level === card.level
        && existing.level < definition.maxLevel;
      if (!canMerge) {
        return false;
      }
      existing.level++;
      this.removeCard(card.id);
      this.selectedSlotId = slotId;
      this.addEffect('merge', slot.x, slot.y, 58, 0.45);
      this.addEffect('star', slot.x, slot.y, 46, STAR_EFFECT_SECONDS, `${existing.level}`);
      this.emit('merge', slot.x, slot.y, existing.level, existing.definitionId);
      return true;
    }
    const tower = new Tower();
    tower.slotId = slotId;
    tower.definitionId = card.definitionId;
    tower.level = card.level;
    this.towers.push(tower);
    this.removeCard(card.id);
    this.selectedSlotId = slotId;
    this.addEffect('build', slot.x, slot.y, 46, 0.35);
    this.emit('build', slot.x, slot.y, card.level, definition.name);
    return true;
  }

  private removeCard(cardId: string): void {
    const index = this.cards.findIndex((card) => card.id === cardId);
    if (index >= 0) {
      this.cards.splice(index, 1);
    }
  }

  getSellValue(): number {
    return Math.ceil(this.level.coinCost / 2);
  }

  sellSelected(): boolean {
    const tower = this.selectedTower;
    if (!tower) {
      return false;
    }
    const slot = this.getSlot(tower.slotId);
    const value = this.getSellValue();
    this.gold += value;
    this.towers = this.towers.filter((item) => item.slotId !== tower.slotId);
    this.selectedSlotId = '';
    if (slot) {
      this.addEffect('gold', slot.x, slot.y, 34, 0.55, `+${value}`);
      this.emit('sell', slot.x, slot.y, value, `+${value}`);
    }
    return true;
  }

  castSkill(skillId: string, x?: number, y?: number): boolean {
    if (this.phase !== 'running') {
      return false;
    }
    const definition = this.skills.find((skill) => skill.id === skillId);
    const state = this.skillStates.find((skill) => skill.definitionId === skillId);
    const levelNumber = this.level.originalLevelId ?? 0;
    if (!definition || !state || state.cooldownRemaining > 0 ||
      (definition.unlockLevel !== undefined && levelNumber < definition.unlockLevel) ||
      this.skillEnergy < definition.energyCost) {
      return false;
    }

    let targetX = x;
    let targetY = y;
    if (definition.radius > 0 && (targetX === undefined || targetY === undefined)) {
      let firstEnemy: Enemy | undefined;
      for (const enemy of this.enemies) {
        if (enemy.alive && (!firstEnemy || enemy.progress > firstEnemy.progress)) {
          firstEnemy = enemy;
        }
      }
      targetX = firstEnemy?.x ?? this.level.width / 2;
      targetY = firstEnemy?.y ?? this.level.height / 2;
    }
    const centerX = targetX ?? this.level.width / 2;
    const centerY = targetY ?? this.level.height / 2;
    const affected = this.enemies.filter((enemy) => {
      if (definition.radius <= 0) {
        return true;
      }
      return Math.hypot(enemy.x - centerX, enemy.y - centerY) <= definition.radius;
    });

    for (const enemy of affected) {
      const enemyDefinition = this.enemyMap.get(enemy.definitionId);
      const isBoss = enemyDefinition?.boss ?? false;
      let amount = definition.value;
      if ((definition.damageRate ?? 0) > 0) {
        const rate = isBoss ? definition.bossDamageRate ?? 1 : definition.damageRate ?? 1;
        amount = Math.floor(enemy.maxHp * rate);
      }
      if (amount > 0) {
        const applied = this.damageEnemy(enemy, amount);
        this.addDamageNumber(enemy, applied, false);
      }
      if (enemy.alive && definition.kind === 'stun') {
        enemy.stunRemaining = Math.max(enemy.stunRemaining, definition.duration);
      }
    }
    if (definition.kind === 'haste') {
      this.hasteRemaining = Math.max(this.hasteRemaining, definition.duration);
    }

    state.cooldownRemaining = definition.cooldown;
    this.skillEnergy = Math.max(0, this.skillEnergy - definition.energyCost);
    this.addEffect(
      'skill',
      definition.radius > 0 ? centerX : this.level.width / 2,
      definition.radius > 0 ? centerY : this.level.height / 2,
      definition.radius > 0 ? definition.radius : Math.max(this.level.width, this.level.height),
      Math.max(0.35, definition.duration),
    );
    this.emit('skill', centerX, centerY, affected.length, definition.name);
    this.removeDeadEnemies();
    this.checkWaveComplete();
    return true;
  }

  update(deltaSeconds: number): void {
    if (this.phase === 'preparation') {
      this.updatePreparation(deltaSeconds);
      return;
    }
    if (this.phase !== 'running') {
      return;
    }
    const dt = Math.min(Math.max(deltaSeconds, 0), 0.1) * this.speed;
    if (dt <= 0) {
      return;
    }

    this.elapsed += dt;
    this.hasteRemaining = Math.max(0, this.hasteRemaining - dt);
    for (const state of this.skillStates) {
      state.cooldownRemaining = Math.max(0, state.cooldownRemaining - dt);
    }

    this.spawnDueEnemies();
    this.updateEnemies(dt);
    this.updatePendingProjectiles(dt);
    this.updateTowers(dt);
    this.updateHero(dt);
    this.updateProjectiles(dt);
    this.updateEffects(dt);
    this.removeDeadEnemies();
    this.checkWaveComplete();
  }

  private createSpawnQueue(wave: WaveDefinition): PendingSpawn[] {
    const queue: PendingSpawn[] = [];
    for (const group of wave.groups) {
      this.appendGroup(queue, group);
    }
    queue.sort((left, right) => left.time - right.time);
    return queue;
  }

  private appendGroup(queue: PendingSpawn[], group: SpawnGroup): void {
    for (let index = 0; index < group.count; index++) {
      queue.push({
        enemyId: group.enemyId,
        time: group.startTime + group.interval * index,
      });
    }
  }

  private spawnDueEnemies(): void {
    while (
      this.spawnIndex < this.pendingSpawns.length &&
      this.pendingSpawns[this.spawnIndex].time <= this.elapsed
    ) {
      const pending = this.pendingSpawns[this.spawnIndex];
      const definition = this.enemyMap.get(pending.enemyId);
      if (definition && this.level.path.length > 0) {
        let routeIndex = definition.lineType === 1 ? 1 : definition.lineType === 2 ? 2 : 0;
        if (this.routes[routeIndex].length <= 0) {
          routeIndex = 0;
        }
        const route = this.routes[routeIndex];
        const enemy = new Enemy(this.nextEnemyId++, definition, route.start);
        enemy.hp = this.level.enemyHp?.[definition.id] ?? definition.hp;
        enemy.maxHp = enemy.hp;
        enemy.routeIndex = routeIndex;
        enemy.pathLength = route.length;
        enemy.angle = route.segments.length > 0
          ? Math.atan2(
            route.segments[0].end.y - route.segments[0].start.y,
            route.segments[0].end.x - route.segments[0].start.x,
          )
          : 0;
        this.enemies.push(enemy);
      }
      this.spawnIndex++;
    }
  }

  private updateEnemies(dt: number): void {
    for (const enemy of this.enemies) {
      if (!enemy.alive) {
        continue;
      }
      enemy.hitFlash = Math.max(0, enemy.hitFlash - dt);
      enemy.stunRemaining = Math.max(0, enemy.stunRemaining - dt);
      if (enemy.poisonTriggered) {
        enemy.poisonTriggered = false;
        const poisonDamage = rollAttackDamage(
          enemy.poisonDamage,
          enemy.poisonCritChance,
          enemy.poisonCritBonus,
          this.randomSource,
        );
        this.damageEnemy(enemy, poisonDamage.amount);
      }
      if (!enemy.alive) {
        continue;
      }
      if (!enemy.poisonActive) {
        enemy.poisonDamage = 0;
        enemy.poisonLastTriggerRemaining = 0;
      } else if (enemy.poisonRemaining <= 0) {
        enemy.poisonActive = false;
        enemy.poisonDamage = 0;
        enemy.poisonLastTriggerRemaining = 0;
      } else {
        enemy.poisonRemaining -= dt;
        if (
          BUFF_TRIGGER_INTERVAL <=
          enemy.poisonLastTriggerRemaining - enemy.poisonRemaining
        ) {
          enemy.poisonTriggered = true;
          enemy.poisonLastTriggerRemaining = enemy.poisonRemaining;
        }
      }
      if (enemy.slowRemaining > 0) {
        enemy.slowRemaining = Math.max(0, enemy.slowRemaining - dt);
        if (enemy.slowRemaining === 0) {
          enemy.slowRatio = 1;
        }
      }
      if (enemy.stunRemaining > 0) {
        continue;
      }

      const definition = this.enemyMap.get(enemy.definitionId);
      const route = this.routes[enemy.routeIndex];
      if (!definition || !route) {
        continue;
      }
      let remainingDistance = definition.speed * enemy.slowRatio * dt;
      while (remainingDistance > 0 && enemy.progress < enemy.pathLength) {
        const segment = route.segments.find((item) => enemy.progress < item.startDistance + item.length);
        if (!segment) {
          enemy.progress = enemy.pathLength;
          break;
        }
        const segmentEnd = segment.startDistance + segment.length;
        if (segment.teleport) {
          enemy.progress = segmentEnd;
          enemy.x = segment.end.x;
          enemy.y = segment.end.y;
          continue;
        }
        const available = segmentEnd - enemy.progress;
        const travel = Math.min(available, remainingDistance);
        enemy.progress += travel;
        remainingDistance -= travel;
        const ratio = segment.length > 0 ? (enemy.progress - segment.startDistance) / segment.length : 1;
        enemy.x = segment.start.x + (segment.end.x - segment.start.x) * ratio;
        enemy.y = segment.start.y + (segment.end.y - segment.start.y) * ratio;
        enemy.angle = Math.atan2(segment.end.y - segment.start.y, segment.end.x - segment.start.x);
      }

      if (enemy.progress >= enemy.pathLength) {
        enemy.alive = false;
        this.lives = Math.max(0, this.lives - definition.leakDamage);
        this.addEffect('leak', enemy.x, enemy.y, 38, 0.55, `-${definition.leakDamage}`);
        this.emit('leak', enemy.x, enemy.y, definition.leakDamage, '');
        if (this.lives <= 0) {
          this.phase = 'defeat';
          this.effects = [];
          this.emit('defeat', enemy.x, enemy.y, this.waveIndex + 1, '');
          break;
        }
      }
    }
  }

  private updateTowers(dt: number): void {
    const hasteMultiplier = this.hasteRemaining > 0 ? 1.5 : 1;
    for (const tower of this.towers) {
      const definition = this.towerMap.get(tower.definitionId);
      const slot = this.getSlot(tower.slotId);
      if (!definition || !slot) {
        continue;
      }
      tower.cooldown = Math.max(0, tower.cooldown - dt * hasteMultiplier);
      tower.attackFlash = Math.max(0, tower.attackFlash - dt);
      const target = this.findTarget(tower, definition, slot);
      if (!target) {
        tower.targetId = -1;
        continue;
      }
      tower.targetId = target.id;
      tower.angle = Math.atan2(target.y - slot.y, target.x - slot.x);
      if (tower.cooldown > 0) {
        continue;
      }

      const projectile = new Projectile();
      projectile.id = this.nextProjectileId++;
      projectile.towerSlotId = tower.slotId;
      projectile.targetId = target.id;
      projectile.x = slot.x;
      projectile.y = slot.y;
      projectile.previousX = slot.x;
      projectile.previousY = slot.y;
      projectile.speed = definition.projectileSpeed;
      projectile.damage = this.getTowerDamage(definition, tower.level);
      projectile.damageType = definition.damageType;
      projectile.splashRadius = definition.splashRadius;
      projectile.critChance = definition.critChance;
      projectile.critBonus = definition.critBonus;
      projectile.effectDamage = definition.attackEffectsByLevel[tower.level - 1]?.find(
        (effect) => effect.buffId === BUFF_POISON,
      )?.value ?? 0;
      projectile.attackEffects = definition.attackEffectsByLevel[tower.level - 1] ?? [];
      const attackDelay = Math.floor((definition.attackDelay ?? 0) * 1000) / 1000;
      if (attackDelay > 0) {
        this.pendingProjectiles.push({ remaining: attackDelay, projectile });
      } else {
        this.projectiles.push(projectile);
      }
      tower.cooldown = definition.attackInterval;
      tower.attackFlash = 0.12;
      this.emit('shoot', slot.x, slot.y, tower.level, definition.id);
    }
  }

  private updateHero(dt: number): void {
    const definition = this.heroDefinition;
    if (!definition || this.level.path.length === 0) {
      return;
    }
    this.hero.cooldown = Math.max(0, this.hero.cooldown - dt);
    this.hero.attackFlash = Math.max(0, this.hero.attackFlash - dt);
    const origin = this.level.path[0];
    let target: Enemy | undefined;
    for (const enemy of this.enemies) {
      if (!enemy.alive || Math.hypot(enemy.x - origin.x, enemy.y - origin.y) > definition.range) {
        continue;
      }
      if (!target || enemy.progress > target.progress) {
        target = enemy;
      }
    }
    if (!target) {
      return;
    }
    this.hero.angle = Math.atan2(target.y - origin.y, target.x - origin.x);
    if (this.hero.cooldown > 0) {
      return;
    }
    const projectile = new Projectile();
    projectile.id = this.nextProjectileId++;
    projectile.towerSlotId = 'hero';
    projectile.targetId = target.id;
    projectile.x = origin.x;
    projectile.y = origin.y;
    projectile.previousX = origin.x;
    projectile.previousY = origin.y;
    projectile.speed = definition.projectileSpeed;
    projectile.damage = definition.damage;
    projectile.damageType = definition.damageType;
    projectile.splashRadius = definition.splashRadius;
    projectile.critChance = definition.critChance;
    projectile.critBonus = definition.critBonus;
    projectile.effectDamage = definition.effectDamage;
    projectile.attackEffects = definition.attackEffects;
    this.projectiles.push(projectile);
    this.hero.cooldown = definition.attackInterval;
    this.hero.attackFlash = 0.12;
    this.emit('shoot', origin.x, origin.y, 1, definition.id);
  }

  private findTarget(tower: Tower, definition: TowerDefinition, slot: SlotDefinition): Enemy | undefined {
    const range = this.getTowerRange(definition, tower.level);
    let best: Enemy | undefined;
    let bestScore = Number.NEGATIVE_INFINITY;
    for (const enemy of this.enemies) {
      if (!enemy.alive) {
        continue;
      }
      const enemyDefinition = this.enemyMap.get(enemy.definitionId);
      if (!enemyDefinition || (enemyDefinition.flying && !definition.targetsFlying)) {
        continue;
      }
      const distance = Math.hypot(enemy.x - slot.x, enemy.y - slot.y);
      if (distance > range) {
        continue;
      }
      let score = enemy.progress;
      if (definition.targetMode === 'strong') {
        score = enemy.hp;
      } else if (definition.targetMode === 'near') {
        score = -distance;
      }
      if (score > bestScore) {
        best = enemy;
        bestScore = score;
      }
    }
    return best;
  }

  private getTowerDamage(definition: TowerDefinition, level: number): number {
    let damage = definition.damage;
    for (let index = 0; index < level - 1; index++) {
      damage += definition.damageGrowth[index] ?? 0;
    }
    return damage;
  }

  private getTowerRange(definition: TowerDefinition, level: number): number {
    let range = definition.range;
    for (let index = 0; index < level - 1; index++) {
      range += definition.rangeGrowth[index] ?? 0;
    }
    return range;
  }

  private updatePendingProjectiles(dt: number): void {
    const stillPending: PendingProjectile[] = [];
    for (const pending of this.pendingProjectiles) {
      pending.remaining = Math.max(0, pending.remaining - dt);
      if (pending.remaining > 1e-9) {
        stillPending.push(pending);
      } else {
        this.projectiles.push(pending.projectile);
      }
    }
    this.pendingProjectiles = stillPending;
  }

  private updateProjectiles(dt: number): void {
    for (const projectile of this.projectiles) {
      if (!projectile.alive) {
        continue;
      }
      projectile.previousX = projectile.x;
      projectile.previousY = projectile.y;
      let target = this.enemies.find((enemy) => enemy.id === projectile.targetId && enemy.alive);
      if (!target) {
        const nearest = this.findNearestEnemy(projectile.previousX, projectile.previousY);
        if (!nearest) {
          projectile.alive = false;
          continue;
        }
        target = nearest;
        projectile.targetId = target.id;
      }

      const dx = target.x - projectile.x;
      const dy = target.y - projectile.y;
      const distance = Math.hypot(dx, dy);
      const travel = projectile.speed * dt;
      if (distance <= travel || distance <= 1) {
        projectile.x = target.x;
        projectile.y = target.y;
        projectile.alive = false;
        this.impactProjectile(projectile, target);
      } else {
        projectile.x += (dx / distance) * travel;
        projectile.y += (dy / distance) * travel;
      }
    }
    this.projectiles = this.projectiles.filter((projectile) => projectile.alive);
  }

  private findNearestEnemy(x: number, y: number): Enemy | undefined {
    let nearest: Enemy | undefined;
    let nearestDistance = Number.POSITIVE_INFINITY;
    for (const enemy of this.enemies) {
      if (!enemy.alive) {
        continue;
      }
      const distance = Math.hypot(enemy.x - x, enemy.y - y);
      if (distance < nearestDistance) {
        nearest = enemy;
        nearestDistance = distance;
      }
    }
    return nearest;
  }

  private impactProjectile(projectile: Projectile, target: Enemy): void {
    const victims = projectile.splashRadius > 0
      ? this.enemies.filter(
        (enemy) => enemy.alive && Math.hypot(enemy.x - target.x, enemy.y - target.y) <= projectile.splashRadius,
      )
      : [target];
    let totalDamage = 0;
    for (const enemy of victims) {
      const attack = rollAttackDamage(
        projectile.damage,
        projectile.critChance,
        projectile.critBonus,
        this.randomSource,
      );
      const applied = this.damageEnemy(enemy, attack.amount);
      totalDamage += applied;
      this.addDamageNumber(enemy, applied, attack.critical);
      if (enemy.alive) {
        this.applyAttackEffects(
          enemy,
          projectile.attackEffects,
          projectile.effectDamage,
          projectile.critChance,
          projectile.critBonus,
        );
      }
    }
    this.addEffect(
      projectile.splashRadius > 0 ? 'explosion' : 'hit',
      target.x,
      target.y,
      projectile.splashRadius > 0 ? projectile.splashRadius : 18,
      projectile.splashRadius > 0 ? 0.35 : 0.16,
    );
    this.emit('hit', target.x, target.y, totalDamage, '');
  }

  private applyAttackEffects(
    enemy: Enemy,
    effects: AttackEffect[],
    defaultDamage: number,
    critChance: number,
    critBonus: number,
  ): void {
    if (!enemy.alive) {
      return;
    }
    const definition = this.enemyMap.get(enemy.definitionId);
    for (const effect of effects) {
      const value = effect.value ?? defaultDamage;
      let duration = effect.duration;
      if (effect.buffId === BUFF_FROZEN && definition?.frozenTime !== undefined) {
        duration = 0.2;
      }
      if (effect.buffId === BUFF_INC_DMG) {
        enemy.incDamageRate = value;
      }
      if (effect.buffId === BUFF_POISON) {
        if (!enemy.poisonActive) {
          enemy.poisonCritChance = critChance;
          enemy.poisonCritBonus = critBonus;
          enemy.poisonLastTriggerRemaining = duration;
          enemy.poisonTriggered = false;
        } else {
          const elapsed = enemy.poisonLastTriggerRemaining - enemy.poisonRemaining;
          enemy.poisonLastTriggerRemaining = elapsed + duration;
        }
        enemy.poisonActive = true;
        enemy.poisonDamage = value;
        enemy.poisonRemaining = duration;
      } else if (effect.buffId === BUFF_SLOW) {
        enemy.slowRatio = 1 - value * 0.01;
        enemy.slowRemaining = duration;
      } else if (effect.buffId === BUFF_FROZEN) {
        enemy.stunRemaining = duration;
      }
    }
  }

  private damageEnemy(enemy: Enemy, amount: number): number {
    if (!enemy.alive) {
      return 0;
    }
    const damage = Math.floor(amount);
    if (damage <= 0) {
      return 0;
    }
    const definition = this.enemyMap.get(enemy.definitionId);
    const appliedDamage = definition?.boss
      ? damage + (enemy.incDamageRate >= 0 ? Math.ceil(enemy.incDamageRate * damage) : 0)
      : enemy.hp;
    enemy.hp -= appliedDamage;
    enemy.hitFlash = 0.1;
    if (enemy.hp <= 0) {
      enemy.alive = false;
      if (definition) {
        this.gold += this.level.coinGain;
        this.skillEnergy = Math.min(MAX_SKILL_ENERGY, this.skillEnergy + definition.energy);
        this.addEffect('gold', enemy.x, enemy.y, 26, 0.55, `+${this.level.coinGain}`);
        this.emit('kill', enemy.x, enemy.y, this.level.coinGain, definition.id);
      }
    }
    return appliedDamage;
  }

  private removeDeadEnemies(): void {
    this.enemies = this.enemies.filter((enemy) => enemy.alive);
  }

  private updateEffects(dt: number): void {
    for (const effect of this.effects) {
      effect.remaining = Math.max(0, effect.remaining - dt);
    }
    this.effects = this.effects.filter((effect) => effect.remaining > 0);
  }

  private checkWaveComplete(): void {
    if (this.phase !== 'running' || this.spawnIndex < this.pendingSpawns.length || this.enemies.length > 0) {
      return;
    }
    if (this.waveIndex >= this.level.waves.length - 1) {
      this.phase = 'victory';
      // 结算遮罩只有 40% 黑，残留的伤害数字会透出来；原版进结算时浮动层已清空。
      this.effects = [];
      this.emit('victory', this.level.width / 2, this.level.height / 2, this.gold, '');
    } else {
      this.phase = 'preparation';
      // 下一波重新给一段备战时间，让玩家补炮塔。
      this.preparationElapsed = 0;
      this.emit('wave', 0, 0, this.waveIndex + 2, 'ready');
    }
  }

  private addEffect(
    kind: VisualEffect['kind'],
    x: number,
    y: number,
    radius: number,
    duration: number,
    text: string = '',
    critical: boolean = false,
  ): void {
    this.effects.push({
      id: this.nextEffectId++,
      kind,
      x,
      y,
      radius,
      remaining: duration,
      duration,
      text,
      critical,
    });
  }

  /** 原版浮动层锚点：血条按 `prop.HPHeight`，伤害数字再往上抬一点。 */
  private enemyFloatY(enemy: Enemy): number {
    const definition = this.enemyMap.get(enemy.definitionId);
    const height = definition?.hpHeight ?? DEFAULT_HP_HEIGHT * (definition?.scale ?? 1);
    return enemy.y - height - DAMAGE_OFFSET_Y;
  }

  private addDamageNumber(enemy: Enemy, amount: number, critical: boolean): void {
    if (amount <= 0) {
      return;
    }
    const y = this.enemyFloatY(enemy);
    this.addEffect('damage', enemy.x, y, 0, DAMAGE_EFFECT_SECONDS, `${amount}`, critical);
    if (critical) {
      this.addEffect('critical', enemy.x, y + 12, 0, CRITICAL_EFFECT_SECONDS, '', true);
    }
  }

  private emit(kind: BattleEvent['kind'], x: number, y: number, value: number, text: string): void {
    this.onEvent?.({ kind, x, y, value, text });
  }
}
