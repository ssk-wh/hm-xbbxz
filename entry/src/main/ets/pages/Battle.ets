import { router } from '@kit.ArkUI';
import { enemyDefinitions, levels, skills, towerDefinitions } from '../game/content';
import { LevelDefinition } from '../game/model';
import { PlayerProfile } from '../game/profile';
import { ProfileStore } from '../game/storage';
import { BattleView } from '../game/BattleView';

@Entry
@Component
struct BattlePage {
  @State private level: LevelDefinition = levels[0];
  private profile: PlayerProfile = new PlayerProfile();

  aboutToAppear(): void {
    this.profile = new ProfileStore().load();
    const params = router.getParams() as Record<string, string>;
    const value = params ? params['levelId'] : undefined;
    const levelId = typeof value === 'string' ? value : '';
    const level = levels.find((item) => item.id === levelId);
    if (level) {
      this.level = level;
    }
  }

  build() {
    BattleView({
      level: this.level,
      towerDefinitions: towerDefinitions,
      enemyDefinitions: enemyDefinitions,
      skills: skills,
      soundEnabled: this.profile.soundEnabled,
    })
  }
}
