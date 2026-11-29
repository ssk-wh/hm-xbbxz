---
name: openspec-new-change
description: 一步一步新建 OpenSpec 变更，先搭骨架再按需补文档，适合需求还需边做边澄清的场景。当用户说「新建变更」「openspec new change」「opsx new」「一步一步来」时使用。
---

# OpenSpec：新建变更（new change）

> 创建日期：2026-11-29
> 与 propose 的区别：propose 一次产出全部文档；本技能只建骨架，后续用 `openspec-continue-change` 逐个补。

## 步骤

1. 确认项目已初始化：`openspec/config.yaml`、`openspec/project.md`、`openspec/specs/` 存在；缺失则先补基线，不凭空建 change。
2. 与用户确认三件事：要改的行为、目标 capability、change-id。
3. 检查 `openspec/changes/` 下是否已有同名或高度重叠的变更；有则改为继续该变更。
4. 创建目录与最小骨架：
   ```text
   openspec/changes/<change-id>/
   └── proposal.md
   ```
   `proposal.md` 至少包含：背景/问题、目标、影响的能力、不做什么、初步验收口径。
5. 在 `proposal.md` 顶部写创建日期（YYYY-MM-DD）。
6. 汇报：已创建路径、还缺 `specs/` delta、`design.md`（按需）、`tasks.md`，建议下一步用 `openspec-continue-change`。
7. 停止，不写代码。

## 注意

- change-id 用 kebab-case 动词短语，不复用已归档目录名。
- 如果用户其实已经想清楚全部内容，直接用 `openspec-propose` 更省事。
- 骨架阶段不要求 delta 完整，但 proposal 必须能说清「为什么做」。
