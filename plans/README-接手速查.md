# 接手速查（START HERE）

**任务**：把《小兵别嚣张》复刻成鸿蒙应用。**当前阶段**：战斗界面 + 结算界面按原版重做（用户判定"完全谈不上复刻"）。

## 必读顺序

1. `plans/战斗与结算界面复刻计划.md` ← **主文档**，含原版所有 Rect 数值、差距清单 D1–D10、优先级计划 P0–P4
2. `hm-xbbxz/AGENTS.md` ← 硬性约束
3. `hm-xbbxz/.qoder/skills/xbbxz-offline-port/references/project-facts.md` ← 已证实的数值公式（别改）

> 本文档位于 git 仓库 `hm-xbbxz/plans/` 内，仓库外的 `D:/my_projects/xbbxz/plans/` 有一份同内容副本。
> 两者同步更新，以仓库内为准。

## 立刻要做的第一件事

**P0：重做结算界面**。当前结算有星星/奖励/下一关按钮，原版**全部没有** —— 原版是纯动画覆盖层（`hint_pass_*` / `hint_fail_*`），通关 1.3833s 后自动进下一关，失败 1.0333s 后 2s 自动重开。

原版图已在仓库：`hm-xbbxz/entry/src/main/resources/rawfile/game_assets/ui/ui/window/level/`
精确坐标见主文档 §3.7 / §3.8。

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
npm test                                     # 70 项回归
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

## 当前未提交的改动

- `.qoder/skills/xbbxz-offline-port/scripts/hokit-upload.mjs`：超时 120s→300s
- `scripts/verify-offline.mjs`：`startApp` 加 force-stop；点击改为按布局树文本反查

接手后建议先 `git status` 确认，再决定是否先提交这两项。
