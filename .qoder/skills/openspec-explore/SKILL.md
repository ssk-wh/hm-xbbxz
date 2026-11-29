---
name: openspec-explore
description: 只读探索 OpenSpec 现状与约束，澄清需求、比较方案、定位变更卡点，不写代码也不改规格。当用户说「先调研一下」「explore」「这个需求怎么做比较好」「看看现在是什么情况」时使用。
---

# OpenSpec：探索（explore）

> 创建日期：2026-11-29
> 性质：只读。除非用户明确要求，不创建、不修改任何文件。

## 何时触发

- 需求还模糊，需要先弄清现状、约束和可选方案。
- 不确定该不该开 change、该改哪个 capability。
- 变更进行中但卡住了，需要定位缺哪份文档或哪个决定。
- 用户要求对比「照原版做」与「本地化替代」的取舍。

## 步骤

1. 读 `openspec/config.yaml`、`openspec/project.md`。
2. 读相关 `openspec/specs/<capability>/spec.md`，记下已有 Requirement 与实现状态。
3. 读 `openspec/changes/` 下相关变更的 `proposal.md`、`design.md`、`tasks.md`、delta 规格。
4. 读 `plans/2026-11-29-待办与问题索引.md` 中对应待办/差异，确认是否已有结论。
5. 需要时读代码与测试：`entry/src/main/ets/pages/`、`game/`、`test/*.test.ts`；只读，不改。
6. 查 `git log --oneline -- <path>` 了解最近改动；查原版证据时优先 `prefab`/截图/配置，而非猜测。

## 输出格式

- **现状**：已实现什么、证据在哪（文件:行）。
- **约束**：离线、原版基准 0.12.30、动态画布、现有测试等。
- **可选方案**：2–3 个，每个写代价、风险、对规格的影响。
- **建议**：走哪个技能、开哪个 capability 的 change，或只需记入 plans。
- **未决问题**：需要用户拍板的点，逐条列出。

## 禁止

- 不写 `proposal.md`/`spec.md`/`tasks.md`（那是 propose 的事）。
- 不改代码、不跑构建、不提交。
- 不把探索结论当成已批准的需求；结论要用户确认后才进入 propose。
