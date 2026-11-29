import { UiRect, UiSize } from './uiLayout';

/**
 * 主菜单弹层几何（设计坐标，宽 750）。
 *
 * 依据 `D:/my_projects/xbbxz/apk示意图/游戏实际截图` 的 0.12.30 实拍：
 * 技能.png / 系统设置1.png / 情报归档.png 均为 432×936，换算到 750 宽需 ×1.7361。
 *   - 技能窗口  左侧 30、右侧 402 → 宽 372 → 646；上 228、下 700 → 高 472 → 820
 *   - 设置窗口  左侧 33、右侧 400 → 宽 367 → 640；上 295、下 630 → 高 335 → 584
 *   - 情报窗口  左侧 30、右侧 402 → 宽 372 → 646；上 196、下 656 → 高 460 → 800
 *   - 标题绶带  技能 122..310 → 宽 188 → 326；高 38 → 66
 *   - 关闭按钮  技能 358..398 → 边长 40 → 69
 * 逐屏像素表见 plans 索引 §3 的 D16/D17/D18。
 */
export type PanelName = 'hero' | 'skill' | 'settings' | 'shop' | 'upgrade' | 'codex' | 'offline';

export interface PanelFrame {
  /** 窗口宽（设计单位）。 */
  width: number;
  /** 窗口高（设计单位）。 */
  height: number;
  /** 标题绶带（原版 upgrade/text_bg.png）宽。 */
  ribbonWidth: number;
  /** 标题绶带高。 */
  ribbonHeight: number;
  /** 右上角关闭按钮（upgrade/button_close.png）边长。 */
  closeSize: number;
  /** 关闭按钮距窗口右沿的留白。 */
  closeInset: number;
  /** 内容区距窗口顶部的偏移（让出绶带）。 */
  contentTop: number;
  /** 内容区左右内边距。 */
  contentInset: number;
}

export const PANEL_FRAMES: Record<PanelName, PanelFrame> = {
  hero: { width: 650, height: 860, ribbonWidth: 280, ribbonHeight: 66, closeSize: 69, closeInset: 10, contentTop: 92, contentInset: 24 },
  skill: { width: 646, height: 820, ribbonWidth: 326, ribbonHeight: 66, closeSize: 69, closeInset: 10, contentTop: 88, contentInset: 24 },
  settings: { width: 640, height: 584, ribbonWidth: 250, ribbonHeight: 66, closeSize: 69, closeInset: 10, contentTop: 84, contentInset: 24 },
  shop: { width: 646, height: 620, ribbonWidth: 250, ribbonHeight: 66, closeSize: 69, closeInset: 10, contentTop: 88, contentInset: 24 },
  upgrade: { width: 650, height: 860, ribbonWidth: 326, ribbonHeight: 66, closeSize: 69, closeInset: 10, contentTop: 92, contentInset: 24 },
  codex: { width: 646, height: 800, ribbonWidth: 300, ribbonHeight: 70, closeSize: 69, closeInset: 10, contentTop: 92, contentInset: 24 },
  // 离线收益：实拍 `orig_main` 同源弹窗（1080×2340）左侧 77、右侧 684、上 462、下 918 → 约 610×460。
  offline: { width: 620, height: 470, ribbonWidth: 300, ribbonHeight: 66, closeSize: 69, closeInset: 10, contentTop: 86, contentInset: 20 },
};

export function panelFrame(panel: string): PanelFrame {
  if (panel === 'skill') {
    return PANEL_FRAMES.skill;
  }
  if (panel === 'settings') {
    return PANEL_FRAMES.settings;
  }
  if (panel === 'shop') {
    return PANEL_FRAMES.shop;
  }
  if (panel === 'codex') {
    return PANEL_FRAMES.codex;
  }
  if (panel === 'offline') {
    return PANEL_FRAMES.offline;
  }
  if (panel === 'hero') {
    return PANEL_FRAMES.hero;
  }
  return PANEL_FRAMES.upgrade;
}

/** 窗口左上角：水平居中、垂直居中但至少留 90 的顶部空间。 */
export function panelOrigin(panel: string, designHeight: number): UiRect {
  const frame = panelFrame(panel);
  const y = Math.max(90, (designHeight - frame.height) / 2);
  return { x: (750 - frame.width) / 2, y, width: frame.width, height: frame.height };
}

export function panelContentRect(panel: string): UiRect {
  const frame = panelFrame(panel);
  return {
    x: frame.contentInset,
    y: frame.contentTop,
    width: frame.width - frame.contentInset * 2,
    height: frame.height - frame.contentTop - 16,
  };
}

export function panelRibbonRect(panel: string): UiRect {
  const frame = panelFrame(panel);
  return {
    x: (frame.width - frame.ribbonWidth) / 2,
    y: -6,
    width: frame.ribbonWidth,
    height: frame.ribbonHeight,
  };
}

export function panelCloseRect(panel: string): UiRect {
  const frame = panelFrame(panel);
  return {
    x: frame.width - frame.closeSize - frame.closeInset,
    y: -2,
    width: frame.closeSize,
    height: frame.closeSize * 1.08,
  };
}

/** 技能行：原版 4 行等高，图标 96、文案右移 124、底部红字解锁提示。 */
export interface SkillRowMetric {
  height: number;
  iconSize: number;
  iconX: number;
  iconY: number;
  textX: number;
  nameY: number;
  descriptionY: number;
  descriptionWidth: number;
  unlockY: number;
}

export const SKILL_ROW_HEIGHT = 196;

export function skillRowMetric(panelWidth: number): SkillRowMetric {
  return {
    height: SKILL_ROW_HEIGHT,
    iconSize: 96,
    iconX: 16,
    iconY: 16,
    textX: 124,
    nameY: 18,
    descriptionY: 58,
    descriptionWidth: panelWidth - 124 - 8,
    unlockY: 148,
  };
}

export interface SettingsRowDefinition {
  key: string;
  label: string;
}

/** 原版 `系统设置`：音乐 / 音效 / 高帧率 / 伤害数字，右侧绿色胶囊按钮。 */
export const SETTINGS_ROWS: SettingsRowDefinition[] = [
  { key: 'music', label: '音乐' },
  { key: 'sound', label: '音效' },
  { key: 'frame', label: '高帧率' },
  { key: 'damage', label: '伤害数字' },
];

export const SETTINGS_ROW_HEIGHT = 82;
export const SETTINGS_PILL: UiSize = { width: 347, height: 52 };

export function settingsRowTop(index: number): number {
  return index * SETTINGS_ROW_HEIGHT;
}

export function settingsPillX(panelWidth: number): number {
  return panelWidth - SETTINGS_PILL.width;
}

/** 情报归档：3×3 WANTED 海报格，格子 176×208、列距 12、行距 14。 */
export interface CodexGridDefinition {
  columns: number;
  rows: number;
  cellWidth: number;
  cellHeight: number;
  columnGap: number;
  rowGap: number;
  posterHeight: number;
  nameBarHeight: number;
}

export const CODEX_GRID: CodexGridDefinition = {
  columns: 3,
  rows: 3,
  cellWidth: 176,
  cellHeight: 208,
  columnGap: 12,
  rowGap: 14,
  posterHeight: 170,
  nameBarHeight: 38,
};

export const CODEX_CELL_COUNT = CODEX_GRID.columns * CODEX_GRID.rows;

export function codexCellRect(index: number): UiRect {
  const column = index % CODEX_GRID.columns;
  const row = Math.floor(index / CODEX_GRID.columns);
  return {
    x: column * (CODEX_GRID.cellWidth + CODEX_GRID.columnGap),
    y: row * (CODEX_GRID.cellHeight + CODEX_GRID.rowGap),
    width: CODEX_GRID.cellWidth,
    height: CODEX_GRID.cellHeight,
  };
}

/** 更多抽屉：原版点「更多」后右侧竖排「设置」「档案」两个绿色方块按钮。 */
export const MORE_DRAWER_BUTTON: UiRect = { x: 636, y: 158, width: 96, height: 112 };
export const MORE_DRAWER_PITCH = 122;

export function moreDrawerButtonRect(index: number): UiRect {
  return {
    x: MORE_DRAWER_BUTTON.x,
    y: MORE_DRAWER_BUTTON.y + index * MORE_DRAWER_PITCH,
    width: MORE_DRAWER_BUTTON.width,
    height: MORE_DRAWER_BUTTON.height,
  };
}
