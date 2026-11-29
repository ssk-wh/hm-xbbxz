# 项目协作约定

## 目标与基准

- 将《小兵别嚣张》复刻为 HarmonyOS NEXT 5.x/6.x 纯血鸿蒙离线应用。
- 最终视觉与玩法基准是 `D:\my_projects\xbbxz\yx_xbbxzzxb.apk`（`com.tapenjoy.minigame.atower`，0.12.30）。旧版本只作差异参考。
- 允许在 Android 模拟器（`emulator-5554`）上安装并运行原版 APK 抓取真实 UI、测量坐标；静态分析仍是资源与数据的第一来源。截图取图用 `adb shell screencap -p /sdcard/x.png` + `adb pull`，不要用 `exec-out > file`。

## 在线能力本地化（必须遵守）

- 应用不申请 `INTERNET` 权限，不发起任何网络请求，不接入登录、实名、广告、支付、联网更新、云存档。
- **开场引导界面**：保留引导表现，但改为纯本地驱动，不依赖服务器下发；首次启动按既有决定直接进入战斗主流程，之后不重复引导。
- **排行榜**：不显示服务器排行榜。需要展示时只用本地存档数据（如本地最高关卡 / 最佳战绩）。
- **其余在线逻辑**（在线奖励、活动、好友、分享、内购校验等）一律改为本地处理或直接移除，绝不以「联网才能用」的形式保留。

## 工作方式

- 优先保证打开后的启动页、主菜单、关卡选择和战斗界面与 Android 一致；先使用原版资源，不用自制素材冒充原版。
- 每个通过验证的可交付步骤立即提交 Git；提交信息使用 emoji + 中文简述。
- 临时 APK 分析、日志、截图和研究脚本只放在 `.tmp*` 或仓库外 `preview`，不得提交。
- 不得提交凭据、令牌、签名材料、`*.p12`、`*.cer`、`*.csr`、日志或 HAP/APP 二进制。
- 推送前检查 `git status`、`git diff --check` 和暂存内容；不要提交用户未授权的其他改动。

## 代码与数据

- ArkTS 工程使用 Stage Model、API 12；避免构造器参数属性、Map 直接解构和无类型的 `ForEach` 回调。
- 存档使用 `@kit.ArkData` preferences，资源使用 `resourceManager`，音频使用本地 AudioKit/MediaKit；不得加入联网权限或网络请求。
- `entry/src/main/ets/game/originalData.ts` 是从已验证配置生成的，不手工改数据；修改生成器后重新生成并核对差异。
- 地图几何在 `entry/src/main/ets/game/content.ts`，单位渲染在 `renderer.ets`，交互与布局在 `BattleView.ets`。雪地地图的 `(-200,1,-200)` / `(300,1,300)` 原始点是视口外传送标记，投影坐标不能“修正”；引擎对投影后超过 1000 单位的相邻路段做零耗时传送。
- 战斗效果使用真实 Buff ID 与原表 `AtkEffect` 数组；不得把错误提取的 `51/101` 当作 Buff ID，也不得恢复虚构护甲/魔抗。`can_attack()` 只判断 HP 和不可见状态，减速/冻结期间仍要刷新后续攻击效果。完整事实见 `.qoder/skills/xbbxz-offline-port/references/project-facts.md`。
- 新增玩法必须同时补充 `test/*.test.ts` 回归测试。

## 验证与构建

```bash
npm test
git diff --check
```

- 联网时先执行一次 `npm ci` 预备 `tsx` 与 `adm-zip`；完成后本地验证不访问网络，离线恢复依赖时使用 `npm ci --offline`。
- `npm run verify:offline` 依次执行全部回归测试、Windows 本地 HAP 构建、HAP ZIP 结构校验（引导资源、40 套炮塔清单、无 INTERNET 权限），报告写入仓库外 `..\preview\offline-verify\<时间戳>`。
- `npm run verify:device` 在离线验证基础上通过 USB 或无线 `hdc` 安装并启动 HAP，自动点击引导/出战/开始战斗，抓取 JPEG 截图与布局，并验证重启后引导不重复。无线连接使用 `hdc tconn <IP:port>`；手机不需要联网，但必须开启调试，且 HAP 必须使用该手机信任的合法 HarmonyOS 签名。多设备时追加 `--target=<connect-key>`，自定义 HAP 或 hdc 路径使用 `--hap=<path>`、`--device=<hdc路径>`。安装命令退出码为 0 时仍须检查输出中的错误与 `AppMod finish`。经 Hokit 自动签名安装后，可追加 `--skip-install` 仅验证手机现有应用。
- OpenHarmony 社区调试证书链在测试手机 HBN-AL00 上直接安装返回 `9568257 fail to verify pkcs7 file`；不得绕过签名信任。可用 Hokit 自动签名：先通过 WebTransfer 上传 HAP 并移动到 `/phone`（对应下载目录），然后强制停止并重开 Hokit，依次选择设备、右上角连接、最近连接、连接并保存，再到签名页选择文件、下载目录中的 HAP、执行。上传与移动可使用 `.qoder/skills/xbbxz-offline-port/scripts/hokit-upload.mjs --hokit=http://<手机IP>:53318 --name=<唯一文件名.hap>`；脚本不签名、不安装、不覆盖同名文件，完整流程见 skill 的 `references/verification.md`。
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

## 复用技能

执行 APK 静态分析、资源恢复、玩法校准或 CI 验证前，先使用项目技能 `/xbbxz-offline-port`。技能位于 `.qoder/skills/xbbxz-offline-port/`。
