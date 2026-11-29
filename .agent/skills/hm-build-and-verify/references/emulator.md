# 本地模拟器（DevEco Studio Local Emulator）验证通道

> **当前状态（2026-11-29 23:41–23:55 实测）：未打通，阻塞在三个安装前置条件上，本机没有 DevEco Studio，也没有任何模拟器镜像/AVD。**
> 本文把「已经在本机验证过的事实」和「来自官方文档、尚未在本机复现的步骤」分开标注；标 **未实测** 的条目只能当操作指引，不能当验证结论引用。

## 1. 结论速览

| 检查项 | 结果 | 证据（本机实测） |
|---|---|---|
| DevEco Studio 是否已安装 | **否** | `C:\Program Files\Huawei\DevEco Studio`、`C:\Program Files (x86)\Huawei`、`%LOCALAPPDATA%\Huawei`、`%APPDATA%\Huawei`、`D:\DevEco Studio`、`D:\Huawei` 全部不存在；`reg query HKLM\SOFTWARE\Huawei` / `HKCU\SOFTWARE\Huawei` 无输出；`D:\` 与 `C:\Users\FPC19` 下 `*deveco*` 递归搜索无结果 |
| 命令行工具是否自带模拟器 | **否** | `tools/harmonyos-cli/5.1.0.849-windows-x64/command-line-tools/` 只有 `bin codelinter hstack hvigor ohpm sdk tool`；`find . -iname "*emulator*"` 无结果。模拟器只随 DevEco Studio 安装包分发 |
| 能否用 winget 装 | 只能装到 **3.1.0.501**（API 9 时代），不兼容本工程 | `winget show Huawei.DevEco` → 版本列表仅 `223.8617.56.36.310501 / 310500 / 212.5457.46.36.300993` |
| 本会话权限 | **非管理员**（`IsAdmin=False`，账号 `SSK\FPC`） | 见 §2 |
| Hyper-V 是否启用 | **否**（`HypervisorPresent=False`；`systeminfo` 仍打印 "Hyper-V Requirements:" 而不是 "A hypervisor has been detected"） | 见 §2 |
| 当前虚拟化驱动 | **AEHD 2.2**（Android 模拟器 Hypervisor Driver，服务 `aehd` RUNNING） | `D:\Android\Sdk\emulator\emulator.exe -accel-check` → `AEHD (version 2.2) is installed and usable.` |
| hdc | 可用，`Ver: 3.1.0e`，`install [-r|-s]` 子命令存在 | `hdc.exe -h`、`hdc.exe -v` |
| 待装 HAP | 存在，未签名，79,028,181 字节 | `entry/build/default/outputs/default/entry-default-unsigned.hap` |
| 模拟器设备 | 无，`hdc list targets` 只有真机 `192.168.3.175:33865` | 同上 |

### 三个必须先由用户解除的阻塞

1. **安装包要登录华为账号**：官网 DevEco Studio 页面点「立即下载」会弹华为账号登录 + 下载协议（[教程截图证据](https://zhuji.jb51.net/windows/8726.html)）；所有下载直链都是带签名的临时 CDN 地址，[历史版本归档页](https://developer.huawei.com/consumer/cn/deveco-studio/archive/) 里的旧链接实测已 `403 Forbidden`，无法拼出 5.x 的公开直链。
2. **装 IDE 和开 Hyper-V 都要管理员**：`Get-WindowsOptionalFeature` 在本会话直接报 `The requested operation requires elevation.`；DevEco 安装包需要管理员权限写 `Program Files`，且安装完提示重启。
3. **模拟器要求 Hyper-V 已启用并重启**：本机 `HypervisorPresent=False`，而且现在跑 Android 模拟器用的是 AEHD，Hyper-V 与 AEHD 互斥。启用 Hyper-V 需要管理员 + 重启，属于「必须先问用户」的操作（见 §10）。

## 2. 本机前置条件实测

```
Windows 11 专业版  10.0.26200（x64）
CPU     Intel Xeon E5-2666 v3 @ 2.90GHz，10 核 / 20 线程
        VM Monitor Mode Extensions: Yes
        Virtualization Enabled In Firmware: Yes
        Second Level Address Translation: Yes
        Data Execution Prevention Available: Yes
内存    17,081,294,848 B ≈ 15.9 GiB
磁盘    C: 476G 总 / 132G 可用；D: 437G 总 / 167G 可用
会话    非管理员（IsAdmin=False）、HypervisorPresent=False
```

结论：**CPU 与固件满足 Hyper-V 要求，硬件不是瓶颈；缺的是「启用 Hyper-V + 重启」这一动作。** 另外 `AGENTS.md` 第 59 行记录的 WSL 报 `HCS_E_HYPERVISOR_NOT_INSTALLED` 也是同一根因，启用 Hyper-V 后应一并消失（未实测）。

## 3. DevEco Studio（版本与安装）

**版本要求**：工程 `build-profile.json5` 是 `compileSdkVersion: "5.1.0(18)"`、`target/compatibleSdkVersion: "5.0.0(12)"`，所以需要 **DevEco Studio 5.1.0 Release（自带 HarmonyOS SDK API 18，可创建 API 12 的 HarmonyOS NEXT 模拟器）**。3.x 只能做 API 9 Stage，跑不了本工程。

**下载（需登录，未实测本机）**：

1. 打开 <https://developer.huawei.com/consumer/cn/deveco-studio/> →「立即下载」→ 选 Windows 版。
2. 登录华为账号并勾选下载协议，浏览器得到 `devecostudio-windows-<version>.zip`（约 1.1–1.6 GB）。
3. 官方压缩包要用 7-Zip 解压（WinRAR 可能报「压缩文件损坏」，教程实测）；解压后是 `deveco-studio-*.exe` 安装器。

**安装（需管理员）**：

```powershell
# 管理员 PowerShell
& "D:\下载目录\deveco-studio-5.1.0.xxx.exe"
# 安装路径建议保持默认 C:\Program Files\Huawei\DevEco Studio
# 装完按提示重启
```

装好后预期目录（未实测，供后续校验）：

```
C:\Program Files\Huawei\DevEco Studio\bin\devecostudio64.exe
C:\Program Files\Huawei\DevEco Studio\tools\emulator\        # 模拟器主体（QEMU 定制版）
%LOCALAPPDATA%\Huawei\Emulator\                             # 镜像与 AVD 数据（预期）
```

**校验命令**（装完后先跑这三条，确认版本与模拟器文件到位）：

```bash
ls "/c/Program Files/Huawei/DevEco Studio/bin/"
cat "/c/Program Files/Huawei/DevEco Studio/product-info.json" 2>/dev/null | head -20
ls "/c/Program Files/Huawei/DevEco Studio/tools/emulator/" 2>/dev/null
```

## 4. 模拟器镜像

- 入口：DevEco Studio 右上角 **Device Manager**（或 `Tools → Device Manager`）→ **Local Emulator** 标签。
- 首次进入要同意协议；选设备类型（Phone / Tablet / 2in1）与系统版本，点下载会**再次要求登录华为账号**并同意镜像许可（华为 FAQ 有「先下载系统镜像」的说明：<https://developer.huawei.com/consumer/cn/forum/topic/0210155953714988199>）。
- 镜像体积：**每个约 2 GB**，装完一套（镜像 + 组件）建议预留 **10 GB**（未实测具体数值，来自教程与官方描述）。
- 目标镜像：**HarmonyOS NEXT / API 12（5.0.0）Phone**，与工程 `compatibleSdkVersion 5.0.0(12)` 对齐。

## 5. AVD 创建与启动

1. Device Manager → Local Emulator → `+ New Emulator` → 选 Phone + API 12 镜像 → 命名（建议 `xbbxz_api12_phone`）→ 设置内存（建议 4096 MB）与存储（建议 8192 MB）→ Finish。
2. 点行尾 ▶ 启动；首次冷启动 **1–3 分钟**，日志出现 `Boot completed` 才算起来。
3. 启动后 AVD 列表会显示运行中，DevEco 会自动执行一次 hdc 连接。

**命令行启动（未实测，路径按 5.1 猜测，务必以实际安装目录为准）**：

```bash
"/c/Program Files/Huawei/DevEco Studio/tools/emulator/emulator.exe" -avd xbbxz_api12_phone
```

> 不同小版本的模拟器可执行文件名与参数会变（`emulator.exe` / `Emulator.exe`，是否需要 `-hdc-port`）。**首次必须先用 Device Manager 图形界面成功启动一次**，再从任务管理器/日志里抄真实命令行，不要照抄上面的路径当结论。

## 6. hdc 连接方式

- 模拟器把 hdc 暴露在**本机 TCP 端口**上，`hdc list targets` 会多出一个 `127.0.0.1:<port>` 形态的 connect key（部分版本显示 `emulator-xxxx`）。
- 如果列表里没有，手动连：`hdc tconn 127.0.0.1:<port>`，端口从 DevEco 的 Device Manager 或模拟器日志里读。
- 连通判据与真机一致：

```bash
HDC="D:/my_projects/xbbxz/tools/harmonyos-cli/5.1.0.849-windows-x64/command-line-tools/sdk/default/openharmony/toolchains/hdc.exe"
"$HDC" list targets
"$HDC" -t <emulator-key> shell "echo ok"    # 期望输出 ok
"$HDC" -t <emulator-key> shell "param get const.product.model"
```

注意：真机与模拟器同时在列表里时，**所有命令都要带 `-t <key>`**，否则会串到真机。不要对真机执行 install/uninstall/清数据。

## 7. 未签名 HAP 能否直接安装

现状：`build-profile.json5` 的 `signingConfigs` 为空，产物是 `entry-default-unsigned.hap`（79,028,181 B）。

- **不保证能直接装**。模拟器镜像同样是 HarmonyOS NEXT 正式镜像，默认校验签名；真机上未签名/自签包实测报 `9568257 fail to verify pkcs7 file`（见 `AGENTS.md` 第 51 行），模拟器大概率同样拒绝（**未实测**）。
- 先试最简单的，失败再换路：

```bash
"$HDC" -t <emulator-key> install -r "D:/my_projects/xbbxz/hm-xbbxz/entry/build/default/outputs/default/entry-default-unsigned.hap"
```

- 失败后走 **DevEco 自动签名**（需要登录华为账号）：
  `File → Project Structure → Project → Signing Configs → 勾选 Automatically generate signature`，然后 `Build → Build Hap(s)`。
  这会**改写工程 `build-profile.json5`（signingConfigs）并生成 `*.p12 / *.cer / *.p7b`**，属于对仓库文件的修改 —— agent 不得擅自执行，必须先向用户确认；证书产物建议放仓库外 `preview/device-signing/`。
- 拿到签名后的 HAP 再 `hdc install -r <signed.hap>`，或直接 `Run` 让 DevEco 安装。
- 装成功判据（不能只看退出码）：`hdc shell bm dump -n com.sskwh.roosterdefense` 的 `installTime` 更新，或 `aa start` 后进程存活并在前台。

## 8. 截图与点击自动化

与真机命令完全相同，只是 connect key 换成模拟器：

```bash
KEY=127.0.0.1:<port>
"$HDC" -t $KEY shell "aa force-stop com.sskwh.roosterdefense"
"$HDC" -t $KEY shell "aa start -b com.sskwh.roosterdefense -a EntryAbility"
sleep 5
"$HDC" -t $KEY shell "snapshot_display -f /data/local/tmp/e.jpeg"
"$HDC" -t $KEY file recv /data/local/tmp/e.jpeg "D:/my_projects/xbbxz/preview/emulator/2026-11-29-emulator-main.jpg"
"$HDC" -t $KEY shell "uitest dumpLayout -p /data/local/tmp/layout.json"
"$HDC" -t $KEY file recv /data/local/tmp/layout.json "D:/my_projects/xbbxz/preview/emulator/2026-11-29-emulator-layout.json"
```

- **Git Bash 会把 `file recv` 的本地路径改写成 MSYS 路径**（`C:\...` 变成 `/c/...`），用 PowerShell 执行或写相对路径；`scripts/verify-offline.mjs` 里的 `hdcLocalPath()` 已经处理过这一点。
- 截图必须**用 `read_image` 亲眼确认**画面是主界面：顶栏「世界/科技/更多/攻略」，底栏「炮塔 / 攻击x2 / LV.1 / 收益x2 / 商店」。只拿到文件不算通过。
- 点击：`uitest uiInput click <x> <y> 0` 或 `uiinput click`。**不要写死坐标** —— 模拟器默认分辨率与真机 1260×2844 不同；`verify-offline.mjs` 的 `clickText()` 是按布局文本找 bounds 再点，天然分辨率无关，应优先复用它。

## 9. 已知坑

| 坑 | 说明 / 处理 |
|---|---|
| 下载要华为账号 | 官网、镜像下载、自动签名三处都要登录；无账号就到此为止，不要让 agent 猜直链 |
| 安装要管理员 + 重启 | DevEco 安装器写 `Program Files`，装完提示重启；本会话 `IsAdmin=False` |
| Hyper-V 必须开启 | 未开启时 DevEco 弹「未开启 Hyper-V」；开启路径：`控制面板 → 程序 → 启用或关闭 Windows 功能 → Hyper-V` 全勾选 → 重启 |
| Hyper-V 与 AEHD 互斥 | 本机 Android 模拟器现在用 AEHD 2.2；开 Hyper-V 后 AEHD 失效，Android 模拟器需改走 WHPX（`emulator -accel-check` 会显示 WHPX），**同时 WSL2 也才能启动**。这会改变现有 Android 模拟器的工作方式，需用户拍板 |
| 首次启动慢 | 冷启动 1–3 分钟，别在 30 秒内判定失败；看日志里的 `Boot completed` |
| 内存 | 每台 AVD 4 GB 起步；宿主 16 GB 只建议同时跑一台模拟器（此时不要再开 Android 模拟器） |
| 显卡加速 | 本机 AMD RX 580；模拟器走 Hyper-V 的 GPU 直通，驱动过旧会黑屏/花屏，必要时升级显卡驱动 |
| 镜像下载体积 | 每个约 2 GB，装完整套留 10 GB；C 盘剩 132 GB 够用 |
| 端口 | 模拟器 hdc 走 127.0.0.1 的动态端口，不是 5555；端口冲突时重启模拟器会换端口，需重新 `hdc tconn` |
| 与真机串台 | 列表里同时有真机时，所有 hdc 命令必须 `-t`；安装/清数据绝不能落到真机 |
| 签名篡改 | 自动签名会改 `build-profile.json5`，属于仓库改动，必须先经用户同意 |

## 10. 解除阻塞的操作清单（**需要用户手动/授权**）

按顺序做，做完任一步都可以让 agent 接着往下跑：

1. **（必须）登录华为账号下载 DevEco Studio 5.1.0 Windows 包**：<https://developer.huawei.com/consumer/cn/deveco-studio/>。装到默认路径，装完重启。
2. **（必须，二选一，推荐 A）**
   - A. 启用 Hyper-V 并重启（会改变 Android 模拟器/WSL 的虚拟化方式，见 §9）：
     ```powershell
     # 管理员 PowerShell
     dism /online /enable-feature /featurename:Microsoft-Hyper-V-All /all /norestart
     dism /online /enable-feature /featurename:HypervisorPlatform /all /norestart
     # 然后重启
     ```
   - B. 暂时不启用 Hyper-V：则本地模拟器**无法运行**，只能继续用真机 + 下面的 Previewer 兜底（§12）。
3. **（必须）登录华为账号下载一套 API 12 Phone 镜像**并创建 AVD（§4/§5）。
4. **（可选）** 决定是否允许 DevEco 自动签名改 `build-profile.json5`；允许的话 agent 才能装未签名包。

> 只要第 1、2、3 步没完成，本文档里「启动模拟器 / hdc 看到模拟器 / 截图」都**没有**在本机发生过，不能据此声称模拟器可用。

## 11. 与现有脚本的关系（未改代码，仅建议）

`scripts/verify-offline.mjs` 已经支持 `--target=<connect-key>`，并对模拟器友好：

- 安装走 `hdc install -r`（`verify-offline.mjs:239`），装不上会抛错，不会静默；
- 截图/布局走 `snapshot_display` + `uitest dumpLayout`（`:305-310`），与设备类型无关；
- 点击是 `clickText()` 按布局文本定位（`:326-351`），不依赖 1260×2844。

因此模拟器跑通后**不需要改脚本**，直接：

```bash
npm run verify:device -- --target=<emulator-connect-key>
# 已用 DevEco 装好包时：
npm run verify:device -- --target=<emulator-connect-key> --skip-install
```

唯一建议（未实施）：在脚本里对 connect key 形如 `127.0.0.1:*` 的设备打印一行「这是本地模拟器」的提示，避免和真机 `192.168.3.175:33865` 混淆 —— 这只是易用性，不是功能缺口。

## 12. 备选：DevEco Previewer（未验证）

命令行工具里带了 ArkUI 预览器二进制：

```
tools/harmonyos-cli/5.1.0.849-windows-x64/command-line-tools/sdk/default/openharmony/previewer/common/bin/Previewer.exe
```

实测直接跑会报 `No app path specified.` / `Start args is invalid.`，说明它需要 hvigor 先产出 preview 构建（`.preview` 中间产物）并传入 `-j <appPath>` 等参数，DevEco 图形界面会代劳。**本次没有尝试打通**：它只能预览单个页面的 ArkUI 渲染，跑不了完整应用逻辑与战斗流程，不能替代模拟器做端到端验证。仅作为「没有设备、也不想开 Hyper-V」时的降级手段记录在此。

## 13. 复现检查命令

```bash
# 1) DevEco 是否在
for p in "/c/Program Files/Huawei/DevEco Studio" "/d/Program Files/Huawei/DevEco Studio"; do [ -e "$p" ] && echo "FOUND $p"; done
reg query "HKLM\SOFTWARE\Huawei" /s | head

# 2) 虚拟化状态
powershell -NoProfile -Command "(Get-CimInstance Win32_ComputerSystem).HypervisorPresent"
sc query aehd | head -5

# 3) 模拟器设备是否在 hdc 列表里
HDC="D:/my_projects/xbbxz/tools/harmonyos-cli/5.1.0.849-windows-x64/command-line-tools/sdk/default/openharmony/toolchains/hdc.exe"
"$HDC" list targets
```
