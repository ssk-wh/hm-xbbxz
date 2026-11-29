import { offlineCoinRate } from './offlineReward';

/**
 * 原版 `defines.json` 的离线收益窗口：
 * - `OFFLINE_MIN_DELTA_TIME = 300`：离开不足 5 分钟不结算；
 * - `OFFLINE_MAX_DELTA_TIME = 14400`：最多累计 4 小时；
 * - `AD_OFFLINE_GAIN_DOUBLE = 1`：原版看广告翻倍，离线版不实现广告，只保留基础收益。
 */
export const OFFLINE_MIN_SECONDS = 300;
export const OFFLINE_MAX_SECONDS = 14400;

export interface OfflineIncome {
  /** 实际结算的秒数（已按上下限夹取）。 */
  seconds: number;
  /** 是否因为超过 4 小时被截断。 */
  capped: boolean;
  /** 结算金币数（向下取整，与原版整数金币一致）。 */
  coins: number;
  /** 每分钟金币产出，便于界面显示「≈N/分钟」。 */
  rate: number;
}

/** 没有离线收益时的空结果。 */
export function emptyOfflineIncome(): OfflineIncome {
  return { seconds: 0, capped: false, coins: 0, rate: 0 };
}

/**
 * 计算一次离线收益。
 *
 * @param lastSeenAt 上次离开的时间戳（毫秒），0/非法值表示没有记录。
 * @param now 当前时间戳（毫秒）。
 * @param level 结算基准关卡（用玩家当前最高解锁关卡，与原版一致）。
 */
export function computeOfflineIncome(lastSeenAt: number, now: number, level: number): OfflineIncome {
  if (!Number.isFinite(lastSeenAt) || lastSeenAt <= 0 || !Number.isFinite(now)) {
    return emptyOfflineIncome();
  }
  const elapsed = Math.floor((now - lastSeenAt) / 1000);
  if (elapsed < OFFLINE_MIN_SECONDS) {
    return emptyOfflineIncome();
  }
  const capped = elapsed > OFFLINE_MAX_SECONDS;
  const seconds = capped ? OFFLINE_MAX_SECONDS : elapsed;
  const rate = offlineCoinRate(level);
  const coins = Math.floor(rate * (seconds / 60));
  if (coins <= 0) {
    return emptyOfflineIncome();
  }
  return { seconds, capped, coins, rate };
}

/** 界面用的时长文案，例如 `3小时20分`、`45分钟`。 */
export function formatOfflineDuration(seconds: number): string {
  const total = Math.max(0, Math.floor(seconds / 60));
  const hours = Math.floor(total / 60);
  const minutes = total % 60;
  if (hours <= 0) {
    return `${minutes}分钟`;
  }
  return minutes === 0 ? `${hours}小时` : `${hours}小时${minutes}分`;
}
