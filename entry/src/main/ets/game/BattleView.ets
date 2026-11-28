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
  @State resultStars: number = 0;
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

  aboutToAppear(): void {
    const context = getContext(this) as common.Context;
    this.store = new ProfileStore(context);
    const profile = this.store.load();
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

  @Builder
  private buildResultOverlay() {
    Stack() {
      Rect()
        .width('100%')
        .height('100%')
        .fill('#DD0B1217')
      Stack() {
        Image($rawfile(this.resultArt('wing')))
          .width(176 * this.uiFactor)
          .height(154 * this.uiFactor)
          .position({ x: -18 * this.uiFactor, y: 24 * this.uiFactor })
        Image($rawfile(this.resultArt('wing')))
          .width(176 * this.uiFactor)
          .height(154 * this.uiFactor)
          .position({ x: 462 * this.uiFactor, y: 24 * this.uiFactor })
          .rotate({ angle: 180 })
        Image($rawfile(this.resultArt('bg')))
          .width(600 * this.uiFactor)
          .height(180 * this.uiFactor)
          .position({ x: 10 * this.uiFactor, y: 36 * this.uiFactor })
        Image($rawfile(this.resultArt('title')))
          .width(450 * this.uiFactor)
          .height(98 * this.uiFactor)
          .position({ x: 85 * this.uiFactor, y: 72 * this.uiFactor })
        Image($rawfile(this.resultArt('flag')))
          .width(104 * this.uiFactor)
          .height(104 * this.uiFactor)
          .position({ x: 20 * this.uiFactor, y: 4 * this.uiFactor })

        if (this.phase === 'victory') {
          ForEach([0, 1, 2], (index: number) => {
            Image($rawfile(`${UI_ROOT}/ui/window/worldmap/star.png`))
              .width(74 * this.uiFactor)
              .height(74 * this.uiFactor)
              .position({ x: (191 + index * 84) * this.uiFactor, y: 236 * this.uiFactor })
              .opacity(index < this.resultStars ? 1 : 0.2)
          }, (index: number) => `result_star_${index}`)
        }

        Text(this.resultSummary())
          .fontSize(25 * this.uiFactor)
          .fontWeight(FontWeight.Bold)
          .fontColor('#ffffff')
          .position({ x: 310 * this.uiFactor, y: 330 * this.uiFactor })
          .translate({ x: '-50%' })
          .textShadow({ radius: 3 * this.uiFactor, color: '#173048', offsetX: 0, offsetY: 2 * this.uiFactor })

        Stack() {
          Image($rawfile(`${UI_ROOT}/ui/window/upgrade/button_master.png`))
            .width(210 * this.uiFactor)
            .height(66 * this.uiFactor)
          Text('返回关卡')
            .fontSize(25 * this.uiFactor)
            .fontWeight(FontWeight.Bold)
            .fontColor('#ffffff')
        }
        .width(210 * this.uiFactor)
        .height(66 * this.uiFactor)
        .position({ x: 78 * this.uiFactor, y: 398 * this.uiFactor })
        .onClick(() => router.back())

        Stack() {
          Image($rawfile(`${UI_ROOT}/ui/window/upgrade/button_yellow.png`))
            .width(210 * this.uiFactor)
            .height(66 * this.uiFactor)
          Text(this.phase === 'victory' ? '再来一次' : '重新挑战')
            .fontSize(25 * this.uiFactor)
            .fontWeight(FontWeight.Bold)
            .fontColor('#ffffff')
            .textShadow({ radius: 2 * this.uiFactor, color: '#7c4800', offsetX: 0, offsetY: 1 * this.uiFactor })
        }
        .width(210 * this.uiFactor)
        .height(66 * this.uiFactor)
        .position({ x: 332 * this.uiFactor, y: 398 * this.uiFactor })
        .onClick(() => this.restartBattle())
      }
      .width(620 * this.uiFactor)
      .height(490 * this.uiFactor)
      .position({ x: 65 * this.uiFactor, y: 400 * this.uiFactor })
    }
    .width('100%')
    .height('100%')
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

  private resultSummary(): string {
    return this.phase === 'victory'
      ? `剩余生命 ${this.lives} · 金币 ${this.gold}`
      : `坚持到第 ${this.wave} 波`;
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
    this.engine = this.createEngine(this.gold);
    this.resultHandled = false;
    this.resultStars = 0;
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
    const store = this.store;
    if (!store) {
      this.resultStars = 0;
      return;
    }
    const profile = store.load();
    profile.coins = this.gold;
    if (this.phase === 'victory') {
      const stars = this.lives >= this.level.startLives ? 3 : this.lives > 0 ? 2 : 1;
      this.resultStars = stars;
      profile.recordVictory(this.level.id, stars, this.lives, this.gold);
    } else {
      this.resultStars = 0;
    }
    store.save(profile).catch((error: BusinessError) => {
      console.warn(`Unable to save battle result: ${error.code}`);
    });
  }
}
