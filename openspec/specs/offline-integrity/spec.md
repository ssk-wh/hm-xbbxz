# 离线资源校验 Specification

> 创建日期：2026-11-29
> 能力目录：`openspec/specs/offline-integrity/`
> 实现依据：`scripts/verify-offline.mjs`、`package.json`、`entry/src/main/module.json5`、`entry/src/main/ets/game/storage.ets`、`test/*.test.ts`

## Purpose

用可重复的校验证明应用「不联网、资源齐全、存档在本地、包结构正确」，并区分「测试/构建通过」与「真机视觉一致」两种结论，防止把编译通过说成复刻完成。

## 实现状态（2026-11-29）

**机制已实现，最近一次全量校验需在提交前复跑。**

- 已实现：`npm test` 运行 `test/*.test.ts` 全部回归（2026-11-29 记录为 104 项全绿）；`npm run verify:offline` 执行测试、Windows 本地 HAP 构建、HAP ZIP 结构校验，报告写入仓库外 `../preview/offline-verify/<时间戳>`；`npm run verify:device` 额外做安装、启动、截图，并验证重启直接回主菜单。
- 已实现（包校验）：HAP 必须包含 3 个引导资源（`guide/bubble1.png`、`guide/cricleshine.png`、`guide/finger.png`）、1 个炮塔动画清单示例、共 40 个炮塔动画 JSON；出现 `ohos.permission.INTERNET` 直接失败；校验备用炮塔清单的 `baseTowerId` 与来源 bundle。
- 已实现（离线）：`module.json5` 未声明 INTERNET；`entry/src/main` 无 http(s) 引用；音效/音乐/关卡进度/金币均走本地 preferences。
- 缺口：本次文档整理没有执行全量 `verify:offline`（会构建），因此不能声称「当前 HEAD 已通过完整离线校验」；真机验证仍依赖可用设备与 Hokit 签名。
- 已修正：device-smoke 不再断言任何引导文案（见 `openspec/specs/onboarding/spec.md`）。

## Requirements

### Requirement: 应用不申请联网权限

应用 SHALL NOT 在 `module.json5` 或打包产物中声明 `ohos.permission.INTERNET`，也不申请其他可发起网络通信的权限。

#### Scenario: 检查 HAP 权限

- **WHEN** 解包构建出的 HAP 并读取模块配置
- **THEN** 权限列表不含 `ohos.permission.INTERNET`
- **AND** 校验脚本在发现该权限时直接失败

### Requirement: 源码不发起网络请求

业务源码 SHALL NOT 使用 HTTP/HTTPS、WebSocket、远程图片加载或第三方在线 SDK。

#### Scenario: 静态扫描源码

- **WHEN** 在 `entry/src/main` 中搜索 `http://`、`https://`、网络请求 API
- **THEN** 没有业务网络调用
- **AND** 发现的 URL 仅限注释/文档或本地资源标识

### Requirement: 运行所需资源随包分发

应用运行所需的 UI、地图、炮塔、英雄、技能、音频与引导资源 SHALL 全部位于 `resources/rawfile` 并随 HAP 分发，不依赖下载。

#### Scenario: 断网首次启动

- **WHEN** 设备从未联网且首次安装启动
- **THEN** 启动页、主菜单、战斗、结算所需资源均可加载
- **AND** 不出现占位图、下载中或资源缺失错误

### Requirement: 回归测试覆盖核心规则

项目 SHALL 用 `test/*.test.ts` 覆盖战斗引擎、布局几何、资源完整性、存档与 UI 流程等核心规则，并在每次交付前全部通过。

#### Scenario: 提交前跑测试

- **WHEN** 执行 `npm test`
- **THEN** 全部测试通过，无跳过或仅剩已知失败
- **AND** 新增玩法有对应测试文件/用例

### Requirement: 离线校验报告可追溯

`verify:offline` SHALL 依次执行测试、构建与 HAP 结构校验，并把报告写到仓库外，避免污染工作区。

#### Scenario: 执行离线校验

- **WHEN** 运行 `npm run verify:offline`
- **THEN** 测试、构建、HAP 校验依次执行
- **AND** 报告写入 `../preview/offline-verify/<时间戳>`
- **AND** 任一环节失败时整体失败，不静默跳过

### Requirement: 包结构校验关键资源

HAP 校验 SHALL 验证引导资源、炮塔动画清单数量与关键字段，防止资源在打包时丢失或被替换。

#### Scenario: 炮塔清单数量异常

- **WHEN** HAP 内炮塔动画 JSON 不是 40 个
- **THEN** 校验失败并报告实际数量
- **AND** 不生成「通过」结论

### Requirement: 区分构建通过与视觉验收

项目 SHALL 明确区分「测试/构建/包结构通过」与「真机视觉一致」；没有截图对比证据时不得声称 1:1 还原。

#### Scenario: 无设备时汇报

- **WHEN** 没有可用真机或模拟器
- **THEN** 只能汇报测试、构建、包结构结果
- **AND** 明确标注「未做真机视觉验证」
- **AND** 不把编译成功写成视觉一致

### Requirement: 存档只写本地

存档 SHALL 使用 HarmonyOS 本地 preferences，包含金币、解锁关卡、选中英雄、音效/音乐开关、高帧率与伤害数字开关、离线时间戳、通关列表与关卡记录；不得上传云端。

#### Scenario: 重启后读档

- **WHEN** 玩家修改金币与设置后重启应用
- **THEN** 金币、开关、解锁进度从本地恢复
- **AND** 不出现账号登录或云同步提示
