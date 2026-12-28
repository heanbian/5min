/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * Chrome extension copy overrides for alert-wizard coaching.
 */

/** @param {string} locale */
const localeKey = (locale) => String(locale || '').toLowerCase().replace(/_/g, '-');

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
  const key = localeKey(locale);
  if (key === 'zh-tw' || key.startsWith('zh-tw') || key.includes('hant')) {
    return {
      alertWizardTitle: '側欄關閉後仍可提醒',
      alertWizardStep1: '允許本擴充功能傳送系統通知',
      alertWizardStep2: '關閉系統勿擾 / 專注模式時留意提醒',
      alertWizardStep3: '側欄可關閉；背景鬧鐘會在結束時喚醒',
      alertWizardStep4: '可選開啟雲端同步，便於多端恢復紀錄',
    };
  }
  if (key.startsWith('zh')) {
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
