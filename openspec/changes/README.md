# 变更目录（changes）

> 创建日期：2026-11-29

本目录存放**进行中**的 OpenSpec 变更；已完成的变更移到 `archive/YYYY-MM-DD-<change-id>/`。

## 一个变更的最小结构

```text
changes/<change-id>/
├── proposal.md                      # 为什么做、改什么、不做什么、影响哪些能力
├── design.md                        # 可选：跨模块/涉及原版数值或离线约束时写
├── tasks.md                         # 可独立验证的任务清单
└── specs/<capability>/spec.md       # delta：ADDED / MODIFIED / REMOVED / RENAMED Requirements
```

## 规则

- 提案阶段只写文档，不改 `entry/`、`test/`、构建脚本。
- 一个 change 只解决一个连贯目标；范围变大就拆。
- 归档前必须把 delta 合并进 `openspec/specs/<capability>/spec.md`，并在
  `plans/2026-11-29-待办与问题索引.md` 的「归档记录」留一行。
- 命名用 kebab-case 动词短语，例如 `add-local-guide`、`fix-map-asset-resolution`。

## 当前进行中的变更

暂无。首批能力规格（2026-11-29）是基线整理，不单独建 change；后续行为修改从新 change 开始。
