import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';

const read = (path: string) => readFileSync(path, 'utf8');

test('entry ability switches the window to an immersive full screen layout', () => {
  const ability = read('entry/src/main/ets/entryability/EntryAbility.ets');
  // 原版是沉浸式全屏：状态栏与导航条都不显示，画面铺满整块屏幕。
  assert.match(ability, /setWindowLayoutFullScreen\(true\)/);
  assert.match(ability, /setWindowSystemBarEnable\(\[\]\)/);
  assert.match(ability, /applyImmersiveLayout\(windowStage\)/);
});

test('pages bleed into the system safe areas so no white window strip is left', () => {
  for (const page of ['pages/Index.ets', 'pages/Battle.ets', 'pages/Loading.ets']) {
    const source = read(`entry/src/main/ets/${page}`);
    assert.match(source, /expandSafeArea\(\[SafeAreaType\.SYSTEM\]/, page);
    assert.match(source, /SafeAreaEdge\.TOP, SafeAreaEdge\.BOTTOM/, page);
  }
});

test('device smoke only asserts labels that exist as layout text nodes', () => {
  const smoke = read('scripts/verify-offline.mjs');
  // 底栏两端「炮塔 / 商店」是按钮底图里的美术字，布局树里没有文本节点。
  assert.doesNotMatch(smoke, /'炮塔', '商店'/);
  assert.match(smoke, /'世界', '科技', '更多', 'LV\.1', '攻击x2', '收益x2'/);
});
