import { common } from '@kit.AbilityKit';
import { router } from '@kit.ArkUI';
import { GameAssets } from './assets';
import { GameAudio } from './audio';
import { GameEngine } from './engine';
import {
  BattleEvent,
  BattlePhase,
  EnemyDefinition,
  LevelDefinition,
  SkillDefinition,
  TowerDefinition,
} from './model';
import { ProfileStore } from './storage';
import { BattleRenderer } from './renderer';

const SOUND_FILES: Map<string, string> = new Map([
  ['build', 'audio/build.ogg'],
  ['upgrade', 'audio/upgrade.ogg'],
  ['sell', 'audio/sell.ogg'],
  ['shoot', 'audio/shoot.ogg'],
  ['hit', 'audio/hit.ogg'],
  ['kill', 'audio/kill.ogg'],
  ['leak', 'audio/leak.ogg'],
  ['wave', 'audio/wave.ogg'],
  ['skill', 'audio/skill.ogg'],
  ['victory', 'audio/victory.ogg'],
  ['defeat', 'audio/defeat.ogg'],
]);

@Component
export struct BattleView {
  @Prop level: LevelDefinition;
  @Prop towerDefinitions: TowerDefinition[];
  @Prop enemyDefinitions: EnemyDefinition[];
  @Prop skills: SkillDefinition[];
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
  @State upgradeCost: number = -1;
  @State sellValue: number = 0;
  @State resultHandled: boolean = false;

  private readonly settings: RenderingContextSettings = new RenderingContextSettings(true);
  private readonly canvasContext: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);
  private engine: GameEngine = this.createEngine();
  private assets?: GameAssets;
  private renderer?: BattleRenderer;
  private readonly audio: GameAudio = new GameAudio();
  private frameId: number = 0;
  private lastTimestamp: number = 0;
  private loopRunning: boolean = false;
  private disposed: boolean = false;

  aboutToAppear(): void {
    const context = getContext(this) as common.Context;
    this.assets = new GameAssets(context);
    this.renderer = new BattleRenderer(this.canvasContext, this.assets);
    this.audio.setEnabled(this.soundEnabled);
    this.loadResources(context);
    this.syncUi();
  }

  aboutToDisappear(): void {
    this.disposed = true;
    this.loopRunning = false;
    if (this.frameId !== 0) {
      cancelAnimationFrame(this.frameId);
    }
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
    await this.assets?.load(paths.filter((path) => path.length > 0));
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
        .onAreaChange((_oldArea: Area, newArea: Area) => {
          this.renderer?.resize(newArea.width, newArea.height);
          this.renderer?.draw(this.engine);
        })
        .onTouch((event?: TouchEvent) => {
          this.onBattleTouch(event);
        });

      this.buildTopBar();
      if (this.phase === 'preparation') {
        this.buildPreparationBar();
      }
      if (this.phase === 'running' || this.phase === 'paused') {
        Row() {
          this.buildSkillBar();
        }
        .position({ x: 18, y: '92%' })
      }
      if (this.selectedSlotId.length > 0) {
        this.buildTowerPanel();
      }
      if (this.phase === 'paused') {
        this.buildPauseOverlay();
      }
      if (this.phase === 'victory' || this.phase === 'defeat') {
        this.buildResultOverlay();
      }
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  private buildTopBar() {
    Row() {
      Row() {
        Text('金币')
          .fontSize(15)
          .fontColor('#ffe6a3')
        Text(`${this.gold}`)
          .fontSize(23)
          .fontWeight(FontWeight.Bold)
          .fontColor('#ffffff')
      }
      .padding({ left: 14, right: 14, top: 8, bottom: 8 })
      .backgroundColor('#CC152420')
      .borderRadius(18)

      Row() {
        Text('生命')
          .fontSize(15)
          .fontColor('#ffb0a8')
        Text(`${this.lives}`)
          .fontSize(23)
          .fontWeight(FontWeight.Bold)
          .fontColor('#ffffff')
      }
      .padding({ left: 14, right: 14, top: 8, bottom: 8 })
      .margin({ left: 8 })
      .backgroundColor('#CC152420')
      .borderRadius(18)

      Text(`第 ${this.wave}/${this.level.waves.length} 波`)
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor('#ffffff')
        .margin({ left: 8 })
        .padding({ left: 14, right: 14, top: 10, bottom: 10 })
        .backgroundColor('#CC152420')
        .borderRadius(18)

      Blank()

      Button(this.phase === 'paused' ? '继续' : '暂停')
        .fontSize(16)
        .onClick(() => {
          this.engine.togglePause();
          this.syncUi();
        })
        .opacity(this.phase === 'running' || this.phase === 'paused' ? 1 : 0.45)

      Button(this.speed === 1 ? '2×' : '1×')
        .fontSize(18)
        .margin({ left: 8 })
        .onClick(() => {
          this.engine.setSpeed(this.speed === 1 ? 2 : 1);
          this.syncUi();
        })

      Button('返回')
        .fontSize(16)
        .margin({ left: 8 })
        .onClick(() => router.back())
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 14 })
    .position({ x: 0, y: 0 })
  }

  @Builder
  private buildPreparationBar() {
    Column() {
      Scroll(ScrollDirection.Horizontal) {
        Row() {
          ForEach(this.towerDefinitions, (item: TowerDefinition) => {
            Column() {
              Text(item.name)
                .fontSize(16)
                .fontWeight(FontWeight.Bold)
                .fontColor('#ffffff')
              Text(`${item.cost}`)
                .fontSize(18)
                .fontColor('#ffd76f')
                .margin({ top: 2 })
            }
            .width(104)
            .padding({ top: 10, bottom: 10 })
            .margin({ right: 8 })
            .backgroundColor(this.selectedBuildId === item.id ? '#CC80602D' : '#CC152420')
            .borderRadius(14)
            .border({ width: 2, color: this.selectedBuildId === item.id ? '#ffd76f' : '#44534d' })
            .opacity(this.gold >= item.cost ? 1 : 0.45)
            .onClick(() => {
              this.engine.selectBuild(item.id);
              this.syncUi();
            })
          }, (item: TowerDefinition) => item.id)
        }
      }
      .scrollBar(BarState.Off)
      .width('70%')

      Button(`开始第 ${this.wave} 波`)
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .height(54)
        .onClick(() => {
          this.engine.startWave();
          this.syncUi();
        })
    }
    .width('100%')
    .padding({ left: 14, right: 14, bottom: 14 })
    .position({ x: 0, y: '100%' })
    .translate({ y: '-100%' })
  }

  @Builder
  private buildSkillBar() {
    Row() {
      ForEach(this.skills, (skill: SkillDefinition) => {
        Column() {
          Text(skill.name)
            .fontSize(15)
            .fontColor('#ffffff')
          Text(this.getSkillCooldown(skill.id) > 0 ? `${Math.ceil(this.getSkillCooldown(skill.id))}s` : '就绪')
            .fontSize(14)
            .fontColor('#9ee8ff')
        }
        .width(78)
        .padding({ top: 8, bottom: 8 })
        .margin({ right: 8 })
        .backgroundColor('#CC152420')
        .borderRadius(12)
        .opacity(this.getSkillCooldown(skill.id) > 0 ? 0.45 : 1)
        .onClick(() => {
          this.engine.castSkill(skill.id);
          this.syncUi();
        })
      }, (skill: SkillDefinition) => skill.id)
    }
  }

  @Builder
  private buildTowerPanel() {
    Column() {
      Text(`${this.selectedTowerName}  Lv.${this.selectedTowerLevel}`)
        .fontSize(20)
        .fontWeight(FontWeight.Bold)
        .fontColor('#ffffff')
      Row() {
        Button(this.upgradeCost >= 0 ? `升级 ${this.upgradeCost}` : '已满级')
          .enabled(this.upgradeCost >= 0 && this.gold >= this.upgradeCost)
          .onClick(() => {
            this.engine.upgradeSelected();
            this.syncUi();
          })
        Button(`出售 +${this.sellValue}`)
          .margin({ left: 10 })
          .onClick(() => {
            this.engine.sellSelected();
            this.syncUi();
          })
        Button('关闭')
          .margin({ left: 10 })
          .onClick(() => {
            this.engine.clearSelection();
            this.syncUi();
          })
      }
      .margin({ top: 10 })
    }
    .position({ x: '50%', y: '58%' })
    .translate({ x: '-50%' })
    .padding(18)
    .backgroundColor('#E6192C33')
    .borderRadius(18)
    .border({ width: 2, color: '#d9b85c' })
  }

  @Builder
  private buildPauseOverlay() {
    Column() {
      Text('战斗暂停')
        .fontSize(34)
        .fontWeight(FontWeight.Bold)
        .fontColor('#ffffff')
      Button('继续战斗')
        .fontSize(20)
        .margin({ top: 20 })
        .onClick(() => {
          this.engine.togglePause();
          this.syncUi();
        })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor('#BB0B1217')
  }

  @Builder
  private buildResultOverlay() {
    Column() {
      Text(this.phase === 'victory' ? '战斗胜利' : '战斗失败')
        .fontSize(38)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.phase === 'victory' ? '#ffd76f' : '#ff8c82')
      Text(this.phase === 'victory'
        ? `剩余生命 ${this.lives} · 金币 ${this.gold}`
        : `坚持到第 ${this.wave} 波`)
        .fontSize(19)
        .fontColor('#ffffff')
        .margin({ top: 12 })
      Row() {
        Button('返回关卡')
          .fontSize(19)
          .margin({ top: 24 })
          .onClick(() => router.back())
        Button('再来一次')
          .fontSize(19)
          .margin({ top: 24, left: 12 })
          .onClick(() => this.restartBattle())
      }
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .backgroundColor('#DD0B1217')
  }

  private onBattleTouch(event?: TouchEvent): void {
    if (!event || event.type !== TouchType.Down || event.touches.length === 0 || !this.renderer) {
      return;
    }
    const touch = event.touches[0];
    const point = this.renderer.toWorld(touch.x, touch.y);
    let nearestId = '';
    let nearestDistance = 52;
    for (const slot of this.level.slots) {
      const distance = Math.hypot(slot.x - point.x, slot.y - point.y);
      if (distance <= nearestDistance) {
        nearestId = slot.id;
        nearestDistance = distance;
      }
    }
    if (nearestId.length > 0) {
      this.engine.tapSlot(nearestId);
      this.syncUi();
    }
  }

  private startLoop(): void {
    if (this.loopRunning || this.disposed) {
      return;
    }
    this.loopRunning = true;
    this.lastTimestamp = 0;
    this.frameId = requestAnimationFrame((timestamp: number) => this.onFrame(timestamp));
  }

  private onFrame(timestamp: number): void {
    if (!this.loopRunning) {
      return;
    }
    if (this.lastTimestamp > 0) {
      this.engine.update((timestamp - this.lastTimestamp) / 1000);
    }
    this.lastTimestamp = timestamp;
    this.renderer?.draw(this.engine);
    this.syncUi();
    this.frameId = requestAnimationFrame((nextTimestamp: number) => this.onFrame(nextTimestamp));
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
    const selected = this.engine.selectedTower;
    if (selected) {
      const definition = this.towerDefinitions.find((item) => item.id === selected.definitionId);
      this.selectedTowerName = definition ? definition.name : '';
      this.selectedTowerLevel = selected.level;
      this.upgradeCost = this.engine.getUpgradeCost(selected);
      this.sellValue = this.engine.getSellValue(selected);
    } else {
      this.selectedTowerName = '';
      this.selectedTowerLevel = 0;
      this.upgradeCost = -1;
      this.sellValue = 0;
    }
    this.handleResult();
  }

  private createEngine(): GameEngine {
    return new GameEngine(
      this.level,
      this.towerDefinitions,
      this.enemyDefinitions,
      this.skills,
      (event: BattleEvent) => this.handleBattleEvent(event),
    );
  }

  private restartBattle(): void {
    this.engine = this.createEngine();
    this.resultHandled = false;
    this.lastTimestamp = 0;
    this.syncUi();
    this.renderer?.draw(this.engine);
  }

  private handleBattleEvent(event: BattleEvent): void {
    this.audio.play(event.kind);
  }

  private handleResult(): void {
    if (this.resultHandled || (this.phase !== 'victory' && this.phase !== 'defeat')) {
      return;
    }
    this.resultHandled = true;
    if (this.phase !== 'victory') {
      return;
    }
    const store = new ProfileStore();
    const profile = store.load();
    const stars = this.lives >= this.level.startLives ? 3 : this.lives > 0 ? 2 : 1;
    profile.recordVictory(this.level.id, stars, this.lives, this.gold);
    store.save(profile).catch((error: BusinessError) => {
      console.warn(`Unable to save battle result: ${error.code}`);
    });
  }
}
