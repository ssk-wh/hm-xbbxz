# 已归档变更

创建日期：2026-11-29

本目录存放已经完成、合并进 `openspec/specs/` 并验收的 OpenSpec 变更。

## 命名

```text
openspec/changes/archive/YYYY-MM-DD-<change-id>/
```

- 日期是**归档日期**，不是创建日期。
- 目录内容保持变更当时原样（proposal / design / tasks / delta 规格），不做二次编辑。
- 归档目录只读；后续修改必须新开 change。

## 流程

1. 确认 `tasks.md` 全部完成、验收通过。
2. 按 `openspec-sync-specs` 把 delta 合并进主规格。
3. `git mv openspec/changes/<change-id> openspec/changes/archive/YYYY-MM-DD-<change-id>`。
4. 在 `plans/2026-11-29-待办与问题索引.md` 的「归档记录」留一行。
5. 提交（emoji + 中文）。

## 当前状态

截至 2026-11-29，尚无已归档的 OpenSpec change；首批 7 个能力规格是基线，未走 change。
