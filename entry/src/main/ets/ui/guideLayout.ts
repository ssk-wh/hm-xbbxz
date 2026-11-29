import { UiRect } from './uiLayout';

/**
 * 原版 `ui/window/entrance` 首屏引导（引导1.png，432×936 截图换算到 750 设计宽，×1.7361）。
 *
 * 结构：底栏「炮塔」按钮被高亮（cricleshine 光圈）+ 白色气泡 + 手指指引，
 * 「技能」入口右上角挂红色感叹号角标。气泡与按钮都贴底，所以坐标按设计高度推算。
 * 原版气泡是 9 宫格精灵（`guide/bubble1.png` 为单角），这里用同色圆角矩形 + 菱形尾巴近似，
 * 不用自制图片替代原版美术。
 */
export const GUIDE_TEXT = '你的机枪塔可以升星了，快去试试吧';

/** 底栏 1334 基准画布：炮塔按钮 Stack 位于 (0, 1161.5)，按钮图 126×136。 */
const BOTTOM_BASE = 1161.5;
const TOWER_BUTTON = { x: 0, width: 140, height: 140 };

export interface GuideBubbleMetric {
  width: number;
  height: number;
  /** 气泡底边与「炮塔」按钮顶边的间距。 */
  gap: number;
  /** 菱形尾巴相对气泡左下角的偏移。 */
  tailX: number;
  tailSize: number;
  radius: number;
}

export const GUIDE_BUBBLE: GuideBubbleMetric = {
  width: 452,
  height: 118,
  gap: 34,
  tailX: 54,
  tailSize: 34,
  radius: 22
};

/** 手指指引：118×129 原图按 0.82 缩放，压在按钮左下角。 */
export const GUIDE_FINGER = { width: 96, height: 105, insetX: 6, insetY: 92 };
/** 光圈按按钮直径的 0.86 放大，围绕「炮塔」按钮中心。 */
export const GUIDE_RING = { scale: 0.94 };
/** 「技能」入口右上角红色角标，直径 46。 */
export const GUIDE_BADGE = { size: 46, offsetX: -6, offsetY: -6 };

export function bottomOffsetFor(designHeight: number): number {
  return Math.max(0, designHeight - 1334);
}

/** 「炮塔」按钮在画布中的位置。 */
export function towerButtonRect(designHeight: number): UiRect {
  return {
    x: TOWER_BUTTON.x,
    y: BOTTOM_BASE + bottomOffsetFor(designHeight),
    width: TOWER_BUTTON.width,
    height: TOWER_BUTTON.height
  };
}

/** 气泡：底边压在「炮塔」按钮上方，水平居中偏左，尾巴对准按钮。 */
export function guideBubbleRect(designHeight: number): UiRect {
  const tower = towerButtonRect(designHeight);
  const height = GUIDE_BUBBLE.height;
  return {
    x: 36,
    y: tower.y - GUIDE_BUBBLE.gap - height,
    width: GUIDE_BUBBLE.width,
    height
  };
}

/** 手指：贴在「炮塔」按钮左下，指向按钮中心。 */
export function guideFingerRect(designHeight: number): UiRect {
  const tower = towerButtonRect(designHeight);
  return {
    x: tower.x + GUIDE_FINGER.insetX,
    y: tower.y + GUIDE_FINGER.insetY,
    width: GUIDE_FINGER.width,
    height: GUIDE_FINGER.height
  };
}

/** 光圈：与「炮塔」按钮同心，边长 = 按钮边长 × 缩放。 */
export function guideRingRect(designHeight: number): UiRect {
  const tower = towerButtonRect(designHeight);
  const size = Math.round(tower.width * GUIDE_RING.scale);
  const grow = (tower.width - size) / 2;
  return { x: tower.x - grow + 6, y: tower.y - grow + 6, width: size, height: size };
}

/** 技能入口按钮：原版 rect (580.5, 126) 109×114。 */
export function guideBadgeRect(): UiRect {
  const button = { x: 580.5, y: 126, width: 109, height: 114 };
  return {
    x: button.x + button.width - GUIDE_BADGE.size + GUIDE_BADGE.offsetX,
    y: button.y + GUIDE_BADGE.offsetY,
    width: GUIDE_BADGE.size,
    height: GUIDE_BADGE.size
  };
}
