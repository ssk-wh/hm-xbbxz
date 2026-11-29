import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import {
  TOWER_BOOK_BACK,
  TOWER_BOOK_GEAR_PILL,
  TOWER_BOOK_GEM_PILL,
  TOWER_BOOK_GROUP_GAP,
  TOWER_BOOK_LAYOUT,
  towerBookCardRect,
  towerBookGroupHeight,
} from '../entry/src/main/ets/ui/uiLayout';

const BATTLE = readFileSync('entry/src/main/ets/game/BattleView.ets', 'utf8');

test('tower book follows the measured 0.12.30 screenshot geometry', () => {
  // `炮塔界面1.png`/`炮塔界面2.png`(432×936) 实测后 ×1.7361（750 设计宽）
  assert.deepEqual(TOWER_BOOK_LAYOUT.banner, { x: 30, y: 0, width: 690, height: 73 });
  assert.equal(TOWER_BOOK_LAYOUT.cardWidth, 160);
  assert.equal(TOWER_BOOK_LAYOUT.cardHeight, 174);
  assert.deepEqual(TOWER_BOOK_LAYOUT.columnX, [35, 212, 389, 566]);
  assert.deepEqual(TOWER_BOOK_LAYOUT.rowY, [96, 282]);
  assert.equal(TOWER_BOOK_GROUP_GAP, 40);
  // 顶栏顶部锚定
  assert.deepEqual(TOWER_BOOK_BACK, { x: 20, y: 20, width: 72, height: 72 });
  assert.deepEqual(TOWER_BOOK_GEM_PILL, { x: 255, y: 34, width: 179, height: 46 });
  assert.deepEqual(TOWER_BOOK_GEAR_PILL, { x: 500, y: 31, width: 184, height: 46 });
});

test('tower book card rects line up as a 4-column grid', () => {
  assert.deepEqual(towerBookCardRect(0, 0), { x: 35, y: 96, width: 160, height: 174 });
  assert.deepEqual(towerBookCardRect(1, 0), { x: 212, y: 96, width: 160, height: 174 });
  assert.deepEqual(towerBookCardRect(2, 0), { x: 389, y: 96, width: 160, height: 174 });
  assert.deepEqual(towerBookCardRect(3, 0), { x: 566, y: 96, width: 160, height: 174 });
  assert.deepEqual(towerBookCardRect(0, 1), { x: 35, y: 282, width: 160, height: 174 });
  assert.deepEqual(towerBookCardRect(3, 1), { x: 566, y: 282, width: 160, height: 174 });
  // 越界收敛到边界
  assert.deepEqual(towerBookCardRect(9, 9), towerBookCardRect(3, 1));
  // 四列铺满设计宽度且不越界（750 - 35 = 715 > 566 + 160 = 726? 见下方断言）
  const last = towerBookCardRect(3, 0);
  assert.ok(last.x + last.width <= 750, 'last column must stay inside 750 design width');
});

test('tower book group height grows with the number of card rows', () => {
  // 一行：96 + 174 + 40
  assert.equal(towerBookGroupHeight(1), 310);
  // 两行：282 + 174 + 40
  assert.equal(towerBookGroupHeight(2), 496);
  // 0 行按一行算，超过两行按两行收敛
  assert.equal(towerBookGroupHeight(0), 310);
  assert.equal(towerBookGroupHeight(5), 496);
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
  // 绶带横幅与卡片网格都走布局常量，且每行 4 张
  assert.match(book, /TOWER_BOOK_LAYOUT[.]banner/);
  assert.match(book, /towerBookCardRect\(/);
  assert.match(book, /index % TOWER_BOOK_COLUMNS/);
  assert.match(book, /towerBookGroupHeight\(/);
  // 0.12.30 实拍没有「炮塔大师」按钮与「总星数」，面板里不应再出现
  assert.doesNotMatch(book, /button_master[.]png/);
  assert.doesNotMatch(book, /总星数/);
  // 卡片按「已拥有/未拥有」区分浅色金框与暗色卡
  assert.match(BATTLE, /private towerBookOwned\(/);
  assert.match(BATTLE, /private towerBookCardColor\(/);
  assert.match(BATTLE, /private towerBookLevel\(/);
});

test('tower book groups follow the original series order and colours', () => {
  const groups = BATTLE.slice(
    BATTLE.indexOf('const TOWER_BOOK_GROUPS'),
    BATTLE.indexOf('/** 每行卡片数'),
  );
  const order = ['机枪炮塔', '剧毒炮塔', '冰冻炮塔', '喷射炮塔'];
  let cursor = -1;
  for (const name of order) {
    const next = groups.indexOf(name);
    assert.ok(next > cursor, `${name} should appear after the previous series`);
    cursor = next;
  }
  // 系列 2 在原版叫「喷射炮塔」，不是「导弹炮塔」
  assert.doesNotMatch(groups, /导弹炮塔/);
  assert.match(groups, /喷射炮塔/);
});
