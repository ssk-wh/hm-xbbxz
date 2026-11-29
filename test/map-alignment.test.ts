import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import test from 'node:test';
import { fileURLToPath } from 'node:url';

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..');
const RENDERER = readFileSync(join(ROOT, 'entry/src/main/ets/game/renderer.ets'), 'utf8');
const CONTENT = readFileSync(join(ROOT, 'entry/src/main/ets/game/content.ts'), 'utf8');
const MODEL = readFileSync(join(ROOT, 'entry/src/main/ets/game/model.ts'), 'utf8');
const BATTLE_VIEW = readFileSync(join(ROOT, 'entry/src/main/ets/game/BattleView.ets'), 'utf8');

function block(source: string, start: string, end: string): string {
  const from = source.indexOf(start);
  assert.notEqual(from, -1, `missing block start: ${start}`);
  const to = source.indexOf(end, from + start.length);
  assert.notEqual(to, -1, `missing block end: ${end}`);
  return source.slice(from, to);
}

test('level definitions can carry a background calibration transform', () => {
  assert.match(MODEL, /export interface BackgroundTransform \{/);
  assert.match(MODEL, /backgroundTransform[?]: BackgroundTransform;/);
  assert.match(CONTENT, /interface ChapterLayout \{[\s\S]*backgroundTransform[?]: BackgroundTransform;/);
  assert.match(CONTENT, /backgroundTransform: layout[.]backgroundTransform,/);
});

test('island1 background is calibrated to the enemy route', () => {
  // 真机截图 + 4K 底图双向拟合：沙路命中率 0.45 → 0.95，需要把底图左移 45、下移 45、放大 1.04。
  const layout = block(CONTENT, 'id: 1,', 'id: 3,');
  assert.match(layout, /backgroundTransform: \{ scale: 1[.]04, dx: -42, dy: 42 \}/);
});

test('renderer draws the calibrated background without leaving edges uncovered', () => {
  const draw = block(RENDERER, 'private drawBackground(', 'private drawPath(');
  assert.match(draw, /const transform = level[.]backgroundTransform;/);
  // 先铺一层未校准的底图，再叠加校准后的图，避免平移后露出黑边。
  assert.match(draw, /this[.]context[.]drawImage\(background, 0, 0, level[.]width, level[.]height\);\n\s+const width = level[.]width [*] transform[.]scale;/);
  assert.match(draw, /const x = transform[.]dx - \(width - level[.]width\) \/ 2;/);
  assert.match(draw, /this[.]context[.]drawImage\(background, x, y, width, height\);/);
});

test('build tray leaves empty slots blank instead of drawing the tower book ring', () => {
  const tray = block(BATTLE_VIEW, 'private buildBuildTray()', 'private buildTrayEntries()');
  assert.doesNotMatch(tray, /button_actived[.]png/);
  assert.match(tray, /if \(entry[.]towerId[.]length > 0\) \{/);
  // 图鉴里仍在用该素材，不能把资源一起删掉。
  assert.match(BATTLE_VIEW, /ui\/window\/upgrade\/button_actived[.]png/);
});
