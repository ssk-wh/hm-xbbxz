---
name: xbbxz-offline-port
description: 将小兵别嚣张新版 APK 静态复刻为 HarmonyOS NEXT 离线 ArkTS 应用。用于核对 Android 原版界面与玩法、恢复 Unity/SLua 配置和资源、实现地图与战斗、运行回归测试、本地或 CI 构建、通过 Hokit 上传签名安装及真机验证；不安装 Android 应用，不复刻实名认证或联网逻辑。
---

# 小兵别嚣张离线鸿蒙复刻

## 适用场景

- 对照 Android APK 修正启动、主菜单、关卡、战斗或结算界面。
- 从 Unity AssetBundle、SLua 和 `prop_*` 表恢复原版数据、地图、图片或音频。
- 修改 ArkTS 战斗引擎并验证离线玩法。
- 查询 HarmonyOS CI 构建、读取 ArkTS 诊断和归档公开产物元数据。
- 构建 HAP、执行离线产物校验、通过 Hokit 上传签名安装，或用 HDC 做真机冒烟验证。

## 硬性边界

- 最终基准为 `D:\my_projects\xbbxz\小兵别嚣张.apk`，版本 2.22.29；旧 XAPK 仅参考。
- 只做静态分析。不安装、不启动 Android APK 或 Android 模拟器。
- 不复刻实名认证、登录、广告、支付、联网更新或远端排行榜；鸿蒙应用不申请网络权限。
- 原版 UI 优先使用提取的真实资源，不用 AI 生成图替代品牌、地图或角色素材。
- 临时文件放 `.tmp*` 或仓库外 `preview`；凭据、签名材料、日志、HAP/APP 不提交。

## 标准流程

1. 明确当前要对齐的 Android 屏幕或玩法，先找 Lua、Prefab、Sprite/Texture 和配置证据，再改 ArkTS。
2. 区分“已证实原值”“等比例换算”和“暂定回退”；不要把暂定值写成原版事实。
3. 修改生成数据时先改 `.tmp` 生成器，再重新生成 `entry/src/main/ets/game/originalData.ts`，核对数量与差异。
4. 玩法改动补充 `test/*.test.ts`；资源改动检查所有 `rawfile` 引用是否存在。
5. 运行 `npm test` 和 `git diff --check`；构建产物时运行 `npm run verify:offline`，有真机时按“Hokit 安装”或“真机验证”流程执行。
6. 通过验证的可交付步骤立即提交；不要推送，除非用户明确要求。
7. 推送到 `main` 后用提交完整 SHA 查询 CI；失败时读取真实 ArkTS 诊断，不用猜测绕过错误。
8. 构建成功后归档公开 run 元数据；artifact 需要登录时说明限制，不绕过认证。

## 构建与验证

- `npm ci` 准备 `tsx` 与 `adm-zip`；离线恢复使用 `npm ci --offline`。
- `npm run verify:offline` 执行全部回归测试、Windows HAP 构建、引导资源与 40 套炮塔清单检查、无 INTERNET 权限检查，报告写入仓库外 `..\preview\offline-verify\<时间戳>`。
- 单独构建运行 `powershell -NoProfile -ExecutionPolicy Bypass -File .\build-local.ps1 -Task hap`；APP 使用 `-Task app`。
- HAP 输出为 `entry\build\default\outputs\default\entry-default-unsigned.hap`；日志放 `..\preview\local-build\logs`。
- 离线验证只证明测试、构建和包结构，不证明真机功能或视觉一致。

## Hokit 上传与安装

0. **Hokit 没开时先用 HDC 自己拉起**（无需用户碰手机）：`hdc tconn <IP:port>` → `hdc -t <key> shell "aa start -a EntryAbility -b com.hokit.app"` → `curl http://<手机IP>:53318` 返回 200 即就绪。只给 `-b` 不带 `-a EntryAbility` 会报 `10103101 implicit launch`；`hdc connect` 不是合法命令，无线连接用 `tconn`。详见 `references/verification.md` §4.1.1。
1. 强制停止并重开 Hokit，选择设备，点右上角“连接”，选择“最近连接”，再点“连接并保存”。
2. 进入“传输 → WebTransfer”并开启服务，记录 `http://<手机IP>:53318` 之类的地址。
3. 为每次构建使用唯一文件名，运行：

```bash
node .qoder/skills/xbbxz-offline-port/scripts/hokit-upload.mjs --hokit=http://<手机IP>:53318 --name=xbbxz-<用途>-<YYYYMMDD>.hap
```

4. 脚本按 5 MiB 分块上传到 `/uploads`，核对大小后移动到 `/phone/<文件名>`（下载目录）；上传区或下载目录有同名文件时拒绝覆盖。可用 `--hap=<路径>` 指定其他 HAP。
5. 再次强制停止并重开 Hokit，重新选择设备、连接最近设备并保存。
6. 进入“签名”，选择文件，在下载目录选择该 HAP，点击“执行”，确认目标设备安装成功。
7. 直接安装报 `9568257 fail to verify pkcs7 file` 时使用此流程，不绕过签名信任。安装后不用不同签名重复覆盖。

## 真机验证

- 无线连接使用 `hdc tconn <IP:port>`；多设备追加 `--target=<connect-key>`。
- **Git Bash 下 `hdc file recv` 会错误转换本地路径**，拉截图必须用 PowerShell 执行（详见 `references/verification.md` §6）。
- Hokit 安装后运行 `npm run verify:device -- --skip-install --target=<connect-key>`，跳过 HDC 安装并验证现有应用。
- 脚本启动 `EntryAbility`，抓取 JPEG 截图与布局，检查引导、准备页、开始战斗及重启后引导持久化。
- 安装退出码为 0 仍须检查错误与 `AppMod finish`；API 26 截图使用 `.jpeg`；点击使用 `uitest uiInput click <x> <y> <displayId>`。
- 出现外来 UITest daemon、`29201 operation not permitted` 或 `Touch test result is empty` 时，先停止对应测试会话；不得把截图/布局通过误判为点击成功，也不得据此断言应用导航失败。
- 无设备、签名不受信任或输入注入被阻断时，明确说明验证范围，不能声称功能或视觉验证通过。

## 实现约束

- Stage Model、API 12；Canvas 使用实际像素尺寸，不直接传 ArkUI `Length`。
- 使用标准定时器驱动战斗帧循环；当前编译环境不依赖全局 `requestAnimationFrame`。
- `@Entry` 页面根节点使用单个容器组件；横向列表使用 `Scroll()`。
- 存档用 preferences，资源用 `resourceManager`，音效用本地 AudioKit/MediaKit。
- 炮塔 AF 间隔为 `AF * 0.05` 秒；射程先乘 `0.1`，再乘 `225 / 56`；英雄攻击间隔优先用 `AtkDelay`。
- 地图按敌人 `lineType` 选择陆路、空中或分支路线；保留原表视口外坐标，不擅自修正。
- 战斗英雄图集只加载当前英雄；普通开火不强制 `attack`，主动技能成功才切换，普通关卡失败不映射 `fall`。
- Unity bundle 含多个英雄时，必须按当前 Animator 的子树选 SkinnedMeshRenderer；取第一个渲染器会串骨架、贴图和动画路径。

## CI 元数据脚本

在仓库根目录运行：

```bash
node .qoder/skills/xbbxz-offline-port/scripts/ci-run.mjs ssk-wh/hm-xbbxz "$(git rev-parse HEAD)"
```

可选第三个参数指定预览目录；默认是仓库同级的 `preview`。脚本只访问公开 GitHub API，写出 `run-<id>/run.json`，构建完成时补写 `artifacts.json`，不下载需要登录的 artifact。

## 项目参考

- 文件地图、已恢复公式、资源生成方式和 CI 细节：`references/project-facts.md`。
- 完整构建、验证、Hokit 上传签名安装与故障判定命令：`references/verification.md`。
- `scripts/hokit-upload.mjs` 只操作用户指定的 Hokit WebTransfer，不签名、不安装、不覆盖同名文件；由 `test/hokit-upload.test.ts` 使用本地 HTTP 服务验证分块、移动和防覆盖行为。
