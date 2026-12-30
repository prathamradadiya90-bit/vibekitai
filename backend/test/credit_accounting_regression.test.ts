import { describe, it, expect } from 'vitest';
import app from '../src/index';
import { createMockEnv } from './fixtures';
import { verifyAdMobSsvSignature } from '../src/security/admob_ssv';

describe('Credit accounting & rewarded ad regression tests', () => {
  it('decrements free credits 3 -> 2 -> 1 -> 0 with authoritative free/rewarded split on every generation', async () => {
    const env = createMockEnv();
    const userId = `credit_reg_free_${Date.now()}`;

    const before = await app.request('/v1/usage', {
      headers: { 'X-App-Instance-Id': userId },
    }, env);
    expect(before.status).toBe(200);
    const beforeJson = (await before.json()) as any;
    expect(beforeJson.free_credits_remaining).toBe(3);
    expect(beforeJson.rewarded_credits_remaining).toBe(0);
    expect(beforeJson.total_credits_remaining).toBe(3);

    for (const expectedRemaining of [2, 1, 0]) {
      const res = await app.request('/v1/generations/reply', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'X-App-Instance-Id': userId,
        },
        body: JSON.stringify({
          message: `Test message expecting ${expectedRemaining}`,
          tone: 'Witty',
          language: 'English',
        }),
      }, env);
      expect(res.status).toBe(200);
      const json = (await res.json()) as any;
      expect(json.credits_remaining).toBe(expectedRemaining);
      expect(json.total_credits_remaining).toBe(expectedRemaining);
      expect(json.free_credits_remaining).toBe(expectedRemaining);
      expect(json.rewarded_credits_remaining).toBe(0);
      expect(json.is_pro).toBe(false);
      expect(json.pro_credits_remaining).toBe(0);
    }

    const exhausted = await app.request('/v1/generations/reply', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'X-App-Instance-Id': userId,
      },
      body: JSON.stringify({
        message: 'Should be blocked',
        tone: 'Witty',
        language: 'English',
      }),
    }, env);
    expect(exhausted.status).toBe(429);
  });

  it('grants +3 credits via nonce + SSV + verify-reward, then deducts 1 per generation accurately', async () => {
    const env = createMockEnv();
    const userId = `credit_reg_ad_${Date.now()}`;

    // 1. Request nonce
    const nonceRes = await app.request('/v1/ads/request-nonce', {
      method: 'POST',
      headers: { 'X-App-Instance-Id': userId, 'Content-Type': 'application/json' },
      body: JSON.stringify({ purpose: 'credits' }),
    }, env);
    expect(nonceRes.status).toBe(200);
    const { nonce } = (await nonceRes.json()) as { nonce: string };

    // 2. SSV callback completes
    const rewardId = `rew_${Date.now()}`;
    const ssvQuery = new URLSearchParams({
      ad_network: '5450213213286189855',
      ad_unit: '2240084590',
      custom_data: JSON.stringify({ userId, nonce, rewardId }),
      key_id: '3940256099942544',
      reward_amount: '3',
      reward_item: 'credits',
      timestamp: Date.now().toString(),
      transaction_id: `tx_${Date.now()}`,
      user_id: userId,
      signature: 'MEQCIDz8v+test=',
    });
    const ssvRes = await app.request(`/v1/ads/ssv?${ssvQuery.toString()}`, { method: 'GET' }, env);
    expect(ssvRes.status).toBe(200);

    // 3. Client verifies reward
    const verifyRes = await app.request('/v1/ads/verify-reward', {
      method: 'POST',
      headers: { 'X-App-Instance-Id': userId, 'Content-Type': 'application/json' },
      body: JSON.stringify({ nonce, reward_id: rewardId }),
    }, env);
    expect(verifyRes.status).toBe(200);
    const verifyJson = (await verifyRes.json()) as any;
    expect(verifyJson.verified).toBe(true);
    expect(verifyJson.free_credits_remaining).toBe(3);
    expect(verifyJson.rewarded_credits_remaining).toBe(3);
    expect(verifyJson.credits_remaining).toBe(6);

    // 4. First generation consumes 1 free credit (3 free -> 2 free, 3 rewarded, 5 total)
    const gen1 = await app.request('/v1/generations/reply', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'X-App-Instance-Id': userId },
      body: JSON.stringify({ message: 'Hey there', tone: 'Friendly', language: 'English' }),
    }, env);
    expect(gen1.status).toBe(200);
    const gen1Json = (await gen1.json()) as any;
    expect(gen1Json.credits_remaining).toBe(5);
    expect(gen1Json.free_credits_remaining).toBe(2);
    expect(gen1Json.rewarded_credits_remaining).toBe(3);
  });

  it('cached challenge generation response also includes full authoritative quota split fields', async () => {
    const env = createMockEnv();
    const userId = `credit_reg_cache_${Date.now()}`;
    const cacheStore = new Map<string, any>();

    // Minimal D1 mock supporting daily_challenge_cache + daily_usage
    const usage = new Map<string, { free_credits_used: number; rewarded_credits_earned: number; rewarded_ads_watched: number; pro_credits_used: number }>();
    const db = {
      prepare(sql: string) {
        let args: any[] = [];
        const stmt: any = {
          bind(...a: any[]) {
            args = a;
            return stmt;
          },
          async first() {
            const s = sql.toLowerCase().replace(/\s+/g, ' ');
            if (s.includes('from installations where id = ?')) {
              return { id: args[0], is_pro: 0, pro_expires_at: null };
            }
            if (s.includes('from daily_usage where installation_id = ? and usage_date = ?')) {
              return usage.get(`${args[0]}_${args[1]}`) ?? null;
            }
            if (s.includes('sum(rewarded_credits_earned)')) {
              const row = usage.get(`${args[0]}_${new Date().toISOString().split('T')[0]}`);
              return { remaining_rewarded: row?.rewarded_credits_earned ?? 0 };
            }
            if (s.includes('from admob_ssv_transactions')) {
              return { cnt: 0 };
            }
            if (s.includes('from daily_challenge_cache')) {
              const cached = cacheStore.get(args[0]);
              return cached ? { response_json: cached } : null;
            }
            return null;
          },
          async all() {
            return { results: [], success: true };
          },
          async run() {
            const s = sql.toLowerCase().replace(/\s+/g, ' ');
            if (s.includes('update daily_usage set free_credits_used = free_credits_used + 1')) {
              const key = `${args[1]}_${args[2]}`;
              const row = usage.get(key);
              if (row && row.free_credits_used < args[3]) {
                row.free_credits_used += 1;
                return { success: true, meta: { changes: 1 } };
              }
              return { success: true, meta: { changes: 0 } };
            }
            if (s.includes('insert into daily_usage (id, installation_id, usage_date, free_credits_used')) {
              const key = `${args[1]}_${args[2]}`;
              if (usage.has(key)) throw new Error('UNIQUE constraint');
              usage.set(key, { free_credits_used: 1, rewarded_credits_earned: 0, rewarded_ads_watched: 0, pro_credits_used: 0 });
              return { success: true, meta: { changes: 1 } };
            }
            if (s.includes('insert into daily_challenge_cache') || s.includes('replace into daily_challenge_cache')) {
              cacheStore.set(args[0], args[2]);
              return { success: true, meta: { changes: 1 } };
            }
            return { success: true, meta: { changes: 1 } };
          },
        };
        return stmt;
      },
      async batch(stmts: any[]) {
        return stmts.map(() => ({ success: true, meta: { changes: 1 } }));
      },
      async exec() {
        return { count: 0, duration: 0 };
      },
      async dump() {
        return new ArrayBuffer(0);
      },
    } as unknown as D1Database;

    const envWithDb = { ...env, DB: db };
    const reqBody = {
      message: 'Happy birthday!',
      tone: 'Friendly',
      language: 'English',
      challenge_id: 'daily_01',
    };

    const first = await app.request('/v1/generations/reply', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'X-App-Instance-Id': userId },
      body: JSON.stringify(reqBody),
    }, envWithDb);
    expect(first.status).toBe(200);
    const firstJson = (await first.json()) as any;
    expect(firstJson.free_credits_remaining).toBe(2);
    expect(firstJson.rewarded_credits_remaining).toBe(0);
    expect(firstJson.total_credits_remaining).toBe(2);

    const second = await app.request('/v1/generations/reply', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'X-App-Instance-Id': userId },
      body: JSON.stringify(reqBody),
    }, envWithDb);
    expect(second.status).toBe(200);
    const secondJson = (await second.json()) as any;
    expect(secondJson.cached).toBe(true);
    expect(secondJson.credits_remaining).toBe(1);
    expect(secondJson.is_pro).toBe(false);
    expect(secondJson.pro_credits_remaining).toBe(0);
    expect(secondJson.free_credits_remaining).toBe(1);
    expect(secondJson.rewarded_credits_remaining).toBe(0);
    expect(secondJson.total_credits_remaining).toBe(1);
  });

  it('verifyAdMobSsvSignature handles literal % in already-decoded signature without throwing URIError', async () => {
    const ok = await verifyAdMobSsvSignature(
      'ad_unit=1&transaction_id=tx1&signature=bad%ZZ&key_id=1',
      '1',
      'bad%ZZ',
      'https://invalid.example.test/keys.json',
      false
    );
    expect(ok).toBe(false);
  });
});
