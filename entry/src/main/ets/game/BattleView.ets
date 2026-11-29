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
import { levels, chapters } from './content';
import { BattleRenderer } from './renderer';
import {
  BOSS_WARNING_DURATION,
  BossBannerAnimation,
  clamp01,
  easeOutCubic,
  ENEMY_HINT_HIDDEN_X,
  ENEMY_HINT_TOTAL_SECONDS,
  sampleBossBanner,
  sampleBossWarning,
  sampleEnemyHint,
} from './battleTimelines';
import {
  TOWER_BOOK_BACK,
  TOWER_BOOK_GEAR_PILL,
  TOWER_BOOK_GEM_PILL,
  towerBookGroupHeight,
  TOWER_BOOK_LAYOUT,
  UiRect,
  UI_HEIGHT,
  UI_ROOT,
  UI_WIDTH,
  formatCoins,
  towerBookCardRect,
} from '../ui/uiLayout';
import {
  TRAY_CAPACITY,
  TRAY_PAD_HEIGHT,
  TRAY_PAD_WIDTH,
  trayPadAt,
} from '../ui/trayLayout';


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
/** 炮塔槽栏中的一个格子。 */
export interface BuildTrayEntry {
  index: number;
  /** 槽栏里这张卡的 id；空格子为空串。 */
  cardId: string;
  towerId: string;
  asset: string;
  level: number;
}

/** 顶栏章节进度条上的一个关卡节点。 */
export interface TopLevelNode {
  levelNumber: number;
  /** 节点中心 x（设计稿坐标）。 */
  centerX: number;
  art: string;
  artWidth: number;
  artHeight: number;
  current: boolean;
  passed: boolean;
  /** Boss 关用自带橙色/红色齿轮图标，不叠 blue 高亮圈、不画数字。 */
  isBoss: boolean;
  showNumber: boolean;
  unlocked: boolean;
}

/** 顶栏关卡圆点间距（设计稿像素）。原版 0.12.30 实测：节点中心 180/280/380/480/580。 */
const TOP_LEVEL_SPACING = 100;
/** 顶栏当前关节点中心 x（0.12.30 截图实测，当前关固定在中槽 380）。 */
const TOP_LEVEL_CENTER_X = 380;
/** 节点容器高 96，令其中心 y=107.5，与 `level_bg.png` 凹槽中心（底板 top 76.5 + 31）重合。 */
const TOP_LEVEL_NODE_TOP = 59.5;
/** 节点容器宽度，定位时按中心锚点回退半个宽度。 */
const TOP_LEVEL_NODE_WIDTH = 120;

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

/** 炮塔槽栏配色：有塔的槽是亮绿菱形，空格子是深绿菱形（取自原版实拍取色）。 */
const TRAY_PAD_FILL: string = '#35a95a';
const TRAY_PAD_STROKE: string = '#2a8f4a';
const TRAY_PAD_INNER_FILL: string = '#45b96a';
const TRAY_PAD_EMPTY_FILL: string = '#134420';
const TRAY_PAD_EMPTY_STROKE: string = '#0e3517';
const TRAY_PAD_EMPTY_INNER_FILL: string = '#15492a';
/** 槽位里塔模型的绘制尺寸与上移量（设计单位）：原版塔高约 89，脚底压在格子中心。 */
const TRAY_TOWER_SIZE: number = 96;
/** 塔位贴图里模型脚底所在的高度比例（与 renderer 的 ENEMY_FOOT_RATIO 同源测法）。 */
const TRAY_TOWER_FOOT_RATIO: number = 0.72;

/** 炮塔图鉴分组，对应原版 upgrade 界面的四个彩色横幅。 */
interface TowerBookGroup {
  series: number;
  name: string;
  color: string;
}
const TOWER_BOOK_GROUPS: TowerBookGroup[] = [
  { series: 1, name: '机枪炮塔', color: '#e08a24' },
  { series: 3, name: '剧毒炮塔', color: '#2e9e3a' },
  { series: 4, name: '冰冻炮塔', color: '#2aa7d8' },
  { series: 2, name: '喷射炮塔', color: '#b83ec8' },
];

/** 每行卡片数，原版为 4 列。 */
const TOWER_BOOK_COLUMNS = 4;

@Component
export struct BattleView {
  @Prop level: LevelDefinition;
  @Prop towerDefinitions: TowerDefinition[];
  @Prop enemyDefinitions: EnemyDefinition[];
  @Prop skills: SkillDefinition[];
  @Prop hero: HeroDefinition;
  @Prop soundEnabled: boolean;
  /** 原版「系统设置 → 伤害数字」，关闭时不画伤害/暴击飘字。 */
  @Prop showDamageNumbers: boolean;
  /** 原版「系统设置 → 高帧率」，开启时战斗循环按 8ms 节拍（约 120Hz）。 */
  @Prop highFrameRate: boolean;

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
  @State showBuildTray: boolean = true;
  @State showTowerBook: boolean = false;
  @State enemyHintBarX: number = ENEMY_HINT_HIDDEN_X;
  @State bossWarningAlpha: number = 0;
  @State bossBannerAnim: BossBannerAnimation = { alpha: 0, scale: 0.8 };
  @State tip: string = '';
  @State uiFactor: number = 1;
  @State designHeight: number = UI_HEIGHT;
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
  private enemyHintStart: number = 0;
  private enemyHintDriver: number = 0;
  private bossWarningStart: number = 0;
  private bossWarningDriver: number = 0;
  private tipTimer: number = 0;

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
    this.stopEnemyHint();
    this.stopBossWarning();
    if (this.tipTimer !== 0) {
      clearTimeout(this.tipTimer);
      this.tipTimer = 0;
    }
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
    // Canvas 绘制的浮动层素材：等级角标、暴击星爆、升级星级（renderer 没有 $rawfile 能力）。
    paths.push(`${UI_ROOT}/ui/window/entrance/tower_lv_bg.png`);
    paths.push(`${UI_ROOT}/ui/window/entrance/critical.png`);
    paths.push(`${UI_ROOT}/ui/window/upgrade/card_star.png`);
    // P4 弹窗 / 预警素材（Image 组件可直接 $rawfile，这里预加载避免首帧空白）。
    paths.push(`${UI_ROOT}/ui/window/entrance/boss_warning.png`);
    paths.push(`${UI_ROOT}/ui/window/level/hint_boss_banner.png`);
    paths.push(`${UI_ROOT}/ui/window/level/hint_boss_head.png`);
    paths.push(`${UI_ROOT}/ui/window/level/hint_boss_title.png`);
    paths.push(`${UI_ROOT}/ui/window/level/hint_boss_wing_top.png`);
    paths.push(`${UI_ROOT}/ui/window/level/hint_boss_wing_middle.png`);
    paths.push(`${UI_ROOT}/ui/window/level/hint_boss_wing_bottom.png`);
    paths.push(`${UI_ROOT}/ui/window/entrance/hint_enemy_bar.png`);
    paths.push(`${UI_ROOT}/ui/window/entrance/hint_enemy_icon.png`);
    paths.push(`${UI_ROOT}/ui/window/entrance/hint_enemy_warn.png`);
    paths.push(`${UI_ROOT}/ui/window/upgrade/button_master.png`);
    paths.push(`${UI_ROOT}/ui/window/upgrade/button_actived.png`);
    // 背景地图单独按 1920 宽解码：4K 原图直接解码成 RGBA 要 33MB，真机上会被系统回收，
    // 表现为战斗进行中背景整块突然消失；其余素材尺寸小，保持原样解码。
    const backgroundPaths: string[] = [this.level.backgroundAsset];
    await this.assets?.load(backgroundPaths.filter((path) => path.length > 0), 1920);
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
            this.renderer.draw(this.engine, this.showDamageNumbers);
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
        this.buildBottomBar();
        if (this.showBuildTray) {
          this.buildBuildTray();
        }
        if (this.selectedSlotId.length > 0 && !this.dragging) {
          this.buildTowerPanel();
        }
        if (this.phase === 'paused') {
          this.buildPauseOverlay();
        }
        if (this.showTowerBook) {
          this.buildTowerBook();
        }
        if (this.phase === 'running' || this.phase === 'preparation') {
          this.buildEnemyHint();
        }
        this.buildBossBanner();
        this.buildBossWarning();
        if (this.phase === 'victory' || this.phase === 'defeat') {
          this.buildResultOverlay();
        }
        if (this.tip.length > 0) {
          Stack() {
            Rect()
              .width('100%')
              .height('100%')
              .fill('#00000000')
            Text(this.tip)
              .fontSize(24 * this.uiFactor)
              .fontWeight(FontWeight.Bold)
              .fontColor('#ffffff')
              .padding({
                left: 24 * this.uiFactor,
                right: 24 * this.uiFactor,
                top: 12 * this.uiFactor,
                bottom: 12 * this.uiFactor,
              })
              .backgroundColor('#CC1B2430')
              .borderRadius(10 * this.uiFactor)
          }
          .width(UI_WIDTH * this.uiFactor)
          .height(this.designHeight * this.uiFactor)
          .alignContent(Alignment.Center)
          .hitTestBehavior(HitTestMode.None)
        }
      }
      .width(UI_WIDTH * this.uiFactor)
      .height(this.designHeight * this.uiFactor)
      .position({ x: this.left, y: this.top })
      .hitTestBehavior(HitTestMode.Transparent)
    }
    .width('100%')
    .height('100%')
  }

  /**
   * 原版战斗顶栏（`entrance.prefab` 的 `Top/*`）。
   *
   * 结构：世界按钮 + 英雄头像 + **章节进度条**（关卡圆点链 + 当前关卡高亮 + Boss 图标）
   *      + 破甲进度条 + 技能按钮 + 更多按钮。
   *
   * 顶栏 Rect（750×1334，左下角原点 → 这里用 LEFT-TOP，top = 1334 - y - h）：
   * | 节点 | Rect |
   * |---|---|
   * | Level/Bg | 56.5, 198, 551×96 |
   * | Level/Node/current | 282, 200, 100×88 |
   * | Level/Node/bg/Normal | 299.5, 113, 65×66 |
   * | Level/Node/Boss/Normal | 273.5, 93.2, 117×110 |
   * | World | 4.5, 81, 136×130 |
   * | Hero | 140.5, 149.4, 97×108 |
   * | Skill | 580.5, 126, 109×114 |
   * | More | 588, 139, 94×88 |
   */
  @Builder
  private buildTopBar() {
    Stack() {
      // 章节进度条底板（0.12.30 实测 top 76.5，凹槽中心 107.5）
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/level_bg.png`))
        .width(551 * this.uiFactor)
        .height(96 * this.uiFactor)
        .position({ x: 56.5 * this.uiFactor, y: 76.5 * this.uiFactor })

      // 凹槽里的黄色进度：固定从中槽左侧填到当前关节点
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/level_bg_passed.png`))
        .width(210 * this.uiFactor)
        .height(20 * this.uiFactor)
        .position({ x: 161.8 * this.uiFactor, y: 98.5 * this.uiFactor })

      // 关卡圆点链：当前关 ±2 关（原版截图共 5 个），Boss 关用 Boss 图标
      ForEach(this.topLevelNodes(), (node: TopLevelNode, index: number) => {
        Stack() {
          Image($rawfile(`${UI_ROOT}/ui/window/entrance/${node.art}`))
            .width(node.artWidth * this.uiFactor)
            .height(node.artHeight * this.uiFactor)
          // 原版当前 Boss 关直接显示橙/红齿轮，不再叠蓝色高亮圈。
          if (node.current && !node.isBoss) {
            Image($rawfile(`${UI_ROOT}/ui/window/entrance/level_current.png`))
              .width(100 * this.uiFactor)
              .height(88 * this.uiFactor)
          }
          if (node.showNumber) {
            Text(`${node.levelNumber}`)
              .fontSize((node.current ? 46 : 40) * this.uiFactor)
              .fontWeight(FontWeight.Bold)
              .fontColor('#ffffff')
              .textShadow({ radius: 3 * this.uiFactor, color: '#3b2a10', offsetX: 0, offsetY: 2 * this.uiFactor })
          }
        }
        .width(TOP_LEVEL_NODE_WIDTH * this.uiFactor)
        .height(96 * this.uiFactor)
        .position({
          x: (node.centerX - TOP_LEVEL_NODE_WIDTH / 2) * this.uiFactor,
          y: TOP_LEVEL_NODE_TOP * this.uiFactor,
        })
        .onClick(() => this.onTopLevelTap(node))
      }, (node: TopLevelNode) => `top_level_${node.levelNumber}`)

      // 下一关是 Boss 时，中槽下方显示挑战 BOSS（原版战斗中同样常驻）
      if (this.showFightBossButton()) {
        Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_fight_boss.png`))
          .width(224 * this.uiFactor)
          .height(80 * this.uiFactor)
          .position({ x: 374 * this.uiFactor, y: 135 * this.uiFactor })
          .onClick(() => this.showTip('战斗中无法切换关卡'))
      }

      // 世界 + 雷达 + 文字 + 机械臂
      Stack() {
        Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_world.png`))
          .width(136 * this.uiFactor)
          .height(130 * this.uiFactor)
        Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_world_radar.png`))
          .width(113 * this.uiFactor)
          .height(113 * this.uiFactor)
          .position({ x: 5.5 * this.uiFactor, y: 10.5 * this.uiFactor })
      }
      .width(136 * this.uiFactor)
      .height(130 * this.uiFactor)
      .position({ x: 9 * this.uiFactor, y: 64.5 * this.uiFactor })
      .onClick(() => router.back())

      Text('世界')
        .width(64 * this.uiFactor)
        .height(30 * this.uiFactor)
        .textAlign(TextAlign.Center)
        .fontSize(22 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor('#ffffff')
        .textShadow({ radius: 4 * this.uiFactor, color: '#24445b', offsetX: 0, offsetY: 2 * this.uiFactor })
        .position({ x: 43 * this.uiFactor, y: 148 * this.uiFactor })
        .hitTestBehavior(HitTestMode.None)

      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_tech_arm.png`))
        .width(67 * this.uiFactor)
        .height(124 * this.uiFactor)
        .position({ x: 12.3 * this.uiFactor, y: 152.1 * this.uiFactor })
        .hitTestBehavior(HitTestMode.None)

      Stack() {
        Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_tech.png`))
          .width(99 * this.uiFactor)
          .height(99 * this.uiFactor)
        Text('科技')
          .width(64 * this.uiFactor)
          .height(30 * this.uiFactor)
          .textAlign(TextAlign.Center)
          .fontSize(22 * this.uiFactor)
          .fontWeight(FontWeight.Bold)
          .fontColor('#ffffff')
          .textShadow({ radius: 4 * this.uiFactor, color: '#24445b', offsetX: 0, offsetY: 2 * this.uiFactor })
          .position({ x: 10.9 * this.uiFactor, y: 56 * this.uiFactor })
      }
      .width(99 * this.uiFactor)
      .height(99 * this.uiFactor)
      .position({ x: 12.5 * this.uiFactor, y: 229.4 * this.uiFactor })
      .onClick(() => this.showTip('科技树将在后续版本接入'))

      // 技能按钮（未解锁时下方显示「61关解锁」）
      Stack() {
        Image($rawfile(`${UI_ROOT}/ui/window/skill/skill_button_bg_new.png`))
          .width(109 * this.uiFactor)
          .height(114 * this.uiFactor)
        Image($rawfile(this.skills.length > 0
          ? this.skills[0].asset
          : 'game_assets/skills/skill_lightning_icon.png'))
          .width(78 * this.uiFactor)
          .height(78 * this.uiFactor)
          .objectFit(ImageFit.Contain)
        Text('61关解锁')
          .width(109 * this.uiFactor)
          .height(26 * this.uiFactor)
          .textAlign(TextAlign.Center)
          .fontSize(18 * this.uiFactor)
          .fontWeight(FontWeight.Bold)
          .fontColor('#6be22f')
          .textShadow({ radius: 3 * this.uiFactor, color: '#173048', offsetX: 0, offsetY: 2 * this.uiFactor })
          .position({ x: 0, y: 119 * this.uiFactor })
      }
      .width(109 * this.uiFactor)
      .height(114 * this.uiFactor)
      .position({ x: 580.5 * this.uiFactor, y: 126 * this.uiFactor })
      .onClick(() => this.castFirstSkill())

      // 更多按钮
      Stack() {
        Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_more.png`))
          .width(94 * this.uiFactor)
          .height(89 * this.uiFactor)
        Text('更多')
          .width(94 * this.uiFactor)
          .height(30 * this.uiFactor)
          .textAlign(TextAlign.Center)
          .fontSize(24 * this.uiFactor)
          .fontWeight(FontWeight.Bold)
          .fontColor('#ffffff')
          .textShadow({ radius: 4 * this.uiFactor, color: '#24445b', offsetX: 0, offsetY: 2 * this.uiFactor })
          .position({ x: 0, y: 88 * this.uiFactor })
      }
      .width(94 * this.uiFactor)
      .height(89 * this.uiFactor)
      .position({ x: 638 * this.uiFactor, y: 60 * this.uiFactor })
      .onClick(() => this.togglePause())
    }
    .width(UI_WIDTH * this.uiFactor)
    .height(300 * this.uiFactor)
    .position({ x: 0, y: 0 })
    .hitTestBehavior(HitTestMode.None)
  }

  /**
   * 顶栏关卡圆点链。
   *
   * 底板 `level_bg.png`（551×96，全局 x=56.5~607.5）中间是一条**水平凹槽**
   * （局部 x=110~530），关卡节点就嵌在这条槽上。
   * 当前关固定在原版的 x=332（`Level/Node/current` 中心），其余节点左右等距排布。
   */
  private topLevelNodes(): TopLevelNode[] {
    const current = this.level.originalLevelId ?? 1;
    const nodes: TopLevelNode[] = [];
    const start = Math.max(1, current - 2);
    const end = current + 2;
    const total = end - start + 1;
    const spacing = TOP_LEVEL_SPACING;
    // 当前关在第 (current - start) 位，中心固定 332。
    const currentIndex = current - start;
    const firstCenter = TOP_LEVEL_CENTER_X - currentIndex * spacing;
    for (let level = start; level <= end; level++) {
      const definition = levels.find((item: LevelDefinition) => (item.originalLevelId ?? 0) === level);
      const isBoss = definition ? definition.bossLevel === true : false;
      const isEndBoss = isBoss && level === this.currentChapterEndLevel();
      const passed = level < current;
      nodes.push({
        levelNumber: level,
        centerX: firstCenter + (level - start) * spacing,
        art: isEndBoss
          ? 'level_end_boss.png'
          : isBoss
            ? 'level_normal_boss.png'
            : 'level.png',
        artWidth: isEndBoss ? 89 : isBoss ? 85 : 65,
        artHeight: isEndBoss ? 84.5 : isBoss ? 84 : 66,
        current: level === current,
        passed: passed,
        isBoss: isBoss,
        // Boss 图标中央是橙色齿轮（自带立体宝箱），再画数字会盖住图案。
        showNumber: !passed && !isBoss,
        unlocked: level <= this.profile.unlockedLevel,
      });
    }
    return nodes;
  }

  private currentChapterEndLevel(): number {
    const chapter = this.level.chapter ?? 1;
    const summary = chapters.find((item) => item.id === chapter);
    return summary ? summary.endLevel : this.level.originalLevelId ?? 1;
  }

  /** 下一关是 Boss 时顶栏显示「挑战BOSS」。 */
  private showFightBossButton(): boolean {
    const current = this.level.originalLevelId ?? 1;
    const next = levels.find((item: LevelDefinition) => (item.originalLevelId ?? 0) === current + 1);
    return next !== undefined && next.bossLevel === true;
  }

  private onTopLevelTap(node: TopLevelNode): void {
    if (node.current || !node.unlocked) {
      return;
    }
    const target = levels.find((item: LevelDefinition) => (item.originalLevelId ?? 0) === node.levelNumber);
    if (target) {
      router.replaceUrl({ url: 'pages/Battle', params: { levelId: target.id } });
    }
  }

  private castFirstSkill(): void {
    const skill = this.skills[0];
    if (!skill) {
      return;
    }
    this.engine.castSkill(skill.id);
    this.syncUi();
  }

  /**
   * 原版战斗底栏（`entrance.prefab` 的 `Bottom/Menu/*`）。
   *
   * Rect（750×1334，左下原点 → LEFT-TOP，top = 1334 - y - h）：
   * | 节点 | Rect | 贴图 |
   * |---|---|---|
   * | Menu/BG | 25.5, 1185, 703×139 | `bottom_menu_bg.png` |
   * | Upgrade | 12, 1161.5, 126×136 | `button_upgrade.png` |
   * | Fury | 134, 1218, 154×101 | `button_furry.png` |
   * | Construct | 251, 1211, 248×87 | `button_construct.png` |
   * | Coins | 253, 1147, 244×59 | `coin_bg.png` |
   * | Turbo | 462.5, 1218, 153×101 | `button_turbo.png` |
   * | Shop | 612, 1161.5, 126×136 | `button_shop.png` |
   */
  @Builder
  private buildBottomBar() {
    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/bottom_menu_bg.png`))
        .width(703 * this.uiFactor)
        .height(139 * this.uiFactor)
        .position({ x: 25.5 * this.uiFactor, y: (1185 + this.bottomOffset()) * this.uiFactor })

      // 炮塔（建造）
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_upgrade_1.png`))
        .width(126 * this.uiFactor)
        .height(136 * this.uiFactor)
        .position({ x: 12 * this.uiFactor, y: (1161.5 + this.bottomOffset()) * this.uiFactor })
        .onClick(() => this.toggleTowerBook())

      // 狂暴
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_furry.png`))
        .width(154 * this.uiFactor)
        .height(101 * this.uiFactor)
        .position({ x: 134 * this.uiFactor, y: (1218 + this.bottomOffset()) * this.uiFactor })
        .onClick(() => this.castFury())

      // 中央建造按钮 + 等级 + 金币
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_construct.png`))
        .width(248 * this.uiFactor)
        .height(87 * this.uiFactor)
        .position({ x: 251 * this.uiFactor, y: (1211 + this.bottomOffset()) * this.uiFactor })
        .onClick(() => this.createTowerCard())

      Stack() {
        Image($rawfile(`${UI_ROOT}/ui/window/entrance/coin_bg.png`))
          .width(244 * this.uiFactor)
          .height(59 * this.uiFactor)
        Image($rawfile(`${UI_ROOT}/ui/window/entrance/icon_coin.png`))
          .width(45 * this.uiFactor)
          .height(45 * this.uiFactor)
          .position({ x: 29.5 * this.uiFactor, y: 4 * this.uiFactor })
        Text(formatCoins(this.gold))
          .width(115 * this.uiFactor)
          .height(30 * this.uiFactor)
          .textAlign(TextAlign.Center)
          .fontSize(30 * this.uiFactor)
          .fontWeight(FontWeight.Bold)
          .fontColor('#fff6cf')
          .position({ x: 64.5 * this.uiFactor, y: 8.5 * this.uiFactor })
          .textShadow({ radius: 2 * this.uiFactor, color: '#5a3a00', offsetX: 0, offsetY: 1 * this.uiFactor })
      }
      .width(244 * this.uiFactor)
      .height(59 * this.uiFactor)
      .position({ x: 253 * this.uiFactor, y: (1147 + this.bottomOffset()) * this.uiFactor })
      .hitTestBehavior(HitTestMode.None)

      // 收益×2（原版 Turbo 位置，贴图是紫色金币而非倍速标识）
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_turbo.png`))
        .width(153 * this.uiFactor)
        .height(101 * this.uiFactor)
        .position({ x: 462.5 * this.uiFactor, y: (1218 + this.bottomOffset()) * this.uiFactor })
        .onClick(() => this.toggleSpeed())

      // 商店
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_shop_1.png`))
        .width(126 * this.uiFactor)
        .height(136 * this.uiFactor)
        .position({ x: 612 * this.uiFactor, y: (1161.5 + this.bottomOffset()) * this.uiFactor })
        .onClick(() => this.showTip('商店功能尚未开放'))

      // 构造按钮内的等级与花费
      this.buildBottomLabel('LV.1', 315, 1213.5 + this.bottomOffset(), 120, 26, '#ffffff')
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/icon_coin.png`))
        .width(45 * this.uiFactor)
        .height(45 * this.uiFactor)
        .position({ x: 327.5 * this.uiFactor, y: (1247.6 + this.bottomOffset()) * this.uiFactor })
        .hitTestBehavior(HitTestMode.None)
      this.buildBottomLabel('5', 362.1, 1242.2 + this.bottomOffset(), 65, 40, '#ffffff')

      // 原版底栏贴图只有图标，文字标签与道具倒计时由 prefab 的 Text 节点单独绘制。
      this.buildBottomLabel('炮塔', 12.5, 1268.5 + this.bottomOffset(), 155, 22, '#ffffff')
      this.buildBottomLabel('攻击x2', 169, 1262.5 + this.bottomOffset(), 100, 22, '#ffffff')
      this.buildBottomLabel('收益x2', 481, 1262.5 + this.bottomOffset(), 100, 22, '#ffffff')
      this.buildBottomLabel('商店', 582.5, 1268.5 + this.bottomOffset(), 155, 22, '#ffffff')
      // 双侧道具计时器：原版显示剩余时长，未激活时恒为 00:00:00。
      this.buildBottomLabel('00:00:00', 139, 1192.2 + this.bottomOffset(), 100, 20, '#ffffff')
      this.buildBottomLabel('00:00:00', 511, 1192.5 + this.bottomOffset(), 100, 20, '#ffffff')
    }
    .width(UI_WIDTH * this.uiFactor)
    .height(this.designHeight * this.uiFactor)
    // 内部贴图已用 750×1334 绝对坐标（1185/1218…），Stack 原点必须归零，
    // 否则会再叠加一次 1134 偏移把底栏画到屏幕外。
    .position({ x: 0, y: 0 })
  }

  /** 底栏文字标签：贴图只有图标，Text 节点由代码按原版位置叠加。 */
  @Builder
  private buildBottomLabel(text: string, x: number, y: number, width: number, fontSize: number, color: string) {
    Text(text)
      .fontSize(fontSize * this.uiFactor)
      .fontWeight(FontWeight.Bold)
      .fontColor(color)
      .textShadow({ radius: 2 * this.uiFactor, color: '#141c22', offsetX: 0, offsetY: 1 * this.uiFactor })
      .textAlign(TextAlign.Center)
      .width(width * this.uiFactor)
      .position({ x: x * this.uiFactor, y: y * this.uiFactor })
      .hitTestBehavior(HitTestMode.None)
  }

  private toggleSpeed(): void {
    const next = this.speed === 1 ? 2 : 1;
    this.engine.setSpeed(next);
    this.syncUi();
    this.showTip(`战斗速度 ${next}×`);
  }

  private togglePause(): void {
    if (this.phase === 'running' || this.phase === 'paused') {
      this.engine.togglePause();
      this.syncUi();
    }
  }

  private castFury(): void {
    // 狂暴对应原版的全体攻击技能；没有可用技能时不消耗能量。
    const skill = this.skills.find((item: SkillDefinition) => item.kind === 'damage');
    if (skill) {
      this.engine.castSkill(skill.id);
      this.syncUi();
    }
  }

  private toggleTowerBook(): void {
    this.showTowerBook = !this.showTowerBook;
    this.syncUi();
  }

  /** 原版 EnemyHint：新波开始时提示条从屏外滑入，停留 3s 后滑出。 */
  private triggerEnemyHint(): void {
    this.stopEnemyHint();
    this.enemyHintStart = Date.now();
    this.enemyHintBarX = ENEMY_HINT_HIDDEN_X;
    this.enemyHintDriver = setInterval(() => this.tickEnemyHint(), 33);
  }

  private tickEnemyHint(): void {
    const elapsed = (Date.now() - this.enemyHintStart) / 1000;
    this.enemyHintBarX = sampleEnemyHint(elapsed);
    if (elapsed >= ENEMY_HINT_TOTAL_SECONDS) {
      this.stopEnemyHint();
    }
  }

  private stopEnemyHint(): void {
    if (this.enemyHintDriver !== 0) {
      clearInterval(this.enemyHintDriver);
      this.enemyHintDriver = 0;
    }
  }

  /** 原版 Boss 预警：两次红闪，总时长 2.2s。 */
  private triggerBossWarning(): void {
    this.stopBossWarning();
    this.bossWarningStart = Date.now();
    this.bossWarningAlpha = 0;
    this.bossBannerAnim = { alpha: 0, scale: 0.8 };
    this.bossWarningDriver = setInterval(() => this.tickBossWarning(), 33);
  }

  private tickBossWarning(): void {
    const elapsed = (Date.now() - this.bossWarningStart) / 1000;
    this.bossWarningAlpha = sampleBossWarning(elapsed);
    this.bossBannerAnim = sampleBossBanner(elapsed);
    if (elapsed >= BOSS_WARNING_DURATION) {
      this.stopBossWarning();
    }
  }

  private stopBossWarning(): void {
    if (this.bossWarningDriver !== 0) {
      clearInterval(this.bossWarningDriver);
      this.bossWarningDriver = 0;
    }
  }

  private towerBookCards(series: number): TowerDefinition[] {
    return this.towerDefinitions.filter((item: TowerDefinition) => item.series === series);
  }


  /** 轻量提示：原版用飘字，这里用居中 Toast 代替。 */
  private showTip(message: string): void {
    if (this.tipTimer !== 0) {
      clearTimeout(this.tipTimer);
    }
    this.tip = message;
    this.tipTimer = setTimeout(() => {
      this.tipTimer = 0;
      if (this.tip === message) {
        this.tip = '';
      }
    }, 1800);
  }

  /**
   * 原版**炮塔槽栏**：底栏上方 5 列 × 3 行的交错菱形格。
   *
   * 几何见 `ui/trayLayout.ts`（从 `preview/original/battle-level12-live.png` 叠加 25 单位网格
   * 量得：菱形 94 × 71、列距 145、第二行右移 67、行中心距底 500/380/259）。
   * 有炮塔的格子是亮绿菱形 + 塔模型 + 白色等级数字，空格子是深绿菱形。
   */
  @Builder
  private buildBuildTray() {
    Stack() {
      ForEach(this.buildTrayEntries(), (entry: BuildTrayEntry, index: number) => {
        this.buildTrayPad(entry)
      }, (entry: BuildTrayEntry) => `tray_${entry.index}`)
    }
    .width(UI_WIDTH * this.uiFactor)
    .height(this.designHeight * this.uiFactor)
    .hitTestBehavior(HitTestMode.Transparent)
  }

  /** 单个菱形槽位（含塔模型、等级角标与选中高亮）。 */
  @Builder
  private buildTrayPad(entry: BuildTrayEntry) {
    Stack() {
      Polygon()
        .width(TRAY_PAD_WIDTH * this.uiFactor)
        .height(TRAY_PAD_HEIGHT * this.uiFactor)
        .points([[TRAY_PAD_WIDTH * this.uiFactor / 2, 0],
          [TRAY_PAD_WIDTH * this.uiFactor, TRAY_PAD_HEIGHT * this.uiFactor / 2],
          [TRAY_PAD_WIDTH * this.uiFactor / 2, TRAY_PAD_HEIGHT * this.uiFactor],
          [0, TRAY_PAD_HEIGHT * this.uiFactor / 2]])
        .fill(entry.towerId.length > 0 ? TRAY_PAD_FILL : TRAY_PAD_EMPTY_FILL)
        .stroke(entry.towerId.length > 0 ? TRAY_PAD_STROKE : TRAY_PAD_EMPTY_STROKE)
        .strokeWidth(2 * this.uiFactor)
      Polygon()
        .width(TRAY_PAD_WIDTH * 0.72 * this.uiFactor)
        .height(TRAY_PAD_HEIGHT * 0.62 * this.uiFactor)
        .points([[TRAY_PAD_WIDTH * this.uiFactor * 0.36, 0],
          [TRAY_PAD_WIDTH * this.uiFactor * 0.72, TRAY_PAD_HEIGHT * this.uiFactor * 0.31],
          [TRAY_PAD_WIDTH * this.uiFactor * 0.36, TRAY_PAD_HEIGHT * this.uiFactor * 0.62],
          [0, TRAY_PAD_HEIGHT * this.uiFactor * 0.31]])
        .fill(entry.towerId.length > 0 ? TRAY_PAD_INNER_FILL : TRAY_PAD_EMPTY_INNER_FILL)
        .strokeWidth(0)
      if (entry.towerId.length > 0) {
        // 用绝对 position 摆放：塔模型的脚底（贴图内容底边在 0.72 高度）落在菱形中心，
        // 等级数字压在菱形下半部。`offset` 受 Stack 对齐语义影响会浮动，实测会悬空。
        Image($rawfile(entry.asset))
          .width(TRAY_TOWER_SIZE * this.uiFactor)
          .height(TRAY_TOWER_SIZE * this.uiFactor)
          .objectFit(ImageFit.Contain)
          .position({
            x: (TRAY_PAD_WIDTH - TRAY_TOWER_SIZE) / 2 * this.uiFactor,
            y: (TRAY_PAD_HEIGHT / 2 - TRAY_TOWER_FOOT_RATIO * TRAY_TOWER_SIZE) * this.uiFactor,
          })
        if (entry.level > 0) {
          Text(`${entry.level}`)
            .fontSize(26 * this.uiFactor)
            .fontWeight(FontWeight.Bold)
            .fontColor('#ffffff')
            .textAlign(TextAlign.Center)
            .width(TRAY_PAD_WIDTH * this.uiFactor)
            .textShadow({ radius: 3 * this.uiFactor, color: '#0d2a12', offsetX: 0, offsetY: 2 * this.uiFactor })
            .position({ x: 0, y: TRAY_PAD_HEIGHT * 0.42 * this.uiFactor })
        }
      }
    }
    .width(TRAY_PAD_WIDTH * this.uiFactor)
    .height(TRAY_PAD_HEIGHT * this.uiFactor)
    .position({
      x: trayPadAt(this.designHeight, entry.index).x * this.uiFactor,
      y: trayPadAt(this.designHeight, entry.index).y * this.uiFactor,
    })
    .gesture(
      PanGesture({ fingers: 1, distance: 4 })
        .onActionStart(() => {
          const origin = trayPadAt(this.designHeight, entry.index);
          this.onCardDragStart(entry, origin.x, origin.y);
        })
        .onActionUpdate((event: GestureEvent) => {
          const origin = trayPadAt(this.designHeight, entry.index);
          this.onCardDragMove(origin.x, origin.y, event.offsetX, event.offsetY);
        })
        .onActionEnd((event: GestureEvent) => {
          const origin = trayPadAt(this.designHeight, entry.index);
          this.onCardDragEnd(origin.x, origin.y, event.offsetX, event.offsetY);
        })
        .onActionCancel(() => {
          this.engine.cancelCardDrag();
          this.syncUi();
        }),
    )
  }

  /**
   * 炮塔槽栏内容：15 格，前 N 格是建塔按钮生成的炮塔卡，其余是深色空格。
   *
   * 卡来自 `engine.cards`（创建时扣金币），拖到地图底座上才变成炮塔。
   */
  private buildTrayEntries(): BuildTrayEntry[] {
    const entries: BuildTrayEntry[] = [];
    const cards = this.engine.cards;
    for (let index = 0; index < TRAY_CAPACITY; index++) {
      const card = index < cards.length ? cards[index] : undefined;
      const definition = card
        ? this.towerDefinitions.find((item) => item.id === card.definitionId)
        : undefined;
      entries.push({
        index: index,
        cardId: card ? card.id : '',
        towerId: definition ? definition.id : '',
        asset: definition ? definition.asset : '',
        level: card ? card.level : 0,
      });
    }
    return entries;
  }

  /** 底栏中间按钮：花金币建一张当前系列的 Lv.1 炮塔卡。 */
  private createTowerCard(): void {
    if (!this.engine.createTowerCard()) {
      const full = this.engine.cards.length >= TRAY_CAPACITY;
      this.showTip(full ? '炮塔槽位已满' : '金币不足，暂时无法建造');
      this.syncUi();
      return;
    }
    this.syncUi();
  }

  /** 拖动槽栏卡：开始。 */
  private onCardDragStart(entry: BuildTrayEntry, padX: number, padY: number): void {
    if (entry.cardId.length === 0 || !this.renderer) {
      return;
    }
    const point = this.renderer.toWorld(
      (padX + TRAY_PAD_WIDTH / 2) * this.uiFactor,
      (padY + TRAY_PAD_HEIGHT / 2) * this.uiFactor,
    );
    if (this.engine.beginCardDrag(entry.cardId, point.x, point.y)) {
      this.syncUi();
    }
  }

  /** 拖动槽栏卡：更新幽灵塔位置。 */
  private onCardDragMove(padX: number, padY: number, offsetX: number, offsetY: number): void {
    if (!this.renderer || !this.engine.cardDrag) {
      return;
    }
    const point = this.renderer.toWorld(
      (padX + TRAY_PAD_WIDTH / 2) * this.uiFactor + offsetX,
      (padY + TRAY_PAD_HEIGHT / 2) * this.uiFactor + offsetY,
    );
    this.engine.updateCardDrag(point.x, point.y);
  }

  /** 拖动槽栏卡：松手后落到最近的底座（≤ 52 关卡单位）。 */
  private onCardDragEnd(padX: number, padY: number, offsetX: number, offsetY: number): void {
    if (!this.renderer || !this.engine.cardDrag) {
      return;
    }
    const point = this.renderer.toWorld(
      (padX + TRAY_PAD_WIDTH / 2) * this.uiFactor + offsetX,
      (padY + TRAY_PAD_HEIGHT / 2) * this.uiFactor + offsetY,
    );
    const slotId = this.findNearestSlot(point);
    const placed = slotId.length > 0 ? this.engine.dropCardAt(slotId) : false;
    if (!placed) {
      this.engine.cancelCardDrag();
      if (slotId.length > 0) {
        this.showTip('只有同类型同等级的炮塔才能合并');
      }
    }
    this.syncUi();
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
    .position({ x: 0, y: this.designHeight * this.uiFactor - 132 * this.uiFactor })
  }

  /** 原版 EnemyHint：Head 常驻右侧，新波开始时 Bar 从屏外滑入 0.6s、停 3s、再滑出。 */
  @Builder
  private buildEnemyHint() {
    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/hint_enemy_bar.png`))
        .width(314 * this.uiFactor)
        .height(151 * this.uiFactor)
      Text(`第 ${this.wave} 波敌人`)
        .fontSize(26 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor('#ffffff')
        .textShadow({ radius: 2 * this.uiFactor, color: '#7a1c16', offsetY: 1 * this.uiFactor })
        .position({ x: 20 * this.uiFactor, y: 12 * this.uiFactor })
      Text('敌人正在接近，注意布防')
        .fontSize(20 * this.uiFactor)
        .fontColor('#3a4650')
        .position({ x: 20 * this.uiFactor, y: 78 * this.uiFactor })
    }
    .width(314 * this.uiFactor)
    .height(151 * this.uiFactor)
    // Head 中心 y=325+97/2≈373，Bar 高 151，垂直居中后 top≈298。
    .position({ x: this.enemyHintBarX * this.uiFactor, y: 298 * this.uiFactor })
    .hitTestBehavior(HitTestMode.None)

    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/hint_enemy_icon.png`))
        .width(95 * this.uiFactor)
        .height(97 * this.uiFactor)
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/hint_enemy_warn.png`))
        .width(50 * this.uiFactor)
        .height(72 * this.uiFactor)
    }
    .width(95 * this.uiFactor)
    .height(97 * this.uiFactor)
    .position({ x: 630.4 * this.uiFactor, y: 325 * this.uiFactor })
    .onClick(() => this.triggerEnemyHint())
  }

  /** 原版 hint_level_boss 横幅：Head + Title + 三段左右镜像城墙翼，2.0833s。 */
  @Builder
  private buildBossBanner() {
    if (this.bossBannerAnim.alpha > 0) {
      Stack() {
        Image($rawfile(`${UI_ROOT}/ui/window/level/hint_boss_banner.png`))
          .width(504 * this.uiFactor)
          .height(122 * this.uiFactor)
        // 城墙翼三段，左右镜像。原版只给出尺寸，位置按 Head 两侧对称近似。
        // 注意 ArkUI 后声明在上层：翼必须在 Head / Title 之前，否则会压住 BOSS 字样。
        Image($rawfile(`${UI_ROOT}/ui/window/level/hint_boss_wing_top.png`))
          .width(129 * this.uiFactor).height(40 * this.uiFactor)
          .position({ x: 20 * this.uiFactor, y: 10 * this.uiFactor })
        Image($rawfile(`${UI_ROOT}/ui/window/level/hint_boss_wing_top.png`))
          .width(129 * this.uiFactor).height(40 * this.uiFactor)
          .position({ x: 355 * this.uiFactor, y: 10 * this.uiFactor })
          .scale({ x: -1, y: 1 })
        Image($rawfile(`${UI_ROOT}/ui/window/level/hint_boss_wing_middle.png`))
          .width(119 * this.uiFactor).height(30 * this.uiFactor)
          .position({ x: 25 * this.uiFactor, y: 56 * this.uiFactor })
        Image($rawfile(`${UI_ROOT}/ui/window/level/hint_boss_wing_middle.png`))
          .width(119 * this.uiFactor).height(30 * this.uiFactor)
          .position({ x: 360 * this.uiFactor, y: 56 * this.uiFactor })
          .scale({ x: -1, y: 1 })
        Image($rawfile(`${UI_ROOT}/ui/window/level/hint_boss_wing_bottom.png`))
          .width(102 * this.uiFactor).height(22 * this.uiFactor)
          .position({ x: 33 * this.uiFactor, y: 92 * this.uiFactor })
        Image($rawfile(`${UI_ROOT}/ui/window/level/hint_boss_wing_bottom.png`))
          .width(102 * this.uiFactor).height(22 * this.uiFactor)
          .position({ x: 369 * this.uiFactor, y: 92 * this.uiFactor })
          .scale({ x: -1, y: 1 })

        Image($rawfile(`${UI_ROOT}/ui/window/level/hint_boss_head.png`))
          .width(305 * this.uiFactor)
          .height(178 * this.uiFactor)
        Image($rawfile(`${UI_ROOT}/ui/window/level/hint_boss_title.png`))
          .width(269 * this.uiFactor)
          .height(91 * this.uiFactor)
      }
      .width(504 * this.uiFactor)
      .height(178 * this.uiFactor)
      .position({ x: 123 * this.uiFactor, y: 382 * this.uiFactor })
      .scale({ x: this.bossBannerAnim.scale, y: this.bossBannerAnim.scale })
      .opacity(this.bossBannerAnim.alpha)
      .hitTestBehavior(HitTestMode.None)
    }
  }

  /** 原版 Boss 预警：boss_warning.png 全屏红闪两次。 */
  @Builder
  private buildBossWarning() {
    if (this.bossWarningAlpha > 0) {
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/boss_warning.png`))
        .width(UI_WIDTH * this.uiFactor)
        .height(this.designHeight * this.uiFactor)
        .objectFit(ImageFit.Fill)
        .opacity(this.bossWarningAlpha)
        .hitTestBehavior(HitTestMode.None)
    }
  }

  /**
   * 原版炮塔图鉴（upgrade 界面）：全屏蓝色面板 + 顶栏 + 每个分组一条绶带横幅 + 2×3 卡片 + 炮塔大师。
   * 参考图 `b367e00d…jpg`(480×853)：面板直接铺满屏幕（没有黑色遮罩），横幅比卡片网格更宽。
   */
  @Builder
  private buildTowerBook() {
    Stack() {
      // 1. 全屏蓝色底板（原版没有半透明黑幕）
      Column()
        .width(UI_WIDTH * this.uiFactor)
        .height(this.designHeight * this.uiFactor)
        .linearGradient({
          angle: 180,
          colors: [['#2C86C8', 0], ['#1B5C92', 0.55], ['#123E63', 1]],
        })
        .onClick(() => this.toggleTowerBook())

      // 2. 滚动区：顶部让出顶栏高度，第一个横幅落在设计稿 y=203
      Scroll() {
        Column() {
          ForEach(TOWER_BOOK_GROUPS, (group: TowerBookGroup) => {
            Stack() {
              // 绶带横幅
              Rect()
                .width(TOWER_BOOK_LAYOUT.banner.width * this.uiFactor)
                .height(TOWER_BOOK_LAYOUT.banner.height * this.uiFactor)
                .fill(group.color)
                .borderRadius(10 * this.uiFactor)
                .shadow({ radius: 10 * this.uiFactor, color: '#66000000', offsetY: 4 * this.uiFactor })
                .position({
                  x: TOWER_BOOK_LAYOUT.banner.x * this.uiFactor,
                  y: TOWER_BOOK_LAYOUT.banner.y * this.uiFactor,
                })
              Text(group.name)
                .fontSize(42 * this.uiFactor)
                .fontWeight(FontWeight.Bold)
                .fontColor('#ffffff')
                .textShadow({ radius: 3 * this.uiFactor, color: '#5a2a00', offsetY: 2 * this.uiFactor })
                .width(TOWER_BOOK_LAYOUT.banner.width * this.uiFactor)
                .textAlign(TextAlign.Center)
                .position({
                  x: TOWER_BOOK_LAYOUT.banner.x * this.uiFactor,
                  y: (TOWER_BOOK_LAYOUT.banner.y + 26) * this.uiFactor,
                })

              // 2×3 卡片网格
              ForEach(this.towerBookCards(group.series), (tower: TowerDefinition, index: number) => {
                this.buildTowerBookCard(
                  tower,
                  towerBookCardRect(index % TOWER_BOOK_COLUMNS, Math.floor(index / TOWER_BOOK_COLUMNS)),
                )
              }, (tower: TowerDefinition) => `tower_book_${group.series}_${tower.id}`)
            }
            .width(UI_WIDTH * this.uiFactor)
            .height(
              towerBookGroupHeight(
                Math.ceil(this.towerBookCards(group.series).length / TOWER_BOOK_COLUMNS),
              ) * this.uiFactor,
            )
          }, (group: TowerBookGroup) => `tower_book_group_${group.series}`)
        }
        .width(UI_WIDTH * this.uiFactor)
        .padding({ top: 203 * this.uiFactor, bottom: 60 * this.uiFactor })
      }
      .width(UI_WIDTH * this.uiFactor)
      .height(this.designHeight * this.uiFactor)
      .scrollBar(BarState.Off)

      // 3. 顶栏（顶部锚定，长屏不居中偏移）
      Image($rawfile(`${UI_ROOT}/ui/window/upgrade/button_back.png`))
        .width(TOWER_BOOK_BACK.width * this.uiFactor)
        .height(TOWER_BOOK_BACK.height * this.uiFactor)
        .position({
          x: TOWER_BOOK_BACK.x * this.uiFactor,
          y: TOWER_BOOK_BACK.y * this.uiFactor,
        })
        .onClick(() => this.toggleTowerBook())
      this.buildTowerBookPill(
        TOWER_BOOK_GEM_PILL, `${UI_ROOT}/ui/window/sign_in/sign_in_diamonds.png`, '40',
      )
      this.buildTowerBookGearPill()
    }
    .width(UI_WIDTH * this.uiFactor)
    .height(this.designHeight * this.uiFactor)
  }

  /** 顶栏白色货币胶囊：左侧图标 + 右侧数量。 */
  @Builder
  private buildTowerBookPill(rect: UiRect, icon: string, value: string) {
    Stack() {
      Rect()
        .width(rect.width * this.uiFactor)
        .height(rect.height * this.uiFactor)
        .fill('#EAF2F8')
        .borderRadius((rect.height / 2) * this.uiFactor)
        .border({ width: 2 * this.uiFactor, color: '#9FB9CC' })
      Image($rawfile(icon))
        .width(40 * this.uiFactor)
        .height(40 * this.uiFactor)
        .position({ x: 4 * this.uiFactor, y: 3 * this.uiFactor })
      Text(value)
        .fontSize(30 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor('#2B4F73')
        .width((rect.width - 52) * this.uiFactor)
        .textAlign(TextAlign.Center)
        .position({ x: 50 * this.uiFactor, y: 7 * this.uiFactor })
    }
    .width(rect.width * this.uiFactor)
    .height(rect.height * this.uiFactor)
    .position({ x: rect.x * this.uiFactor, y: rect.y * this.uiFactor })
  }

  /** 顶栏齿轮计数胶囊（原版无独立图标素材，用同心圆近似齿轮）。 */
  @Builder
  private buildTowerBookGearPill() {
    Stack() {
      Rect()
        .width(TOWER_BOOK_GEAR_PILL.width * this.uiFactor)
        .height(TOWER_BOOK_GEAR_PILL.height * this.uiFactor)
        .fill('#EAF2F8')
        .borderRadius((TOWER_BOOK_GEAR_PILL.height / 2) * this.uiFactor)
        .border({ width: 2 * this.uiFactor, color: '#9FB9CC' })
      Circle()
        .width(34 * this.uiFactor)
        .height(34 * this.uiFactor)
        .fill('#5B7C93')
        .position({ x: 7 * this.uiFactor, y: 6 * this.uiFactor })
      Circle()
        .width(14 * this.uiFactor)
        .height(14 * this.uiFactor)
        .fill('#DCE6EE')
        .position({ x: 17 * this.uiFactor, y: 16 * this.uiFactor })
      Text('2309')
        .fontSize(30 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor('#2B4F73')
        .width((TOWER_BOOK_GEAR_PILL.width - 52) * this.uiFactor)
        .textAlign(TextAlign.Center)
        .position({ x: 50 * this.uiFactor, y: 7 * this.uiFactor })
    }
    .width(TOWER_BOOK_GEAR_PILL.width * this.uiFactor)
    .height(TOWER_BOOK_GEAR_PILL.height * this.uiFactor)
    .position({
      x: TOWER_BOOK_GEAR_PILL.x * this.uiFactor,
      y: TOWER_BOOK_GEAR_PILL.y * this.uiFactor,
    })
  }

  /** 图鉴单张卡片：已拥有→浅色+金框；未拥有→按系列染色的暗卡。 */
  @Builder
  private buildTowerBookCard(tower: TowerDefinition, rect: UiRect) {
    Stack() {
      Rect()
        .width(rect.width * this.uiFactor)
        .height(rect.height * this.uiFactor)
        .fill(this.towerBookOwned(tower) ? '#E9EFF5' : this.towerBookCardColor(tower))
        .borderRadius(10 * this.uiFactor)
        .border({
          width: 3 * this.uiFactor,
          color: this.towerBookOwned(tower) ? '#F2C94C' : '#7FA6C4',
        })
      // 炮塔图素材本身留白 58%（模型约占画布 42%），这里放大到 240 设计单位，
      // 让模型在 160×174 卡片里占约 100 单位宽，基部落在名称条上沿。
      Image($rawfile(tower.asset))
        .width(240 * this.uiFactor)
        .height(240 * this.uiFactor)
        .objectFit(ImageFit.Contain)
        .position({ x: -40 * this.uiFactor, y: -56 * this.uiFactor })
      Text(tower.name)
        .fontSize(22 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.towerBookOwned(tower) ? '#1B2A38' : '#D7E6F2')
        .width(rect.width * this.uiFactor)
        .textAlign(TextAlign.Center)
        .position({ x: 0, y: (rect.height - 62) * this.uiFactor })
      Rect()
        .width((rect.width - 24) * this.uiFactor)
        .height(30 * this.uiFactor)
        .fill(this.towerBookOwned(tower) ? '#F7E7AE' : '#1C3A57')
        .borderRadius(15 * this.uiFactor)
        .position({ x: 12 * this.uiFactor, y: (rect.height - 36) * this.uiFactor })
      Image($rawfile(`${UI_ROOT}/ui/window/upgrade/card_star.png`))
        .width(28 * this.uiFactor)
        .height(28 * this.uiFactor)
        .position({ x: 18 * this.uiFactor, y: (rect.height - 35) * this.uiFactor })
      Text(`${this.towerBookLevel(tower)}/${tower.maxLevel}`)
        .fontSize(22 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.towerBookOwned(tower) ? '#7A4A00' : '#9FB4C4')
        .position({ x: 50 * this.uiFactor, y: (rect.height - 34) * this.uiFactor })
    }
    .width(rect.width * this.uiFactor)
    .height(rect.height * this.uiFactor)
    .clip(true)
    .position({ x: rect.x * this.uiFactor, y: rect.y * this.uiFactor })
  }

  private towerBookLevel(tower: TowerDefinition): number {
    const placed = this.engine.towers.find((item) => item.definitionId === tower.id);
    return placed ? placed.level : 0;
  }

  private towerBookOwned(tower: TowerDefinition): boolean {
    return this.towerBookLevel(tower) > 0;
  }

  private towerBookCardColor(tower: TowerDefinition): string {
    switch (tower.series) {
      case 1:
        return '#2E6FA8';
      case 2:
        return '#7A4A5A';
      case 3:
        return '#4E3E7A';
      default:
        return '#2F4C6E';
    }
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
   * 坐标来源：`entrance.prefab` 反序列化（见 `plans/2026-11-29-战斗与结算界面复刻计划.md` §3.7 / §3.8）。
   * 原版设计分辨率 750×1334、左下角原点，Rect 为 `(x, y, w, h)`；
   * 这里的 `top = 1334 - y - h`，`left` 直接取 `x`（`Pass` 子树不要做 pivot 平移修正）。
   *
   * 原版**没有**星星 / 奖励列表 / 下一关按钮：
   * 通关播完 1.3833s 自动进下一关，失败播完 1.0333s 后隔 2s 自动重开本关。
   */
  @Builder
  private buildResultOverlay() {
    // 原版 0.12.30 结算时**不压暗**背景：连拍对比横幅出现前后，战场亮度比 1.001。
    // 因此这里只放横幅本身，不再铺全屏黑幕。
    Stack() {
      Stack() {
        // 层级顺序对齐原版：羽翼 → 旗帜 → 底框 → 标题。
        // ArkUI 里后声明的在上层，底框必须压住旗羽内缘，否则横幅会被羽翼割断。

        // 左右羽翼：从贴近横幅向两侧张开
        Image($rawfile(this.resultArt('wing')))
          .width(this.resultLayout().wingL.w * this.uiFactor)
          .height(this.resultLayout().wingL.h * this.uiFactor)
          .position({
            x: (this.resultLayout().wingL.x - this.resultAnim.wing) * this.uiFactor,
            y: (this.resultLayout().wingL.y + this.resultOffsetY()) * this.uiFactor,
          })
          .scale({ x: -1, y: 1 })
          .opacity(this.resultAnim.alpha)
        Image($rawfile(this.resultArt('wing')))
          .width(this.resultLayout().wingR.w * this.uiFactor)
          .height(this.resultLayout().wingR.h * this.uiFactor)
          .position({
            x: (this.resultLayout().wingR.x + this.resultAnim.wing) * this.uiFactor,
            y: (this.resultLayout().wingR.y + this.resultOffsetY()) * this.uiFactor,
          })
          .opacity(this.resultAnim.alpha)

        // 左右旗帜：先展开再下坠
        Image($rawfile(this.resultArt('flag')))
          .width(this.resultLayout().flagL.w * this.uiFactor)
          .height(this.resultLayout().flagL.h * this.uiFactor)
          .position({
            x: (this.resultLayout().flagL.x - this.resultAnim.flag) * this.uiFactor,
            y: (this.resultLayout().flagL.y + this.resultAnim.flagDrop + this.resultOffsetY()) * this.uiFactor,
          })
          .scale({ x: -1, y: 1 })
          .opacity(this.resultAnim.alpha * this.resultAnim.flagAlpha)
        Image($rawfile(this.resultArt('flag')))
          .width(this.resultLayout().flagR.w * this.uiFactor)
          .height(this.resultLayout().flagR.h * this.uiFactor)
          .position({
            x: (this.resultLayout().flagR.x + this.resultAnim.flag) * this.uiFactor,
            y: (this.resultLayout().flagR.y + this.resultAnim.flagDrop + this.resultOffsetY()) * this.uiFactor,
          })
          .opacity(this.resultAnim.alpha * this.resultAnim.flagAlpha)

        // BG：金色顶边 + 紫色波浪横幅，scale 0.7→1.0
        Image($rawfile(this.resultArt('bg')))
          .width(this.resultLayout().bg.w * this.uiFactor)
          .height(this.resultLayout().bg.h * this.uiFactor)
          .position({
            x: this.resultLayout().bg.x * this.uiFactor,
            y: (this.resultLayout().bg.y + this.resultOffsetY()) * this.uiFactor,
          })
          .scale({ x: this.resultAnim.bg, y: this.resultAnim.bg })
          .opacity(this.resultAnim.alpha)

        // 标题：通关从 3.0 缩回 0.7，失败从 0.6 放大到 1.0
        Image($rawfile(this.resultArt('title')))
          .width(this.resultLayout().title.w * this.uiFactor)
          .height(this.resultLayout().title.h * this.uiFactor)
          .position({
            x: this.resultLayout().title.x * this.uiFactor,
            y: (this.resultLayout().title.y + this.resultOffsetY()) * this.uiFactor,
          })
          .scale({ x: this.resultAnim.title, y: this.resultAnim.title })
          .opacity(this.resultAnim.alpha)
      }
      .width(UI_WIDTH * this.uiFactor)
      .height(this.designHeight * this.uiFactor)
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
   * 结算横幅节点在 750×1334 设计稿上的位置（LEFT-TOP 原点，单位与设计稿一致）。
   *
   * | 节点 | 通关 Pass | 失败 Fail |
   * |---|---|---|
   * | BG    | 184, 414, 382×156 | 191.5, 379, 367×164 |
   * | Title | 190.5, 436.5, 369×123 | 186.5, 409, 377×128 |
   * | Flag L/R | 136.5 / 486.5, 407, 127×110 | 112.5 / 514.5, 387.5, 123×107 |
   * | WIng L/R | 114.5 / 516.5, 442.5, 119×107 | 115 / 515, 419.5, 120×107 |
   *
   * 数值本身是 prefab 的 1334 基准；实际绘制时整体叠加 {@link resultOffsetY}。
   */
  private resultLayout(): ResultLayout {
    return this.phase === 'victory' ? RESULT_LAYOUT_PASS : RESULT_LAYOUT_FAIL;
  }

  /**
   * 结算横幅相对 1334 设计稿的纵向偏移。
   *
   * 0.12.30 实测：1080×2340 屏（designHeight=1625）中「通关成功」标题顶部
   * 在 y=581.9，而 prefab 基准是 436.5，差值 145.4 ≈ (1625-1334)/2。
   * 因此原版把整组横幅**竖直居中**在动态画布上，而不是钉死 1334 坐标。
   */
  private resultOffsetY(): number {
    return (this.designHeight - UI_HEIGHT) / 2;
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
    // 与主菜单一致：750 宽定标、画布高度随屏幕扩展，顶栏贴顶、底栏贴底。
    const info = display.getDefaultDisplaySync();
    const vpWidth = info.width / info.densityPixels;
    const vpHeight = info.height / info.densityPixels;
    this.uiFactor = Math.max(0.1, vpWidth / UI_WIDTH);
    this.designHeight = Math.max(UI_HEIGHT, vpHeight / this.uiFactor);
    this.left = 0;
    this.top = 0;
  }

  /** 底部元素相对 1334 基准画布向下偏移量（贴底）。 */
  private bottomOffset(): number {
    return this.designHeight - UI_HEIGHT;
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
    this.loopId = setInterval(() => this.onFrame(Date.now()), this.highFrameRate ? 8 : 16);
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
    if (event.kind === 'wave' && event.value > 0) {
      // 原版只有 prop_level.EnemyHint 非空的关卡才显示敌人预警（大部分关卡为 null）。
      if (this.level.enemyHint !== undefined) {
        this.triggerEnemyHint();
      }
      // 原版 Boss 预警由 prop_level.Type == 1 触发（每 5 关一个），不是"波次里有 boss 敌人"。
      if (this.level.bossLevel === true) {
        this.triggerBossWarning();
      }
    }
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
