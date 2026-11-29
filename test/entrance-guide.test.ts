import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import {
  GUIDE_BADGE,
  GUIDE_BUBBLE,
  GUIDE_TEXT,
  guideBadgeRect,
  guideBubbleRect,
  guideFingerRect,
  guideRingRect,
  towerButtonRect,
} from '../entry/src/main/ets/ui/guideLayout';

const DESIGN_HEIGHT = 1625;

test('guide points at the bottom tower button and stays inside the canvas', () => {
  const tower = towerButtonRect(DESIGN_HEIGHT);
  const bubble = guideBubbleRect(DESIGN_HEIGHT);
  const ring = guideRingRect(DESIGN_HEIGHT);
  const finger = guideFingerRect(DESIGN_HEIGHT);

  // 光圈围绕炮塔按钮，气泡在按钮上方且不越界。
  assert.ok(Math.abs((ring.x + ring.width / 2) - (tower.x + tower.width / 2)) <= 8);
  assert.ok(bubble.y + bubble.height <= tower.y);
  assert.ok(bubble.y > 0);
  assert.ok(bubble.x >= 0 && bubble.x + bubble.width <= 750);
  assert.ok(finger.y < tower.y + tower.height);
});

test('guide geometry scales with taller canvases', () => {
  const short = towerButtonRect(1625);
  const tall = towerButtonRect(1693);
  assert.ok(tall.y > short.y, 'tower button must dock to the bottom of taller canvases');
  const bubble = guideBubbleRect(1693);
  assert.equal(bubble.width, GUIDE_BUBBLE.width);
  assert.ok(guideBadgeRect().x + guideBadgeRect().width <= 750);
  assert.equal(guideBadgeRect().width, GUIDE_BADGE.size);
});

test('entrance index renders the local guide with original assets and copy', () => {
  const index = readFileSync('entry/src/main/ets/pages/Index.ets', 'utf8');
  assert.match(index, /GUIDE_TEXT/);
  // 光圈与手指用原版资源；气泡本体用矢量圆角矩形 + 菱形尾巴近似
  // （`guide/bubble1.png` 只是九宫格单角，直接拉伸会把尾巴拉变形）。
  assert.match(index, /guide\/finger\.png/);
  assert.match(index, /guide\/cricleshine\.png/);
  assert.match(index, /if \(!this\.profile\.entranceGuideCompleted/);
  assert.match(index, /private finishEntranceGuide\(\)/);
  // 引导层不拦截点击，否则会挡住「炮塔」入口。
  assert.match(index, /buildEntranceGuide\(\)[\s\S]*?hitTestBehavior\(HitTestMode\.None\)/);
  assert.equal(GUIDE_TEXT, '你的机枪塔可以升星了，快去试试吧');
});
