# 项目背景（OpenSpec project.md）

> 创建日期：2026-11-29
> 状态：兼容 OpenSpec 1.x 的人读项目摘要；2.x 的机器可读上下文以 `openspec/config.yaml` 为准。
> 边界：这里只写「项目是什么、为什么这样约束」；具体能力行为写 `openspec/specs/<capability>/spec.md`，待办与问题写 `plans/2026-11-29-待办与问题索引.md`。

## 1. 项目是什么

把手机游戏《小兵别嚣张》按 Android 0.12.30 版本 1:1 复刻为 HarmonyOS NEXT（5.x/6.x）纯血鸿蒙离线应用。工程在 `hm-xbbxz/`，ArkTS + Stage Model + API 12，使用 ArkUI 声明式界面与本地资源。

## 2. 为什么做离线版

原版包含登录、实名、广告、支付、联网更新、排行榜等在线能力。复刻目标是**可长期离线运行的单机应用**：不申请 `INTERNET` 权限，不发起任何网络请求，不接入第三方在线 SDK。原版的在线入口要么改为本地逻辑，要么直接移除，绝不以「联网才能用」的形式保留。

## 3. 不可违反的约束

1. 唯一基准是 0.12.30 APK；旧版本、宣传图、自制素材都不能当基准。
2. 不做排行榜；需要展示时只用本地存档（最高关卡/最佳战绩）。
3. 不做登录、实名、广告、支付、联网更新、云存档。
4. 不复刻任何新手引导；首次启动直接进入主流程（见 `specs/onboarding/spec.md`）。
5. 原版资源优先；禁止自制/AI 素材冒充原版。
6. 编译通过 ≠ 视觉一致；界面变更必须有模拟器/真机截图对比。
7. 每完成一项：更新待办索引 → `npm test` → 构建 → Git 提交（emoji + 中文）。
8. 新增玩法必须同时补 `test/*.test.ts`。

## 4. 技术栈与目录

| 位置 | 作用 |
|---|---|
| `entry/src/main/ets/pages/` | `Loading`（启动）、`Index`（主菜单）、`WorldMap`（世界地图）、`Battle`（战斗页壳） |
| `entry/src/main/ets/game/` | `engine.ts`（战斗引擎）、`BattleView.ets`（战斗 HUD/弹层）、`renderer.ets`（单位渲染）、`content.ts`（地图/关卡/炮塔/敌人/英雄/技能定义）、`originalData.ts`（生成数据，不手改）、`profile.ts` + `storage.ets`（存档） |
| `entry/src/main/ets/ui/uiLayout.ts` | 750×1334 设计坐标、世界地图浮岛与炮塔图鉴几何 |
| `entry/src/main/resources/rawfile/game_assets/` | 原版 UI、地图、炮塔、英雄、音频资源 |
| `test/` | Node/tsx 回归测试（引擎、布局、资源完整性、UI 流程等） |
| `plans/` | 待办、差异、问题、进度、原版测量值 |
| `openspec/` | 需求与能力规格（本目录） |

## 5. 关键术语

- **设计坐标**：750×1334、左下角原点；运行时 `uiFactor = vpWidth / 750`，`designHeight = vpHeight / uiFactor`。
- **动态画布**：宽度定标、高度随屏幕扩展；顶部元素贴顶，底部元素加 `designHeight - 1334` 偏移。
- **能力（capability）**：一个可独立描述行为与验收的功能域，对应 `openspec/specs/<capability>/spec.md`。
- **变更（change）**：一次需求/行为修改，放 `openspec/changes/<change-id>/`，完成后归档。

## 6. 相关文档

- 协作硬规则：`AGENTS.md`
- AI 执行 OpenSpec 的规则：`openspec/AGENTS.md`
- 待办与问题唯一索引：`plans/2026-11-29-待办与问题索引.md`
- 原版数值与像素事实：`plans/2026-11-29-战斗与结算界面复刻计划.md`、`.agent/skills/xbbxz-offline-port/references/project-facts.md`
