---
name: hm-build-and-verify
description: 在 HarmonyOS NEXT 工程 hm-xbbxz 中走完「本地构建 HAP → 上传真机 → Hokit 自动签名安装 → 真机功能验证」的端到端流水线。只要用户说「构建鸿蒙版」「装到真机看看」「签名安装」「跑一遍真机验证」「更新手机上的包」「真机截图/布局检查」，或改完界面、玩法需要在 HUAWEI HBN-AL80 上确认效果，就使用本技能。技能包含 hdc server 保活、hdc file send 目标目录语义、Hokit 点击坐标与安装后 bm dump 回读；不修改业务源码，不绕过签名信任。
---

# 鸿蒙构建与真机验证

本技能把已经实测跑通的构建、上传、签名安装和真机检查顺序固定下来，避免每次重新踩 hdc 断连、HAP 传错目录、Hokit 点完「执行」却不知道是否装上的坑。命令细节和故障判定见 `references/pipeline.md`。

## 适用场景

- 改完 ArkTS 代码或资源，需要产出可安装的 HAP 并在真机上确认。
- 手机上的包过期，需要重新构建、上传并用 Hokit 自动签名安装。
- 需要抓真机截图、布局树，验证首屏、战斗、弹层或首装态（清数据后直接进主流程）。
- 需要判断「构建通过」之外的真机状态：应用是否真的启动、安装时间是否更新、首装是否不再出现引导。

## 硬性边界

- **不改 `entry/src/main/ets/**` 业务源码**。本技能只做构建、上传、安装和验证；验证中发现业务缺陷，记录现象与证据后交给负责该模块的人，不顺手改代码。
- **不绕过签名信任**。`build-profile.json5` 的 `signingConfigs` 为空、`preview/device-signing/` 没有 `.p12`，社区调试证书在真机报 `9568257 fail to verify pkcs7 file`；只能走 Hokit 自动签名，不得改系统校验、替换证书或使用其他绕过手段。
- **不提交二进制与隐私产物**：HAP/APP、日志、截图、`*.p12`、`*.cer`、`*.p7b`、`*.csr` 一律进仓库外 `D:/my_projects/xbbxz/preview/` 或仓库内 `.tmp*`（已被忽略）。
- **不把编译通过、安装成功说成视觉或功能一致**。构建只证明能出包；安装只证明包在设备上；视觉与玩法必须看截图、布局和实际操作。
- 不卸载 Hokit、不重启手机、不改系统级安全设置；不未授权 `git push`。

## 环境常量（2026-11-29 实测）

| 项 | 值 |
|---|---|
| 仓库根 | `D:/my_projects/xbbxz/hm-xbbxz` |
| 构建 | `powershell -NoProfile -ExecutionPolicy Bypass -File "D:/my_projects/xbbxz/hm-xbbxz/build-local.ps1" -Task hap`（`-Task app` / `-Task clean`） |
| 产物 | `entry/build/default/outputs/default/entry-default-unsigned.hap`（约 78.8 MB，未签名） |
| hdc | `D:/my_projects/xbbxz/tools/harmonyos-cli/5.1.0.849-windows-x64/command-line-tools/sdk/default/openharmony/toolchains/hdc.exe` |
| 真机 | HUAWEI HBN-AL80，无线调试 `192.168.3.175:33865`，屏幕 1260×2844 |
| 应用 | 包名 `com.sskwh.roosterdefense`，入口 `EntryAbility` |
| Hokit | 包名 `com.hokit.app`，WebTransfer `http://192.168.3.175:53318` |
| Hokit 收件目录 | `/storage/media/100/local/files/Docs/Download/com.hokit.app/webtransfer/receive/` |

Android 侧的 `adb` 与这条流水线无关，不要混用。

## 标准流程

### 1. 构建 HAP

在仓库根执行：

```bash
powershell -NoProfile -ExecutionPolicy Bypass -File "D:/my_projects/xbbxz/hm-xbbxz/build-local.ps1" -Task hap
```

**成功判据**：输出含 `BUILD SUCCESSFUL`，且 `entry/build/default/outputs/default/entry-default-unsigned.hap` 存在、大小约 78.8 MB。

**失败处理**：读 `D:/my_projects/xbbxz/preview/local-build/logs` 里的真实错误；依赖缺失时先 `npm ci`（离线用 `npm ci --offline`），不要靠删缓存反复试。需要完整回归时用 `npm run verify:offline`，它会跑测试、构建和 HAP 结构校验。

### 2. 连接真机并保活 hdc

先确认手机与电脑同网、无线调试开启。**必须把下面三条放进后台 job 保活**：

```bash
HDC="D:/my_projects/xbbxz/tools/harmonyos-cli/5.1.0.849-windows-x64/command-line-tools/sdk/default/openharmony/toolchains/hdc.exe"
"$HDC" start
"$HDC" tconn 192.168.3.175:33865
sleep 1800
```

**为什么要后台保活**：本会话的命令执行器会在每条命令结束时杀掉遗留后台进程，hdc server 一起退出；下一条命令又拉起新 server 并立刻断开，表现为「刚连上就 Offline」。把 `start; tconn; sleep` 放后台 job 后，前台 hdc 命令才稳定。这是环境行为，不是手机掉线。

**成功判据**：前台运行 `"$HDC" list targets` 显示 `192.168.3.175:33865`，且 `"$HDC" -t 192.168.3.175:33865 shell "echo ok"` 返回 `ok`。

**失败处理**：先确认后台 job 还活着；`Offline` 时在该 job 已保活的前提下重跑 `tconn`。不要反复 `hdc kill`/重启 Hokit。仍连不上时检查手机无线调试与 IP 是否变化，必要时让用户重新配对。

### 3. 上传 HAP 到 Hokit 收件目录

优先用脚本（走 `hdc file send`，已验证可用）：

```bash
node .agent/skills/hm-build-and-verify/scripts/push-hap.mjs --target=192.168.3.175:33865
```

脚本会切到 HAP 所在目录、只发送文件名到已存在的 Hokit 收件目录，并在设备端回读文件大小；失败时给出可读原因，不会静默成功。常用参数：`--hap=<路径>`、`--name=<唯一文件名.hap>`、`--hdc=<hdc路径>`、`--dry-run`。

**成功判据**：脚本输出设备端路径，且远端字节数与本地一致。

**失败处理**：先看 `references/pipeline.md` §4 的 `hdc file send` 目标目录语义；不要往 `Download` 根目录写（shell 无权限、`cp` 会 `Permission denied`）。WebTransfer 仅作备选：先用 5 秒超时探测 `http://192.168.3.175:53318`，有响应才用 `.agent/skills/xbbxz-offline-port/scripts/hokit-upload.mjs`；2026-11-29 实测该 HTTP 接口长时间无响应，探测失败就回退 `hdc file send`，不要卡在这里。

### 4. Hokit 自动签名安装

用 hdc 启动 Hokit（必须同时给 `-a`，只给 `-b` 会报 `10103101 implicit launch`）：

```bash
"$HDC" -t 192.168.3.175:33865 shell "aa force-stop com.hokit.app"
"$HDC" -t 192.168.3.175:33865 shell "aa start -b com.hokit.app -a EntryAbility"
```

按 `references/pipeline.md` §5 的坐标依次点：设备 tab →「HDC 连接」→ 最近连接 →「连接并保存」→ 签名 tab →「选择文件」→ 下载目录 → 选中 HAP →「完成」→ 确认包名/版本/「已选择 1 台设备」/「授权有效」→ 底部「执行」。

**成功判据**：设备卡显示 `127.0.0.1:33865 在线`；点「执行」后 Hokit 没有报错。**但这还不够**，必须做第 5 步的回读校验。

**失败处理**：点「执行」可能因为用户正在用手机而失败（实测截到过微信在前台），回到 Hokit 前台重试；仍失败时读 Hokit 的错误提示，不假定安装成功。

### 5. 回读安装结果（不能跳过）

以 `installTime` 是否变化为准，或直接启动应用看是否成功：

```bash
"$HDC" -t 192.168.3.175:33865 shell "bm dump -n com.sskwh.roosterdefense" | head -40
"$HDC" -t 192.168.3.175:33865 shell "aa force-stop com.sskwh.roosterdefense"
"$HDC" -t 192.168.3.175:33865 shell "aa start -b com.sskwh.roosterdefense -a EntryAbility"
```

**成功判据**：`bm dump` 里 `installTime` 晚于本次构建/上传时间，或应用能启动并进入首屏。两者都没有就是没装上，不能凭 Hokit 页面跳转下结论。

### 6. 真机功能验证

一条命令跑现有冒烟（跳过 HDC 安装，复用 Hokit 已装的包）：

```bash
npm run verify:device -- --skip-install --target=192.168.3.175:33865
```

需要手工抓证据时：

```bash
"$HDC" -t 192.168.3.175:33865 shell "snapshot_display -f /data/local/tmp/x.jpeg"
"$HDC" -t 192.168.3.175:33865 shell "uitest dumpLayout -p /data/local/tmp/layout.json"
# file recv 在 Git Bash 下会错误转换本地路径，用 PowerShell 执行，或参考 verify-offline.mjs 的相对路径写法
```

布局解析不要重写：直接复用 `scripts/verify-offline.mjs` 里 `capture()`、`accessibilityText()`、`hasNodeType()`、`clickText()` 的思路（该脚本内联实现，未单独导出）。首屏文本判据是 `世界/科技/更多/LV.1/攻击x2/收益x2`；进入战斗后布局里应出现 `Canvas`。

**成功判据**：应用进程存活且在前台；截图能看到首屏/目标界面；布局文本包含预期节点。需要首装态时用 `bm clean -n com.sskwh.roosterdefense -d` 清数据后重启，首屏行为以当前 `openspec/specs/` 为准（2026-11-29 产品决定不复刻新手引导）。

**失败处理**：`29201 operation not permitted`、`Touch test result is empty`、外来 `uitest` daemon 占用时，先停对应测试会话；不得把截图或布局存在当成点击成功，也不得据此断言应用导航有 bug。视觉是否一致要对照原版截图人工判断，构建与冒烟都不能替代。

## 成功判据速查

| 阶段 | 通过 | 不通过时的第一动作 |
|---|---|---|
| 构建 | `BUILD SUCCESSFUL` + HAP 存在 | 读 `preview/local-build/logs` |
| 连接 | `hdc list targets` 有该地址 | 确认后台保活 job，再 `tconn` |
| 上传 | 远端字节数 = 本地字节数 | 检查是否发到已存在目录、是否只传文件名 |
| 安装 | `installTime` 更新或应用能启动 | 回 Hokit 重试「执行」，读错误 |
| 验证 | 截图 + 布局 + 交互均符合预期 | 记录「安装/布局已验证，交互/视觉未验证」 |

## 收尾

- 截图、布局、构建日志放 `D:/my_projects/xbbxz/preview/<主题>/`，不提交。
- 提交前跑 `npm test`、`npm run plans:lint`、`git diff --check`；提交信息用 emoji + 中文简述；未获授权不 push。
- 本技能自身的回归由 `test/build-skill.test.ts` 守护（front matter、关键命令、脚本可执行性）。

## 参考

- 逐条命令、实测坑、Hokit 全坐标与错误码：`references/pipeline.md`。
- 上传脚本：`scripts/push-hap.mjs`（Node ESM，无新增依赖，`--dry-run` 可只打印命令）。
- 旧技能的 Hokit WebTransfer 上传脚本：`.agent/skills/xbbxz-offline-port/scripts/hokit-upload.mjs`（仅在 53318 有响应时作为备选）。
