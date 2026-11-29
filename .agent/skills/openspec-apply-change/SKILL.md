---
name: openspec-apply-change
description: 按 OpenSpec 变更的 tasks.md 实施代码，逐项勾选并补测试，不合并规格也不归档。当用户说「开始实现」「继续实现」「openspec apply」「opsx apply」「openspec implement」时使用。
---

# OpenSpec：实施（apply change）

> 创建日期：2026-11-29
> 前置：`openspec/changes/<change-id>/` 已有 proposal + delta 规格 + tasks；不完整先用 continue/ff 补齐。

## 开始前

1. 读 `proposal.md`、`specs/` delta、`design.md`、`tasks.md`。
2. 读 `openspec/config.yaml` 的 rules 与 `openspec/AGENTS.md` 的硬性约定。
3. `git status --short` 确认工作区；不要覆盖他人未提交改动。
4. 向用户复述本次范围与第一项任务，确认后动手。

## 实施循环

1. 按 `tasks.md` 顺序取**一项**任务。
2. 只改与该任务相关的文件；发现范围外问题记入 `plans/2026-11-29-待办与问题索引.md`，不顺手扩大。
3. 行为变更补 `test/*.test.ts`；视觉变更留截图对比证据（放仓库外 `preview/`）。
4. 运行最小验证（单测/类型检查/构建），通过后在 `tasks.md` 勾选并写验证结果。
5. 完成一项或一组紧密相关项后提交（emoji + 中文），不攒大提交。
6. 全部完成后跑整体验证：`npm test`、`git diff --check`；界面相关按 `AGENTS.md` 做离线/真机验证。

## 常见偏离的处理

- 实现中发现规格不可行：停止，说明原因，改用 `openspec-update-change` 修提案，不偷偷降级需求。
- 发现新需求：另开 change，或记入 plans，不在本 change 里夹带。
- 测试无法覆盖：在 tasks 里写明手工验证步骤与证据位置，不假装通过。

## 禁止

- 不合并主规格、不移动归档目录（交给 sync/archive）。
- 不把「编译通过」写成「视觉一致」。
- 不提交凭据、HAP、日志、临时截图。
