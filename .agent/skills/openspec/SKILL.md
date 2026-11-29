---
name: openspec
description: OpenSpec 的总入口。当用户提到 OpenSpec 但没指明具体动作、不确定该用哪个流程、询问某个变更进行到哪一步/下一步做什么，或一次要求多个 OpenSpec 步骤时使用；也用于把模糊需求路由到 propose/apply/verify/archive 等具体技能。
---

# OpenSpec 总入口

> 创建日期：2026-11-29
> 适用：本仓库 `openspec/` 下的规格与变更
> 说明：项目未强制安装 openspec CLI，本技能按官方 2.x 约定直接读写文件；若环境有 CLI，可优先执行官方命令。

## 目标

先判断用户真正需要哪一步，再交给对应技能；不要一上来就写代码或改规格。

## 第一步：读上下文

1. `openspec/config.yaml`：schema、context、rules。
2. `openspec/project.md`：项目边界与术语。
3. `openspec/specs/`：已生效的能力规格。
4. `openspec/changes/`：进行中的变更（排除 `archive/`）。
5. `plans/2026-11-29-待办与问题索引.md`：当前焦点、差异与阻塞。
6. `git log -5 --oneline` 与 `git status --short`：确认工作区状态。

## 路由表

| 用户意图 | 交给 |
|---|---|
| 只想知道现状、澄清问题、比较方案 | `openspec-explore` |
| 新功能/改行为，要一份完整提案 | `openspec-propose` |
| 新功能，但要一步一步来 | `openspec-new-change` → `openspec-continue-change` |
| 已有变更，缺哪个文档就补哪个 | `openspec-continue-change` |
| 已有变更，想一次补齐全部规划文档 | `openspec-ff-change` |
| 已有提案，开始/继续写代码 | `openspec-apply-change` |
| 改提案里的决定，不写代码 | `openspec-update-change` |
| 实现完了，对照规格验收 | `openspec-verify-change` |
| 只把 delta 合并进主规格，暂不归档 | `openspec-sync-specs` |
| 验收通过，合并并归档 | `openspec-archive-change` |
| 一次归档多个变更 | `openspec-bulk-archive-change` |
| 第一次用，想被带着走一遍 | `openspec-onboard` |
| 只是记待办、差异、进度 | 不用 OpenSpec，改 plans 索引 |

判断口径：**「做成什么样」→ openspec；「还差什么、哪里不对」→ plans。**

## 多步请求的处理

- 用户说「做个 X」：先 `openspec-propose`，产出后停下，等用户确认再 apply。
- 用户说「把 X 做完并归档」：propose → apply → verify → archive 顺序执行，但每个阶段结束要汇报；apply 前必须已有完整 artifacts。
- 用户说「看看 X 到哪了」：读 change 目录与 `tasks.md` 勾选状态，汇报还缺什么，不擅自推进。

## 硬性边界

- 提案阶段只写 `openspec/changes/<change-id>/`，不改 `entry/`、`test/`、构建脚本。
- 任何阶段都不得把未实现的能力写成「已完成」。
- 不申请 INTERNET、不引入在线依赖；规格必须与离线约束一致。
- 归档只移动目录与合并规格，不删除历史。
- 每次完成变更，在 `plans/2026-11-29-待办与问题索引.md` 的归档记录留一行。

## 输出

向用户说明：识别出的意图、选用的技能、读取了哪些文件、下一步是什么。若路由不明确，先问一个澄清问题，不要猜。
