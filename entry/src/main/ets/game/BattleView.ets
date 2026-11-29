import { BusinessError } from '@kit.BasicServicesKit';
import { common } from '@kit.AbilityKit';
import { display, router } from '@kit.ArkUI';
import { GameAssets } from './assets';
import { GameAudio } from './audio';
import { GameEngine } from './engine';
import {
  BattleEvent,
  BattlePhase,
  EnemyDefinition,
  HeroDefinition,
  LevelDefinition,
  MAX_SKILL_ENERGY,
  Point,
  SkillDefinition,
  TowerDefinition,
} from './model';
import { ProfileStore } from './storage';
import { PlayerProfile } from './profile';
import { levels } from './content';
import { BattleRenderer } from './renderer';
import { UI_HEIGHT, UI_ROOT, UI_WIDTH, uiScale } from '../ui/uiLayout';

const SOUND_FILES: Map<string, string> = new Map([
  ['build', 'game_assets/audio/ui/tower_buy.wav'],
  ['merge', 'game_assets/audio/ui/tower_upgrade.wav'],
  ['sell', 'game_assets/audio/ui/tech_unload.wav'],
  ['shoot', 'game_assets/audio/ui/map_airplane.wav'],
  ['hit', 'game_assets/audio/ui/tower_drag.wav'],
  ['kill', 'game_assets/audio/ui/tech_disjointing.wav'],
  ['leak', 'game_assets/audio/ui/level_boss.wav'],
  ['wave', 'game_assets/audio/ui/level_normal.wav'],
  ['skill', 'game_assets/audio/ui/skill_prepared.wav'],
  ['victory', 'game_assets/audio/ui/level_pass.wav'],
  ['defeat', 'game_assets/audio/ui/level_faild.wav'],
]);

/**
 * 结算横幅几何（750×1334 设计稿，左上角原点）。
 * 由 `entrance.prefab` 的 `Hint/Result/Pass|Fail` 反序列化得到：
 * `left = rect.x`，`top = 1334 - rect.y - rect.height`。
 */
interface ResultFrame {
  x: number;
  y: number;
  w: number;
  h: number;
}

interface ResultLayout {
  bg: ResultFrame;
  title: ResultFrame;
  flagL: ResultFrame;
  flagR: ResultFrame;
  wingL: ResultFrame;
  wingR: ResultFrame;
}

/** 结算动画关键帧（秒），对应原版 DOTween 序列。 */
export interface ResultTimeline {
  duration: number;
  alphaIn: number;
  bgFrom: number;
  bgTo: number;
  bgScaleFrom: number;
  bgScaleTo: number;
  titleFrom: number;
  titleTo: number;
  titleScaleFrom: number;
  titleScaleTo: number;
  wingFrom: number;
  wingTo: number;
  wingFrom2: number;
  wingTo2: number;
  flagFrom: number;
  flagTo: number;
  flagFrom2: number;
  flagTo2: number;
  flagDropTo: number;
  flagFadeIn: number;
  fadeFrom: number;
  fadeTo: number;
}

export interface ResultAnimation {
  bg: number;
  title: number;
  wing: number;
  flag: number;
  flagDrop: number;
  flagAlpha: number;
  alpha: number;
  rootAlpha: number;
}

const RESULT_LAYOUT_PASS: ResultLayout = {
  bg: { x: 184, y: 414, w: 382, h: 156 },
  title: { x: 190.5, y: 436.5, w: 369, h: 123 },
  flagL: { x: 136.5, y: 407, w: 127, h: 110 },
  flagR: { x: 486.5, y: 407, w: 127, h: 110 },
  wingL: { x: 114.5, y: 442.5, w: 119, h: 107 },
  wingR: { x: 516.5, y: 442.5, w: 119, h: 107 },
};

const RESULT_LAYOUT_FAIL: ResultLayout = {
  bg: { x: 191.5, y: 379, w: 367, h: 164 },
  title: { x: 186.5, y: 409, w: 377, h: 128 },
  flagL: { x: 112.5, y: 387.5, w: 123, h: 107 },
  flagR: { x: 514.5, y: 387.5, w: 123, h: 107 },
  wingL: { x: 115, y: 419.5, w: 120, h: 107 },
  wingR: { x: 515, y: 419.5, w: 120, h: 107 },
};

/** 通关：1.3833s。BG 0.70→1.00，Title 3.00→0.70，WIng / Flag 依次向两侧展开，末尾整体淡出。 */
const RESULT_TIMELINE_PASS: ResultTimeline = {
  duration: 1.3833,
  alphaIn: 0.0667,
  bgFrom: 0,
  bgTo: 1.3833,
  bgScaleFrom: 0.7,
  bgScaleTo: 1,
  titleFrom: 0,
  titleTo: 1.3833,
  titleScaleFrom: 3,
  titleScaleTo: 0.7,
  wingFrom: 0.15,
  wingTo: 0.65,
  wingFrom2: 0,
  wingTo2: 50,
  flagFrom: 0.3833,
  flagTo: 0.85,
  flagFrom2: 0,
  flagTo2: 50,
  flagDropTo: 30,
  flagFadeIn: 0,
  fadeFrom: 1.3833,
  fadeTo: 1.3833,
};

/** 失败：1.0333s。BG 0.6→1.0，Title 0.6→1.0，Wing ±50→±210，Flag 淡入后淡出。 */
const RESULT_TIMELINE_FAIL: ResultTimeline = {
  duration: 1.0333,
  alphaIn: 0.0667,
  bgFrom: 0,
  bgTo: 0.3167,
  bgScaleFrom: 0.6,
  bgScaleTo: 1,
  titleFrom: 0.0667,
  titleTo: 0.3833,
  titleScaleFrom: 0.6,
  titleScaleTo: 1,
  wingFrom: 0.0667,
  wingTo: 0.9167,
  wingFrom2: 50,
  wingTo2: 210,
  flagFrom: 0.3,
  flagTo: 0.9167,
  flagFrom2: 0,
  flagTo2: 0,
  flagDropTo: 0,
  flagFadeIn: 0.3,
  fadeFrom: 1.0333,
  fadeTo: 1.0333,
};

const RESULT_ANIM_START: ResultAnimation = {
  bg: 0.7,
  title: 3,
  wing: 0,
  flag: 0,
  flagDrop: 0,
  flagAlpha: 1,
  alpha: 0,
  rootAlpha: 1,
};

/** 原版失败后停顿 2s 再重开本关。 */
const RESULT_RESTART_DELAY_MS = 2000;

function clamp01(value: number): number {
  return Math.max(0, Math.min(1, value));
}

function easeOutCubic(value: number): number {
  const inverted = 1 - value;
  return 1 - inverted * inverted * inverted;
}

/**
 * 按秒采样结算动画，返回各节点的实时缩放 / 透明度 / 位移。
 * 纯函数，`test/` 可直接对关键帧做回归。
 */
export function sampleResultAnimation(elapsed: number, timeline: ResultTimeline): ResultAnimation {
  const bgT = clamp01((elapsed - timeline.bgFrom) / (timeline.bgTo - timeline.bgFrom));
  const titleT = clamp01((elapsed - timeline.titleFrom) / (timeline.titleTo - timeline.titleFrom));
  const wingT = clamp01((elapsed - timeline.wingFrom) / (timeline.wingTo - timeline.wingFrom));
  const flagT = clamp01((elapsed - timeline.flagFrom) / (timeline.flagTo - timeline.flagFrom));
  const fadeT = clamp01((elapsed - timeline.fadeFrom) / (timeline.fadeTo - timeline.fadeFrom));
  return {
    bg: timeline.bgScaleFrom + (timeline.bgScaleTo - timeline.bgScaleFrom) * easeOutCubic(bgT),
    title: timeline.titleScaleFrom + (timeline.titleScaleTo - timeline.titleScaleFrom) * easeOutCubic(titleT),
    wing: timeline.wingFrom2 + (timeline.wingTo2 - timeline.wingFrom2) * easeOutCubic(wingT),
    flag: timeline.flagFrom2 + (timeline.flagTo2 - timeline.flagFrom2) * easeOutCubic(flagT),
    flagDrop: timeline.flagDropTo * easeOutCubic(flagT),
    flagAlpha: timeline.flagFadeIn > 0 ? clamp01(elapsed / timeline.flagFadeIn) : 1,
    alpha: clamp01(elapsed / timeline.alphaIn),
    rootAlpha: 1 - fadeT,
  };
}

/** 原版结算横幅的时长（秒）：通关 1.3833s / 失败 1.0333s，供测试与文档引用。 */
export const RESULT_DURATION_PASS: number = RESULT_TIMELINE_PASS.duration;
export const RESULT_DURATION_FAIL: number = RESULT_TIMELINE_FAIL.duration;
export const RESULT_PASS_TIMELINE: ResultTimeline = RESULT_TIMELINE_PASS;
export const RESULT_FAIL_TIMELINE: ResultTimeline = RESULT_TIMELINE_FAIL;
export const RESULT_PASS_FRAMES: ResultLayout = RESULT_LAYOUT_PASS;
export const RESULT_FAIL_FRAMES: ResultLayout = RESULT_LAYOUT_FAIL;

@Component
export struct BattleView {
  @Prop level: LevelDefinition;
  @Prop towerDefinitions: TowerDefinition[];
  @Prop enemyDefinitions: EnemyDefinition[];
  @Prop skills: SkillDefinition[];
  @Prop hero: HeroDefinition;
  @Prop soundEnabled: boolean;

  @State gold: number = 0;
  @State lives: number = 0;
  @State wave: number = 1;
  @State phase: BattlePhase = 'preparation';
  @State speed: number = 1;
  @State selectedSlotId: string = '';
  @State selectedBuildId: string = '';
  @State selectedTowerName: string = '';
  @State selectedTowerLevel: number = 0;
  @State mergeReady: boolean = false;
  @State skillEnergy: number = 0;
  @State dragging: boolean = false;
  @State resultHandled: boolean = false;
  @State resultAnim: ResultAnimation = RESULT_ANIM_START;
  @State uiFactor: number = 1;
  @State left: number = 0;
  @State top: number = 0;

  private readonly settings: RenderingContextSettings = new RenderingContextSettings(true);
  private readonly canvasContext: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private engine: GameEngine = this.createEngine();
  private assets?: GameAssets;
  private renderer?: BattleRenderer;
  private store: ProfileStore | undefined;
  private readonly audio: GameAudio = new GameAudio();
  private lastTimestamp: number = 0;
  private loopId: number = 0;
  private loopRunning: boolean = false;
  private disposed: boolean = false;
  private resultStart: number = 0;
  private resultDriver: number = 0;
  private resultRestartTimer: number = 0;
  private resultAdvanced: boolean = false;
  private profile: PlayerProfile = new PlayerProfile();

  aboutToAppear(): void {
    const context = getContext(this) as common.Context;
    this.store = new ProfileStore(context);
    const profile = this.store.load();
    this.profile = profile;
    this.engine = this.createEngine(profile.coins);
    this.assets = new GameAssets(context);
    this.renderer = new BattleRenderer(this.canvasContext, this.assets);
    this.audio.setEnabled(this.soundEnabled);
    this.updateLayout();
    this.loadResources(context);
    this.syncUi();
  }

  aboutToDisappear(): void {
    this.disposed = true;
    this.persistCoins();
    this.loopRunning = false;
    if (this.loopId !== 0) {
      clearInterval(this.loopId);
      this.loopId = 0;
    }
    this.stopResultDriver();
    if (this.resultRestartTimer !== 0) {
      clearTimeout(this.resultRestartTimer);
      this.resultRestartTimer = 0;
    }
    this.renderer?.releaseTowerAnimations();
    this.assets?.release();
    this.audio.release().catch((error: BusinessError) => {
      console.warn(`Unable to release audio: ${error.code}`);
    });
  }

  private async loadResources(context: common.Context): Promise<void> {
    const paths: string[] = [this.level.backgroundAsset];
    for (const tower of this.towerDefinitions) {
      paths.push(tower.asset, tower.projectileAsset);
    }
    for (const enemy of this.enemyDefinitions) {
      paths.push(enemy.asset);
    }
    for (const skill of this.skills) {
      paths.push(skill.asset);
    }
    paths.push(this.hero.asset);
    await this.assets?.load(paths.filter((path) => path.length > 0));
    if (this.disposed) {
      return;
    }
    await this.renderer?.loadHeroAnimation(this.hero.id);
    if (this.disposed) {
      return;
    }
    await this.audio.initialize(context, SOUND_FILES);
    if (this.disposed) {
      return;
    }
    this.audio.setEnabled(this.soundEnabled);
    this.renderer?.draw(this.engine);
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Canvas(this.canvasContext)
        .width('100%')
        .height('100%')
        .backgroundColor('#101820')
        .onReady(() => {
          if (this.disposed) {
            return;
          }
          if (this.renderer) {
            this.renderer.resize(this.canvasContext.width, this.canvasContext.height);
            this.renderer.draw(this.engine);
          }
          this.startLoop();
        })
        .onAreaChange((_oldArea: Area, _newArea: Area) => {
          this.renderer?.resize(this.canvasContext.width, this.canvasContext.height);
          this.renderer?.draw(this.engine);
        })
        .onTouch((event?: TouchEvent) => {
          this.onBattleTouch(event);
        });

      Stack() {
        this.buildTopBar();
        if (this.phase === 'preparation') {
          this.buildPreparationBar();
        }
        if (this.phase === 'running' || this.phase === 'paused') {
          this.buildSkillBar();
        }
        if (this.selectedSlotId.length > 0 && !this.dragging) {
          this.buildTowerPanel();
        }
        if (this.phase === 'paused') {
          this.buildPauseOverlay();
        }
        if (this.phase === 'victory' || this.phase === 'defeat') {
          this.buildResultOverlay();
        }
      }
      .width(UI_WIDTH * this.uiFactor)
      .height(UI_HEIGHT * this.uiFactor)
      .position({ x: this.left, y: this.top })
      .hitTestBehavior(HitTestMode.Transparent)
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  private buildTopBar() {
    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/window/upgrade/button_back.png`))
        .width(74 * this.uiFactor)
        .height(74 * this.uiFactor)
        .position({ x: 12 * this.uiFactor, y: 14 * this.uiFactor })
        .onClick(() => router.back())

      Stack() {
        Image($rawfile(`${UI_ROOT}/ui/window/entrance/map_button_bg2.png`))
          .width(150 * this.uiFactor)
          .height(62 * this.uiFactor)
        Image($rawfile(`${UI_ROOT}/ui/window/entrance/icon_coin.png`))
          .width(40 * this.uiFactor)
          .height(40 * this.uiFactor)
          .position({ x: 10 * this.uiFactor, y: 11 * this.uiFactor })
        Text(`${this.gold}`)
          .fontSize(28 * this.uiFactor)
          .fontWeight(FontWeight.Bold)
          .fontColor('#fff3b0')
          .position({ x: 58 * this.uiFactor, y: 14 * this.uiFactor })
          .textShadow({ radius: 3 * this.uiFactor, color: '#18344e', offsetX: 0, offsetY: 2 * this.uiFactor })
      }
      .width(150 * this.uiFactor)
      .height(62 * this.uiFactor)
      .position({ x: 96 * this.uiFactor, y: 20 * this.uiFactor })

      Stack() {
        Image($rawfile(`${UI_ROOT}/ui/window/entrance/map_button_bg2.png`))
          .width(150 * this.uiFactor)
          .height(62 * this.uiFactor)
        Image($rawfile(`${UI_ROOT}/ui/window/entrance/hp_red.png`))
          .width(52 * this.uiFactor)
          .height(22 * this.uiFactor)
          .position({ x: 12 * this.uiFactor, y: 20 * this.uiFactor })
        Text(`${this.lives}`)
          .fontSize(28 * this.uiFactor)
          .fontWeight(FontWeight.Bold)
          .fontColor('#ffffff')
          .position({ x: 70 * this.uiFactor, y: 14 * this.uiFactor })
          .textShadow({ radius: 3 * this.uiFactor, color: '#18344e', offsetX: 0, offsetY: 2 * this.uiFactor })
      }
      .width(150 * this.uiFactor)
      .height(62 * this.uiFactor)
      .position({ x: 256 * this.uiFactor, y: 20 * this.uiFactor })

      Stack() {
        Image($rawfile(`${UI_ROOT}/ui/window/level/hint_normal_bg.png`))
          .width(210 * this.uiFactor)
          .height(62 * this.uiFactor)
        Text(`${this.wave} / ${this.level.waves.length}`)
          .fontSize(27 * this.uiFactor)
          .fontWeight(FontWeight.Bold)
          .fontColor('#ffffff')
          .offset({ y: 2 * this.uiFactor })
          .textShadow({ radius: 3 * this.uiFactor, color: '#18344e', offsetX: 0, offsetY: 2 * this.uiFactor })
      }
      .width(210 * this.uiFactor)
      .height(62 * this.uiFactor)
      .position({ x: 416 * this.uiFactor, y: 20 * this.uiFactor })

      Stack() {
        Image($rawfile(`${UI_ROOT}/ui/window/entrance/map_button_bg2.png`))
          .width(58 * this.uiFactor)
          .height(58 * this.uiFactor)
        Text(`${this.speed}×`)
          .fontSize(25 * this.uiFactor)
          .fontWeight(FontWeight.Bold)
          .fontColor('#fff3b0')
      }
      .width(58 * this.uiFactor)
      .height(58 * this.uiFactor)
      .position({ x: 632 * this.uiFactor, y: 22 * this.uiFactor })
      .onClick(() => {
        this.engine.setSpeed(this.speed === 1 ? 2 : 1);
        this.syncUi();
      })

      Stack() {
        Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_menu.png`))
          .width(58 * this.uiFactor)
          .height(58 * this.uiFactor)
        Text('暂停')
          .fontSize(16 * this.uiFactor)
          .fontColor('#ffffff')
          .offset({ y: 34 * this.uiFactor })
          .textShadow({ radius: 2 * this.uiFactor, color: '#173048', offsetX: 0, offsetY: 1 * this.uiFactor })
      }
      .width(58 * this.uiFactor)
      .height(58 * this.uiFactor)
      .position({ x: 680 * this.uiFactor, y: 22 * this.uiFactor })
      .opacity(this.phase === 'running' || this.phase === 'paused' ? 1 : 0.45)
      .onClick(() => {
        if (this.phase === 'running' || this.phase === 'paused') {
          this.engine.togglePause();
          this.syncUi();
        }
      })
    }
    .width(UI_WIDTH * this.uiFactor)
    .height(112 * this.uiFactor)
    .position({ x: 0, y: 0 })
  }

  @Builder
  private buildPreparationBar() {
    Stack() {
      Rect()
        .width('100%')
        .height('100%')
        .fill('#D91A3042')
      Text('选择炮塔')
        .fontSize(20 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor('#fff2b8')
        .position({ x: 22 * this.uiFactor, y: 6 * this.uiFactor })
        .textShadow({ radius: 3 * this.uiFactor, color: '#173048', offsetX: 0, offsetY: 2 * this.uiFactor })

      Scroll() {
        Row() {
          ForEach(this.towerDefinitions, (item: TowerDefinition) => {
            Stack() {
              Image($rawfile(`${UI_ROOT}/ui/window/upgrade/tower_shadow.png`))
                .width(86 * this.uiFactor)
                .height(30 * this.uiFactor)
                .offset({ y: 40 * this.uiFactor })
              Image($rawfile(`${UI_ROOT}/ui/window/skill/skill_button_bg_new.png`))
                .width(82 * this.uiFactor)
                .height(82 * this.uiFactor)
              Image($rawfile(item.asset))
                .width(70 * this.uiFactor)
                .height(70 * this.uiFactor)
                .objectFit(ImageFit.Contain)
              if (this.selectedBuildId === item.id) {
                Image($rawfile(`${UI_ROOT}/ui/window/upgrade/button_actived.png`))
                  .width(84 * this.uiFactor)
                  .height(84 * this.uiFactor)
              }
            }
            .width(94 * this.uiFactor)
            .height(126 * this.uiFactor)
            .margin({ right: 6 * this.uiFactor })
            .onClick(() => {
              this.engine.selectBuild(item.id);
              this.syncUi();
            })
          }, (item: TowerDefinition) => item.id)
        }
        .padding({ top: 28 * this.uiFactor })
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .width(548 * this.uiFactor)
      .height(160 * this.uiFactor)
      .position({ x: 12 * this.uiFactor, y: 22 * this.uiFactor })

      Stack() {
        Image($rawfile(`${UI_ROOT}/ui/window/upgrade/button_yellow.png`))
          .width(146 * this.uiFactor)
          .height(68 * this.uiFactor)
        Text('开始战斗')
          .fontSize(25 * this.uiFactor)
          .fontWeight(FontWeight.Bold)
          .fontColor('#ffffff')
          .textShadow({ radius: 3 * this.uiFactor, color: '#7c4800', offsetX: 0, offsetY: 2 * this.uiFactor })
      }
      .width(146 * this.uiFactor)
      .height(68 * this.uiFactor)
      .position({ x: 584 * this.uiFactor, y: 70 * this.uiFactor })
      .onClick(() => {
        this.engine.startWave();
        this.syncUi();
      })
    }
    .width(UI_WIDTH * this.uiFactor)
    .height(190 * this.uiFactor)
    .position({ x: 0, y: UI_HEIGHT * this.uiFactor - 190 * this.uiFactor })
  }

  @Builder
  private buildSkillBar() {
    Stack() {
      Rect()
        .width('100%')
        .height('100%')
        .fill('#D91A3042')
      ForEach(this.skills, (skill: SkillDefinition, index: number) => {
        Stack() {
          Image($rawfile(`${UI_ROOT}/ui/window/skill/skill_button_bg_new.png`))
            .width(100 * this.uiFactor)
            .height(100 * this.uiFactor)
            .offset({ y: -4 * this.uiFactor })
          Image($rawfile(skill.asset))
            .width(70 * this.uiFactor)
            .height(70 * this.uiFactor)
            .objectFit(ImageFit.Contain)
            .offset({ y: -5 * this.uiFactor })
          Image($rawfile(`${UI_ROOT}/ui/window/skill/skill_progress_bg.png`))
            .width(92 * this.uiFactor)
            .height(18 * this.uiFactor)
            .offset({ y: 43 * this.uiFactor })
          Image($rawfile(`${UI_ROOT}/ui/window/skill/skill_progress_bar.png`))
            .width(92 * this.getSkillProgress(skill) * this.uiFactor)
            .height(18 * this.uiFactor)
            .offset({ y: 43 * this.uiFactor })
          Text(this.getSkillStatus(skill))
            .fontSize(15 * this.uiFactor)
            .fontWeight(FontWeight.Bold)
            .fontColor('#ffffff')
            .offset({ y: 43 * this.uiFactor })
            .textShadow({ radius: 2 * this.uiFactor, color: '#173048', offsetX: 0, offsetY: 1 * this.uiFactor })
        }
        .width(150 * this.uiFactor)
        .height(116 * this.uiFactor)
        .position({ x: (45 + index * 177) * this.uiFactor, y: 4 * this.uiFactor })
        .opacity(this.isSkillUnlocked(skill) && this.getSkillCooldown(skill.id) <= 0 ? 1 : 0.5)
        .onClick(() => {
          if (this.isSkillUnlocked(skill)) {
            this.engine.castSkill(skill.id);
            this.syncUi();
          }
        })
      }, (skill: SkillDefinition, index: number) => `${skill.id}_${index}`)
    }
    .width(UI_WIDTH * this.uiFactor)
    .height(132 * this.uiFactor)
    .position({ x: 0, y: UI_HEIGHT * this.uiFactor - 132 * this.uiFactor })
  }

  @Builder
  private buildTowerPanel() {
    Stack() {
      Rect()
        .width('100%')
        .height('100%')
        .fill('#E6192C3F')
        .borderRadius(26 * this.uiFactor)
        .border({ width: 3 * this.uiFactor, color: '#d7a94f' })
        .shadow({ radius: 18 * this.uiFactor, color: '#99000000', offsetY: 6 * this.uiFactor })

      Image($rawfile(`${UI_ROOT}/ui/window/upgrade/button_close.png`))
        .width(58 * this.uiFactor)
        .height(58 * this.uiFactor)
        .position({ x: 364 * this.uiFactor, y: 10 * this.uiFactor })
        .onClick(() => {
          this.engine.clearSelection();
          this.syncUi();
        })

      Image($rawfile(`${UI_ROOT}/ui/window/upgrade/tower_expert_bg.png`))
        .width(126 * this.uiFactor)
        .height(126 * this.uiFactor)
        .position({ x: 34 * this.uiFactor, y: 70 * this.uiFactor })
      Image($rawfile(this.selectedTowerAsset()))
        .width(108 * this.uiFactor)
        .height(108 * this.uiFactor)
        .objectFit(ImageFit.Contain)
        .position({ x: 43 * this.uiFactor, y: 79 * this.uiFactor })

      Text(`${this.selectedTowerName}  Lv.${this.selectedTowerLevel}`)
        .fontSize(28 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor('#fff2b8')
        .position({ x: 184 * this.uiFactor, y: 76 * this.uiFactor })
        .textShadow({ radius: 3 * this.uiFactor, color: '#173048', offsetX: 0, offsetY: 2 * this.uiFactor })
      Text(this.selectedTowerDamage())
        .fontSize(23 * this.uiFactor)
        .fontColor('#d8f2ff')
        .position({ x: 184 * this.uiFactor, y: 122 * this.uiFactor })
      Text('拖动同种、同阶炮塔进行合成')
        .fontSize(18 * this.uiFactor)
        .fontColor('#b9c8ce')
        .position({ x: 220 * this.uiFactor, y: 176 * this.uiFactor })
        .translate({ x: '-50%' })

      Stack() {
        Image($rawfile(`${UI_ROOT}/ui/window/upgrade/button_master.png`))
          .width(188 * this.uiFactor)
          .height(62 * this.uiFactor)
        Text(this.mergeReady ? `合成 Lv.${this.selectedTowerLevel + 1}` : '寻找同阶炮塔')
          .fontSize(22 * this.uiFactor)
          .fontWeight(FontWeight.Bold)
          .fontColor('#ffffff')
          .textShadow({ radius: 2 * this.uiFactor, color: '#18344e', offsetX: 0, offsetY: 1 * this.uiFactor })
      }
      .width(188 * this.uiFactor)
      .height(62 * this.uiFactor)
      .position({ x: 30 * this.uiFactor, y: 226 * this.uiFactor })
      .opacity(this.mergeReady ? 1 : 0.55)
      .onClick(() => this.mergeSelectedTower())

      Stack() {
        Image($rawfile(`${UI_ROOT}/ui/window/upgrade/button_yellow.png`))
          .width(174 * this.uiFactor)
          .height(62 * this.uiFactor)
        Text(`出售 +${this.selectedSellValue()}`)
          .fontSize(22 * this.uiFactor)
          .fontWeight(FontWeight.Bold)
          .fontColor('#ffffff')
          .textShadow({ radius: 2 * this.uiFactor, color: '#7c4800', offsetX: 0, offsetY: 1 * this.uiFactor })
      }
      .width(174 * this.uiFactor)
      .height(62 * this.uiFactor)
      .position({ x: 236 * this.uiFactor, y: 226 * this.uiFactor })
      .onClick(() => {
        this.engine.sellSelected();
        this.syncUi();
      })
    }
    .width(440 * this.uiFactor)
    .height(310 * this.uiFactor)
    .position({ x: 155 * this.uiFactor, y: 470 * this.uiFactor })
  }

  @Builder
  private buildPauseOverlay() {
    Stack() {
      Rect()
        .width('100%')
        .height('100%')
        .fill('#BB0B1217')
      Stack() {
        Image($rawfile(`${UI_ROOT}/ui/window/level/hint_normal_bg.png`))
          .width(560 * this.uiFactor)
          .height(100 * this.uiFactor)
          .position({ x: 0, y: 20 * this.uiFactor })
        Text('战斗暂停')
          .fontSize(42 * this.uiFactor)
          .fontWeight(FontWeight.Bold)
          .fontColor('#ffffff')
          .position({ x: 280 * this.uiFactor, y: 48 * this.uiFactor })
          .translate({ x: '-50%' })
          .textShadow({ radius: 4 * this.uiFactor, color: '#173048', offsetX: 0, offsetY: 2 * this.uiFactor })
        Stack() {
          Image($rawfile(`${UI_ROOT}/ui/window/upgrade/button_master.png`))
            .width(210 * this.uiFactor)
            .height(66 * this.uiFactor)
          Text('继续战斗')
            .fontSize(26 * this.uiFactor)
            .fontWeight(FontWeight.Bold)
            .fontColor('#ffffff')
        }
        .width(210 * this.uiFactor)
        .height(66 * this.uiFactor)
        .position({ x: 175 * this.uiFactor, y: 150 * this.uiFactor })
        .onClick(() => {
          this.engine.togglePause();
          this.syncUi();
        })
      }
      .width(560 * this.uiFactor)
      .height(240 * this.uiFactor)
      .position({ x: 95 * this.uiFactor, y: 520 * this.uiFactor })
    }
    .width('100%')
    .height('100%')
  }

  /**
   * 原版 `Hint/Result/Pass` 与 `Hint/Result/Fail` 的纯动画覆盖层。
   *
   * 坐标来源：`entrance.prefab` 反序列化（见 `plans/战斗与结算界面复刻计划.md` §3.7 / §3.8）。
   * 原版设计分辨率 750×1334、左下角原点，Rect 为 `(x, y, w, h)`；
   * 这里的 `top = 1334 - y - h`，`left` 直接取 `x`（`Pass` 子树不要做 pivot 平移修正）。
   *
   * 原版**没有**星星 / 奖励列表 / 下一关按钮：
   * 通关播完 1.3833s 自动进下一关，失败播完 1.0333s 后隔 2s 自动重开本关。
   */
  @Builder
  private buildResultOverlay() {
    Stack() {
      Rect()
        .width('100%')
        .height('100%')
        .fill('#66000000')

      Stack() {
        // 层级顺序对齐原版：羽翼 → 旗帜 → 底框 → 标题。
        // ArkUI 里后声明的在上层，底框必须压住旗羽内缘，否则横幅会被羽翼割断。

        // 左右羽翼：从贴近横幅向两侧张开
        Image($rawfile(this.resultArt('wing')))
          .width(this.resultLayout().wingL.w * this.uiFactor)
          .height(this.resultLayout().wingL.h * this.uiFactor)
          .position({
            x: (this.resultLayout().wingL.x - this.resultAnim.wing) * this.uiFactor,
            y: this.resultLayout().wingL.y * this.uiFactor,
          })
          .scale({ x: -1, y: 1 })
          .opacity(this.resultAnim.alpha)
        Image($rawfile(this.resultArt('wing')))
          .width(this.resultLayout().wingR.w * this.uiFactor)
          .height(this.resultLayout().wingR.h * this.uiFactor)
          .position({
            x: (this.resultLayout().wingR.x + this.resultAnim.wing) * this.uiFactor,
            y: this.resultLayout().wingR.y * this.uiFactor,
          })
          .opacity(this.resultAnim.alpha)

        // 左右旗帜：先展开再下坠
        Image($rawfile(this.resultArt('flag')))
          .width(this.resultLayout().flagL.w * this.uiFactor)
          .height(this.resultLayout().flagL.h * this.uiFactor)
          .position({
            x: (this.resultLayout().flagL.x - this.resultAnim.flag) * this.uiFactor,
            y: (this.resultLayout().flagL.y + this.resultAnim.flagDrop) * this.uiFactor,
          })
          .scale({ x: -1, y: 1 })
          .opacity(this.resultAnim.alpha * this.resultAnim.flagAlpha)
        Image($rawfile(this.resultArt('flag')))
          .width(this.resultLayout().flagR.w * this.uiFactor)
          .height(this.resultLayout().flagR.h * this.uiFactor)
          .position({
            x: (this.resultLayout().flagR.x + this.resultAnim.flag) * this.uiFactor,
            y: (this.resultLayout().flagR.y + this.resultAnim.flagDrop) * this.uiFactor,
          })
          .opacity(this.resultAnim.alpha * this.resultAnim.flagAlpha)

        // BG：金色顶边 + 紫色波浪横幅，scale 0.7→1.0
        Image($rawfile(this.resultArt('bg')))
          .width(this.resultLayout().bg.w * this.uiFactor)
          .height(this.resultLayout().bg.h * this.uiFactor)
          .position({
            x: this.resultLayout().bg.x * this.uiFactor,
            y: this.resultLayout().bg.y * this.uiFactor,
          })
          .scale({ x: this.resultAnim.bg, y: this.resultAnim.bg })
          .opacity(this.resultAnim.alpha)

        // 标题：通关从 3.0 缩回 0.7，失败从 0.6 放大到 1.0
        Image($rawfile(this.resultArt('title')))
          .width(this.resultLayout().title.w * this.uiFactor)
          .height(this.resultLayout().title.h * this.uiFactor)
          .position({
            x: this.resultLayout().title.x * this.uiFactor,
            y: this.resultLayout().title.y * this.uiFactor,
          })
          .scale({ x: this.resultAnim.title, y: this.resultAnim.title })
          .opacity(this.resultAnim.alpha)
      }
      .width(UI_WIDTH * this.uiFactor)
      .height(UI_HEIGHT * this.uiFactor)
      .opacity(this.resultAnim.rootAlpha)
      .hitTestBehavior(HitTestMode.None)
    }
    .width('100%')
    .height('100%')
    .onClick(() => {
      // 原版没有按钮；点击只用来跳过余下动画，不会改变结算结果。
      this.skipResultAnimation();
    })
  }

  private mergeSelectedTower(): void {
    const selected = this.engine.selectedTower;
    const target = selected ? this.engine.findMergeTarget(selected.slotId) : undefined;
    if (selected && target) {
      this.engine.moveOrMerge(selected.slotId, target.slotId);
      this.syncUi();
    }
  }

  private selectedTowerDefinition(): TowerDefinition | undefined {
    const selected = this.engine.selectedTower;
    return selected ? this.towerDefinitions.find((item) => item.id === selected.definitionId) : undefined;
  }

  private selectedTowerAsset(): string {
    const definition = this.selectedTowerDefinition();
    return definition ? definition.asset : this.towerDefinitions[0].asset;
  }

  private selectedTowerDamage(): string {
    const definition = this.selectedTowerDefinition();
    if (!definition) {
      return '';
    }
    let damage = definition.damage;
    for (let index = 0; index < this.selectedTowerLevel - 1; index++) {
      damage += definition.damageGrowth[index] ?? 0;
    }
    return `伤害 ${Math.round(damage)}`;
  }

  private selectedSellValue(): number {
    const selected = this.engine.selectedTower;
    return selected ? this.engine.getSellValue() : 0;
  }

  private getSkillProgress(skill: SkillDefinition): number {
    if (!this.isSkillUnlocked(skill)) {
      return 0;
    }
    return Math.max(0, Math.min(1, this.skillEnergy / MAX_SKILL_ENERGY));
  }

  private resultArt(name: string): string {
    const prefix = this.phase === 'victory' ? 'hint_pass' : 'hint_fail';
    return `${UI_ROOT}/ui/window/level/${prefix}_${name}.png`;
  }

  /**
   * 结算横幅节点在 750×1334 画布上的位置（LEFT-TOP 原点，单位与设计稿一致）。
   *
   * | 节点 | 通关 Pass | 失败 Fail |
   * |---|---|---|
   * | BG    | 184, 414, 382×156 | 191.5, 379, 367×164 |
   * | Title | 190.5, 436.5, 369×123 | 186.5, 409, 377×128 |
   * | Flag L/R | 136.5 / 486.5, 407, 127×110 | 112.5 / 514.5, 387.5, 123×107 |
   * | WIng L/R | 114.5 / 516.5, 442.5, 119×107 | 115 / 515, 419.5, 120×107 |
   */
  private resultLayout(): ResultLayout {
    return this.phase === 'victory' ? RESULT_LAYOUT_PASS : RESULT_LAYOUT_FAIL;
  }

  /** 动画关键帧时间点（秒），与原版 DOTween 序列一一对应。 */
  private resultTimeline(): ResultTimeline {
    return this.phase === 'victory' ? RESULT_TIMELINE_PASS : RESULT_TIMELINE_FAIL;
  }

  private startResultAnimation(): void {
    this.resultStart = Date.now();
    this.resultAnim = RESULT_ANIM_START;
    this.stopResultDriver();
    // 约 30fps 驱动：结算曲线只有 1~2s，无需 60fps。
    this.resultDriver = setInterval(() => this.tickResultAnimation(), 33);
  }

  private stopResultDriver(): void {
    if (this.resultDriver !== 0) {
      clearInterval(this.resultDriver);
      this.resultDriver = 0;
    }
  }

  private tickResultAnimation(): void {
    const phase = this.phase;
    if (phase !== 'victory' && phase !== 'defeat') {
      this.stopResultDriver();
      this.resultHandled = false;
      return;
    }
    const elapsed = (Date.now() - this.resultStart) / 1000;
    this.resultAnim = this.sampleResultAnimation(elapsed, this.resultTimeline());
    if (elapsed >= this.resultTimeline().duration) {
      this.finishResultAnimation();
    }
  }

  private skipResultAnimation(): void {
    this.resultAnim = this.sampleResultAnimation(this.resultTimeline().duration, this.resultTimeline());
    this.finishResultAnimation();
  }

  /** 曲线播完后的原版行为：通关进下一关，失败重开本关。 */
  private finishResultAnimation(): void {
    this.stopResultDriver();
    if (this.resultAdvanced) {
      return;
    }
    this.resultAdvanced = true;
    if (this.phase === 'victory') {
      this.advanceToNextLevel();
    } else if (this.phase === 'defeat') {
      // 原版通关失败后停顿 2s 再重开本关（`LuaTimer.Add(2000, restart)`）。
      this.resultRestartTimer = setTimeout(() => {
        this.resultRestartTimer = 0;
        if (!this.disposed && this.phase === 'defeat') {
          this.restartBattle();
        }
      }, RESULT_RESTART_DELAY_MS);
    }
  }

  /** 原版通关后直接进入下一关；到最后一关则返回关卡选择。 */
  private advanceToNextLevel(): void {
    const current = this.level.originalLevelId ?? 0;
    const next = levels.find((item: LevelDefinition) => (item.originalLevelId ?? 0) === current + 1);
    if (!next) {
      router.back();
      return;
    }
    this.profile.unlockedLevel = Math.max(this.profile.unlockedLevel, current + 2);
    router.replaceUrl({ url: 'pages/Battle', params: { levelId: next.id } });
  }

  /**
   * 按秒采样结算动画，返回各节点的实时缩放/透明度/位移。
   * 具体曲线在模块级 `sampleResultAnimation`，方便 `test/` 直接对关键帧回归。
   */
  private sampleResultAnimation(elapsed: number, timeline: ResultTimeline): ResultAnimation {
    return sampleResultAnimation(elapsed, timeline);
  }

  private updateLayout(): void {
    const info = display.getDefaultDisplaySync();
    this.uiFactor = uiScale(info.width, info.height, info.densityPixels);
    this.left = (info.width / info.densityPixels - UI_WIDTH * this.uiFactor) / 2;
    this.top = (info.height / info.densityPixels - UI_HEIGHT * this.uiFactor) / 2;
  }

  private onBattleTouch(event?: TouchEvent): void {
    if (!event || event.touches.length === 0 || !this.renderer) {
      return;
    }
    const touch = event.touches[0];
    const point = this.renderer.toWorld(touch.x, touch.y);
    if (event.type === TouchType.Move && this.dragging) {
      this.engine.updateDrag(point.x, point.y);
      return;
    }
    if (event.type === TouchType.Up && this.dragging) {
      this.engine.endDrag(this.findNearestSlot(point));
      this.dragging = false;
      this.syncUi();
      return;
    }
    if (event.type !== TouchType.Down) {
      return;
    }
    const slotId = this.findNearestSlot(point);
    if (slotId.length === 0) {
      return;
    }
    const existing = this.engine.getTowerAt(slotId);
    if (existing && this.engine.selectedSlotId.length > 0 && this.engine.selectedSlotId !== slotId) {
      this.engine.tapSlot(slotId);
      this.syncUi();
      return;
    }
    if (existing && this.engine.beginDrag(slotId, point.x, point.y)) {
      this.dragging = true;
      return;
    }
    this.engine.tapSlot(slotId);
    this.syncUi();
  }

  private findNearestSlot(point: Point): string {
    let nearestId = '';
    let nearestDistance = 52;
    for (const slot of this.level.slots) {
      const distance = Math.hypot(slot.x - point.x, slot.y - point.y);
      if (distance <= nearestDistance) {
        nearestId = slot.id;
        nearestDistance = distance;
      }
    }
    return nearestId;
  }

  private startLoop(): void {
    if (this.loopRunning || this.disposed) {
      return;
    }
    this.loopRunning = true;
    this.lastTimestamp = 0;
    this.loopId = setInterval(() => this.onFrame(Date.now()), 16);
  }

  private onFrame(timestamp: number): void {
    if (!this.loopRunning) {
      return;
    }
    if (this.lastTimestamp > 0) {
      const deltaSeconds = (timestamp - this.lastTimestamp) / 1000;
      this.engine.update(deltaSeconds);
      this.renderer?.updateHeroAnimation(deltaSeconds, this.engine.phase, this.engine.speed);
      this.renderer?.updateTowerAnimations(
        deltaSeconds,
        this.engine.phase,
        this.engine.speed,
        this.engine,
      );
    }
    this.lastTimestamp = timestamp;
    this.renderer?.draw(this.engine);
    this.syncUi();
  }

  private isSkillUnlocked(skill: SkillDefinition): boolean {
    return (this.level.originalLevelId ?? 0) >= (skill.unlockLevel ?? 0);
  }

  private getSkillStatus(skill: SkillDefinition): string {
    if (!this.isSkillUnlocked(skill)) {
      return `${skill.unlockLevel ?? 0}关解锁`;
    }
    const cooldown = this.getSkillCooldown(skill.id);
    if (cooldown > 0) {
      return `${Math.ceil(cooldown)}s`;
    }
    return `能量 ${Math.floor(this.skillEnergy / (MAX_SKILL_ENERGY / 100))}%`;
  }

  private getSkillCooldown(skillId: string): number {
    const state = this.engine.skillStates.find((item) => item.definitionId === skillId);
    return state ? state.cooldownRemaining : 0;
  }

  private syncUi(): void {
    this.gold = this.engine.gold;
    this.lives = this.engine.lives;
    this.wave = this.engine.currentWaveNumber;
    this.phase = this.engine.phase;
    this.speed = this.engine.speed;
    this.selectedSlotId = this.engine.selectedSlotId;
    this.selectedBuildId = this.engine.selectedBuildId;
    this.skillEnergy = this.engine.skillEnergy;
    const selected = this.engine.selectedTower;
    if (selected) {
      const definition = this.towerDefinitions.find((item) => item.id === selected.definitionId);
      this.selectedTowerName = definition ? definition.name : '';
      this.selectedTowerLevel = selected.level;
      this.mergeReady = this.engine.findMergeTarget(selected.slotId) !== undefined;
    } else {
      this.selectedTowerName = '';
      this.selectedTowerLevel = 0;
      this.mergeReady = false;
    }
    this.handleResult();
  }

  private createEngine(startingCoins?: number): GameEngine {
    return new GameEngine(
      this.level,
      this.towerDefinitions,
      this.enemyDefinitions,
      this.skills,
      (event: BattleEvent) => this.handleBattleEvent(event),
      this.hero,
      startingCoins,
    );
  }

  private restartBattle(): void {
    this.stopResultDriver();
    if (this.resultRestartTimer !== 0) {
      clearTimeout(this.resultRestartTimer);
      this.resultRestartTimer = 0;
    }
    this.engine = this.createEngine(this.level.startingCoins);
    this.resultHandled = false;
    this.resultAdvanced = false;
    this.resultAnim = RESULT_ANIM_START;
    this.dragging = false;
    this.lastTimestamp = 0;
    this.renderer?.resetHeroAnimation();
    this.renderer?.resetTowerAnimations();
    this.syncUi();
    this.renderer?.draw(this.engine);
  }

  private handleBattleEvent(event: BattleEvent): void {
    this.audio.play(event.kind);
    if (event.kind === 'kill' || event.kind === 'sell') {
      this.persistCoins();
    }
  }

  private persistCoins(): void {
    const store = this.store;
    if (!store) {
      return;
    }
    store.saveCoins(this.engine.gold).catch((error: BusinessError) => {
      console.warn(`Unable to save coins: ${error.code}`);
    });
  }

  private handleResult(): void {
    if (this.resultHandled || (this.phase !== 'victory' && this.phase !== 'defeat')) {
      return;
    }
    this.resultHandled = true;
    this.resultAdvanced = false;
    // 原版结算就是一段动画：立刻起播，播完自动进下一关 / 重开本关。
    this.startResultAnimation();
    const store = this.store;
    if (!store) {
      return;
    }
    const profile = store.load();
    profile.coins = this.gold;
    if (this.phase === 'victory') {
      // 星级仍按原版规则记账（满命 3 星 / 存活 2 星），只是不再画在结算界面上。
      const stars = this.lives >= this.level.startLives ? 3 : this.lives > 0 ? 2 : 1;
      profile.recordVictory(this.level.id, stars, this.lives, this.gold);
    }
    store.save(profile).catch((error: BusinessError) => {
      console.warn(`Unable to save battle result: ${error.code}`);
    });
  }
}
