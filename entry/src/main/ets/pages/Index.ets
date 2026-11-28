import { BusinessError } from '@kit.BasicServicesKit';
import { common } from '@kit.AbilityKit';
import { display } from '@kit.ArkUI';
import { router } from '@kit.ArkUI';
import { ChapterSummary, chapters, heroDefinitions, levels, skills, towerDefinitions } from '../game/content';
import { HeroDefinition, LevelDefinition, SkillDefinition, TowerDefinition } from '../game/model';
import { PlayerProfile } from '../game/profile';
import { ProfileStore } from '../game/storage';
import { UI_HEIGHT, UI_ROOT, UI_WIDTH, heroPortrait, uiScale } from '../ui/uiLayout';

type EntrancePanel = '' | 'hero' | 'skill' | 'settings' | 'shop' | 'upgrade';

@Entry
@Component
struct Index {
  @State private profile: PlayerProfile = new PlayerProfile();
  @State private selectedChapter: number = 1;
  @State private selectedLevel: number = 1;
  @State private panel: EntrancePanel = '';
  @State private tip: string = '';
  @State private scale: number = 1;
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
            .fontSize(24 * this.scale)
            .fontColor('#fff5d5')
            .backgroundColor('#CC21384F')
            .borderRadius(18 * this.scale)
            .padding({ left: 24 * this.scale, right: 24 * this.scale, top: 12 * this.scale, bottom: 12 * this.scale })
            .position({ x: 375 * this.scale, y: 1045 * this.scale })
            .translate({ x: '-50%' })
        }

        if (this.panel !== '') {
          this.buildPanel()
        }
      }
      .width(UI_WIDTH * this.scale)
      .height(UI_HEIGHT * this.scale)
      .position({ x: this.left, y: this.top })

      Image($rawfile(`${UI_ROOT}/ui/window/entrance/boarder.png`))
        .width('100%')
        .height(222 * this.scale)
        .objectFit(ImageFit.Fill)
        .position({ x: 0, y: 0 })
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/boarder.png`))
        .width('100%')
        .height(222 * this.scale)
        .objectFit(ImageFit.Fill)
        .position({ x: 0, y: '100%' })
        .translate({ y: '-100%' })
        .rotation(180)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#173f70')
  }

  @Builder
  private buildLevelStrip() {
    Image($rawfile(`${UI_ROOT}/ui/window/entrance/level_bg.png`))
      .width(551 * this.scale)
      .height(96 * this.scale)
      .position({ x: 99.5 * this.scale, y: 26 * this.scale })

    const chapter = this.currentChapter();
    const first = Math.max(chapter.startLevel, Math.min(this.selectedLevel - 3, chapter.endLevel - 4));
    const offsets = [-220, -115, 0, 118, 223];
    ForEach(offsets, (offset: number, index: number) => {
      const number = first + index;
      const level = levels[number - 1];
      if (level) {
        Stack() {
          Image($rawfile(`${UI_ROOT}/ui/window/entrance/${level.bossLevel || number === chapter.endLevel ? 'level_normal_boss.png' : 'level.png'}`))
            .width((level.bossLevel || number === chapter.endLevel ? 92 : 68) * this.scale)
            .height((level.bossLevel || number === chapter.endLevel ? 88 : 69) * this.scale)
            .opacity(this.isUnlocked(level) ? 1 : 0.48)
          if (number === this.selectedLevel) {
            Image($rawfile(`${UI_ROOT}/ui/window/entrance/level_current.png`))
              .width(104 * this.scale)
              .height(92 * this.scale)
          }
          Text(`${number}`)
            .fontSize(28 * this.scale)
            .fontWeight(FontWeight.Bold)
            .fontColor('#ffffff')
            .offset({ x: 0, y: 4 * this.scale })
            .textShadow({ radius: 3 * this.scale, color: '#173048', offsetX: 0, offsetY: 2 * this.scale })
        }
        .width(112 * this.scale)
        .height(112 * this.scale)
        .position({ x: (375 + offset - 56) * this.scale, y: 18 * this.scale })
        .onClick(() => this.chooseLevel(level))
      }
    }, (offset: number, index: number) => `level_${first + index}_${offset}`)
  }

  @Builder
  private buildLeftMenu() {
    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_world.png`))
        .width(136 * this.scale)
        .height(130 * this.scale)
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_world_radar.png`))
        .width(113 * this.scale)
        .height(113 * this.scale)
        .offset({ x: -6 * this.scale, y: 2 * this.scale })
      Text('世界')
        .fontSize(26 * this.scale)
        .fontWeight(FontWeight.Bold)
        .fontColor('#ffffff')
        .offset({ x: -2 * this.scale, y: -35 * this.scale })
        .textShadow({ radius: 3 * this.scale, color: '#24445b', offsetX: 0, offsetY: 2 * this.scale })
    }
    .width(136 * this.scale)
    .height(130 * this.scale)
    .position({ x: 66 * this.scale, y: 145 * this.scale })
    .onClick(() => router.pushUrl({ url: 'pages/WorldMap', params: { chapter: `${this.selectedChapter}` } }))

    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_tech.png`))
        .width(99 * this.scale)
        .height(99 * this.scale)
      Image($rawfile(heroPortrait(this.currentHero().id)))
        .width(78 * this.scale)
        .height(78 * this.scale)
        .borderRadius(39 * this.scale)
        .border({ width: 3 * this.scale, color: '#f4d17b' })
        .offset({ y: -8 * this.scale })
      Text('英雄')
        .fontSize(23 * this.scale)
        .fontWeight(FontWeight.Bold)
        .fontColor('#ffffff')
        .offset({ y: 31 * this.scale })
        .textShadow({ radius: 3 * this.scale, color: '#24445b', offsetX: 0, offsetY: 2 * this.scale })
    }
    .width(112 * this.scale)
    .height(124 * this.scale)
    .position({ x: 205 * this.scale, y: 152 * this.scale })
    .onClick(() => {
      this.panel = 'hero';
    })
  }

  @Builder
  private buildRightMenu() {
    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/window/skill/skill_button_bg_new.png`))
        .width(109 * this.scale)
        .height(114 * this.scale)
      Image($rawfile(`${UI_ROOT}/ui/icon/skill/skill_ligtning.png`))
        .width(76 * this.scale)
        .height(100 * this.scale)
        .offset({ y: 2 * this.scale })
      Image($rawfile(`${UI_ROOT}/ui/window/skill/skill_energy_progress_bg.png`))
        .width(89 * this.scale)
        .height(89 * this.scale)
        .offset({ y: 3 * this.scale })
      Text('100%')
        .fontSize(21 * this.scale)
        .fontWeight(FontWeight.Bold)
        .fontColor('#ffffff')
        .offset({ y: -40 * this.scale })
        .textShadow({ radius: 3 * this.scale, color: '#173048', offsetX: 0, offsetY: 2 * this.scale })
    }
    .width(109 * this.scale)
    .height(114 * this.scale)
    .position({ x: 567 * this.scale, y: 144 * this.scale })
    .onClick(() => {
      this.panel = 'skill';
    })

    Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_menu.png`))
      .width(94 * this.scale)
      .height(88 * this.scale)
      .position({ x: 635 * this.scale, y: 276 * this.scale })
      .onClick(() => {
        this.panel = 'settings';
      })
    Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_daily.png`))
      .width(94 * this.scale)
      .height(88 * this.scale)
      .position({ x: 635 * this.scale, y: 374 * this.scale })
      .onClick(() => this.showTip('离线版保留本地每日进度'))
    Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_signup.png`))
      .width(94 * this.scale)
      .height(88 * this.scale)
      .position({ x: 635 * this.scale, y: 472 * this.scale })
      .onClick(() => this.showTip('离线版已移除签到联网逻辑'))
  }

  @Builder
  private buildBottomMenu() {
    Image($rawfile(`${UI_ROOT}/ui/window/entrance/bottom_menu_bg.png`))
      .width(703 * this.scale)
      .height(139 * this.scale)
      .position({ x: 23.5 * this.scale, y: 1185 * this.scale })

    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_upgrade_arm.png`))
        .width(28 * this.scale)
        .height(75 * this.scale)
        .position({ x: 5 * this.scale, y: 3 * this.scale })
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_upgrade_1.png`))
        .width(126 * this.scale)
        .height(136 * this.scale)
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_upgrade_title.png`))
        .width(155 * this.scale)
        .height(62 * this.scale)
        .position({ x: 25 * this.scale, y: -31 * this.scale })
      Text('炮塔')
        .fontSize(25 * this.scale)
        .fontWeight(FontWeight.Bold)
        .fontColor('#ffffff')
        .position({ x: 102 * this.scale, y: -21 * this.scale })
    }
    .width(150 * this.scale)
    .height(136 * this.scale)
    .position({ x: 0 * this.scale, y: 1182 * this.scale })
    .onClick(() => {
      this.panel = 'upgrade';
    })

    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_furry.png`))
        .width(154 * this.scale)
        .height(101 * this.scale)
      Text('攻击x2')
        .fontSize(25 * this.scale)
        .fontWeight(FontWeight.Bold)
        .fontColor('#ffffff')
        .offset({ x: 8 * this.scale, y: -6 * this.scale })
      Text('00:00:00')
        .fontSize(18 * this.scale)
        .fontColor('#fff2a8')
        .offset({ x: -22 * this.scale, y: 58 * this.scale })
    }
    .width(154 * this.scale)
    .height(101 * this.scale)
    .position({ x: 134 * this.scale, y: 1203 * this.scale })
    .onClick(() => this.showTip('离线版不含联网限时增益'))

    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_turbo.png`))
        .width(153 * this.scale)
        .height(101 * this.scale)
      Text('收益x2')
        .fontSize(25 * this.scale)
        .fontWeight(FontWeight.Bold)
        .fontColor('#ffffff')
        .offset({ x: -8 * this.scale, y: -6 * this.scale })
      Text('00:00:00')
        .fontSize(18 * this.scale)
        .fontColor('#fff2a8')
        .offset({ x: 22 * this.scale, y: 58 * this.scale })
    }
    .width(153 * this.scale)
    .height(101 * this.scale)
    .position({ x: 463 * this.scale, y: 1203 * this.scale })
    .onClick(() => this.showTip('离线版不含联网限时增益'))

    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_construct.png`))
        .width(248 * this.scale)
        .height(87 * this.scale)
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/icon_coin.png`))
        .width(45 * this.scale)
        .height(45 * this.scale)
        .position({ x: 54 * this.scale, y: 34 * this.scale })
      Text('25')
        .fontSize(29 * this.scale)
        .fontWeight(FontWeight.Bold)
        .fontColor('#ffffff')
        .position({ x: 150 * this.scale, y: 47 * this.scale })
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/coin_bg.png`))
        .width(244 * this.scale)
        .height(59 * this.scale)
        .position({ x: 2 * this.scale, y: 89 * this.scale })
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/icon_coin.png`))
        .width(45 * this.scale)
        .height(45 * this.scale)
        .position({ x: 53 * this.scale, y: 96 * this.scale })
      Text('25')
        .fontSize(24 * this.scale)
        .fontWeight(FontWeight.Bold)
        .fontColor('#fff1b0')
        .position({ x: 145 * this.scale, y: 104 * this.scale })
    }
    .width(248 * this.scale)
    .height(148 * this.scale)
    .position({ x: 251 * this.scale, y: 1177 * this.scale })
    .onClick(() => {
      router.pushUrl({ url: 'pages/Battle', params: { levelId: `level${this.selectedLevel}` } });
    })

    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_shop_arm.png`))
        .width(28 * this.scale)
        .height(76 * this.scale)
        .position({ x: 122 * this.scale, y: 1 * this.scale })
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_shop_1.png`))
        .width(131 * this.scale)
        .height(137 * this.scale)
      Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_shop_title.png`))
        .width(155 * this.scale)
        .height(62 * this.scale)
        .position({ x: -9 * this.scale, y: -31 * this.scale })
      Text('商店')
        .fontSize(25 * this.scale)
        .fontWeight(FontWeight.Bold)
        .fontColor('#ffffff')
        .position({ x: 66 * this.scale, y: -21 * this.scale })
    }
    .width(150 * this.scale)
    .height(137 * this.scale)
    .position({ x: 600 * this.scale, y: 1182 * this.scale })
    .onClick(() => {
      this.panel = 'shop';
    })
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
          .width(420 * this.scale)
          .height(110 * this.scale)
          .position({ x: 115 * this.scale, y: 0 })
        Text(this.panelTitle())
          .fontSize(33 * this.scale)
          .fontWeight(FontWeight.Bold)
          .fontColor('#fff2b8')
          .position({ x: 325 * this.scale, y: 37 * this.scale })
          .translate({ x: '-50%' })
          .textShadow({ radius: 4 * this.scale, color: '#27415b', offsetX: 0, offsetY: 2 * this.scale })
        Image($rawfile(`${UI_ROOT}/ui/window/upgrade/button_back.png`))
          .width(80 * this.scale)
          .height(80 * this.scale)
          .position({ x: 28 * this.scale, y: 16 * this.scale })
          .onClick(() => {
            this.panel = '';
          })

        if (this.panel === 'hero') {
          Scroll() {
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(heroDefinitions, (hero: HeroDefinition) => {
                Column() {
                  Image($rawfile(heroPortrait(hero.id)))
                    .width(112 * this.scale)
                    .height(112 * this.scale)
                    .borderRadius(56 * this.scale)
                    .border({ width: 4 * this.scale, color: this.profile.selectedHero === hero.id ? '#f2a62b' : '#b8a67d' })
                  Text(hero.name)
                    .fontSize(21 * this.scale)
                    .fontColor('#503b22')
                    .margin({ top: 6 * this.scale })
                }
                .width(150 * this.scale)
                .padding({ top: 10 * this.scale, bottom: 10 * this.scale })
                .onClick(() => this.selectHero(hero))
              }, (hero: HeroDefinition) => hero.id)
            }
            .width('100%')
            .padding({ left: 20 * this.scale, right: 20 * this.scale })
          }
          .width('100%')
          .height(690 * this.scale)
          .scrollBar(BarState.Off)
        } else if (this.panel === 'skill') {
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(skills, (skill: SkillDefinition) => {
              Column() {
                Image($rawfile(skill.asset))
                  .width(104 * this.scale)
                  .height(104 * this.scale)
                Text(skill.name)
                  .fontSize(25 * this.scale)
                  .fontWeight(FontWeight.Bold)
                  .fontColor('#503b22')
                Text(skill.description)
                  .fontSize(20 * this.scale)
                  .fontColor('#7a6546')
                  .textAlign(TextAlign.Center)
                  .margin({ top: 6 * this.scale })
              }
              .width(300 * this.scale)
              .padding(16 * this.scale)
            }, (skill: SkillDefinition) => skill.id)
          }
          .width('100%')
          .padding({ left: 20 * this.scale, right: 20 * this.scale })
        } else if (this.panel === 'settings') {
          Column() {
            Row() {
              Text('游戏音效')
                .fontSize(27 * this.scale)
                .fontColor('#503b22')
              Blank()
              Toggle({ type: ToggleType.Switch, isOn: this.profile.soundEnabled })
                .onChange((isOn: boolean) => {
                  this.profile.soundEnabled = isOn;
                  this.saveProfile();
                })
            }
            .width('100%')
            .padding({ top: 22 * this.scale, bottom: 22 * this.scale })
            Row() {
              Text('背景音乐')
                .fontSize(27 * this.scale)
                .fontColor('#503b22')
              Blank()
              Toggle({ type: ToggleType.Switch, isOn: this.profile.musicEnabled })
                .onChange((isOn: boolean) => {
                  this.profile.musicEnabled = isOn;
                  this.saveProfile();
                })
            }
            .width('100%')
            .padding({ top: 22 * this.scale, bottom: 22 * this.scale })
            Text(`已解锁关卡：${Math.min(this.profile.unlockedLevel, levels.length)} / ${levels.length}`)
              .fontSize(23 * this.scale)
              .fontColor('#7a6546')
              .margin({ top: 20 * this.scale })
            Text('离线运行，不登录、不充值、不请求网络')
              .fontSize(22 * this.scale)
              .fontColor('#7a6546')
              .margin({ top: 12 * this.scale })
          }
          .width('100%')
          .padding({ left: 44 * this.scale, right: 44 * this.scale, top: 20 * this.scale })
        } else if (this.panel === 'shop') {
          Column() {
            Image($rawfile(`${UI_ROOT}/ui/window/entrance/button_shop_1.png`))
              .width(150 * this.scale)
              .height(157 * this.scale)
            Text('离线版商店')
              .fontSize(31 * this.scale)
              .fontWeight(FontWeight.Bold)
              .fontColor('#503b22')
              .margin({ top: 20 * this.scale })
            Text('所有炮塔、英雄和技能均可直接在战斗中使用')
              .fontSize(24 * this.scale)
              .fontColor('#7a6546')
              .textAlign(TextAlign.Center)
              .margin({ top: 16 * this.scale })
            Text('已移除商品购买、支付和联网发货逻辑')
              .fontSize(22 * this.scale)
              .fontColor('#a05f36')
              .textAlign(TextAlign.Center)
              .margin({ top: 18 * this.scale })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Center)
          .padding({ top: 30 * this.scale, left: 40 * this.scale, right: 40 * this.scale })
        } else if (this.panel === 'upgrade') {
          Scroll() {
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(towerDefinitions, (tower: TowerDefinition) => {
                Column() {
                  Image($rawfile(tower.asset))
                    .width(92 * this.scale)
                    .height(92 * this.scale)
                  Text(tower.name)
                    .fontSize(21 * this.scale)
                    .fontWeight(FontWeight.Bold)
                    .fontColor('#503b22')
                  Text(`伤害 ${tower.damage}`)
                    .fontSize(18 * this.scale)
                    .fontColor('#7a6546')
                }
                .width(200 * this.scale)
                .padding({ top: 12 * this.scale, bottom: 12 * this.scale })
              }, (tower: TowerDefinition) => tower.id)
            }
            .width('100%')
            .padding({ left: 18 * this.scale, right: 18 * this.scale })
          }
          .width('100%')
          .height(690 * this.scale)
          .scrollBar(BarState.Off)
        }
      }
      .width(650 * this.scale)
      .height(860 * this.scale)
      .padding({ top: 20 * this.scale, left: 24 * this.scale, right: 24 * this.scale, bottom: 24 * this.scale })
      .backgroundColor('#F7ECD4')
      .borderRadius(28 * this.scale)
      .border({ width: 5 * this.scale, color: '#d7a94f' })
      .shadow({ radius: 24 * this.scale, color: '#99000000', offsetY: 8 * this.scale })
      .position({ x: 50 * this.scale, y: 237 * this.scale })
    }
    .width(750 * this.scale)
    .height(1334 * this.scale)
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
    this.scale = uiScale(info.width, info.height, info.densityPixels);
    this.left = (info.width / info.densityPixels - UI_WIDTH * this.scale) / 2;
    this.top = (info.height / info.densityPixels - UI_HEIGHT * this.scale) / 2;
  }
}
