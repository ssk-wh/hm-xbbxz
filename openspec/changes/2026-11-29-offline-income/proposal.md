# 离线收益（本地化）

## 为什么

原版《小兵别嚣张》离开一段时间后回主菜单会弹「离线收益」：`离线期间你获得了` + 金币 `xN` + 金色领取按钮（见 `D:/my_projects/xbbxz/.tmp/hd-check/orig_menu2.png`，1080×2340 实拍）。
数据来自 `core_configs.json` 的 `prop_level[].OfflineCoin`，时间窗口来自 `defines.json` 的 `OFFLINE_MIN_DELTA_TIME = 300`、`OFFLINE_MAX_DELTA_TIME = 14400`。

原版领取按钮带「看广告 ×3」。本项目不联网、不接广告，因此只保留基础收益，不出现任何广告入口。

## 改了什么

- 新增 `entry/src/main/ets/game/offlineReward.ts`：由配置导出的 1800 关每分钟金币表（`OFFLINE_COIN_BY_LEVEL`）与 `offlineCoinRate(level)`。
- 新增 `entry/src/main/ets/game/offlineIncome.ts`：`computeOfflineIncome()`（5 分钟门槛、4 小时封顶、向下取整）、`formatOfflineDuration()`。
- `PlayerProfile` 增加 `lastSeenAt`；`ProfileStore` 落盘 `lastSeenAt`、`highFrameRate`、`showDamageNumbers`（后两项此前只存在内存，重启即丢，属缺陷修复）。
- 主菜单 `Index.ets`：`aboutToAppear` 结算并弹「离线收益」，`onPageHide` 刷新 `lastSeenAt`，领取即入账并保存。
- `ui/panelLayout.ts` 增加 `offline` 弹窗几何（620×470）。

## 影响

- 玩家离开 ≥5 分钟后回主菜单会看到离线收益弹窗，金币按「当前解锁关卡 × 离线分钟数」发放，最多 4 小时。
- 没有广告、没有联网，符合「不申请 INTERNET」的硬约束。
- 设置项现在重启后保持，与「系统设置」规格一致。
