import { common, Want, wantAgent, WantAgent } from '@kit.AbilityKit';
import { notificationManager } from '@kit.NotificationKit';
import { reminderAgentManager } from '@kit.BackgroundTasksKit';
import { PromptAction, promptAction } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { clampNudgeHour, nudgeDaysOfWeek } from '../common/RetentionFeatures';

const TAG = '5minNotify';
const FINISH_NOTIF_ID = 3001;
const HABIT_NUDGE_NOTIF_ID = 3002;
const BUNDLE = 'chat.5min.app';
const ABILITY = 'EntryAbility';
/** rawfile name — used as notification / reminder custom ringtone. */
const ALERT_RAW = 'alert.wav';

let scheduledReminderId: number = -1;
let scheduledHabitNudgeId: number = -1;
/** Avoid reopening banner settings on every Start in the same process. */
let bannerGuidedThisProcess: boolean = false;

/** Request system notification authorization (must run after UI loaded). */
export async function ensureNotificationPermission(context: common.UIAbilityContext): Promise<boolean> {
  try {
    let enabled = await notificationManager.isNotificationEnabled();
    if (!enabled) {
      await notificationManager.requestEnableNotification(context);
      enabled = await notificationManager.isNotificationEnabled();
    }
    if (!enabled) {
      return false;
    }
    // HarmonyOS: "Allow notifications" leaves banner OFF by default; apps cannot
    // force-enable it. Guide once so finish can show a system banner popup.
    await ensureBannerEnabled(context);
    return true;
  } catch (e) {
    const err = e as BusinessError;
    hilog.warn(0x0000, TAG, `ensureNotificationPermission: ${err.code} ${err.message}`);
    return false;
  }
}

async function ensureBannerEnabled(context: common.UIAbilityContext): Promise<void> {
  if (bannerGuidedThisProcess) {
    return;
  }
  try {
    const setting = await notificationManager.getNotificationSetting();
    if (setting.bannerEnabled === true) {
      return;
    }
    bannerGuidedThisProcess = true;
    hilog.info(0x0000, TAG, 'banner disabled — opening notification settings');
    await openNotificationSettings(context);
  } catch (e) {
    const err = e as BusinessError;
    hilog.warn(0x0000, TAG, `ensureBannerEnabled: ${err.code} ${err.message}`);
  }
}

/**
 * Open system notification settings so reminderAgent / finish wake stays reliable
 * when the app is frozen or backgrounded (Harmony counterpart of Android batteryOpt).
 */
export async function openNotificationSettings(context: common.UIAbilityContext): Promise<void> {
  try {
    await notificationManager.openNotificationSettingsWithResult(context);
  } catch (e) {
    const err = e as BusinessError;
    hilog.warn(0x0000, TAG, `openNotificationSettings: ${err.code} ${err.message}`);
  }
}

async function buildWantAgent(): Promise<WantAgent | undefined> {
  try {
    const want: Want = {
      deviceId: '',
      bundleName: BUNDLE,
      abilityName: ABILITY
    };
    const info: wantAgent.WantAgentInfo = {
      wants: [want],
      operationType: wantAgent.OperationType.START_ABILITY,
      requestCode: FINISH_NOTIF_ID,
      wantAgentFlags: [wantAgent.WantAgentFlags.CONSTANT_FLAG]
    };
    return await wantAgent.getWantAgent(info);
  } catch (e) {
    const err = e as BusinessError;
    hilog.warn(0x0000, TAG, `getWantAgent failed: ${err.code}`);
    return undefined;
  }
}

function buildRequest(
  title: string,
  body: string,
  agent: WantAgent | undefined,
  withSound: boolean
): notificationManager.NotificationRequest {
  const request: notificationManager.NotificationRequest = {
    id: FINISH_NOTIF_ID,
    notificationSlotType: notificationManager.SlotType.SERVICE_INFORMATION,
    content: {
      notificationContentType: notificationManager.ContentType.NOTIFICATION_CONTENT_BASIC_TEXT,
      normal: {
        title: title,
        text: body
      }
    },
    wantAgent: agent,
    deliveryTime: Date.now(),
    tapDismissed: true,
    isAlertOnce: false
  };
  if (withSound) {
    request.sound = ALERT_RAW;
  }
  return request;
}

/** Immediate system notification when countdown ends (foreground / process alive). */
export async function showFinishNotification(
  title: string,
  body: string,
  withSound: boolean = true
): Promise<void> {
  try {
    try {
      await notificationManager.addSlot(notificationManager.SlotType.SERVICE_INFORMATION);
    } catch (_) {
    }
    const agent = await buildWantAgent();
    if (withSound) {
      try {
        await notificationManager.publish(buildRequest(title, body, agent, true));
        hilog.info(0x0000, TAG, 'publish ok (with sound)');
        return;
      } catch (e1) {
        const err1 = e1 as BusinessError;
        hilog.warn(0x0000, TAG, `publish+sound failed: ${err1.code} ${err1.message}`);
      }
    }
    // Silent publish, or retry without custom sound when path rejected.
    await notificationManager.publish(buildRequest(title, body, agent, false));
    hilog.info(0x0000, TAG, 'publish ok (no custom sound)');
  } catch (e) {
    const err = e as BusinessError;
    hilog.warn(0x0000, TAG, `publish failed: ${err.code} ${err.message}`);
  }
}

/**
 * In-app finish popup. System banner is off by default on HarmonyOS and cannot
 * be force-enabled by the app; this guarantees a visible dialog at finish.
 * Caller must pass a UIContext-bound PromptAction (finish runs from Index).
 */
/**
 * Finish dialog. Prefer「再来」as primary; returns tapped button index (0 = again, 1 = ack).
 * When [again] is empty, only shows [ack] and returns 1 on dismiss/tap.
 */
export async function showFinishDialog(
  title: string,
  body: string,
  ack: string,
  prompt: PromptAction,
  again: string = ''
): Promise<number> {
  try {
    const buttons: promptAction.Button[] = [];
    if (again && again.length > 0) {
      buttons.push({
        text: again,
        color: '#2F9A68'
      });
    }
    buttons.push({
      text: ack,
      color: again && again.length > 0 ? '#5F6F66' : '#2F9A68'
    });
    const result = await prompt.showDialog({
      title: title,
      message: body,
      buttons: buttons
    });
    return Number(result?.index ?? (again ? 1 : 0));
  } catch (e) {
    const err = e as BusinessError;
    hilog.warn(0x0000, TAG, `showDialog failed: ${err.code} ${err.message}`);
    return again && again.length > 0 ? 1 : 0;
  }
}

/**
 * Schedule an agent-powered timer reminder so the system can notify even if the
 * app is backgrounded / frozen. Requires ohos.permission.PUBLISH_AGENT_REMINDER
 * and notification authorization. Falls back silently if unavailable.
 */
export async function scheduleFinishReminder(
  seconds: number,
  title: string,
  body: string,
  withSound: boolean = true
): Promise<void> {
  await cancelFinishReminder();
  const secs = Math.max(1, Math.floor(seconds));
  try {
    const reminder: reminderAgentManager.ReminderRequestTimer = {
      reminderType: reminderAgentManager.ReminderType.REMINDER_TYPE_TIMER,
      triggerTimeInSeconds: secs,
      title: title,
      content: body,
      expiredContent: body,
      notificationId: FINISH_NOTIF_ID,
      slotType: notificationManager.SlotType.SERVICE_INFORMATION,
      wantAgent: {
        pkgName: BUNDLE,
        abilityName: ABILITY
      },
      ringDuration: withSound ? 5 : 0,
      tapDismissed: true
    };
    if (withSound) {
      reminder.customRingUri = ALERT_RAW;
    }
    scheduledReminderId = await reminderAgentManager.publishReminder(reminder);
    hilog.info(0x0000, TAG, `reminder scheduled id=${scheduledReminderId} in ${secs}s sound=${withSound}`);
  } catch (e) {
    const err = e as BusinessError;
    hilog.warn(0x0000, TAG, `publishReminder failed: ${err.code} ${err.message}`);
    scheduledReminderId = -1;
  }
}

export async function cancelFinishReminder(): Promise<void> {
  if (scheduledReminderId < 0) {
    return;
  }
  const id = scheduledReminderId;
  scheduledReminderId = -1;
  try {
    await reminderAgentManager.cancelReminder(id);
  } catch (_) {
  }
}

/**
 * Schedule a recurring habit nudge at nudgeHour on matching daysOfWeek.
 * Uses ReminderRequestAlarm so the system can fire even when the app is frozen.
 * Title/body should already be localized by the caller.
 * @returns published reminder id, or -1 on failure / when disabled path cancels only.
 */
export async function scheduleHabitNudge(
  hour: number,
  daysMode: string,
  title: string,
  body: string,
  previousReminderId: number = -1
): Promise<number> {
  await cancelHabitNudge(previousReminderId);
  const h = clampNudgeHour(hour);
  const days = nudgeDaysOfWeek(daysMode);
  try {
    try {
      await notificationManager.addSlot(notificationManager.SlotType.SOCIAL_COMMUNICATION);
    } catch (_) {
    }
    const reminder: reminderAgentManager.ReminderRequestAlarm = {
      reminderType: reminderAgentManager.ReminderType.REMINDER_TYPE_ALARM,
      hour: h,
      minute: 0,
      daysOfWeek: days,
      title: title,
      content: body,
      expiredContent: body,
      notificationId: HABIT_NUDGE_NOTIF_ID,
      slotType: notificationManager.SlotType.SOCIAL_COMMUNICATION,
      wantAgent: {
        pkgName: BUNDLE,
        abilityName: ABILITY,
        uri: 'https://5min.chat/5min-harmony-app?scene=toilet'
      },
      ringDuration: 0,
      tapDismissed: true
    };
    scheduledHabitNudgeId = await reminderAgentManager.publishReminder(reminder);
    hilog.info(0x0000, TAG, `habit nudge scheduled id=${scheduledHabitNudgeId} hour=${h}`);
    return scheduledHabitNudgeId;
  } catch (e) {
    const err = e as BusinessError;
    hilog.warn(0x0000, TAG, `scheduleHabitNudge failed: ${err.code} ${err.message}`);
    scheduledHabitNudgeId = -1;
    return -1;
  }
}

export async function cancelHabitNudge(previousReminderId: number = -1): Promise<void> {
  const ids: number[] = [];
  if (scheduledHabitNudgeId >= 0) {
    ids.push(scheduledHabitNudgeId);
  }
  if (previousReminderId >= 0 && ids.indexOf(previousReminderId) < 0) {
    ids.push(previousReminderId);
  }
  scheduledHabitNudgeId = -1;
  for (let i = 0; i < ids.length; i++) {
    try {
      await reminderAgentManager.cancelReminder(ids[i]);
    } catch (_) {
    }
  }
}
