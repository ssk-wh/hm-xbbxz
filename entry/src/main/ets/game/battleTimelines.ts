/** 战斗界面通用时间轴采样（纯函数，便于 Node 侧回归测试）。 */

export function clamp01(value: number): number {
  return Math.max(0, Math.min(1, value));
}

export function easeOutCubic(value: number): number {
  const inverted = 1 - value;
  return 1 - inverted * inverted * inverted;
}

/** 敌人预警：滑入 0.6s → 停留 3s → 滑出 0.6s。 */
export const ENEMY_HINT_IN_SECONDS = 0.6;
export const ENEMY_HINT_HOLD_SECONDS = 3;
export const ENEMY_HINT_OUT_SECONDS = 0.6;
export const ENEMY_HINT_HIDDEN_X = 835.6;
/** 原版 `DOAnchorPosX(410 → 12)`：绝对 left = 835.6 - 410 + 12 = 437.6。 */
export const ENEMY_HINT_SHOWN_X = 437.6;
export const ENEMY_HINT_TOTAL_SECONDS =
  ENEMY_HINT_IN_SECONDS + ENEMY_HINT_HOLD_SECONDS + ENEMY_HINT_OUT_SECONDS;

/** 返回预警面板的 left（设计稿坐标），从屏外滑入再滑出。 */
export function sampleEnemyHint(elapsed: number): number {
  if (elapsed <= 0 || elapsed >= ENEMY_HINT_TOTAL_SECONDS) {
    return ENEMY_HINT_HIDDEN_X;
  }
  if (elapsed < ENEMY_HINT_IN_SECONDS) {
    const t = easeOutCubic(elapsed / ENEMY_HINT_IN_SECONDS);
    return ENEMY_HINT_HIDDEN_X + (ENEMY_HINT_SHOWN_X - ENEMY_HINT_HIDDEN_X) * t;
  }
  if (elapsed < ENEMY_HINT_IN_SECONDS + ENEMY_HINT_HOLD_SECONDS) {
    return ENEMY_HINT_SHOWN_X;
  }
  const t = clamp01(
    (elapsed - ENEMY_HINT_IN_SECONDS - ENEMY_HINT_HOLD_SECONDS) / ENEMY_HINT_OUT_SECONDS,
  );
  return ENEMY_HINT_SHOWN_X + (ENEMY_HINT_HIDDEN_X - ENEMY_HINT_SHOWN_X) * t;
}

/** Boss 预警横幅总时长（原版 hint_level_boss，2.0833s）。 */
export const BOSS_BANNER_DURATION = 2.0833;

export interface BossBannerAnimation {
  alpha: number;
  scale: number;
}

/**
 * Boss 预警横幅：0→0.25s 淡入放大，0.25→1.6s 停留，1.6→2.0833s 淡出。
 * 横幅关键帧未在已提取数据中出现，按原版常见节奏近似；红闪关键帧是查实的。
 */
export function sampleBossBanner(elapsed: number): BossBannerAnimation {
  if (elapsed <= 0 || elapsed >= BOSS_BANNER_DURATION) {
    return { alpha: 0, scale: 0.8 };
  }
  if (elapsed < 0.25) {
    const t = easeOutCubic(elapsed / 0.25);
    return { alpha: t, scale: 0.8 + 0.2 * t };
  }
  if (elapsed > 1.6) {
    const t = clamp01((elapsed - 1.6) / (BOSS_BANNER_DURATION - 1.6));
    return { alpha: 1 - t, scale: 1 };
  }
  return { alpha: 1, scale: 1 };
}

/** Boss 预警红闪：0→0.567 涨到 1 →1.1333 归零 →1.6667 再涨 →2.2 归零。 */
const BOSS_WARNING_KEYS: number[] = [0, 0.567, 1.1333, 1.6667, 2.2];
const BOSS_WARNING_VALUES: number[] = [0, 1, 0, 1, 0];
export const BOSS_WARNING_DURATION = 2.2;

/** 返回 Boss 红闪不透明度（0~1），两次脉冲。 */
export function sampleBossWarning(elapsed: number): number {
  if (elapsed <= 0 || elapsed >= BOSS_WARNING_DURATION) {
    return 0;
  }
  for (let index = 1; index < BOSS_WARNING_KEYS.length; index++) {
    const from = BOSS_WARNING_KEYS[index - 1];
    const to = BOSS_WARNING_KEYS[index];
    if (elapsed <= to) {
      const t = clamp01((elapsed - from) / (to - from));
      return BOSS_WARNING_VALUES[index - 1]
        + (BOSS_WARNING_VALUES[index] - BOSS_WARNING_VALUES[index - 1]) * t;
    }
  }
  return 0;
}
