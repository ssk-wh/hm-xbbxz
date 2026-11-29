import assert from 'node:assert/strict';
import test from 'node:test';
import { readFileSync } from 'node:fs';

import {
  TRAY_CAPACITY,
  TRAY_COLUMNS,
  TRAY_PAD_HEIGHT,
  TRAY_PAD_WIDTH,
  TRAY_ROWS,
  trayColumnCenterX,
  trayDiscCenter,
  trayPadAt,
  trayRowCenterY,
} from '../entry/src/main/ets/ui/trayLayout';

const BATTLE = readFileSync('entry/src/main/ets/game/BattleView.ets', 'utf8');

test('tray is a staggered five-column grid measured from the original screenshot', () => {
  assert.equal(TRAY_COLUMNS, 5);
  assert.equal(TRAY_ROWS, 3);
  assert.equal(TRAY_CAPACITY, 15);
  // 实测菱形 94 × 71（原版实拍按 1.44 折成 750 宽设计坐标）。
  assert.equal(TRAY_PAD_WIDTH, 94);
  assert.equal(TRAY_PAD_HEIGHT, 71);
  // 行中心距底 259 / 379 / 499（实测 259/380/500，行距取整为 120）。
  const height = 1625;
  assert.equal(trayRowCenterY(height, 0), height - 499);
  assert.equal(trayRowCenterY(height, 1), height - 379);
  assert.equal(trayRowCenterY(height, 2), height - 259);
  // 第一/三行首列 33、列距 145；第二行右移 67。
  assert.equal(trayColumnCenterX(0, 0), 33);
  assert.equal(trayColumnCenterX(0, 4), 613);
  assert.equal(trayColumnCenterX(1, 0), 100);
  assert.equal(trayColumnCenterX(2, 0), 33);
});

test('tray pads stay inside the design width and keep the measured size', () => {
  for (let index = 0; index < TRAY_CAPACITY; index++) {
    const pad = trayPadAt(1625, index);
    assert.equal(pad.width, TRAY_PAD_WIDTH);
    assert.equal(pad.height, TRAY_PAD_HEIGHT);
    // 原版第一列菱形左尖被屏幕裁掉约 14 单位，这里只要求不被裁穿一半。
    assert.ok(pad.x >= -TRAY_PAD_WIDTH / 2, `pad ${index} left edge ${pad.x}`);
    assert.ok(pad.x + pad.width <= 750, `pad ${index} right edge ${pad.x + pad.width}`);
    assert.ok(pad.y > 0 && pad.y + pad.height < 1625, `pad ${index} vertical ${pad.y}`);
  }
  // 右下角圆形装置：直径 107、中心 x 656、距底 264。
  const disc = trayDiscCenter(1625);
  assert.equal(disc.x, 656);
  assert.equal(disc.y, 1625 - 264);
  assert.equal(disc.width, 107);
});

test('battle view draws the tray as diamond pads instead of a single row of cards', () => {
  const block = BATTLE.slice(
    BATTLE.indexOf('private buildBuildTray()'),
    BATTLE.indexOf('private buildSkillBar()'),
  );
  // 菱形底座 + 塔模型 + 等级数字
  assert.match(block, /Polygon\(\)/);
  assert.match(block, /trayPadAt\(this[.]designHeight, entry[.]index\)/);
  assert.match(block, /TRAY_TOWER_SIZE \* this[.]uiFactor/);
  assert.match(block, /Text\(`\$\{entry[.]level\}`\)/);
  // 卡片的交互从「点击选中塔种」改成「拖到底座」（openspec 2026-11-29-tower-build-drag-merge）
  assert.match(block, /PanGesture\(\{ fingers: 1, distance: 4 \}\)/);
  assert.match(block, /this[.]onCardDragStart\(entry, origin[.]x, origin[.]y\)/);
  assert.match(block, /this[.]onCardDragEnd\(origin[.]x, origin[.]y, event[.]offsetX, event[.]offsetY\)/);
  assert.doesNotMatch(block, /this[.]engine[.]selectBuild\(entry[.]towerId\)/);
  // 旧实现的一行三卡片（Row + margin right）不应再出现
  assert.doesNotMatch(block, /\.margin\(\{ right: 6 \* this\[\.\]uiFactor \}\)/);
  // 15 格容量来自 trayLayout，不再固定 3 个
  assert.match(block, /for \(let index = 0; index < TRAY_CAPACITY; index\+\+\)/);
});
