import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import { PAD_HALF_HEIGHT, PAD_HALF_WIDTH, levelToScreen, padScreenSize } from '../entry/src/main/ets/ui/entrancePads';

const LEVEL_WIDTH = 1000;
const LEVEL_HEIGHT = 600;

test('maps level coordinates with the same cover crop as the battle renderer', () => {
  const canvasWidth = 750;
  const canvasHeight = 1693;
  // 竖屏时按高度放大，横向裁掉中间 750/2822 的窄条。
  const scale = Math.max(canvasWidth / LEVEL_WIDTH, canvasHeight / LEVEL_HEIGHT);
  assert.ok(Math.abs(scale - 1693 / 600) < 1e-9);

  const center = levelToScreen(500, 300, LEVEL_WIDTH, LEVEL_HEIGHT, canvasWidth, canvasHeight);
  assert.ok(Math.abs(center.x - 375) < 1e-6, 'level center must land on canvas centre x');
  assert.ok(Math.abs(center.y - 846.5) < 1e-6, 'level center must land on canvas centre y');

  // 可见横向范围约 266 个关卡单位，和战斗渲染器一致。
  const left = levelToScreen(0, 300, LEVEL_WIDTH, LEVEL_HEIGHT, canvasWidth, canvasHeight);
  const visibleWidth = (canvasWidth / scale);
  assert.ok(Math.abs(visibleWidth - 265.8) < 0.2, `unexpected visible width ${visibleWidth}`);
  assert.ok(left.x < 0, 'left edge of the level must sit outside the canvas');
});

test('pad size follows the same scale as the level mapping', () => {
  const size = padScreenSize(LEVEL_WIDTH, LEVEL_HEIGHT, 750, 1693);
  assert.ok(Math.abs(size.halfWidth - 12 * (1693 / 600)) < 1e-6);
  assert.ok(Math.abs(size.halfHeight - 7.5 * (1693 / 600)) < 1e-6);
  // 底座宽高比保持 24:15，不会因为高屏变形。
  assert.ok(Math.abs(size.halfWidth / size.halfHeight - 1.6) < 1e-9);
});

test('entrance pad size stays in sync with the battle renderer', () => {
  const renderer = readFileSync('entry/src/main/ets/game/renderer.ets', 'utf8');
  assert.match(renderer, new RegExp(`const PAD_HALF_WIDTH = ${PAD_HALF_WIDTH};`));
  assert.match(renderer, new RegExp(`const PAD_HALF_HEIGHT = ${PAD_HALF_HEIGHT};`));
});
