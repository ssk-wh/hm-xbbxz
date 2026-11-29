# 主菜单弹层重做（技能 / 系统设置 / 情报归档 / 更多抽屉）

> 创建日期：2026-11-29
> 状态：已实现，待视觉验收
> 关联待办：`plans/2026-11-29-待办与问题索引.md` C6、D16–D19

## Why

0.12.30 主菜单的四个弹层与我们此前的实现差别明显：原版是「紫色底板 + 蓝色绶带标题 + 右上红色 X」的窗口，设置项是音乐/音效/高帧率/伤害数字四项，点「更多」会展开右侧的「设置」「档案」抽屉，档案是情报归档（怪物图鉴）。用户提供的实拍（`apk示意图/游戏实际截图/技能.png`、`系统设置1.png`、`情报归档.png`、`点击更多.png`）给出了逐像素依据。

## What Changes

- 弹层外壳统一为原版窗口：底板、绶带标题（`ui/window/upgrade/text_bg.png`）、关闭按钮（`ui/window/upgrade/button_close.png`），窗口尺寸按内容区分。
- 技能窗口显示 4 个技能的名称、效果说明与「通关 N 关后解锁！」红字（已解锁时显示可施放）。
- 系统设置改为四项开关；高帧率与伤害数字必须真正影响战斗，不只是存档字段。
- 新增情报归档面板：3×3 WANTED 九宫格、已知怪物计数、未解锁剪影；已知判定按关卡波次推出的首次出现关卡。
- 「更多」从「直接打开设置」改为右侧抽屉，抽屉内含「设置」「档案」。

## Impact

- 代码：`entry/src/main/ets/pages/Index.ets`、新增 `entry/src/main/ets/ui/panelLayout.ts`、`game/profile.ts`、`game/renderer.ets`、`game/BattleView.ets`、`pages/Battle.ets`。
- 规格：`specs/settings-and-more`（改）、新增能力 `specs/enemy-codex`（新）。
- 测试：新增 `test/index-panels.test.ts`。
- 离线约束：不新增网络权限、不新增第三方 SDK、图标全部来自 `rawfile`。

## Out of Scope

- 炮塔图鉴的 4 列卡片与星级（离线版没有炮塔拥有/升级进度，见 D20）。
- 原版齿轮图标（未在提取资源中找到，暂用 `button_menu.png`，见 D19）。
