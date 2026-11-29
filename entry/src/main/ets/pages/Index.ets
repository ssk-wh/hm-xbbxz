import { BusinessError } from '@kit.BasicServicesKit';
import { common } from '@kit.AbilityKit';
import { display } from '@kit.ArkUI';
import { router } from '@kit.ArkUI';
import { ChapterSummary, chapters, heroDefinitions, levels, skills, towerDefinitions } from '../game/content';
import { HeroDefinition, LevelDefinition, SkillDefinition, TowerDefinition } from '../game/model';
import { PlayerProfile } from '../game/profile';
import { ProfileStore } from '../game/storage';
import { UI_HEIGHT, UI_ROOT, UI_WIDTH, formatCoins, heroAnimation, heroAnimationDisplaySize, heroAnimationFrames, heroPortrait } from '../ui/uiLayout';

type EntrancePanel = '' | 'hero' | 'skill' | 'settings' | 'shop' | 'upgrade';

@Entry
@Component
struct Index {
  @State private profile: PlayerProfile = new PlayerProfile();
  @State private selectedChapter: number = 1;
  @State private selectedLevel: number = 1;
  @State private panel: EntrancePanel = '';
  @State private tip: string = '';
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
    const saved = AppStorage.get<number>('worldChapter') ?? 0;
    this.selectedChapter = requested >= 1 && requested <= chapters.length ? requested :
      saved >= 1 && saved <= chapters.length ? saved : 1;
    AppStorage.set('worldChapter', this.selectedChapter);
    const chapter = this.currentChapter();
    this.selectedLevel = Math.max(chapter.startLevel, Math.min(this.profile.unlockedLevel, chapter.endLevel));
    this.updateLayout();
  }

  build() {
    Stack() {
      Image($rawfile(this.selectedLevelDefinition().backgroundAsset))
        .width('100%')
        .height('100%')
        .objectFit(ImageFit.Cover)

      Stack() {
        this.buildLevelStrip()
        this.buildLeftMenu()
        this.buildRightMenu()
        this.buildBottomMenu()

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
      this.panel = 'settings';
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
  private buildPanel() {
    Stack() {
      Rect()
        .width('100%')
        .height('100%')
        .fill('#B3001830')
        .onClick(() => {
          this.panel = '';
        })
      Column() {
        Image($rawfile(`${UI_ROOT}/ui/window/shop/titleicon.png`))
          .width(420 * this.uiFactor)
          .height(110 * this.uiFactor)
          .position({ x: 115 * this.uiFactor, y: 0 })
        Text(this.panelTitle())
          .fontSize(33 * this.uiFactor)
          .fontWeight(FontWeight.Bold)
          .fontColor('#fff2b8')
          .position({ x: 325 * this.uiFactor, y: 37 * this.uiFactor })
          .translate({ x: '-50%' })
          .textShadow({ radius: 4 * this.uiFactor, color: '#27415b', offsetX: 0, offsetY: 2 * this.uiFactor })
        Image($rawfile(`${UI_ROOT}/ui/window/upgrade/button_back.png`))
          .width(80 * this.uiFactor)
          .height(80 * this.uiFactor)
          .position({ x: 28 * this.uiFactor, y: 16 * this.uiFactor })
          .onClick(() => {
            this.panel = '';
          })

        if (this.panel === 'hero') {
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
                    .fontSize(21 * this.uiFactor)
                    .fontColor('#503b22')
                    .margin({ top: 6 * this.uiFactor })
                }
                .width(150 * this.uiFactor)
                .padding({ top: 10 * this.uiFactor, bottom: 10 * this.uiFactor })
                .onClick(() => this.selectHero(hero))
              }, (hero: HeroDefinition) => hero.id)
            }
            .width('100%')
            .padding({ left: 20 * this.uiFactor, right: 20 * this.uiFactor })
          }
          .width('100%')
          .height(690 * this.uiFactor)
          .scrollBar(BarState.Off)
        } else if (this.panel === 'skill') {
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(skills, (skill: SkillDefinition) => {
              Column() {
                Image($rawfile(skill.asset))
                  .width(104 * this.uiFactor)
                  .height(104 * this.uiFactor)
                Text(skill.name)
                  .fontSize(25 * this.uiFactor)
                  .fontWeight(FontWeight.Bold)
                  .fontColor('#503b22')
                Text(skill.description)
                  .fontSize(20 * this.uiFactor)
                  .fontColor('#7a6546')
                  .textAlign(TextAlign.Center)
                  .margin({ top: 6 * this.uiFactor })
              }
              .width(300 * this.uiFactor)
              .padding(16 * this.uiFactor)
            }, (skill: SkillDefinition) => skill.id)
          }
          .width('100%')
          .padding({ left: 20 * this.uiFactor, right: 20 * this.uiFactor })
        } else if (this.panel === 'settings') {
          Column() {
            Row() {
              Text('游戏音效')
                .fontSize(27 * this.uiFactor)
                .fontColor('#503b22')
              Blank()
              Toggle({ type: ToggleType.Switch, isOn: this.profile.soundEnabled })
                .onChange((isOn: boolean) => {
                  this.profile.soundEnabled = isOn;
                  this.saveProfile();
                })
            }
            .width('100%')
            .padding({ top: 22 * this.uiFactor, bottom: 22 * this.uiFactor })
            Row() {
              Text('背景音乐')
                .fontSize(27 * this.uiFactor)
                .fontColor('#503b22')
              Blank()
              Toggle({ type: ToggleType.Switch, isOn: this.profile.musicEnabled })
                .onChange((isOn: boolean) => {
                  this.profile.musicEnabled = isOn;
                  this.saveProfile();
                })
            }
            .width('100%')
            .padding({ top: 22 * this.uiFactor, bottom: 22 * this.uiFactor })
            Text(`已解锁关卡：${Math.min(this.profile.unlockedLevel, levels.length)} / ${levels.length}`)
              .fontSize(23 * this.uiFactor)
              .fontColor('#7a6546')
              .margin({ top: 20 * this.uiFactor })
            Text('离线运行，不登录、不充值、不请求网络')
              .fontSize(22 * this.uiFactor)
              .fontColor('#7a6546')
              .margin({ top: 12 * this.uiFactor })
          }
          .width('100%')
          .padding({ left: 44 * this.uiFactor, right: 44 * this.uiFactor, top: 20 * this.uiFactor })
        } else if (this.panel === 'shop') {
          Column() {
            Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_shop_1.png`))
              .width(150 * this.uiFactor)
              .height(157 * this.uiFactor)
            Text('离线版商店')
              .fontSize(31 * this.uiFactor)
              .fontWeight(FontWeight.Bold)
              .fontColor('#503b22')
              .margin({ top: 20 * this.uiFactor })
            Text('所有炮塔、英雄和技能均可直接在战斗中使用')
              .fontSize(24 * this.uiFactor)
              .fontColor('#7a6546')
              .textAlign(TextAlign.Center)
              .margin({ top: 16 * this.uiFactor })
            Text('已移除商品购买、支付和联网发货逻辑')
              .fontSize(22 * this.uiFactor)
              .fontColor('#a05f36')
              .textAlign(TextAlign.Center)
              .margin({ top: 18 * this.uiFactor })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Center)
          .padding({ top: 30 * this.uiFactor, left: 40 * this.uiFactor, right: 40 * this.uiFactor })
        } else if (this.panel === 'upgrade') {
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
                    .fontColor('#503b22')
                  Text(`伤害 ${tower.damage}`)
                    .fontSize(18 * this.uiFactor)
                    .fontColor('#7a6546')
                }
                .width(200 * this.uiFactor)
                .padding({ top: 12 * this.uiFactor, bottom: 12 * this.uiFactor })
              }, (tower: TowerDefinition) => tower.id)
            }
            .width('100%')
            .padding({ left: 18 * this.uiFactor, right: 18 * this.uiFactor })
          }
          .width('100%')
          .height(690 * this.uiFactor)
          .scrollBar(BarState.Off)
        }
      }
      .width(650 * this.uiFactor)
      .height(860 * this.uiFactor)
      .padding({ top: 20 * this.uiFactor, left: 24 * this.uiFactor, right: 24 * this.uiFactor, bottom: 24 * this.uiFactor })
      .backgroundColor('#F7ECD4')
      .borderRadius(28 * this.uiFactor)
      .border({ width: 5 * this.uiFactor, color: '#d7a94f' })
      .shadow({ radius: 24 * this.uiFactor, color: '#99000000', offsetY: 8 * this.uiFactor })
      .position({ x: 50 * this.uiFactor, y: (this.designHeight - 860) / 2 * this.uiFactor })
    }
    .width(750 * this.uiFactor)
    .height(this.designHeight * this.uiFactor)
    .position({ x: 0, y: 0 })
  }

  private panelTitle(): string {
    if (this.panel === 'hero') {
      return '选择英雄';
    }
    if (this.panel === 'skill') {
      return '战场技能';
    }
    if (this.panel === 'settings') {
      return '设置';
    }
    if (this.panel === 'shop') {
      return '商店';
    }
    return '炮塔图鉴';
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
    this.profile.entranceGuideCompleted = true;
    this.saveProfile();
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
    this.profile.entranceGuideCompleted = true;
    this.saveProfile();
    router.pushUrl({ url: 'pages/Battle', params: { levelId: definition.id } });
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
  private bottomOffset(): number {
    return this.designHeight - UI_HEIGHT;
  }
}
