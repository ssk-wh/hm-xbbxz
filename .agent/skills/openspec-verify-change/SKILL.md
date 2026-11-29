---
name: openspec-verify-change
description: 对照 OpenSpec 变更的 proposal、delta 规格、design 与 tasks 验收实现，找出缺口，不修代码也不归档。当用户说「验收」「检查是否做完」「openspec verify」「opsx verify」时使用。
---

# OpenSpec：验收（verify change）

> 创建日期：2026-11-29
> 输出结论，不自动修复；修复由用户决定后走 apply。

## 步骤

1. 读 `openspec/changes/<change-id>/` 全部文档。
2. 逐条检查 Requirement / Scenario：
   - 代码中是否有对应实现（文件:行）。
   - 是否有测试或可复现的手工验证覆盖。
   - 边界与离线约束是否满足。
3. 逐项检查 `tasks.md`：勾选是否真实、验证结果是否可追溯。
4. 检查与主规格、`plans` 索引是否矛盾（例如同一能力两处说法不同）。
5. 运行可复现的验证命令：`npm test`、`git diff --check`；界面变更要求截图对比证据，不把构建通过当视觉通过。
6. 输出判定表：

| 项目 | 结论 | 证据 | 缺口 |
|---|---|---|---|
| Requirement A | 通过/部分/未通过 | 文件:行、测试名、截图 | … |

7. 给出总结论：可归档 / 需补任务 / 需改规格（说明走 update 还是 apply）。

## 判定口径

- 「通过」必须有证据，不能凭印象。
- 无真机/模拟器视觉验收时，只能写「构建与逻辑通过，视觉未验收」。
- 规格本身不合理时，指出并建议 update-change，不擅自改规格让它「通过」。

## 禁止

- 不改代码、不改文档、不移动归档目录。
- 不为了让验收通过而删除场景或降低阈值。
