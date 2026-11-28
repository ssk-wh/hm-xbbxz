import { router } from '@kit.ArkUI';
import { levels } from '../game/content';
import { LevelDefinition } from '../game/model';
import { PlayerProfile } from '../game/profile';
import { ProfileStore } from '../game/storage';

@Entry
@Component
struct Index {
  @State private profile: PlayerProfile = new PlayerProfile();
  private readonly store: ProfileStore = new ProfileStore();

  aboutToAppear(): void {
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
              this.store.save(this.profile).catch((error: BusinessError) => {
                console.warn(`Unable to save profile: ${error.code}`);
              });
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

      Scroll() {
        Column() {
          ForEach(levels, (level: LevelDefinition) => {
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
        Text(`${level.waves.length} 波`)
          .fontSize(14)
          .fontColor('#d7b96d')
        Text(`初始金币 ${level.startGold}`)
          .fontSize(14)
          .fontColor('#9fb0b8')
          .margin({ left: 16 })
        Text(`生命 ${level.startLives}`)
          .fontSize(14)
          .fontColor('#9fb0b8')
          .margin({ left: 16 })
      }
      .width('100%')
      .margin({ top: 14 })

      Row() {
        Text(`最佳 ${this.profile.getStars(level.id)} / 3 星`)
          .fontSize(15)
          .fontColor('#ffd76f')
        Blank()
        Text(this.isUnlocked(level) ? '进入关卡 ›' : `完成第 ${this.levelNumber(level) - 1} 章解锁`)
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
