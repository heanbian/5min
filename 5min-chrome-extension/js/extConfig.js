/**
 * Copyright 2026 学记宝 / xuejibao.com
 * Licensed under the Apache License, Version 2.0
 *
 * Chrome extension constants (aligned with https://5min.chat).
 * Keep host patterns identical to manifest optional_host_permissions.
 */

export const SITE_ORIGIN = 'https://5min.chat';
export const STORAGE_API_BASE = `${SITE_ORIGIN}/api/v1/storage`;
/** Must match manifest.json optional_host_permissions[0]. */
export const CLOUD_ORIGIN_PATTERN = `${SITE_ORIGIN}/api/v1/storage/*`;
export const PRIVACY_URL = `${SITE_ORIGIN}/privacy.html`;
export const TERMS_URL = `${SITE_ORIGIN}/terms.html`;
export const SUPPORT_EMAIL = '5min-chat@heanbian.com';
export const UNINSTALL_URL = `${SITE_ORIGIN}/faq.html`;
export const TIMER_SESSION_STORAGE_KEY = '5min.web.timer.v1';
export const EXT_ALERT_PREFS_KEY = '5min.ext.alertPrefs';
export const ALARM_FINISH = '5min.finish';
export const ALARM_WARN = '5min.warn';
