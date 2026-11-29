---
name: xbbxz-offline-port
description: 将小兵别嚣张新版 APK 静态复刻为 HarmonyOS NEXT 离线 ArkTS 应用。用于核对 Android 原版界面与玩法、恢复 Unity/SLua 配置和资源、实现地图与战斗、运行回归测试、查询 GitHub Actions 构建及归档预览元数据；不安装 Android 应用，不复刻实名认证或联网逻辑。
---

# 小兵别嚣张离线鸿蒙复刻

## 适用场景

- 对照 Android APK 修正启动、主菜单、关卡、战斗或结算界面。
- 从 Unity AssetBundle、SLua 和 `prop_*` 表恢复原版数据、地图、图片或音频。
- 修改 ArkTS 战斗引擎并验证离线玩法。
- 查询 HarmonyOS CI 构建、读取 ArkTS 诊断和归档公开产物元数据。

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
5. 运行 `npm test` 和 `git diff --check`；需要验证产物时运行 `npm run verify:offline`，有 USB 或无线真机时运行 `npm run verify:device`。无线设备先执行 `hdc tconn <IP:port>`；仅安装手机信任的合法 HarmonyOS 签名 HAP，检查安装输出而不能只信任退出码。Hokit 可自动签名安装：WebTransfer 上传 HAP 并移动到 `/phone`，重开 Hokit 后连接最近设备并保存，再从签名页选择下载目录中的 HAP 执行；随后用 `--skip-install` 验证已安装应用。若 `uitest` 被其他应用占用或报 `29201`，先停止对应测试会话；不得把注入失败误判为应用点击故障。通过后按步骤立即提交。
6. 推送后用完整 SHA 查询 CI；失败时读取真实 ArkTS 诊断，不用猜测绕过错误。
7. 构建成功后归档公开 run 元数据；artifact 需要登录时说明限制，不绕过认证。
8. 离线验证脚本使用仓库内 `tsx`/`adm-zip`，不请求网络；`verify:offline` 只证明测试、构建和 HAP 结构，`verify:device` 才执行安装、点击、JPEG 截图和引导持久化检查。启动 Ability 使用 `EntryAbility`；无设备或签名不受信任时不得声称功能或视觉验证通过。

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

需要文件地图、已恢复公式、资源生成方式和 CI 细节时，读取 `references/project-facts.md`。
