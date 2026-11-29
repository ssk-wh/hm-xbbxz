import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import test from 'node:test';
import { UI_ROOT } from '../entry/src/main/ets/ui/uiLayout';

const RAW = 'entry/src/main/resources/rawfile';
const MODEL = readFileSync('entry/src/main/ets/game/model.ts', 'utf8');
const ENGINE = readFileSync('entry/src/main/ets/game/engine.ts', 'utf8');
const RENDERER = readFileSync('entry/src/main/ets/game/renderer.ets', 'utf8');
const BATTLE = readFileSync('entry/src/main/ets/game/BattleView.ets', 'utf8');

function block(source: string, start: string, end: string): string {
  const from = source.indexOf(start);
  assert.ok(from >= 0, `${start} must exist`);
  const to = source.indexOf(end, from);
  assert.ok(to > from, `${end} must follow ${start}`);
  return source.slice(from, to);
}

test('uses the original critical burst and star artwork for combat floats', () => {
  for (const asset of [
    'ui/window/entrance/critical.png',
    'ui/window/upgrade/card_star.png',
    'ui/window/entrance/tower_lv_bg.png',
  ]) {
    assert.ok(existsSync(`${RAW}/${UI_ROOT}/${asset}`), asset);
  }
  // Canvas 没有 $rawfile，浮动层素材必须在 BattleView 里预加载成 ImageBitmap。
  assert.match(BATTLE, /entrance\/critical[.]png/);
  assert.match(BATTLE, /upgrade\/card_star[.]png/);
});

test('models floating damage, critical burst and upgrade star effects', () => {
  assert.match(MODEL, /hpHeight[?]?: number/);
  const effect = block(MODEL, 'export class VisualEffect', 'export interface SkillState');
  for (const kind of ['damage', 'critical', 'star']) {
    assert.match(effect, new RegExp(`'${kind}'`));
  }
  assert.match(effect, /critical: boolean = false/);
});

test('engine emits per-hit damage numbers and critical bursts', () => {
  assert.match(ENGINE, /DAMAGE_EFFECT_SECONDS = 0[.]75/);
  assert.match(ENGINE, /CRITICAL_EFFECT_SECONDS = 0[.]45/);
  assert.match(ENGINE, /STAR_EFFECT_SECONDS = 0[.]7/);

  const helper = block(ENGINE, 'private enemyFloatY(', 'private emit(');
  assert.match(helper, /definition[?][.]hpHeight/);
  assert.match(helper, /addEffect\('damage'/);
  assert.match(helper, /attack[.]critical|critical/);
  assert.match(helper, /addEffect\('critical'/);

  const impact = block(ENGINE, 'private impactProjectile(', 'private applyAttackEffects(');
  assert.match(impact, /this[.]addDamageNumber\(enemy, applied, attack[.]critical\)/);

  const merge = block(ENGINE, 'if (this.canMerge(', 'return true;');
  assert.match(merge, /addEffect\('star'/);
});

test('renderer draws original-style damage numbers and aligns HP bars to HPHeight', () => {
  const enemies = block(RENDERER, 'private drawEnemies(', 'private drawEnemy(');
  // 血条不再是「hpHeight 厚度的实心块」，而是紧贴精灵内容上沿的细横条。
  assert.match(enemies, /const top = enemy[.]y - size [*] \(ENEMY_FOOT_RATIO - ENEMY_HEAD_RATIO\)/);
  assert.match(enemies, /const y = top - HP_BAR_HEIGHT - HP_BAR_GAP/);
  assert.match(RENDERER, /export const HP_BAR_HEIGHT = 1[.]1/);
  assert.match(RENDERER, /export const ENEMY_SPRITE_SIZE = 64/);

  const effects = block(RENDERER, 'private drawEffects(', 'private drawCircle(');
  for (const method of ['drawDamageNumber', 'drawCriticalEffect', 'drawStarEffect']) {
    assert.match(effects, new RegExp(method));
  }
  assert.match(effects, /entrance\/critical[.]png/);
  assert.match(effects, /upgrade\/card_star[.]png/);
  assert.match(effects, /effect[.]critical [?] 38 : 26/);
  assert.match(effects, /#ffd23f/);
});
