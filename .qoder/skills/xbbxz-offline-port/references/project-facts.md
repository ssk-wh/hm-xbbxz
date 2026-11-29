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
- `entry/src/main/ets/game/heroAnimationClock.ts`：可测试的待机/攻击/倒地图集播放时钟。
- `entry/src/main/ets/game/heroAnimation.ets`：按当前英雄懒加载、绘制和释放战斗图集。
- `entry/src/main/ets/game/towerAnimationClock.ts`：可测试的炮塔方向、预警、攻击与待机播放时钟。
- `entry/src/main/ets/game/towerAnimation.ets`：按炮塔模型懒加载、绘制和释放方向动画图集。
- `entry/src/main/ets/pages/`：启动后的页面与导航。
- `test/engine.test.ts`、`test/original-content.test.ts`：核心回归测试。

## 资源与分析

- 新版配置源：`D:\my_projects\xbbxz\.tmp\new-apk-analysis\configs`。
- 生成器：`D:\my_projects\xbbxz\.tmp\generate-original-data.mjs`；在仓库根目录运行 `node ../.tmp/generate-original-data.mjs`。
- 旧 OBB 地图数据：`.tmp\obb\assets\bundle\res_map.1558643918` 与 `scene_*. *` bundle；按真实 MapData 结构解析，不用固定偏移 64。
- 已接入 rawfile 资源位于 `entry/src/main/resources/rawfile/game_assets/`；动态 `$rawfile` 路径已通过 CI。
- 24 个英雄战斗立绘位于 `game_assets/heroes/hero_<sourceId>.png`，来自新版 APK 原生 `IconBig`/大幅预览 Sprite；狗 11/12 按 `Model/IconBig` 身份纠正。立绘只作为战斗图集缺失时的回退，不作为最终 3D 战斗表现。
- 英雄 UI Spine 与原版战斗 Model 是两套独立资源：`res_ui_element.2449596237` 含 24 套 `SkeletonGraphic`、Spine 3.8.93 JSON/atlas/PNG，仅用于界面；`res_hero/res_hero2` 各含 12 个 Unity 3D Humanoid 蒙皮 prefab、Avatar/BindPose/Animator/AOC，各 70 个 Clip、60 个 MuscleClip。UI Spine 不得冒充战斗 Model。
- 已核对战斗 AOC：`idle→idle`、`attack→attack`、`born→show`、`prepare→attack_idle`、`fall→die`；Animator 参数为 `consattack`、`attacking`、`prepare`。`play_animation(name)` 等价于 `Animator.Play(name,0,0)` 后 `Update(0)`。新版 `prop_hero.json` 中 24 个英雄的 `AttackWarn` 全为 0，因此普通开火不进入 `attacking` 攻击预警链，只保持 `idle`；英雄自身技能在 `Hero:yield_attack` 中显式 `play_animation('attack')`。底部四个全局技能属于 SuperWeapon，使用独立模型与动画，不得触发英雄 `attack`。`on_die` 的 `fall` 属于英雄死亡/PvP 路径，不能套到普通关卡失败。禁止仅凭目标 x 坐标翻转整个英雄，原版 `face` 只调整枪口朝向。
- 英雄放置原值为 `localScale=1.35`、根部 `air_pos.y=18`。CPU 蒙皮使用 `skin = inverse(meshWorld) * boneWorld * bindPose`，法线用 `inverse(skin[:3,:3]).T`；最终顶点再乘 `meshWorld`。相机为 maps 1–11 ortho size 70、map 12 size 75 的等距正交相机。导出器必须按当前 Animator 的模型子树选择 SkinnedMeshRenderer，不能取 bundle 内第一个渲染器。
- 24 套 UI Spine 已离线烘为 950 张 RGBA PNG，位于 `game_assets/hero_animations/hero_<sourceId>/`，15 fps、最长边 192 px、共 33.16 MiB；主界面当前英雄与英雄选择面板已用 `ImageAnimator` 接入，未选中项保留静态原版头像，显示尺寸按帧宽高比缩放。
- 战斗图集运行时契约：`game_assets/hero_battle_animations/hero_<sourceId>/hero_<sourceId>.json` 引用同目录 `idle/attack/fall.png`；只加载当前英雄，切页释放全部位图。`idle` 循环，`attack` 播放一次后回待机，`fall` 保持末帧；准备和战斗阶段更新，暂停及结算阶段冻结，战斗 2× 速同步缩放动画增量。清单或图集缺失时回退到原版战斗立绘。
- 24 套战斗英雄图集已正式接入：72 张 RGBA atlas + 24 份清单，共 96 文件、4,987,202 字节；15 fps，23 套使用 192 px 帧，企鹅06因边界检测使用 256 px。22 个有粒子的英雄共合成 135 个可见发射器、1,481 个受影响帧；猫05和猴子04原版无粒子。粒子使用 31 张原版纹理和 5 个原版 renderMesh，Noise、MaskFlash、Cone/Edge、prewarm 与 `maxParticles` 截断为离线近似，详情和警告保存在各清单 `particles` 字段。
- 炮塔必须使用新版 APK 的 `assets/bundle/res_tower.835676363`（SHA-256 `4ace1ddebff50f48a9dab9b7eba9311e1468bbca97533ca02db393e0008872b3`）与 `res_tower2.4278211076`（SHA-256 `b7289de0516d3d75836f65b9c4148a10a2331b470a8467535260d8a53dac26ec`），不能使用旧 OBB。两包共 66 个 Animator、40 个 AOC、40 个 Avatar；24 个基础炮塔、12 个 `s/s1/s2` 皮肤覆盖模型与 4 个额外 `s2_2` 变体。根模型名为 `tower_<系列>_<等级>`，源 ID 为 1–6、11–16、21–26、31–36。
- 炮塔共享 `ACTower` AnimatorController；运行时根旋转为 Euler `(0,90,0)`，初始炮管为 Euler `(0,290,0)`，有 Gunsight 的炮管以 `2.5π` 弧度/秒转向。`AttackWarn=1` 仅 IDs 32/35/36，驱动 `attacking` 预警链；固定炮管 IDs 3/14/34；连续射击或激光路径 IDs 1/3/4/6/32/35 不逐次播放 `attack`。`AtkDelay` 按 `floor(值×1000)` 毫秒延迟生成弹丸，不叠加到攻击冷却。
- 炮塔动画运行时契约：`game_assets/tower_battle_animations/tower_<sourceId>/tower_<sourceId>.json`，按方向引用同目录图集；加载时补全 rawfile 根目录前缀。清单 `angle` 是地图屏幕角，`worldAngle` 是原版世界 XZ 角，两者不能混用。战斗状态为 `idle`、`attack`、`attack_enter`、`attack_idle`、`attack_leave`。`prepare` 属于 `born/fall` 建造与复活生命周期，不是瞄准预警。只加载实际放置的炮塔模型，每座炮塔独立计时；准备和战斗阶段更新，暂停及结算冻结，2× 速同步缩放增量。预警仅在有目标时进入，`attack_enter` 后循环 `attack_idle`，目标离开播放 `attack_leave`；预警塔普通攻击结束保持末帧直到目标消失，失去目标立即回待机。普通塔的 `setWarning(false)` 不重置待机或取消攻击。攻击由真实开火脉冲触发；固定炮管保持初始正面方向，普通炮管首次获得目标时从清单首方向限速转向，失去目标时保留最后朝向，不自动复位。异步加载使用代次与在途路径引用计数，避免 `release` 后旧任务回写或误卸载新图集。清单或图集缺失时回退到原版静态炮塔图。
- 猫02的 `fall/prepare` 各有 10 条无法解析到当前模型的 path 曲线，但数值均为常量绑定姿态，不产生位移；其余 22 英雄四状态路径全部匹配。正式三状态图集已通过放大预览检查。
- 12 张原版地图背景位于 `game_assets/maps/`，由新版 APK `scene_old.450580014` 的原生场景网格、材质、纹理和正交相机静态渲染为 960×540 RGBA；1–11 按 `prop_map` 映射到 16 章，12 为春节场景资源。现有 1/3/5 与旧提取结果逐像素一致；静态光照为近似值，未包含运行时粒子、水效和动态动画。
- 本地 WAV 已替换旧占位 OGG；当前战斗音效映射仍为近似匹配。
- SLua `SETLIST` 的 `B` 是 50 项块号、`C` 是数量；提取器不能按标准 Lua 5.1 的字段顺序解释。
- SLua `SUB` 实际按 `RK(C) - RK(B)` 执行，反汇编文本会显示成反序；减速、Buff 倒计时、关卡 HP 的 `1 - x` 都必须按此还原。通用 `class.new` 仅把参数原样转交给 `init`。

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

## 战斗伤害与效果

- 属性枚举：`DMG=4`、`DRGE=7`、`CHC=8`、`CHD=9`。`DMG` 是 `do_atk_effect` 的默认效果数值，不直接叠加到普攻伤害。
- 真实 Buff ID：`BUFF_POISON=1`、`BUFF_SLOW=2`、`BUFF_FROZEN=3`、`BUFF_INC_DMG=10`；JSON 错误提取出的 `51/101` 不是 Buff ID。
- 原表 `AtkEffect` 数组为 `{buffId, duration, overrideValue?}`；第三项缺省时使用调用方 `DMG`。炮塔 21–26 为中毒 `{1,2.6,本级DMG}`，31/32/35 为减速 `{2,2,20}`，33/34 为冻结 `{3,0.2}`，36 前 4 级冻结、5–20 级冻结加增伤 `{10,0.5,0.2}`。英雄 7001–7006 中毒、8001/8003/8005 冻结、8002/8004/8006 减速。
- 敌人没有护甲/魔抗结算。`damage` 先把输入伤害乘 `dmg_percent_` 并取整；正伤害、存活且未结束才继续。非 Boss 或 `seckill` 的实际伤害设为当前 HP；Boss 追加 `ceil(inc_dmg_rate_ × dmg)`，`inc_dmg_rate_` 默认 0，已检查的撤销 Buff 路径不重置它。
- 24 个炮塔和 24 个英雄均为 `CHC=500`、`CHD=5000`。暴击判定等价于 `math.random(10000) <= CHC`，暴击伤害 `floor((1 + CHD×0.0001) × base)`；范围伤害的每个目标独立判定。
- `DRGE` 是导弹命中时的范围伤害半径，不是 `BulletParam`；ArkTS 使用 `DRGE × 225/56`。炮塔 11/12/13/15/16/24/25/26/34/35/36 为 9，炮塔 14 为 15；英雄 7/8 为 9，9 为 10，10 为 11，11/12 为 12。
- 中毒每 `BUFF_TRIGGER_INTERVAL=0.5` 秒触发一次，每次独立判定暴击，伤害为 `floor((1 + crit_rate) × poisonValue)`；不是逐帧 `poisonDamage × dt`。`Buff` 保存 `time_` 与“上次触发时的剩余时间”`last_trigger_time_`；`tick` 先递减 `time_`，再在 `last_trigger_time_ - time_ >= 0.5` 时置起 `trigger_`，伤害在下一帧 `Enemy:process` 开头执行。新 Buff 才初始化暴击参数，覆盖同 ID Buff 时保留旧暴击参数和待触发状态，并用 `last_trigger_time_ = (旧last - 旧time) + 新duration` 保留已经过去的周期进度。
- 冻结效果遇到敌人 `FrozenTime != nil` 时持续时间覆盖为 `0.2`，不只限于 Boss。减速设置速度倍率 `1 - value×0.01`。
- `enemy:can_attack()` 实际只返回 `HP > 0 and not invisible_`；减速或冻结期间后续攻击仍必须应用并刷新攻击效果。

## 战斗资源现状与尚未完成

- 24 个炮塔的正式 3D 方向图集已生成并接入：285 个文件、1,771,514 字节、2,502 个动画帧；15 fps，全部选择 96 px 帧，2× 超采样后 LANCZOS 缩小，X 轴绘制压缩为 0.9375，包含原版材质属性生成的平面阴影与根节点 0.2 地面偏移。21 个普通炮塔各 5 方向，固定炮管 IDs 3/14/34 各 1 方向；IDs 32/35/36 额外包含完整预警链。姿态按 15 fps 时间点插值，旋转使用四元数 slerp；打包时依次尝试 96/128/160/192/256 px，任一帧空图或触边就升级尺寸。正式目录只允许清单引用的 JSON/PNG，回归测试校验角度、片段、边界和实际文件集合。
- 五座默认炮塔的原版粒子已烘焙并接入：IDs 3/23/24/32/34，共 34 个发射器、16 张纹理、6 个 Mesh；提取记录含 76 个 Local 与 11 个 World 发射器。Local 粒子随发射器平移、旋转和缩放，World 粒子发射后保持世界空间；粒子使用模型深度缓冲遮挡。ID23 的两个 Mesh 发射器精确使用 APK 内置 `unity default resources` 的 Sphere（pathId 10207）。已修复零时刻 burst 漏发射，五塔共 581 帧通过非空、触边、尺寸、发射器和 Mesh 回退校验。ID23 攻击段每帧均有模拟粒子，但被炮塔模型深度完全遮挡，因此可见帧为 0；这是保留深度测试的真实结果，没有取消遮挡伪造可见粒子。
- 粒子近似与警告必须保留：Cone/Edge 形状解析近似、Noise 使用确定性 value noise 而非 Unity Perlin、MaskFlash 忽略遮罩滚动/旋转、`maxParticles` 截断、prewarm 使用首帧姿态、各向异性发射器缩放逐轴近似。上述结果不能称为最终视觉等价。
- 24 个默认模型包已包含 12 个皮肤 towerId（4/5/6、14/15/16、24/25/26、34/35/36）；16 个 alternate `_1`/`_2` prefab 已按独立 variant 资源 ID 打包，图集测试共覆盖 40 包。跨塔复用必须同时记录基础玩法 towerId 与动画包 ID，例如 `tower_normal_s2_1` 的 `baseTowerId=6`。ArkTS 皮肤选择/本地存档、bind-pose/root-motion 异常复核、更多方向或实时旋转校准、鸿蒙实机视觉验证尚未完成。
- 敌人 3D 模型与动画、原版弹丸/命中/爆炸/技能特效。
- 地图运行时粒子、水效、动态光照与春节活动场景。
- 1800 关平衡模拟与鸿蒙实机视觉验证。

## 启动引导与离线验证

- 原版 `GuideStep1` 在 `GUIDE_LEVEL_START=1` 时高亮 `Entrance/Bottom/Menu/Construct/Button`，文案为“指挥官，敌人已经靠近了，快建造炮塔”。原版按钮本身只有金币与 `LV.3`，没有“开始游戏”文字，因此首次引导是发现入口的关键。
- ArkTS 主菜单已恢复该首次引导：使用原 APK 的 `bubble1.png`、`cricleshine.png`、`finger.png`，旧存档因 `entranceGuideCompleted` 缺省为 `false` 也会补显示；点击中央按钮后写入 preferences 并进入战斗。中央入口另增加“开始第 N 关”标识，设置中可重播引导。当前仅完成构建与静态回归，尚未做鸿蒙运行时视觉验证。
- `npm run verify:offline` 使用本地 `tsx`/`adm-zip` 执行回归测试、Windows HAP 构建和包结构校验；`npm run verify:device` 通过 USB 或无线 `hdc` 自动安装、启动、点击、抓取 JPEG 与布局并验证引导持久化，手机无需联网。无线连接使用 `hdc tconn`，启动使用 `EntryAbility`；安装退出码为 0 仍须检查错误输出。无设备或签名验证失败的结果不能称为功能或视觉验证通过。
- 无线测试机 HBN-AL00 上，OpenHarmony 社区调试证书链虽通过本地签名工具校验，但手机直接安装返回 `9568257 fail to verify pkcs7 file`，日志显示证书链解析失败；不得绕过信任检查。Hokit `com.hokit.app` 可完成合法自动签名与安装：WebTransfer 上传 HAP 后从 `/uploads` 移动到 `/phone`（文件管理器下载目录可见），强制停止并重开 Hokit，选择最近设备并“连接并保存”，再到签名页选择该 HAP 并执行。2026-11-29 已用此流程成功安装 63.7 MB 的 HAP；之后 `verify:device --skip-install` 可只验证现有应用，避免再次用不同签名覆盖。
- 2026-11-29 真机布局确认首次引导点击区为 `[396,2378][864,2670]`，ArkTS 已用透明 `Rect` 与 `HitTestMode.Default` 显式声明该区域。Hokit 新版 HAP 签名安装成功，但自动化点击仍被设备侧 `uitest` 的 `29201 operation not permitted` 与 `Touch test result is empty` 阻断；这不是应用导航失败的证据。测试脚本拒绝接管其他应用的 uitest daemon，仅清理绑定当前应用的 daemon；设备注入服务恢复前不得声称引导、战斗或持久化已通过真机验证。

## CI

- Workflow：`.github/workflows/build.yml`，Ubuntu 24.04、Node.js 22、JDK 17、CLI 5.1.0.840；打包前运行本地回归测试，打包后检查 HAP 引导资源、40 套炮塔清单和无 INTERNET 权限。
- 产物：`harmonyos-build-logs`、`harmonyos-hap-debug`、`harmonyos-app-debug`。
- 用完整 SHA 查询公开 run；artifact 下载要求登录时不绕过认证。
- 提交 `571086d0e7119a05c8e68f1a04cb217fc2c32b01` 的 run `46180573722` 已成功生成 HAP/APP；Windows CLI `5.1.0.849` 本地 HAP 构建同样通过。编译通过不代表鸿蒙实机视觉一致。
- 24 英雄正式图集接入后，`npx --yes tsx --test test/*.test.ts` 共 53 项通过；本地 CLI `5.1.0.849` 的 HAP/APP debug 构建成功，HAP 为 62,475,172 字节。`hdc list targets` 无设备，尚未做鸿蒙实机视觉验证。
- 炮塔动画运行时与 `AtkDelay` 接入后（提交 `31a5e7d`、`b394000`），全部 62 项测试通过，本地 CLI `5.1.0.849` HAP debug 构建成功；这不代表炮塔 3D 资源或实机视觉已经完成。
- 24 套炮塔正式图集与加载/瞄准修复接入后，`npx --yes tsx --test test/*.test.ts` 共 66 项通过；2,502 帧均非空且无触边。本地 CLI `5.1.0.849` HAP/APP debug 构建成功，HAP 为 64,229,338 字节、APP 为 64,230,649 字节。`hdc list targets` 仍无设备，尚未做鸿蒙实机视觉验证。
- 五座默认炮塔原版粒子与狗五 `hero_11` 爆发修复接入后，ArkTS 共 67 项测试、粒子模拟 3 项回归测试通过；五塔 581 帧通过非空、触边、尺寸、发射器和 Mesh 校验。本地 CLI `5.1.0.849` HAP/APP debug 构建成功，HAP 为 64,368,387 字节、APP 为 64,369,698 字节；尚未做鸿蒙实机视觉验证。
- 16 个 alternate 炮塔图集、首次引导与离线验证脚本接入后，68 项 ArkTS 回归测试通过；本地 CLI `5.1.0.849` HAP debug 构建成功，未签名 HAP 为 66,698,272 字节、SHA-256 `3e73fc255786f42ad54b6af3d17b905f4468c102a5df388a20ea6afbfec2720d`，包内含 40 套炮塔清单与 3 张引导资源且无 INTERNET 权限。`hdc list targets` 无设备，尚未执行 USB 运行时 smoke test；CLI Previewer 缺少 DevEco 启动参数，也未完成本地预览视觉验证。
- 预览元数据放仓库外 `D:\my_projects\xbbxz\preview\run-<id>`；离线验证报告放 `..\preview\offline-verify\<时间戳>`。
