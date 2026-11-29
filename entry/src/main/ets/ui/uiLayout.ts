export const UI_ROOT = 'game_assets/ui';
export const UI_WIDTH = 750;
export const UI_HEIGHT = 1334;
export const HERO_ANIMATION_ROOT = 'game_assets/hero_animations';

export interface UiPoint {
  x: number;
  y: number;
}

export interface UiSize {
  width: number;
  height: number;
}

export interface UiRect {
  x: number;
  y: number;
  width: number;
  height: number;
}

export interface HeroAnimationDefinition {
  frameCount: number;
  duration: number;
  width: number;
  height: number;
}

const HERO_ANIMATIONS: Record<string, HeroAnimationDefinition> = {
  '1': { frameCount: 30, duration: 2000, width: 167, height: 192 },
  '2': { frameCount: 40, duration: 2667, width: 142, height: 192 },
  '3': { frameCount: 40, duration: 2667, width: 161, height: 192 },
  '4': { frameCount: 40, duration: 2667, width: 141, height: 192 },
  '5': { frameCount: 40, duration: 2667, width: 192, height: 155 },
  '6': { frameCount: 40, duration: 2667, width: 192, height: 185 },
  '7': { frameCount: 40, duration: 2667, width: 127, height: 192 },
  '8': { frameCount: 40, duration: 2667, width: 148, height: 192 },
  '9': { frameCount: 40, duration: 2667, width: 146, height: 192 },
  '10': { frameCount: 40, duration: 2667, width: 152, height: 192 },
  '11': { frameCount: 40, duration: 2667, width: 192, height: 191 },
  '12': { frameCount: 40, duration: 2667, width: 192, height: 176 },
  '7001': { frameCount: 40, duration: 2667, width: 148, height: 192 },
  '7002': { frameCount: 40, duration: 2667, width: 106, height: 192 },
  '7003': { frameCount: 40, duration: 2667, width: 165, height: 192 },
  '7004': { frameCount: 40, duration: 2667, width: 127, height: 192 },
  '7005': { frameCount: 40, duration: 2667, width: 181, height: 192 },
  '7006': { frameCount: 40, duration: 2667, width: 192, height: 170 },
  '8001': { frameCount: 40, duration: 2667, width: 149, height: 192 },
  '8002': { frameCount: 40, duration: 2667, width: 122, height: 192 },
  '8003': { frameCount: 40, duration: 2667, width: 167, height: 192 },
  '8004': { frameCount: 40, duration: 2667, width: 158, height: 192 },
  '8005': { frameCount: 40, duration: 2667, width: 173, height: 192 },
  '8006': { frameCount: 40, duration: 2667, width: 164, height: 192 },
};

/**
 * 世界地图浮岛。坐标取自 `worldmap` prefab：`x/y` 是相对 750×1334 画布中心的
 * 中心点（Unity 向上为正），`width/height` 是设计尺寸。
 * 顺序即绘制顺序（先画的在下层），chapter1 最后绘制、压在其它岛上面。
 */
export interface WorldIsland {
  art: string;
  x: number;
  y: number;
  width: number;
  height: number;
}

export const WORLD_ISLANDS: WorldIsland[] = [
  { art: 'chapter4_1.png', x: 153.15, y: 339.9, width: 377.7, height: 364.2 },
  { art: 'chapter5.png', x: -96.165, y: 207, width: 559.1, height: 362.2 },
  { art: 'chapter3.png', x: 40.035, y: -10, width: 585.5, height: 396.1 },
  { art: 'chapter2.png', x: -188, y: -208, width: 489.8, height: 390 },
  { art: 'chapter1.png', x: 99, y: -363.6, width: 656, height: 493 },
];

/** `worldmap/Levels` 容器中心（相对 750×1334 画布中心，Unity 向上为正）。 */
export const WORLD_LEVELS_ORIGIN: UiPoint = { x: -33, y: -49 };

export const WORLD_NODES: UiPoint[] = [
  { x: -62.8, y: -396.0 },
  { x: 301.5, y: -331.5 },
  { x: 119.0, y: -288.0 },
  { x: -16.0, y: -190.6 },
  { x: -101.3, y: -137.7 },
  { x: -164.3, y: -69.2 },
  { x: -86.2, y: 56.2 },
  { x: 76.7, y: 29.5 },
  { x: 157.0, y: 109.1 },
  { x: -125.8, y: 253.3 },
  { x: 0.0, y: 258.1 },
  { x: 68.2, y: 335.6 },
  { x: 150.2, y: 394.6 },
  { x: 101.8, y: 453.6 },
  { x: 306.5, y: 447.1 },
  { x: 213.2, y: 447.1 },
];

export function uiScale(viewportWidth: number, viewportHeight: number, densityPixels: number): number {
  const safeDensity = densityPixels > 0 ? densityPixels : 1;
  return Math.max(0.1, Math.min(viewportWidth / safeDensity / UI_WIDTH, viewportHeight / safeDensity / UI_HEIGHT));
}

export function heroAnimation(heroId: string): HeroAnimationDefinition | undefined {
  const match = /^hero_(\d+)$/.exec(heroId);
  return match ? HERO_ANIMATIONS[match[1]] : undefined;
}

export function heroAnimationFrames(heroId: string): string[] {
  const animation = heroAnimation(heroId);
  const match = /^hero_(\d+)$/.exec(heroId);
  if (!animation || !match) {
    return [];
  }
  const frames: string[] = [];
  for (let index = 0; index < animation.frameCount; index++) {
    frames.push(`${HERO_ANIMATION_ROOT}/hero_${match[1]}/frame_${String(index).padStart(3, '0')}.png`);
  }
  return frames;
}

export function heroAnimationDisplaySize(heroId: string, maxSize: number): UiSize {
  const animation = heroAnimation(heroId);
  if (!animation) {
    return { width: maxSize, height: maxSize };
  }
  const scale = maxSize / Math.max(animation.width, animation.height);
  return { width: animation.width * scale, height: animation.height * scale };
}

export function heroPortrait(heroId: string): string {
  const match = /^hero_(\d+)$/.exec(heroId);
  if (!match) {
    return `${UI_ROOT}/ui/icon/record/active/1.png`;
  }
  const value = Number(match[1]);
  if (value >= 7001 && value <= 7006) {
    return `${UI_ROOT}/ui/icon/record/active/monkey_${value - 7000}.png`;
  }
  if (value >= 8001 && value <= 8006) {
    return `${UI_ROOT}/ui/icon/record/active/peng_${value - 8000}.png`;
  }
  if (value === 11) {
    return `${UI_ROOT}/ui/icon/record/active/12.png`;
  }
  if (value === 12) {
    return `${UI_ROOT}/ui/icon/record/active/11.png`;
  }
  return `${UI_ROOT}/ui/icon/record/active/${Math.max(1, value)}.png`;
}

/** 第 index 个章节节点在画布上的中心点（相对 750×1334 画布中心，Unity 向上为正）。 */
export function worldNodeCenter(index: number): UiPoint {
  const point = WORLD_NODES[Math.max(0, Math.min(WORLD_NODES.length - 1, index))];
  return { x: WORLD_LEVELS_ORIGIN.x + point.x, y: WORLD_LEVELS_ORIGIN.y + point.y };
}

/**
 * 炮塔图鉴（原版 upgrade 界面）布局，单位：750 宽设计稿，均为相对「分组块顶部」的偏移。
 * 数值来源：`apk示意图/游戏实际截图/炮塔界面1.png`、`炮塔界面2.png`(432×936) 实测后 ×1.7361；
 * 绶带中心 y=333/551/772、组间距 218~221px、卡片约 92×100、四列铺满 x=20..414。
 */
export interface TowerBookLayout {
  banner: UiRect;
  cardWidth: number;
  cardHeight: number;
  columnX: number[];
  rowY: number[];
}

export const TOWER_BOOK_LAYOUT: TowerBookLayout = {
  banner: { x: 30, y: 0, width: 690, height: 73 },
  cardWidth: 160,
  cardHeight: 174,
  columnX: [35, 212, 389, 566],
  rowY: [96, 282],
};

/** 分组之间的留白；分组高度由行数决定（见 `towerBookGroupHeight`）。 */
export const TOWER_BOOK_GROUP_GAP = 40;

/**
 * 一个分组块的高度：横幅 + 若干行卡片 + 组间留白。
 * 卡片数除以 4 得到行数（每行 4 张），超出 2 行的部分不参与布局。
 */
export function towerBookGroupHeight(rowCount: number): number {
  const rows = Math.max(1, Math.min(TOWER_BOOK_LAYOUT.rowY.length, rowCount));
  return TOWER_BOOK_LAYOUT.rowY[rows - 1] + TOWER_BOOK_LAYOUT.cardHeight + TOWER_BOOK_GROUP_GAP;
}

/** 顶栏元素，顶部锚定，长屏时不做竖直居中偏移。 */
export const TOWER_BOOK_BACK: UiRect = { x: 20, y: 20, width: 72, height: 72 };
export const TOWER_BOOK_GEM_PILL: UiRect = { x: 255, y: 34, width: 179, height: 46 };
export const TOWER_BOOK_GEAR_PILL: UiRect = { x: 500, y: 31, width: 184, height: 46 };

/** 组内第 (column,row) 张卡片相对分组块顶部的矩形。 */
export function towerBookCardRect(column: number, row: number): UiRect {
  const layout = TOWER_BOOK_LAYOUT;
  const c = Math.max(0, Math.min(layout.columnX.length - 1, column));
  const r = Math.max(0, Math.min(layout.rowY.length - 1, row));
  return {
    x: layout.columnX[c],
    y: layout.rowY[r],
    width: layout.cardWidth,
    height: layout.cardHeight,
  };
}

/**
 * 金币显示：原版千位以上缩写为 K/M（如 1380 → 1.38K，1234567 → 1.23M），
 * 小数最多两位并去掉末尾 0。
 */
export function formatCoins(value: number): string {
  const amount = Math.max(0, Math.floor(value));
  if (amount < 1000) {
    return `${amount}`;
  }
  if (amount < 1000000) {
    return `${trimTrailingZeros(amount / 1000)}K`;
  }
  return `${trimTrailingZeros(amount / 1000000)}M`;
}

function trimTrailingZeros(value: number): string {
  const text = value >= 100 ? value.toFixed(0) : value.toFixed(2);
  if (text.indexOf('.') < 0) {
    return text;
  }
  return text.replace(/0+$/, '').replace(/\.$/, '');
}
