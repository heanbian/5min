/**
 * Copyright 2026 学记宝 / xuejibao.com
 * Licensed under the Apache License, Version 2.0
 *
 * Chrome extension copy overrides (Web packs still mention PWA / tab keep-alive).
 */

/** @param {string} locale */
const isZh = (locale) => String(locale || '').toLowerCase().startsWith('zh');

/**
 * @param {string} locale
 * @returns {{
 *   alertWizardTitle: string,
 *   alertWizardStep1: string,
 *   alertWizardStep2: string,
 *   alertWizardStep3: string,
 *   alertWizardStep4: string,
 * }}
 */
export const alertWizardCopy = (locale) => {
  if (isZh(locale)) {
    return {
      alertWizardTitle: '侧栏关闭后仍可提醒',
      alertWizardStep1: '允许本扩展发送系统通知',
      alertWizardStep2: '关闭系统勿扰 / 专注模式时留意提醒',
      alertWizardStep3: '侧栏可关闭；后台闹钟会在结束时唤醒',
      alertWizardStep4: '可选开启云端同步，便于多端恢复记录',
    };
  }
  return {
    alertWizardTitle: 'Alerts still work with the side panel closed',
    alertWizardStep1: 'Allow system notifications for this extension',
    alertWizardStep2: 'Check Do Not Disturb / Focus settings if needed',
    alertWizardStep3: 'You can close the side panel; alarms still fire on time',
    alertWizardStep4: 'Optional cloud sync can restore history across devices',
  };
};
