# OpenSpec 工作约定（AI 必读）

> 创建日期：2026-11-29
> 适用：`hm-xbbxz/openspec/` 下的所有规格与变更
> 官方依据：Fission-AI/OpenSpec 2.x（`openspec/config.yaml` + `specs/` + `changes/`）。本文件是按官方约定整理的中文执行版，冲突时以官方文档为准。

## 1. 先判断该不该用 OpenSpec

| 情况 | 做法 |
|---|---|
| 新增/修改玩家可见行为、交互、规则、验收标准 | **先 OpenSpec change，再写代码** |
| 纯视觉像素微调、坐标校准、资源替换，不改行为 | 可不走 change，但在提交与 `plans` 索引里记证据 |
| 修 bug 且不改变约定行为 | 直接修 + 补测试；若改变了预期行为，补 change |
| 只改待办、差异、进度 | 只改 `plans/2026-11-29-待办与问题索引.md`，不要建 change |

判断口径：**「做成什么样」→ openspec；「还差什么、哪里不对」→ plans。**

## 2. 目录结构

```text
openspec/
├── config.yaml              # 2.x 机器可读上下文与规则（权威）
├── project.md               # 人读项目摘要（兼容 1.x）
├── AGENTS.md                # 本文件
├── specs/
│   └── <capability>/
│       └── spec.md          # 当前生效的能力规格
└── changes/
    ├── <change-id>/         # 进行中的变更
    │   ├── proposal.md
    │   ├── design.md        # 可选，技术方案复杂时写
    │   ├── tasks.md
    │   └── specs/<capability>/spec.md   # delta 规格
    └── archive/
        └── YYYY-MM-DD-<change-id>/      # 已归档变更（不再修改）
```

- `<capability>` 用 kebab-case，例如 `startup-and-home`、`battle`、`offline-integrity`。
- `<change-id>` 用 kebab-case 动词短语，例如 `add-local-guide`、`fix-map-asset-resolution`。
- 归档目录名前缀为归档日期，不是创建日期。

## 3. 三阶段流程

### 3.1 Propose（提案，不改代码）

1. 读 `openspec/config.yaml`、`project.md`、相关 `specs/<capability>/spec.md`。
2. 用 `openspec-explore` 澄清现状与约束（只读，不写代码）。
3. 创建 `openspec/changes/<change-id>/`，至少包含：
   - `proposal.md`：为什么做、改什么、影响哪些能力、不做什么。
   - `tasks.md`：可独立验证的任务清单，每项写验证方式。
   - `specs/<capability>/spec.md`：delta 规格（ADDED/MODIFIED/REMOVED/RENAMED Requirements）。
   - `design.md`：跨模块、涉及原版数值或离线约束时必写。
4. 规格必须能验收：每条需求有 SHALL，每个场景有 WHEN/THEN。
5. 提案阶段**只写文档**，不改 `entry/`、`test/`、构建脚本。

### 3.2 Apply（实施）

1. 按 `tasks.md` 顺序改代码；每完成一项就勾选并写验证结果。
2. 行为变更同步补 `test/*.test.ts`；视觉变更必须留截图对比证据。
3. 不擅自扩大 change 范围；发现新需求另开 change 或记入 `plans` 待办。
4. 实施完成后运行 `npm test`、`git diff --check`；涉及界面时按 `AGENTS.md` 做离线/真机验证。

### 3.3 Archive（归档）

1. 确认 `tasks.md` 全部完成、验证通过、delta 已能合并。
2. 把 delta 合并进 `openspec/specs/<capability>/spec.md`（ADDED 追加、MODIFIED 替换、REMOVED 删除、RENAMED 改名）。
3. 将整个 change 目录移动到 `openspec/changes/archive/YYYY-MM-DD-<change-id>/`。
4. 在 `plans/2026-11-29-待办与问题索引.md` 的「归档记录」留一行。
5. 归档目录只读；后续修改新开 change。

## 4. 规格写法

```markdown
# <能力名> Specification

## Purpose

一句话说明该能力对玩家的价值与边界。

## Requirements

### Requirement: <需求名，≤50 字符>

系统 SHALL <可验证的行为>。

#### Scenario: <场景名>

- **GIVEN** <前置条件>
- **WHEN** <触发动作>
- **THEN** <可观察结果>
- **AND** <附加结果>
```

- 一条需求至少一个场景；场景写玩家可观察结果，不写类名/函数名。
- 用 SHALL 表达强制行为，避免「应该/尽量/建议」。
- 未实现的能力在 `## 实现状态` 标注 `未实现 / 部分实现 / 已实现（待视觉验收）`，并写缺口；**不得把计划写成已完成**。
- delta 规格只写变化：
  - `## ADDED Requirements`
  - `## MODIFIED Requirements`（整条替换，含完整场景）
  - `## REMOVED Requirements`（写理由）
  - `## RENAMED Requirements`（`- FROM: ...` / `- TO: ...`）

## 5. 与项目其他文档的关系

| 文档 | 职责 | 不要写什么 |
|---|---|---|
| `openspec/specs/` | 当前生效的能力行为与验收场景 | 待办状态、提交号、临时差异 |
| `openspec/changes/` | 一次变更的提案、设计、任务、delta | 长期有效的完整规格（归档后合并） |
| `plans/2026-11-29-待办与问题索引.md` | 待办、差异、问题、证据、归档记录 | 需求条文 |
| `plans/2026-11-29-战斗与结算界面复刻计划.md` | 原版测量值、像素事实、实现细节 | 新的待办状态 |
| `AGENTS.md` | 硬性协作规则 | 具体能力规格 |

## 6. 自动触发规则（与根 AGENTS.md 一致）

- 用户提出新功能/改行为 → `openspec-propose`（复杂先 `openspec-explore`）。
- 已有 change 要继续实现 → `openspec-apply-change`。
- 要检查实现是否满足规格 → `openspec-verify-change`。
- 要合并 delta 并归档 → `openspec-archive-change`。
- 只改待办/差异 → 不用 OpenSpec skill，直接改 plans 索引。

技能的完整列表与触发条件见根 `AGENTS.md`「OpenSpec 技能」一节。
