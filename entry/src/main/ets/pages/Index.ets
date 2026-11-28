// 最小占位页面：仅用于验证 Stage 模型工程可构建，后续由游戏入口替换。
// 本文件不包含游戏逻辑，也不引用 entry/src/main/ets/game。
@Entry
@Component
struct Index {
  build() {
    Column() {
      Text($r('app:string.placeholder_title'))
        .fontSize(28)
        .fontWeight(FontWeight.Bold)
        .margin({ bottom: 16 })

      Text($r('app:string.placeholder_message'))
        .fontSize(16)
        .fontColor('#666666')
        .textAlign(TextAlign.Center)
        .padding({ left: 24, right: 24 })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .backgroundColor('#F7F8FA')
  }
}
