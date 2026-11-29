---
name: openspec-onboard
description: 带用户完整走一遍 OpenSpec 周期（探索→提案→实施→验收→归档），边做边讲解，适合第一次使用。当用户说「带我入门」「onboard」「openspec onboard」「演示一遍流程」时使用。
---

# OpenSpec：上手引导（onboard）

> 创建日期：2026-11-29
> 用真实但小范围的任务教学，不为了演示而改核心玩法。

## 选择练习任务

- 优先选低风险、可验证的小改动：文案、离线说明、一个布局常量、一个已有能力的场景补充。
- 不选战斗引擎、资源生成、签名构建等高风险区域。
- 先问用户是否接受该练习任务；不接受则只做只读演示。

## 教学流程（每步先讲再动手）

1. **看现状**：读 `openspec/config.yaml`、一个 `specs/<capability>/spec.md`、`plans` 索引，解释「规格 vs 待办」边界。
2. **探索**：用 `openspec-explore` 的方式列出约束与方案，说明为什么不直接写代码。
3. **提案**：建一个小 change，写 proposal + 一条 delta 需求 + 一个场景 + 两条 tasks；强调 planning boundary。
4. **实施**：按 tasks 改代码/文案，补测试或截图证据，勾选任务。
5. **验收**：用 `openspec-verify-change` 对照场景，展示「有证据才算通过」。
6. **归档**：合并 delta、移动到 `changes/archive/YYYY-MM-DD-<id>/`、在 plans 索引留一行。
7. **复盘**：总结每步产物与触发词，告诉用户以后可直接说「propose/apply/verify/archive」。

## 讲解要求

- 每步说明「为什么」，不只报命令。
- 明确哪些动作改了文件、哪些只是只读。
- 练习产生的 change 要真实归档，不留下半成品目录。

## 禁止

- 不把教学变成大规模重构。
- 不跳过验证直接演示归档。
- 不在用户未确认练习任务时修改业务代码。
