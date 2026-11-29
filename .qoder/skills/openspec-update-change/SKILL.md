---
name: openspec-update-change
description: 修订进行中 OpenSpec 变更的规划文档，让 proposal、delta 规格、design、tasks 重新一致，绝不改代码。当用户说「改一下方案」「openspec update」「opsx update」「提案要调整」时使用。
---

# OpenSpec：修订变更（update change）

> 创建日期：2026-11-29
> 只改规划文档；若用户想改的是已生成的 skill/配置等生成物，属于另一件事，不要套用本技能。

## 何时触发

- 实施中发现规格不可行、原版证据推翻假设。
- 用户改主意：范围增减、验收口径变化、替代方案变更。
- proposal 与 tasks 已经对不上，需要重新对齐。

## 步骤

1. 读该 change 的全部文档与相关主规格，列出「当前声明」与「新决定」的差异。
2. 判断影响面：只改 tasks？还是 proposal 目标也变？delta 需求是否要增删？
3. 按顺序修订并保持一致性：
   - `proposal.md`：目标、非目标、验收口径。
   - `specs/<capability>/spec.md`：ADDED/MODIFIED/REMOVED/RENAMED 对应调整。
   - `design.md`：方案、证据、风险、离线影响。
   - `tasks.md`：增删任务、保持依赖顺序与验证方式；已完成的勾选保留。
4. 在 `proposal.md` 末尾加「## 变更记录」，写日期与一句话原因；不删旧决定，用「取代」表述。
5. 汇报：改了哪些文档、哪些任务失效/新增、是否需要重新实施。

## 禁止

- 不改 `entry/`、`test/`、构建脚本。
- 不静默删除需求；删除必须走 REMOVED 并写理由。
- 不把「修订提案」当成「已实现」，实现状态仍以代码与验证为准。
