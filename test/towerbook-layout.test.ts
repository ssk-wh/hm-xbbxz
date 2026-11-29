import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import {
  TOWER_BOOK_BACK,
  TOWER_BOOK_GEAR_PILL,
  TOWER_BOOK_GEM_PILL,
  TOWER_BOOK_GROUP_PITCH,
  TOWER_BOOK_LAYOUT,
  towerBookCardRect,
} from '../entry/src/main/ets/ui/uiLayout';

const BATTLE = readFileSync('entry/src/main/ets/game/BattleView.ets', 'utf8');

test('tower book follows the 480x853 reference geometry', () => {
  // 参考图 b367e00d…jpg(480×853) 反查后 ×1.5625
  assert.deepEqual(TOWER_BOOK_LAYOUT.banner, { x: 23, y: 0, width: 703, height: 98 });
  assert.deepEqual(TOWER_BOOK_LAYOUT.master, { x: 475, y: 130, width: 241, height: 72 });
  assert.equal(TOWER_BOOK_LAYOUT.cardWidth, 152);
  assert.equal(TOWER_BOOK_LAYOUT.cardHeight, 193);
  assert.deepEqual(TOWER_BOOK_LAYOUT.columnX, [100, 297, 494]);
  assert.deepEqual(TOWER_BOOK_LAYOUT.rowY, [216, 434]);
  // 两组横幅间距 = 483/480*750 ≈ 755
  assert.equal(TOWER_BOOK_GROUP_PITCH, 755);
  // 顶栏顶部锚定
  assert.deepEqual(TOWER_BOOK_BACK, { x: 20, y: 20, width: 72, height: 72 });
  assert.deepEqual(TOWER_BOOK_GEM_PILL, { x: 255, y: 34, width: 179, height: 46 });
  assert.deepEqual(TOWER_BOOK_GEAR_PILL, { x: 500, y: 31, width: 184, height: 46 });
});

test('tower book card rects line up as a 2x3 grid', () => {
  assert.deepEqual(towerBookCardRect(0, 0), { x: 100, y: 216, width: 152, height: 193 });
  assert.deepEqual(towerBookCardRect(1, 0), { x: 297, y: 216, width: 152, height: 193 });
  assert.deepEqual(towerBookCardRect(2, 0), { x: 494, y: 216, width: 152, height: 193 });
  assert.deepEqual(towerBookCardRect(0, 1), { x: 100, y: 434, width: 152, height: 193 });
  assert.deepEqual(towerBookCardRect(2, 1), { x: 494, y: 434, width: 152, height: 193 });
  // 越界收敛到边界
  assert.deepEqual(towerBookCardRect(9, 9), towerBookCardRect(2, 1));
});

test('tower book panel is a full-screen blue board without the old dim overlay', () => {
  const book = BATTLE.slice(
    BATTLE.indexOf('private buildTowerBook()'),
    BATTLE.indexOf('private buildTowerPanel()'),
  );
  // 原版没有半透明黑幕，也没有 close 按钮（用左上返回圆钮）
  assert.doesNotMatch(book, /#CC08131C/);
  assert.doesNotMatch(book, /fill\('#66000000'\)/);
  assert.doesNotMatch(book, /button_close[.]png/);
  // 蓝色渐变底板 + 原版返回按钮 + 紫晶图标
  assert.match(book, /linearGradient/);
  assert.match(book, /upgrade\/button_back[.]png/);
  assert.match(book, /sign_in\/sign_in_diamonds[.]png/);
  // 绶带横幅与卡片网格都走布局常量
  assert.match(book, /TOWER_BOOK_LAYOUT[.]banner/);
  assert.match(book, /TOWER_BOOK_LAYOUT[.]master/);
  assert.match(book, /towerBookCardRect\(/);
  assert.match(book, /TOWER_BOOK_GROUP_PITCH/);
  // 卡片按「已拥有/未拥有」区分浅色金框与暗色卡
  assert.match(BATTLE, /private towerBookOwned\(/);
  assert.match(BATTLE, /private towerBookCardColor\(/);
  assert.match(BATTLE, /private towerBookLevel\(/);
});
