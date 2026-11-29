# 设计：主菜单弹层几何与数据来源

> 创建日期：2026-11-29

## 几何来源

`apk示意图/游戏实际截图` 的实拍为 432×936，设计画布为 750 宽，换算系数 1.7361：

| 元素 | 实拍（432 宽） | 设计（750 宽） |
|---|---|---|
| 技能窗口 | 左 30、右 402、上 228、下 700 | 646×820，水平居中 |
| 系统设置窗口 | 左 33、右 400、上 295、下 630 | 640×584 |
| 标题绶带 | 122..310 × 高 38 | 326×66 |
| 关闭按钮 | 边长 40 | 69 |
| 设置胶囊 | 200×30 | 347×52 |
| 情报卡片 | 101×175，列距 20 | 176×208，列距 12、行距 14 |

这些常量集中在 `entry/src/main/ets/ui/panelLayout.ts`，由 `test/index-panels.test.ts` 守护（窗口居中、九宫格塞得进内容区、抽屉按钮在「更多」下方且不出右边界）。

## 与 prefab / 资源对应

- 底板：原版是 `ui/window/skill/skill_panel_bg.png` 平铺的紫色面板，本实现用同色系纯色 + 圆角 + 描边（平铺 tile 拉伸会糊）。
- 绶带 / 关闭按钮：直接使用原版 `ui/window/upgrade/text_bg.png`、`button_close.png`。
- 抽屉图标：档案用 `ui/window/entrance/record_icon.png`；设置暂用 `button_menu.png`（原版齿轮未提取到）。

## 数据来源

- 技能：`content.ts` 的 `skills`（`unlockLevel` 来自 `originalData.ts` 100/200/300/400 → 60/155/275/100）。
- 已知怪物：遍历 `levels[].waves[].groups[].enemyId` 记录首次出现关卡，与 `profile.unlockedLevel` 比较；结果缓存一次，避免每帧重算 1800 关。
- 设置：`profile.ts` 的 `musicEnabled` / `soundEnabled` / `highFrameRate` / `showDamageNumbers`，写入 preferences。

## 离线约束

无网络请求、无 INTERNET 权限；怪物头像、技能图标均来自 `rawfile/game_assets`。
