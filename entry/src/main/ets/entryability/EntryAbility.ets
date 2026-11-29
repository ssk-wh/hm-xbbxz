import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { window } from '@kit.ArkUI';

const DOMAIN = 0x0000;
const TAG = 'RoosterDefense';

/**
 * 原版战斗界面是沉浸式全屏：状态栏与导航条都不显示，游戏画面从屏幕最上沿铺到最下沿。
 * 这里在窗口创建后开启全屏布局并隐藏系统栏，否则上下会露出白色窗口底色，
 * 页面按 display 高度排版还会把底部操作栏顶出可视区。
 */
export function applyImmersiveLayout(windowStage: window.WindowStage): Promise<void> {
  try {
    const mainWindow = windowStage.getMainWindowSync();
    const tasks: Promise<void>[] = [
      mainWindow.setWindowLayoutFullScreen(true),
      mainWindow.setWindowSystemBarEnable([])
    ];
    return Promise.all(tasks).then(() => {
      hilog.info(DOMAIN, TAG, 'Immersive full screen layout applied.');
    }).catch((error: Error) => {
      hilog.error(DOMAIN, TAG, 'Failed to apply immersive layout. message=%{public}s', error.message);
    });
  } catch (error) {
    hilog.error(DOMAIN, TAG, 'Failed to get main window. message=%{public}s', (error as Error).message);
    return Promise.resolve();
  }
}

export default class EntryAbility extends UIAbility {
  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(DOMAIN, TAG, 'EntryAbility onCreate. ability=%{public}s reason=%{public}d',
      want.abilityName ?? '', launchParam.launchReason);
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Loading', (err) => {
      if (err.code) {
        hilog.error(DOMAIN, TAG, 'Failed to load pages/Loading. code=%{public}d message=%{public}s',
          err.code, err.message);
        return;
      }
      hilog.info(DOMAIN, TAG, 'pages/Loading loaded.');
      applyImmersiveLayout(windowStage);
    });
  }

  onWindowStageDestroy(): void {
    hilog.info(DOMAIN, TAG, 'EntryAbility onWindowStageDestroy.');
  }

  onForeground(): void {
    hilog.info(DOMAIN, TAG, 'EntryAbility onForeground.');
  }

  onBackground(): void {
    hilog.info(DOMAIN, TAG, 'EntryAbility onBackground.');
  }
}
