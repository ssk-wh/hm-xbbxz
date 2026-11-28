# 项目已证实事实

## 基准

- 新 APK：`com.tapenjoy.minigame.atower`，2.22.29 / 22229，Unity 2018.4.11f1，IL2CPP + SLua。
- 旧 XAPK：`com.tapenjoy.minigame.aovstower`，2.18.4；十张核心表与主要战斗 Lua 和新版一致。
- 完整主线：1800 关、16 章、1440 普通关 + 360 Boss 关；24 炮塔、24 英雄、63 敌人、4 主动技能、15 地图。

## 文件地图

- `entry/src/main/ets/game/originalData.ts`：生成的原始配置数据，不手工改。
- `entry/src/main/ets/game/content.ts`：炮塔、敌人、英雄、技能、地图和关卡换算。
- `entry/src/main/ets/game/engine.ts`：固定步长战斗、路线、索敌、伤害、合成、英雄与技能。
- `entry/src/main/ets/game/BattleView.ets`：战斗交互与 ArkUI HUD。
- `entry/src/main/ets/game/renderer.ets`：Canvas 地图、单位和弹道绘制。
- `entry/src/main/ets/pages/`：启动后的页面与导航。
- `test/engine.test.ts`、`test/original-content.test.ts`：核心回归测试。

## 资源与分析

- 新版配置源：`D:\my_projects\xbbxz\.tmp\new-apk-analysis\configs`。
- 生成器：`D:\my_projects\xbbxz\.tmp\generate-original-data.mjs`；在仓库根目录运行 `node ../.tmp/generate-original-data.mjs`。
- 旧 OBB 地图数据：`.tmp\obb\assets\bundle\res_map.1558643918` 与 `scene_*. *` bundle；按真实 MapData 结构解析，不用固定偏移 64。
- 已接入 rawfile 资源位于 `entry/src/main/resources/rawfile/game_assets/`；动态 `$rawfile` 路径已通过 CI。
- 24 个英雄战斗立绘位于 `game_assets/heroes/hero_<sourceId>.png`，来自新版 APK 原生 `IconBig`/大幅预览 Sprite；狗 11/12 按 `Model/IconBig` 身份纠正。当前是固定姿态原版立绘，不是 Spine 动画。
- 本地 WAV 已替换旧占位 OGG；当前战斗音效映射仍为近似匹配。
- SLua `SETLIST` 的 `B` 是 50 项块号、`C` 是数量；提取器不能按标准 Lua 5.1 的字段顺序解释。

## 已恢复公式

- 炮塔攻击间隔：`AF * 0.05` 秒。
- 攻击射程：`RGE * 0.1 * (225 / 56)`。
- 英雄攻击间隔：优先 `AtkDelay`，为 0 时回退 `attackFrequency * 0.1`。
- 普通敌人没有原表护甲/魔抗字段，不使用虚构减伤；Boss 按 `enemy.type === 1`。
- 范围技能以首个敌人为中心，按最大生命值和 Boss 比例结算。
- 连续出兵字符：`a/b/c/d` 对应 `monsterIds[0..3]`，`s` 对应 `bossId`；首只时间为 0，普通怪间隔为 `(6 + 前半径 + 当前半径) / 前速度`，`s` 不更新前半径和速度。
- 敌人血量没有按 ID 的基础值。设建造等级 `x=cons_lv`，`cons=x>528?x:(443-x)/443`，`m=(cons-1+LvAdjust/100)%1.5`，`N=#Enemys`，`A=AtkCount×DifficultyAdjust`，则 `H=30×m×(A/N)×Adjust×StarAdjust×BuffAdjust×ChipAdjust`（后四项 Adjust 均除以 100）；Boss 关使用 `BHP` 科技键，普通关使用 `HP`。
- HP 科技减伤 `dec` 上限为 9000：先 `floor((1-dec×0.0001)×H)`，再乘 `propEnemy.HPAdjust/100`；最终值不取整、不钳制。当前离线新档按 `cons_lv=1`、无 HP 科技生成逐敌人关卡血量。
- 新存档初始金币 25；炮塔部署、升级、合并不扣金币，出售为 `ceil(Cost / 2)`；击杀奖励受 `Gain` 影响。
- 雪地地图 7/8 的 `(-200,1,-200)` / `(300,1,300)` 原始 MapData 点是视口外传送标记，投影为 `(1650.1,258.0)` / `(-1191.0,257.9)`，必须保留。全部 1800 关中传送段投影距离至少 1015.55，普通段最大 233.09；引擎以 1000 为分界，将传送段设为零耗时跳跃并跳过绘制。

## 尚未完成

- 12 张地图的精确背景 PNG。
- `DMG`、英雄持续伤害、暴击和 `DRGE` 溅射。
- 1800 关平衡模拟与鸿蒙实机视觉验证。

## CI

- Workflow：`.github/workflows/build.yml`，Ubuntu 24.04、JDK 17、CLI 5.1.0.840。
- 产物：`harmonyos-build-logs`、`harmonyos-hap-debug`、`harmonyos-app-debug`。
- 用完整 SHA 查询公开 run；artifact 下载要求登录时不绕过认证。
- 预览元数据放仓库外 `D:\my_projects\xbbxz\preview\run-<id>`。
