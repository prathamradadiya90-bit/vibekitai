import { describe, it, expect } from 'vitest';
import app from '../src/index';
import { QuotaManager } from '../src/quota/quota_manager';
import { PurchasesRepository } from '../src/db/purchases.repo';
import { ReferralsRepository } from '../src/db/referrals.repo';
import { sha256Hex } from '../src/security/play_integrity';

function createAuditMockD1() {
  const replayLedger = new Map<string, { kind: string; created_at: string }>();
  const creditPacks: Array<{
    order_id: string;
    installation_id: string;
    product_id: string;
    credits_granted: number;
    purchase_token: string;
    revoked_at: string | null;
  }> = [];
  const ssvTxs: Array<{ transaction_id: string; installation_id: string; reward_id?: string | null; ad_network?: string | null }> = [];
  const genSuccessIds = new Set<string>();
  const installations = new Map<string, { id: string; is_pro: number; pro_expires_at: string | null; referral_code: string | null }>();
  const proCycles: Array<{ id: string; installation_id: string; cycle_start: string; cycle_end: string; credits_used: number }> = [];
  const abuseSignals: Array<{ id: string; request_count: number }> = [];
  const auditLogs: Array<{ action: string; target_id: string; details_json: string }> = [];

  const makeStmt = (sql: string, params: unknown[] = []): any => ({
    bind: (...next: unknown[]) => makeStmt(sql, next),
    async first<T = unknown>(): Promise<T | null> {
      const s = sql.toLowerCase();
      if (s.includes('from replay_ledger')) {
        for (const p of params) {
          if (typeof p === 'string' && replayLedger.has(p)) {
            return { hash: p } as T;
          }
        }
        return null;
      }
      if (s.includes('from credit_pack_purchases')) {
        const [orderId, token] = params as [string, string];
        const found = creditPacks.find((p) => p.order_id === orderId || p.purchase_token === token);
        return (found ?? null) as T | null;
      }
      if (s.includes('from generation_metadata') && s.includes("status = 'success'")) {
        const [instId] = params as [string];
        return (genSuccessIds.has(instId) ? { id: `gen_${instId}` } : null) as T | null;
      }
      if (s.includes('from installations') && s.includes('referral_code = ?')) {
        const [code, maybeId] = params as [string, string?];
        for (const inst of installations.values()) {
          if (inst.referral_code === code || (s.includes('or id = ?') && inst.id === maybeId)) {
            return { id: inst.id } as T;
          }
        }
        return null;
      }
      if (s.includes('select is_pro, pro_expires_at from installations')) {
        const [id] = params as [string];
        return (installations.get(id) ?? null) as T | null;
      }
      if (s.includes('from pro_cycle_usage') && s.includes('order by cycle_end asc')) {
        const [instId, nowIso] = params as [string, string];
        const found = proCycles
          .filter((c) => c.installation_id === instId && c.cycle_end > nowIso)
          .sort((a, b) => a.cycle_end.localeCompare(b.cycle_end))[0];
        return (found ?? null) as T | null;
      }
      return null;
    },
    async all<T = unknown>(): Promise<{ results: T[] }> {
      const s = sql.toLowerCase();
      if (s.includes('select order_id, purchase_token from credit_pack_purchases')) {
        const [instId] = params as [string];
        return {
          results: creditPacks
            .filter((p) => p.installation_id === instId)
            .map((p) => ({ order_id: p.order_id, purchase_token: p.purchase_token })) as T[],
        };
      }
      if (s.includes('select transaction_id from admob_ssv_transactions')) {
        const [instId] = params as [string];
        return {
          results: ssvTxs
            .filter((t) => t.installation_id === instId)
            .map((t) => ({ transaction_id: t.transaction_id })) as T[],
        };
      }
      if (s.includes('from daily_usage') && s.includes('rewarded_credits_earned > 0')) {
        return { results: [] };
      }
      return { results: [] };
    },
    async run(): Promise<{ meta: { changes: number } }> {
      const s = sql.toLowerCase();
      if (s.includes('insert into replay_ledger')) {
        const [hash, kind, created_at] = params as [string, string, string];
        if (!replayLedger.has(hash)) {
          replayLedger.set(hash, { kind, created_at });
          return { meta: { changes: 1 } };
        }
        return { meta: { changes: 0 } };
      }
      if (s.includes('delete from credit_pack_purchases')) {
        const [instId] = params as [string];
        let removed = 0;
        for (let i = creditPacks.length - 1; i >= 0; i--) {
          if (creditPacks[i]!.installation_id === instId) {
            creditPacks.splice(i, 1);
            removed++;
          }
        }
        return { meta: { changes: removed } };
      }
      if (s.includes('delete from admob_ssv_transactions')) {
        const [instId] = params as [string];
        let removed = 0;
        for (let i = ssvTxs.length - 1; i >= 0; i--) {
          if (ssvTxs[i]!.installation_id === instId) {
            ssvTxs.splice(i, 1);
            removed++;
          }
        }
        return { meta: { changes: removed } };
      }
      if (s.includes('update credit_pack_purchases set revoked_at = ?')) {
        const [now, orderId] = params as [string, string];
        const pack = creditPacks.find((p) => p.order_id === orderId && !p.revoked_at);
        if (!pack) return { meta: { changes: 0 } };
        pack.revoked_at = now;
        return { meta: { changes: 1 } };
      }
      if (s.includes('insert into abuse_signals')) {
        const [id, , , request_count] = params as [string, string, unknown, number];
        abuseSignals.push({ id, request_count });
        return { meta: { changes: 1 } };
      }
      if (s.includes('insert into admin_audit_log')) {
        const [, target_id, details_json] = params as [string, string, string];
        auditLogs.push({ action: 'CHARGEBACK_SHORTFALL', target_id, details_json });
        return { meta: { changes: 1 } };
      }
      if (s.includes('update pro_cycle_usage') && s.includes('credits_used = credits_used + 1')) {
        const [, cycleId, limit] = params as [string, string, number];
        const cycle = proCycles.find((c) => c.id === cycleId && c.credits_used < limit);
        if (!cycle) return { meta: { changes: 0 } };
        cycle.credits_used += 1;
        return { meta: { changes: 1 } };
      }
      if (s.includes('update pro_cycle_usage') && s.includes('credits_used = max(0, credits_used - 1)')) {
        const [, cycleId, instId] = params as [string, string, string];
        const cycle = proCycles.find((c) => c.id === cycleId && c.installation_id === instId);
        if (!cycle) return { meta: { changes: 0 } };
        cycle.credits_used = Math.max(0, cycle.credits_used - 1);
        return { meta: { changes: 1 } };
      }
      return { meta: { changes: 1 } };
    },
  });

  const db = {
    prepare: (sql: string) => makeStmt(sql),
    async batch(stmts: any[]) {
      const results = [];
      for (const st of stmts) results.push(await st.run());
      return results;
    },
  } as unknown as D1Database;

  return { db, replayLedger, creditPacks, ssvTxs, genSuccessIds, installations, proCycles, abuseSignals, auditLogs };
}

describe('Critical Audit Remediation Suite', () => {
  it('CRIT-02: deleteUserData preserves SHA-256 replay hashes so credit packs and SSV txs cannot be replayed', async () => {
    const state = createAuditMockD1();
    state.creditPacks.push({
      order_id: 'GPA.1234-5678',
      installation_id: 'user_del_1',
      product_id: 'vibekit_credits_50',
      credits_granted: 50,
      purchase_token: 'tok_secret_replay',
      revoked_at: null,
    });
    state.ssvTxs.push({
      transaction_id: 'ssv_tx_once_1',
      installation_id: 'user_del_1',
    });

    const qm = new QuotaManager({ ENVIRONMENT: 'production', DB: state.db } as any);
    await qm.deleteUserData('user_del_1');

    expect(state.creditPacks.length).toBe(0);
    expect(state.ssvTxs.length).toBe(0);
    expect(state.replayLedger.has(await sha256Hex('credit_order:GPA.1234-5678'))).toBe(true);
    expect(state.replayLedger.has(await sha256Hex('credit_token:tok_secret_replay'))).toBe(true);
    expect(state.replayLedger.has(await sha256Hex('ssv_tx:ssv_tx_once_1'))).toBe(true);

    const purchasesRepo = new PurchasesRepository(state.db);
    expect(await purchasesRepo.isCreditPackProcessed('GPA.1234-5678', 'tok_secret_replay')).toBe(true);

    const ssvReplay = await qm.recordSsvReward({
      installationId: 'user_del_1',
      transactionId: 'ssv_tx_once_1',
      keyId: 1,
    });
    expect(ssvReplay.success).toBe(false);
    expect(ssvReplay.reason).toBe('DUPLICATE_TRANSACTION');
  });

  it('HIGH-02: billing and streak routes reject missing X-App-Instance-Id (no anonymous_default sharing)', async () => {
    const env = { ENVIRONMENT: 'test' } as any;
    const endpoints: Array<[string, string, unknown?]> = [
      ['GET', '/v1/subscription/status'],
      ['POST', '/v1/purchases/verify', { product_id: 'vibekit_pro_monthly', purchase_token: 'tok_abc' }],
      ['POST', '/v1/purchases/credit-pack', { product_id: 'vibekit_credits_50', purchase_token: 'tok_abc' }],
      ['GET', '/v1/streak'],
      ['POST', '/v1/streak/checkin', { action: 'generate' }],
      ['POST', '/v1/streak/claim-milestone', { milestone_day: 3 }],
      ['POST', '/v1/streak/earn-freeze', {}],
    ];
    for (const [method, path, body] of endpoints) {
      const res = await app.request(
        path,
        {
          method,
          headers: body ? { 'Content-Type': 'application/json' } : undefined,
          body: body ? JSON.stringify(body) : undefined,
        },
        env
      );
      expect(res.status, `${method} ${path}`).toBe(401);
    }
  });

  it('HIGH-03: POST /v1/streak/checkin requires a verified generation in production', async () => {
    const state = createAuditMockD1();
    const env = { ENVIRONMENT: 'production', DB: state.db } as any;

    const forged = await app.request(
      '/v1/streak/checkin',
      {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', 'X-App-Instance-Id': 'streak_forger_1' },
        body: JSON.stringify({ action: 'generate' }),
      },
      env
    );
    expect(forged.status).toBe(400);
    expect(((await forged.json()) as any).error.code).toBe('GENERATION_REQUIRED');
  });

  it('HIGH-04: resolveReferrerInstallationId rejects raw installation_id in production mode', async () => {
    const state = createAuditMockD1();
    state.installations.set('inst_raw_uuid_1', {
      id: 'inst_raw_uuid_1',
      is_pro: 0,
      pro_expires_at: null,
      referral_code: 'RVVALIDCODE1',
    });
    const repo = new ReferralsRepository(state.db);
    expect(await repo.resolveReferrerInstallationId('inst_raw_uuid_1', false)).toBeNull();
    expect(await repo.resolveReferrerInstallationId('RVVALIDCODE1', false)).toBe('inst_raw_uuid_1');
    expect(await repo.resolveReferrerInstallationId('inst_raw_uuid_1', true)).toBe('inst_raw_uuid_1');
  });

  it('MED-01: reserveCreditWithDate returns cycleId and refundCredit decrements the exact cycle', async () => {
    const state = createAuditMockD1();
    const futureIso = new Date(Date.now() + 7 * 86400000).toISOString();
    state.installations.set('pro_cycle_u1', {
      id: 'pro_cycle_u1',
      is_pro: 1,
      pro_expires_at: futureIso,
      referral_code: null,
    });
    state.proCycles.push({
      id: 'pcu_exact_1',
      installation_id: 'pro_cycle_u1',
      cycle_start: new Date(Date.now() - 86400000).toISOString(),
      cycle_end: futureIso,
      credits_used: 10,
    });

    const qm = new QuotaManager({ ENVIRONMENT: 'production', DB: state.db, MONTHLY_PRO_CREDITS: '200' } as any);
    const reserved = await qm.reserveCreditWithDate('pro_cycle_u1');
    expect(reserved?.bucket).toBe('pro');
    expect(reserved?.cycleId).toBe('pcu_exact_1');
    expect(state.proCycles[0]!.credits_used).toBe(11);

    await qm.refundCredit('pro_cycle_u1', 'pro', reserved!.usageDate, reserved!.cycleId);
    expect(state.proCycles[0]!.credits_used).toBe(10);
  });

  it('MED-02: revokeCreditPackAndClawBack flags chargeback shortfall in abuse_signals & admin_audit_log', async () => {
    const state = createAuditMockD1();
    const pack = {
      order_id: 'GPA.CB-9999',
      installation_id: 'cb_user_1',
      product_id: 'vibekit_credits_50',
      credits_granted: 50,
      purchase_token: 'tok_cb_9999',
      revoked_at: null,
    };
    state.creditPacks.push(pack);

    const repo = new PurchasesRepository(state.db);
    const revoked = await repo.revokeCreditPackAndClawBack(pack);
    expect(revoked).toBe(true);
    expect(state.abuseSignals.length).toBe(1);
    expect(state.abuseSignals[0]!.request_count).toBe(50);
    expect(state.auditLogs.length).toBe(1);
    expect(state.auditLogs[0]!.action).toBe('CHARGEBACK_SHORTFALL');
  });
});
