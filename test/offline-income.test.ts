import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import test from 'node:test';
import * as offline from '../entry/src/main/ets/game/offlineIncome';
import * as reward from '../entry/src/main/ets/game/offlineReward';
import * as panelLayout from '../entry/src/main/ets/ui/panelLayout';

// offlineReward.ts / offlineIncome.ts 是纯 TS，可以直接 import。

const INDEX = readFileSync('entry/src/main/ets/pages/Index.ets', 'utf8');
const STORAGE = readFileSync('entry/src/main/ets/game/storage.ets', 'utf8');

const MINUTE = 60 * 1000;
const NOW = 1_800_000_000_000;

test('offline coin table keeps the original prop_level values', async () => {
  // 1800 关一一对应 prop_level[].OfflineCoin，锚点取自 core_configs.json。
  assert.equal(reward.OFFLINE_COIN_BY_LEVEL.length, 1800);
  assert.equal(reward.offlineCoinRate(1), 0);
  assert.equal(reward.offlineCoinRate(4), 1.3);
  assert.equal(reward.offlineCoinRate(13), 2.15);
  assert.equal(reward.offlineCoinRate(60), 7);
  assert.equal(reward.offlineCoinRate(100), 9.9);
  assert.equal(reward.offlineCoinRate(1800), 179.9);
  // 越界夹到首尾关卡。
  assert.equal(reward.offlineCoinRate(0), 0);
  assert.equal(reward.offlineCoinRate(99999), 179.9);
  assert.equal(reward.offlineCoinRate(Number.NaN), 0);
});

test('offline income follows OFFLINE_MIN/MAX_DELTA_TIME', async () => {
  // 少于 5 分钟不结算。
  assert.equal(offline.computeOfflineIncome(NOW - 4 * MINUTE, NOW, 13).coins, 0);
  // 没有记录（0 / 负数）不结算。
  assert.equal(offline.computeOfflineIncome(0, NOW, 13).coins, 0);
  assert.equal(offline.computeOfflineIncome(-1, NOW, 13).coins, 0);
  // 正好 5 分钟：2.15/分钟 × 5 = 10.75 → 向下取整 10。
  const five = offline.computeOfflineIncome(NOW - 5 * MINUTE, NOW, 13);
  assert.equal(five.seconds, 300);
  assert.equal(five.coins, 10);
  assert.equal(five.rate, 2.15);
  assert.equal(five.capped, false);
  // 95 分钟：2.15 × 95 = 204.25 → 204（原版实拍是 205，属同一量级）。
  assert.equal(offline.computeOfflineIncome(NOW - 95 * MINUTE, NOW, 13).coins, 204);
  // 超过 4 小时按 14400 秒截断并标记 capped。
  const capped = offline.computeOfflineIncome(NOW - 30 * 3600 * 1000, NOW, 13);
  assert.equal(capped.seconds, 14400);
  assert.equal(capped.capped, true);
  assert.equal(capped.coins, Math.floor(2.15 * 240));
  // 0 关速率（1~3 关）不产生金币。
  assert.equal(offline.computeOfflineIncome(NOW - 60 * MINUTE, NOW, 1).coins, 0);
});

test('offline income reads and writes lastSeenAt plus the two new settings', async () => {
  // 设置项之前只进了 profile，没有落盘；这里守住持久化键。
  assert.ok(STORAGE.includes("this.readBoolean('highFrameRate', true)"));
  assert.ok(STORAGE.includes("this.readBoolean('showDamageNumbers', true)"));
  assert.ok(STORAGE.includes("this.readNumber('lastSeenAt', 0)"));
  assert.ok(STORAGE.includes("this.store.putSync('highFrameRate', profile.highFrameRate)"));
  assert.ok(STORAGE.includes("this.store.putSync('showDamageNumbers', profile.showDamageNumbers)"));
  assert.ok(STORAGE.includes("this.store.putSync('lastSeenAt', profile.lastSeenAt)"));
  // 主菜单打开时结算并弹窗，离开时刷新时间戳。
  assert.ok(INDEX.includes('this.settleOfflineIncome();'));
  assert.ok(INDEX.includes("this.panel = 'offline';"));
  assert.ok(INDEX.includes('onPageHide(): void {'));
  assert.ok(INDEX.includes('this.profile.lastSeenAt = Date.now();'));
  assert.ok(INDEX.includes('this.profile.coins += amount;'));
  assert.ok(INDEX.includes("return '离线收益';"));
  // 离线版不做广告翻倍，只保留基础领取。
  assert.ok(!INDEX.includes('领取x3'));
});

test('offline dialog geometry fits the 750 wide design canvas', async () => {
  const frame = panelLayout.panelFrame('offline');
  assert.equal(frame.width, 620);
  assert.equal(frame.height, 470);
  const origin = panelLayout.panelOrigin('offline', 1334);
  assert.ok(origin.x >= 0 && origin.x + origin.width <= 750);
  assert.ok(origin.y >= 90);
  const content = panelLayout.panelContentRect('offline');
  assert.ok(content.height >= 352, `content height ${content.height}`);
});

test('offline duration text matches the original wording', async () => {
  assert.equal(offline.formatOfflineDuration(300), '5分钟');
  assert.equal(offline.formatOfflineDuration(3600), '1小时');
  assert.equal(offline.formatOfflineDuration(14400), '4小时');
  assert.equal(offline.formatOfflineDuration(3 * 3600 + 20 * 60), '3小时20分');
});
