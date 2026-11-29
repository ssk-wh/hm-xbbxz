import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import * as panelLayout from '../entry/src/main/ets/ui/panelLayout';

// panelLayout.ts 是纯 TS（不含 ArkUI 语法），可以直接 import。

const INDEX = readFileSync('entry/src/main/ets/pages/Index.ets', 'utf8');
const PROFILE = readFileSync('entry/src/main/ets/game/profile.ts', 'utf8');
const RENDERER = readFileSync('entry/src/main/ets/game/renderer.ets', 'utf8');
const BATTLE_VIEW = readFileSync('entry/src/main/ets/game/BattleView.ets', 'utf8');
const BATTLE_PAGE = readFileSync('entry/src/main/ets/pages/Battle.ets', 'utf8');

test('panel layout matches the measured 0.12.30 windows', async () => {
  const layout = panelLayout;
  // 实测：技能窗 646×820、系统设置 640×584、情报归档 646×800（750 宽设计单位）。
  assert.equal(layout.panelFrame('skill').width, 646);
  assert.equal(layout.panelFrame('skill').height, 820);
  assert.equal(layout.panelFrame('settings').width, 640);
  assert.equal(layout.panelFrame('settings').height, 584);
  assert.equal(layout.panelFrame('codex').width, 646);

  // 窗口水平居中，且不越出 750 宽画布。
  const origin = layout.panelOrigin('skill', 1334);
  assert.equal(origin.x, (750 - 646) / 2);
  assert.ok(origin.y >= 90);
  assert.ok(origin.y + origin.height <= 1334);

  // 关闭按钮在窗口内右上角。
  const close = layout.panelCloseRect('skill');
  assert.ok(close.x + close.width <= 646);
  assert.ok(close.y < 20);
});

test('panel layout keeps the codex grid and more drawer inside their panels', async () => {
  const layout = panelLayout;
  const grid = layout.CODEX_GRID;
  assert.equal(grid.columns, 3);
  assert.equal(grid.rows, 3);
  assert.equal(layout.CODEX_CELL_COUNT, 9);

  // 3×3 网格必须塞得进情报归档内容区（宽 646-48=598）。
  const content = layout.panelContentRect('codex');
  const gridWidth = grid.columns * grid.cellWidth + (grid.columns - 1) * grid.columnGap;
  assert.ok(gridWidth <= content.width, `codex grid ${gridWidth} > content ${content.width}`);
  const gridHeight = grid.rows * grid.cellHeight + (grid.rows - 1) * grid.rowGap;
  assert.ok(gridHeight <= content.height, `codex grid ${gridHeight} > content ${content.height}`);

  // 九宫格索引换算。
  assert.deepEqual(layout.codexCellRect(0), { x: 0, y: 0, width: grid.cellWidth, height: grid.cellHeight });
  assert.deepEqual(layout.codexCellRect(4), { x: grid.cellWidth + grid.columnGap, y: grid.cellHeight + grid.rowGap,
    width: grid.cellWidth, height: grid.cellHeight });

  // 更多抽屉：两个按钮竖排在「更多」按钮（x 638、y 60、94×89）下方，且不出右边。
  const first = layout.moreDrawerButtonRect(0);
  const second = layout.moreDrawerButtonRect(1);
  assert.ok(first.x + first.width <= 750);
  assert.ok(first.y >= 149, 'drawer must start below the 更多 button');
  assert.ok(second.y > first.y + first.height - 1);
  assert.ok(second.y + second.height <= 1334);
});

test('settings rows and skill rows follow the original panel content', async () => {
  const layout = panelLayout;
  assert.deepEqual(layout.SETTINGS_ROWS.map((row: { key: string }) => row.key), ['music', 'sound', 'frame', 'damage']);
  assert.deepEqual(layout.SETTINGS_ROWS.map((row: { label: string }) => row.label), ['音乐', '音效', '高帧率', '伤害数字']);

  // 绿色胶囊按钮（实测 200×30 @432 宽 → 347×52 @750 宽）。
  assert.equal(layout.SETTINGS_PILL.width, 347);
  assert.equal(layout.SETTINGS_PILL.height, 52);
  const settingsContent = layout.panelContentRect('settings');
  assert.ok(layout.SETTINGS_PILL.width <= settingsContent.width);
  assert.equal(layout.settingsRowTop(0), 0);
  assert.equal(layout.settingsRowTop(3), 3 * layout.SETTINGS_ROW_HEIGHT);
  assert.ok(layout.settingsRowTop(3) + layout.SETTINGS_ROW_HEIGHT <= settingsContent.height);

  // 技能行：4 行必须塞得进 820 高的窗口。
  const row = layout.skillRowMetric(layout.panelContentRect('skill').width);
  assert.ok(row.textX > row.iconSize);
  assert.ok(row.descriptionWidth > 0);
  // 原版一屏露出约 3 行半，其余滚动；行高必须落在实测区间内。
  assert.ok(layout.SKILL_ROW_HEIGHT >= 160 && layout.SKILL_ROW_HEIGHT <= 220);
  assert.ok(3 * layout.SKILL_ROW_HEIGHT <= layout.panelContentRect('skill').height);
});

test('index page wires the real panel chrome instead of the cream card', () => {
  // 旧实现是米黄卡片 + shop/titleicon + 蓝色返回箭头，必须全部移除。
  assert.ok(!INDEX.includes('titleicon.png'));
  assert.ok(!INDEX.includes('F7ECD4'));
  assert.ok(!INDEX.includes("'游戏音效'"));
  assert.ok(!INDEX.includes("'背景音乐'"));

  // 新实现使用原版绶带、红色关闭按钮与紫色底板。
  assert.ok(INDEX.includes('ui/window/upgrade/text_bg.png'));
  assert.ok(INDEX.includes('ui/window/upgrade/button_close.png'));
  assert.ok(INDEX.includes('panelRibbonRect(this.panel)'));
  assert.ok(INDEX.includes('panelCloseRect(this.panel)'));

  // 标题与原版一致。
  assert.ok(INDEX.includes("return '技能';"));
  assert.ok(INDEX.includes("return '系统设置';"));
  assert.ok(INDEX.includes("return '情报归档';"));
});

test('more button opens a drawer with 设置 and 档案 entries', () => {
  assert.ok(INDEX.includes('@State private moreOpen: boolean = false;'));
  assert.ok(INDEX.includes('this.moreOpen = !this.moreOpen;'));
  assert.ok(INDEX.includes('private buildMoreDrawer()'));
  assert.ok(INDEX.includes("Text('设置')"));
  assert.ok(INDEX.includes("Text('档案')"));
  assert.ok(INDEX.includes("this.panel = 'codex';"));
  // 旧行为是「更多」直接弹设置，必须改掉。
  assert.ok(!INDEX.includes(".onClick(() => {\n      this.panel = 'settings';\n    })"));
});

test('codex derives known enemies from the level waves', () => {
  assert.ok(INDEX.includes('private codexEntries(): CodexEntry[]'));
  assert.ok(INDEX.includes('import { ChapterSummary, chapters, enemyDefinitions, heroDefinitions, levels, skills, towerDefinitions }'));
  assert.ok(INDEX.includes("for (const group of wave.groups)"));
  assert.ok(INDEX.includes('firstLevels.set(group.enemyId, order)'));
  assert.ok(INDEX.includes('known: row.firstLevel > 0 && row.firstLevel <= unlocked'));
  assert.ok(INDEX.includes("Text('WANTED')"));
  assert.ok(INDEX.includes("entry.known ? entry.name : '未知敌人'"));
  assert.ok(INDEX.includes('CODEX_CELL_COUNT'));
});

test('settings toggles 高帧率 and 伤害数字 reach the battle', () => {
  assert.ok(PROFILE.includes('highFrameRate: boolean = true;'));
  assert.ok(PROFILE.includes('showDamageNumbers: boolean = true;'));
  assert.ok(INDEX.includes("if (key === 'frame')"));
  assert.ok(INDEX.includes('this.profile.highFrameRate = next;'));
  assert.ok(INDEX.includes('this.profile.showDamageNumbers = next;'));

  assert.ok(BATTLE_PAGE.includes('showDamageNumbers: this.profile.showDamageNumbers'));
  assert.ok(BATTLE_PAGE.includes('highFrameRate: this.profile.highFrameRate'));
  assert.ok(BATTLE_VIEW.includes('@Prop showDamageNumbers: boolean;'));
  assert.ok(BATTLE_VIEW.includes('@Prop highFrameRate: boolean;'));
  assert.ok(BATTLE_VIEW.includes('this.renderer.draw(this.engine, this.showDamageNumbers)'));
  assert.ok(BATTLE_VIEW.includes('this.highFrameRate ? 8 : 16'));

  assert.ok(RENDERER.includes('draw(engine: GameEngine, showDamageNumbers: boolean = true): void {'));
  assert.ok(RENDERER.includes("if (!showDamageNumbers) {"));
});
