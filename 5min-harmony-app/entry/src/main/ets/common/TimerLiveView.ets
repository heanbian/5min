/**
 * HarmonyOS timer live view (status bar capsule + lock screen).
 * Failures never interrupt the in-app countdown.
 */
import { Want, WantAgent, wantAgent } from '@kit.AbilityKit';
import { image } from '@kit.ImageKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { liveViewManager } from '@kit.LiveViewKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const LIVE_ID = 5001;
const BUNDLE = 'chat.5min.app';
const ABILITY = 'EntryAbility';
const LOG_DOMAIN = 0x5f1d;
const LOG_TAG = 'TimerLiveView';
const INVALID_SEQUENCE = 4294967295;

export class TimerLiveSnapshot {
  remainMs: number = 0;
  totalMs: number = 0;
  running: boolean = false;
  paused: boolean = false;
  showScene: boolean = false;
  sceneName: string = '';
  timingLabel: string = '计时中';
  pausedLabel: string = '已暂停';
  doneLabel: string = '时间到了';
  brandSafe: string = '计时器';
}

export class TimerLiveView {
  private static sequence: number = 1;
  private static active: boolean = false;
  private static lastKey: string = '';

  static async isEnabled(): Promise<boolean> {
    try {
      return await liveViewManager.isLiveViewEnabled();
    } catch (e) {
      const err = e as BusinessError;
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'isLiveViewEnabled %{public}s', `${err.code}`);
      return false;
    }
  }

  static async sync(snap: TimerLiveSnapshot): Promise<void> {
    const shouldShow = (snap.running || snap.paused) && snap.remainMs > 0;
    if (!shouldShow) {
      await TimerLiveView.stop();
      return;
    }
    await TimerLiveView.attachIfNeeded();
    const key = TimerLiveView.snapshotKey(snap);
    if (TimerLiveView.active && key === TimerLiveView.lastKey) {
      return;
    }
    try {
      const enabled = await liveViewManager.isLiveViewEnabled();
      if (!enabled) {
        return;
      }
      const view = await TimerLiveView.buildView(snap, true);
      if (!TimerLiveView.active) {
        await TimerLiveView.startWithFallback(view, snap);
      } else {
        try {
          await liveViewManager.updateLiveView(view);
        } catch (updateErr) {
          const err = updateErr as BusinessError;
          if (err.code === 1003500009 || err.code === 1003500010) {
            TimerLiveView.active = false;
            const retry = await TimerLiveView.buildView(snap, true);
            await TimerLiveView.startWithFallback(retry, snap);
          } else {
            hilog.warn(LOG_DOMAIN, LOG_TAG, 'updateLiveView %{public}s %{public}s', `${err.code}`, err.message);
            return;
          }
        }
      }
      if (TimerLiveView.active) {
        TimerLiveView.lastKey = key;
      }
    } catch (e) {
      const err = e as BusinessError;
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'sync %{public}s %{public}s', `${err.code}`, err.message);
    }
  }

  static async stop(): Promise<void> {
    await TimerLiveView.attachIfNeeded();
    if (!TimerLiveView.active) {
      TimerLiveView.lastKey = '';
      return;
    }
    try {
      await TimerLiveView.bumpSequence();
      const capsule: liveViewManager.TimerCapsule = {
        type: liveViewManager.CapsuleType.CAPSULE_TYPE_TIMER,
        status: -1,
        time: 0,
        isCountdown: true,
        isPaused: true
      };
      const primary: liveViewManager.PrimaryData = {
        title: '计时结束',
        keepTime: 0
      };
      const data: liveViewManager.LiveViewData = {
        primary: primary,
        capsule: capsule
      };
      const endView: liveViewManager.LiveView = {
        id: LIVE_ID,
        event: 'TIMER',
        sequence: TimerLiveView.sequence,
        isMute: true,
        liveViewData: data
      };
      await liveViewManager.stopLiveView(endView);
    } catch (e) {
      const err = e as BusinessError;
      if (err.code !== 1003500009 && err.code !== 1003500010) {
        hilog.warn(LOG_DOMAIN, LOG_TAG, 'stop %{public}s %{public}s', `${err.code}`, err.message);
      }
    }
    TimerLiveView.active = false;
    TimerLiveView.lastKey = '';
  }

  private static async startWithFallback(
    view: liveViewManager.LiveView,
    snap: TimerLiveSnapshot
  ): Promise<void> {
    try {
      await liveViewManager.startLiveView(view);
      TimerLiveView.active = true;
    } catch (startErr) {
      const err = startErr as BusinessError;
      if (err.code === 1003500006) {
        await TimerLiveView.attachIfNeeded();
        const retry = await TimerLiveView.buildView(snap, true);
        try {
          await liveViewManager.updateLiveView(retry);
          TimerLiveView.active = true;
        } catch (updateErr) {
          const update = updateErr as BusinessError;
          hilog.warn(LOG_DOMAIN, LOG_TAG, 'update after exists %{public}s', `${update.code}`);
        }
        return;
      }
      if (err.code === 401) {
        const noIcon = await TimerLiveView.buildView(snap, false);
        try {
          await liveViewManager.startLiveView(noIcon);
          TimerLiveView.active = true;
        } catch (retryErr) {
          const retry = retryErr as BusinessError;
          hilog.warn(LOG_DOMAIN, LOG_TAG, 'start without icon %{public}s', `${retry.code}`);
        }
        return;
      }
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'startLiveView %{public}s %{public}s', `${err.code}`, err.message);
    }
  }

  private static async attachIfNeeded(): Promise<void> {
    try {
      const live = await liveViewManager.getActiveLiveView(LIVE_ID);
      TimerLiveView.active = true;
      if (live.sequence !== undefined && live.sequence !== INVALID_SEQUENCE) {
        if (live.sequence > TimerLiveView.sequence) {
          TimerLiveView.sequence = live.sequence;
        }
      }
    } catch (e) {
      const err = e as BusinessError;
      if (!TimerLiveView.active) {
        TimerLiveView.lastKey = '';
      }
      hilog.debug(LOG_DOMAIN, LOG_TAG, 'getActiveLiveView %{public}s', `${err.code}`);
    }
  }

  private static async bumpSequence(): Promise<void> {
    await TimerLiveView.attachIfNeeded();
    TimerLiveView.sequence = TimerLiveView.sequence + 1;
  }

  private static snapshotKey(snap: TimerLiveSnapshot): string {
    const remainSec = Math.max(0, Math.ceil(snap.remainMs / 1000));
    const totalMs = Math.max(1, Math.floor(snap.totalMs));
    const elapsed = Math.max(0, totalMs - Math.max(0, Math.floor(snap.remainMs)));
    const progress = Math.max(0, Math.min(100, Math.floor((elapsed / totalMs) * 100)));
    const remainPart = snap.paused ? `${remainSec}` : '';
    return `${snap.running ? 1 : 0}|${snap.paused ? 1 : 0}|${progress}|${remainPart}|${snap.showScene ? 1 : 0}|${snap.sceneName}`;
  }

  private static async buildView(
    snap: TimerLiveSnapshot,
    withIcon: boolean
  ): Promise<liveViewManager.LiveView> {
    await TimerLiveView.bumpSequence();
    const remainMs = Math.max(0, Math.floor(snap.remainMs));
    const totalMs = Math.max(1, Math.floor(snap.totalMs));
    const elapsed = Math.max(0, totalMs - remainMs);
    const progress = Math.max(0, Math.min(100, Math.floor((elapsed / totalMs) * 100)));
    const title = snap.showScene && snap.sceneName.length > 0
      ? snap.sceneName
      : (snap.paused ? snap.brandSafe : snap.timingLabel);
    const capsuleText = snap.paused
      ? snap.pausedLabel
      : (snap.showScene && snap.sceneName.length > 0 ? snap.sceneName : snap.timingLabel);
    const contentText = snap.paused ? snap.pausedLabel : '${placeholder.timer}';
    const alive = Math.max(15, Math.min(28800, Math.ceil(remainMs / 1000) + 30));
    const click = await TimerLiveView.clickAction();

    const nodeIcons: Array<string | image.PixelMap> = ['icon.png', 'icon.png'];
    const layout: liveViewManager.ProgressLayout = {
      layoutType: liveViewManager.LayoutType.LAYOUT_TYPE_PROGRESS,
      progress: progress,
      color: '#FF2F9A68',
      lineType: liveViewManager.LineType.LINE_TYPE_THICK_SOLID_LINE,
      nodeIcons: nodeIcons
    };
    const line: liveViewManager.RichText = {
      text: contentText
    };
    const content: Array<liveViewManager.RichText> = [line];
    const primary: liveViewManager.PrimaryData = {
      title: title,
      content: content,
      keepTime: 0,
      layoutData: layout,
      aliveTime: alive
    };
    if (click) {
      primary.clickAction = click;
    }
    const capsule: liveViewManager.TimerCapsule = {
      type: liveViewManager.CapsuleType.CAPSULE_TYPE_TIMER,
      status: 1,
      content: capsuleText,
      time: remainMs,
      isCountdown: true,
      isPaused: snap.paused,
      isContentDisplayed: true,
      backgroundColor: '#FF2F9A68'
    };
    if (withIcon) {
      capsule.icon = 'icon.png';
    }
    const preset: liveViewManager.CountdownPreset = {
      presetTitle: '00:00',
      presetContent: snap.doneLabel
    };
    const timer: liveViewManager.LiveViewTimer = {
      time: remainMs,
      isCountdown: true,
      isPaused: snap.paused,
      capsuleCountdownPreset: preset
    };
    const data: liveViewManager.LiveViewData = {
      primary: primary,
      capsule: capsule
    };
    const view: liveViewManager.LiveView = {
      id: LIVE_ID,
      event: 'TIMER',
      sequence: TimerLiveView.sequence,
      isMute: true,
      lifeCycleMode: liveViewManager.LifeCycleMode.STOP_BY_APP,
      timer: timer,
      liveViewData: data
    };
    return view;
  }

  private static async clickAction(): Promise<WantAgent | undefined> {
    try {
      const want: Want = {
        deviceId: '',
        bundleName: BUNDLE,
        abilityName: ABILITY
      };
      const info: wantAgent.WantAgentInfo = {
        wants: [want],
        operationType: wantAgent.OperationType.START_ABILITY,
        requestCode: LIVE_ID,
        wantAgentFlags: [wantAgent.WantAgentFlags.CONSTANT_FLAG]
      };
      return await wantAgent.getWantAgent(info);
    } catch (e) {
      const err = e as BusinessError;
      hilog.warn(LOG_DOMAIN, LOG_TAG, 'clickAction %{public}s', `${err.code}`);
      return undefined;
    }
  }
}
