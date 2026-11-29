---
name: openspec-propose
description: 为一个新功能或行为变更一次性生成完整 OpenSpec 提案（proposal、delta 规格、design、tasks），只做规划不改代码。当用户说「提个提案」「openspec propose」「opsx propose」，或提出新功能/改玩法/改交互时使用。
---

# OpenSpec：提案（propose）

> 创建日期：2026-11-29
> 规划边界：本技能只产出规划文档。即使用户说「顺便实现」，也停在提案，等新一轮明确指令再 apply。

## 前置阅读

1. `openspec/config.yaml`、`openspec/project.md`。
2. `openspec/specs/<capability>/spec.md`（相关能力）。
3. `plans/2026-11-29-待办与问题索引.md`（避免与既有待办重复）。
4. 相关代码与测试，确认现状，避免把已实现写成新增。

## 步骤

1. **定 change-id**：kebab-case 动词短语，例如 `add-local-guide`、`fix-map-asset-resolution`；先 `ls openspec/changes/` 避免重名。
2. **定 capability**：kebab-case，优先复用已有目录（`startup-and-home`、`world-map`、`battle`、`battle-result`、`onboarding`、`settings-and-more`、`offline-integrity`）；跨能力就分别写 delta。
3. 创建 `openspec/changes/<change-id>/`，写：
   - `proposal.md`：为什么做（玩家可感知的问题/目标）、改什么、影响哪些 capability、**不做什么**、验收口径。
   - `specs/<capability>/spec.md`：delta，只用 `## ADDED Requirements` / `## MODIFIED Requirements` / `## REMOVED Requirements` / `## RENAMED Requirements`；每条 Requirement 有 SHALL，至少一个 Scenario，用粗体 `- **WHEN**` / `- **THEN**`。
   - `design.md`：跨模块、涉及原版数值/资源、离线约束或替代方案时必写；写清证据来源（prefab、截图、配置表）与取舍。
   - `tasks.md`：可独立验证的清单，每项写「做什么 + 怎么验证」；按依赖排序。
4. 规格自检：能否用 `test/*.test.ts`、截图对比或包校验证明？证明不了就改写需求或补验证任务。
5. 汇报：change 路径、capability 列表、任务数、未决问题，然后**停止**。

## 质量要求

- 一条需求只表达一个可验证行为；场景写玩家可观察结果，不写类名/函数名。
- 未实现的能力在提案中如实写「新增/未实现」，不得暗示已完成。
- 涉及联网能力一律改为本地或移除，并写进 proposal 的「不做什么」。
- 不写具体提交号、临时调试结论；这些属于 plans。

## 禁止

- 不改 `entry/`、`test/`、`scripts/`、构建配置。
- 不直接改主规格 `openspec/specs/`（由 apply 后 sync/archive 合并）。
- 不在同一轮开始实现。
