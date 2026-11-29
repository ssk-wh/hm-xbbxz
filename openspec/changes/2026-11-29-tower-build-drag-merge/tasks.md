# 任务：炮塔创建 / 拖动 / 合并

> 创建日期：2026-11-29
> 状态：已实现（待模拟器或真机视觉复验）

| # | 任务 | 状态 | 验证 |
|---|---|---|---|
| 1 | 引擎加槽栏卡片模型（`TowerCard`、`cards`、`ENGINE_TRAY_CAPACITY=15`） | [x] | `test/tower-cards.test.ts`「slot tray capacity matches the UI layout」 |
| 2 | `createTowerCard()`：按系列发牌、锁定塔种、扣金币、槽满/没钱不生成 | [x] | 同名测试 3 项（首系列 Lv.1、同系列同塔种、金币不足、槽满） |
| 3 | `beginCardDrag/updateCardDrag/cancelCardDrag/dropCardAt` 状态机 | [x] | 「dropping a card on an empty slot builds a tower there」「cancel keeps the card」 |
| 4 | 同类型同等级合并 +1（未满级），不同类型拒绝且卡保留 | [x] | 「merges into level 2」「different type card is refused」 |
| 5 | 底栏中间按钮改为建塔（`createTowerCard`），槽栏渲染真实卡片 | [x] | `test/battle-hud.test.ts`、`test/p4-overlays.test.ts`（按钮绑定）、`test/tray-layout.test.ts`（Pan 拖拽） |
| 6 | 拖动时画跟随手指的幽灵塔（`renderer.drawDraggedCard`） | [x] | `npm run build:hap` 编译通过（ArkTS 无 Canvas 单测） |
| 7 | 真机/模拟器复验：点按钮出卡、拖到底座建塔、同类型同等级合并 | [ ] | 阻塞：本机无真机、DevEco 模拟器未安装（见 `.agent/skills/hm-build-and-verify/references/emulator.md`） |
| 8 | 归档（合并 delta 到 `openspec/specs/battle/spec.md`） | [ ] | 待第 7 项完成 |
