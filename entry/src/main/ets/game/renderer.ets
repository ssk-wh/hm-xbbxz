import { GameAssets } from './assets';
import { BattleHeroAnimation } from './heroAnimation';
import { BattleTowerAnimation } from './towerAnimation';
import { BattleTowerAnimationClock } from './towerAnimationClock';
import { GameEngine, isTeleportSegment } from './engine';
import { BattlePhase, Enemy, Point, Tower, TowerDefinition, VisualEffect } from './model';
import { UI_ROOT } from '../ui/uiLayout';

const TAU = Math.PI * 2;
const TOWER_GUNSIGHT_TURN_SPEED = 2.5 * Math.PI;
/**
 * 敌人战斗贴图（512×512）不透明内容的位置：上沿约 0.30、脚底约 0.72。
 * 实测 `game_assets/enemies/*_preview.png` 的 alpha 包围盒：top 0.30~0.40，bottom 0.65~0.78。
 * 绘制时把「脚底」对齐到路径点，敌人才能真正站在路面上。
 */
const ENEMY_HEAD_RATIO = 0.30;
const ENEMY_FOOT_RATIO = 0.72;
/**
 * 塔位底座在原版里是运行时生成在 `MapData.slots` 位置的 3D 板，尺寸随战斗镜头缩放。
 * 实拍 1080×2340（4.74 关卡单位/像素）实测底座宽约 117px、高约 74px
 * → 关卡坐标里约 24.7×15.6，这里取 12×7.5 的半宽/半高。
 */
export const PAD_HALF_WIDTH = 12;
export const PAD_HALF_HEIGHT = 7.5;

/**
 * 敌人精灵的基准边长（关卡单位）。
 * 原版 1080 宽实拍同类士兵高约 120–150px，换算到 1260 宽约 140px；
 * 贴图内容只占整张 512 的 0.30–0.72（42%），所以 46 单位时只有约 92px，明显偏小。
 */
export const ENEMY_SPRITE_SIZE = 64;

/** 血条：原版是头顶一条细横条，宽约为精灵身宽的四分之一、厚 5px 上下。 */
export const HP_BAR_WIDTH = 10;
export const HP_BAR_HEIGHT = 1.1;
export const HP_BAR_GAP = 1.4;

interface TowerAnimationRuntime {
  clock: BattleTowerAnimationClock;
  animationReady: boolean;
  attacking: boolean;
  angle: number;
  angleReady: boolean;
}

export class BattleRenderer {
  private readonly context: CanvasRenderingContext2D;
  private readonly assets: GameAssets;
  private readonly heroAnimation: BattleHeroAnimation;
  private readonly towerAnimations: Map<string, BattleTowerAnimation> = new Map();
  private readonly towerAnimationRuntimes: Map<Tower, TowerAnimationRuntime> = new Map();
  private viewportWidth: number = 0;
  private viewportHeight: number = 0;
  private scale: number = 1;
  private offsetX: number = 0;
  private offsetY: number = 0;

  constructor(context: CanvasRenderingContext2D, assets: GameAssets) {
    this.context = context;
    this.assets = assets;
    this.heroAnimation = new BattleHeroAnimation(assets);
  }

  async loadHeroAnimation(heroId: string): Promise<void> {
    await this.heroAnimation.load(heroId);
  }

  updateHeroAnimation(deltaSeconds: number, phase: BattlePhase, speed: number): void {
    const active = phase === 'preparation' || phase === 'running';
    this.heroAnimation.update(deltaSeconds, active, phase === 'running' ? speed : 1);
  }

  playHeroAttack(): void {
    this.heroAnimation.play('attack');
  }

  resetHeroAnimation(): void {
    this.heroAnimation.reset();
  }

  updateTowerAnimations(
    deltaSeconds: number,
    phase: BattlePhase,
    speed: number,
    engine: GameEngine,
  ): void {
    const active = phase === 'preparation' || phase === 'running';
    const scaledDelta = deltaSeconds * (phase === 'running' ? speed : 1);
    for (const tower of engine.towers) {
      const definition = engine.towerDefinitions.find((item) => item.id === tower.definitionId);
      if (!definition) {
        continue;
      }
      const runtime = this.getTowerAnimationRuntime(tower, definition);
      if (!active) {
        continue;
      }
      const hasTarget = tower.targetId >= 0;
      runtime.clock.setWarning(hasTarget && definition.attackWarning === true);
      if (definition.fixedTurret) {
        runtime.clock.resetDirection();
        runtime.angleReady = false;
      } else if (hasTarget) {
        const initialAngle = runtime.clock.initialDirectionAngle;
        if (!runtime.angleReady && initialAngle !== undefined) {
          runtime.angle = initialAngle;
          runtime.angleReady = true;
        }
        if (runtime.angleReady) {
          const difference = Math.atan2(
            Math.sin(tower.angle - runtime.angle),
            Math.cos(tower.angle - runtime.angle),
          );
          const maximumStep = TOWER_GUNSIGHT_TURN_SPEED * scaledDelta;
          runtime.angle += Math.max(-maximumStep, Math.min(maximumStep, difference));
          runtime.clock.setDirection(runtime.angle);
        }
      }
      const attacking = tower.attackFlash > 0;
      if (attacking && !runtime.attacking && definition.playsAttackAnimation !== false) {
        runtime.clock.play('attack');
      }
      runtime.attacking = attacking;
      runtime.clock.update(scaledDelta);
    }
    this.towerAnimationRuntimes.forEach((_runtime: TowerAnimationRuntime, tower: Tower) => {
      if (!engine.towers.includes(tower)) {
        this.towerAnimationRuntimes.delete(tower);
      }
    });
  }

  resetTowerAnimations(): void {
    this.towerAnimationRuntimes.clear();
  }

  releaseTowerAnimations(): void {
    this.towerAnimations.forEach((animation: BattleTowerAnimation) => animation.release());
    this.towerAnimations.clear();
    this.towerAnimationRuntimes.clear();
  }

  private getTowerAnimation(definition: TowerDefinition): BattleTowerAnimation | undefined {
    if (definition.sourceId === undefined) {
      return undefined;
    }
    const towerId = `tower_${definition.sourceId}`;
    let animation = this.towerAnimations.get(towerId);
    if (!animation) {
      animation = new BattleTowerAnimation(this.assets);
      this.towerAnimations.set(towerId, animation);
      animation.load(towerId);
    }
    return animation;
  }

  private getTowerAnimationRuntime(
    tower: Tower,
    definition: TowerDefinition,
  ): TowerAnimationRuntime {
    let runtime = this.towerAnimationRuntimes.get(tower);
    if (!runtime) {
      runtime = {
        clock: new BattleTowerAnimationClock(),
        animationReady: false,
        attacking: false,
        angle: 0,
        angleReady: false,
      };
      this.towerAnimationRuntimes.set(tower, runtime);
    }
    const animation = this.getTowerAnimation(definition);
    if (animation?.ready && !runtime.animationReady) {
      runtime.clock.setManifest(animation.animationManifest);
      runtime.animationReady = true;
      runtime.attacking = false;
    }
    return runtime;
  }

  resize(width: number, height: number): void {
    this.viewportWidth = width;
    this.viewportHeight = height;
  }

  toWorld(x: number, y: number): Point {
    return {
      x: (x - this.offsetX) / this.scale,
      y: (y - this.offsetY) / this.scale,
    };
  }

  draw(engine: GameEngine, showDamageNumbers: boolean = true): void {
    const level = engine.level;
    this.context.clearRect(0, 0, this.viewportWidth, this.viewportHeight);
    this.context.fillStyle = '#101820';
    this.context.fillRect(0, 0, this.viewportWidth, this.viewportHeight);
    // 原版地图是全屏 3D 场景，UI 浮在上面 —— 所以按「铺满」而不是「等比留边」来投影。
    this.scale = Math.max(this.viewportWidth / level.width, this.viewportHeight / level.height);
    this.offsetX = (this.viewportWidth - level.width * this.scale) / 2;
    this.offsetY = (this.viewportHeight - level.height * this.scale) / 2;

    this.context.save();
    this.context.translate(this.offsetX, this.offsetY);
    this.context.scale(this.scale, this.scale);
    this.drawBackground(engine);
    this.drawPath(engine);
    this.drawSlots(engine);
    this.drawTowers(engine);
    this.drawDraggedTower(engine);
    this.drawDraggedCard(engine);
    this.drawHero(engine);
    this.drawEnemies(engine);
    this.drawProjectiles(engine);
    this.drawEffects(engine.effects, showDamageNumbers);
    this.context.restore();
  }

  private drawBackground(engine: GameEngine): void {
    const background = this.assets.get(engine.level.backgroundAsset);
    if (background) {
      const level = engine.level;
      const transform = level.backgroundTransform;
      if (!transform) {
        this.context.drawImage(background, 0, 0, level.width, level.height);
        return;
      }
      // 先把未校准的图铺满，避免平移后边缘露底；再叠一层校准后的图。
      this.context.drawImage(background, 0, 0, level.width, level.height);
      const width = level.width * transform.scale;
      const height = level.height * transform.scale;
      const x = transform.dx - (width - level.width) / 2;
      const y = transform.dy - (height - level.height) / 2;
      this.context.drawImage(background, x, y, width, height);
      return;
    }
    const gradient = this.context.createLinearGradient(0, 0, 0, engine.level.height);
    const colors = engine.level.chapter === 2
      ? ['#5d4438', '#2d2623']
      : engine.level.chapter === 3 ? ['#314d62', '#172b38'] : ['#274b3f', '#142d2a'];
    gradient.addColorStop(0, colors[0]);
    gradient.addColorStop(1, colors[1]);
    this.context.fillStyle = gradient;
    this.context.fillRect(0, 0, engine.level.width, engine.level.height);
    this.context.fillStyle = 'rgba(255,255,255,0.035)';
    for (let x = 0; x < engine.level.width; x += 64) {
      for (let y = 0; y < engine.level.height; y += 64) {
        this.context.fillRect(x, y, 32, 32);
      }
    }
  }

  private drawPath(engine: GameEngine): void {
    if (engine.level.backgroundAsset.length > 0) {
      return;
    }
    const path = engine.level.path;
    if (path.length < 2) {
      return;
    }
    this.context.beginPath();
    this.context.moveTo(path[0].x, path[0].y);
    for (let index = 1; index < path.length; index++) {
      const previous = path[index - 1];
      const current = path[index];
      if (isTeleportSegment(previous, current)) {
        this.context.moveTo(current.x, current.y);
      } else {
        this.context.lineTo(current.x, current.y);
      }
    }
    this.context.lineCap = 'round';
    this.context.lineJoin = 'round';
    this.context.strokeStyle = '#15221f';
    this.context.lineWidth = engine.level.pathWidth + 18;
    this.context.stroke();
    this.context.strokeStyle = '#a67c52';
    this.context.lineWidth = engine.level.pathWidth;
    this.context.stroke();
    this.context.strokeStyle = 'rgba(255,235,190,0.16)';
    this.context.lineWidth = engine.level.pathWidth * 0.62;
    this.context.stroke();

    const start = path[0];
    const end = path[path.length - 1];
    this.drawCircle(start.x, start.y, 19, '#5fd08b');
    this.drawCircle(end.x, end.y, 28, '#e5534b');
    this.context.fillStyle = '#ffffff';
    this.context.font = 'bold 24px sans-serif';
    this.context.textAlign = 'center';
    this.context.textBaseline = 'middle';
    this.context.fillText('♜', end.x, end.y + 1);
  }

  /**
   * 绘制可放置格。
   *
   * 原版塔位底座是运行时生成在 `MapData.slots` 位置的 3D 板（蓝紫菱形板 + 浅色描边），
   * 不在场景网格里，所以背景图上看不到，必须由渲染层按同一坐标画出来。
   * 尺寸与配色按实拍 1080×2340 底座实测（宽约 117px、高约 74px）换算到 1000×600 关卡坐标。
   */
  private drawSlots(engine: GameEngine): void {
    const selectedBuild = engine.selectedBuild;
    for (const slot of engine.level.slots) {
      if (engine.getTowerAt(slot.id)) {
        continue;
      }
      if (selectedBuild) {
        this.drawRange(slot.x, slot.y, selectedBuild.range, selectedBuild);
      }
      // 石台底座：原版底座是「石板 + 下沉阴影」，先画一层放大的暗板再画面板
      this.drawPadDiamond(slot.x, slot.y + PAD_HALF_HEIGHT * 0.45, PAD_HALF_WIDTH * 1.12, PAD_HALF_HEIGHT * 1.12, 'rgba(24,30,44,0.42)');
      this.drawPadDiamond(slot.x, slot.y, PAD_HALF_WIDTH, PAD_HALF_HEIGHT,
        selectedBuild ? 'rgba(126,146,238,0.97)' : 'rgba(96,112,206,0.95)',
        selectedBuild ? '#ffe28a' : '#cfe0ff');
      this.drawPadDiamond(slot.x, slot.y, PAD_HALF_WIDTH * 0.62, PAD_HALF_HEIGHT * 0.62,
        selectedBuild ? 'rgba(186,199,255,0.5)' : 'rgba(150,166,232,0.42)');
    }

    const selected = engine.selectedTower;
    if (selected) {
      for (const slot of engine.level.slots) {
        if (slot.id !== selected.slotId && engine.canMerge(selected.slotId, slot.id)) {
          this.context.beginPath();
          this.context.arc(slot.x, slot.y, 34, 0, TAU);
          this.context.strokeStyle = '#78f2a5';
          this.context.lineWidth = 4;
          this.context.setLineDash([6, 5]);
          this.context.stroke();
          this.context.setLineDash([]);
        }
      }
      const definition = engine.towerDefinitions.find((item) => item.id === selected.definitionId);
      const slot = engine.getSlot(selected.slotId);
      if (definition && slot) {
        let range = definition.range;
        for (let index = 0; index < selected.level - 1; index++) {
          range += definition.rangeGrowth[index] ?? 0;
        }
        this.drawRange(slot.x, slot.y, range, definition);
        this.context.beginPath();
        this.context.arc(slot.x, slot.y, 31, 0, TAU);
        this.context.strokeStyle = '#ffe28a';
        this.context.lineWidth = 4;
        this.context.stroke();
      }
    }
  }

  private drawPadDiamond(x: number, y: number, halfWidth: number, halfHeight: number,
    fill: string, stroke: string = ''): void {
    this.context.beginPath();
    this.context.moveTo(x, y - halfHeight);
    this.context.lineTo(x + halfWidth, y);
    this.context.lineTo(x, y + halfHeight);
    this.context.lineTo(x - halfWidth, y);
    this.context.closePath();
    this.context.fillStyle = fill;
    this.context.fill();
    if (stroke.length > 0) {
      this.context.lineWidth = 2;
      this.context.strokeStyle = stroke;
      this.context.stroke();
    }
  }

  private drawRange(x: number, y: number, range: number, definition: TowerDefinition): void {
    this.context.beginPath();
    this.context.arc(x, y, range, 0, TAU);
    this.context.fillStyle = definition.targetsFlying ? 'rgba(94,190,255,0.08)' : 'rgba(255,214,106,0.07)';
    this.context.fill();
    this.context.setLineDash([8, 8]);
    this.context.strokeStyle = definition.targetsFlying ? 'rgba(94,190,255,0.5)' : 'rgba(255,214,106,0.5)';
    this.context.lineWidth = 2;
    this.context.stroke();
    this.context.setLineDash([]);
  }

  private drawTowers(engine: GameEngine): void {
    for (const tower of engine.towers) {
      if (tower.slotId === engine.draggingSlotId) {
        continue;
      }
      const slot = engine.getSlot(tower.slotId);
      const definition = engine.towerDefinitions.find((item) => item.id === tower.definitionId);
      if (!slot || !definition) {
        continue;
      }
      this.drawTower(tower, slot.x, slot.y, definition);
      this.drawTowerLevelBadge(tower.level, slot.x, slot.y);
    }
  }

  /**
   * 炮塔等级角标（`tower_lv_bg.png` 30×26 + 数字）。
   * 原版挂在炮塔右下角，参考图 `73939c1e...jpg` 里能看到黄色炮塔带「4」。
   */
  private drawTowerLevelBadge(level: number, x: number, y: number): void {
    const badge = this.assets.get(`${UI_ROOT}/ui/window/entrance/tower_lv_bg.png`);
    const width = 30;
    const height = 26;
    const centerX = x + 22;
    const centerY = y - 26;
    if (badge) {
      this.context.drawImage(badge, centerX - width / 2, centerY - height / 2, width, height);
    }
    this.context.fillStyle = '#ffffff';
    this.context.font = 'bold 15px sans-serif';
    this.context.textAlign = 'center';
    this.context.textBaseline = 'middle';
    this.context.fillText(`${level}`, centerX, centerY + 1);
  }

  private drawTower(tower: Tower, x: number, y: number, definition: TowerDefinition): void {
    const runtime = this.getTowerAnimationRuntime(tower, definition);
    const animation = this.getTowerAnimation(definition);
    if (runtime.animationReady && animation?.draw(this.context, runtime.clock, x, y, this.scale)) {
      return;
    }
    const bitmap = this.assets.get(definition.asset);
    if (bitmap) {
      const size = 62 + (tower.level - 1) * 3;
      this.context.drawImage(bitmap, x - size / 2, y - size / 2, size, size);
      return;
    }
    this.context.save();
    this.context.translate(x, y);
    this.context.rotate(tower.angle);
    const color = this.colorFor(definition.id);
    this.context.fillStyle = '#20302c';
    this.context.fillRect(-6, -7, 47 + tower.attackFlash * 90, 14);
    this.context.fillStyle = color;
    this.context.fillRect(-5, -5, 39 + tower.attackFlash * 90, 10);
    this.context.restore();
    this.drawCircle(x, y, 25, color);
    this.drawCircle(x, y, 12, '#f8e6b0');
  }

  private drawDraggedTower(engine: GameEngine): void {
    if (!engine.draggingSlotId) {
      return;
    }
    const tower = engine.getTowerAt(engine.draggingSlotId);
    const definition = tower
      ? engine.towerDefinitions.find((item) => item.id === tower.definitionId)
      : undefined;
    if (!tower || !definition) {
      return;
    }
    this.context.save();
    this.context.globalAlpha = 0.78;
    this.drawTower(tower, engine.dragX, engine.dragY, definition);
    this.context.restore();
    this.context.fillStyle = '#ffffff';
    this.context.font = 'bold 17px sans-serif';
    this.context.textAlign = 'center';
    this.context.textBaseline = 'middle';
    this.context.fillText(`${tower.level}`, engine.dragX, engine.dragY + 52);
  }

  /**
   * 正在从槽栏拖出的炮塔卡：跟随手指画底座 + 塔模型 + 等级。
   * 落点判定在 `BattleView.onCardDrop`（最近底座距离 ≤ 52 关卡单位）。
   */
  private drawDraggedCard(engine: GameEngine): void {
    const drag = engine.cardDrag;
    if (!drag) {
      return;
    }
    const card = engine.getCard(drag.cardId);
    const definition = card
      ? engine.towerDefinitions.find((item) => item.id === card.definitionId)
      : undefined;
    if (!card || !definition) {
      return;
    }
    this.context.save();
    this.context.globalAlpha = 0.85;
    this.drawPadDiamond(drag.x, drag.y, PAD_HALF_WIDTH, PAD_HALF_HEIGHT, 'rgba(96,112,206,0.92)', '#cfe0ff');
    const bitmap = this.assets.get(definition.asset);
    if (bitmap) {
      const size = 62;
      this.context.drawImage(bitmap, drag.x - size / 2, drag.y - size * 0.72, size, size);
    }
    this.context.restore();
    this.context.fillStyle = '#ffffff';
    this.context.font = 'bold 17px sans-serif';
    this.context.textAlign = 'center';
    this.context.textBaseline = 'middle';
    this.context.fillText(`${card.level}`, drag.x, drag.y + 30);
  }

  private drawHero(engine: GameEngine): void {
    const definition = engine.heroDefinition;
    const start = engine.level.path[0];
    if (!definition || !start) {
      return;
    }
    const animated = this.heroAnimation.draw(this.context, start.x, start.y, 1);
    if (!animated) {
      const bitmap = this.assets.get(definition.asset);
      if (bitmap) {
        const height = 96;
        const width = height * bitmap.width / bitmap.height;
        this.context.drawImage(bitmap, start.x - width / 2, start.y - height / 2, width, height);
      } else {
        this.drawCircle(start.x, start.y, 30, '#ffe083');
        this.drawCircle(start.x, start.y, 15, '#4a3827');
      }
    }
    if (engine.hero.attackFlash > 0) {
      this.context.beginPath();
      this.context.moveTo(start.x, start.y);
      this.context.lineTo(start.x + Math.cos(engine.hero.angle) * 48, start.y + Math.sin(engine.hero.angle) * 48);
      this.context.strokeStyle = '#fff3ba';
      this.context.lineWidth = 7;
      this.context.stroke();
    }
  }

  private drawEnemies(engine: GameEngine): void {
    for (const enemy of engine.enemies) {
      const definition = engine.enemyDefinitions.find((item) => item.id === enemy.definitionId);
      if (!definition) {
        continue;
      }
      const size = ENEMY_SPRITE_SIZE * definition.scale;
      this.drawEnemy(enemy, definition.asset, definition.scale, definition.id);
      // 原版血条是头顶一条细横条：宽度按精灵身宽取，高度固定 5px 左右，
      // 紧贴贴图内容上沿（内容上沿在 0.30 高度处，脚底在 0.72 高度处）。
      const width = HP_BAR_WIDTH * Math.max(1, definition.scale);
      const top = enemy.y - size * (ENEMY_FOOT_RATIO - ENEMY_HEAD_RATIO);
      const y = top - HP_BAR_HEIGHT - HP_BAR_GAP;
      this.context.fillStyle = 'rgba(0,0,0,0.55)';
      this.context.fillRect(enemy.x - width / 2, y, width, HP_BAR_HEIGHT);
      this.context.fillStyle = enemy.hp / enemy.maxHp > 0.35 ? '#67df85' : '#ff665c';
      this.context.fillRect(enemy.x - width / 2, y, width * Math.max(0, enemy.hp / enemy.maxHp), HP_BAR_HEIGHT);
      if (enemy.poisonRemaining > 0) {
        this.context.beginPath();
        this.context.arc(enemy.x, enemy.y, 28 * definition.scale, 0, TAU);
        this.context.strokeStyle = '#89db58';
        this.context.lineWidth = 4;
        this.context.stroke();
      }
    }
  }

  private drawEnemy(enemy: Enemy, asset: string, scale: number, definitionId: string): void {
    const bitmap = this.assets.get(asset);
    if (bitmap) {
      const size = ENEMY_SPRITE_SIZE * scale;
      // 行走单位以路径点为**落地点**：贴图内容下沿（约 0.72 高度）压在路径点上，
      // 否则整只敌人会按图片中心对齐、明显偏低，看起来像"没走在路面上"。
      this.context.drawImage(bitmap, enemy.x - size / 2, enemy.y - size * ENEMY_FOOT_RATIO, size, size);
      return;
    }
    this.context.save();
    this.context.translate(enemy.x, enemy.y);
    this.context.rotate(enemy.angle);
    this.context.fillStyle = enemy.hitFlash > 0 ? '#ffffff' : this.colorFor(definitionId);
    this.context.beginPath();
    this.context.ellipse(0, 0, 20 * scale, 14 * scale, 0, 0, TAU);
    this.context.fill();
    this.context.fillStyle = '#26332e';
    this.context.beginPath();
    this.context.moveTo(22 * scale, 0);
    this.context.lineTo(10 * scale, -8 * scale);
    this.context.lineTo(10 * scale, 8 * scale);
    this.context.closePath();
    this.context.fill();
    this.context.restore();
    if (enemy.stunRemaining > 0) {
      this.context.fillStyle = '#8bdcff';
      this.context.font = '22px sans-serif';
      this.context.textAlign = 'center';
      this.context.fillText('✦', enemy.x, enemy.y - 28 * scale);
    }
  }

  private drawProjectiles(engine: GameEngine): void {
    for (const projectile of engine.projectiles) {
      this.context.beginPath();
      this.context.moveTo(projectile.previousX, projectile.previousY);
      this.context.lineTo(projectile.x, projectile.y);
      this.context.strokeStyle = projectile.damageType === 'magic' ? '#72c9ff' : '#ffe6a3';
      this.context.lineWidth = 4;
      this.context.stroke();
      this.drawCircle(projectile.x, projectile.y, 5, '#ffffff');
    }
  }

  private drawEffects(effects: VisualEffect[], showDamageNumbers: boolean = true): void {
    for (const effect of effects) {
      const progress = 1 - effect.remaining / effect.duration;
      const alpha = Math.max(0, 1 - progress);
      this.context.save();
      this.context.globalAlpha = alpha;
      if (effect.kind === 'damage') {
        if (!showDamageNumbers) {
          this.context.restore();
          continue;
        }
        this.drawDamageNumber(effect, progress);
      } else if (effect.kind === 'critical') {
        if (!showDamageNumbers) {
          this.context.restore();
          continue;
        }
        this.drawCriticalEffect(effect, progress);
      } else if (effect.kind === 'star') {
        this.drawStarEffect(effect, progress);
      } else if (effect.kind === 'gold' || effect.kind === 'leak') {
        this.context.fillStyle = effect.kind === 'gold' ? '#ffe077' : '#ff766b';
        this.context.font = 'bold 22px sans-serif';
        this.context.textAlign = 'center';
        this.context.fillText(effect.text, effect.x, effect.y - progress * 35);
      } else {
        this.context.beginPath();
        this.context.arc(effect.x, effect.y, effect.radius * (0.25 + progress * 0.75), 0, TAU);
        this.context.strokeStyle = effect.kind === 'skill'
          ? '#8fdcff'
          : effect.kind === 'merge' ? '#78f2a5' : '#ffe6a3';
        this.context.lineWidth = 5 * alpha + 1;
        this.context.stroke();
      }
      this.context.restore();
    }
  }

  /** 原版 combat.prefab `Dmg`：普通 26px / 暴击 38px，向上飘 46 世界单位。 */
  private drawDamageNumber(effect: VisualEffect, progress: number): void {
    const rise = 46 * (1 - Math.pow(1 - progress, 3));
    const y = effect.y - rise;
    this.context.font = `bold ${effect.critical ? 38 : 26}px sans-serif`;
    this.context.textAlign = 'center';
    this.context.textBaseline = 'middle';
    this.context.lineWidth = 5;
    this.context.strokeStyle = '#3b1c08';
    this.context.strokeText(effect.text, effect.x, y);
    this.context.fillStyle = effect.critical ? '#ffd23f' : '#fff6d8';
    this.context.fillText(effect.text, effect.x, y);
  }

  /** 原版 combat.prefab `Crt/Item`：143×64 的 `critical.png`，边放大边淡出。 */
  private drawCriticalEffect(effect: VisualEffect, progress: number): void {
    const bitmap = this.assets.get(`${UI_ROOT}/ui/window/entrance/critical.png`);
    if (!bitmap) {
      return;
    }
    const width = 143 * (0.45 + progress * 0.55);
    const height = 64 * (0.45 + progress * 0.55);
    const y = effect.y - height / 2 - progress * 22;
    this.context.drawImage(bitmap, effect.x - width / 2, y, width, height);
  }

  /** 原版 combat.prefab `star_up/star_up`：92×93 星级提升提示。 */
  private drawStarEffect(effect: VisualEffect, progress: number): void {
    const bitmap = this.assets.get(`${UI_ROOT}/ui/window/upgrade/card_star.png`);
    if (!bitmap) {
      return;
    }
    const size = 92 * (0.7 + progress * 0.5);
    const y = effect.y - 34 - progress * 26;
    this.context.drawImage(bitmap, effect.x - size / 2, y - size / 2, size, size);
  }

  private drawCircle(x: number, y: number, radius: number, color: string): void {
    this.context.beginPath();
    this.context.arc(x, y, radius, 0, TAU);
    this.context.fillStyle = color;
    this.context.fill();
  }

  private colorFor(id: string): string {
    let hash = 0;
    for (let index = 0; index < id.length; index++) {
      hash = (hash * 31 + id.charCodeAt(index)) & 0xffffff;
    }
    const colors = ['#e7a84b', '#5fb5e8', '#d96b72', '#77bd72', '#a98bdd'];
    return colors[Math.abs(hash) % colors.length];
  }
}
