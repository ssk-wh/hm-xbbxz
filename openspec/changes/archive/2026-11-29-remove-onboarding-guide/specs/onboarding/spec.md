## REMOVED Requirements

### Requirement: 引导不得阻塞进入主流程

**Reason**: 产品决定不复刻任何引导（用户 2026-11-29），引导层整体删除，该约束失去对象。

### Requirement: 引导纯本地驱动

**Reason**: 同上，不做引导即不需要本地驱动约束。

### Requirement: 引导可跳过且不重复

**Reason**: 同上。

## ADDED Requirements

### Requirement: 不实现任何新手引导

应用 SHALL NOT 展示任何新手引导层，包括气泡提示、手指指示、光圈高亮、引导角标、强制教学步骤与首次进入的漫画开场。

#### Scenario: 首次启动直接可玩

- **WHEN** 玩家首次安装并打开应用
- **THEN** 直接出现主菜单（战斗主界面），没有任何引导遮罩或气泡
- **AND** 点击底栏「LV.1」立即进入战斗

#### Scenario: 重启不出现引导

- **WHEN** 玩家杀进程后重新打开应用
- **THEN** 直接回到主菜单
- **AND** 不出现任何引导内容
