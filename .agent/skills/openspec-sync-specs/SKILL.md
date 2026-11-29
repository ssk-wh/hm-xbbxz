---
name: openspec-sync-specs
description: 把 OpenSpec 变更的 delta 规格智能合并进主规格，但暂不归档变更。当用户说「合并规格」「同步 spec」「openspec sync」「opsx sync」时使用。
---

# OpenSpec：同步规格（sync specs）

> 创建日期：2026-11-29
> 这是 agent 驱动的合并：读 delta，直接编辑 `openspec/specs/<capability>/spec.md`，可做智能合并，而不是整段复制。

## 前置

- delta 规格已通过 `openspec-verify-change`，或用户明确要求先合并。
- 变更目录仍在 `openspec/changes/<change-id>/`（未归档）。

## 合并规则

1. `## ADDED Requirements`：追加到主规格 `## Requirements` 末尾；若同名 Requirement 已存在，改为合并场景并提示冲突。
2. `## MODIFIED Requirements`：用 delta 的完整需求（含全部场景）替换主规格同名需求；不要只替换片段导致场景丢失。
3. `## REMOVED Requirements`：从主规格删除，并在提交说明/变更记录中保留删除理由。
4. `## RENAMED Requirements`：按 `- FROM:` / `- TO:` 改名，正文与场景保留。
5. 合并后检查：主规格无重复 Requirement 名、每条至少一个 Scenario、`## 实现状态` 与代码一致。
6. 更新主规格头部的「最后更新」日期。

## 输出

- 列出每个 capability 的增/改/删/改名条数。
- 指出冲突与人工判断点。
- 提醒：变更尚未归档；确认后再用 `openspec-archive-change`。

## 禁止

- 不移动/删除 change 目录。
- 不把 delta 原文整段粘进主规格造成重复。
- 不修改与本次 delta 无关的需求。
