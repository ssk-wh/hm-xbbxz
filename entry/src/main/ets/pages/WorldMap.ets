import { common } from '@kit.AbilityKit';
import { display, router } from '@kit.ArkUI';
import { ChapterSummary, chapters } from '../game/content';
import { PlayerProfile } from '../game/profile';
import { ProfileStore } from '../game/storage';
import {
  UI_HEIGHT,
  UI_ROOT,
  UI_WIDTH,
  UiPoint,
  UiRect,
  WORLD_ISLANDS,
  WorldIsland,
  worldNodeCenter,
} from '../ui/uiLayout';

/** 顶栏返回圆钮（0.12.30 实测：design 15,47,98×107）。 */
const BACK_BUTTON: UiRect = { x: 15, y: 47, width: 98, height: 107 };
/** 顶栏蓝色「世界」绶带（实测尾巴 156~594，高 114，贴顶）。 */
const TITLE_BANNER: UiRect = { x: 156, y: 58, width: 438, height: 114 };
/** 「世界」文字中心（贴顶，不随画布高度变化）。 */
const TITLE_TEXT: UiPoint = { x: 375, y: 115 };
/** 当前关箭头：原生 94×114，位于节点中心上方 110。 */
const ARROW_WIDTH = 94;
const ARROW_HEIGHT = 114;
const ARROW_OFFSET_Y = 110;
/** 节点盾徽原生尺寸。 */
const CURRENT_NODE_WIDTH = 92;
const CURRENT_NODE_HEIGHT = 94;
const PASSED_NODE_WIDTH = 51;
const PASSED_NODE_HEIGHT = 48;

/** 章节在世界地图上的三种状态，对应原版 STATUS_CURRENT / PASSED / LOCKED。 */
type ChapterStatus = 'current' | 'passed' | 'locked';

@Entry
@Component
struct WorldMap {
  @State private profile: PlayerProfile = new PlayerProfile();
  @State private selectedChapter: number = 1;
  @State private uiFactor: number = 1;
  @State private designHeight: number = UI_HEIGHT;
  @State private left: number = 0;
  @State private top: number = 0;
  private store: ProfileStore | undefined;

  aboutToAppear(): void {
    this.store = new ProfileStore(getContext(this) as common.Context);
    this.profile = this.store.load();
    const params = router.getParams() as Record<string, string>;
    const requested = params ? Number(params['chapter']) : 0;
    this.selectedChapter = requested >= 1 && requested <= chapters.length ? requested : this.currentChapterId();
    const info = display.getDefaultDisplaySync();
    const vpWidth = info.width / info.densityPixels;
    const vpHeight = info.height / info.densityPixels;
    this.uiFactor = vpWidth / UI_WIDTH;
    this.designHeight = vpHeight / this.uiFactor;
    this.left = 0;
    this.top = 0;
  }

  build() {
    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/window/background/world_bg.png`))
        .width('100%')
        .height('100%')
        .objectFit(ImageFit.Cover)

      Stack() {
        // 浮岛：顺序即层级，chapter1 最后绘制压在最上面。
        ForEach(WORLD_ISLANDS, (island: WorldIsland) => {
          Image($rawfile(`${UI_ROOT}/ui/window/worldmap/${island.art}`))
            .width(island.width * this.uiFactor)
            .height(island.height * this.uiFactor)
            .position(this.centeredPosition(island.x, island.y, island.width, island.height))
        }, (island: WorldIsland) => island.art)

        // 16 个章节节点：未解锁位置由浮岛自带的石台表示，与 0.12.30 一致。
        // 原版 0.12.30 不显示 road.png 虚线路径，也不在静态帧里出现飞机装饰。
        ForEach(chapters, (chapter: ChapterSummary, index: number) => {
          this.buildChapterNode(chapter, index);
        }, (chapter: ChapterSummary) => `chapter_${chapter.id}`)

        // 顶栏贴顶，不随动态画布下移。
        Image($rawfile(`${UI_ROOT}/ui/window/upgrade/button_back.png`))
          .width(BACK_BUTTON.width * this.uiFactor)
          .height(BACK_BUTTON.height * this.uiFactor)
          .position({ x: BACK_BUTTON.x * this.uiFactor, y: BACK_BUTTON.y * this.uiFactor })
          .onClick(() => router.back())

        Image($rawfile(`${UI_ROOT}/ui/window/shop/titleicon.png`))
          .width(TITLE_BANNER.width * this.uiFactor)
          .height(TITLE_BANNER.height * this.uiFactor)
          .position({ x: TITLE_BANNER.x * this.uiFactor, y: TITLE_BANNER.y * this.uiFactor })

        Text('世界')
          .fontSize(48 * this.uiFactor)
          .fontWeight(FontWeight.Bold)
          .fontColor('#ffffff')
          .position({ x: TITLE_TEXT.x * this.uiFactor, y: TITLE_TEXT.y * this.uiFactor })
          .translate({ x: '-50%', y: '-50%' })
          .textShadow({ radius: 3 * this.uiFactor, color: '#1b4f8a', offsetX: 0, offsetY: 2 * this.uiFactor })
      }
      .width(UI_WIDTH * this.uiFactor)
      .height(this.designHeight * this.uiFactor)
      .position({ x: this.left, y: this.top })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#1a63a8')
  }

  @Builder
  private buildChapterNode(chapter: ChapterSummary, index: number) {
    if (this.chapterStatus(chapter) === 'current') {
      Image($rawfile(`${UI_ROOT}/ui/window/worldmap/level_current.png`))
        .width(CURRENT_NODE_WIDTH * this.uiFactor)
        .height(CURRENT_NODE_HEIGHT * this.uiFactor)
        .position(this.nodePosition(index, CURRENT_NODE_WIDTH, CURRENT_NODE_HEIGHT))
        .onClick(() => this.enterChapter(chapter))
      Image($rawfile(`${UI_ROOT}/ui/window/worldmap/level_arrow.png`))
        .width(ARROW_WIDTH * this.uiFactor)
        .height(ARROW_HEIGHT * this.uiFactor)
        .position(this.arrowPosition(index))
        .hitTestBehavior(HitTestMode.None)
    } else if (this.chapterStatus(chapter) === 'passed') {
      Image($rawfile(`${UI_ROOT}/ui/window/worldmap/level_passed.png`))
        .width(PASSED_NODE_WIDTH * this.uiFactor)
        .height(PASSED_NODE_HEIGHT * this.uiFactor)
        .position(this.nodePosition(index, PASSED_NODE_WIDTH, PASSED_NODE_HEIGHT))
        .hitTestBehavior(HitTestMode.None)
    }
  }

  private chapterStatus(chapter: ChapterSummary): ChapterStatus {
    if (this.profile.unlockedLevel > chapter.endLevel) {
      return 'passed';
    }
    if (this.profile.unlockedLevel >= chapter.startLevel) {
      return 'current';
    }
    return 'locked';
  }

  private currentChapterId(): number {
    for (const chapter of chapters) {
      if (this.chapterStatus(chapter) === 'current') {
        return chapter.id;
      }
    }
    return chapters.length > 0 ? chapters[chapters.length - 1].id : 1;
  }

  /** 把「相对画布中心、Unity 向上」的中心矩形换算成 ArkUI 左上角坐标。 */
  private centeredPosition(px: number, py: number, width: number, height: number): UiPoint {
    return {
      x: (UI_WIDTH / 2 + px - width / 2) * this.uiFactor,
      y: (this.designHeight / 2 - py - height / 2) * this.uiFactor,
    };
  }

  private nodePosition(index: number, width: number, height: number): UiPoint {
    const center = worldNodeCenter(index);
    return this.centeredPosition(center.x, center.y, width, height);
  }

  private arrowPosition(index: number): UiPoint {
    const center = worldNodeCenter(index);
    return this.centeredPosition(
      center.x,
      center.y + ARROW_OFFSET_Y,
      ARROW_WIDTH,
      ARROW_HEIGHT,
    );
  }

  private enterChapter(chapter: ChapterSummary): void {
    this.selectedChapter = chapter.id;
    AppStorage.set('worldChapter', chapter.id);
    router.back();
  }
}
