/**
 * Drain pending subscribe intents and send via WeChat API.
 * Usage: node scripts/dispatch-subscribe.mjs
 * Requires DB_* + WECHAT_MP_APPID + WECHAT_MP_SECRET (+ STORAGE_PEPPER in prod).
 */

import { createRequire } from 'module';
import path from 'path';
import { fileURLToPath } from 'url';
import dotenv from 'dotenv';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(__dirname, '..');
dotenv.config({ path: path.join(root, 'server.conf') });

const require = createRequire(import.meta.url);
const cloud = require('../bizjs/cloud-storage');
const intents = require('../bizjs/subscribe-intent');
const wechat = require('../bizjs/wechat-mp');

async function main() {
  if (!wechat.isConfigured()) {
    console.error('WECHAT_MP_APPID / WECHAT_MP_SECRET not set — abort');
    process.exit(2);
  }
  await cloud.ensureCloudStorageTables();
  const rows = await intents.listPendingIntents(30);
  console.log(`pending=${rows.length}`);
  let sent = 0;
  let failed = 0;
  let skipped = 0;
  for (const row of rows) {
    if (!row.openid) {
      skipped += 1;
      continue;
    }
    try {
      const res = await wechat.sendSubscribeMessage({
        openid: row.openid,
        tmplId: row.tmplId,
        data: row.data,
        page:
          row.kind === 'milestone'
            ? 'pages/index/index?scene=toilet&start=0'
            : 'pages/index/index?scene=toilet&start=1',
      });
      if (res.ok) {
        await intents.markIntentStatus(row.id, 'sent');
        sent += 1;
      } else {
        console.warn('send fail', row.id, res.message || res.errcode);
        await intents.markIntentStatus(row.id, 'failed');
        failed += 1;
      }
    } catch (e) {
      console.warn('send error', row.id, e && e.message ? e.message : e);
      await intents.markIntentStatus(row.id, 'failed');
      failed += 1;
    }
  }
  console.log(`sent=${sent} failed=${failed} skipped_no_openid=${skipped}`);
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
