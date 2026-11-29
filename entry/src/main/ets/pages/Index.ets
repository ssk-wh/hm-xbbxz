import { BusinessError } from '@kit.BasicServicesKit';
import { common } from '@kit.AbilityKit';
import { display } from '@kit.ArkUI';
import { router } from '@kit.ArkUI';
import { ChapterSummary, chapters, heroDefinitions, levels, skills, towerDefinitions } from '../game/content';
import { HeroDefinition, LevelDefinition, SkillDefinition, TowerDefinition } from '../game/model';
import { PlayerProfile } from '../game/profile';
import { ProfileStore } from '../game/storage';
import { UI_HEIGHT, UI_ROOT, UI_WIDTH, heroAnimation, heroAnimationDisplaySize, heroAnimationFrames, heroPortrait, uiScale } from '../ui/uiLayout';

type EntrancePanel = '' | 'hero' | 'skill' | 'settings' | 'shop' | 'upgrade';

@Entry
@Component
struct Index {
  @State private profile: PlayerProfile = new PlayerProfile();
  @State private selectedChapter: number = 1;
  @State private selectedLevel: number = 1;
  @State private panel: EntrancePanel = '';
  @State private tip: string = '';
  @State private guideVisible: boolean = false;
  @State private uiFactor: number = 1;
  @State private left: number = 0;
  @State private top: number = 0;
  private store: ProfileStore | undefined;

  aboutToAppear(): void {
    this.store = new ProfileStore(getContext(this) as common.Context);
    this.profile = this.store.load();
    this.guideVisible = !this.profile.entranceGuideCompleted;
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
            .position({ x: 375 * this.uiFactor, y: 1045 * this.uiFactor })
            .translate({ x: '-50%' })
        }

        if (this.panel !== '') {
          this.buildPanel()
        }

        if (this.guideVisible) {
          this.buildEntranceGuide()
        }
      }
      .width(UI_WIDTH * this.uiFactor)
      .height(UI_HEIGHT * this.uiFactor)
      .position({ x: this.left, y: this.top })

      Image($rawfile(`${UI_ROOT}/ui/window/entrance/boarder.png`))
        .width('100%')
        .height(222 * this.uiFactor)
        .objectFit(ImageFit.Fill)
        .position({ x: 0, y: 0 })
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/boarder.png`))
        .width('100%')
        .height(222 * this.uiFactor)
        .objectFit(ImageFit.Fill)
        .position({ x: 0, y: '100%' })
        .translate({ y: '-100%' })
        .rotate({ angle: 180 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#173f70')
  }

  @Builder
  private buildLevelStrip() {
    Image($rawfile(`${UI_ROOT}/ui/window/entrance/level_bg.png`))
      .width(551 * this.uiFactor)
      .height(96 * this.uiFactor)
      .position({ x: 99.5 * this.uiFactor, y: 26 * this.uiFactor })

    ForEach([-220, -115, 0, 118, 223], (offset: number, index: number) => {
      Stack() {
        Image($rawfile(`${UI_ROOT}/ui/window/entrance/${this.usesBossLevelArt(index) ? 'level_normal_boss.png' : 'level.png'}`))
          .width((this.usesBossLevelArt(index) ? 92 : 68) * this.uiFactor)
          .height((this.usesBossLevelArt(index) ? 88 : 69) * this.uiFactor)
          .opacity(this.isUnlocked(this.visibleLevel(index)) ? 1 : 0.48)
        if (this.visibleLevelNumber(index) === this.selectedLevel) {
          Image($rawfile(`${UI_ROOT}/ui/window/entrance/level_current.png`))
            .width(104 * this.uiFactor)
            .height(92 * this.uiFactor)
        }
        Text(`${this.visibleLevelNumber(index)}`)
          .fontSize(28 * this.uiFactor)
          .fontWeight(FontWeight.Bold)
          .fontColor('#ffffff')
          .offset({ x: 0, y: 4 * this.uiFactor })
          .textShadow({ radius: 3 * this.uiFactor, color: '#173048', offsetX: 0, offsetY: 2 * this.uiFactor })
      }
      .width(112 * this.uiFactor)
      .height(112 * this.uiFactor)
      .position({ x: (375 + offset - 56) * this.uiFactor, y: 18 * this.uiFactor })
      .onClick(() => this.chooseVisibleLevel(index))
    }, (offset: number, index: number) => `level_${this.visibleLevelNumber(index)}_${offset}`)
  }

  @Builder
  private buildLeftMenu() {
    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_world.png`))
        .width(136 * this.uiFactor)
        .height(130 * this.uiFactor)
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_world_radar.png`))
        .width(113 * this.uiFactor)
        .height(113 * this.uiFactor)
        .offset({ x: -6 * this.uiFactor, y: 2 * this.uiFactor })
      Text('世界')
        .fontSize(26 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor('#ffffff')
        .offset({ x: -2 * this.uiFactor, y: -35 * this.uiFactor })
        .textShadow({ radius: 3 * this.uiFactor, color: '#24445b', offsetX: 0, offsetY: 2 * this.uiFactor })
    }
    .width(136 * this.uiFactor)
    .height(130 * this.uiFactor)
    .position({ x: 66 * this.uiFactor, y: 145 * this.uiFactor })
    .onClick(() => router.pushUrl({ url: 'pages/WorldMap', params: { chapter: `${this.selectedChapter}` } }))

    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_tech.png`))
        .width(99 * this.uiFactor)
        .height(99 * this.uiFactor)
      Stack() {
        ForEach([this.currentHero().id], (heroId: string) => {
          this.buildHeroAnimation(heroId, 78 * this.uiFactor, 3 * this.uiFactor, '#f4d17b');
        }, (heroId: string) => heroId)
      }
        .offset({ y: -8 * this.uiFactor })
      Text('英雄')
        .fontSize(23 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor('#ffffff')
        .offset({ y: 31 * this.uiFactor })
        .textShadow({ radius: 3 * this.uiFactor, color: '#24445b', offsetX: 0, offsetY: 2 * this.uiFactor })
    }
    .width(112 * this.uiFactor)
    .height(124 * this.uiFactor)
    .position({ x: 205 * this.uiFactor, y: 152 * this.uiFactor })
    .onClick(() => {
      this.panel = 'hero';
    })
  }

  @Builder
  private buildRightMenu() {
    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/window/skill/skill_button_bg_new.png`))
        .width(109 * this.uiFactor)
        .height(114 * this.uiFactor)
      Image($rawfile(`${UI_ROOT}/ui/icon/skill/skill_ligtning.png`))
        .width(76 * this.uiFactor)
        .height(100 * this.uiFactor)
        .offset({ y: 2 * this.uiFactor })
      Image($rawfile(`${UI_ROOT}/ui/window/skill/skill_energy_progress_bg.png`))
        .width(89 * this.uiFactor)
        .height(89 * this.uiFactor)
        .offset({ y: 3 * this.uiFactor })
      Text('100%')
        .fontSize(21 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor('#ffffff')
        .offset({ y: -40 * this.uiFactor })
        .textShadow({ radius: 3 * this.uiFactor, color: '#173048', offsetX: 0, offsetY: 2 * this.uiFactor })
    }
    .width(109 * this.uiFactor)
    .height(114 * this.uiFactor)
    .position({ x: 567 * this.uiFactor, y: 144 * this.uiFactor })
    .onClick(() => {
      this.panel = 'skill';
    })

    Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_menu.png`))
      .width(94 * this.uiFactor)
      .height(88 * this.uiFactor)
      .position({ x: 635 * this.uiFactor, y: 276 * this.uiFactor })
      .onClick(() => {
        this.panel = 'settings';
      })
    Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_daily.png`))
      .width(94 * this.uiFactor)
      .height(88 * this.uiFactor)
      .position({ x: 635 * this.uiFactor, y: 374 * this.uiFactor })
      .onClick(() => this.showTip('离线版保留本地每日进度'))
    Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_signup.png`))
      .width(94 * this.uiFactor)
      .height(88 * this.uiFactor)
      .position({ x: 635 * this.uiFactor, y: 472 * this.uiFactor })
      .onClick(() => this.showTip('离线版已移除签到联网逻辑'))
  }

  @Builder
  private buildBottomMenu() {
    Image($rawfile(`${UI_ROOT}/ui/window/entrance/bottom_menu_bg.png`))
      .width(703 * this.uiFactor)
      .height(139 * this.uiFactor)
      .position({ x: 23.5 * this.uiFactor, y: 1185 * this.uiFactor })

    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_upgrade_arm.png`))
        .width(28 * this.uiFactor)
        .height(75 * this.uiFactor)
        .position({ x: 5 * this.uiFactor, y: 3 * this.uiFactor })
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_upgrade_1.png`))
        .width(126 * this.uiFactor)
        .height(136 * this.uiFactor)
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_upgrade_title.png`))
        .width(155 * this.uiFactor)
        .height(62 * this.uiFactor)
        .position({ x: 25 * this.uiFactor, y: -31 * this.uiFactor })
      Text('炮塔')
        .fontSize(25 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor('#ffffff')
        .position({ x: 102 * this.uiFactor, y: -21 * this.uiFactor })
    }
    .width(150 * this.uiFactor)
    .height(136 * this.uiFactor)
    .position({ x: 0 * this.uiFactor, y: 1182 * this.uiFactor })
    .onClick(() => {
      this.panel = 'upgrade';
    })

    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_furry.png`))
        .width(154 * this.uiFactor)
        .height(101 * this.uiFactor)
      Text('攻击x2')
        .fontSize(25 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor('#ffffff')
        .offset({ x: 8 * this.uiFactor, y: -6 * this.uiFactor })
      Text('00:00:00')
        .fontSize(18 * this.uiFactor)
        .fontColor('#fff2a8')
        .offset({ x: -22 * this.uiFactor, y: 58 * this.uiFactor })
    }
    .width(154 * this.uiFactor)
    .height(101 * this.uiFactor)
    .position({ x: 134 * this.uiFactor, y: 1203 * this.uiFactor })
    .onClick(() => this.showTip('离线版不含联网限时增益'))

    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_turbo.png`))
        .width(153 * this.uiFactor)
        .height(101 * this.uiFactor)
      Text('收益x2')
        .fontSize(25 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor('#ffffff')
        .offset({ x: -8 * this.uiFactor, y: -6 * this.uiFactor })
      Text('00:00:00')
        .fontSize(18 * this.uiFactor)
        .fontColor('#fff2a8')
        .offset({ x: 22 * this.uiFactor, y: 58 * this.uiFactor })
    }
    .width(153 * this.uiFactor)
    .height(101 * this.uiFactor)
    .position({ x: 463 * this.uiFactor, y: 1203 * this.uiFactor })
    .onClick(() => this.showTip('离线版不含联网限时增益'))

    Text(`开始第 ${this.selectedLevel} 关`)
      .fontSize(23 * this.uiFactor)
      .fontWeight(FontWeight.Bold)
      .fontColor('#fff2b8')
      .backgroundColor('#CC173F70')
      .borderRadius(14 * this.uiFactor)
      .padding({ left: 18 * this.uiFactor, right: 18 * this.uiFactor, top: 6 * this.uiFactor, bottom: 6 * this.uiFactor })
      .position({ x: 375 * this.uiFactor, y: 1128 * this.uiFactor })
      .translate({ x: '-50%' })

    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_construct.png`))
        .width(248 * this.uiFactor)
        .height(87 * this.uiFactor)
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/icon_coin.png`))
        .width(45 * this.uiFactor)
        .height(45 * this.uiFactor)
        .position({ x: 54 * this.uiFactor, y: 34 * this.uiFactor })
      Text(`${this.profile.coins}`)
        .fontSize(29 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor('#ffffff')
        .position({ x: 150 * this.uiFactor, y: 47 * this.uiFactor })
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/coin_bg.png`))
        .width(244 * this.uiFactor)
        .height(59 * this.uiFactor)
        .position({ x: 2 * this.uiFactor, y: 89 * this.uiFactor })
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/icon_coin.png`))
        .width(45 * this.uiFactor)
        .height(45 * this.uiFactor)
        .position({ x: 53 * this.uiFactor, y: 96 * this.uiFactor })
      Text(`${this.profile.coins}`)
        .fontSize(24 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor('#fff1b0')
        .position({ x: 145 * this.uiFactor, y: 104 * this.uiFactor })
    }
    .width(248 * this.uiFactor)
    .height(148 * this.uiFactor)
    .position({ x: 251 * this.uiFactor, y: 1177 * this.uiFactor })
    .onClick(() => this.startSelectedLevel())

    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_shop_arm.png`))
        .width(28 * this.uiFactor)
        .height(76 * this.uiFactor)
        .position({ x: 122 * this.uiFactor, y: 1 * this.uiFactor })
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_shop_1.png`))
        .width(131 * this.uiFactor)
        .height(137 * this.uiFactor)
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_shop_title.png`))
        .width(155 * this.uiFactor)
        .height(62 * this.uiFactor)
        .position({ x: -9 * this.uiFactor, y: -31 * this.uiFactor })
      Text('商店')
        .fontSize(25 * this.uiFactor)
        .fontWeight(FontWeight.Bold)
        .fontColor('#ffffff')
        .position({ x: 66 * this.uiFactor, y: -21 * this.uiFactor })
    }
    .width(150 * this.uiFactor)
    .height(137 * this.uiFactor)
    .position({ x: 600 * this.uiFactor, y: 1182 * this.uiFactor })
    .onClick(() => {
      this.panel = 'shop';
    })
  }

  @Builder
  private buildEntranceGuide() {
    Stack() {
      Rect()
        .width('100%')
        .height(1160 * this.uiFactor)
        .fill('#B3000000')
      Rect()
        .width(236 * this.uiFactor)
        .height(174 * this.uiFactor)
        .fill('#B3000000')
        .position({ x: 0, y: 1160 * this.uiFactor })
      Rect()
        .width(236 * this.uiFactor)
        .height(174 * this.uiFactor)
        .fill('#B3000000')
        .position({ x: 514 * this.uiFactor, y: 1160 * this.uiFactor })

      Image($rawfile(`${UI_ROOT}/ui/window/guide/cricleshine.png`))
        .width(310 * this.uiFactor)
        .height(310 * this.uiFactor)
        .position({ x: 220 * this.uiFactor, y: 1090 * this.uiFactor })
        .opacity(0.9)

      Stack() {
        Image($rawfile(`${UI_ROOT}/ui/window/guide/bubble1.png`))
          .width(340 * this.uiFactor)
          .height(355 * this.uiFactor)
          .position({ x: 205 * this.uiFactor, y: 790 * this.uiFactor })
        Text('指挥官，敌人已经靠近了，\n快建造炮塔')
          .width(300 * this.uiFactor)
          .height(170 * this.uiFactor)
          .fontSize(28 * this.uiFactor)
          .fontWeight(FontWeight.Bold)
          .fontColor('#21496b')
          .textAlign(TextAlign.Center)
          .position({ x: 225 * this.uiFactor, y: 855 * this.uiFactor })
      }
      .width(750 * this.uiFactor)
      .height(1334 * this.uiFactor)

      Image($rawfile(`${UI_ROOT}/ui/window/guide/finger.png`))
        .width(110 * this.uiFactor)
        .height(120 * this.uiFactor)
        .position({ x: 350 * this.uiFactor, y: 1135 * this.uiFactor })

      Rect()
        .width(278 * this.uiFactor)
        .height(174 * this.uiFactor)
        .fill('#00000000')
        .position({ x: 236 * this.uiFactor, y: 1160 * this.uiFactor })
        .hitTestBehavior(HitTestMode.Default)
        .onClick(() => this.startSelectedLevel())
    }
    .width(750 * this.uiFactor)
    .height(1334 * this.uiFactor)
    .position({ x: 0, y: 0 })
    .onClick(() => {})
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
            Text('重播新手引导')
              .fontSize(24 * this.uiFactor)
              .fontWeight(FontWeight.Bold)
              .fontColor('#2e6594')
              .margin({ top: 24 * this.uiFactor })
              .onClick(() => {
                this.panel = '';
                this.guideVisible = true;
              })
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
      .position({ x: 50 * this.uiFactor, y: 237 * this.uiFactor })
    }
    .width(750 * this.uiFactor)
    .height(1334 * this.uiFactor)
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
    if (this.guideVisible) {
      this.guideVisible = false;
      this.profile.entranceGuideCompleted = true;
      this.saveProfile();
    }
    router.pushUrl({ url: 'pages/Battle', params: { levelId: `level${this.selectedLevel}` } });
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

  private firstVisibleLevel(): number {
    const chapter = this.currentChapter();
    return Math.max(chapter.startLevel, Math.min(this.selectedLevel - 3, chapter.endLevel - 4));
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
    const info = display.getDefaultDisplaySync();
    this.uiFactor = uiScale(info.width, info.height, info.densityPixels);
    this.left = (info.width / info.densityPixels - UI_WIDTH * this.uiFactor) / 2;
    this.top = (info.height / info.densityPixels - UI_HEIGHT * this.uiFactor) / 2;
  }
}
