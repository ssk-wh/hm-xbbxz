/**
 * 原版**炮塔槽栏**几何（关卡战斗界面底栏上方那一片菱形格）。
 *
 * 数据来源：`preview/original/battle-level12-live.png`（原版 0.12.30 实拍，1080×2340）
 * 按 1080/750 = 1.44 折成 750 宽设计坐标后测量，测量方法是叠加 25 单位网格
 * （`.tmp/hd-check/grid_tray.png`）读取菱形底座中心与边长：
 *
 * - 槽位是 **5 列 × 3 行的交错网格**，不是「一行 3 张卡片」；
 * - 行中心距屏幕底部：第一行 500、第二行 380、第三行 259（设计单位）；
 * - 第一/三行首列中心 x = 33，列距 145；第二行整体右移 67（半格交错）；
 * - 菱形底座约 94 × 71；
 * - 右下角另有一个圆形装置（直径约 107，中心 x = 656，距底 264），本文件只记录几何。
 *
 * 设计高度随设备变化（`Index`/`BattleView` 用 `designHeight` 传进来），所以所有纵向位置
 * 都以「距设计区底部」表达，由 `trayRowCenterY` 换算成画布 y。
 */
export interface TrayPadMetric {
  x: number;
  y: number;
  width: number;
  height: number;
}

export const TRAY_COLUMNS = 5;
export const TRAY_ROWS = 3;
export const TRAY_CAPACITY = TRAY_COLUMNS * TRAY_ROWS;

/** 菱形底座尺寸（设计单位），实测 94 × 71。 */
export const TRAY_PAD_WIDTH = 94;
export const TRAY_PAD_HEIGHT = 71;

/** 列距与半格交错量。 */
export const TRAY_COLUMN_PITCH = 145;
export const TRAY_STAGGER = 67;

/** 行距（第一行与第三行之间隔两行）。 */
export const TRAY_ROW_PITCH = 120;

/** 第一列中心 x。 */
export const TRAY_FIRST_COLUMN_X = 33;

/** 最后一行中心距设计区底部的距离。 */
export const TRAY_BOTTOM_ROW_GAP = 259;

/** 右下角圆柱装置（炮塔仓库入口）。 */
export const TRAY_DISC_X = 656;
export const TRAY_DISC_BOTTOM_GAP = 264;
export const TRAY_DISC_DIAMETER = 107;

/** 第 `row` 行（0 起）中心相对设计区底部的距离。 */
export function trayRowBottomGap(row: number): number {
  return TRAY_BOTTOM_ROW_GAP + (TRAY_ROWS - 1 - row) * TRAY_ROW_PITCH;
}

/** 第 `row` 行中心的画布 y。 */
export function trayRowCenterY(designHeight: number, row: number): number {
  return designHeight - trayRowBottomGap(row);
}

/** 第 `row` 行第 `column` 列中心的 x（奇数行右移半格）。 */
export function trayColumnCenterX(row: number, column: number): number {
  const stagger = row % 2 === 1 ? TRAY_STAGGER : 0;
  return TRAY_FIRST_COLUMN_X + column * TRAY_COLUMN_PITCH + stagger;
}

/** 槽位矩形（左上角坐标 + 尺寸）。 */
export function trayPadRect(designHeight: number, row: number, column: number): TrayPadMetric {
  const centerX = trayColumnCenterX(row, column);
  const centerY = trayRowCenterY(designHeight, row);
  return {
    x: centerX - TRAY_PAD_WIDTH / 2,
    y: centerY - TRAY_PAD_HEIGHT / 2,
    width: TRAY_PAD_WIDTH,
    height: TRAY_PAD_HEIGHT,
  };
}

/** 按行优先序号（0..14）取槽位矩形。 */
export function trayPadAt(designHeight: number, index: number): TrayPadMetric {
  const row = Math.floor(index / TRAY_COLUMNS);
  const column = index % TRAY_COLUMNS;
  return trayPadRect(designHeight, row, column);
}

/** 右下角圆形装置中心（画布坐标）。 */
export function trayDiscCenter(designHeight: number): TrayPadMetric {
  return {
    x: TRAY_DISC_X,
    y: designHeight - TRAY_DISC_BOTTOM_GAP,
    width: TRAY_DISC_DIAMETER,
    height: TRAY_DISC_DIAMETER,
  };
}
