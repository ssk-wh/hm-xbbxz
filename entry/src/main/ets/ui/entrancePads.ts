/**
 * 首屏（= 原版战斗主界面）也要显示关卡塔位底座。
 *
 * 背景图按 `ImageFit.Cover` 铺满画布，等价于战斗渲染器的
 * `scale = max(width / levelWidth, height / levelHeight)` 居中裁切，
 * 所以这里用同一套换算把关卡坐标（1000×600）映射到设计画布。
 *
 * 底座尺寸与 `game/renderer.ets` 的 `PAD_HALF_WIDTH/PAD_HALF_HEIGHT` 必须一致：
 * renderer 是 .ets，单元测试无法 import，所以数值在这里复述，
 * 由 `test/entrance-pads.test.ts` 读源码校验两处相同。
 */
export const PAD_HALF_WIDTH = 12;
export const PAD_HALF_HEIGHT = 7.5;

export interface ScreenPoint {
  x: number;
  y: number;
}

export function levelToScreen(
  x: number,
  y: number,
  levelWidth: number,
  levelHeight: number,
  canvasWidth: number,
  canvasHeight: number
): ScreenPoint {
  const scale = Math.max(canvasWidth / levelWidth, canvasHeight / levelHeight);
  const offsetX = (canvasWidth - levelWidth * scale) / 2;
  const offsetY = (canvasHeight - levelHeight * scale) / 2;
  return { x: offsetX + x * scale, y: offsetY + y * scale };
}

/** 底座在屏幕上的尺寸（与 renderer.drawSlots 的 24×15 世界单位一致）。 */
export function padScreenSize(
  levelWidth: number,
  levelHeight: number,
  canvasWidth: number,
  canvasHeight: number
): { halfWidth: number; halfHeight: number } {
  const scale = Math.max(canvasWidth / levelWidth, canvasHeight / levelHeight);
  return { halfWidth: PAD_HALF_WIDTH * scale, halfHeight: PAD_HALF_HEIGHT * scale };
}
