# 项目协作约定

## 目标与基准

- 将《小兵别嚣张》复刻为 HarmonyOS NEXT 5.x/6.x 纯血鸿蒙离线应用。
- 最终视觉与玩法基准是 `D:\my_projects\xbbxz\yx_xbbxzzxb.apk`（`com.tapenjoy.minigame.atower`，0.12.30）。旧版本只作差异参考。
- 允许在 Android 模拟器（`emulator-5554`）上安装并运行原版 APK 抓取真实 UI、测量坐标；静态分析仍是资源与数据的第一来源。截图取图用 `adb shell screencap -p /sdcard/x.png` + `adb pull`，不要用 `exec-out > file`。

## 当前优先级（2026-11-29 起）

1. **主界面的关卡战斗场景必须对 APK 做像素级还原**：底图、路线、塔位底座、炮塔、敌人、血条、建造格、顶栏与底栏的位置和尺寸，都要能用「截图叠加/命中率」量化到与原版一致；不接受「看起来差不多」。
   判定方式：同一关卡（如第 12 关 → island1）在原版实拍与本应用截图之间做同位叠图，关键元素（路线、底座、炮塔、敌人、HUD 按钮）中心偏差 ≤ 4 设计单位（约 7 物理像素，1080 宽参考），无明显素材错用。
2. **商店模块、技能介绍界面、离线收益弹窗暂缓**，不投入实现（见 `plans/2026-11-29-待办与问题索引.md` 的 C6/C9 条目与 D16/D21）：技能面板虽然已按实拍重做过一版，但与原版仍有明显差距，按用户决定留到后面统一做；商店与技能都保留入口外观，商店点击给「暂未开放」提示，技能面板维持现状不再调整；离线收益弹窗（C9/D21）保持现有可用实现，不再做视觉对齐与广告形态复刻，留到后面统一重做。
3. 其余界面（技能、系统设置、情报归档、炮塔图鉴、世界地图）保持现状可用，优先级低于第 1 条。

## 在线能力本地化（必须遵守）

- 应用不申请 `INTERNET` 权限，不发起任何网络请求，不接入登录、实名、广告、支付、联网更新、云存档。
- **引导**：不复刻任何新手引导（气泡/手指/光圈/角标/强制教学/漫画开场一律不做），首次启动直接进入战斗主流程；原版 `guide/` 资源留在包内但不被界面引用。
- **排行榜**：不显示服务器排行榜。需要展示时只用本地存档数据（如本地最高关卡 / 最佳战绩）。
- **其余在线逻辑**（在线奖励、活动、好友、分享、内购校验等）一律改为本地处理或直接移除，绝不以「联网才能用」的形式保留。

## 工作方式

- 优先保证打开后的启动页、主菜单、关卡选择和战斗界面与 Android 一致；先使用原版资源，不用自制素材冒充原版。
- **看图改界面（强制流程）**：每次改动界面后，必须先在真机抓当前应用的截图，对着截图逐项列出问题（位置偏移、素材错用、层级遮挡、尺寸比例），把问题连同量化依据记进 `plans/2026-11-29-待办与问题索引.md`，再按清单逐条改、改完重新构建并再次截图复验。禁止不看截图就凭推测改 UI，也禁止一次改一堆再一起看。坐标/尺寸结论要写成可复算的数字（像素或关卡单位），并附测量方法与截图文件名。
- 每个通过验证的可交付步骤立即提交 Git；提交信息使用 emoji + 中文简述。
- 临时 APK 分析、日志、截图和研究脚本只放在 `.tmp*` 或仓库外 `preview`，不得提交。
- 不得提交凭据、令牌、签名材料、`*.p12`、`*.cer`、`*.csr`、日志或 HAP/APP 二进制。
- 推送前检查 `git status`、`git diff --check` 和暂存内容；不要提交用户未授权的其他改动。

## 代码与数据

- ArkTS 工程使用 Stage Model、API 12；避免构造器参数属性、Map 直接解构和无类型的 `ForEach` 回调。
- 存档使用 `@kit.ArkData` preferences，资源使用 `resourceManager`，音频使用本地 AudioKit/MediaKit；不得加入联网权限或网络请求。
- `entry/src/main/ets/game/originalData.ts` 是从已验证配置生成的，不手工改数据；修改生成器后重新生成并核对差异。
- 地图几何在 `entry/src/main/ets/game/content.ts`，单位渲染在 `renderer.ets`，交互与布局在 `BattleView.ets`。雪地地图的 `(-200,1,-200)` / `(300,1,300)` 原始点是视口外传送标记，投影坐标不能“修正”；引擎对投影后超过 1000 单位的相邻路段做零耗时传送。
- 战斗效果使用真实 Buff ID 与原表 `AtkEffect` 数组；不得把错误提取的 `51/101` 当作 Buff ID，也不得恢复虚构护甲/魔抗。`can_attack()` 只判断 HP 和不可见状态，减速/冻结期间仍要刷新后续攻击效果。完整事实见 `.agent/skills/xbbxz-offline-port/references/project-facts.md`。
- 新增玩法必须同时补充 `test/*.test.ts` 回归测试。

## 验证与构建

```bash
npm test
git diff --check
```

- 联网时先执行一次 `npm ci` 预备 `tsx` 与 `adm-zip`；完成后本地验证不访问网络，离线恢复依赖时使用 `npm ci --offline`。
- `npm run verify:offline` 依次执行全部回归测试、Windows 本地 HAP 构建、HAP ZIP 结构校验（引导资源、40 套炮塔清单、无 INTERNET 权限），报告写入仓库外 `..\preview\offline-verify\<时间戳>`。
- `npm run verify:device` 在离线验证基础上通过 USB 或无线 `hdc` 安装并启动 HAP，点主菜单底栏「LV.1」开战、按布局里是否出现 `Canvas` 判定已进入战斗，抓取 JPEG 截图与布局，并验证重启后直接回主菜单、不重播引导（原版没有独立准备页与「开始第 N 关」按钮，脚本已按现行为重写）。无线连接使用 `hdc tconn <IP:port>`；手机不需要联网，但必须开启调试，且 HAP 必须使用该手机信任的合法 HarmonyOS 签名。多设备时追加 `--target=<connect-key>`，自定义 HAP 或 hdc 路径使用 `--hap=<path>`、`--device=<hdc路径>`。安装命令退出码为 0 时仍须检查输出中的错误与 `AppMod finish`。经 Hokit 自动签名安装后，可追加 `--skip-install` 仅验证手机现有应用。
- OpenHarmony 社区调试证书链在测试手机 HBN-AL00 上直接安装返回 `9568257 fail to verify pkcs7 file`；不得绕过签名信任。可用 Hokit 自动签名：先通过 WebTransfer 上传 HAP 并移动到 `/phone`（对应下载目录），然后强制停止并重开 Hokit，依次选择设备、右上角连接、最近连接、连接并保存，再到签名页选择文件、下载目录中的 HAP、执行。上传与移动可使用 `.agent/skills/xbbxz-offline-port/scripts/hokit-upload.mjs --hokit=http://<手机IP>:53318 --name=<唯一文件名.hap>`；脚本不签名、不安装、不覆盖同名文件，完整流程见 skill 的 `references/verification.md`。
- 真机 `uitest` 可能被其他应用的测试守护进程占用，或出现 `29201 operation not permitted`、`Touch test result is empty`。脚本会拒绝接管其他应用的 daemon，并清理仅绑定本应用的 daemon；出现注入失败时先停止对应测试会话，不得把截图/布局通过误判为点击成功。
- 无设备时 `verify:offline` 只能证明测试、构建和包结构通过，不能表述为运行时或视觉等价；实机/模拟器视觉验证仍须单独完成。
- 推送到 `main` 触发 `.github/workflows/build.yml`。使用提交的完整 SHA 查询 run，不猜短 SHA。
- CI 固定 HarmonyOS CLI `5.1.0.840`、JDK 17，使用 Node.js 22 执行 `npm ci`、全部回归测试和 HAP 结构校验，再生成未签名 HAP/APP 与构建日志。
- Windows 本地工具放在仓库外 `..\tools`：JDK 17、HarmonyOS CLI `5.1.0.849` Windows；CI 仍用 Linux `5.1.0.840`。840 的 Windows 官方直链返回 404，849 使用镜像包并通过 SHA256 校验。
- `build-local.ps1` 将 CLI 自带 `tool\node` 放到 `PATH` 首位并设置 `DEVECO_NODE_HOME`，避免 Hvigor 调用含空格的系统 `npm.cmd`。
- 在仓库根目录运行 `powershell -NoProfile -ExecutionPolicy Bypass -File .\build-local.ps1`，脚本安装根模块与 `entry` 依赖后执行与 CI 相同的 `clean`、`assembleHap`、`assembleApp` debug 命令；日志写入 `..\preview\local-build\logs`。可用 `-Task clean|hap|app` 只执行指定构建步骤。
- 现有 WSL Ubuntu 因 `HCS_E_HYPERVISOR_NOT_INSTALLED` 无法启动；修复需要启用 Windows 虚拟化功能并重启，未经用户授权不得修改。
- 将公开 run 元数据归档到仓库外 `D:\my_projects\xbbxz\preview\run-<id>`。
- GitHub artifact 下载若要求登录，明确说明限制，不绕过认证。
- 实机或模拟器视觉验证优先；无法验证时明确说明，不能把编译通过说成视觉一致。
- 本地模拟器（DevEco Studio Local Emulator）是实机之外的验证入口；本机当前**未安装** DevEco Studio、Hyper-V 未启用，卡点与解除步骤见 `.agent/skills/hm-build-and-verify/references/emulator.md`，不要凭文档假定模拟器已经可用。
- 模拟器可用后优先用于快速查看首屏与界面回归；无线调试、Hokit 签名、性能与真实设备行为仍以真机为准。模拟器 connect key 形如 `127.0.0.1:<port>`，与真机 `192.168.3.175:33865` 同时在线时每条 hdc 命令都要带 `-t`，安装/清数据绝不能落到真机。
- 模拟器验证复用同一条脚本：`npm run verify:device -- --target=<模拟器 connect key>`，DevEco 已装好包时追加 `--skip-install`；模拟器分辨率与真机不同，点击一律按布局文本定位，不写死坐标。
- 安装 DevEco Studio、启用 Hyper-V（需重启，且与 Android 模拟器的 AEHD 互斥）、下载模拟器镜像（需华为账号）均需用户授权；不得擅自启用签名配置或改写 `build-profile.json5`。

## 复用技能

执行 APK 静态分析、资源恢复、玩法校准或 CI 验证前，先使用项目技能 `/xbbxz-offline-port`。技能位于 `.agent/skills/xbbxz-offline-port/`。

构建 HAP、上传真机、Hokit 自动签名安装，或要跑真机截图/布局验证时，使用 `/hm-build-and-verify`（`.agent/skills/hm-build-and-verify/`）；命令、hdc 保活与实测坑见其 `references/pipeline.md`。

## 文档与规格边界（硬规则）

- **规格回答「做成什么样」**：玩家可观察的行为、规则、交互与验收场景，写在 `openspec/specs/<capability>/spec.md`；一次行为变更先在 `openspec/changes/<change-id>/` 提案，验收后合并归档。
- **plans 回答「还差什么、哪里不对」**：待办、差异、问题、证据、进度，只写在 `plans/2026-11-29-待办与问题索引.md`，该文件是唯一权威清单；其他 plans 文档不再维护第二份待办表。
- plans 文档命名一律 `YYYY-MM-DD-<原名>.md`，日期取创建日期；新增/重命名文档必须带创建日期并在文首写明。
- 已完成待办的处理：先在索引勾选并写完成证据 → 对应阶段文档移入 `plans/已归档/` → 在索引「归档记录」留一行「已归档：<文件名>」。**每完成一项待办都要更新索引并归档，不能只改代码不改文档。**

- 归档与校验有脚本，不要手工搬文件：
  - `npm run plans:lint` 校验命名日期前缀、索引唯一、§2 待办与 §3 差异不撞号、每个归档件都有索引记录；
  - `npm run plans:archive -- --list` 列出可归档候选；
  - `npm run plans:archive -- --doc <文件名> --ids C5,C6 --note "<验收说明>"` 自动补文首元信息、移入 `plans/已归档/`、在索引「归档记录」追加一行；
  - 规则回归在 `test/plans-docs.test.ts`，改规则必须同时改测试。
- `openspec/changes/<id>/` 完成后移动到 `openspec/changes/archive/YYYY-MM-DD-<id>/`，归档目录只读。
- 不要把待办状态写进 `openspec/specs/`，也不要把需求条文写进 plans 索引；两处冲突时以 openspec 规格为实现依据，以 plans 索引为进度依据。

## OpenSpec 技能与自动触发

技能位于 `.agent/skills/openspec*/SKILL.md`，中文说明，按官方 OpenSpec 2.x 约定整理（项目未强制安装 CLI，技能直接读写 `openspec/` 文件；有 CLI 时可优先用官方命令）。

| 触发情形 | 自动使用 |
|---|---|
| 提到 OpenSpec 但没说具体动作、问「到哪一步了/下一步做什么」、一次要多步 | `/openspec` |
| 需求模糊、先调研现状/方案/约束，只读不改 | `/openspec-explore` |
| 新功能或改行为，要完整提案（proposal + delta 规格 + design + tasks） | `/openspec-propose` |
| 想一步一步建变更，先搭骨架 | `/openspec-new-change` |
| 已有变更，补下一份缺失文档 | `/openspec-continue-change` |
| 已有变更，一次补齐全部规划文档 | `/openspec-ff-change` |
| 开始/继续按 tasks 写代码 | `/openspec-apply-change` |
| 改提案里的决定，不写代码 | `/openspec-update-change` |
| 实现完，对照规格与任务验收 | `/openspec-verify-change` |
| 只把 delta 合并进主规格，暂不归档 | `/openspec-sync-specs` |
| 验收通过，合并并归档一个变更 | `/openspec-archive-change` |
| 一次归档多个变更 | `/openspec-bulk-archive-change` |
| 第一次用，要求带着走完整周期 | `/openspec-onboard` |

执行口径：

- 用户说「做个 X / 改成 X」先走 `openspec-propose`；产出后停下等确认，不自动进入实现。
- 用户明确说「实现/继续做」且 change 已完整，才走 `openspec-apply-change`。
- 只改待办、差异、截图证据、进度时**不要**用 OpenSpec 技能，直接改 plans 索引。
- 纯视觉微调（坐标、贴图、字体）不改行为时可不建 change，但要在 plans 索引与提交里留证据；一旦改变玩家可观察规则，必须补 change。
- 技能里的「禁止」条款与本节同等有效；冲突时以本节和 `openspec/AGENTS.md` 的硬性约束为准。
