import { common } from '@kit.AbilityKit';
import { display, router } from '@kit.ArkUI';
import { ChapterSummary, chapters } from '../game/content';
import { PlayerProfile } from '../game/profile';
import { ProfileStore } from '../game/storage';
import { UI_HEIGHT, UI_ROOT, UI_WIDTH, WORLD_CHAPTERS, WORLD_CHAPTER_ART, WORLD_NODES, UiPoint, UiRect, uiScale, worldNodeRect } from '../ui/uiLayout';

@Entry
@Component
struct WorldMap {
  @State private profile: PlayerProfile = new PlayerProfile();
  @State private selectedChapter: number = 1;
  @State private uiFactor: number = 1;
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
    this.uiFactor = uiScale(info.width, info.height, info.densityPixels);
    this.left = (info.width / info.densityPixels - UI_WIDTH * this.uiFactor) / 2;
    this.top = (info.height / info.densityPixels - UI_HEIGHT * this.uiFactor) / 2;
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
            .width(rect.width * this.uiFactor)
            .height(rect.height * this.uiFactor)
            .position(this.rectPosition(rect))
        }, (_rect: UiRect, index: number) => `island_${index}`)

        Image($rawfile(`${UI_ROOT}/ui/window/worldmap/road.png`))
          .width(543 * this.uiFactor)
          .height(828 * this.uiFactor)
          .position({ x: -266.5 * this.uiFactor, y: -259.05 * this.uiFactor })

        Image($rawfile(`${UI_ROOT}/ui/window/worldmap/plane1.png`))
          .width(205 * this.uiFactor)
          .height(232 * this.uiFactor)
          .position({ x: 22.5 * this.uiFactor, y: 147 * this.uiFactor })
        Image($rawfile(`${UI_ROOT}/ui/window/worldmap/plane2.png`))
          .width(154 * this.uiFactor)
          .height(210 * this.uiFactor)
          .position({ x: 524 * this.uiFactor, y: 796 * this.uiFactor })

        ForEach(WORLD_NODES, (_point: UiPoint, index: number) => {
          this.buildChapterNode(index);
        }, (_point: UiPoint, index: number) => `chapter_${index + 1}`)

        if (this.selectedChapter >= 1 && this.selectedChapter <= WORLD_NODES.length) {
          Image($rawfile(`${UI_ROOT}/ui/window/worldmap/level_arrow.png`))
            .width(104 * this.uiFactor)
            .height(96 * this.uiFactor)
            .position({
              x: (WORLD_NODES[this.selectedChapter - 1].x - 52) * this.uiFactor,
              y: (WORLD_NODES[this.selectedChapter - 1].y + 56) * this.uiFactor,
            })
        }

        Image($rawfile(`${UI_ROOT}/ui/window/upgrade/button_back.png`))
          .width(104 * this.uiFactor)
          .height(104 * this.uiFactor)
          .position({ x: 20 * this.uiFactor, y: 14 * this.uiFactor })
          .onClick(() => router.back())

        Image($rawfile(`${UI_ROOT}/ui/window/shop/titleicon.png`))
          .width(435 * this.uiFactor)
          .height(114 * this.uiFactor)
          .position({ x: 157.5 * this.uiFactor, y: 5 * this.uiFactor })

        Text(this.currentChapter().name)
          .fontSize(31 * this.uiFactor)
          .fontWeight(FontWeight.Bold)
          .fontColor('#fff2b8')
          .position({ x: 375 * this.uiFactor, y: 43 * this.uiFactor })
          .translate({ x: '-50%' })
          .textShadow({ radius: 4 * this.uiFactor, color: '#27415b', offsetX: 0, offsetY: 2 * this.uiFactor })

        Text(this.tip || '点击已解锁的章节开始冒险')
          .fontSize(24 * this.uiFactor)
          .fontColor('#d8f2ff')
          .position({ x: 375 * this.uiFactor, y: 1265 * this.uiFactor })
          .translate({ x: '-50%' })
          .textShadow({ radius: 4 * this.uiFactor, color: '#183d63', offsetX: 0, offsetY: 2 * this.uiFactor })
      }
      .width(UI_WIDTH * this.uiFactor)
      .height(UI_HEIGHT * this.uiFactor)
      .position({ x: this.left, y: this.top })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#173f70')
  }

  @Builder
  private buildChapterNode(index: number) {
    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/window/worldmap/level_unlocked.png`))
        .width(78 * this.uiFactor)
        .height(62 * this.uiFactor)
        .opacity(this.nodeUnlocked(index) ? 1 : 0.45)

      Image($rawfile(`${UI_ROOT}/ui/window/worldmap/${this.nodeArtwork(index)}`))
        .width((this.nodeSelected(index) || this.nodePassed(index) ? 78 : 68) * this.uiFactor)
        .height((this.nodeSelected(index) || this.nodePassed(index) ? 67 : 54) * this.uiFactor)
        .offset({ x: 0, y: this.nodeSelected(index) ? -8 * this.uiFactor : 0 })

      Text(`${this.nodeChapter(index).id}`)
        .fontSize(25 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.nodeUnlocked(index) ? '#ffffff' : '#d9e3e8')
        .offset({ x: 0, y: this.nodeSelected(index) ? -5 * this.uiFactor : 3 * this.uiFactor })
        .textShadow({ radius: 3 * this.uiFactor, color: '#24445b', offsetX: 0, offsetY: 1 * this.uiFactor })

      if (this.nodePassed(index)) {
        Image($rawfile(`${UI_ROOT}/ui/window/worldmap/pass_icon.png`))
          .width(69 * this.uiFactor)
          .height(42 * this.uiFactor)
          .position({ x: 54 * this.uiFactor, y: 9 * this.uiFactor })
      }
    }
    .width(this.nodeRect(index).width * this.uiFactor)
    .height(this.nodeRect(index).height * this.uiFactor)
    .position(this.rectPosition(this.nodeRect(index)))
    .onClick(() => this.chooseNode(index))
  }

  private nodeRect(index: number): UiRect {
    return worldNodeRect(index);
  }

  private nodeChapter(index: number): ChapterSummary {
    return chapters[index];
  }

  private nodeUnlocked(index: number): boolean {
    return this.nodeChapter(index).startLevel <= this.profile.unlockedLevel;
  }

  private nodePassed(index: number): boolean {
    return this.profile.completedLevels.includes(`level${this.nodeChapter(index).endLevel}`);
  }

  private nodeSelected(index: number): boolean {
    return this.nodeChapter(index).id === this.selectedChapter;
  }

  private nodeArtwork(index: number): string {
    if (this.nodeSelected(index)) {
      return 'level_current.png';
    }
    if (this.nodePassed(index)) {
      return 'level_passed.png';
    }
    return this.nodeUnlocked(index) ? 'level_unlocked.png' : 'level_locked.png';
  }

  private chooseNode(index: number): void {
    this.chooseChapter(this.nodeChapter(index), this.nodeUnlocked(index));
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

  private rectPosition(rect: UiRect): UiPoint {
    return {
      x: (UI_WIDTH / 2 + rect.x - rect.width / 2) * this.uiFactor,
      y: (UI_HEIGHT / 2 + rect.y - rect.height / 2) * this.uiFactor,
    };
  }
}
