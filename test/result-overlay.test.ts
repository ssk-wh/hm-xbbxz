import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import test from 'node:test';
import { UI_ROOT } from '../entry/src/main/ets/ui/uiLayout';

const RAW = 'entry/src/main/resources/rawfile';
const DESIGN_WIDTH = 750;
const DESIGN_HEIGHT = 1334;
const BATTLE = readFileSync('entry/src/main/ets/game/BattleView.ets', 'utf8');

interface Frame {
  x: number;
  y: number;
  w: number;
  h: number;
}

function readLayout(name: string): Record<string, Frame> {
  const block = new RegExp(`const ${name}: ResultLayout = \\{([\\s\\S]*?)\\n\\};`).exec(BATTLE);
  assert.ok(block, `${name} must be declared`);
  const frames: Record<string, Frame> = {};
  const framePattern = /(\w+): \{ x: (-?[\d.]+), y: (-?[\d.]+), w: (-?[\d.]+), h: (-?[\d.]+) \}/g;
  let match = framePattern.exec(block[1]);
  while (match) {
    frames[match[1]] = {
      x: Number(match[2]),
      y: Number(match[3]),
      w: Number(match[4]),
      h: Number(match[5]),
    };
    match = framePattern.exec(block[1]);
  }
  return frames;
}

function readNumber(block: string, key: string): number {
  const match = new RegExp(`${key}: (-?[\\d.]+)`).exec(block);
  assert.ok(match, `${key} must be declared`);
  return Number(match[1]);
}

test('rebuilds the result banner from the original hint_pass / hint_fail artwork', () => {
  for (const name of ['bg', 'title', 'flag', 'wing']) {
    for (const prefix of ['hint_pass', 'hint_fail']) {
      assert.ok(
        existsSync(`${RAW}/${UI_ROOT}/ui/window/level/${prefix}_${name}.png`),
        `${prefix}_${name}.png`,
      );
    }
  }
  // 结算只允许用这 8 张原版图，不允许自造素材。
  const overlay = BATTLE.slice(
    BATTLE.indexOf('private buildResultOverlay()'),
    BATTLE.indexOf('private mergeSelectedTower()'),
  );
  assert.ok(overlay.length > 0, 'buildResultOverlay must exist');
  assert.match(overlay, /resultArt\('bg'\)/);
  assert.match(overlay, /resultArt\('title'\)/);
  assert.match(overlay, /resultArt\('flag'\)/);
  assert.match(overlay, /resultArt\('wing'\)/);
});

test('keeps the original result banner frames horizontally centered on the 750 canvas', () => {
  for (const [label, layoutName] of [
    ['pass', 'RESULT_LAYOUT_PASS'],
    ['fail', 'RESULT_LAYOUT_FAIL'],
  ] as const) {
    const frames = readLayout(layoutName);
    assert.ok(frames.bg && frames.title && frames.flagL && frames.flagR && frames.wingL && frames.wingR, label);

    const bgCenter = frames.bg.x + frames.bg.w / 2;
    assert.ok(Math.abs(bgCenter - DESIGN_WIDTH / 2) < 1, `${label} bg must be centered, got ${bgCenter}`);

    for (const [leftKey, rightKey] of [
      ['wingL', 'wingR'],
      ['flagL', 'flagR'],
    ] as const) {
      const left = frames[leftKey];
      const right = frames[rightKey];
      const leftCenter = left.x + left.w / 2;
      const rightCenter = right.x + right.w / 2;
      assert.ok(
        Math.abs(leftCenter + rightCenter - DESIGN_WIDTH) < 1,
        `${label} ${leftKey}/${rightKey} must mirror around the canvas center`,
      );
      assert.equal(left.y, right.y, `${label} ${leftKey}/${rightKey} share the same baseline`);
      assert.equal(left.w, right.w, `${label} ${leftKey}/${rightKey} share the same width`);
      assert.ok(left.x < frames.bg.x, `${label} ${leftKey} sticks out to the left`);
      assert.ok(right.x + right.w > frames.bg.x + frames.bg.w, `${label} ${rightKey} sticks out to the right`);
    }

    for (const [key, frame] of Object.entries(frames)) {
      assert.ok(frame.x >= 0 && frame.x + frame.w <= DESIGN_WIDTH, `${label} ${key} overflows horizontally`);
      assert.ok(frame.y >= 0 && frame.y + frame.h <= DESIGN_HEIGHT, `${label} ${key} overflows vertically`);
    }

    // Title 允许左右各溢出几下（原版失败 Title 377 宽 > BG 367），但必须垂直贴合。
    const bg = frames.bg;
    const title = frames.title;
    assert.ok(
      Math.abs((title.x + title.w / 2) - DESIGN_WIDTH / 2) < 1,
      `${label} title must stay horizontally centered`,
    );
    assert.ok(Math.abs(title.w - bg.w) <= 16, `${label} title width must stay close to the banner`);
    assert.ok(title.y >= bg.y && title.y + title.h <= bg.y + bg.h, `${label} title overflows vertically`);
  }
});

test('keeps the result banner matching the recovered prefab rects', () => {
  // entrance.prefab: left = rect.x, top = 1334 - rect.y - rect.height
  const pass = readLayout('RESULT_LAYOUT_PASS');
  assert.deepEqual(pass.bg, { x: 184, y: 414, w: 382, h: 156 });
  assert.deepEqual(pass.title, { x: 190.5, y: 436.5, w: 369, h: 123 });
  assert.deepEqual(pass.flagL, { x: 136.5, y: 407, w: 127, h: 110 });
  assert.deepEqual(pass.flagR, { x: 486.5, y: 407, w: 127, h: 110 });
  assert.deepEqual(pass.wingL, { x: 114.5, y: 442.5, w: 119, h: 107 });
  assert.deepEqual(pass.wingR, { x: 516.5, y: 442.5, w: 119, h: 107 });

  const fail = readLayout('RESULT_LAYOUT_FAIL');
  assert.deepEqual(fail.bg, { x: 191.5, y: 379, w: 367, h: 164 });
  assert.deepEqual(fail.title, { x: 186.5, y: 409, w: 377, h: 128 });
  assert.deepEqual(fail.flagL, { x: 112.5, y: 387.5, w: 123, h: 107 });
  assert.deepEqual(fail.wingR, { x: 515, y: 419.5, w: 120, h: 107 });
});

test('centers the result banner vertically on the dynamic canvas without dimming', () => {
  // 0.12.30 实测：1080×2340 屏（designHeight=1625）标题顶部 y=581.9；
  // prefab 基准 436.5，差值 145.4 ≈ (1625-1334)/2，说明整组横幅竖直居中。
  assert.match(
    BATTLE,
    /private resultOffsetY\(\): number \{\s*return \(this\.designHeight - UI_HEIGHT\) \/ 2;/,
    'resultOffsetY must center the banner on the dynamic canvas',
  );

  const overlay = BATTLE.slice(
    BATTLE.indexOf('private buildResultOverlay()'),
    BATTLE.indexOf('private mergeSelectedTower()'),
  );
  for (const key of ['wingL', 'wingR', 'flagL', 'flagR', 'bg', 'title']) {
    assert.match(
      overlay,
      new RegExp(`y: \\([^\\n]*resultLayout\\(\\)\\.${key}\\.y[^\\n]*resultOffsetY\\(\\)`),
      `${key} must add the vertical centering offset`,
    );
  }

  // 原版结算不压暗战场：连拍横幅前后亮度比 1.001，不得铺全屏黑幕。
  assert.doesNotMatch(overlay, /#66000000/, 'result overlay must not dim the battlefield');
});

test('matches the recovered original result timings', () => {
  const passBlock = /const RESULT_TIMELINE_PASS: ResultTimeline = \{([\s\S]*?)\n\};/.exec(BATTLE);
  const failBlock = /const RESULT_TIMELINE_FAIL: ResultTimeline = \{([\s\S]*?)\n\};/.exec(BATTLE);
  assert.ok(passBlock && failBlock);

  assert.ok(Math.abs(readNumber(passBlock[1], 'duration') - 1.3833) < 1e-6);
  assert.ok(Math.abs(readNumber(failBlock[1], 'duration') - 1.0333) < 1e-6);

  // 通关：BG 0.70→1.00，Title 3.00→0.70，羽翼 0→50，旗帜 0→50 且下落 30。
  assert.equal(readNumber(passBlock[1], 'bgScaleFrom'), 0.7);
  assert.equal(readNumber(passBlock[1], 'bgScaleTo'), 1);
  assert.equal(readNumber(passBlock[1], 'titleScaleFrom'), 3);
  assert.equal(readNumber(passBlock[1], 'titleScaleTo'), 0.7);
  assert.equal(readNumber(passBlock[1], 'wingTo2'), 50);
  assert.equal(readNumber(passBlock[1], 'flagTo2'), 50);
  assert.equal(readNumber(passBlock[1], 'flagDropTo'), 30);

  // 失败：BG 0.60→1.00，Title 0.60→1.00，羽翼 50→210，旗帜 0.3s 淡入。
  assert.equal(readNumber(failBlock[1], 'bgScaleFrom'), 0.6);
  assert.equal(readNumber(failBlock[1], 'bgScaleTo'), 1);
  assert.equal(readNumber(failBlock[1], 'titleScaleFrom'), 0.6);
  assert.equal(readNumber(failBlock[1], 'titleScaleTo'), 1);
  assert.equal(readNumber(failBlock[1], 'wingFrom2'), 50);
  assert.equal(readNumber(failBlock[1], 'wingTo2'), 210);
  assert.equal(readNumber(failBlock[1], 'flagFadeIn'), 0.3);
});

test('advances or restarts automatically instead of showing stars, rewards, or buttons', () => {
  const overlay = BATTLE.slice(
    BATTLE.indexOf('private buildResultOverlay()'),
    BATTLE.indexOf('private mergeSelectedTower()'),
  );
  assert.ok(overlay.length > 0, 'buildResultOverlay must exist');
  assert.doesNotMatch(overlay, /star\.png/);
  assert.doesNotMatch(overlay, /resultStars/);
  assert.doesNotMatch(overlay, /Button\(/);
  for (const forbidden of ['返回关卡', '再来一次', '重新挑战', '立即下一关']) {
    assert.ok(!overlay.includes(forbidden), `result overlay must not render "${forbidden}"`);
  }
  assert.match(overlay, /resultLayout\(\)/);
  assert.match(overlay, /resultAnim\./);
  // 结算层是纯展示层，不能吃掉战斗输入。
  assert.match(overlay, /hitTestBehavior\(HitTestMode[.]None\)/);

  // 通关进下一关，失败 2s 后重开本关。
  assert.match(BATTLE, /advanceToNextLevel\(\)/);
  assert.match(BATTLE, /RESULT_RESTART_DELAY_MS/);
  assert.match(BATTLE, /replaceUrl\(\{ url: 'pages\/Battle'/);
  assert.match(BATTLE, /private finishResultAnimation\(\)/);
  assert.match(BATTLE, /private startResultAnimation\(\)/);
  assert.match(BATTLE, /private stopResultDriver\(\)/);
  // 组件销毁必须清掉结算驱动与重开定时器，避免野回调。
  const disappear = BATTLE.slice(
    BATTLE.indexOf('aboutToDisappear()'),
    BATTLE.indexOf('private async loadResources'),
  );
  assert.match(disappear, /stopResultDriver\(\)/);
  assert.match(disappear, /clearTimeout\(this[.]resultRestartTimer\)/);
});

test('never leaves the result driver spinning once the phase changes', () => {
  const tick = BATTLE.slice(
    BATTLE.indexOf('private tickResultAnimation()'),
    BATTLE.indexOf('private skipResultAnimation()'),
  );
  assert.ok(tick.length > 0);
  assert.match(tick, /phase !== 'victory' && phase !== 'defeat'/);
  assert.match(tick, /stopResultDriver\(\)/);
  // 曲线播完只允许推进一次。
  const finish = BATTLE.slice(
    BATTLE.indexOf('private finishResultAnimation()'),
    BATTLE.indexOf('private advanceToNextLevel()'),
  );
  assert.match(finish, /resultAdvanced/);
  assert.match(finish, /return;/);
});
