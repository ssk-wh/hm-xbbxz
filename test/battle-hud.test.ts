import assert from 'node:assert/strict';
import { existsSync, readFileSync } from 'node:fs';
import test from 'node:test';
import { UI_ROOT } from '../entry/src/main/ets/ui/uiLayout';

const RAW = 'entry/src/main/resources/rawfile';
const BATTLE = readFileSync('entry/src/main/ets/game/BattleView.ets', 'utf8');
const RENDERER = readFileSync('entry/src/main/ets/game/renderer.ets', 'utf8');

function battleBlock(start: string, end: string): string {
  const from = BATTLE.indexOf(start);
  assert.ok(from >= 0, `${start} must exist`);
  const to = BATTLE.indexOf(end, from);
  assert.ok(to > from, `${end} must follow ${start}`);
  return BATTLE.slice(from, to);
}

test('rebuilds the top bar from the original level progress artwork', () => {
  for (const asset of [
    'ui/window/entrance/level_bg.png',
    'ui/window/entrance/level.png',
    'ui/window/entrance/level_current.png',
    'ui/window/entrance/level_normal_boss.png',
    'ui/window/entrance/level_end_boss.png',
    'ui/window/entrance/level_bg_passed.png',
    'ui/window/entrance/button_world.png',
    'ui/window/entrance/button_more.png',
    'ui/window/entrance/auto_bar.png',
    'ui/window/entrance/auto_bg.png',
  ]) {
    assert.ok(existsSync(`${RAW}/${UI_ROOT}/${asset}`), asset);
  }

  const top = battleBlock('private buildTopBar()', 'private topLevelNodes()');
  // 章节进度条底板 551×96；0.12.30 截图实测 top=76.5，凹槽中心 107.5
  assert.match(top, /level_bg\.png/);
  assert.match(top, /551 \* this[.]uiFactor/);
  assert.match(top, /56[.]5 \* this[.]uiFactor/);
  assert.match(top, /76[.]5 \* this[.]uiFactor/);
  assert.match(top, /161[.]8 \* this[.]uiFactor/);
  // 关卡圆点用原版四态贴图
  assert.match(top, /level_current\.png/);
  assert.match(top, /node[.]art/);
  // 世界 / 技能 / 更多（0.12.30 实测：世界 top 64.5、更多 top 60）
  assert.match(top, /button_world\.png/);
  assert.match(top, /button_more\.png/);
  assert.match(top, /skill_button_bg_new\.png/);
  assert.match(top, /638 \* this[.]uiFactor/);
  // 常驻暂停按钮已移除（原版没有）
  assert.doesNotMatch(top, /button_menu\.png/);
  assert.doesNotMatch(top, /'暂停'/);
});

test('rebuilds the bottom bar from the original menu artwork', () => {
  for (const asset of [
    'ui/window/entrance/bottom_menu_bg.png',
    'ui/window/entrance/button_upgrade_1.png',
    'ui/window/entrance/button_furry.png',
    'ui/window/entrance/button_construct.png',
    'ui/window/entrance/coin_bg.png',
    'ui/window/entrance/button_turbo.png',
    'ui/window/entrance/button_shop_1.png',
  ]) {
    assert.ok(existsSync(`${RAW}/${UI_ROOT}/${asset}`), asset);
  }

  const bottom = battleBlock('private buildBottomBar()', 'private toggleSpeed()');
  assert.match(bottom, /bottom_menu_bg[.]png/);
  assert.match(bottom, /703 \* this[.]uiFactor/);
  // 原版 Rect：Upgrade(12) / Fury(134) / Construct(251) / Turbo(462.5) / Shop(612)
  assert.match(bottom, /12 \* this[.]uiFactor/);
  assert.match(bottom, /134 \* this[.]uiFactor/);
  assert.match(bottom, /251 \* this[.]uiFactor/);
  assert.match(bottom, /462[.]5 \* this[.]uiFactor/);
  assert.match(bottom, /612 \* this[.]uiFactor/);
  // 底栏图标必须是原版绿炮/蓝商店（_1 变体），不是卡牌/宝箱变体
  assert.match(bottom, /button_upgrade_1[.]png/);
  assert.match(bottom, /button_shop_1[.]png/);
  // 高屏贴底：所有底栏元素随 designHeight 下移
  assert.match(bottom, /bottomOffset\(\)/);
  // 倍速必须挂在 Turbo 贴图上
  assert.match(bottom, /button_turbo[.]png/);
  assert.match(bottom, /toggleSpeed\(\)/);
  // 原版贴图不带文字，标签与道具倒计时由 Text 节点单独绘制。
  for (const label of ['炮塔', '攻击x2', '收益x2', '商店', 'LV.1', '00:00:00']) {
    assert.ok(bottom.includes(`'${label}'`), `missing bottom label: ${label}`);
  }
  assert.match(bottom, /buildBottomLabel/);
  assert.doesNotMatch(bottom, /Text\(`\$\{this[.]speed\}[×x]`/);
  // 内部贴图用绝对坐标，Stack 原点必须归零，否则底栏被画到屏幕外。
  assert.match(bottom, /\.height\(this[.]designHeight \* this[.]uiFactor\)[\s\S]*\.position\(\{ x: 0, y: 0 \}\)/);
  assert.doesNotMatch(bottom, /y: UI_HEIGHT \* this[.]uiFactor - 200 \* this[.]uiFactor/);
  // 标签同样用绝对坐标（原版 prefab Text 节点：炮塔 1254.5+14 居中、LV.1 1213.5、倒计时 1192）
  assert.match(bottom, /buildBottomLabel\('炮塔', 12[.]5, 1268[.]5/);
  assert.match(bottom, /buildBottomLabel\('LV[.]1', 315, 1213[.]5/);
  assert.match(bottom, /buildBottomLabel\('00:00:00', 139, 1192[.]2/);
});

test('renders boss level nodes with the original gear icon instead of a blue ring', () => {
  const top = battleBlock('private buildTopBar()', 'private topLevelNodes()');
  // 当前非 Boss 关才叠 level_current 蓝色高亮圈；Boss 关直接显示橙/红齿轮。
  assert.match(top, /if \(node[.]current && !node[.]isBoss\)/);
  const nodes = battleBlock('private topLevelNodes()', 'private currentChapterEndLevel()');
  assert.match(nodes, /isBoss: isBoss/);
  assert.match(nodes, /showNumber: !passed && !isBoss/);
  assert.match(BATTLE, /isBoss: boolean;/);
});

test('drops the standalone preparation page in favour of the original tray', () => {
  // 原版没有独立的「准备页」，战斗直接开始，炮塔选择是底栏上的弹层。
  assert.doesNotMatch(BATTLE, /buildPreparationBar/);
  assert.doesNotMatch(BATTLE, /'开始战斗'/);
  assert.match(BATTLE, /private buildBuildTray\(\)/);
  assert.match(BATTLE, /private toggleBuildTray\(\)/);
});

test('renders the map full screen with green diamond build slots', () => {
  // 铺满而不是等比留边（等比留边会造成上下黑边）
  assert.match(
    RENDERER,
    /this[.]scale = Math[.]max\(this[.]viewportWidth \/ level[.]width, this[.]viewportHeight \/ level[.]height\)/,
  );
  assert.doesNotMatch(RENDERER, /this[.]scale = Math[.]min\(this[.]viewportWidth/);

  // 绿色菱形放置格
  const slots = RENDERER.slice(
    RENDERER.indexOf('private drawSlots(engine: GameEngine)'),
    RENDERER.indexOf('private drawRange('),
  );
  assert.ok(slots.length > 0);
  assert.match(slots, /moveTo\(slot[.]x, slot[.]y - half\)/);
  assert.match(slots, /lineTo\(slot[.]x \+ half, slot[.]y\)/);
  assert.match(slots, /rgba\(96,214,110/);
  // 旧的圆形 + 十字标记已经移除
  assert.doesNotMatch(slots, /arc\(slot[.]x, slot[.]y, 25, 0, TAU\)/);
});

test('draws the original tower level badge instead of a bare number', () => {
  assert.match(RENDERER, /private drawTowerLevelBadge\(/);
  assert.match(RENDERER, /tower_lv_bg[.]png/);
  assert.ok(existsSync(`${RAW}/${UI_ROOT}/ui/window/entrance/tower_lv_bg.png`));
  // 角标贴图必须被预加载，否则 Canvas 拿不到 ImageBitmap。
  assert.match(BATTLE, /paths[.]push\(`\$\{UI_ROOT\}\/ui\/window\/entrance\/tower_lv_bg[.]png`\)/);
});
