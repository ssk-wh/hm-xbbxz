import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';

const read = (path: string): string =>
  readFileSync(new URL(path, import.meta.url), 'utf8');

test('decodes the 4K battle background at a bounded width', () => {
  const assets = read('../entry/src/main/ets/game/assets.ets');
  const battleView = read('../entry/src/main/ets/game/BattleView.ets');

  // 4K 底图直接解码成 RGBA 约 33MB，真机上会被系统回收，表现为战斗中途背景整块消失。
  assert.match(assets, /async load\(paths: string\[\], maxWidth: number = 0\): Promise<void>/);
  assert.match(assets, /private decodingOptions\(source: image\.ImageSource, maxWidth: number\): image\.DecodingOptions \| undefined/);
  assert.match(assets, /desiredSize: \{ width: maxWidth, height: Math\.max\(1, Math\.round\(maxWidth \* height \/ width\)\) \}/);
  assert.match(battleView, /const backgroundPaths: string\[\] = \[this\.level\.backgroundAsset\];/);
  assert.match(battleView, /await this\.assets\?\.load\(backgroundPaths\.filter\(\(path\) => path\.length > 0\), 1920\);/);
  // 背景必须先按照制宽度单独加载，再加载其余素材，避免重复走全尺寸解码。
  const backgroundAt = battleView.indexOf('load(backgroundPaths');
  const restAt = battleView.indexOf('await this.assets?.load(paths.filter((path) => path.length > 0));');
  assert.ok(backgroundAt > 0 && restAt > backgroundAt, 'background should load before the rest');
});
