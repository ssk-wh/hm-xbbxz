import { BusinessError } from '@kit.BasicServicesKit';
import { common } from '@kit.AbilityKit';
import { display } from '@kit.ArkUI';
import { router } from '@kit.ArkUI';
import { ChapterSummary, chapters, enemyDefinitions, heroDefinitions, levels, skills, towerDefinitions } from '../game/content';
import { HeroDefinition, LevelDefinition, SkillDefinition, TowerDefinition } from '../game/model';
import { PlayerProfile } from '../game/profile';
import { ProfileStore } from '../game/storage';
import { UI_HEIGHT, UI_ROOT, UI_WIDTH, UiRect, formatCoins, heroAnimation, heroAnimationDisplaySize, heroAnimationFrames, heroPortrait } from '../ui/uiLayout';
import { CODEX_CELL_COUNT, CODEX_GRID, MORE_DRAWER_BUTTON, SETTINGS_PILL, SETTINGS_ROWS, SKILL_ROW_HEIGHT, SettingsRowDefinition, codexCellRect, panelCloseRect, panelContentRect, panelFrame, panelOrigin, panelRibbonRect, skillRowMetric } from '../ui/panelLayout';
import { OfflineIncome, computeOfflineIncome, emptyOfflineIncome, formatOfflineDuration } from '../game/offlineIncome';
import { GUIDE_BADGE, GUIDE_BUBBLE, GUIDE_TEXT, guideBadgeRect, guideBubbleRect, guideFingerRect, guideRingRect } from '../ui/guideLayout';
import { levelToScreen, padScreenSize } from '../ui/entrancePads';

type EntrancePanel = '' | 'hero' | 'skill' | 'settings' | 'shop' | 'upgrade' | 'codex' | 'offline';

/** 情报归档：一种敌人及其首次出现关卡（首次出现关卡小于等于已解锁关卡即视为已知）。 */
interface EnemyCodexRow {
  enemyId: string;
  name: string;
  asset: string;
  firstLevel: number;
}

interface CodexEntry extends EnemyCodexRow {
  known: boolean;
}

/** 首屏塔位底座的屏幕几何（设计坐标，未乘 uiFactor）。 */
interface PadView {
  x: number;
  y: number;
  halfWidth: number;
  halfHeight: number;
}

@Entry
@Component
struct Index {
  @State private profile: PlayerProfile = new PlayerProfile();
  @State private selectedChapter: number = 1;
  @State private selectedLevel: number = 1;
  @State private panel: EntrancePanel = '';
  @State private moreOpen: boolean = false;
  /** 主菜单打开时结算出的离线收益；coins 为 0 表示没有弹窗。 */
  @State private offline: OfflineIncome = emptyOfflineIncome();
  @State private codexPage: number = 0;
  @State private tip: string = '';
  @State private uiFactor: number = 1;
  @State private designHeight: number = UI_HEIGHT;
  @State private left: number = 0;
  @State private top: number = 0;
  private store: ProfileStore | undefined;
  /** 敌人首次出现关卡只算一次（1800 关 × 每关多条波次，不能每帧重算）。 */
  private codexOrder: EnemyCodexRow[] | undefined;

  onPageHide(): void {
    // 离开主菜单（进战斗、切后台）时记录时间，下次回主菜单结算离线收益。
    this.profile.lastSeenAt = Date.now();
    this.saveProfile();
  }

  aboutToAppear(): void {
    this.store = new ProfileStore(getContext(this) as common.Context);
    this.profile = this.store.load();
    const params = router.getParams() as Record<string, string>;
    const requested = params ? Number(params['chapter']) : 0;
    const saved = AppStorage.get<number>('worldChapter') ?? 0;
    this.selectedChapter = requested >= 1 && requested <= chapters.length ? requested :
      saved >= 1 && saved <= chapters.length ? saved : 1;
    AppStorage.set('worldChapter', this.selectedChapter);
    const chapter = this.currentChapter();
    this.selectedLevel = Math.max(chapter.startLevel, Math.min(this.profile.unlockedLevel, chapter.endLevel));
    this.settleOfflineIncome();
    this.updateLayout();
  }

  /** 原版 `ui/window/offline`：离开 ≥5 分钟回主菜单时弹出离线收益。 */
  private settleOfflineIncome(): void {
    const pending = computeOfflineIncome(this.profile.lastSeenAt, Date.now(), Math.max(1, this.profile.unlockedLevel));
    this.profile.lastSeenAt = Date.now();
    this.saveProfile();
    if (pending.coins > 0) {
      this.offline = pending;
      this.panel = 'offline';
    }
  }

  /** 领取离线收益：直接入账（离线版没有广告三倍）。 */
  private claimOfflineIncome(): void {
    const amount = this.offline.coins;
    if (amount > 0) {
      this.profile.coins += amount;
      this.saveProfile();
    }
    this.offline = emptyOfflineIncome();
    this.panel = '';
  }

  build() {
    Stack() {
      Image($rawfile(this.selectedLevelDefinition().backgroundAsset))
        .width('100%')
        .height('100%')
        .objectFit(ImageFit.Cover)

      this.buildEntrancePads()

      Stack() {
        this.buildLevelStrip()
        this.buildLeftMenu()
        this.buildRightMenu()
        this.buildBottomMenu()

        if (this.moreOpen) {
          this.buildMoreDrawer()
        }

        // 原版首屏引导（本地驱动，完成一次后不再出现）。
        if (!this.profile.entranceGuideCompleted && this.panel === '' && !this.moreOpen) {
          this.buildEntranceGuide()
        }

        if (this.tip !== '') {
          Text(this.tip)
            .fontSize(24 * this.uiFactor)
            .fontColor('#fff5d5')
            .backgroundColor('#CC21384F')
            .borderRadius(18 * this.uiFactor)
            .padding({ left: 24 * this.uiFactor, right: 24 * this.uiFactor, top: 12 * this.uiFactor, bottom: 12 * this.uiFactor })
            .position({ x: 375 * this.uiFactor, y: this.designHeight * 0.64 * this.uiFactor })
            .translate({ x: '-50%' })
        }

        if (this.panel !== '') {
          this.buildPanel()
        }
      }
      .width(UI_WIDTH * this.uiFactor)
      .height(this.designHeight * this.uiFactor)
      .position({ x: this.left, y: this.top })

      Image($rawfile(`${UI_ROOT}/ui/window/entrance/boarder.png`))
        .width('100%')
        .height(222 * this.uiFactor)
        .objectFit(ImageFit.Fill)
        .position({ x: 0, y: 0 })
        .hitTestBehavior(HitTestMode.None)
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/boarder.png`))
        .width('100%')
        .height(222 * this.uiFactor)
        .objectFit(ImageFit.Fill)
        .position({ x: 0, y: '100%' })
        .translate({ y: '-100%' })
        .rotate({ angle: 180 })
        .hitTestBehavior(HitTestMode.None)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#173f70')
    // 原版沉浸式：画面顶到状态栏、底到导航条，不留安全区白边。
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }

  @Builder
  private buildEntrancePads() {
    // 原版首屏的关卡塔位底座是运行时按 MapData.slots 摆的（4K 底图里没有），
    // 这里按与战斗渲染器相同的裁切公式把它们画回去。
    ForEach(this.entrancePadViews(), (pad: PadView, index: number) => {
      Stack() {
        Ellipse()
          .width(pad.halfWidth * 2.3 * this.uiFactor)
          .height(pad.halfHeight * 1.9 * this.uiFactor)
          .fill('rgba(24,30,44,0.38)')
          .position({ x: -pad.halfWidth * 1.15 * this.uiFactor, y: -pad.halfHeight * 0.55 * this.uiFactor })
        Polygon()
          .width(pad.halfWidth * 2 * this.uiFactor)
          .height(pad.halfHeight * 2 * this.uiFactor)
          .points([[pad.halfWidth * this.uiFactor, 0],
            [pad.halfWidth * 2 * this.uiFactor, pad.halfHeight * this.uiFactor],
            [pad.halfWidth * this.uiFactor, pad.halfHeight * 2 * this.uiFactor],
            [0, pad.halfHeight * this.uiFactor]])
          .fill('rgba(96,112,206,0.95)')
          .stroke('#cfe0ff')
          .strokeWidth(1.4 * this.uiFactor)
      }
      .width(pad.halfWidth * 2 * this.uiFactor)
      .height(pad.halfHeight * 2 * this.uiFactor)
      .position({
        x: (pad.x - pad.halfWidth) * this.uiFactor,
        y: (pad.y - pad.halfHeight) * this.uiFactor
      })
      .hitTestBehavior(HitTestMode.None)
    }, (pad: PadView, index: number) => `entrance_pad_${index}`)
  }

  @Builder
  private buildLevelStrip() {
    // 原版 rect：level_bg (56.5, top 76.5) 551x96，凹槽中心线与节点中心 107.5 对齐。
    Image($rawfile(`${UI_ROOT}/ui/window/entrance/level_bg.png`))
      .width(551 * this.uiFactor)
      .height(96 * this.uiFactor)
      .position({ x: 56.5 * this.uiFactor, y: 76.5 * this.uiFactor })

    Image($rawfile(`${UI_ROOT}/ui/window/entrance/level_bg_passed.png`))
      .width(this.levelProgressWidth() * this.uiFactor)
      .height(20 * this.uiFactor)
      .objectFit(ImageFit.Fill)
      .position({ x: 161.8 * this.uiFactor, y: 98.5 * this.uiFactor })

    ForEach(this.visibleLevelOffsets(), (offset: number, index: number) => {
      Stack() {
        if (this.visibleLevelNumber(index) === this.selectedLevel) {
          Image($rawfile(`${UI_ROOT}/ui/window/entrance/level_current.png`))
            .width(100 * this.uiFactor)
            .height(88 * this.uiFactor)
        }
        Image($rawfile(`${UI_ROOT}/ui/window/entrance/${this.usesBossLevelArt(index) ? 'level_normal_boss.png' : 'level.png'}`))
          .width((this.usesBossLevelArt(index) ? 85 : 65) * this.uiFactor)
          .height((this.usesBossLevelArt(index) ? 84 : 66) * this.uiFactor)
          .opacity(this.isUnlocked(this.visibleLevel(index)) ? 1 : 0.55)
        Text(`${this.visibleLevelNumber(index)}`)
          .fontSize((this.visibleLevelNumber(index) === this.selectedLevel ? 46 : 40) * this.uiFactor)
          .fontWeight(FontWeight.Bold)
          .fontColor('#ffffff')
          .offset({ y: 1 * this.uiFactor })
          .textShadow({ radius: 3 * this.uiFactor, color: '#173048', offsetX: 0, offsetY: 2 * this.uiFactor })
      }
      .width(112 * this.uiFactor)
      .height(112 * this.uiFactor)
      .position({ x: (380 + offset - 56) * this.uiFactor, y: 51.5 * this.uiFactor })
      .onClick(() => this.chooseVisibleLevel(index))
    }, (offset: number, index: number) => `level_${this.visibleLevelNumber(index)}_${offset}`)

    if (this.nextLevelIsBoss()) {
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_fight_boss.png`))
        .width(224 * this.uiFactor)
        .height(80 * this.uiFactor)
        .position({ x: 374 * this.uiFactor, y: 135 * this.uiFactor })
        .onClick(() => this.startBossLevel())
    }
  }

  @Builder
  private buildLeftMenu() {
    // 原版 World rect (4.5,1123,136,130)，0.12.30 实测整体比旧 prefab 高约 16。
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
    .onClick(() => router.pushUrl({ url: 'pages/WorldMap', params: { chapter: `${this.selectedChapter}` } }))

    Stack() {
      Text('世界')
        .fontSize(22 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor('#ffffff')
        .textShadow({ radius: 4 * this.uiFactor, color: '#24445b', offsetX: 0, offsetY: 2 * this.uiFactor })
    }
    .width(64 * this.uiFactor)
    .height(30 * this.uiFactor)
    .position({ x: 43 * this.uiFactor, y: 148 * this.uiFactor })
    .hitTestBehavior(HitTestMode.None)

    // World/Arm：原版连接世界与科技的机械臂。
    Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_tech_arm.png`))
      .width(67 * this.uiFactor)
      .height(124 * this.uiFactor)
      .position({ x: 12.3 * this.uiFactor, y: 152.1 * this.uiFactor })
      .hitTestBehavior(HitTestMode.None)

    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_tech.png`))
        .width(99 * this.uiFactor)
        .height(99 * this.uiFactor)
      Stack() {
        Text('科技')
          .fontSize(22 * this.uiFactor)
          .fontWeight(FontWeight.Bold)
          .fontColor('#ffffff')
          .textShadow({ radius: 4 * this.uiFactor, color: '#24445b', offsetX: 0, offsetY: 2 * this.uiFactor })
      }
      .width(64 * this.uiFactor)
      .height(30 * this.uiFactor)
      .position({ x: 10.9 * this.uiFactor, y: 56 * this.uiFactor })
    }
    .width(99 * this.uiFactor)
    .height(99 * this.uiFactor)
    .position({ x: 12.5 * this.uiFactor, y: 229.4 * this.uiFactor })
    .onClick(() => this.showTip('科技树将在后续版本接入'))
  }

  @Builder
  private buildRightMenu() {
    // 原版 Top/Right/Skill (580.5,1094,109,114)：未解锁时下方显示绿色「61关解锁」。
    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/window/skill/skill_button_bg_new.png`))
        .width(109 * this.uiFactor)
        .height(114 * this.uiFactor)
      Stack() {
        Image($rawfile(heroPortrait(this.currentHero().id)))
          .width(66 * this.uiFactor)
          .height(66 * this.uiFactor)
      }
      .width(66 * this.uiFactor)
      .height(66 * this.uiFactor)
      .borderRadius(33 * this.uiFactor)
      .clip(true)
      .offset({ y: -3 * this.uiFactor })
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
    .onClick(() => {
      this.panel = 'skill';
    })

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
    .onClick(() => {
      // 原版「更多」是右侧抽屉：展开后出现「设置」「档案」两个入口（点击更多.png）。
      this.moreOpen = !this.moreOpen;
    })
  }

  @Builder
  private buildBottomMenu() {
    // 原版底部操作栏：以 1334 画布贴底（y+10），高屏时整体下移 bottomOffset。
    Image($rawfile(`${UI_ROOT}/ui/window/entrance/bottom_menu_bg.png`))
      .width(703 * this.uiFactor)
      .height(139 * this.uiFactor)
      .position({ x: 25.5 * this.uiFactor, y: (1185 + this.bottomOffset()) * this.uiFactor })

    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_upgrade_arm.png`))
        .width(28 * this.uiFactor)
        .height(75 * this.uiFactor)
        .position({ x: 2.2 * this.uiFactor, y: 61 * this.uiFactor })
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_upgrade_1.png`))
        .width(126 * this.uiFactor)
        .height(136 * this.uiFactor)
        .position({ x: 12 * this.uiFactor, y: 0 })
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_upgrade_title.png`))
        .width(155 * this.uiFactor)
        .height(62 * this.uiFactor)
        .position({ x: 12.5 * this.uiFactor, y: 93 * this.uiFactor })
      Text('炮塔')
        .width(155 * this.uiFactor)
        .height(30 * this.uiFactor)
        .textAlign(TextAlign.Center)
        .fontSize(22 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor('#ffffff')
        .position({ x: 12.5 * this.uiFactor, y: 109 * this.uiFactor })
        .textShadow({ radius: 3 * this.uiFactor, color: '#24445b', offsetX: 0, offsetY: 2 * this.uiFactor })
    }
    .width(168 * this.uiFactor)
    .height(140 * this.uiFactor)
    .position({ x: 0 * this.uiFactor, y: (1161.5 + this.bottomOffset()) * this.uiFactor })
    .onClick(() => {
      this.finishEntranceGuide();
      this.panel = 'upgrade';
    })

    Stack() {
      Text('00:00:00')
        .width(100 * this.uiFactor)
        .height(26 * this.uiFactor)
        .textAlign(TextAlign.Center)
        .fontSize(24 * this.uiFactor)
        .fontColor('#ffffff')
        .position({ x: 5 * this.uiFactor, y: 0 })
        .textShadow({ radius: 3 * this.uiFactor, color: '#24445b', offsetX: 0, offsetY: 2 * this.uiFactor })
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_furry.png`))
        .width(154 * this.uiFactor)
        .height(101 * this.uiFactor)
        .position({ x: 0, y: 25.8 * this.uiFactor })
      Text('攻击x2')
        .width(100 * this.uiFactor)
        .height(36 * this.uiFactor)
        .textAlign(TextAlign.Center)
        .fontSize(30 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor('#ffffff')
        .position({ x: 35 * this.uiFactor, y: 64.3 * this.uiFactor })
        .textShadow({ radius: 3 * this.uiFactor, color: '#24445b', offsetX: 0, offsetY: 2 * this.uiFactor })
    }
    .width(154 * this.uiFactor)
    .height(127 * this.uiFactor)
    .position({ x: 134 * this.uiFactor, y: (1192.2 + this.bottomOffset()) * this.uiFactor })
    .onClick(() => this.showTip('离线版不含联网限时增益'))

    Stack() {
      Text('00:00:00')
        .width(100 * this.uiFactor)
        .height(26 * this.uiFactor)
        .textAlign(TextAlign.Center)
        .fontSize(24 * this.uiFactor)
        .fontColor('#ffffff')
        .position({ x: 48.5 * this.uiFactor, y: 0 })
        .textShadow({ radius: 3 * this.uiFactor, color: '#24445b', offsetX: 0, offsetY: 2 * this.uiFactor })
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_turbo.png`))
        .width(153 * this.uiFactor)
        .height(101 * this.uiFactor)
        .position({ x: 0, y: 25.5 * this.uiFactor })
      Text('收益x2')
        .width(100 * this.uiFactor)
        .height(36 * this.uiFactor)
        .textAlign(TextAlign.Center)
        .fontSize(30 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor('#ffffff')
        .position({ x: 18.5 * this.uiFactor, y: 64 * this.uiFactor })
        .textShadow({ radius: 3 * this.uiFactor, color: '#24445b', offsetX: 0, offsetY: 2 * this.uiFactor })
    }
    .width(153 * this.uiFactor)
    .height(126 * this.uiFactor)
    .position({ x: 462.5 * this.uiFactor, y: (1192.5 + this.bottomOffset()) * this.uiFactor })
    .onClick(() => this.showTip('离线版不含联网限时增益'))

    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/coin_bg.png`))
        .width(244 * this.uiFactor)
        .height(59 * this.uiFactor)
        .position({ x: 2 * this.uiFactor, y: 0 })
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/icon_coin.png`))
        .width(45 * this.uiFactor)
        .height(45 * this.uiFactor)
        .position({ x: 31.5 * this.uiFactor, y: 4 * this.uiFactor })
      Text(formatCoins(this.profile.coins))
        .width(115 * this.uiFactor)
        .height(30 * this.uiFactor)
        .textAlign(TextAlign.Center)
        .fontSize(30 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor('#fff6cf')
        .position({ x: 66.5 * this.uiFactor, y: 8.5 * this.uiFactor })
        .textShadow({ radius: 3 * this.uiFactor, color: '#3a2a12', offsetX: 0, offsetY: 2 * this.uiFactor })
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_construct.png`))
        .width(248 * this.uiFactor)
        .height(87 * this.uiFactor)
        .position({ x: 0, y: 64 * this.uiFactor })
      Text('LV.1')
        .width(120 * this.uiFactor)
        .height(40 * this.uiFactor)
        .textAlign(TextAlign.Center)
        .fontSize(26 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor('#ffffff')
        .position({ x: 64 * this.uiFactor, y: 66.5 * this.uiFactor })
        .textShadow({ radius: 3 * this.uiFactor, color: '#7a4a12', offsetX: 0, offsetY: 2 * this.uiFactor })
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/icon_coin.png`))
        .width(45 * this.uiFactor)
        .height(45 * this.uiFactor)
        .position({ x: 76.5 * this.uiFactor, y: 100.6 * this.uiFactor })
      Text('5')
        .width(65 * this.uiFactor)
        .height(50 * this.uiFactor)
        .textAlign(TextAlign.Center)
        .fontSize(40 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor('#ffffff')
        .position({ x: 111.1 * this.uiFactor, y: 95.2 * this.uiFactor })
        .textShadow({ radius: 3 * this.uiFactor, color: '#7a4a12', offsetX: 0, offsetY: 2 * this.uiFactor })
    }
    .width(248 * this.uiFactor)
    .height(151 * this.uiFactor)
    .position({ x: 251 * this.uiFactor, y: (1147 + this.bottomOffset()) * this.uiFactor })
    .onClick(() => this.startSelectedLevel())

    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_shop_arm.png`))
        .width(28 * this.uiFactor)
        .height(76 * this.uiFactor)
        .position({ x: 137.3 * this.uiFactor, y: 65.5 * this.uiFactor })
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_shop_1.png`))
        .width(126 * this.uiFactor)
        .height(136 * this.uiFactor)
        .position({ x: 29.5 * this.uiFactor, y: 0 })
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_shop_title.png`))
        .width(155 * this.uiFactor)
        .height(62 * this.uiFactor)
        .position({ x: 0, y: 98 * this.uiFactor })
      Text('商店')
        .width(155 * this.uiFactor)
        .height(30 * this.uiFactor)
        .textAlign(TextAlign.Center)
        .fontSize(22 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor('#ffffff')
        .position({ x: 0, y: 114 * this.uiFactor })
        .textShadow({ radius: 3 * this.uiFactor, color: '#24445b', offsetX: 0, offsetY: 2 * this.uiFactor })
    }
    .width(168 * this.uiFactor)
    .height(160 * this.uiFactor)
    .position({ x: 582.5 * this.uiFactor, y: (1156.5 + this.bottomOffset()) * this.uiFactor })
    .onClick(() => {
      this.panel = 'shop';
    })
  }

  private heroAnimationImages(heroId: string): ImageFrameInfo[] {
    const frames: ImageFrameInfo[] = [];
    for (const path of heroAnimationFrames(heroId)) {
      frames.push({ src: $rawfile(path) });
    }
    return frames;
  }

  @Builder
  private buildHeroAnimation(heroId: string, size: number, borderWidth: number, borderColor: string) {
    Stack() {
      ImageAnimator()
        .images(this.heroAnimationImages(heroId))
        .state(AnimationStatus.Running)
        .duration(heroAnimation(heroId)?.duration ?? 1000)
        .iterations(-1)
        .fixedSize(true)
        .width(heroAnimationDisplaySize(heroId, size).width)
        .height(heroAnimationDisplaySize(heroId, size).height)
    }
    .width(size)
    .height(size)
    .borderRadius(size / 2)
    .border({ width: borderWidth, color: borderColor })
    .clip(true)
  }

  @Builder
  private buildMoreDrawer() {
    // 原版「更多」抽屉：右侧竖排「设置」「档案」两个绿色方块入口（点击更多.png）。
    Stack() {
      Stack() {
        Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_menu.png`))
          .width(MORE_DRAWER_BUTTON.width * this.uiFactor)
          .height(MORE_DRAWER_BUTTON.height * this.uiFactor)
          .objectFit(ImageFit.Contain)
        Text('设置')
          .width(MORE_DRAWER_BUTTON.width * this.uiFactor)
          .height(26 * this.uiFactor)
          .textAlign(TextAlign.Center)
          .fontSize(22 * this.uiFactor)
          .fontWeight(FontWeight.Bold)
          .fontColor('#ffffff')
          .textShadow({ radius: 3 * this.uiFactor, color: '#1c3f7a', offsetX: 0, offsetY: 2 * this.uiFactor })
          .position({ x: 0, y: 82 * this.uiFactor })
      }
      .width(MORE_DRAWER_BUTTON.width * this.uiFactor)
      .height(MORE_DRAWER_BUTTON.height * this.uiFactor)
      .position({ x: MORE_DRAWER_BUTTON.x * this.uiFactor, y: MORE_DRAWER_BUTTON.y * this.uiFactor })
      .onClick(() => {
        this.moreOpen = false;
        this.panel = 'settings';
      })

      Stack() {
        Image($rawfile(`${UI_ROOT}/ui/window/entrance/record_icon.png`))
          .width(MORE_DRAWER_BUTTON.width * this.uiFactor)
          .height(MORE_DRAWER_BUTTON.height * this.uiFactor)
          .objectFit(ImageFit.Contain)
        Text('档案')
          .width(MORE_DRAWER_BUTTON.width * this.uiFactor)
          .height(26 * this.uiFactor)
          .textAlign(TextAlign.Center)
          .fontSize(22 * this.uiFactor)
          .fontWeight(FontWeight.Bold)
          .fontColor('#ffffff')
          .textShadow({ radius: 3 * this.uiFactor, color: '#1c3f7a', offsetX: 0, offsetY: 2 * this.uiFactor })
          .position({ x: 0, y: 82 * this.uiFactor })
      }
      .width(MORE_DRAWER_BUTTON.width * this.uiFactor)
      .height(MORE_DRAWER_BUTTON.height * this.uiFactor)
      .position({ x: MORE_DRAWER_BUTTON.x * this.uiFactor, y: (MORE_DRAWER_BUTTON.y + MORE_DRAWER_BUTTON.height + 8) * this.uiFactor })
      .onClick(() => {
        this.moreOpen = false;
        this.codexPage = 0;
        this.panel = 'codex';
      })
    }
    .width(750 * this.uiFactor)
    .height(this.designHeight * this.uiFactor)
    .position({ x: 0, y: 0 })
  }

  @Builder
  private buildEntranceGuide() {
    // 原版首屏引导（引导1.png）：光圈圈住「炮塔」、白色气泡写提示、手指指引、技能入口挂红角标。
    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/window/guide/cricleshine.png`))
        .width(guideRingRect(this.designHeight).width * this.uiFactor)
        .height(guideRingRect(this.designHeight).height * this.uiFactor)
        .position({
          x: guideRingRect(this.designHeight).x * this.uiFactor,
          y: guideRingRect(this.designHeight).y * this.uiFactor
        })
        .hitTestBehavior(HitTestMode.None)

      // 气泡尾巴：菱形，压在气泡左下边缘。
      Rect()
        .width(GUIDE_BUBBLE.tailSize * this.uiFactor)
        .height(GUIDE_BUBBLE.tailSize * this.uiFactor)
        .radius(4 * this.uiFactor)
        .fill('#ffffff')
        .stroke('#2f6fb0')
        .strokeWidth(3 * this.uiFactor)
        .rotate({ angle: 45 })
        .position({
          x: (guideBubbleRect(this.designHeight).x + GUIDE_BUBBLE.tailX) * this.uiFactor,
          y: (guideBubbleRect(this.designHeight).y + GUIDE_BUBBLE.height - GUIDE_BUBBLE.tailSize * 0.55) * this.uiFactor
        })
        .hitTestBehavior(HitTestMode.None)

      Rect()
        .width(guideBubbleRect(this.designHeight).width * this.uiFactor)
        .height(guideBubbleRect(this.designHeight).height * this.uiFactor)
        .radius(GUIDE_BUBBLE.radius * this.uiFactor)
        .fill('#ffffff')
        .stroke('#2f6fb0')
        .strokeWidth(3 * this.uiFactor)
        .position({
          x: guideBubbleRect(this.designHeight).x * this.uiFactor,
          y: guideBubbleRect(this.designHeight).y * this.uiFactor
        })
        .hitTestBehavior(HitTestMode.None)

      Text(GUIDE_TEXT)
        .width((guideBubbleRect(this.designHeight).width - 44) * this.uiFactor)
        .textAlign(TextAlign.Center)
        .fontSize(27 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor('#20303f')
        .position({
          x: (guideBubbleRect(this.designHeight).x + 22) * this.uiFactor,
          y: (guideBubbleRect(this.designHeight).y + 30) * this.uiFactor
        })
        .hitTestBehavior(HitTestMode.None)

      Image($rawfile(`${UI_ROOT}/ui/window/guide/finger.png`))
        .width(guideFingerRect(this.designHeight).width * this.uiFactor)
        .height(guideFingerRect(this.designHeight).height * this.uiFactor)
        .position({
          x: guideFingerRect(this.designHeight).x * this.uiFactor,
          y: guideFingerRect(this.designHeight).y * this.uiFactor
        })
        .hitTestBehavior(HitTestMode.None)

      // 技能入口右上角红角标（原版为红色感叹号提示）。
      Stack() {
        Circle({ width: GUIDE_BADGE.size * this.uiFactor, height: GUIDE_BADGE.size * this.uiFactor })
          .fill('#e8322b')
          .stroke('#ffffff')
          .strokeWidth(3 * this.uiFactor)
        Text('!')
          .fontSize(30 * this.uiFactor)
          .fontWeight(FontWeight.Bold)
          .fontColor('#ffffff')
      }
      .width(guideBadgeRect().width * this.uiFactor)
      .height(guideBadgeRect().height * this.uiFactor)
      .position({ x: guideBadgeRect().x * this.uiFactor, y: guideBadgeRect().y * this.uiFactor })
      .hitTestBehavior(HitTestMode.None)
    }
    .width(750 * this.uiFactor)
    .height(this.designHeight * this.uiFactor)
    .position({ x: 0, y: 0 })
    .hitTestBehavior(HitTestMode.None)
  }

  @Builder
  private buildPanel() {
    Stack() {
      Rect()
        .width('100%')
        .height('100%')
        .fill('#8C001020')
        .onClick(() => {
          this.panel = '';
        })

      Stack() {
        // 底板：原版窗口是紫色面板 + 蓝色绶带 + 右上红色 X（技能.png / 系统设置1.png）。
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor('#c8c4e6')
          .borderRadius(34 * this.uiFactor)
          .border({ width: 6 * this.uiFactor, color: '#6d7ec6' })
          .shadow({ radius: 22 * this.uiFactor, color: '#99000000', offsetY: 10 * this.uiFactor })

        Image($rawfile(`${UI_ROOT}/ui/window/upgrade/text_bg.png`))
          .width(panelRibbonRect(this.panel).width * this.uiFactor)
          .height(panelRibbonRect(this.panel).height * this.uiFactor)
          .objectFit(ImageFit.Fill)
          .position({ x: panelRibbonRect(this.panel).x * this.uiFactor, y: panelRibbonRect(this.panel).y * this.uiFactor })

        Text(this.panelTitle())
          .width(panelRibbonRect(this.panel).width * this.uiFactor)
          .height(panelRibbonRect(this.panel).height * this.uiFactor)
          .textAlign(TextAlign.Center)
          .fontSize(34 * this.uiFactor)
          .fontWeight(FontWeight.Bold)
          .fontColor('#ffffff')
          .textShadow({ radius: 5 * this.uiFactor, color: '#1c3f7a', offsetX: 0, offsetY: 3 * this.uiFactor })
          .position({ x: panelRibbonRect(this.panel).x * this.uiFactor, y: panelRibbonRect(this.panel).y * this.uiFactor })

        Image($rawfile(`${UI_ROOT}/ui/window/upgrade/button_close.png`))
          .width(panelCloseRect(this.panel).width * this.uiFactor)
          .height(panelCloseRect(this.panel).height * this.uiFactor)
          .objectFit(ImageFit.Contain)
          .position({ x: panelCloseRect(this.panel).x * this.uiFactor, y: panelCloseRect(this.panel).y * this.uiFactor })
          .onClick(() => {
            this.panel = '';
          })

        if (this.panel === 'offline') {
          this.buildOfflinePanel()
        } else if (this.panel === 'skill') {
          this.buildSkillPanel()
        } else if (this.panel === 'settings') {
          this.buildSettingsPanel()
        } else if (this.panel === 'codex') {
          this.buildCodexPanel()
        } else if (this.panel === 'hero') {
          this.buildHeroPanel()
        } else if (this.panel === 'shop') {
          this.buildShopPanel()
        } else {
          this.buildTowerBookPanel()
        }
      }
      .width(panelFrame(this.panel).width * this.uiFactor)
      .height(panelFrame(this.panel).height * this.uiFactor)
      .position({
        x: panelOrigin(this.panel, this.designHeight).x * this.uiFactor,
        y: panelOrigin(this.panel, this.designHeight).y * this.uiFactor
      })
    }
    .width(750 * this.uiFactor)
    .height(this.designHeight * this.uiFactor)
    .position({ x: 0, y: 0 })
  }

  @Builder
  private buildSkillPanel() {
    // 原版技能窗口：4 行「圆图标 + 名称 + 效果说明 + 通关解锁红字」（技能.png）。
    Scroll() {
      Column() {
        ForEach(skills, (skill: SkillDefinition) => {
          this.buildSkillRow(skill)
        }, (skill: SkillDefinition) => skill.id)
      }
      .width('100%')
      .padding({ top: 4 * this.uiFactor, bottom: 8 * this.uiFactor })
    }
    .width(panelContentRect('skill').width * this.uiFactor)
    .height(panelContentRect('skill').height * this.uiFactor)
    .position({ x: panelContentRect('skill').x * this.uiFactor, y: panelContentRect('skill').y * this.uiFactor })
    .scrollBar(BarState.Off)
  }

  @Builder
  private buildSkillRow(skill: SkillDefinition) {
    Stack() {
      Column()
        .width((panelContentRect('skill').width - 8) * this.uiFactor)
        .height((SKILL_ROW_HEIGHT - 14) * this.uiFactor)
        .backgroundColor('#e2dff3')
        .borderRadius(18 * this.uiFactor)
        .border({ width: 3 * this.uiFactor, color: '#b6b0dd' })

      Image($rawfile(skill.asset))
        .width(96 * this.uiFactor)
        .height(96 * this.uiFactor)
        .position({ x: skillRowMetric(panelContentRect('skill').width).iconX * this.uiFactor, y: skillRowMetric(panelContentRect('skill').width).iconY * this.uiFactor })

      Text(skill.name)
        .width(112 * this.uiFactor)
        .height(30 * this.uiFactor)
        .textAlign(TextAlign.Center)
        .fontSize(23 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor('#3c3358')
        .position({ x: 8 * this.uiFactor, y: 118 * this.uiFactor })

      Text(skill.description)
        .width((skillRowMetric(panelContentRect('skill').width).descriptionWidth - 24) * this.uiFactor)
        .fontSize(22 * this.uiFactor)
        .fontColor('#403a5c')
        .lineHeight(31 * this.uiFactor)
        .position({
          x: skillRowMetric(panelContentRect('skill').width).textX * this.uiFactor,
          y: skillRowMetric(panelContentRect('skill').width).descriptionY * this.uiFactor
        })

      Text(this.skillUnlockText(skill))
        .width((skillRowMetric(panelContentRect('skill').width).descriptionWidth - 24) * this.uiFactor)
        .textAlign(TextAlign.Center)
        .fontSize(23 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.skillUnlocked(skill) ? '#3f8a3a' : '#d63a2c')
        .position({
          x: skillRowMetric(panelContentRect('skill').width).textX * this.uiFactor,
          y: skillRowMetric(panelContentRect('skill').width).unlockY * this.uiFactor
        })
    }
    .width('100%')
    .height(SKILL_ROW_HEIGHT * this.uiFactor)
  }

  @Builder
  private buildSettingsPanel() {
    // 原版系统设置：音乐 / 音效 / 高帧率 / 伤害数字，右侧绿色胶囊开关（系统设置1.png）。
    Column() {
      ForEach(SETTINGS_ROWS, (row: SettingsRowDefinition) => {
        Row() {
          Text(row.label)
            .fontSize(29 * this.uiFactor)
            .fontWeight(FontWeight.Bold)
            .fontColor('#332f4d')
          Blank()
          Stack() {
            Text(this.settingValue(row.key) ? '开启' : '关闭')
              .fontSize(25 * this.uiFactor)
              .fontWeight(FontWeight.Bold)
              .fontColor('#ffffff')
              .textShadow({ radius: 3 * this.uiFactor, color: '#2f6a12', offsetX: 0, offsetY: 2 * this.uiFactor })
          }
          .width(SETTINGS_PILL.width * this.uiFactor)
          .height(SETTINGS_PILL.height * this.uiFactor)
          .backgroundColor(this.settingValue(row.key) ? '#63c62a' : '#9aa0ad')
          .borderRadius(26 * this.uiFactor)
          .border({ width: 3 * this.uiFactor, color: this.settingValue(row.key) ? '#3f8f16' : '#6d7480' })
          .onClick(() => this.toggleSetting(row.key))
        }
        .width('100%')
        .height(82 * this.uiFactor)
        .padding({ left: 6 * this.uiFactor, right: 6 * this.uiFactor })
      }, (row: SettingsRowDefinition) => row.key)

      Text('离线版：不联网、不登录、不充值；音乐与音效在本机播放，高帧率与伤害数字立即生效。')
        .width('100%')
        .fontSize(21 * this.uiFactor)
        .fontColor('#585079')
        .lineHeight(30 * this.uiFactor)
        .margin({ top: 18 * this.uiFactor })
      Text(`已解锁关卡：${Math.min(this.profile.unlockedLevel, levels.length)} / ${levels.length}`)
        .width('100%')
        .fontSize(21 * this.uiFactor)
        .fontColor('#585079')
        .margin({ top: 8 * this.uiFactor })
    }
    .width(panelContentRect('settings').width * this.uiFactor)
    .height(panelContentRect('settings').height * this.uiFactor)
    .position({ x: panelContentRect('settings').x * this.uiFactor, y: panelContentRect('settings').y * this.uiFactor })
    .padding({ left: 12 * this.uiFactor, right: 12 * this.uiFactor, top: 6 * this.uiFactor })
  }

  @Builder
  private buildOfflinePanel() {
    // 原版离线收益弹窗（1080×2340 实拍 orig_main 同源）：紫色内容块 + 金币 + 领取按钮。
    Column() {
      Column() {
        Text('离线期间你获得了')
          .width('100%')
          .textAlign(TextAlign.Center)
          .fontSize(30 * this.uiFactor)
          .fontWeight(FontWeight.Bold)
          .fontColor('#33304d')
          .margin({ top: 6 * this.uiFactor })

        Stack() {
          Column()
            .width(150 * this.uiFactor)
            .height(150 * this.uiFactor)
            .backgroundColor('#f7d978')
            .borderRadius(22 * this.uiFactor)
            .border({ width: 5 * this.uiFactor, color: '#b96bd8' })
          Text(`x${this.offline.coins}`)
            .fontSize(34 * this.uiFactor)
            .fontWeight(FontWeight.Bold)
            .fontColor('#5a3a00')
            .textShadow({ radius: 4 * this.uiFactor, color: '#fff4c2', offsetX: 0, offsetY: 2 * this.uiFactor })
            .offset({ y: 44 * this.uiFactor })
        }
        .width(150 * this.uiFactor)
        .height(132 * this.uiFactor)
        .margin({ top: 24 * this.uiFactor })

        Text(`离开 ${formatOfflineDuration(this.offline.seconds)} · 每分钟 ${this.offline.rate.toFixed(2)} 金币`)
          .width('100%')
          .textAlign(TextAlign.Center)
          .fontSize(22 * this.uiFactor)
          .fontColor('#5b5478')
          .margin({ top: 14 * this.uiFactor })

        if (this.offline.capped) {
          Text('离线收益最多累计 4 小时')
            .width('100%')
            .textAlign(TextAlign.Center)
            .fontSize(21 * this.uiFactor)
            .fontColor('#8a5a2a')
        }

        Text('领取')
          .width(422 * this.uiFactor)
          .height(96 * this.uiFactor)
          .textAlign(TextAlign.Center)
          .fontSize(38 * this.uiFactor)
          .fontWeight(FontWeight.Bold)
          .fontColor('#453000')
          .textShadow({ radius: 4 * this.uiFactor, color: '#fff0b8', offsetX: 0, offsetY: 3 * this.uiFactor })
          .backgroundColor('#ffcf4a')
          .borderRadius(26 * this.uiFactor)
          .border({ width: 4 * this.uiFactor, color: '#c58a12' })
          .margin({ top: 20 * this.uiFactor })
          .onClick(() => this.claimOfflineIncome())
      }
      .width('100%')
      .height(352 * this.uiFactor)
      .backgroundColor('#cfcbe6')
      .borderRadius(24 * this.uiFactor)
      .border({ width: 3 * this.uiFactor, color: '#9f9ac8' })
      .padding({ left: 14 * this.uiFactor, right: 14 * this.uiFactor })
    }
    .width(panelContentRect('offline').width * this.uiFactor)
    .height(panelContentRect('offline').height * this.uiFactor)
    .position({ x: panelContentRect('offline').x * this.uiFactor, y: panelContentRect('offline').y * this.uiFactor })
    .padding({ top: 6 * this.uiFactor })
  }

  @Builder
  private buildCodexPanel() {
    // 原版情报归档：3×3 WANTED 海报格，未知敌人显示黑色剪影（情报归档.png）。
    Column() {
      Row() {
        Text(`已知怪物：${this.knownEnemyCount()}`)
          .fontSize(24 * this.uiFactor)
          .fontWeight(FontWeight.Bold)
          .fontColor('#3a3560')
        Blank()
        Text(`${this.codexPage + 1}/${this.codexPageCount()}`)
          .fontSize(22 * this.uiFactor)
          .fontColor('#585079')
      }
      .width('100%')
      .padding({ left: 10 * this.uiFactor, right: 10 * this.uiFactor, bottom: 8 * this.uiFactor })

      Column() {
        ForEach([0, 1, 2], (rowIndex: number) => {
          Row() {
            ForEach([0, 1, 2], (columnIndex: number) => {
              this.buildCodexCell(this.codexCellEntry(rowIndex * CODEX_GRID.columns + columnIndex))
            }, (columnIndex: number) => `codex_cell_${rowIndex}_${columnIndex}`)
          }
          .width('100%')
          .height((CODEX_GRID.cellHeight + CODEX_GRID.rowGap) * this.uiFactor)
        }, (rowIndex: number) => `codex_row_${rowIndex}`)
      }
      .width('100%')

      Row() {
        ForEach(this.codexPageIndexes(), (pageIndex: number) => {
          Circle({ width: 18 * this.uiFactor, height: 18 * this.uiFactor })
            .fill(pageIndex === this.codexPage ? '#ffd75e' : '#8d88ad')
            .margin({ left: 6 * this.uiFactor, right: 6 * this.uiFactor })
            .onClick(() => {
              this.codexPage = pageIndex;
            })
        }, (pageIndex: number) => `codex_page_${pageIndex}`)
      }
      .width('100%')
      .justifyContent(FlexAlign.Center)
      .margin({ top: 12 * this.uiFactor })
    }
    .width(panelContentRect('codex').width * this.uiFactor)
    .height(panelContentRect('codex').height * this.uiFactor)
    .position({ x: panelContentRect('codex').x * this.uiFactor, y: panelContentRect('codex').y * this.uiFactor })
    .padding({ left: 8 * this.uiFactor, right: 8 * this.uiFactor, top: 4 * this.uiFactor })
  }

  @Builder
  private buildCodexCell(entry: CodexEntry) {
    Column() {
      Stack() {
        Column()
          .width('100%')
          .height(CODEX_GRID.posterHeight * this.uiFactor)
          .backgroundColor(entry.known ? '#f6ecd2' : '#22222a')
          .border({ width: 3 * this.uiFactor, color: entry.known ? '#b98d3c' : '#3a3a46' })
        Text('WANTED')
          .width('100%')
          .height(30 * this.uiFactor)
          .textAlign(TextAlign.Center)
          .fontSize(24 * this.uiFactor)
          .fontWeight(FontWeight.Bold)
          .fontColor(entry.known ? '#a1701f' : '#4a4a55')
        Image($rawfile(entry.asset))
          .width(178 * this.uiFactor)
          .height(178 * this.uiFactor)
          .objectFit(ImageFit.Contain)
          .opacity(entry.known ? 1 : 0.22)
          .offset({ y: 22 * this.uiFactor })
      }
      .width('100%')
      .height(CODEX_GRID.posterHeight * this.uiFactor)

      Text(entry.known ? entry.name : '未知敌人')
        .width('100%')
        .height(CODEX_GRID.nameBarHeight * this.uiFactor)
        .textAlign(TextAlign.Center)
        .fontSize(26 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor(entry.known ? '#3a3560' : '#6c6c7a')
        .backgroundColor('#f2f0e4')
    }
    .width(codexCellRect(0).width * this.uiFactor)
    .height(CODEX_GRID.cellHeight * this.uiFactor)
    .margin({ left: 4 * this.uiFactor, right: 4 * this.uiFactor })
  }

  @Builder
  private buildHeroPanel() {
    Scroll() {
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(heroDefinitions, (hero: HeroDefinition) => {
          Column() {
            if (this.profile.selectedHero === hero.id) {
              this.buildHeroAnimation(hero.id, 112 * this.uiFactor, 4 * this.uiFactor, '#f2a62b');
            } else {
              Image($rawfile(heroPortrait(hero.id)))
                .width(112 * this.uiFactor)
                .height(112 * this.uiFactor)
                .borderRadius(56 * this.uiFactor)
                .border({ width: 4 * this.uiFactor, color: '#b8a67d' })
            }
            Text(hero.name)
              .fontSize(23 * this.uiFactor)
              .fontWeight(FontWeight.Bold)
              .fontColor('#3c3358')
              .margin({ top: 6 * this.uiFactor })
          }
          .width(160 * this.uiFactor)
          .padding({ top: 10 * this.uiFactor, bottom: 10 * this.uiFactor })
          .onClick(() => this.selectHero(hero))
        }, (hero: HeroDefinition) => hero.id)
      }
      .width('100%')
      .padding({ left: 8 * this.uiFactor, right: 8 * this.uiFactor })
    }
    .width(panelContentRect('hero').width * this.uiFactor)
    .height(panelContentRect('hero').height * this.uiFactor)
    .position({ x: panelContentRect('hero').x * this.uiFactor, y: panelContentRect('hero').y * this.uiFactor })
    .scrollBar(BarState.Off)
  }

  @Builder
  private buildShopPanel() {
    Column() {
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_shop_1.png`))
        .width(150 * this.uiFactor)
        .height(157 * this.uiFactor)
      Text('离线版商店')
        .fontSize(31 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor('#332f4d')
        .margin({ top: 18 * this.uiFactor })
      Text('所有炮塔、英雄和技能均可直接在战斗中使用')
        .fontSize(24 * this.uiFactor)
        .fontColor('#585079')
        .textAlign(TextAlign.Center)
        .margin({ top: 14 * this.uiFactor })
      Text('已移除商品购买、支付和联网发货逻辑')
        .fontSize(22 * this.uiFactor)
        .fontColor('#a05f36')
        .textAlign(TextAlign.Center)
        .margin({ top: 16 * this.uiFactor })
    }
    .width(panelContentRect('shop').width * this.uiFactor)
    .height(panelContentRect('shop').height * this.uiFactor)
    .position({ x: panelContentRect('shop').x * this.uiFactor, y: panelContentRect('shop').y * this.uiFactor })
    .alignItems(HorizontalAlign.Center)
    .padding({ top: 24 * this.uiFactor })
  }

  @Builder
  private buildTowerBookPanel() {
    Scroll() {
      Flex({ wrap: FlexWrap.Wrap }) {
        ForEach(towerDefinitions, (tower: TowerDefinition) => {
          Column() {
            Image($rawfile(tower.asset))
              .width(92 * this.uiFactor)
              .height(92 * this.uiFactor)
            Text(tower.name)
              .fontSize(21 * this.uiFactor)
              .fontWeight(FontWeight.Bold)
              .fontColor('#3c3358')
            Text(`伤害 ${tower.damage}`)
              .fontSize(18 * this.uiFactor)
              .fontColor('#585079')
          }
          .width(196 * this.uiFactor)
          .padding({ top: 10 * this.uiFactor, bottom: 10 * this.uiFactor })
        }, (tower: TowerDefinition) => tower.id)
      }
      .width('100%')
      .padding({ left: 4 * this.uiFactor, right: 4 * this.uiFactor })
    }
    .width(panelContentRect('upgrade').width * this.uiFactor)
    .height(panelContentRect('upgrade').height * this.uiFactor)
    .position({ x: panelContentRect('upgrade').x * this.uiFactor, y: panelContentRect('upgrade').y * this.uiFactor })
    .scrollBar(BarState.Off)
  }

  private panelTitle(): string {
    if (this.panel === 'hero') {
      return '选择英雄';
    }
    if (this.panel === 'skill') {
      return '技能';
    }
    if (this.panel === 'settings') {
      return '系统设置';
    }
    if (this.panel === 'shop') {
      return '商店';
    }
    if (this.panel === 'codex') {
      return '情报归档';
    }
    if (this.panel === 'offline') {
      return '离线收益';
    }
    return '炮塔图鉴';
  }

  private skillUnlocked(skill: SkillDefinition): boolean {
    const unlockLevel = skill.unlockLevel ?? 0;
    return unlockLevel <= 0 || this.profile.unlockedLevel > unlockLevel;
  }

  private skillUnlockText(skill: SkillDefinition): string {
    if (this.skillUnlocked(skill)) {
      return '已解锁，战斗中可施放';
    }
    return `通关${skill.unlockLevel ?? 0}关后解锁！`;
  }

  private settingValue(key: string): boolean {
    if (key === 'music') {
      return this.profile.musicEnabled;
    }
    if (key === 'sound') {
      return this.profile.soundEnabled;
    }
    if (key === 'frame') {
      return this.profile.highFrameRate;
    }
    return this.profile.showDamageNumbers;
  }

  private toggleSetting(key: string): void {
    const next = !this.settingValue(key);
    if (key === 'music') {
      this.profile.musicEnabled = next;
    } else if (key === 'sound') {
      this.profile.soundEnabled = next;
    } else if (key === 'frame') {
      this.profile.highFrameRate = next;
    } else {
      this.profile.showDamageNumbers = next;
    }
    this.saveProfile();
  }

  /** 敌人首次出现关卡只遍历一次全部关卡，结果缓存；「已知」按当前已解锁关卡判定。 */
  private codexEntries(): CodexEntry[] {
    let order = this.codexOrder;
    if (order === undefined) {
      const firstLevels: Map<string, number> = new Map();
      for (const level of levels) {
        const order = this.levelNumber(level);
        for (const wave of level.waves) {
          for (const group of wave.groups) {
            if (!firstLevels.has(group.enemyId)) {
              firstLevels.set(group.enemyId, order);
            }
          }
        }
      }
      const rows: EnemyCodexRow[] = [];
      for (const definition of enemyDefinitions) {
        rows.push({
          enemyId: definition.id,
          name: definition.name,
          asset: definition.asset,
          firstLevel: firstLevels.get(definition.id) ?? 0
        });
      }
      rows.sort((left: EnemyCodexRow, right: EnemyCodexRow) => left.firstLevel - right.firstLevel);
      this.codexOrder = rows;
      order = rows;
    }
    const unlocked = this.profile.unlockedLevel;
    const entries: CodexEntry[] = [];
    for (const row of order) {
      entries.push({
        enemyId: row.enemyId,
        name: row.name,
        asset: row.asset,
        firstLevel: row.firstLevel,
        known: row.firstLevel > 0 && row.firstLevel <= unlocked
      });
    }
    return entries;
  }

  private knownEnemyCount(): number {
    return this.codexEntries().filter((entry: CodexEntry) => entry.known).length;
  }

  private codexPageCount(): number {
    return Math.max(1, Math.ceil(this.codexEntries().length / CODEX_CELL_COUNT));
  }

  private codexPageIndexes(): number[] {
    const result: number[] = [];
    for (let index = 0; index < this.codexPageCount(); index++) {
      result.push(index);
    }
    return result;
  }

  private codexCellEntry(index: number): CodexEntry {
    const entries = this.codexEntries();
    const offset = Math.min(this.codexPage * CODEX_CELL_COUNT + index, entries.length - 1);
    return entries[offset];
  }

  private chooseLevel(level: LevelDefinition): void {
    if (!this.isUnlocked(level)) {
      this.showTip(`完成第 ${this.levelNumber(level) - 1} 关后解锁`);
      return;
    }
    this.selectedLevel = this.levelNumber(level);
    this.tip = '';
  }

  private selectHero(hero: HeroDefinition): void {
    this.profile.selectedHero = hero.id;
    this.saveProfile();
  }

  private startSelectedLevel(): void {
    this.finishEntranceGuide();
    router.pushUrl({ url: 'pages/Battle', params: { levelId: `level${this.selectedLevel}` } });
  }

  /** 原版 Next/FightBoss 只在下一关是 Boss 时出现。 */
  private nextLevelIsBoss(): boolean {
    const next = this.selectedLevel + 1;
    const chapter = this.currentChapter();
    if (next > chapter.endLevel) {
      return false;
    }
    const definition = levels.find((level: LevelDefinition) => this.levelNumber(level) === next);
    return definition !== undefined && (definition.bossLevel || next === chapter.endLevel);
  }

  private startBossLevel(): void {
    const next = this.selectedLevel + 1;
    const definition = levels.find((level: LevelDefinition) => this.levelNumber(level) === next);
    if (!definition || !this.isUnlocked(definition)) {
      this.showTip('先完成前置关卡解锁 Boss');
      return;
    }
    this.finishEntranceGuide();
    router.pushUrl({ url: 'pages/Battle', params: { levelId: definition.id } });
  }

  /** 首屏引导只在第一次进入时出现；点「炮塔」或开战都算完成。 */
  private finishEntranceGuide(): void {
    if (this.profile.entranceGuideCompleted) {
      return;
    }
    this.profile.entranceGuideCompleted = true;
    this.saveProfile();
  }

  private saveProfile(): void {
    if (this.store) {
      this.store.save(this.profile).catch((error: BusinessError) => {
        console.warn(`Unable to save profile: ${error.code}`);
      });
    }
  }

  private showTip(message: string): void {
    this.tip = message;
  }

  /**
   * 原版关卡链槽位固定：当前关永远落在中槽 x=380，前后各两个节点，
   * 低关卡从第 1 关开始（链整体左端留空），高关卡到章节末关封顶。
   */
  private visibleLevelOffsets(): number[] {
    const count = this.visibleLevelCount();
    const result: number[] = [];
    for (let index = 0; index < count; index++) {
      result.push((this.visibleLevelNumber(index) - this.selectedLevel) * 100);
    }
    return result;
  }

  private visibleLevelCount(): number {
    const chapter = this.currentChapter();
    const last = Math.min(this.selectedLevel + 2, chapter.endLevel);
    return last - this.firstVisibleLevel() + 1;
  }

  private levelProgressWidth(): number {
    // 凹槽里的黄色进度：从 x=161.8 填到当前关节点左侧（原版 BgPass 宽 210）。
    return Math.max(0, 380 - 8 - 161.8);
  }

  private firstVisibleLevel(): number {
    const chapter = this.currentChapter();
    return Math.max(chapter.startLevel, this.selectedLevel - 2);
  }

  private visibleLevelNumber(index: number): number {
    return this.firstVisibleLevel() + index;
  }

  private visibleLevel(index: number): LevelDefinition {
    return levels[this.visibleLevelNumber(index) - 1];
  }

  private usesBossLevelArt(index: number): boolean {
    return this.visibleLevel(index).bossLevel || this.visibleLevelNumber(index) === this.currentChapter().endLevel;
  }

  private chooseVisibleLevel(index: number): void {
    this.chooseLevel(this.visibleLevel(index));
  }

  private currentChapter(): ChapterSummary {
    return chapters.find((chapter: ChapterSummary) => chapter.id === this.selectedChapter) ?? chapters[0];
  }

  private selectedLevelDefinition(): LevelDefinition {
    return levels.find((level: LevelDefinition) => this.levelNumber(level) === this.selectedLevel) ?? levels[0];
  }

  private currentHero(): HeroDefinition {
    return heroDefinitions.find((hero: HeroDefinition) => hero.id === this.profile.selectedHero) ?? heroDefinitions[0];
  }

  private isUnlocked(level: LevelDefinition): boolean {
    return this.levelNumber(level) <= this.profile.unlockedLevel;
  }

  private levelNumber(level: LevelDefinition): number {
    return Number(level.id.replace('level', ''));
  }

  private updateLayout(): void {
    // 原版按宽度定标（750 宽等比），高屏时画布向下扩展，顶栏贴顶、底栏贴底。
    const info = display.getDefaultDisplaySync();
    const vpWidth = info.width / info.densityPixels;
    const vpHeight = info.height / info.densityPixels;
    this.uiFactor = Math.max(0.1, vpWidth / UI_WIDTH);
    this.designHeight = Math.max(UI_HEIGHT, vpHeight / this.uiFactor);
    this.left = 0;
    this.top = 0;
  }

  /** 底部元素相对 1334 基准画布向下偏移量（贴底）。 */
  /** 当前关卡的塔位底座在首屏画布上的位置（与战斗渲染器同一裁切公式）。 */
  private entrancePadViews(): PadView[] {
    const level = this.selectedLevelDefinition();
    const size = padScreenSize(level.width, level.height, UI_WIDTH, this.designHeight);
    const views: PadView[] = [];
    for (let index = 0; index < level.slots.length; index += 1) {
      const point = levelToScreen(level.slots[index].x, level.slots[index].y, level.width, level.height, UI_WIDTH, this.designHeight);
      views.push({ x: point.x, y: point.y, halfWidth: size.halfWidth, halfHeight: size.halfHeight });
    }
    return views;
  }

  private bottomOffset(): number {
    return this.designHeight - UI_HEIGHT;
  }
}
