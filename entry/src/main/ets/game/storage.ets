import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { LevelRecord, PlayerProfile } from './profile';

const STORE_NAME = 'rooster_defense_profile';

export class ProfileStore {
  private readonly store: preferences.Preferences;

  constructor(context: common.Context) {
    this.store = preferences.getPreferencesSync(context, { name: STORE_NAME });
  }

  load(): PlayerProfile {
    const profile = new PlayerProfile();
    profile.coins = this.readNumber('coins', profile.coins);
    profile.unlockedLevel = this.readNumber('unlockedLevel', 1);
    profile.selectedHero = this.readString('selectedHero', 'hero_1');
    profile.soundEnabled = this.readBoolean('soundEnabled', true);
    profile.musicEnabled = this.readBoolean('musicEnabled', true);
    profile.entranceGuideCompleted = this.readBoolean('entranceGuideCompleted', false);
    profile.highFrameRate = this.readBoolean('highFrameRate', true);
    profile.showDamageNumbers = this.readBoolean('showDamageNumbers', true);
    profile.lastSeenAt = this.readNumber('lastSeenAt', 0);
    profile.completedLevels = this.readString('completedLevels', '')
      .split(',')
      .filter((item) => item.length > 0);
    profile.records = this.readRecords();
    return profile;
  }

  async save(profile: PlayerProfile): Promise<void> {
    this.store.putSync('coins', profile.coins);
    this.store.putSync('unlockedLevel', profile.unlockedLevel);
    this.store.putSync('selectedHero', profile.selectedHero);
    this.store.putSync('soundEnabled', profile.soundEnabled);
    this.store.putSync('musicEnabled', profile.musicEnabled);
    this.store.putSync('entranceGuideCompleted', profile.entranceGuideCompleted);
    this.store.putSync('highFrameRate', profile.highFrameRate);
    this.store.putSync('showDamageNumbers', profile.showDamageNumbers);
    this.store.putSync('lastSeenAt', profile.lastSeenAt);
    this.store.putSync('completedLevels', profile.completedLevels.join(','));
    this.store.putSync('records', profile.records.map((record) => this.encodeRecord(record)).join(';'));
    await this.store.flush();
  }

  async saveCoins(coins: number): Promise<void> {
    this.store.putSync('coins', coins);
    await this.store.flush();
  }

  private readRecords(): LevelRecord[] {
    const encoded = this.readString('records', '');
    if (encoded.length === 0) {
      return [];
    }
    const records: LevelRecord[] = [];
    for (const item of encoded.split(';')) {
      const parts = item.split('|');
      if (parts.length === 4) {
        records.push({
          levelId: parts[0],
          stars: Number(parts[1]),
          bestLives: Number(parts[2]),
          bestGold: Number(parts[3]),
        });
      }
    }
    return records;
  }

  private encodeRecord(record: LevelRecord): string {
    return `${record.levelId}|${record.stars}|${record.bestLives}|${record.bestGold}`;
  }

  private readString(key: string, fallback: string): string {
    const value = this.store.getSync(key, fallback);
    return typeof value === 'string' ? value : fallback;
  }

  private readNumber(key: string, fallback: number): number {
    const value = this.store.getSync(key, fallback);
    return typeof value === 'number' ? value : fallback;
  }

  private readBoolean(key: string, fallback: boolean): boolean {
    const value = this.store.getSync(key, fallback);
    return typeof value === 'boolean' ? value : fallback;
  }
}
