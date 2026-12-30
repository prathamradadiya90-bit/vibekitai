import { Env } from '../types';
import { isNeonDatabase } from '../db/neon_d1_adapter';
import { sha256Hex } from '../security/play_integrity';

export interface QuotaStatus {
  free_credits_remaining: number;
  rewarded_credits_remaining: number;
  total_credits_remaining: number;
  is_pro: boolean;
  pro_credits_remaining: number;
  pro_cycle_resets_at: string | null;
  rewarded_ads_watched_today: number;
  max_rewarded_ads_per_day: number;
  reset_at_utc: string;
}

interface MemoryQuotaEntry {
  date: string;
  freeUsed: number;
  rewardedEarned: number;
  rewardedAdsWatched: number;
  freezeAdsWatched?: number;
  rewardReceipts?: Set<string>;
}

const memoryUsageStore = new Map<string, MemoryQuotaEntry>();
const MAX_MEMORY_ENTRIES = 2000;

export type CreditBucket = 'free' | 'rewarded' | 'pro';

function pruneMemoryUsageStore(today: string): void {
  if (memoryUsageStore.size <= MAX_MEMORY_ENTRIES) return;
  for (const [k, v] of memoryUsageStore.entries()) {
    if (v.date !== today) memoryUsageStore.delete(k);
    if (memoryUsageStore.size <= MAX_MEMORY_ENTRIES) return;
  }
  for (const k of memoryUsageStore.keys()) {
    memoryUsageStore.delete(k);
    if (memoryUsageStore.size <= MAX_MEMORY_ENTRIES / 2) break;
  }
}

export class QuotaManager {
  private db?: D1Database;
  private maxDailyFree: number;
  private maxDailyRewards: number;
  private creditsPerReward: number;
  private monthlyProCredits: number;

  constructor(env: Env) {
    this.db = env.DB;
    const rawFree = parseInt(env.MAX_DAILY_FREE_CREDITS ?? '3', 10);
    const rawRewards = parseInt(env.MAX_DAILY_REWARDS ?? '2', 10);
    const rawPerAd = parseInt(env.REWARD_CREDITS_PER_AD ?? '3', 10);
    const rawPro = parseInt(env.MONTHLY_PRO_CREDITS ?? '200', 10);
    this.maxDailyFree = Number.isFinite(rawFree) ? Math.max(0, rawFree) : 3;
    this.maxDailyRewards = Number.isFinite(rawRewards) ? Math.max(0, rawRewards) : 2;
    this.creditsPerReward = Number.isFinite(rawPerAd) ? Math.max(0, rawPerAd) : 3;
    this.monthlyProCredits = Number.isFinite(rawPro) ? Math.max(0, rawPro) : 200;
  }

  private getTodayUtcString(): string {
    return new Date().toISOString().split('T')[0] ?? '';
  }

  private getTomorrowMidnightUtcString(): string {
    const tomorrow = new Date();
    tomorrow.setUTCDate(tomorrow.getUTCDate() + 1);
    tomorrow.setUTCHours(0, 0, 0, 0);
    return tomorrow.toISOString();
  }

  async getQuotaStatus(installationId: string): Promise<QuotaStatus> {
    const today = this.getTodayUtcString();
    const resetAtUtc = this.getTomorrowMidnightUtcString();

    if (!this.db) {
      pruneMemoryUsageStore(today);
      let entry = memoryUsageStore.get(installationId);
      if (!entry || entry.date !== today) {
        entry = { date: today, freeUsed: 0, rewardedEarned: 0, rewardedAdsWatched: 0 };
        memoryUsageStore.set(installationId, entry);
      }
      const freeRemaining = Math.max(0, this.maxDailyFree - entry.freeUsed);
      const totalRemaining = freeRemaining + entry.rewardedEarned;
      return {
        free_credits_remaining: freeRemaining,
        rewarded_credits_remaining: entry.rewardedEarned,
        total_credits_remaining: totalRemaining,
        is_pro: false,
        pro_credits_remaining: 0,
        pro_cycle_resets_at: null,
        rewarded_ads_watched_today: entry.rewardedAdsWatched,
        max_rewarded_ads_per_day: this.maxDailyRewards,
        reset_at_utc: resetAtUtc,
      };
    }

    await this.db
      .prepare(
        `INSERT INTO installations (id, created_at, last_active_at)
         VALUES (?, ?, ?)
         ON CONFLICT(id) DO UPDATE SET last_active_at = excluded.last_active_at`
      )
      .bind(installationId, new Date().toISOString(), new Date().toISOString())
      .run();

    const inst = await this.db
      .prepare('SELECT is_pro, pro_expires_at FROM installations WHERE id = ?')
      .bind(installationId)
      .first<{ is_pro: number; pro_expires_at: string | null }>();

    let isPro = inst?.is_pro === 1;
    let proCycleResetsAt: string | null = null;
    let proRemaining = 0;
    const nowIso = new Date().toISOString();

    if (isPro && inst?.pro_expires_at && new Date(inst.pro_expires_at) < new Date()) {
      // Expire only truly expired timed rows while preserving future-dated subs & Lifetime passes
      await this.db
        .prepare(
          `UPDATE subscription_entitlements
           SET status = 'EXPIRED'
           WHERE installation_id = ?
             AND status IN ('ACTIVE', 'IN_GRACE_PERIOD', 'CANCELED')
             AND expires_at IS NOT NULL
             AND expires_at < ?
             AND product_id NOT IN ('vibekit_pro_lifetime', 'vibekit_lifetime')`
        )
        .bind(installationId, nowIso)
        .run();

      const activeLifetime = await this.db
        .prepare(
          `SELECT id FROM subscription_entitlements
           WHERE installation_id = ?
             AND (product_id IN ('vibekit_pro_lifetime', 'vibekit_lifetime') OR expires_at IS NULL)
             AND status NOT IN ('REVOKED', 'EXPIRED', 'ON_HOLD', 'PAUSED')
           LIMIT 1`
        )
        .bind(installationId)
        .first<{ id: string }>();

      if (activeLifetime) {
        await this.db
          .prepare('UPDATE installations SET is_pro = 1, pro_expires_at = NULL WHERE id = ?')
          .bind(installationId)
          .run();
      } else {
        isPro = false;
        await this.db
          .prepare('UPDATE installations SET is_pro = 0 WHERE id = ?')
          .bind(installationId)
          .run();
      }
    } else if (isPro && inst?.pro_expires_at) {
      proCycleResetsAt = inst.pro_expires_at;
    }

    if (isPro) {
      const cycle = await this.ensureActiveProCycle(installationId, inst?.pro_expires_at ?? null);
      if (cycle) {
        proCycleResetsAt = cycle.cycle_end;
        proRemaining = Math.max(0, this.monthlyProCredits - cycle.credits_used);
      }
    }

    const usage = await this.db
      .prepare(
        'SELECT free_credits_used, rewarded_ads_watched FROM daily_usage WHERE installation_id = ? AND usage_date = ?'
      )
      .bind(installationId, today)
      .first<{
        free_credits_used: number;
        rewarded_ads_watched: number;
      }>();

    const rewardedRow = await this.db
      .prepare(
        'SELECT COALESCE(SUM(rewarded_credits_earned), 0) AS remaining_rewarded FROM daily_usage WHERE installation_id = ?'
      )
      .bind(installationId)
      .first<{ remaining_rewarded: number }>();

    const freeUsed = usage?.free_credits_used ?? 0;
    const totalAdsWatched = usage?.rewarded_ads_watched ?? 0;
    // Exclude streak-freeze ads from the daily credit-ad cap display when SSV receipts exist
    let freezeAdsToday = 0;
    try {
      const freezeRow = await this.db
        .prepare(
          `SELECT COUNT(*) AS cnt FROM admob_ssv_transactions
           WHERE installation_id = ? AND verified_at >= ? AND ad_network LIKE 'streak_freeze%'`
        )
        .bind(installationId, `${today}T00:00:00.000Z`)
        .first<{ cnt: number }>();
      freezeAdsToday = Math.max(0, freezeRow?.cnt ?? 0);
    } catch {
      freezeAdsToday = 0;
    }
    const adsWatched = Math.max(0, totalAdsWatched - freezeAdsToday);
    const rewardedRemaining = Math.max(0, rewardedRow?.remaining_rewarded ?? 0);

    const freeRemaining = Math.max(0, this.maxDailyFree - freeUsed);
    // Keep free+rewarded total populated accurately; Pro users with exhausted cycle also retain rewarded credits
    const totalRemaining = freeRemaining + rewardedRemaining;

    return {
      free_credits_remaining: freeRemaining,
      rewarded_credits_remaining: rewardedRemaining,
      total_credits_remaining: totalRemaining,
      is_pro: isPro,
      pro_credits_remaining: isPro ? proRemaining : 0,
      pro_cycle_resets_at: proCycleResetsAt,
      rewarded_ads_watched_today: adsWatched,
      max_rewarded_ads_per_day: this.maxDailyRewards,
      reset_at_utc: resetAtUtc,
    };
  }

  private async ensureActiveProCycle(
    installationId: string,
    proExpiresAt: string | null
  ): Promise<{ id: string; credits_used: number; cycle_start: string; cycle_end: string } | null> {
    if (!this.db) return null;
    const nowIso = new Date().toISOString();

    let cycle = await this.db
      .prepare(
        `SELECT id, credits_used, cycle_start, cycle_end
         FROM pro_cycle_usage
         WHERE installation_id = ? AND cycle_end > ?
         ORDER BY cycle_end ASC LIMIT 1`
      )
      .bind(installationId, nowIso)
      .first<{ id: string; credits_used: number; cycle_start: string; cycle_end: string }>();

    if (!cycle) {
      const monthEnd = new Date(Date.now() + 30 * 86400000);
      const entitlementEnd = proExpiresAt ? new Date(proExpiresAt) : null;
      if (entitlementEnd && entitlementEnd.getTime() <= Date.now()) {
        return null;
      }
      const cycleStart = nowIso;
      const cycleEnd = (entitlementEnd && entitlementEnd < monthEnd ? entitlementEnd : monthEnd).toISOString();
      // Deterministic daily-bucket ID handles concurrent minute-boundary inserts;
      // if an earlier same-day cycle already expired (e.g. sandbox renewal), use a fresh ID.
      const dayBucket = nowIso.slice(0, 10);
      let cycleId = `pcu_${installationId}_${dayBucket}`;

      const insertRes = await this.db
        .prepare(
          `INSERT INTO pro_cycle_usage (id, installation_id, cycle_start, cycle_end, credits_used, updated_at)
           VALUES (?, ?, ?, ?, 0, ?)
           ON CONFLICT(id) DO NOTHING`
        )
        .bind(cycleId, installationId, cycleStart, cycleEnd, nowIso)
        .run();

      cycle = await this.db
        .prepare(
          `SELECT id, credits_used, cycle_start, cycle_end
           FROM pro_cycle_usage
           WHERE installation_id = ? AND cycle_end > ?
           ORDER BY cycle_end ASC LIMIT 1`
        )
        .bind(installationId, nowIso)
        .first<{ id: string; credits_used: number; cycle_start: string; cycle_end: string }>();

      if (!cycle && (insertRes.meta?.changes ?? 0) === 0) {
        cycleId = `pcu_${installationId}_${dayBucket}_${Date.now()}`;
        await this.db
          .prepare(
            `INSERT INTO pro_cycle_usage (id, installation_id, cycle_start, cycle_end, credits_used, updated_at)
             VALUES (?, ?, ?, ?, 0, ?)
             ON CONFLICT(id) DO NOTHING`
          )
          .bind(cycleId, installationId, cycleStart, cycleEnd, nowIso)
          .run();
        cycle = { id: cycleId, credits_used: 0, cycle_start: cycleStart, cycle_end: cycleEnd };
      } else if (!cycle) {
        cycle = { id: cycleId, credits_used: 0, cycle_start: cycleStart, cycle_end: cycleEnd };
      }
    }

    return cycle;
  }

  async hasAvailableCredits(installationId: string): Promise<boolean> {
    const quota = await this.getQuotaStatus(installationId);
    if (quota.is_pro) {
      return quota.pro_credits_remaining > 0 || quota.rewarded_credits_remaining > 0;
    }
    return quota.total_credits_remaining > 0;
  }

  async deductCredit(installationId: string): Promise<boolean> {
    return (await this.reserveCredit(installationId)) !== null;
  }

  async reserveCredit(installationId: string): Promise<CreditBucket | null> {
    const reserved = await this.reserveCreditWithDate(installationId);
    return reserved ? reserved.bucket : null;
  }

  /**
   * Atomically reserves 1 credit before expensive AI generation and records the UTC date
   * reserved so cross-midnight failures refund accurately to the debited day.
   */
  async reserveCreditWithDate(
    installationId: string
  ): Promise<{ bucket: CreditBucket; usageDate: string; cycleId?: string } | null> {
    const today = this.getTodayUtcString();
    const nowIso = new Date().toISOString();

    if (!this.db) {
      pruneMemoryUsageStore(today);
      let entry = memoryUsageStore.get(installationId);
      if (!entry || entry.date !== today) {
        entry = { date: today, freeUsed: 0, rewardedEarned: 0, rewardedAdsWatched: 0 };
        memoryUsageStore.set(installationId, entry);
      }
      if (entry.freeUsed < this.maxDailyFree) {
        entry.freeUsed += 1;
        return { bucket: 'free', usageDate: today };
      }
      if (entry.rewardedEarned > 0) {
        entry.rewardedEarned -= 1;
        return { bucket: 'rewarded', usageDate: today };
      }
      return null;
    }

    // 1. Check if user is Pro
    const inst = await this.db
      .prepare('SELECT is_pro, pro_expires_at FROM installations WHERE id = ?')
      .bind(installationId)
      .first<{ is_pro: number; pro_expires_at: string | null }>();

    const isPro = Boolean(inst?.is_pro) && (!inst?.pro_expires_at || new Date(inst.pro_expires_at) > new Date());

    if (isPro) {
      const cycle = await this.ensureActiveProCycle(installationId, inst?.pro_expires_at ?? null);
      if (cycle && this.monthlyProCredits > 0) {
        const proNowIso = new Date().toISOString();
        if (isNeonDatabase(this.db)) {
          const cteRes = await this.db
            .prepare(
              `WITH upd AS (
                 UPDATE pro_cycle_usage
                 SET credits_used = credits_used + 1, updated_at = ?
                 WHERE id = ? AND credits_used < ?
                 RETURNING 1
               ),
               du AS (
                 INSERT INTO daily_usage (id, installation_id, usage_date, pro_credits_used, updated_at)
                 SELECT ?, ?, ?, 1, ?
                 WHERE EXISTS (SELECT 1 FROM upd)
                 ON CONFLICT(installation_id, usage_date) DO UPDATE SET
                   pro_credits_used = daily_usage.pro_credits_used + 1,
                   updated_at = excluded.updated_at
                 RETURNING 1
               )
               SELECT (SELECT COUNT(*) FROM upd) AS updated`
            )
            .bind(
              proNowIso,
              cycle.id,
              this.monthlyProCredits,
              `${installationId}_${today}`,
              installationId,
              today,
              proNowIso
            )
            .first<{ updated: number }>();
          if (Number(cteRes?.updated ?? 0) > 0) {
            return { bucket: 'pro', usageDate: today, cycleId: cycle.id };
          }
        } else {
          const [proResult] = await this.db.batch([
            this.db
              .prepare(
                `UPDATE pro_cycle_usage
                 SET credits_used = credits_used + 1, updated_at = ?
                 WHERE id = ? AND credits_used < ?`
              )
              .bind(proNowIso, cycle.id, this.monthlyProCredits),
            this.db
              .prepare(
                `INSERT INTO daily_usage (id, installation_id, usage_date, pro_credits_used, updated_at)
                 SELECT ?, ?, ?, 1, ? WHERE changes() = 1
                 ON CONFLICT(installation_id, usage_date) DO UPDATE SET
                   pro_credits_used = daily_usage.pro_credits_used + 1,
                   updated_at = excluded.updated_at`
              )
              .bind(`${installationId}_${today}`, installationId, today, proNowIso),
          ]);
          if ((proResult?.meta?.changes ?? 0) > 0) {
            return { bucket: 'pro', usageDate: today, cycleId: cycle.id };
          }
        }
      }
      // Pro monthly allowance exhausted: fall through to purchased credit packs / rewarded credits
    } else if (this.maxDailyFree > 0) {
      // 2. Free user: try atomic deduction from free credits first
      const freeUpdate = await this.db
        .prepare(
          `UPDATE daily_usage
           SET free_credits_used = free_credits_used + 1, updated_at = ?
           WHERE installation_id = ? AND usage_date = ? AND free_credits_used < ?`
        )
        .bind(nowIso, installationId, today, this.maxDailyFree)
        .run();

      if ((freeUpdate.meta?.changes ?? 0) > 0) {
        return { bucket: 'free', usageDate: today };
      }

      // First credit of the day attempt
      try {
        const insertResult = await this.db
          .prepare(
            `INSERT INTO daily_usage (id, installation_id, usage_date, free_credits_used, updated_at)
             VALUES (?, ?, ?, 1, ?)`
          )
          .bind(`${installationId}_${today}`, installationId, today, nowIso)
          .run();
        if ((insertResult.meta?.changes ?? 0) > 0) {
          return { bucket: 'free', usageDate: today };
        }
      } catch {
        const retryUpdate = await this.db
          .prepare(
            `UPDATE daily_usage
             SET free_credits_used = free_credits_used + 1, updated_at = ?
             WHERE installation_id = ? AND usage_date = ? AND free_credits_used < ?`
          )
          .bind(nowIso, installationId, today, this.maxDailyFree)
          .run();
        if ((retryUpdate.meta?.changes ?? 0) > 0) {
          return { bucket: 'free', usageDate: today };
        }
      }
    }

    // 3. Deduct from persistent rewarded / credit-pack / referral credits across dates
    const candidateRows = await this.db
      .prepare(
        'SELECT usage_date FROM daily_usage WHERE installation_id = ? AND rewarded_credits_earned > 0 ORDER BY usage_date ASC LIMIT 10'
      )
      .bind(installationId)
      .all<{ usage_date: string }>();

    for (const candidateRow of candidateRows.results ?? []) {
      const rewardedUpdate = await this.db
        .prepare(
          `UPDATE daily_usage
           SET rewarded_credits_earned = rewarded_credits_earned - 1, updated_at = ?
           WHERE installation_id = ? AND usage_date = ? AND rewarded_credits_earned > 0`
        )
        .bind(nowIso, installationId, candidateRow.usage_date)
        .run();

      if ((rewardedUpdate.meta?.changes ?? 0) > 0) {
        return { bucket: 'rewarded', usageDate: candidateRow.usage_date };
      }
    }

    return null;
  }

  /**
   * Refunds a previously reserved credit to the exact UTC date debited when AI generation fails.
   */
  async refundCredit(
    installationId: string,
    bucket: CreditBucket,
    reservedUsageDate?: string,
    cycleId?: string
  ): Promise<void> {
    const targetDate = reservedUsageDate || this.getTodayUtcString();
    const nowIso = new Date().toISOString();

    if (!this.db) {
      const entry = memoryUsageStore.get(installationId);
      if (!entry || entry.date !== targetDate) return;
      if (bucket === 'free' && entry.freeUsed > 0) {
        entry.freeUsed -= 1;
      } else if (bucket === 'rewarded') {
        entry.rewardedEarned += 1;
      }
      return;
    }

    try {
      if (bucket === 'pro') {
        await this.db
          .prepare(
            cycleId
              ? `UPDATE pro_cycle_usage
                 SET credits_used = MAX(0, credits_used - 1), updated_at = ?
                 WHERE id = ? AND installation_id = ?`
              : `UPDATE pro_cycle_usage
                 SET credits_used = MAX(0, credits_used - 1), updated_at = ?
                 WHERE id = (
                   SELECT id FROM pro_cycle_usage
                   WHERE installation_id = ? AND cycle_start <= ? AND cycle_end > ?
                   ORDER BY cycle_end ASC LIMIT 1
                 )`
          )
          .bind(
            ...(cycleId
              ? [nowIso, cycleId, installationId]
              : [nowIso, installationId, nowIso, nowIso])
          )
          .run();
        await this.db
          .prepare(
            `UPDATE daily_usage
             SET pro_credits_used = MAX(0, pro_credits_used - 1), updated_at = ?
             WHERE installation_id = ? AND usage_date = ?`
          )
          .bind(nowIso, installationId, targetDate)
          .run();
      } else if (bucket === 'free') {
        await this.db
          .prepare(
            `UPDATE daily_usage
             SET free_credits_used = MAX(0, free_credits_used - 1), updated_at = ?
             WHERE installation_id = ? AND usage_date = ?`
          )
          .bind(nowIso, installationId, targetDate)
          .run();
      } else if (bucket === 'rewarded') {
        await this.db
          .prepare(
            `INSERT INTO daily_usage (id, installation_id, usage_date, rewarded_credits_earned, updated_at)
             VALUES (?, ?, ?, 1, ?)
             ON CONFLICT(installation_id, usage_date) DO UPDATE SET
               rewarded_credits_earned = daily_usage.rewarded_credits_earned + 1,
               updated_at = excluded.updated_at`
          )
          .bind(`${installationId}_${targetDate}`, installationId, targetDate, nowIso)
          .run();
      }
    } catch (err) {
      console.warn('Credit refund failed (non-fatal):', err);
    }
  }

  async grantBonusCredits(installationId: string, credits: number): Promise<void> {
    if (credits <= 0) return;
    const today = this.getTodayUtcString();
    const nowIso = new Date().toISOString();
    if (!this.db) {
      pruneMemoryUsageStore(today);
      let entry = memoryUsageStore.get(installationId);
      if (!entry || entry.date !== today) {
        entry = { date: today, freeUsed: 0, rewardedEarned: 0, rewardedAdsWatched: 0 };
        memoryUsageStore.set(installationId, entry);
      }
      entry.rewardedEarned += credits;
      return;
    }

    await this.db
      .prepare(
        `INSERT INTO daily_usage (id, installation_id, usage_date, rewarded_credits_earned, updated_at)
         VALUES (?, ?, ?, ?, ?)
         ON CONFLICT(installation_id, usage_date) DO UPDATE SET
           rewarded_credits_earned = daily_usage.rewarded_credits_earned + excluded.rewarded_credits_earned,
           updated_at = excluded.updated_at`
      )
      .bind(`${installationId}_${today}`, installationId, today, credits, nowIso)
      .run();
  }

  async createAdNonce(installationId: string): Promise<string> {
    const nonce = `nonce_${Date.now()}_${Math.random().toString(36).substring(2, 12)}`;
    const now = new Date();
    const expiresAt = new Date(now.getTime() + 10 * 60 * 1000);

    if (this.db) {
      await this.db
        .prepare(
          `INSERT INTO installations (id, created_at, last_active_at)
           VALUES (?, ?, ?)
           ON CONFLICT(id) DO UPDATE SET last_active_at = excluded.last_active_at`
        )
        .bind(installationId, now.toISOString(), now.toISOString())
        .run();

      await this.db
        .prepare(
          `INSERT INTO ad_nonces (nonce, installation_id, created_at, expires_at)
           VALUES (?, ?, ?, ?)`
        )
        .bind(nonce, installationId, now.toISOString(), expiresAt.toISOString())
        .run();
    }

    return nonce;
  }

  /**
   * Returns total verified rewarded ads watched today (including streak-freeze ads).
   */
  async getTotalRewardedAdsWatchedToday(installationId: string): Promise<number> {
    const today = this.getTodayUtcString();
    if (!this.db) {
      const entry = memoryUsageStore.get(installationId);
      if (!entry || entry.date !== today) return 0;
      return entry.rewardedAdsWatched + (entry.freezeAdsWatched ?? 0);
    }
    const usage = await this.db
      .prepare(
        'SELECT rewarded_ads_watched FROM daily_usage WHERE installation_id = ? AND usage_date = ?'
      )
      .bind(installationId, today)
      .first<{ rewarded_ads_watched: number }>();
    return usage?.rewarded_ads_watched ?? 0;
  }

  /**
   * Returns verified streak-freeze rewarded ads watched today (strictly excluding credit ads
   * so one normal credit ad cannot be double-dipped for both +3 credits and a streak freeze).
   */
  async getFreezeAdsWatchedToday(installationId: string): Promise<number> {
    const today = this.getTodayUtcString();
    if (!this.db) {
      const entry = memoryUsageStore.get(installationId);
      if (!entry || entry.date !== today) return 0;
      return entry.freezeAdsWatched ?? 0;
    }
    const freezeRow = await this.db
      .prepare(
        `SELECT COUNT(*) AS cnt FROM admob_ssv_transactions
         WHERE installation_id = ? AND verified_at >= ? AND ad_network LIKE 'streak_freeze%'`
      )
      .bind(installationId, `${today}T00:00:00.000Z`)
      .first<{ cnt: number }>();
    return Math.max(0, freezeRow?.cnt ?? 0);
  }

  // Verified AdMob SSV Reward Granting (commits receipt, credits, and nonce atomically)
  async recordSsvReward(params: {
    installationId: string;
    transactionId: string;
    rewardId?: string;
    keyId: number;
    adNetwork?: string;
    nonce?: string;
    isStreakFreeze?: boolean;
  }): Promise<{ success: boolean; reason?: string }> {
    const maxFreezeAds = 1;
    if (params.isStreakFreeze ? maxFreezeAds <= 0 : this.maxDailyRewards <= 0) {
      return { success: false, reason: 'DAILY_REWARD_LIMIT_REACHED' };
    }

    if (!this.db) {
      const today = this.getTodayUtcString();
      pruneMemoryUsageStore(today);
      let entry = memoryUsageStore.get(params.installationId);
      if (!entry || entry.date !== today) {
        entry = { date: today, freeUsed: 0, rewardedEarned: 0, rewardedAdsWatched: 0, freezeAdsWatched: 0 };
        memoryUsageStore.set(params.installationId, entry);
      }
      const receipts = (entry.rewardReceipts ??= new Set<string>());
      const transactionKey = `tx:${params.transactionId}`;
      const rewardKey = params.rewardId ? `reward:${params.rewardId}` : undefined;
      if (receipts.has(transactionKey) || (rewardKey && receipts.has(rewardKey))) {
        return { success: false, reason: 'DUPLICATE_TRANSACTION' };
      }
      if (params.isStreakFreeze) {
        const watchedFreezes = entry.freezeAdsWatched ?? 0;
        if (watchedFreezes >= maxFreezeAds) {
          return { success: false, reason: 'DAILY_REWARD_LIMIT_REACHED' };
        }
        receipts.add(transactionKey);
        if (rewardKey) receipts.add(rewardKey);
        entry.freezeAdsWatched = watchedFreezes + 1;
      } else {
        if (entry.rewardedAdsWatched >= this.maxDailyRewards) {
          return { success: false, reason: 'DAILY_REWARD_LIMIT_REACHED' };
        }
        receipts.add(transactionKey);
        if (rewardKey) receipts.add(rewardKey);
        entry.rewardedAdsWatched += 1;
        entry.rewardedEarned += this.creditsPerReward;
      }
      return { success: true };
    }

    const { installationId, transactionId, rewardId, keyId, nonce } = params;
    try {
      const txHash = await sha256Hex(`ssv_tx:${transactionId}`);
      const replayed = await this.db
        .prepare('SELECT hash FROM replay_ledger WHERE hash = ? LIMIT 1')
        .bind(txHash)
        .first();
      if (replayed) {
        return { success: false, reason: 'DUPLICATE_TRANSACTION' };
      }
    } catch {
      // Ignore when replay_ledger table is not present in older minimal test schemas
    }
    const rawNetwork = (params.adNetwork || 'admob').slice(0, 48);
    const storedNetwork = params.isStreakFreeze
      ? `streak_freeze:${rawNetwork}`.slice(0, 64)
      : rawNetwork;
    const today = this.getTodayUtcString();
    const todayStartIso = `${today}T00:00:00.000Z`;
    const nowIso = new Date().toISOString();
    const creditsGrant = params.isStreakFreeze ? 0 : this.creditsPerReward;
    const categoryCap = params.isStreakFreeze ? maxFreezeAds : this.maxDailyRewards;
    const capCondition = params.isStreakFreeze
      ? `(SELECT COUNT(*) FROM admob_ssv_transactions
          WHERE installation_id = ? AND verified_at >= ? AND ad_network LIKE 'streak_freeze%') < ?`
      : `(SELECT COUNT(*) FROM admob_ssv_transactions
          WHERE installation_id = ? AND verified_at >= ? AND (ad_network IS NULL OR ad_network NOT LIKE 'streak_freeze%')) < ?`;

    if (isNeonDatabase(this.db)) {
      // Statement 1 acquires a row-level lock on installations inside the transaction;
      // Statement 2 then takes a fresh READ COMMITTED snapshot so concurrent SSV callbacks
      // cannot race past the daily cap check, while committing receipt, credits, and nonce atomically.
      const [, cteRes] = await this.db.batch<{ inserted: number }>([
        this.db
          .prepare(
            `INSERT INTO installations (id, created_at, last_active_at)
             VALUES (?, ?, ?)
             ON CONFLICT(id) DO UPDATE SET last_active_at = excluded.last_active_at`
          )
          .bind(installationId, nowIso, nowIso),
        this.db
          .prepare(
            `WITH tx AS (
               INSERT INTO admob_ssv_transactions
                 (transaction_id, installation_id, reward_id, key_id, verified_at, ad_network)
               SELECT ?, ?, ?, ?, ?, ?
               WHERE ${capCondition}
                 AND (?::text IS NULL OR EXISTS (
                   SELECT 1 FROM ad_nonces
                   WHERE nonce = ? AND installation_id = ? AND used_at IS NULL AND expires_at >= ?
                 ))
               ON CONFLICT DO NOTHING
               RETURNING 1
             ),
             upd AS (
               INSERT INTO daily_usage
                 (id, installation_id, usage_date, rewarded_credits_earned, rewarded_ads_watched, updated_at)
               SELECT ?, ?, ?, ?, 1, ?
               WHERE EXISTS (SELECT 1 FROM tx)
               ON CONFLICT(installation_id, usage_date) DO UPDATE SET
                 rewarded_credits_earned = daily_usage.rewarded_credits_earned + excluded.rewarded_credits_earned,
                 rewarded_ads_watched = daily_usage.rewarded_ads_watched + 1,
                 updated_at = excluded.updated_at
               RETURNING 1
             ),
             n AS (
               UPDATE ad_nonces
               SET used_at = ?
               WHERE EXISTS (SELECT 1 FROM tx) AND ?::text IS NOT NULL AND nonce = ? AND installation_id = ?
               RETURNING 1
             )
             SELECT (SELECT COUNT(*) FROM tx) AS inserted`
          )
          .bind(
            transactionId,
            installationId,
            rewardId ?? null,
            keyId,
            nowIso,
            storedNetwork,
            installationId,
            todayStartIso,
            categoryCap,
            nonce ?? null,
            nonce ?? null,
            installationId,
            nowIso,
            `${installationId}_${today}`,
            installationId,
            today,
            creditsGrant,
            nowIso,
            nowIso,
            nonce ?? null,
            nonce ?? null,
            installationId
          ),
      ]);

      const inserted = Number(cteRes?.results?.[0]?.inserted ?? 0);
      if (inserted > 0) {
        return { success: true };
      }
    } else {
      // Atomic SQLite/D1 batch commits receipt, balance, and nonce together
      const statements: D1PreparedStatement[] = [
        this.db
          .prepare(
            `INSERT INTO installations (id, created_at, last_active_at)
             VALUES (?, ?, ?)
             ON CONFLICT(id) DO UPDATE SET last_active_at = excluded.last_active_at`
          )
          .bind(installationId, nowIso, nowIso),
        this.db
          .prepare(
            `INSERT INTO admob_ssv_transactions
               (transaction_id, installation_id, reward_id, key_id, verified_at, ad_network)
             SELECT ?, ?, ?, ?, ?, ?
             WHERE ${capCondition}
               AND (? IS NULL OR EXISTS (
                 SELECT 1 FROM ad_nonces
                 WHERE nonce = ? AND installation_id = ? AND used_at IS NULL AND expires_at >= ?
               ))
             ON CONFLICT DO NOTHING`
          )
          .bind(
            transactionId,
            installationId,
            rewardId ?? null,
            keyId,
            nowIso,
            storedNetwork,
            installationId,
            todayStartIso,
            categoryCap,
            nonce ?? null,
            nonce ?? null,
            installationId,
            nowIso
          ),
        this.db
          .prepare(
            `INSERT INTO daily_usage
               (id, installation_id, usage_date, rewarded_credits_earned, rewarded_ads_watched, updated_at)
             SELECT ?, ?, ?, ?, 1, ? WHERE changes() = 1
             ON CONFLICT(installation_id, usage_date) DO UPDATE SET
               rewarded_credits_earned = daily_usage.rewarded_credits_earned + excluded.rewarded_credits_earned,
               rewarded_ads_watched = daily_usage.rewarded_ads_watched + 1,
               updated_at = excluded.updated_at`
          )
          .bind(`${installationId}_${today}`, installationId, today, creditsGrant, nowIso),
      ];
      if (nonce) {
        statements.push(
          this.db
            .prepare(
              'UPDATE ad_nonces SET used_at = ? WHERE changes() = 1 AND nonce = ? AND installation_id = ?'
            )
            .bind(nowIso, nonce, installationId)
        );
      }
      const [, receipt] = await this.db.batch(statements);
      if (receipt?.meta?.changes) {
        return { success: true };
      }
    }

    const duplicate = rewardId
      ? await this.db
          .prepare(
            `SELECT transaction_id FROM admob_ssv_transactions
             WHERE transaction_id = ? OR (installation_id = ? AND reward_id = ?)`
          )
          .bind(transactionId, installationId, rewardId)
          .first()
      : await this.db
          .prepare('SELECT transaction_id FROM admob_ssv_transactions WHERE transaction_id = ?')
          .bind(transactionId)
          .first();
    if (duplicate) {
      return { success: false, reason: 'DUPLICATE_TRANSACTION' };
    }

    const countRow = await this.db
      .prepare(
        params.isStreakFreeze
          ? `SELECT COUNT(*) AS cnt FROM admob_ssv_transactions
             WHERE installation_id = ? AND verified_at >= ? AND ad_network LIKE 'streak_freeze%'`
          : `SELECT COUNT(*) AS cnt FROM admob_ssv_transactions
             WHERE installation_id = ? AND verified_at >= ? AND (ad_network IS NULL OR ad_network NOT LIKE 'streak_freeze%')`
      )
      .bind(installationId, todayStartIso)
      .first<{ cnt: number }>();

    if ((countRow?.cnt ?? 0) >= categoryCap) {
      return { success: false, reason: 'DAILY_REWARD_LIMIT_REACHED' };
    }
    return { success: false, reason: 'INVALID_OR_EXPIRED_NONCE' };
  }

  /**
   * Records a Google-verified entitlement while protecting active Lifetime passes
   * from having their `pro_expires_at = NULL` overwritten by an older timed sub.
   */
  async activatePro(
    installationId: string,
    productId: string,
    purchaseToken: string,
    orderId: string | null,
    expiresAt: string | null,
    status: 'ACTIVE' | 'IN_GRACE_PERIOD' | 'CANCELED' = 'ACTIVE'
  ): Promise<void> {
    if (!this.db) return;

    const nowIso = new Date().toISOString();

    const previous = await this.db
      .prepare('SELECT installation_id FROM subscription_entitlements WHERE purchase_token = ?')
      .bind(purchaseToken)
      .first<{ installation_id: string }>();

    const existingLifetime = await this.db
      .prepare(
        `SELECT id FROM subscription_entitlements
         WHERE installation_id = ?
           AND (product_id IN ('vibekit_pro_lifetime', 'vibekit_lifetime') OR expires_at IS NULL)
           AND status NOT IN ('REVOKED', 'EXPIRED', 'ON_HOLD', 'PAUSED')
         LIMIT 1`
      )
      .bind(installationId)
      .first<{ id: string }>();

    const isLifetimePurchase =
      expiresAt === null || productId === 'vibekit_pro_lifetime' || productId === 'vibekit_lifetime';
    const effectiveExpiresAt = existingLifetime || isLifetimePurchase ? null : expiresAt;

    await this.db
      .prepare(
        `INSERT INTO installations (id, created_at, last_active_at, is_pro, pro_expires_at)
         VALUES (?, ?, ?, 1, ?)
         ON CONFLICT(id) DO UPDATE SET
           is_pro = 1,
           pro_expires_at = CASE WHEN excluded.pro_expires_at IS NULL THEN NULL ELSE COALESCE(excluded.pro_expires_at, installations.pro_expires_at) END,
           last_active_at = excluded.last_active_at`
      )
      .bind(installationId, nowIso, nowIso, effectiveExpiresAt)
      .run();

    await this.db
      .prepare(
        `INSERT INTO subscription_entitlements (id, installation_id, product_id, purchase_token, order_id, status, verified_at, expires_at)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?)
         ON CONFLICT(purchase_token) DO UPDATE SET
           installation_id = excluded.installation_id,
           product_id = excluded.product_id,
           order_id = COALESCE(excluded.order_id, subscription_entitlements.order_id),
           status = excluded.status,
           expires_at = excluded.expires_at,
           verified_at = excluded.verified_at`
      )
      .bind(
        `sub_${Date.now()}_${Math.random().toString(36).substring(7)}`,
        installationId,
        productId,
        purchaseToken,
        orderId,
        status,
        nowIso,
        expiresAt
      )
      .run();

    if (previous && previous.installation_id !== installationId) {
      await this.db
        .prepare(
          `UPDATE installations SET is_pro = 0
           WHERE id = ? AND NOT EXISTS (
             SELECT 1 FROM subscription_entitlements
             WHERE installation_id = ?
               AND status NOT IN ('REVOKED', 'EXPIRED', 'ON_HOLD', 'PAUSED')
               AND (
                 product_id IN ('vibekit_pro_lifetime', 'vibekit_lifetime')
                 OR expires_at IS NULL
                 OR expires_at > ?
               )
           )`
        )
        .bind(previous.installation_id, previous.installation_id, nowIso)
        .run();
    }
  }

  async handleSubscriptionLifecycleUpdate(params: {
    purchaseToken: string;
    status: 'ACTIVE' | 'IN_GRACE_PERIOD' | 'ON_HOLD' | 'PAUSED' | 'CANCELED' | 'EXPIRED' | 'REVOKED';
    expiresAt?: string;
  }): Promise<void> {
    if (!this.db) return;

    const sub = await this.db
      .prepare('SELECT installation_id, product_id FROM subscription_entitlements WHERE purchase_token = ?')
      .bind(params.purchaseToken)
      .first<{ installation_id: string; product_id: string }>();

    if (!sub) return;

    const isPro =
      params.status === 'ACTIVE' || params.status === 'IN_GRACE_PERIOD' || params.status === 'CANCELED';

    await this.db
      .prepare(
        `UPDATE subscription_entitlements
         SET status = ?, expires_at = COALESCE(?, expires_at)
         WHERE purchase_token = ?`
      )
      .bind(params.status, params.expiresAt || null, params.purchaseToken)
      .run();

    if (isPro) {
      const activeLifetime = await this.db
        .prepare(
          `SELECT id FROM subscription_entitlements
           WHERE installation_id = ?
             AND (product_id IN ('vibekit_pro_lifetime', 'vibekit_lifetime') OR expires_at IS NULL)
             AND status NOT IN ('REVOKED', 'EXPIRED', 'ON_HOLD', 'PAUSED')
           LIMIT 1`
        )
        .bind(sub.installation_id)
        .first<{ id: string }>();

      const nextExpires = activeLifetime ? null : params.expiresAt || null;
      await this.db
        .prepare(
          `UPDATE installations
           SET is_pro = 1,
               pro_expires_at = CASE WHEN ? = 1 THEN NULL ELSE COALESCE(?, pro_expires_at) END
           WHERE id = ?`
        )
        .bind(activeLifetime ? 1 : 0, nextExpires, sub.installation_id)
        .run();
    } else {
      await this.db
        .prepare(
          `UPDATE installations SET is_pro = 0
           WHERE id = ? AND NOT EXISTS (
             SELECT 1 FROM subscription_entitlements
             WHERE installation_id = ?
               AND purchase_token != ?
               AND status NOT IN ('REVOKED', 'EXPIRED', 'ON_HOLD', 'PAUSED')
               AND (
                 product_id IN ('vibekit_pro_lifetime', 'vibekit_lifetime')
                 OR expires_at IS NULL
                 OR expires_at > ?
               )
           )`
        )
        .bind(sub.installation_id, sub.installation_id, params.purchaseToken, new Date().toISOString())
        .run();
    }
  }

  async deleteUserData(installationId: string): Promise<void> {
    memoryUsageStore.delete(installationId);
    if (!this.db) return;

    // CRIT-02: Preserve detached non-PII SHA-256 replay hashes before erasing user rows
    // so deleting an account cannot allow replaying paid credit packs or SSV receipts.
    const nowIso = new Date().toISOString();
    try {
      const [packs, ssvTxs] = await Promise.all([
        this.db
          .prepare('SELECT order_id, purchase_token FROM credit_pack_purchases WHERE installation_id = ?')
          .bind(installationId)
          .all<{ order_id: string; purchase_token: string }>(),
        this.db
          .prepare('SELECT transaction_id FROM admob_ssv_transactions WHERE installation_id = ?')
          .bind(installationId)
          .all<{ transaction_id: string }>(),
      ]);
      const ledgerStmts: D1PreparedStatement[] = [];
      for (const pack of packs.results ?? []) {
        if (pack.order_id) {
          ledgerStmts.push(
            this.db
              .prepare(
                'INSERT INTO replay_ledger (hash, kind, created_at) VALUES (?, ?, ?) ON CONFLICT(hash) DO NOTHING'
              )
              .bind(await sha256Hex(`credit_order:${pack.order_id}`), 'credit_order', nowIso)
          );
        }
        if (pack.purchase_token) {
          ledgerStmts.push(
            this.db
              .prepare(
                'INSERT INTO replay_ledger (hash, kind, created_at) VALUES (?, ?, ?) ON CONFLICT(hash) DO NOTHING'
              )
              .bind(await sha256Hex(`credit_token:${pack.purchase_token}`), 'credit_token', nowIso)
          );
        }
      }
      for (const tx of ssvTxs.results ?? []) {
        if (tx.transaction_id) {
          ledgerStmts.push(
            this.db
              .prepare(
                'INSERT INTO replay_ledger (hash, kind, created_at) VALUES (?, ?, ?) ON CONFLICT(hash) DO NOTHING'
              )
              .bind(await sha256Hex(`ssv_tx:${tx.transaction_id}`), 'ssv_tx', nowIso)
          );
        }
      }
      if (ledgerStmts.length > 0) {
        await this.db.batch(ledgerStmts);
      }
    } catch {
      // Ignore only when replay_ledger table is not yet migrated in older unit-test DBs
    }

    await this.db.batch([
      this.db.prepare('DELETE FROM idempotency_keys WHERE installation_id = ?').bind(installationId),
      this.db.prepare('DELETE FROM pro_cycle_usage WHERE installation_id = ?').bind(installationId),
      this.db.prepare('DELETE FROM admob_ssv_transactions WHERE installation_id = ?').bind(installationId),
      this.db.prepare('DELETE FROM ad_nonces WHERE installation_id = ?').bind(installationId),
      this.db.prepare('DELETE FROM daily_usage WHERE installation_id = ?').bind(installationId),
      this.db.prepare('DELETE FROM generation_metadata WHERE installation_id = ?').bind(installationId),
      this.db.prepare('DELETE FROM reward_events WHERE installation_id = ?').bind(installationId),
      this.db
        .prepare(
          `DELETE FROM rtdn_event_log
           WHERE purchase_token IN (
             SELECT purchase_token FROM subscription_entitlements WHERE installation_id = ?
             UNION
             SELECT purchase_token FROM credit_pack_purchases WHERE installation_id = ?
           )`
        )
        .bind(installationId, installationId),
      this.db.prepare('DELETE FROM subscription_entitlements WHERE installation_id = ?').bind(installationId),
      this.db.prepare('DELETE FROM credit_pack_purchases WHERE installation_id = ?').bind(installationId),
      this.db.prepare('DELETE FROM streaks WHERE installation_id = ?').bind(installationId),
      this.db.prepare('DELETE FROM xp_events WHERE installation_id = ?').bind(installationId),
      this.db.prepare('DELETE FROM milestone_claims WHERE installation_id = ?').bind(installationId),
      this.db
        .prepare('DELETE FROM referrals WHERE referrer_installation_id = ? OR referred_installation_id = ?')
        .bind(installationId, installationId),
      this.db.prepare('DELETE FROM feedback_records WHERE installation_id = ?').bind(installationId),
      this.db.prepare('DELETE FROM analytics_events WHERE installation_id = ?').bind(installationId),
      this.db.prepare('DELETE FROM installations WHERE id = ?').bind(installationId),
    ]);
  }

  async reconcileEntitlementsNightly(): Promise<{ checked: number; expired: number }> {
    if (!this.db) return { checked: 0, expired: 0 };

    const nowIso = new Date().toISOString();
    const rows = await this.db
      .prepare(
        `SELECT id, installation_id, product_id, purchase_token, status, expires_at
         FROM subscription_entitlements
         WHERE status IN ('ACTIVE', 'IN_GRACE_PERIOD', 'CANCELED')
           AND expires_at IS NOT NULL
           AND expires_at < ?
           AND product_id NOT IN ('vibekit_pro_lifetime', 'vibekit_lifetime')`
      )
      .bind(nowIso)
      .all<{
        id: string;
        installation_id: string;
        product_id: string;
        purchase_token: string;
        status: string;
        expires_at: string | null;
      }>();

    const activeList = rows.results ?? [];
    let expiredCount = 0;

    for (const sub of activeList) {
      if (sub.expires_at) {
        await this.handleSubscriptionLifecycleUpdate({
          purchaseToken: sub.purchase_token,
          status: 'EXPIRED',
          expiresAt: sub.expires_at,
        });
        expiredCount++;
      }
    }

    return { checked: activeList.length, expired: expiredCount };
  }
}
