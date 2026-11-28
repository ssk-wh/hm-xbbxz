import { common } from '@kit.AbilityKit';
import { display, router } from '@kit.ArkUI';
import { ChapterSummary, chapters } from '../game/content';
import { PlayerProfile } from '../game/profile';
import { ProfileStore } from '../game/storage';
import { UI_HEIGHT, UI_ROOT, UI_WIDTH, WORLD_CHAPTERS, WORLD_CHAPTER_ART, WORLD_NODES, UiRect, uiScale, worldNodeRect } from '../ui/uiLayout';

@Entry
@Component
struct WorldMap {
  @State private profile: PlayerProfile = new PlayerProfile();
  @State private selectedChapter: number = 1;
  @State private scale: number = 1;
  @State private left: number = 0;
  @State private top: number = 0;
  @State private tip: string = '';
  private store: ProfileStore | undefined;

  aboutToAppear(): void {
    this.store = new ProfileStore(getContext(this) as common.Context);
    this.profile = this.store.load();
    const params = router.getParams() as Record<string, string>;
    const chapter = params ? Number(params['chapter']) : 1;
    this.selectedChapter = chapter >= 1 && chapter <= chapters.length ? chapter : 1;
    const info = display.getDefaultDisplaySync();
    this.scale = uiScale(info.width, info.height, info.densityPixels);
    this.left = (info.width / info.densityPixels - UI_WIDTH * this.scale) / 2;
    this.top = (info.height / info.densityPixels - UI_HEIGHT * this.scale) / 2;
  }

  build() {
    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/window/background/world_bg.png`))
        .width('100%')
        .height('100%')
        .objectFit(ImageFit.Cover)

      Stack() {
        ForEach(WORLD_CHAPTERS, (rect: UiRect, index: number) => {
          Image($rawfile(`${UI_ROOT}/ui/window/worldmap/${WORLD_CHAPTER_ART[index]}`))
            .width(rect.width * this.scale)
            .height(rect.height * this.scale)
            .position(this.rectPosition(rect))
        }, (_rect: UiRect, index: number) => `island_${index}`)

        Image($rawfile(`${UI_ROOT}/ui/window/worldmap/road.png`))
          .width(543 * this.scale)
          .height(828 * this.scale)
          .position({ x: -266.5 * this.scale, y: -259.05 * this.scale })

        Image($rawfile(`${UI_ROOT}/ui/window/worldmap/plane1.png`))
          .width(205 * this.scale)
          .height(232 * this.scale)
          .position({ x: 22.5 * this.scale, y: 147 * this.scale })
        Image($rawfile(`${UI_ROOT}/ui/window/worldmap/plane2.png`))
          .width(154 * this.scale)
          .height(210 * this.scale)
          .position({ x: 524 * this.scale, y: 796 * this.scale })

        ForEach(WORLD_NODES, (_point: { x: number; y: number }, index: number) => {
          this.buildChapterNode(index);
        }, (_point: { x: number; y: number }, index: number) => `chapter_${index + 1}`)

        if (this.selectedChapter >= 1 && this.selectedChapter <= WORLD_NODES.length) {
          Image($rawfile(`${UI_ROOT}/ui/window/worldmap/level_arrow.png`))
            .width(104 * this.scale)
            .height(96 * this.scale)
            .position({
              x: (WORLD_NODES[this.selectedChapter - 1].x - 52) * this.scale,
              y: (WORLD_NODES[this.selectedChapter - 1].y + 56) * this.scale,
            })
        }

        Image($rawfile(`${UI_ROOT}/ui/window/upgrade/button_back.png`))
          .width(104 * this.scale)
          .height(104 * this.scale)
          .position({ x: 20 * this.scale, y: 14 * this.scale })
          .onClick(() => router.back())

        Image($rawfile(`${UI_ROOT}/ui/window/shop/titleicon.png`))
          .width(435 * this.scale)
          .height(114 * this.scale)
          .position({ x: 157.5 * this.scale, y: 5 * this.scale })

        Text(this.currentChapter().name)
          .fontSize(31 * this.scale)
          .fontWeight(FontWeight.Bold)
          .fontColor('#fff2b8')
          .position({ x: 375 * this.scale, y: 43 * this.scale })
          .translate({ x: '-50%' })
          .textShadow({ radius: 4 * this.scale, color: '#27415b', offsetX: 0, offsetY: 2 * this.scale })

        Text(this.tip || '点击已解锁的章节开始冒险')
          .fontSize(24 * this.scale)
          .fontColor('#d8f2ff')
          .position({ x: 375 * this.scale, y: 1265 * this.scale })
          .translate({ x: '-50%' })
          .textShadow({ radius: 4 * this.scale, color: '#183d63', offsetX: 0, offsetY: 2 * this.scale })
      }
      .width(UI_WIDTH * this.scale)
      .height(UI_HEIGHT * this.scale)
      .position({ x: this.left, y: this.top })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#173f70')
  }

  @Builder
  private buildChapterNode(index: number) {
    const rect = worldNodeRect(index);
    const chapter = chapters[index];
    const unlocked = chapter.startLevel <= this.profile.unlockedLevel;
    const passed = this.profile.completedLevels.includes(`level${chapter.endLevel}`);
    const selected = chapter.id === this.selectedChapter;
    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/window/worldmap/level_unlocked.png`))
        .width(78 * this.scale)
        .height(62 * this.scale)
        .opacity(unlocked ? 1 : 0.45)

      Image($rawfile(`${UI_ROOT}/ui/window/worldmap/${selected ? 'level_current.png' : passed ? 'level_passed.png' : unlocked ? 'level_unlocked.png' : 'level_locked.png'}`))
        .width((selected || passed ? 78 : 68) * this.scale)
        .height((selected || passed ? 67 : 54) * this.scale)
        .offset({ x: 0, y: selected ? -8 * this.scale : 0 })

      Text(`${chapter.id}`)
        .fontSize(25 * this.scale)
        .fontWeight(FontWeight.Bold)
        .fontColor(unlocked ? '#ffffff' : '#d9e3e8')
        .offset({ x: 0, y: selected ? -5 * this.scale : 3 * this.scale })
        .textShadow({ radius: 3 * this.scale, color: '#24445b', offsetX: 0, offsetY: 1 * this.scale })

      if (passed) {
        Image($rawfile(`${UI_ROOT}/ui/window/worldmap/pass_icon.png`))
          .width(69 * this.scale)
          .height(42 * this.scale)
          .position({ x: 54 * this.scale, y: 9 * this.scale })
      }
    }
    .width(rect.width * this.scale)
    .height(rect.height * this.scale)
    .position(this.rectPosition(rect))
    .onClick(() => this.chooseChapter(chapter, unlocked))
  }

  private chooseChapter(chapter: ChapterSummary, unlocked: boolean): void {
    if (!unlocked) {
      this.tip = `完成第 ${chapter.startLevel - 1} 关后解锁`;
      return;
    }
    this.selectedChapter = chapter.id;
    this.tip = '';
    AppStorage.set('worldChapter', chapter.id);
    router.back();
  }

  private currentChapter(): ChapterSummary {
    return chapters.find((chapter: ChapterSummary) => chapter.id === this.selectedChapter) ?? chapters[0];
  }

  private rectPosition(rect: UiRect): { x: number; y: number } {
    return {
      x: (UI_WIDTH / 2 + rect.x - rect.width / 2) * this.scale,
      y: (UI_HEIGHT / 2 + rect.y - rect.height / 2) * this.scale,
    };
  }
}
