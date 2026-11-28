import assert from 'node:assert/strict';
import test from 'node:test';
import { PlayerProfile } from '../entry/src/main/ets/game/profile';

test('records victory progress and preserves best results', () => {
  const profile = new PlayerProfile();
  assert.equal(profile.coins, 25);
  assert.equal(profile.entranceGuideCompleted, false);
  profile.recordVictory('level_1', 2, 8, 120);
  profile.recordVictory('level_1', 3, 6, 150);
  profile.recordVictory('level_2', 1, 10, 80);
  assert.equal(profile.unlockedLevel, 3);
  assert.deepEqual(profile.completedLevels, ['level_1', 'level_2']);
  assert.equal(profile.getStars('level_1'), 3);
  assert.deepEqual(profile.records[0], {
    levelId: 'level_1',
    stars: 3,
    bestLives: 8,
    bestGold: 150,
  });
});
