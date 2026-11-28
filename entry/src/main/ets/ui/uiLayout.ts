export const UI_ROOT = 'game_assets/ui';
export const UI_WIDTH = 750;
export const UI_HEIGHT = 1334;

export interface UiPoint {
  x: number;
  y: number;
}

export interface UiRect {
  x: number;
  y: number;
  width: number;
  height: number;
}

export const WORLD_CHAPTERS: UiRect[] = [
  { x: 99, y: -363.6, width: 656, height: 493 },
  { x: -188, y: -208, width: 489.8, height: 390 },
  { x: 40.035, y: -10, width: 585.5, height: 396.1 },
  { x: 153.15, y: 339.9, width: 377.7, height: 364.2 },
  { x: -96.165, y: 207, width: 559.1, height: 362.2 },
];

export const WORLD_CHAPTER_ART = [
  'chapter1.png',
  'chapter2.png',
  'chapter3.png',
  'chapter4_1.png',
  'chapter5.png',
];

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

export function worldNodeRect(index: number): UiRect {
  const point = WORLD_NODES[Math.max(0, Math.min(WORLD_NODES.length - 1, index))];
  return { x: point.x - 42, y: point.y - 42, width: 84, height: 84 };
}
