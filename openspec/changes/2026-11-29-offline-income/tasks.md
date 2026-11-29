# 离线收益（offline-income）变更任务

> 创建日期：2026-11-29
> 状态：实施完成，待真机视觉验收后归档

## 任务

- [x] 从 `core_configs.json` 的 `prop_level[].OfflineCoin` 导出 1800 关每分钟金币表
  - 验证：`test/offline-income.test.ts` 断言 4→1.3、13→2.15、60→7、100→9.9、1800→179.9
- [x] 实现 `computeOfflineIncome()`：5 分钟门槛、4 小时封顶、向下取整
  - 验证：`test/offline-income.test.ts` 覆盖 4 分钟 / 300 秒 / 95 分钟 / 30 小时 / 0 关
- [x] `PlayerProfile.lastSeenAt` + `ProfileStore` 落盘（同时补上 `highFrameRate`、`showDamageNumbers` 的持久化）
  - 验证：`test/offline-income.test.ts` 静态断言 storage.ets 的读写键
- [x] 主菜单打开时结算并弹窗、`onPageHide` 记录时间、领取入账
  - 验证：`test/offline-income.test.ts` 断言 Index.ets 的结算/领取/页面生命周期代码，且不含 `领取x3`
- [x] `ui/panelLayout.ts` 增加 `offline` 弹窗几何 620×470
  - 验证：`test/offline-income.test.ts` 几何断言 + `test/index-panels.test.ts`
- [x] 全量回归与构建
  - `npm test` 125 项全绿；`build-local.ps1 -Task hap` BUILD SUCCESSFUL
- [ ] 真机验证：离开 5 分钟以上回主菜单能弹出、领取后金币增加、重启后设置项保持
  - 需要新 HAP 安装到 HBN-AL80（Hokit 自动签名）
- [ ] 归档：delta 合并进 `openspec/specs/offline-income/spec.md`，change 移到 `changes/archive/2026-11-29-offline-income/`
