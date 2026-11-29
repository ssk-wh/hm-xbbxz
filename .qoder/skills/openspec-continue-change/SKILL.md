---
name: openspec-continue-change
description: 继续一个进行中的 OpenSpec 变更，按顺序补出下一份缺失的规划文档（proposal、delta 规格、design、tasks）。当用户说「继续这个变更」「openspec continue」「opsx continue」「下一步该写什么」时使用。
---

# OpenSpec：继续变更（continue change）

> 创建日期：2026-11-29
> 只补规划文档，不改代码。

## 判断当前进度

读取 `openspec/changes/<change-id>/`，按默认顺序检查：

1. `proposal.md` 是否存在且写清「为什么/改什么/不做什么」。
2. `specs/<capability>/spec.md` 是否有至少一条 ADDED/MODIFIED 需求与场景。
3. `design.md` 是否需要（跨模块、原版数值/资源、离线替代方案）；需要则检查是否写清证据与取舍。
4. `tasks.md` 是否有可验证、按依赖排序的清单。

一次只补**下一份**缺失或不合格的文档，写完汇报并停止，避免一口气产出低质量内容。

## 补写规范

- proposal：目标、影响能力、非目标、验收口径。
- delta 规格：`## ADDED Requirements` 等四类之一；Requirement 用 SHALL；Scenario 用粗体 `- **WHEN**` / `- **THEN**`。
- design：现状证据（prefab/截图/配置表/代码:行）、方案、替代方案、风险、离线影响。
- tasks：每项「动作 + 验证方式」，例如「实现 X；验证：`npm test -- test/battle-hud.test.ts` + 截图对比」。

## 质量检查

- 需求是否可被测试或截图证明？不能就改写。
- 是否与主规格冲突？冲突时在 delta 中用 MODIFIED/REMOVED，而不是偷偷改主规格。
- 是否把未实现功能写成已完成？发现即纠正。

## 禁止

- 不改主规格（合并留给 sync/archive）。
- 不改代码、不跑构建、不提交。
- 不在文档未完成时宣称「提案完成」。
