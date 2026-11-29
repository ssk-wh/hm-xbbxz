# 构建、验证与 Hokit 安装流程

适用于 `D:\my_projects\xbbxz\hm-xbbxz`。所有临时日志、截图、HAP 和分析文件放仓库外 `preview`，不提交。

## 1. 回归测试与本地构建

在仓库根目录执行：

```bash
npm ci
npm test
git diff --check
```

依赖已缓存、需要离线恢复时：

```bash
npm ci --offline
```

Windows 本地工具链位于仓库外 `..\tools`，由 `build-local.ps1` 自动选择 JDK 17、HarmonyOS CLI、Hvigor Node 和缓存目录。

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\build-local.ps1 -Task hap
powershell -NoProfile -ExecutionPolicy Bypass -File .\build-local.ps1 -Task app
```

- `-Task clean|hap|app|all` 可单独执行清理、HAP、APP 或全部步骤。
- HAP 输出：`entry\build\default\outputs\default\entry-default-unsigned.hap`。
- 构建日志：`..\preview\local-build\logs`。
- 不得把日志、HAP、APP、签名材料提交到 Git。

## 2. 离线产物验证

```bash
npm run verify:offline
```

依次执行：

1. 仓库内 `tsx` 运行全部 `test/*.test.ts`。
2. Windows 本地构建 HAP。
3. 用 `adm-zip` 检查 `ets/modules.abc`、`module.json`、首次引导资源、40 套炮塔动画清单及变体映射。
4. 确认 HAP 未申请 `ohos.permission.INTERNET`。
5. 在 `..\preview\offline-verify\<时间戳>\report.json` 写出每项结果、HAP 大小和 SHA-256。

该命令不访问网络，只证明回归测试、构建和包结构通过；不能据此声称真机功能或视觉一致。

## 3. 连接无线真机

使用 HarmonyOS SDK 自带 `hdc`：

```bash
hdc tconn <手机IP:端口>
hdc list targets
```

- 无线连接使用 `tconn`，不是 `connect`。
- 多设备时给验证命令追加 `--target=<connect-key>`。
- 可用 `--device=<hdc路径>` 指定本地 HDC。
- 手机无需互联网，但必须开启无线调试。

## 4. 用 Hokit 上传并签名安装

直接安装 OpenHarmony 社区调试签名 HAP 可能返回 `9568257 fail to verify pkcs7 file`。使用手机用户已授权的 Hokit 合法自动签名，不绕过签名信任。

### 4.1 准备 Hokit WebTransfer

1. 强制停止 Hokit，再重新打开。
2. 选择目标设备。
3. 点右上角“连接”，选择“最近连接”。
4. 点“连接并保存”。
5. 进入“传输”，选择“WebTransfer”，开启服务。
6. 记录页面显示的地址，通常形如 `http://<手机IP>:53318`。

#### 4.1.1 Hokit 没开时用 HDC 自己拉起（无需用户对手机操作）

WebTransfer 探测失败（`curl` 返回 `000`）时，多半是 Hokit 没在前台或服务未启动。可以直接用 HDC 拉起，不必让用户手动开：

```bash
HDC="D:/my_projects/xbbxz/tools/harmonyos-cli/5.1.0.849-windows-x64/command-line-tools/sdk/default/openharmony/toolchains/hdc.exe"
KEY="192.168.3.175:33865"

# 1. 确认连接（Offline 时先重连）
"$HDC" list targets -v
"$HDC" tconn "$KEY"                      # 连上后 list targets 应只剩该 key

# 2. 查包名与入口 ability
"$HDC" -t "$KEY" shell "bm dump -a" | grep -i hokit        # 得到 com.hokit.app
"$HDC" -t "$KEY" shell "bm dump -n com.hokit.app" | grep mainAbility   # EntryAbility

# 3. 启动（必须同时给 -a 和 -b，只给 -b 会报 10103101 implicit launch 失败）
"$HDC" -t "$KEY" shell "aa start -a EntryAbility -b com.hokit.app"

# 4. 探活 WebTransfer（HTTP 200 表示就绪）
curl -s -m 5 -o /dev/null -w "HTTP:%{http_code}\n" http://192.168.3.175:53318
```

> 注意：Hokit 刚拉起时 WebTransfer 服务可能还需要几秒，探活失败时稍等再试，不要反复重启应用。
> 若探活一直失败，说明用户尚未在 Hokit 内开启 WebTransfer，此时才需要用户介入。

### 4.2 上传到下载目录

为每次构建使用唯一文件名，避免覆盖手机上的旧包：

```bash
node .qoder/skills/xbbxz-offline-port/scripts/hokit-upload.mjs --hokit=http://<手机IP>:53318 --name=xbbxz-<用途>-<YYYYMMDD>.hap
```

默认上传 `entry\build\default\outputs\default\entry-default-unsigned.hap`，也可用 `--hap=<路径>` 指定。

脚本会：

- 按 Hokit WebTransfer 的 5 MiB 分块上传到 `/uploads`。
- 核对上传文件大小。
- 用 `/api/mv` 移动到 `/phone/<文件名>`，即手机文件管理器的下载目录。
- 再次核对大小并输出结果。
- 上传区或下载目录已有同名文件时直接失败，不覆盖。

脚本不签名、不安装，也不操作 Hokit 界面。

### 4.3 在手机执行签名安装

1. 再次强制停止 Hokit，然后重新打开。
2. 选择设备，点右上角“连接”，选择“最近连接”。
3. 点“连接并保存”。
4. 进入“签名”页。
5. 点“选择文件”，在下载目录选择刚上传的 HAP。
6. 点“执行”。
7. 确认 Hokit 显示目标设备安装成功；失败时读取具体错误，不把退出码或界面跳转当作安装成功。

## 5. 验证 Hokit 已安装的应用

Hokit 签名后不要再用不同签名直接覆盖安装。运行：

```bash
npm run verify:device -- --skip-install --target=<connect-key>
```

该命令仍会执行回归测试、本地构建和 HAP 结构校验，但跳过 HDC 安装，直接验证手机现有应用：

- 用 `aa start -b com.sskwh.roosterdefense -a EntryAbility` 启动。
- 抓取 JPEG 截图和 accessibility 布局。
- 点击首次引导、出战和开始战斗。
- 检查准备页、运行态及重启后引导不重复。
- 报告和截图写入仓库外 `..\preview\offline-verify\<时间戳>`。

不想重新构建时可直接调用：

```bash
node scripts/verify-offline.mjs --device --skip-install --target=<connect-key>
```

## 6. 真机故障判定

- HDC 安装退出码为 0 仍须检查错误输出和 `AppMod finish`。
- API 26 的 `snapshot_display` 使用 `.jpeg`；脚本按 JPEG 尺寸换算 `750×1334` 逻辑画布坐标，并计算上下留白。
- **Git Bash 下 `hdc file recv` 的本地路径会被错误转换**（把 `/data/local/tmp/x.jpeg` 拼到 Git 安装目录下，报 `Error opening file`）。拉截图用 PowerShell 工具执行：

```powershell
$hdc = "D:\my_projects\xbbxz\tools\harmonyos-cli\5.1.0.849-windows-x64\command-line-tools\sdk\default\openharmony\toolchains\hdc.exe"
& $hdc -t 192.168.3.175:33865 shell "snapshot_display -f /data/local/tmp/shot.jpeg"
& $hdc -t 192.168.3.175:33865 file recv /data/local/tmp/shot.jpeg "D:\my_projects\xbbxz\preview\result-check\shot.jpeg"
```

  截屏本身用哪个 shell 都行，只有 `file recv` 必须走 PowerShell。
- 点击命令是 `uitest uiInput click <x> <y> <displayId>`，不是 `uitest input click`。
- 脚本拒绝接管其他应用的 UITest daemon，只清理绑定 `com.sskwh.roosterdefense` 的 daemon，且失败时也会清理。
- 出现 `29201 operation not permitted`、`RET_ERR_CONNECTION_EXIST` 或 `Touch test result is empty` 时，说明设备输入注入链路异常；先停止对应测试会话，不得把截图或布局存在误判为点击成功，也不得据此断言应用导航有 bug。
- `hdc file send` 写入公共存储出现权限拒绝时，使用 Hokit WebTransfer，不修改系统权限。
- 真机交互被阻断时，明确记录“安装/布局已验证，功能交互未验证”。编译、静态测试和布局截图都不能替代实际视觉与玩法验证。

## 7. CI 构建与公开元数据

- 推送 `main` 触发 `.github/workflows/build.yml`；只有用户明确要求时才推送。
- CI 固定 HarmonyOS CLI `5.1.0.840`、JDK 17、Node.js 22，执行依赖安装、回归测试、HAP 结构校验和未签名 HAP/APP 构建。
- 用提交完整 SHA 查询 run，不猜短 SHA：

```bash
node .qoder/skills/xbbxz-offline-port/scripts/ci-run.mjs ssk-wh/hm-xbbxz "$(git rev-parse HEAD)"
```

- 脚本只访问公开 GitHub API，把公开 run 元数据写到仓库外 `preview/run-<id>`。
- artifact 需要登录时说明限制，不绕过 GitHub 认证。

## 8. 提交边界

- 每个通过验证的可交付步骤立即提交，提交信息使用 emoji + 中文简述。
- 提交前检查 `git status`、`git diff --check` 和暂存内容。
- 不提交凭据、令牌、`*.p12`、`*.cer`、`*.csr`、日志、截图、HAP/APP 或临时分析输出。
- 不卸载 Hokit 已安装应用，不重启手机，不修改系统级安全设置。
