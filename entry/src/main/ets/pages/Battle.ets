import { common } from '@kit.AbilityKit';
import { router } from '@kit.ArkUI';
import { enemyDefinitions, heroDefinitions, levels, skills, towerDefinitions } from '../game/content';
import { HeroDefinition, LevelDefinition } from '../game/model';
import { PlayerProfile } from '../game/profile';
import { ProfileStore } from '../game/storage';
import { BattleView } from '../game/BattleView';

@Entry
@Component
struct BattlePage {
  @State private level: LevelDefinition = levels[0];
  @State private hero: HeroDefinition = heroDefinitions[0];
  private profile: PlayerProfile = new PlayerProfile();
  private store: ProfileStore | undefined;

  aboutToAppear(): void {
    this.store = new ProfileStore(getContext(this) as common.Context);
    this.profile = this.store.load();
    const params = router.getParams() as Record<string, string>;
    const value = params ? params['levelId'] : undefined;
    const levelId = typeof value === 'string' ? value : '';
    const level = levels.find((item) => item.id === levelId);
    if (level) {
      this.level = level;
    }
    const hero = heroDefinitions.find((item) => item.id === this.profile.selectedHero);
    if (hero) {
      this.hero = hero;
    }
  }

  build() {
    Stack() {
      BattleView({
        level: this.level,
        towerDefinitions: towerDefinitions,
        enemyDefinitions: enemyDefinitions,
        skills: skills,
        hero: this.hero,
        soundEnabled: this.profile.soundEnabled,
        showDamageNumbers: this.profile.showDamageNumbers,
        highFrameRate: this.profile.highFrameRate,
      })
    }
    .width('100%')
    .height('100%')
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
