---
name: openspec-archive-change
description: 把一个已完成的 OpenSpec 变更合并进主规格并归档到 changes/archive/YYYY-MM-DD-<id>/，同时在 plans 索引留记录。当用户说「归档」「收尾」「openspec archive」「opsx archive」时使用。
---

# OpenSpec：归档（archive change）

> 创建日期：2026-11-29
> 归档后目录只读；后续修改必须新开 change。

## 前置检查

1. `tasks.md` 全部完成，验证结果可追溯。
2. `openspec-verify-change` 结论为可归档，或用户明确接受剩余缺口并记录。
3. delta 与主规格无未解决冲突。
4. 工作区无与本次无关的未提交改动被误带入。

## 步骤

1. 若尚未合并 delta，先按 `openspec-sync-specs` 合并到 `openspec/specs/<capability>/spec.md`。
2. 在 `proposal.md` 末尾补「## 归档记录」：归档日期、验证结论、遗留问题（如有）。
3. 移动目录：
   ```bash
   git mv openspec/changes/<change-id> openspec/changes/archive/YYYY-MM-DD-<change-id>
   ```
   同日多变更时保持各自独立目录。
4. 在 `plans/2026-11-29-待办与问题索引.md` 的「归档记录」加一行：
   `已归档：openspec/changes/archive/YYYY-MM-DD-<change-id>（能力：...；结论：...）`
5. 若该变更对应 plans 待办，勾选并注明归档路径；完成的 plans 文档移入 `plans/已归档/`。
6. 提交（emoji + 中文），说明合并了哪些能力、归档路径。

## 禁止

- 不在验证未通过时归档「先归档再补」。
- 不删除历史文档；只移动。
- 不归档仍会被继续修改的变更。
