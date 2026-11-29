# 接手速查（START HERE）

**任务**：把《小兵别嚣张》复刻成鸿蒙应用。**当前阶段**：P0–P4 已全部落地（2026-11-29），**等待真机截图对比验证**。

## 必读顺序

1. `plans/战斗与结算界面复刻计划.md` ← **主文档**，含原版所有 Rect 数值、差距清单 D1–D10、优先级计划 P0–P4
2. `hm-xbbxz/AGENTS.md` ← 硬性约束
3. `hm-xbbxz/.qoder/skills/xbbxz-offline-port/references/project-facts.md` ← 已证实的数值公式（别改）

> 本文档位于 git 仓库 `hm-xbbxz/plans/` 内，仓库外的 `D:/my_projects/xbbxz/plans/` 有一份同内容副本。
> 两者同步更新，以仓库内为准。

## 立刻要做的第一件事

**真机截图对比验证**（用户暂时无真机，2026-11-29）。代码层面 P0 结算 / P1 HUD / P2 地图 / P3 浮动层 / P4 弹窗预警都已实现，`npm test` 93/93 且 `assembleHap` 成功；但按铁律"编译通过 ≠ 视觉一致"，必须实机截图逐屏对比原版才算还原。

手机恢复无线调试后：
1. Hokit WebTransfer 上传最新 HAP 并在手机端签名安装
2. 进战斗页截 4 张：顶栏 + 地图/底栏、炮塔图鉴、敌人预警、Boss 关预警
3. 通关 / 失败各截一段动画，对比 `preview/result-check/pass.png` / `fail.png`
4. 差异记回主文档 §4，继续微调

> 注意：Boss 横幅的城墙翼位置、敌人预警 Bar 滑入终点是**按对称近似**的，真机优先校准这两处。

## 环境

> 本文档内的路径以仓库 `D:/my_projects/xbbxz/hm-xbbxz` 为当前目录。仓库外路径已注明前缀。

| 项 | 值 |
|---|---|
| 仓库（cwd） | `D:/my_projects/xbbxz/hm-xbbxz`（git，main 分支） |
| 真机 | HBN-AL00，`192.168.3.175:33865`（hdc 无线） |
| Hokit WebTransfer | `http://192.168.3.175:53318` |
| hdc | `D:/my_projects/xbbxz/tools/harmonyos-cli/5.1.0.849-windows-x64/command-line-tools/sdk/default/openharmony/toolchains/hdc.exe` |
| 设备参数 | 1260×2844，density 3，`uiFactor = 1.68` |
| 设计分辨率 | 750×1334，左下角原点 |
| 基准 APK | `D:/my_projects/xbbxz/小兵别嚣张.apk`（2.22.29） |

## 常用命令

```bash
cd D:/my_projects/xbbxz/hm-xbbxz
npm test                                     # 93 项回归
npm run verify:offline -- --out=../preview/offline-verify/<ts>   # 构建+包校验
npm run verify:device -- --skip-install --target=192.168.3.175:33865 --out=../preview/<名称>
```

## 铁律

- 安装**必须**走 Hokit 签名（社区证书链直装报 `9568257 fail to verify pkcs7 file`）
  → `node .qoder/skills/xbbxz-offline-port/scripts/hokit-upload.mjs --hokit=http://192.168.3.175:53318 --name=<唯一名>.hap`
  → 手机上手动：重开 Hokit → 连接并保存 → 签名 → 选文件 → 执行
- **编译通过 ≠ 视觉一致**，必须实机截图对比后才敢说"还原了"
- 原版资源优先，禁止自制素材冒充原版
- 完成一步立即提交 Git（emoji + 中文简述）
- 临时产物放 `.tmp*` 或仓库外 `preview`，**不提交** HAP/日志/签名材料

## 范围边界（用户已拍板）

**不做排行榜**（2026-11-29 明确确认）。不要为它做任何 UI、本地高分榜、存储或联网设计。
同类不实现：实名认证、登录、广告、支付、联网更新；鸿蒙端不申请 INTERNET 权限。

## 当前状态

工作区干净，最新提交 `a50fac0`。`build-local.ps1` 在 PowerShell 5.1 下会因 `java -version` 的 stderr 触发 `ErrorActionPreference=Stop` 中断；改用直接调用 `hvigorw.bat assembleHap` 并设好 `JAVA_HOME` / `DEVECO_SDK_HOME` / `DEVECO_NODE_HOME` / `HVIGOR_USER_HOME`。
