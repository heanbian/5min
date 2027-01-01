/**
 * Copyright 2026 MA HONG
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 *
 * Light shell cache for Add to Home Screen / repeat visits.
 * Bump CACHE when shipping shell asset changes.
 */

const CACHE = '5min-shell-v23';

/* Timer shell + app module graph; CJK fonts / non-default locale packs load on demand */
const PRECACHE = [
  './',
  './index.html',
  './css/fonts.css',
  './css/tokens.css',
  './css/app.css',
  './js/boot.js',
  './js/app.js',
  './js/alert.js',
  './js/ambient.js',
  './js/stats.js',
  './js/history.js',
  './js/prefs.js',
  './js/cloudSync.js',
  './js/share.js',
  './js/custom-scenes.js',
  './js/p0Features.js',
  './js/timerSession.js',
  './js/timerBridge.js',
  './js/persistStorage.js',
  './js/localBackup.js',
  './js/scene-ranker.js',
  './js/scene-profiles.js',
  './js/scene-profiles-data.js',
  './js/scenes-data.js',
  './js/i18n/locales.js',
  './js/i18n/packs/zh-CN.js',
  './fonts/PlusJakartaSans-Regular.woff2',
  './fonts/PlusJakartaSans-Medium.woff2',
  './fonts/PlusJakartaSans-SemiBold.woff2',
  './fonts/PlusJakartaSans-Bold.woff2',
  './img/logo.svg',
  './img/logo.png',
  './img/favicon-32.png',
  './img/apple-touch-icon.png',
  './img/beian.png',
  './favicon.ico',
  './site.webmanifest',
];

function isShellPath(pathname) {
  return (
    pathname === '/' ||
    pathname === '/index.html' ||
    pathname.startsWith('/css/') ||
    pathname.startsWith('/js/') ||
    pathname.startsWith('/fonts/') ||
    pathname.startsWith('/img/') ||
    pathname === '/favicon.ico' ||
    pathname === '/site.webmanifest'
  );
}

async function putInCache(request, response) {
  try {
    const cache = await caches.open(CACHE);
    await cache.put(request, response);
  } catch {
    /* quota / private mode */
  }
}

self.addEventListener('install', (event) => {
  event.waitUntil(
    (async () => {
      const cache = await caches.open(CACHE);
      await cache.addAll(PRECACHE);
      await self.skipWaiting();
    })()
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      const keys = await caches.keys();
      await Promise.all(keys.filter((k) => k !== CACHE).map((k) => caches.delete(k)));
      await self.clients.claim();
      await armAlerts();
    })()
  );
});

const ALERT_DB = '5min-alerts';
const ALERT_STORE = 'kv';
let finishTimer = 0;
let nudgeTimer = 0;

function openAlertDb() {
  return new Promise((resolve, reject) => {
    const req = indexedDB.open(ALERT_DB, 1);
    req.onupgradeneeded = () => {
      const db = req.result;
      if (!db.objectStoreNames.contains(ALERT_STORE)) db.createObjectStore(ALERT_STORE);
    };
    req.onsuccess = () => resolve(req.result);
    req.onerror = () => reject(req.error);
  });
}

async function idbGet(key) {
  const db = await openAlertDb();
  const value = await new Promise((resolve, reject) => {
    const tx = db.transaction(ALERT_STORE, 'readonly');
    const req = tx.objectStore(ALERT_STORE).get(key);
    req.onsuccess = () => resolve(req.result ?? null);
    req.onerror = () => reject(req.error);
  });
  db.close();
  return value;
}

async function idbPut(key, value) {
  const db = await openAlertDb();
  await new Promise((resolve, reject) => {
    const tx = db.transaction(ALERT_STORE, 'readwrite');
    tx.objectStore(ALERT_STORE).put(value, key);
    tx.oncomplete = () => resolve();
    tx.onerror = () => reject(tx.error);
  });
  db.close();
}

function dayKey(now) {
  const y = now.getFullYear();
  const m = String(now.getMonth() + 1).padStart(2, '0');
  const d = String(now.getDate()).padStart(2, '0');
  return `${y}-${m}-${d}`;
}

function nudgeDue(nudge, now) {
  if (!nudge || !nudge.enabled) return false;
  const today = dayKey(now);
  if (nudge.lastShownDay === today) return false;
  if (nudge.todayKey === today && Number(nudge.todayCount) > 0) return false;
  const dow = now.getDay();
  const weekday = dow >= 1 && dow <= 5;
  if (nudge.days === 'weekdays' && !weekday) return false;
  if (nudge.days === 'weekends' && weekday) return false;
  if (nudge.quietEnabled) {
    const hour = now.getHours();
    const start = Number(nudge.quietStart);
    const end = Number(nudge.quietEnd);
    if (Number.isFinite(start) && Number.isFinite(end) && start !== end) {
      const quiet = start < end ? hour >= start && hour < end : hour >= start || hour < end;
      if (quiet) return false;
    }
  }
  return now.getHours() >= Number(nudge.hour || 0);
}

async function hasVisibleClient() {
  try {
    const list = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
    return list.some((client) => client.visibilityState === 'visible');
  } catch {
    return false;
  }
}

async function showAlert(title, body, tag) {
  try {
    await self.registration.showNotification(title, {
      body,
      icon: './img/logo.png',
      badge: './img/favicon-32.png',
      tag,
      renotify: true,
    });
  } catch {
    /* permission missing or unsupported */
  }
}

async function fireFinishIfDue() {
  const finish = await idbGet('finish');
  if (!finish || finish.fired || !Number(finish.endAt)) return;
  const wait = Number(finish.endAt) - Date.now();
  if (wait > 1500) return;
  if (await hasVisibleClient()) return;
  await showAlert(finish.title || '如厕计时器', finish.body || '', '5min-timer');
  await idbPut('finish', { ...finish, fired: true });
}

async function fireNudgeIfDue() {
  const nudge = await idbGet('nudge');
  const now = new Date();
  if (!nudgeDue(nudge, now)) return;
  if (await hasVisibleClient()) return;
  await showAlert(nudge.title || '如厕计时器', nudge.body || '', '5min-nudge');
  await idbPut('nudge', { ...nudge, lastShownDay: dayKey(now) });
}

async function armAlerts() {
  clearTimeout(finishTimer);
  clearTimeout(nudgeTimer);
  try {
    const finish = await idbGet('finish');
    if (finish && !finish.fired && Number(finish.endAt)) {
      const wait = Number(finish.endAt) - Date.now();
      if (wait <= 0) await fireFinishIfDue();
      else finishTimer = setTimeout(() => { void fireFinishIfDue(); }, Math.min(wait, 2_147_000_000));
    }
    const nudge = await idbGet('nudge');
    if (nudge && nudge.enabled) {
      if (nudgeDue(nudge, new Date())) await fireNudgeIfDue();
      else {
        const next = new Date();
        next.setSeconds(0, 0);
        if (next.getHours() >= Number(nudge.hour || 0)) next.setDate(next.getDate() + 1);
        next.setHours(Number(nudge.hour || 0), 0, 0, 0);
        const wait = Math.max(1000, next.getTime() - Date.now());
        nudgeTimer = setTimeout(() => { void armAlerts(); }, Math.min(wait, 2_147_000_000));
      }
    }
  } catch {
    /* ignore */
  }
}

self.addEventListener('message', (event) => {
  if (event.data && event.data.type === 'alerts-sync') {
    event.waitUntil(armAlerts());
  }
});

self.addEventListener('periodicsync', (event) => {
  if (event.tag === '5min-nudge') event.waitUntil(armAlerts());
});

self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  event.waitUntil(
    self.clients.matchAll({ type: 'window', includeUncontrolled: true }).then((clients) => {
      const open = clients.find((client) => 'focus' in client);
      if (open) return open.focus();
      return self.clients.openWindow('./');
    })
  );
});

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET') return;

  let url;
  try {
    url = new URL(req.url);
  } catch {
    return;
  }
  if (url.origin !== self.location.origin) return;

  if (req.mode === 'navigate') {
    const isHome = url.pathname === '/' || url.pathname === '/index.html';
    event.respondWith(
      (async () => {
        try {
          const res = await fetch(req);
          if (res.ok && isHome) await putInCache('./index.html', res.clone());
          return res;
        } catch {
          if (!isHome) return Response.error();
          return (await caches.match('./index.html')) || (await caches.match('./')) || Response.error();
        }
      })()
    );
    return;
  }

  if (!isShellPath(url.pathname)) return;

  const isVersioned = url.searchParams.has('v');
  const isCssOrJs =
    url.pathname.startsWith('/css/') || url.pathname.startsWith('/js/');
  const networkFirst = isCssOrJs && !isVersioned;

  if (networkFirst) {
    event.respondWith(
      (async () => {
        try {
          const res = await fetch(req);
          if (res.ok) await putInCache(req, res.clone());
          return res;
        } catch {
          return (await caches.match(req)) || Response.error();
        }
      })()
    );
    return;
  }

  event.respondWith(
    (async () => {
      const cached = await caches.match(req);
      if (cached) return cached;
      const res = await fetch(req);
      if (res.ok) await putInCache(req, res.clone());
      return res;
    })()
  );
});
