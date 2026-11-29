# 任务：主菜单弹层重做

> 创建日期：2026-11-29

- [x] 量取四个弹层的实拍几何并集中到 `ui/panelLayout.ts`（验证：`test/index-panels.test.ts`）
- [x] 弹层外壳换成原版绶带 + 红 X + 紫色底板（验证：静态断言 + HAP 构建）
- [x] 技能窗口四行（名称/效果/解锁红字）（验证：`buildSkillPanel`/`buildSkillRow` + 静态断言）
- [x] 系统设置四项胶囊，高帧率与伤害数字接到战斗（验证：`BattleView` 8ms/16ms、`renderer.draw(engine, showDamageNumbers)` 断言）
- [x] 「更多」改右侧抽屉（设置/档案）（验证：`buildMoreDrawer` 断言）
- [x] 新增情报归档 3×3 九宫格与已知判定（验证：`codexEntries` 断言）
- [x] `npm test` 全绿、HAP 构建通过（验证：120 项测试、`BUILD SUCCESSFUL`）
- [ ] 真机/模拟器截图对比（验证：`npm run verify:device` 或 `preview/harmony/` 新截图与原版并排）
- [ ] 归档进 `openspec/specs/`（验证：视觉验收通过后执行）
