/**
 * Copyright 2026 MA HONG
 * Licensed under the Apache License, Version 2.0
 *
 * Chrome extension constants (aligned with https://5min.chat).
 * Keep host patterns identical to manifest optional_host_permissions.
 */

export const SITE_ORIGIN = 'https://5min.chat';
export const STORAGE_API_BASE = `${SITE_ORIGIN}/api/v1/storage`;
/** Must match manifest.json optional_host_permissions[0]. */
export const CLOUD_ORIGIN_PATTERN = `${SITE_ORIGIN}/api/v1/storage/*`;
export const UNINSTALL_URL = `${SITE_ORIGIN}/faq.html`;
export const TIMER_SESSION_STORAGE_KEY = '5min.web.timer.v1';
export const EXT_ALERT_PREFS_KEY = '5min.ext.alertPrefs';
export const PENDING_AGAIN_KEY = '5min.ext.pendingAgain';
/** Queue start from command / context menu: `'toilet' | 'current'`. */
export const PENDING_START_KEY = '5min.ext.pendingStart';
/** Last selected scene id (survives TIMER_CLEAR after reset). */
export const LAST_SCENE_KEY = '5min.ext.lastScene';
/** Optional new-tab widget; default off. */
export const NTP_ENABLED_KEY = '5min.ext.ntpEnabled';
/** Open analysis/weekly when the side panel boots (NTP / footer). */
export const OPEN_WEEKLY_KEY = '5min.ext.openWeekly';
export const ALARM_FINISH = '5min.finish';
export const ALARM_WARN = '5min.warn';
/** Refresh toolbar badge remaining minutes while a session is running. */
export const ALARM_BADGE = '5min.badge';
