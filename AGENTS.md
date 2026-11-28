# 项目协作约定

## 目标与基准

- 将《小兵别嚣张》复刻为 HarmonyOS NEXT 5.x/6.x 纯血鸿蒙离线应用。
- 最终视觉与玩法基准是 `D:\my_projects\xbbxz\小兵别嚣张.apk`（`com.tapenjoy.minigame.atower`，2.22.29）。旧 XAPK 只作差异参考。
- Android 实名认证、登录、广告、支付、联网更新和排行榜不复刻；应用启动后直接进入本地游戏主流程。
- 不安装、不启动 Android APK 或 Android 模拟器，只允许静态分析。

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
- 地图几何在 `entry/src/main/ets/game/content.ts`，单位渲染在 `renderer.ets`，交互与布局在 `BattleView.ets`。
- 新增玩法必须同时补充 `test/*.test.ts` 回归测试。

## 验证与构建

```bash
npx --yes tsx --test test/*.test.ts
git diff --check
```

- 推送到 `main` 触发 `.github/workflows/build.yml`。使用提交的完整 SHA 查询 run，不猜短 SHA。
- CI 固定 HarmonyOS CLI `5.1.0.840`、JDK 17，生成未签名 HAP/APP 和构建日志。
- 将公开 run 元数据归档到仓库外 `D:\my_projects\xbbxz\preview\run-<id>`。
- GitHub artifact 下载若要求登录，明确说明限制，不绕过认证。
- 实机或模拟器视觉验证优先；无法验证时明确说明，不能把编译通过说成视觉一致。

## 复用技能

执行 APK 静态分析、资源恢复、玩法校准或 CI 验证前，先使用项目技能 `/xbbxz-offline-port`。技能位于 `.qoder/skills/xbbxz-offline-port/`。
