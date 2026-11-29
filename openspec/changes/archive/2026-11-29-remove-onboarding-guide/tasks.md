# 任务

> 创建日期：2026-11-29

- [x] 删除 `entry/src/main/ets/ui/guideLayout.ts` 与 `test/entrance-guide.test.ts`。
- [x] `pages/Index.ets` 去掉引导渲染块、`buildEntranceGuide()`、`finishEntranceGuide()` 及 `guide/*` 资源引用。
- [x] `game/profile.ts`、`game/storage.ets` 去掉 `entranceGuideCompleted` 字段与读写。
- [x] `scripts/verify-offline.mjs` device-smoke 去掉引导文案断言（验证：`node --check` + `npm test`）。
- [x] `test/ui-flow.test.ts` 改为断言「不存在任何引导层」，`test/profile.test.ts` 去掉该字段断言（验证：`npm test` 131 项全绿）。
- [x] 合并 delta 到 `openspec/specs/onboarding/spec.md`，并在 `plans/2026-11-29-待办与问题索引.md` 记一行。
- [x] `build-local.ps1 -Task hap` 构建通过。
