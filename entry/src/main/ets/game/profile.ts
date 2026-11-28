export interface LevelRecord {
  levelId: string;
  stars: number;
  bestLives: number;
  bestGold: number;
}

export class PlayerProfile {
  coins: number = 25;
  unlockedLevel: number = 1;
  selectedHero: string = 'hero_1';
  soundEnabled: boolean = true;
  musicEnabled: boolean = true;
  entranceGuideCompleted: boolean = false;
  completedLevels: string[] = [];
  records: LevelRecord[] = [];

  getStars(levelId: string): number {
    const record = this.records.find((item) => item.levelId === levelId);
    return record ? record.stars : 0;
  }

  recordVictory(levelId: string, stars: number, lives: number, gold: number): void {
    if (!this.completedLevels.includes(levelId)) {
      this.completedLevels.push(levelId);
    }
    const existing = this.records.find((item) => item.levelId === levelId);
    if (existing) {
      existing.stars = Math.max(existing.stars, stars);
      existing.bestLives = Math.max(existing.bestLives, lives);
      existing.bestGold = Math.max(existing.bestGold, gold);
    } else {
      this.records.push({ levelId, stars, bestLives: lives, bestGold: gold });
    }
    this.unlockedLevel = Math.max(this.unlockedLevel, this.levelNumber(levelId) + 1);
  }

  private levelNumber(levelId: string): number {
    const match = /(\d+)$/.exec(levelId);
    return match ? Number(match[1]) : 0;
  }
}
