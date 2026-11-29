---
name: openspec-bulk-archive-change
description: 一次归档多个已完成的 OpenSpec 变更，逐个合并 delta 并处理规格冲突。当用户说「批量归档」「把这些都归档」「openspec bulk-archive」「openspec archive all」时使用。
---

# OpenSpec：批量归档（bulk archive）

> 创建日期：2026-11-29
> 原则：逐个处理、逐个验证，不因为批量而降低归档门槛。

## 步骤

1. 列出候选：`openspec/changes/` 下非 `archive/` 的目录，逐个读 `tasks.md` 与验证结论。
2. 分类：
   - 可归档：任务完成、验收通过。
   - 需补：任务未完成或证据缺失 → 跳过并说明。
   - 冲突：多个变更改同一 capability 的同一需求 → 先定合并顺序。
3. 确定顺序：有依赖的变更先归档（被依赖者先合并）；同能力冲突时按 proposal 的目标与时间排序，并在合并时保留最终语义。
4. 逐个执行 `openspec-archive-change` 的步骤：合并 delta → 写归档记录 → `git mv` 到 `changes/archive/YYYY-MM-DD-<id>/`。
5. 每归档一个就在 `plans/2026-11-29-待办与问题索引.md` 留一行，避免批量结束后漏记。
6. 汇总：成功/跳过/冲突各几个，剩余待办是什么。

## 冲突处理

- 同一 Requirement 被多个 delta 修改：以最终玩家行为为准，合并为一条完整需求（含全部场景），不并列两份互相矛盾的条文。
- 无法判断时停止并向用户提问，不猜。

## 禁止

- 不并行移动目录（先合并再移动，避免半归档状态）。
- 不归档未验证的变更。
- 不删除任何历史目录。
