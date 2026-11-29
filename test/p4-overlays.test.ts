import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import test from 'node:test';
import {
  BOSS_WARNING_DURATION,
  ENEMY_HINT_HIDDEN_X,
  ENEMY_HINT_SHOWN_X,
  ENEMY_HINT_TOTAL_SECONDS,
  sampleBossWarning,
  sampleEnemyHint,
} from '../entry/src/main/ets/game/battleTimelines';
import { UI_ROOT } from '../entry/src/main/ets/ui/uiLayout';

const RAW = 'entry/src/main/resources/rawfile';
const BATTLE = readFileSync('entry/src/main/ets/game/BattleView.ets', 'utf8');

test('enemy hint slides in, holds, then slides back off screen', () => {
  assert.equal(ENEMY_HINT_HIDDEN_X, 835.6);
  assert.equal(ENEMY_HINT_SHOWN_X, 410);
  assert.equal(ENEMY_HINT_TOTAL_SECONDS, 4.2);
  assert.equal(sampleEnemyHint(0), ENEMY_HINT_HIDDEN_X);
  assert.ok(sampleEnemyHint(0.3) < ENEMY_HINT_HIDDEN_X && sampleEnemyHint(0.3) > ENEMY_HINT_SHOWN_X);
  assert.equal(sampleEnemyHint(0.6), ENEMY_HINT_SHOWN_X);
  assert.equal(sampleEnemyHint(3), ENEMY_HINT_SHOWN_X);
  assert.ok(sampleEnemyHint(4) > ENEMY_HINT_SHOWN_X && sampleEnemyHint(4) < ENEMY_HINT_HIDDEN_X);
  assert.equal(sampleEnemyHint(4.2), ENEMY_HINT_HIDDEN_X);
});

test('boss warning flashes twice over 2.2 seconds', () => {
  assert.equal(BOSS_WARNING_DURATION, 2.2);
  assert.equal(sampleBossWarning(0), 0);
  assert.equal(sampleBossWarning(0.567), 1);
  assert.equal(sampleBossWarning(1.1333), 0);
  assert.equal(sampleBossWarning(1.6667), 1);
  assert.equal(sampleBossWarning(2.2), 0);
  assert.equal(sampleBossWarning(3), 0);
  assert.ok(sampleBossWarning(0.283) > 0 && sampleBossWarning(0.283) < 1);
});

test('ships the original enemy hint, boss warning and tower book artwork', () => {
  for (const asset of [
    'ui/window/entrance/hint_enemy_bar.png',
    'ui/window/entrance/hint_enemy_icon.png',
    'ui/window/entrance/hint_enemy_warn.png',
    'ui/window/entrance/boss_warning.png',
    'ui/window/upgrade/button_master.png',
    'ui/window/upgrade/button_actived.png',
  ]) {
    assert.ok(existsSync(`${RAW}/${UI_ROOT}/${asset}`), asset);
    assert.ok(BATTLE.includes(asset), `${asset} must be wired into BattleView`);
  }
});

test('wires tower book and wave warnings into the battle screen', () => {
  // tower_master_bg.png 是人物宣传图，不能当图鉴面板底板。
  assert.doesNotMatch(BATTLE, /tower_master_bg[.]png/);
  assert.match(BATTLE, /private buildTowerBook\(\)/);
  assert.match(BATTLE, /private buildEnemyHint\(\)/);
  assert.match(BATTLE, /private buildBossWarning\(\)/);
  assert.match(BATTLE, /if \(this[.]showTowerBook\)[\s\S]*this[.]buildTowerBook\(\)/);
  assert.match(BATTLE, /event[.]kind === 'wave'[\s\S]*this[.]triggerEnemyHint\(\)/);
  assert.match(BATTLE, /this[.]waveHasBoss\(event[.]value\)[\s\S]*this[.]triggerBossWarning\(\)/);
  // 底栏左侧「炮塔」按钮打开图鉴，中央「建造」仍切换炮塔槽栏。
  assert.match(BATTLE, /button_upgrade[.]png[\s\S]{0,240}this[.]toggleTowerBook\(\)/);
  assert.match(BATTLE, /button_construct[.]png[\s\S]{0,240}this[.]toggleBuildTray\(\)/);
});
