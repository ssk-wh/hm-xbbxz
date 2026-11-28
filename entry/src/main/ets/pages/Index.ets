import { BusinessError } from '@kit.BasicServicesKit';
import { common } from '@kit.AbilityKit';
import { router } from '@kit.ArkUI';
import { ChapterSummary, chapters, heroDefinitions, levels } from '../game/content';
import { HeroDefinition, LevelDefinition } from '../game/model';
import { PlayerProfile } from '../game/profile';
import { ProfileStore } from '../game/storage';

@Entry
@Component
struct Index {
  @State private profile: PlayerProfile = new PlayerProfile();
  @State private selectedChapter: number = 1;
  private store: ProfileStore | undefined;

  aboutToAppear(): void {
    this.store = new ProfileStore(getContext(this) as common.Context);
    this.profile = this.store.load();
  }

  build() {
    Column() {
      Row() {
        Column() {
          Text('小兵别嚣张')
            .fontSize(34)
            .fontWeight(FontWeight.Bold)
            .fontColor('#fff3cf')
          Text('鸿蒙离线版')
            .fontSize(16)
            .fontColor('#d7b96d')
            .margin({ top: 4 })
        }
        .alignItems(HorizontalAlign.Start)

        Blank()

        Row() {
          Text('音效')
            .fontSize(16)
            .fontColor('#e7edf0')
          Toggle({ type: ToggleType.Switch, isOn: this.profile.soundEnabled })
            .onChange((isOn: boolean) => {
              this.profile.soundEnabled = isOn;
              if (this.store) {
                this.store.save(this.profile).catch((error: BusinessError) => {
                  console.warn(`Unable to save profile: ${error.code}`);
                });
              }
            })
        }
        .alignItems(VerticalAlign.Center)
      }
      .width('100%')
      .padding({ left: 24, right: 24, top: 28 })

      Text('所有进度与操作均保存在本机，无需联网')
        .fontSize(13)
        .fontColor('#9fb0b8')
        .width('100%')
        .textAlign(TextAlign.Center)
        .margin({ top: 10, bottom: 18 })

      Text('选择出战英雄')
        .fontSize(15)
        .fontWeight(FontWeight.Bold)
        .fontColor('#fff3cf')
        .width('100%')
        .margin({ left: 24, bottom: 8 })

      Scroll() {
        Row() {
          ForEach(heroDefinitions, (hero: HeroDefinition) => {
            Text(hero.name)
              .fontSize(14)
              .fontColor('#ffffff')
              .padding({ left: 14, right: 14, top: 10, bottom: 10 })
              .margin({ right: 8 })
              .backgroundColor(this.profile.selectedHero === hero.id ? '#CC80602D' : '#CC152420')
              .borderRadius(14)
              .border({ width: 2, color: this.profile.selectedHero === hero.id ? '#ffd76f' : '#44534d' })
              .onClick(() => this.selectHero(hero))
          }, (hero: HeroDefinition) => hero.id)
        }
        .padding({ left: 20 })
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .width('100%')

      Scroll() {
        Row() {
          ForEach(chapters, (chapter: ChapterSummary) => {
            Button(`第${chapter.id}章 ${chapter.name}`)
              .fontSize(14)
              .margin({ right: 8 })
              .backgroundColor(this.selectedChapter === chapter.id ? '#CC80602D' : '#CC152420')
              .onClick(() => {
                this.selectedChapter = chapter.id;
              })
          }, (chapter: ChapterSummary) => `${chapter.id}`)
        }
        .padding({ left: 20 })
      }
      .scrollable(ScrollDirection.Horizontal)
      .scrollBar(BarState.Off)
      .width('100%')
      .margin({ top: 12, bottom: 12 })

      Scroll() {
        Column() {
          ForEach(this.getVisibleLevels(), (level: LevelDefinition) => {
            this.buildLevelCard(level);
          }, (level: LevelDefinition) => level.id)
        }
        .width('100%')
        .padding({ left: 20, right: 20, bottom: 24 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
      .align(Alignment.TopStart)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#101820')
  }

  @Builder
  private buildLevelCard(level: LevelDefinition) {
    Column() {
      Row() {
        Text(level.name)
          .fontSize(22)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.isUnlocked(level) ? '#fff3cf' : '#77848b')
        Blank()
        Text(this.isUnlocked(level) ? '可挑战' : '未解锁')
          .fontSize(14)
          .fontColor(this.isUnlocked(level) ? '#8fe0b0' : '#77848b')
      }
      .width('100%')

      Text(level.description)
        .fontSize(15)
        .fontColor(this.isUnlocked(level) ? '#c5d0d5' : '#66747b')
        .width('100%')
        .margin({ top: 10 })

      Row() {
        Text(`敌军 ${this.enemyCount(level)}`)
          .fontSize(14)
          .fontColor('#d7b96d')
        Text(`生命 ${level.startLives}`)
          .fontSize(14)
          .fontColor('#9fb0b8')
          .margin({ left: 16 })
        Text(level.bossLevel ? '敌将关' : '普通关')
          .fontSize(14)
          .fontColor(level.bossLevel ? '#ff9b8f' : '#9fb0b8')
          .margin({ left: 16 })
      }
      .width('100%')
      .margin({ top: 14 })

      Row() {
        Text(`最佳 ${this.profile.getStars(level.id)} / 3 星`)
          .fontSize(15)
          .fontColor('#ffd76f')
        Blank()
        Text(this.isUnlocked(level) ? '进入关卡 ›' : `完成第 ${this.levelNumber(level) - 1} 关解锁`)
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor(this.isUnlocked(level) ? '#ffffff' : '#66747b')
      }
      .width('100%')
      .margin({ top: 16 })
    }
    .width('100%')
    .padding(20)
    .margin({ bottom: 14 })
    .backgroundColor(this.isUnlocked(level) ? '#1C2B34' : '#162128')
    .borderRadius(18)
    .border({ width: 1, color: this.isUnlocked(level) ? '#40515A' : '#253139' })
    .opacity(this.isUnlocked(level) ? 1 : 0.72)
    .onClick(() => {
      if (this.isUnlocked(level)) {
        this.openLevel(level.id);
      }
    })
  }

  private getVisibleLevels(): LevelDefinition[] {
    return levels.filter((level) => (level.chapter ?? 1) === this.selectedChapter);
  }

  private enemyCount(level: LevelDefinition): number {
    let count = 0;
    for (const wave of level.waves) {
      for (const group of wave.groups) {
        count += group.count;
      }
    }
    return count;
  }

  private selectHero(hero: HeroDefinition): void {
    this.profile.selectedHero = hero.id;
    if (this.store) {
      this.store.save(this.profile).catch((error: BusinessError) => {
        console.warn(`Unable to save profile: ${error.code}`);
      });
    }
  }

  private isUnlocked(level: LevelDefinition): boolean {
    return this.levelNumber(level) <= this.profile.unlockedLevel;
  }

  private levelNumber(level: LevelDefinition): number {
    return Number(level.id.replace('level', ''));
  }

  private openLevel(levelId: string): void {
    router.pushUrl({ url: 'pages/Battle', params: { levelId: levelId } });
  }
}
