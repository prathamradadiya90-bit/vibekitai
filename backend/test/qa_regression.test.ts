import { describe, it, expect } from 'vitest';
import { Hono } from 'hono';
import app from '../src/index';
import { createMockEnv } from './fixtures';
import { QuotaManager } from '../src/quota/quota_manager';
import { AdsRepository } from '../src/db/ads.repo';
import { verifyAdMobSsvSignature } from '../src/security/admob_ssv';
import { rateLimiterMiddleware } from '../src/middleware/rate_limit';
import { AppHonoEnv } from '../src/types';

function createScopedMockD1(state: {
  nonces?: Array<{ nonce: string; installation_id: string; used_at: string | null }>;
  ssvTxs?: Array<{ transaction_id: string; reward_id?: string | null; installation_id: string; ad_network?: string | null; verified_at?: string }>;
  remoteConfigs?: Array<{ config_key: string; value_json: string; version: number; updated_by: string; created_at: string }>;
  installations?: Array<{ id: string; is_pro: number; pro_expires_at: string | null }>;
  subscriptions?: Array<{ installation_id: string; product_id: string; purchase_token: string; status: string; expires_at: string | null }>;
  rateCounters?: Map<string, number>;
}): D1Database {
  const nonces = state.nonces ?? [];
  const ssvTxs = state.ssvTxs ?? [];
  const remoteConfigs = state.remoteConfigs ?? [];
  const installations = state.installations ?? [];
  const subscriptions = state.subscriptions ?? [];
  const rateCounters = state.rateCounters ?? new Map<string, number>();

  const makeStmt = (sql: string, params: unknown[] = []): any => ({
    bind: (...next: unknown[]) => makeStmt(sql, next),
    async first<T = unknown>(): Promise<T | null> {
      const s = sql.toLowerCase();
      if (s.includes('from remote_config_versions')) {
        const [key] = params as [string];
        const matches = remoteConfigs
          .filter((r) => r.config_key === key)
          .sort((a, b) => b.version - a.version);
        return (matches[0] ?? null) as T | null;
      }
      if (s.includes('from admob_ssv_transactions') && s.includes("like 'streak_freeze%'")) {
        const [instId, sinceIso] = params as [string, string];
        const cnt = ssvTxs.filter(
          (t) =>
            t.installation_id === instId &&
            (t.verified_at ?? '') >= sinceIso &&
            Boolean(t.ad_network?.startsWith('streak_freeze'))
        ).length;
        return { cnt } as T;
      }
      if (s.includes('from admob_ssv_transactions')) {
        const [instId, ...rest] = params as [string, ...string[]];
        const found = ssvTxs.find((t) => {
          if (t.installation_id !== instId) return false;
          if (s.includes('transaction_id = ?') && s.includes('reward_id = ?')) {
            return t.transaction_id === rest[0] || t.reward_id === rest[1];
          }
          if (s.includes('transaction_id = ?')) {
            return t.transaction_id === rest[0];
          }
          if (s.includes('reward_id = ?')) {
            return t.reward_id === rest[0];
          }
          return false;
        });
        return (found ?? null) as T | null;
      }
      if (s.includes('from ad_nonces') && s.includes('used_at is not null')) {
        const [nonce, instId] = params as [string, string];
        const found = nonces.find(
          (n) => n.nonce === nonce && n.installation_id === instId && n.used_at !== null
        );
        return (found ?? null) as T | null;
      }
      if (s.includes('from subscription_entitlements') && s.includes('vibekit_pro_lifetime')) {
        const [instId] = params as [string];
        const found = subscriptions.find(
          (sub) =>
            sub.installation_id === instId &&
            (sub.product_id === 'vibekit_pro_lifetime' || sub.product_id === 'vibekit_lifetime' || sub.expires_at === null) &&
            !['REVOKED', 'EXPIRED', 'ON_HOLD', 'PAUSED'].includes(sub.status)
        );
        return (found ? { id: found.purchase_token } : null) as T | null;
      }
      if (s.includes('from subscription_entitlements where purchase_token = ?')) {
        const [token] = params as [string];
        return (subscriptions.find((sub) => sub.purchase_token === token) ?? null) as T | null;
      }
      if (s.includes('from streaks where installation_id = ?')) {
        return {
          installation_id: params[0],
          current_streak: 1,
          longest_streak: 1,
          freeze_count: 0,
          xp: 10,
          last_checkin_date: new Date().toISOString().split('T')[0],
          last_freeze_ad_date: null,
          last_freeze_ads_count: 0,
        } as T;
      }
      if (s.includes('from installations where id = ?')) {
        const [instId] = params as [string];
        return (installations.find((i) => i.id === instId) ?? null) as T | null;
      }
      if (s.includes('insert into rate_limit_counters')) {
        const [key] = params as [string];
        const nextCount = (rateCounters.get(key) ?? 0) + 1;
        rateCounters.set(key, nextCount);
        return { count: nextCount } as T;
      }
      return null;
    },
    async all<T = unknown>() {
      const s = sql.toLowerCase();
      if (s.includes('from subscription_entitlements where installation_id = ?')) {
        const [instId] = params as [string];
        const results = subscriptions.filter(
          (sub) => sub.installation_id === instId && sub.status === 'ACTIVE'
        );
        return { results: results as T[], success: true, meta: { changes: 0 } };
      }
      return { results: [] as T[], success: true, meta: { changes: 0 } };
    },
    async run() {
      const s = sql.toLowerCase();
      if (s.includes('update subscription_entitlements')) {
        const [status, expiresAt, token] = params as [string, string | null, string];
        const sub = subscriptions.find((x) => x.purchase_token === token);
        if (sub) {
          sub.status = status;
          if (expiresAt !== undefined) sub.expires_at = expiresAt;
        }
        return { success: true, meta: { changes: sub ? 1 : 0 } };
      }
      if (s.includes('update installations') && s.includes('set is_pro = 1')) {
        const [hasLifetime, nextExpires, instId] = params as [number, string | null, string];
        const inst = installations.find((x) => x.id === instId);
        if (inst) {
          inst.is_pro = 1;
          inst.pro_expires_at = hasLifetime === 1 ? null : (nextExpires ?? inst.pro_expires_at);
        }
        return { success: true, meta: { changes: inst ? 1 : 0 } };
      }
      return { success: true, meta: { changes: 1 } };
    },
  });

  return {
    prepare: (sql: string) => makeStmt(sql),
    batch: async (stmts: any[]) => Promise.all(stmts.map((st) => st.run())),
    exec: async () => ({ count: 0, duration: 0 }),
    dump: async () => new ArrayBuffer(0),
  } as unknown as D1Database;
}

describe('QA Audit Regression Suite', () => {
  it('CRIT-01: verifyAdMobSsvSignature rejects duplicate query parameters and trailing params after signature', async () => {
    const dupQuery =
      'ad_network=1&user_id=victim&user_id=attacker&transaction_id=tx_dup_1&key_id=3940256099942544&signature=MEQCID';
    expect(await verifyAdMobSsvSignature(dupQuery, '3940256099942544', 'MEQCID')).toBe(false);

    const trailingQuery =
      'ad_network=1&user_id=victim&transaction_id=tx_trail_1&signature=MEQCID&user_id=attacker&key_id=3940256099942544';
    expect(await verifyAdMobSsvSignature(trailingQuery, '3940256099942544', 'MEQCID')).toBe(false);
  });

  it('CRIT-01: GET /v1/ads/ssv returns 400 on duplicate query parameter keys', async () => {
    const env = createMockEnv({ ENVIRONMENT: 'test' });
    const res = await app.request(
      '/v1/ads/ssv?ad_network=1&transaction_id=tx_hpp_1&user_id=u1&user_id=u2&key_id=1&signature=sig',
      { method: 'GET' },
      env
    );
    expect(res.status).toBe(400);
  });

  it('HIGH-01: Credit-only rewarded ads do NOT qualify for streak freeze double-dip', async () => {
    const nowIso = new Date().toISOString();
    const instId = 'qa_freeze_double_dip_user';
    const ssvTxs: Array<{ transaction_id: string; reward_id?: string | null; installation_id: string; ad_network?: string | null; verified_at?: string }> = [
      {
        transaction_id: 'tx_credit_1',
        installation_id: instId,
        ad_network: 'admob',
        verified_at: nowIso,
      },
    ];
    const db = createScopedMockD1({ ssvTxs });
    const env = createMockEnv({ ENVIRONMENT: 'production', DB: db });
    const qm = new QuotaManager(env);

    expect(await qm.getFreezeAdsWatchedToday(instId)).toBe(0);

    const blockedFreeze = await app.request(
      '/v1/streak/earn-freeze',
      {
        method: 'POST',
        headers: { 'X-App-Instance-Id': instId },
      },
      env
    );
    expect(blockedFreeze.status).toBe(400);
    const blockedJson = (await blockedFreeze.json()) as any;
    expect(blockedJson.error?.code).toBe('AD_REQUIRED');

    ssvTxs.push({
      transaction_id: 'tx_freeze_1',
      installation_id: instId,
      ad_network: 'streak_freeze:admob',
      verified_at: nowIso,
    });
    expect(await qm.getFreezeAdsWatchedToday(instId)).toBe(1);

    const allowedFreeze = await app.request(
      '/v1/streak/earn-freeze',
      {
        method: 'POST',
        headers: { 'X-App-Instance-Id': instId },
      },
      env
    );
    expect(allowedFreeze.status).toBe(200);
  });

  it('MED-03: AdsRepository.getVerifiedTransactionStatus distinguishes streak_freeze and nonce-only matches', async () => {
    const nowIso = new Date().toISOString();
    const db = createScopedMockD1({
      nonces: [{ nonce: 'nonce_used_1', installation_id: 'u_med03', used_at: nowIso }],
      ssvTxs: [
        {
          transaction_id: 'tx_frz_1',
          reward_id: 'rw_frz_1',
          installation_id: 'u_med03',
          ad_network: 'streak_freeze:admob',
          verified_at: nowIso,
        },
        {
          transaction_id: 'tx_crd_1',
          reward_id: 'rw_crd_1',
          installation_id: 'u_med03',
          ad_network: 'admob',
          verified_at: nowIso,
        },
      ],
    });
    const repo = new AdsRepository(db);

    const freezeStatus = await repo.getVerifiedTransactionStatus('u_med03', 'tx_frz_1', 'rw_frz_1', 'nonce_used_1');
    expect(freezeStatus).toEqual({
      verified: true,
      isStreakFreeze: true,
      matchedByNonceOnly: false,
    });

    const creditStatus = await repo.getVerifiedTransactionStatus('u_med03', 'tx_crd_1', 'rw_crd_1', undefined);
    expect(creditStatus).toEqual({
      verified: true,
      isStreakFreeze: false,
      matchedByNonceOnly: false,
    });

    const nonceOnly = await repo.getVerifiedTransactionStatus('u_med03', undefined, undefined, 'nonce_used_1');
    expect(nonceOnly).toEqual({
      verified: true,
      isStreakFreeze: false,
      matchedByNonceOnly: true,
    });
  });

  it('MED-04: handleSubscriptionLifecycleUpdate clears pro_expires_at when active Lifetime VIP exists', async () => {
    const instId = 'qa_lifetime_user';
    const installations = [{ id: instId, is_pro: 1, pro_expires_at: '2025-01-01T00:00:00.000Z' }];
    const subscriptions = [
      {
        installation_id: instId,
        product_id: 'vibekit_pro_lifetime',
        purchase_token: 'tok_lifetime_1',
        status: 'ACTIVE',
        expires_at: null,
      },
      {
        installation_id: instId,
        product_id: 'vibekit_pro_monthly',
        purchase_token: 'tok_monthly_1',
        status: 'ACTIVE',
        expires_at: '2025-01-01T00:00:00.000Z',
      },
    ];
    const db = createScopedMockD1({ installations, subscriptions });
    const qm = new QuotaManager(createMockEnv({ DB: db }));

    await qm.handleSubscriptionLifecycleUpdate({
      purchaseToken: 'tok_monthly_1',
      status: 'CANCELED',
      expiresAt: '2025-01-01T00:00:00.000Z',
    });

    expect(installations[0]?.is_pro).toBe(1);
    expect(installations[0]?.pro_expires_at).toBeNull();
  });

  it('MED-02: generation pipeline returns 503 MAINTENANCE_MODE when remote config enables maintenance_mode', async () => {
    const db = createScopedMockD1({
      remoteConfigs: [
        {
          config_key: 'app_remote_config',
          value_json: JSON.stringify({ maintenance_mode: true }),
          version: 1,
          updated_by: 'qa@test.local',
          created_at: new Date().toISOString(),
        },
      ],
    });
    const env = createMockEnv({ ENVIRONMENT: 'test', DB: db });

    const res = await app.request(
      '/v1/generations/reply',
      {
        method: 'POST',
        headers: {
          'X-App-Instance-Id': 'qa_maint_user',
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          message: 'Hey, are we still on for coffee?',
          tone: 'Witty',
          language: 'English',
        }),
      },
      env
    );
    expect(res.status).toBe(503);
    const json = (await res.json()) as any;
    expect(json.error?.code).toBe('MAINTENANCE_MODE');
  });

  it('HIGH-03: rateLimiterMiddleware avoids shared unknown_ip bucket and trusts X-Forwarded-For over CF-Connecting-IP under TRUST_PROXY=true', async () => {
    const mini = new Hono<AppHonoEnv>();
    mini.use('*', rateLimiterMiddleware({ generalLimit: 2, generationLimit: 1, windowSeconds: 60 }));
    mini.get('/ping', (c) => c.json({ ok: true }));

    // 1. No IP headers: exhausting user A must not block user B via shared unknown_ip bucket
    const noIpEnv = createMockEnv({ ENVIRONMENT: 'production', TRUST_PROXY: 'false' });
    for (let i = 0; i < 2; i++) {
      expect((await mini.request('/ping', { headers: { 'X-App-Instance-Id': 'qa_u_a' } }, noIpEnv)).status).toBe(200);
    }
    expect((await mini.request('/ping', { headers: { 'X-App-Instance-Id': 'qa_u_a' } }, noIpEnv)).status).toBe(429);
    expect((await mini.request('/ping', { headers: { 'X-App-Instance-Id': 'qa_u_b' } }, noIpEnv)).status).toBe(200);

    // 2. TRUST_PROXY=true: rotating spoofed CF-Connecting-IP while keeping X-Forwarded-For must still share the IP bucket
    const proxyEnv = createMockEnv({ ENVIRONMENT: 'production', TRUST_PROXY: 'true' });
    const ipCap = Math.max(2 * 3, 2 + 10); // 12
    for (let i = 0; i < ipCap; i++) {
      const r = await mini.request(
        '/ping',
        {
          headers: {
            'X-App-Instance-Id': `qa_rot_${i}`,
            'X-Forwarded-For': '203.0.113.77',
            'CF-Connecting-IP': `198.51.100.${i + 1}`,
          },
        },
        proxyEnv
      );
      expect(r.status).toBe(200);
    }
    const blocked = await mini.request(
      '/ping',
      {
        headers: {
          'X-App-Instance-Id': 'qa_rot_overflow',
          'X-Forwarded-For': '203.0.113.77',
          'CF-Connecting-IP': '198.51.100.250',
        },
      },
      proxyEnv
    );
    expect(blocked.status).toBe(429);
  });
});
