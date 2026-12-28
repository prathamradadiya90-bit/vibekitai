/// <reference types="vite/client" />
import { getPlatformProxy } from 'wrangler';
import { randomUUID } from 'node:crypto';
import { PostgresDatabase } from '../src/db/postgres';
import { expect, it, vi } from 'vitest';
import app from '../src/index';
import { QuotaManager } from '../src/quota/quota_manager';
import * as admob from '../src/security/admob_ssv';
import type { Env } from '../src/types';

async function verifyRewardBalance(env: Env, user: string) {
  const headers = { 'X-App-Instance-Id': user, 'Content-Type': 'application/json' };
  const post = async (path: string, body = {}) => app.request(path, {
    method: 'POST', headers, body: JSON.stringify(body),
  }, env);
  const verify = (reward_id: string, nonce: string) =>
    post('/v1/ads/verify-reward', { reward_id, nonce }).then(r => r.json());
  const signature = vi.spyOn(admob, 'verifyAdMobSsvSignature').mockResolvedValue(true);
  try {
    const usage = () => app.request('/v1/usage', { headers }, env);
    expect(await (await usage()).json()).toMatchObject({ total_credits_remaining: 3 });
    const quota = new QuotaManager(env);
    for (let i = 0; i < 3; i++) expect(await quota.reserveCredit(user)).toBe('free');
    expect(await quota.reserveCredit(user)).toBeNull();

    for (let ad = 1; ad <= 2; ad++) {
      const preflight = await post('/v1/ads/request-nonce', { purpose: 'credits' });
      expect(preflight.status).toBe(200);
      const { nonce } = await preflight.json() as { nonce: string };
      const rewardId = 'rew_' + ad;
      expect(await verify(rewardId, nonce)).toMatchObject({ verified: false, credits_remaining: 0 });
      const query = new URLSearchParams({
        user_id: user, custom_data: JSON.stringify({ nonce, rewardId }),
        transaction_id: user + '_tx_' + ad, signature: 'test', key_id: '42',
      });
      const callback = () => app.request('/v1/ads/ssv?' + query, {}, env);
      for (const response of await Promise.all([callback(), callback()])) expect(response.status).toBe(200);
      expect(await verify(rewardId, nonce)).toMatchObject({
        verified: true, credits_remaining: 3, rewarded_credits_remaining: 3, rewarded_ads_watched_today: ad,
      });
      for (let i = 0; i < 3; i++) expect(await quota.reserveCredit(user)).toBe('rewarded');
      expect(await quota.reserveCredit(user)).toBeNull();
    }
    expect((await post('/v1/ads/request-nonce', { purpose: 'credits' })).status).toBe(429);
  } finally {
    signature.mockRestore();
  }
}

it('makes each completed ad worth three spendable credits in D1 across retries', async () => {
  const runtime = await getPlatformProxy<Env>({ persist: false });
  const env = { ...runtime.env, ENVIRONMENT: 'production' };
  try {
    const migrations = import.meta.glob<string>('../migrations/*.sql', { query: '?raw', import: 'default' });
    for (const file of Object.keys(migrations).sort()) {
      const migration = (await migrations[file]!()).replace(/--[^\n]*/g, '');
      for (const sql of migration.split(';').map(s => s.trim()).filter(Boolean)) {
        await env.DB.prepare(sql).run();
      }
    }
    await verifyRewardBalance(env, 'reward-balance-test');
  } finally {
    await runtime.dispose();
  }
}, 30000);

const postgresUrl = process.env.TEST_POSTGRES_URL;
it.skipIf(!postgresUrl)('makes each completed ad worth three spendable credits in PostgreSQL across retries', async () => {
  const db = new PostgresDatabase(postgresUrl!);
  try {
    await verifyRewardBalance({ DB: db, ENVIRONMENT: 'production' }, randomUUID());
  } finally {
    await db.close();
  }
}, 30000);
