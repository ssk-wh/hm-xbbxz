# 构建 → 真机上传 → Hokit 签名安装 → 真机验证：逐条命令与实测坑

适用于 `D:/my_projects/xbbxz/hm-xbbxz`，记录时间为 2026-11-29。坐标、端口和版本号都可能随手机或 Hokit 更新变化，批量点击前先截一张图确认。

## 目录

1. [环境核对](#1-环境核对)
2. [构建 HAP](#2-构建-hap)
3. [连接真机与 hdc server 保活（最大的坑）](#3-连接真机与-hdc-server-保活最大的坑)
4. [上传 HAP](#4-上传-hap)
5. [Hokit 自动签名安装](#5-hokit-自动签名安装)
6. [真机功能验证](#6-真机功能验证)
7. [错误码与症状速查](#7-错误码与症状速查)
8. [证据、清理与提交](#8-证据清理与提交)

## 1. 环境核对

| 项 | 值 |
|---|---|
| 仓库根 | `D:/my_projects/xbbxz/hm-xbbxz` |
| 构建脚本 | `D:/my_projects/xbbxz/hm-xbbxz/build-local.ps1` |
| HAP | `entry/build/default/outputs/default/entry-default-unsigned.hap` |
| hdc | `D:/my_projects/xbbxz/tools/harmonyos-cli/5.1.0.849-windows-x64/command-line-tools/sdk/default/openharmony/toolchains/hdc.exe` |
| 真机 | HUAWEI HBN-AL80，`192.168.3.175:33865`，1260×2844 |
| 应用 | `com.sskwh.roosterdefense` / `EntryAbility` |
| Hokit | `com.hokit.app` / `EntryAbility`，WebTransfer `53318` |
| Hokit 收件目录 | `/storage/media/100/local/files/Docs/Download/com.hokit.app/webtransfer/receive` |

开工先确认 hdc 存在、手机与电脑同网且无线调试开启：

```bash
HDC="D:/my_projects/xbbxz/tools/harmonyos-cli/5.1.0.849-windows-x64/command-line-tools/sdk/default/openharmony/toolchains/hdc.exe"
test -f "$HDC" && echo "hdc ok"
```

Android 侧 `adb` 与这条流水线无关，不要混用。仓库里可能同时有人在改 `entry/src/main/ets/**`，构建前用 `git status` 分清哪些改动是自己的。

## 2. 构建 HAP

在仓库根执行：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "D:/my_projects/xbbxz/hm-xbbxz/build-local.ps1" -Task hap
```

- `-Task hap` 只出 HAP；`-Task app` 出 APP；`-Task clean` 只清理。
- 成功输出 `BUILD SUCCESSFUL`，产物 `entry/build/default/outputs/default/entry-default-unsigned.hap`，约 78.8 MB（2026-11-29 为 78,860,269 字节）。未签名是正常的，签名由 Hokit 完成。
- 失败时看 `D:/my_projects/xbbxz/preview/local-build/logs` 里的真实诊断。依赖缺失先 `npm ci`；离线恢复用 `npm ci --offline`。不要靠删除缓存反复试。
- 需要完整门禁时：

```bash
npm test
npm run verify:offline
```

`verify:offline` 会跑全部测试、构建 HAP、校验包结构（引导资源、40 套炮塔清单、无 INTERNET 权限），报告写到仓库外 `D:/my_projects/xbbxz/preview/offline-verify/<时间戳>/`。它只证明测试、构建和包结构，不证明真机功能或视觉一致。

## 3. 连接真机与 hdc server 保活（最大的坑）

### 现象

本会话的命令执行器会在每条命令结束时杀掉遗留后台进程，`hdc` 的 server 也是一个后台进程，于是：

1. 这条命令里 `hdc start` / `hdc tconn` 看起来成功；
2. 命令结束，server 被杀；
3. 下一条 `hdc` 命令启动新 server，连接刚建立就断开，表现为 `hdc list targets` 为空或 `Offline`、`shell` 报连接错误。

这不是手机掉线，也不是无线调试失效。**解决办法是把 `hdc start; hdc tconn <addr>; sleep 1800` 放进后台 job 保活**，之后前台 hdc 命令才稳定。

### 保活命令

作为后台任务运行（例如工具里的 `run_in_background`）：

```bash
HDC="D:/my_projects/xbbxz/tools/harmonyos-cli/5.1.0.849-windows-x64/command-line-tools/sdk/default/openharmony/toolchains/hdc.exe"
"$HDC" start
"$HDC" tconn 192.168.3.175:33865
sleep 1800
```

`sleep 1800` 只是让这个 job 活 30 分钟，期间 hdc server 不会被执行器回收。任务做完再结束这个 job。

### 校验

```bash
"$HDC" list targets
"$HDC" -t 192.168.3.175:33865 shell "echo ok"
```

- `list targets` 应出现 `192.168.3.175:33865`。
- `shell "echo ok"` 应返回 `ok`，说明连接真的可用，而不只是列表里有个字符串。
- 多设备时后续每条命令都带 `-t <connect-key>`。

### 失败处理

- `Offline`：在保活 job 仍存活的前提下重跑 `"$HDC" tconn 192.168.3.175:33865`。
- 仍失败：检查手机无线调试是否被关、IP 是否变化、是否与电脑同网段；需要时让用户重新配对。
- 不要反复 `hdc kill` 或重启 Hokit，这会把刚建立的状态再打断。
- 不要把 `sleep 1800` 放前台执行，会阻塞半小时。

## 4. 上传 HAP

### 4.1 首选：`hdc file send`（已验证可用）

用技能自带脚本：

```bash
node .agent/skills/hm-build-and-verify/scripts/push-hap.mjs --target=192.168.3.175:33865
```

默认发送 `entry/build/default/outputs/default/entry-default-unsigned.hap` 到 Hokit 收件目录。可用参数：

- `--hap=<路径>`：其他 HAP。
- `--name=<文件名.hap>`：设备端文件名；默认沿用本地文件名。只改远端名字，本地文件仍按 `--hap` 读取；重复构建建议用唯一名字，方便在文件选择器里认出最新包。
- `--hdc=<hdc路径>`：覆盖默认 hdc。
- `--remote-dir=<目录>`：覆盖 Hokit 收件目录。
- `--dry-run`：只打印将要执行的命令，不连设备。

脚本内部做的事：确认本地 HAP 存在且非空 → 切到 HAP 所在目录、只把文件名交给 `hdc file send` → 发到已存在的收件目录 → 在设备端回读字节数并与本地比较。任一环节失败都返回非零并打印可读原因。

### 4.2 手工等价命令

```bash
cd entry/build/default/outputs/default
"$HDC" -t 192.168.3.175:33865 file send entry-default-unsigned.hap \
  /storage/media/100/local/files/Docs/Download/com.hokit.app/webtransfer/receive/xbbxz-20261129.hap
"$HDC" -t 192.168.3.175:33865 shell \
  "ls -l /storage/media/100/local/files/Docs/Download/com.hokit.app/webtransfer/receive/xbbxz-20261129.hap"
```

设备端大小应与本地一致：

```bash
wc -c entry/build/default/outputs/default/entry-default-unsigned.hap
```

### 4.3 `hdc file send` 的目标路径语义（必须理解）

目标写「已存在父目录 + 目标文件名」的**完整文件路径**时，hdc 直接写文件，目标文件本身不必存在。实测（CLI 5.1.0.849）：

```bash
# 可行：父目录 /data/local/tmp 存在，目标文件不存在
"$HDC" -t 192.168.3.175:33865 file send a.txt /data/local/tmp/xbbxz_push_file_test.txt
# 设备端得到普通文件 /data/local/tmp/xbbxz_push_file_test.txt
```

如果把目标写成一个**不存在的目录**（尤其带尾斜杠），hdc 可能创建目录并把本地相对路径带进去，或者直接报：

```text
[Fail]Error opening file: no such file or directory, path:/data/local/tmp/xbbxz_push_dir_test/a.txt
```

而且**这条失败命令的退出码仍然是 0**。所以不要用 `$?` 判断上传成功，必须回读设备端文件存在性与字节数；脚本已经这么做。

本地参数如果带相对目录（例如从仓库根传 `entry/build/default/outputs/default/x.hap`），hdc 可能把整段相对路径带到目标目录下，形成 `receive/entry/build/...`。正确做法：

1. `cd` 到 HAP 所在目录；
2. 本地参数只给文件名；
3. 远端给「已存在父目录 + 目标文件名」的完整路径（脚本默认就是 `receive/<name>.hap`）。

另外，shell 对 `Download` 根目录没有写权限，`cp` 过去会 `Permission denied`。不要改系统权限，也不要把 HAP 先推到别处再 `cp`；直接用 hdc 推进 Hokit 的 `webtransfer/receive/`。

### 4.4 备选：Hokit WebTransfer（先探测，失败就回退）

WebTransfer 地址：`http://192.168.3.175:53318`。**2026-11-29 实测该 HTTP 接口长时间无响应**，所以不要把它当默认路径。

先做 5 秒探测：

```bash
curl -s -m 5 -o /dev/null -w "HTTP:%{http_code}\n" http://192.168.3.175:53318
```

- 返回 `HTTP:200`：可用旧技能的上传脚本：

```bash
node .agent/skills/xbbxz-offline-port/scripts/hokit-upload.mjs \
  --hokit=http://192.168.3.175:53318 --name=xbbxz-20261129.hap
```

  该脚本按 5 MiB 分块上传到 `/uploads`，再移动到 `/phone/<文件名>`（下载目录），不签名、不安装、不覆盖同名文件。

- 返回 `000`、超时或其他错误：立即回退 §4.1 的 `hdc file send`。不要反复重启 Hokit、不要循环重试 HTTP，这会把时间耗在一条已知不通的路上。

Hokit 自己的收件目录（WebTransfer 落地位置）：

```text
/storage/media/100/local/files/Docs/Download/com.hokit.app/webtransfer/receive/<文件名>.hap
```

## 5. Hokit 自动签名安装

### 5.1 为什么只能走 Hokit

- `build-profile.json5` 的 `signingConfigs` 为空；`preview/device-signing/` 只有 p7b 和证书链，没有 `.p12` 私钥。
- 社区调试证书在该机直接安装报 `9568257 fail to verify pkcs7 file`。
- **不得绕过签名信任**：不改系统校验、不替换证书、不找其他安装后门。Hokit 用的是手机用户已授权的合法自动签名。

### 5.2 启动 Hokit

```bash
"$HDC" -t 192.168.3.175:33865 shell "aa force-stop com.hokit.app"
"$HDC" -t 192.168.3.175:33865 shell "aa start -b com.hokit.app -a EntryAbility"
```

必须同时给 `-a EntryAbility`；只给 `-b` 会报 `10103101 implicit launch`。

### 5.3 点击序列（1260×2844，已验证）

点击命令：

```bash
"$HDC" -t 192.168.3.175:33865 shell "uitest uiInput click <x> <y>"
```

| 步骤 | 操作 | 坐标 | 观察 |
|---|---|---|---|
| 1 | 底部「设备」tab | 441,2687 | 进入设备页 |
| 2 | 「HDC 连接」卡片 | 497,677 | 弹出「连接设备」 |
| 3 | 最近连接行 | 602,1833 | 自动填 `127.0.0.1` + `33865` |
| 4 | 「连接并保存」 | 346,2554 | 设备卡显示 `127.0.0.1:33865 在线` |
| 5 | 底部「签名」tab | 未记录固定坐标 | 先截图/布局定位，不要盲点 |
| 6 | 「选择文件」 | 628,1034 | 打开文件选择器 |
| 7 | 文件选择器「下载」 | 346,1756 | 进入下载目录 |
| 8 | 目标 HAP 的圆形单选 | 1152,903 | 选中该 HAP |
| 9 | 「完成」 | 1087,2554 | 回到签名页 |
| 10 | 确认信息 | — | 出现包名/版本/「已选择 1 台设备」/「授权有效」 |
| 11 | 底部大按钮「执行」 | 628,2491 | 开始签名 + 安装 |

注意事项：

- 每步之间留几百毫秒，关键步骤后截图确认，不要一口气盲点到底。
- 「签名」tab 的坐标会随 Hokit 版本和 tab 顺序变化；用 `uitest dumpLayout` 找到文本「签名」的 bounds 再点中心，或先 `snapshot_display` 看一眼。
- 点「执行」可能因为用户正在用手机而失败（实测截到过微信在前台）。先截图确认 Hokit 在前台，失败就重试；仍失败就读 Hokit 的错误提示。
- 不要用不同签名反复覆盖安装同一个包。

### 5.4 安装后必须回读（不能只看界面跳转）

先记下安装前后的 `installTime`：

```bash
"$HDC" -t 192.168.3.175:33865 shell "bm dump -n com.sskwh.roosterdefense" | grep -i installTime
```

`bm dump` 输出较长，可以按包名过滤后再看。安装时间更新，或应用能启动并进入首屏，二者至少满足一个，才算装上：

```bash
"$HDC" -t 192.168.3.175:33865 shell "aa force-stop com.sskwh.roosterdefense"
"$HDC" -t 192.168.3.175:33865 shell "aa start -b com.sskwh.roosterdefense -a EntryAbility"
```

如果 `installTime` 没变、应用也起不来，就是没装成功。Hokit 页面跳转、按钮变色都不算证据。

需要「首装态」时清应用数据：

```bash
"$HDC" -t 192.168.3.175:33865 shell "bm clean -n com.sskwh.roosterdefense -d"
```

## 6. 真机功能验证

### 6.1 自动冒烟

复用 Hokit 已安装的包，跳过 HDC 安装：

```bash
npm run verify:device -- --skip-install --target=192.168.3.175:33865
```

注意 `verify:device` 仍会先跑回归测试和本地构建；`--skip-install` 只跳过「用 hdc 安装」这一步。不想重新构建时直接调脚本：

```bash
node scripts/verify-offline.mjs --device --skip-install --target=192.168.3.175:33865
```

脚本会启动 `EntryAbility`、抓 JPEG 截图和 accessibility 布局，并按布局文本判断首屏与战斗。

### 6.2 手工截图与布局

```bash
"$HDC" -t 192.168.3.175:33865 shell "snapshot_display -f /data/local/tmp/x.jpeg"
"$HDC" -t 192.168.3.175:33865 file recv /data/local/tmp/x.jpeg D:/my_projects/xbbxz/preview/device-check/x.jpeg

"$HDC" -t 192.168.3.175:33865 shell "uitest dumpLayout -p /data/local/tmp/layout.json"
"$HDC" -t 192.168.3.175:33865 file recv /data/local/tmp/layout.json D:/my_projects/xbbxz/preview/device-check/layout.json
```

- 设备 1260×2844；`snapshot_display` 用 `.jpeg`。
- Git Bash 下 `hdc file recv` 可能错误转换本地路径（把远端路径拼到 Git 安装目录）。拉文件优先用 PowerShell 执行；必须用 Bash 时参考 `scripts/verify-offline.mjs` 的 `hdcLocalPath()`，传相对仓库根的路径。
- 布局解析不要重写：复用 `scripts/verify-offline.mjs` 里的 `capture()`（截图+布局+尺寸）、`accessibilityText()`（收集 `text/originalText/description`）、`hasNodeType()`（按 `attributes.type` 找 `Canvas` 等节点）、`clickText()`（按文本 bounds 中心点击）。这些是脚本内联实现，没有单独导出，抄思路或从脚本里抽函数，不要另造一套解析器。
- 首屏文本判据：`世界`、`科技`、`更多`、`LV.1`、`攻击x2`、`收益x2`。底栏「炮塔/商店」是按钮底图里的美术字，布局树里没有文本节点，别拿它做断言。
- 进入战斗后布局里应出现 `Canvas`。

### 6.3 首装与重启检查

```bash
"$HDC" -t 192.168.3.175:33865 shell "bm clean -n com.sskwh.roosterdefense -d"
"$HDC" -t 192.168.3.175:33865 shell "aa start -b com.sskwh.roosterdefense -a EntryAbility"
```

首屏行为以当前 `openspec/specs/` 为准。2026-11-29 产品决定**不复刻任何新手引导**，首装直接进入战斗主流程；如果规格又变了，以规格为准，不要凭旧记忆断言。

### 6.4 失败处理

- `29201 operation not permitted`、`Touch test result is empty`、外来 `uitest` daemon 占用：先停止对应测试会话（只清理绑定本应用的 daemon），再重试。
- 不得把「布局里有节点」「截图文件存在」当作点击成功，也不得据此断言应用导航有 bug。
- 输入注入被阻断时，明确记录「安装/布局已验证，交互未验证」。
- 视觉是否 1:1 要对照原版截图人工判断。构建通过、安装成功、冒烟通过都不能替代视觉验收。

## 7. 错误码与症状速查

| 症状/错误 | 原因 | 处理 |
|---|---|---|
| `9568257 fail to verify pkcs7 file` | 用了设备不信任的调试证书，或 HAP 未签名 | 走 Hokit 自动签名；不绕过签名校验 |
| `hdc list targets` 空 / 刚连上就 `Offline` | 命令执行器回收了 hdc server | 后台 job 里 `hdc start; hdc tconn ...; sleep 1800` 保活 |
| `hdc file send` 后设备上多出 `entry/build/...` 目录 | 目标路径不存在，hdc 当成目录并保留本地相对路径 | `cd` 到 HAP 目录，只传文件名到已存在目录 |
| `cp` 到 `Download` 报 `Permission denied` | shell 对公共下载目录无写权限 | 用 `hdc file send` 推进 Hokit 收件目录，不改权限 |
| `10103101 implicit launch` | `aa start` 只给 `-b` 没给 `-a` | 补 `-a EntryAbility` |
| `29201 operation not permitted` | uitest 注入权限/会话异常 | 停掉对应测试会话，不强行接管 |
| `Touch test result is empty` | 点击注入未真正生效 | 先停测试会话；不要把截图存在当点击成功 |
| `53318` 无响应 / `curl` 返回 `000` | WebTransfer 未开或接口卡住（2026-11-29 实测卡住） | 5 秒探测后回退 `hdc file send`，不反复重启 |
| `BUILD FAILED` | 代码/依赖/工具链错误 | 读 `preview/local-build/logs`；必要时 `npm ci --offline`、`-Task clean` 后重试 |
| `hdc install` 退出码 0 但应用没更新 | 输出里仍有错误，或安装未完成 | 检查输出中的错误与 `AppMod finish`，并用 `installTime` 回读 |
| Hokit 点「执行」没反应/报错 | 用户正在用手机，或其他应用在前台 | 截图确认前台，回 Hokit 重试 |

## 8. 证据、清理与提交

- 截图、布局、构建日志、HAP 都放仓库外 `D:/my_projects/xbbxz/preview/<主题>/`；仓库内只允许 `.tmp*`（已被 `.gitignore` 忽略）。
- 不提交 HAP/APP、日志、截图、`*.p12`、`*.cer`、`*.p7b`、`*.csr`。
- 提交前：

```bash
npm test
npm run plans:lint
git diff --check
git status --short
```

- 只暂存本次相关文件；仓库里可能有别人正在改的 `entry/src/main/ets/**`，不要一起提交。
- 提交信息用 emoji + 中文简述（如 `🛠️ 新增构建与真机验证流水线技能`）。未获授权不 `git push`。
- 验证结束、确认不再需要设备时，结束保活后台 job，释放 hdc 连接。
