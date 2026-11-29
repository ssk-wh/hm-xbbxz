import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';

const RAW = 'entry/src/main/resources/rawfile/game_assets/maps';
const RENDERER = readFileSync('entry/src/main/ets/game/renderer.ets', 'utf8');

const MAP_BACKGROUNDS = [
  'island1_preview.png',
  'map02_island2.png',
  'forest2_preview.png',
  'map04_forest3.png',
  'desert2_preview.png',
  'map06_desert3.png',
  'map07_slowfield.png',
  'map08_slowfield2.png',
  'map09_volcano.png',
  'map10_volcano2.png',
  'map11_base.png',
  'map12_chunjie.png',
];

function pngSize(path: string): { width: number; height: number; colorType: number } {
  const data = readFileSync(path);
  assert.equal(data.toString('ascii', 1, 4), 'PNG', `${path} must be a png`);
  return {
    width: data.readUInt32BE(16),
    height: data.readUInt32BE(20),
    colorType: data[25],
  };
}

test('map backgrounds are the high resolution scene re-renders', () => {
  for (const name of MAP_BACKGROUNDS) {
    const size = pngSize(`${RAW}/${name}`);
    // 原版战斗视图里地图被放大约 2.7~4.7 倍，960×540 预览图会糊成一片；
    // 现在用与预览图同相机的 3840×2160 场景重渲染，1 源像素 ≈ 1 屏幕像素。
    assert.ok(size.width >= 1920, `${name} width ${size.width}`);
    assert.ok(size.height >= 1080, `${name} height ${size.height}`);
    assert.equal(size.width * 9, size.height * 16, `${name} must stay 16:9`);
    assert.ok(size.colorType === 2 || size.colorType === 6, `${name} colorType ${size.colorType}`);
  }
});

test('enemies stand on the path point instead of floating above it', () => {
  assert.match(RENDERER, /const ENEMY_FOOT_RATIO = 0[.]72;/);
  assert.match(RENDERER, /drawImage\(bitmap, enemy[.]x - size \/ 2, enemy[.]y - size \* ENEMY_FOOT_RATIO, size, size\)/);
  // 血条按「精灵内容顶部」定位，避免锚点改动后压到敌人头上
  assert.match(RENDERER, /enemy[.]y - size \* \(ENEMY_FOOT_RATIO - ENEMY_HEAD_RATIO\)/);
});

test('tower pads are drawn as original sized isometric diamonds', () => {
  const slots = RENDERER.slice(RENDERER.indexOf('private drawSlots'), RENDERER.indexOf('private drawRange'));
  // 底座是运行时生成在 MapData.slots 的 3D 板，场景图里没有，必须由渲染层画
  assert.match(RENDERER, /const PAD_HALF_WIDTH = 12;/);
  assert.match(RENDERER, /const PAD_HALF_HEIGHT = 7[.]5;/);
  assert.match(slots, /drawPadDiamond\(slot[.]x, slot[.]y \+ PAD_HALF_HEIGHT \* 0[.]45/);
  assert.match(RENDERER, /private drawPadDiamond\(x: number, y: number, halfWidth: number, halfHeight: number,/);
  // 旧实现用 60×60 世界单位菱形盖在 24×15 的原版底座上，明显错位且遮住路面
  assert.ok(!slots.includes('const half = 30;'), 'must not draw 60x60 placeholder diamonds');
});
