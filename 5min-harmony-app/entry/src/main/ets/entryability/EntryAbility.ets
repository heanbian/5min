import { AbilityConstant, UIAbility, Want } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { font, window } from '@kit.ArkUI';

/** App Linking query: ?scene=&start= (ArkTS forbids object-literal types). */
class AppLinkQuery {
  scene: string = '';
  start: boolean = false;
}

export default class EntryAbility extends UIAbility {
  private applyLaunchWant(want: Want): void {
    // Store marketing: hdc shell aa start -a EntryAbility -b chat.5min.app
    //   --ps FIVEMIN_SCREENSHOT home|running|done
    const shot = want?.parameters?.['FIVEMIN_SCREENSHOT'];
    if (typeof shot === 'string' && shot.length > 0) {
      AppStorage.setOrCreate('FIVEMIN_SCREENSHOT', shot);
    }

    // Widget / reminder Want parameters (scene / start) — mirror web ?scene=&start=
    const paramScene = want?.parameters?.['scene'];
    if (typeof paramScene === 'string' && paramScene.trim().length > 0) {
      AppStorage.setOrCreate('FIVEMIN_BOOT_SCENE', paramScene.trim());
    }
    const paramStart = want?.parameters?.['start'];
    if (paramStart !== undefined && paramStart !== null) {
      const raw = String(paramStart).trim().toLowerCase();
      if (raw === '1' || raw === 'true' || raw === 'yes') {
        AppStorage.setOrCreate('FIVEMIN_BOOT_START', '1');
      }
    }

    // App Linking: https://5min.chat/5min-harmony-app?scene=&start=
    const link = want?.uri;
    if (typeof link === 'string' && link.length > 0) {
      hilog.info(0x0000, '5min', 'App Linking uri %{public}s', link);
      AppStorage.setOrCreate('FIVEMIN_APP_LINK', link);
      const parsed = EntryAbility.parseAppLinkQuery(link);
      if (parsed.scene.length > 0) {
        AppStorage.setOrCreate('FIVEMIN_BOOT_SCENE', parsed.scene);
      }
      if (parsed.start) {
        AppStorage.setOrCreate('FIVEMIN_BOOT_START', '1');
      }
    }
  }

  /** Parse ?scene= / ?start= from an App Linking URI (web query param parity). */
  private static parseAppLinkQuery(uri: string): AppLinkQuery {
    const out: AppLinkQuery = new AppLinkQuery();
    const q = uri.indexOf('?');
    if (q < 0) {
      return out;
    }
    const query = uri.substring(q + 1);
    const parts = query.split('&');
    for (let i = 0; i < parts.length; i++) {
      const part = parts[i];
      const eq = part.indexOf('=');
      if (eq <= 0) {
        continue;
      }
      let key = part.substring(0, eq);
      let value = part.substring(eq + 1);
      try {
        key = decodeURIComponent(key);
        value = decodeURIComponent(value);
      } catch (_) {
      }
      if (key === 'scene') {
        out.scene = value.trim();
      } else if (key === 'start') {
        const raw = value.trim().toLowerCase();
        out.start = raw === '1' || raw === 'true' || raw === 'yes';
      }
    }
    return out;
  }

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(0x0000, '5min', 'Ability onCreate');
    this.applyLaunchWant(want);
    // Only register weights used by FiveMinFont
    try {
      font.registerFont({
        familyName: 'PlusJakartaSans-Medium',
        familySrc: $rawfile('fonts/PlusJakartaSans-Medium.ttf')
      });
      font.registerFont({
        familyName: 'PlusJakartaSans-SemiBold',
        familySrc: $rawfile('fonts/PlusJakartaSans-SemiBold.ttf')
      });
    } catch (e) {
      hilog.warn(0x0000, '5min', 'registerFont failed %{public}s', JSON.stringify(e));
    }
  }

  onNewWant(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    hilog.info(0x0000, '5min', 'Ability onNewWant');
    this.applyLaunchWant(want);
  }

  onWindowStageCreate(windowStage: window.WindowStage): void {
    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        hilog.error(0x0000, '5min', 'loadContent failed %{public}s', JSON.stringify(err));
        return;
      }
      // Keep-screen-on is toggled from Index only while the timer is running (battery/perf).
    });
  }
}
