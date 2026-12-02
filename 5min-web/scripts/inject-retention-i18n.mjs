#!/usr/bin/env node
/**
 * Inject retention-related locale keys into all i18n packs (idempotent).
 * Source of truth translations: zh-CN + en; others fall back to en then keep existing.
 */
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const packsDir = path.join(__dirname, '../public/js/i18n/packs');

const zhCN = {
  streakMilestoneHit: '达成连续 {n} 天',
  streakRecoverHint: '昨天错过了，今天完成一次仍可续上',
  streakMilestoneNext: '再坚持到 {n} 天',
  weekInsightTitle: '本周对比',
  weekInsightLine: '本周 {this} 次 · 上周 {last} 次',
  weekInsightUp: '比上周多 {n} 次',
  weekInsightDown: '比上周少 {n} 次',
  weekInsightFlat: '与上周持平',
  weekInsightEmpty: '近两周暂无记录可对比',
  nudgeSection: '每日回访提醒',
  nudgeLabel: '温和回访提醒',
  nudgeEnabled: '开启每日提醒',
  nudgeHourLabel: '提醒时刻',
  nudgeDaysLabel: '提醒日',
  nudgeDaysEveryday: '每天',
  nudgeDaysWeekdays: '工作日',
  nudgeDaysWeekends: '周末',
  nudgeHint: '仅在当日尚未完成计时时提醒；可随时关闭。仅供习惯提醒。',
  nudgeBannerTitle: '今天还没用过计时',
  nudgeBannerBody: '花几分钟完成一次，保持连续打卡。',
  nudgeBannerAction: '开始计时',
  nudgeBannerDismiss: '稍后',
  nudgeNotifTitle: '如厕计时器',
  nudgeNotifBody: '今天还没用过计时，轻触打开即可开始。',
  dailyTipLabel: '今日一条',
  dailyTipMore: '更多小知识',
  tipWhy5: '为何常提及「约 5 分钟」',
  tipPhoneTime: '使用手机为何容易久坐',
  tipStandUp: '起身活动的小习惯',
  tipStartFirst: '先启动计时再落座',
  tipPhoneAside: '先将手机放置稍远',
  tipShortScene: '先以较短场景练习',
  tipHandwash: '以洗手作为结束动作',
  tipReminder: '选择合适的提醒方式',
  tipTrend: '关注趋势而非单次结果',
  tipBeyond: '不止如厕：其他计时场景',
  localBackupSection: '本机备份',
  batteryOptTitle: '保证到期提醒',
  batteryOptBody: '部分机型会限制后台运行。允许精确闹钟或忽略电池优化后，倒计时结束更可靠。',
  batteryOptAction: '去设置',
  batteryOptLater: '稍后',
  subscribeNudgeTitle: '开启打卡提醒',
  subscribeNudgeBody: '授权后可在合适时候收到温和回访提醒（可随时关闭）。',
  subscribeAllow: '允许提醒',
  subscribeLater: '暂不',
  widgetStreak: '连续 {n} 天',
  widgetStartBrush: '开始刷牙',
  knowledgeTitle: '如厕小知识',
  milestoneToast: '已连续 {n} 天，继续保持',
};

const en = {
  streakMilestoneHit: '{n}-day streak reached',
  streakRecoverHint: 'Missed yesterday — finish one today to keep the streak',
  streakMilestoneNext: 'Next milestone: {n} days',
  weekInsightTitle: 'This week',
  weekInsightLine: 'This week {this} · last week {last}',
  weekInsightUp: '{n} more than last week',
  weekInsightDown: '{n} fewer than last week',
  weekInsightFlat: 'Same as last week',
  weekInsightEmpty: 'Not enough sessions to compare yet',
  nudgeSection: 'Daily revisit reminder',
  nudgeLabel: 'Gentle revisit reminder',
  nudgeEnabled: 'Enable daily reminder',
  nudgeHourLabel: 'Reminder hour',
  nudgeDaysLabel: 'Reminder days',
  nudgeDaysEveryday: 'Every day',
  nudgeDaysWeekdays: 'Weekdays',
  nudgeDaysWeekends: 'Weekends',
  nudgeHint: 'Only reminds if you have not finished a session today. Habit reminder only.',
  nudgeBannerTitle: 'No session yet today',
  nudgeBannerBody: 'Take a few minutes to keep your streak going.',
  nudgeBannerAction: 'Start timer',
  nudgeBannerDismiss: 'Later',
  nudgeNotifTitle: 'Toilet Timer',
  nudgeNotifBody: 'No session yet today — tap to open and start.',
  dailyTipLabel: 'Tip of the day',
  dailyTipMore: 'More tips',
  tipWhy5: 'Why “about 5 minutes”',
  tipPhoneTime: 'Phones and time perception',
  tipStandUp: 'A small stand-up habit',
  tipStartFirst: 'Start the timer first',
  tipPhoneAside: 'Keep the phone a bit farther',
  tipShortScene: 'Practice with shorter scenes',
  tipHandwash: 'End with handwashing',
  tipReminder: 'Choose a reminder style',
  tipTrend: 'Watch the trend, not one session',
  tipBeyond: 'Beyond toilet: other scenes',
  localBackupSection: 'On-device backup',
  batteryOptTitle: 'Keep finish alerts reliable',
  batteryOptBody: 'Some devices restrict background work. Allow exact alarms or ignore battery optimizations so the finish alert stays reliable.',
  batteryOptAction: 'Open settings',
  batteryOptLater: 'Later',
  subscribeNudgeTitle: 'Enable streak reminders',
  subscribeNudgeBody: 'Allow gentle revisit reminders at a suitable time. You can turn them off anytime.',
  subscribeAllow: 'Allow',
  subscribeLater: 'Not now',
  widgetStreak: '{n}-day streak',
  widgetStartBrush: 'Start brushing',
  knowledgeTitle: 'Toilet tips',
  milestoneToast: '{n}-day streak — keep it up',
};

const zhTW = {
  ...en,
  streakMilestoneHit: '達成連續 {n} 天',
  streakRecoverHint: '昨天錯過了，今天完成一次仍可續上',
  streakMilestoneNext: '再堅持到 {n} 天',
  weekInsightTitle: '本週對比',
  weekInsightLine: '本週 {this} 次 · 上週 {last} 次',
  weekInsightUp: '比上週多 {n} 次',
  weekInsightDown: '比上週少 {n} 次',
  weekInsightFlat: '與上週持平',
  weekInsightEmpty: '近兩週暫無記錄可對比',
  nudgeSection: '每日回訪提醒',
  nudgeLabel: '溫和回訪提醒',
  nudgeEnabled: '開啟每日提醒',
  nudgeHourLabel: '提醒時刻',
  nudgeDaysLabel: '提醒日',
  nudgeDaysEveryday: '每天',
  nudgeDaysWeekdays: '工作日',
  nudgeDaysWeekends: '週末',
  nudgeHint: '僅在當日尚未完成計時時提醒；可隨時關閉。僅供習慣提醒。',
  nudgeBannerTitle: '今天還沒用過計時',
  nudgeBannerBody: '花幾分鐘完成一次，保持連續打卡。',
  nudgeBannerAction: '開始計時',
  nudgeBannerDismiss: '稍後',
  nudgeNotifTitle: '如廁計時器',
  nudgeNotifBody: '今天還沒用過計時，輕觸打開即可開始。',
  dailyTipLabel: '今日一條',
  dailyTipMore: '更多小知識',
  tipWhy5: '為何常提及「約 5 分鐘」',
  tipPhoneTime: '使用手機為何容易久坐',
  tipStandUp: '起身活動的小習慣',
  tipStartFirst: '先啟動計時再落座',
  tipPhoneAside: '先將手機放置稍遠',
  tipShortScene: '先以較短場景練習',
  tipHandwash: '以洗手作為結束動作',
  tipReminder: '選擇合適的提醒方式',
  tipTrend: '關注趨勢而非單次結果',
  tipBeyond: '不止如廁：其他計時場景',
  localBackupSection: '本機備份',
  batteryOptTitle: '保證到期提醒',
  batteryOptBody: '部分機型會限制背景執行。允許精確鬧鐘或忽略電池最佳化後，倒數結束更可靠。',
  batteryOptAction: '去設定',
  batteryOptLater: '稍後',
  subscribeNudgeTitle: '開啟打卡提醒',
  subscribeNudgeBody: '授權後可在合適時候收到溫和回訪提醒（可隨時關閉）。',
  subscribeAllow: '允許提醒',
  subscribeLater: '暫不',
  widgetStreak: '連續 {n} 天',
  widgetStartBrush: '開始刷牙',
  knowledgeTitle: '如廁小知識',
  milestoneToast: '已連續 {n} 天，繼續保持',
};

const byLocale = {
  'zh-CN': zhCN,
  'zh-TW': zhTW,
  en,
};

function inject(filePath, code) {
  let text = fs.readFileSync(filePath, 'utf8');
  const map = byLocale[code] || en;
  let changed = false;
  for (const [key, value] of Object.entries(map)) {
    const re = new RegExp(`"${key}"\\s*:`);
    if (re.test(text)) continue;
    // Insert before closing of export default object — after streakNone if present.
    const insert = `    "${key}": ${JSON.stringify(value)},\n`;
    if (text.includes('"streakNone"')) {
      text = text.replace(
        /("streakNone"\s*:\s*"[^"]*",\n)/,
        `$1${insert}`,
      );
    } else {
      text = text.replace(/\n\}\);\s*$/, `\n${insert}});\n`);
    }
    changed = true;
  }
  if (changed) {
    fs.writeFileSync(filePath, text);
    console.log('updated', code);
  } else {
    console.log('skip', code);
  }
}

for (const file of fs.readdirSync(packsDir).filter((f) => f.endsWith('.js'))) {
  const code = file.replace(/\.js$/, '');
  inject(path.join(packsDir, file), code);
}
