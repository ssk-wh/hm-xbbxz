---
name: openspec-ff-change
description: 快进式补齐一个 OpenSpec 变更所需的全部规划文档，直接进入可实施状态。当用户说「快速补齐」「openspec ff」「opsx ff」「把剩下的文档一次写完」时使用。
---

# OpenSpec：快进补齐（ff change）

> 创建日期：2026-11-29
> 适用：change 目录已存在，但缺 delta 规格、design 或 tasks；与 propose 的区别是沿用已有 proposal，不重新起提案。

## 步骤

1. 读 `openspec/changes/<change-id>/proposal.md`，确认目标与非目标仍成立；不成立先让用户确认，不擅自改方向。
2. 读相关主规格与代码，列出需要新增/修改/删除的需求。
3. 一次补齐：
   - `specs/<capability>/spec.md`：delta 四类段落，需求含 SHALL + Scenario。
   - `design.md`：跨模块或涉及原版证据时必写；否则在 tasks 里说明为何省略。
   - `tasks.md`：按依赖排序、每项带验证方式，最后一项是整体验证（`npm test`、`git diff --check`，界面变更加截图对比）。
4. 交叉检查：proposal 的目标 ↔ delta 需求 ↔ tasks 是否一一对应；多出或缺失都要修。
5. 汇报：补齐了哪些文件、任务数、仍存疑的点；然后停止，等用户发起 apply。

## 禁止

- 不写代码、不合并主规格、不归档。
- 不为了让文档「看起来完整」而编造未实现行为或原版数值。
- 不跳过 design 中的离线约束（无 INTERNET、无登录/支付/广告/远端排行榜）。
