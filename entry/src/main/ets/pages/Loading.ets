import { router } from '@kit.ArkUI';
import { UI_ROOT } from '../ui/uiLayout';

@Entry
@Component
struct Loading {
  private timer: number = -1;
  private ready: boolean = false;

  aboutToAppear(): void {
    this.timer = setTimeout(() => {
      router.replaceUrl({ url: 'pages/Index' });
    }, 650);
  }

  aboutToDisappear(): void {
    if (this.timer >= 0) {
      clearTimeout(this.timer);
      this.timer = -1;
    }
  }

  build() {
    Stack() {
      Image($rawfile(`${UI_ROOT}/ui/loadingbg_ovs_cn/loading_bg.png`))
        .width('100%')
        .height('100%')
        .objectFit(ImageFit.Contain)
        .opacity(this.ready ? 1 : 0)
        .animation({ duration: 260, curve: Curve.EaseIn })
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#092544')
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
    .onAppear(() => {
      this.ready = true;
    });
  }
}
