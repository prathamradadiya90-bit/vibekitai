import { AnalyticsRepository } from './analytics.repo';

export interface DashboardSummary {
  dau: number;
  wau: number;
  mau: number;
  newInstallsToday: number;
  generations: {
    total: number;
    success: number;
    failed: number;
    safetyRejected: number;
    byCategory: Record<string, number>;
    byTone: Record<string, number>;
    byLanguage: Record<string, number>;
    avgLatencyMs: number;
    p95LatencyMs: number;
  };
  quotas: {
    quotaExceededCount: number;
  };
  ads: {
    rewardedGranted: number;
    estimatedAdRevenueInr: number;
  };
  subscriptions: {
    active: number;
    expired: number;
    canceled: number;
    estimatedSubscriptionRevenueInr: number;
  };
  totalEstimatedRevenueInr: number;
  streaks: {
    range0_2: number;
    range3_6: number;
    range7_13: number;
    range14_29: number;
    range30Plus: number;
  };
  referrals: {
    totalCount: number;
    rewardedCount: number;
  };
  funnel: Record<string, number>;
  dailyHistory: Array<{
    stat_date: string;
    dau: number;
    generations: number;
    failed: number;
    revenue_inr: number;
  }>;
}

export class StatsRepository {
  constructor(private db: D1Database) {}

  public async getDashboardSummary(maxDailyFreeCredits: number = 3): Promise<DashboardSummary> {
    const today = new Date().toISOString().substring(0, 10);
    const now = new Date();

    const sevenDaysAgo = new Date(now.getTime() - 6 * 86400000).toISOString().substring(0, 10);
    const thirtyDaysAgo = new Date(now.getTime() - 29 * 86400000).toISOString().substring(0, 10);
    const todayStartIso = `${today}T00:00:00.000Z`;
    const sevenDaysIso = `${sevenDaysAgo}T00:00:00.000Z`;
    const thirtyDaysIso = `${thirtyDaysAgo}T00:00:00.000Z`;

    // 1. Activity / Active users (DAU, WAU, MAU via installations.last_active_at)
    const [dauRow, wauRow, mauRow, newInstallsRow] = await Promise.all([
      this.db
        .prepare('SELECT COUNT(*) as count FROM installations WHERE last_active_at >= ?')
        .bind(todayStartIso)
        .first<{ count: number }>(),
      this.db
        .prepare('SELECT COUNT(*) as count FROM installations WHERE last_active_at >= ?')
        .bind(sevenDaysIso)
        .first<{ count: number }>(),
      this.db
        .prepare('SELECT COUNT(*) as count FROM installations WHERE last_active_at >= ?')
        .bind(thirtyDaysIso)
        .first<{ count: number }>(),
      this.db
        .prepare('SELECT COUNT(*) as count FROM installations WHERE created_at >= ?')
        .bind(todayStartIso)
        .first<{ count: number }>(),
    ]);

    // 2. Aggregated Generations breakdown (Today via SQL GROUP BY)
    const [genAggRows, latRows] = await Promise.all([
      this.db
        .prepare(
          `SELECT status, category, tone, language, COUNT(*) as count
           FROM generation_metadata
           WHERE created_at >= ?
           GROUP BY status, category, tone, language`
        )
        .bind(todayStartIso)
        .all<{
          status: string;
          category: string;
          tone: string | null;
          language: string | null;
          count: number;
        }>(),
      this.db
        .prepare(
          `SELECT latency_ms
           FROM generation_metadata
           WHERE created_at >= ? AND latency_ms > 0
           ORDER BY latency_ms ASC
           LIMIT 2000`
        )
        .bind(todayStartIso)
        .all<{ latency_ms: number }>(),
    ]);

    let totalGenerations = 0;
    let success = 0;
    let failed = 0;
    let safetyRejected = 0;
    const byCategory: Record<string, number> = {};
    const byTone: Record<string, number> = {};
    const byLanguage: Record<string, number> = {};

    for (const g of genAggRows.results ?? []) {
      const c = g.count ?? 0;
      totalGenerations += c;
      if (g.status === 'success') success += c;
      else if (g.status === 'safety_rejected') safetyRejected += c;
      else failed += c;

      if (g.category) byCategory[g.category] = (byCategory[g.category] ?? 0) + c;
      if (g.tone) byTone[g.tone] = (byTone[g.tone] ?? 0) + c;
      if (g.language) byLanguage[g.language] = (byLanguage[g.language] ?? 0) + c;
    }

    const latencies = (latRows.results ?? []).map((r) => r.latency_ms);
    const avgLatencyMs =
      latencies.length > 0
        ? Math.round(latencies.reduce((a, b) => a + b, 0) / latencies.length)
        : 0;
    const p95Idx = Math.floor(latencies.length * 0.95);
    const p95LatencyMs = latencies.length > 0 ? latencies[p95Idx] ?? avgLatencyMs : 0;

    // 3. Quota Exceeded Signals
    const quotaRow = await this.db
      .prepare(
        `SELECT COUNT(*) as count FROM daily_usage
         WHERE usage_date = ? AND free_credits_used >= ?`
      )
      .bind(today, maxDailyFreeCredits)
      .first<{ count: number }>();

    // 4. Rewarded ads watched
    const adRow = await this.db
      .prepare(
        `SELECT SUM(rewarded_ads_watched) as total_ads
         FROM daily_usage
         WHERE usage_date = ?`
      )
      .bind(today)
      .first<{ total_ads: number | null }>();

    const rewardedGranted = adRow?.total_ads ?? 0;
    const estimatedAdRevenueInr = Math.round(rewardedGranted * 1.5);

    // 5. Subscription Entitlements + Credit Pack Revenue
    const [subRows, packRow] = await Promise.all([
      this.db
        .prepare(
          `SELECT status, product_id, COUNT(*) as count
           FROM subscription_entitlements
           GROUP BY status, product_id`
        )
        .all<{ status: string; product_id: string; count: number }>(),
      this.db
        .prepare(
          `SELECT product_id, COUNT(*) as packs
           FROM credit_pack_purchases
           WHERE revoked_at IS NULL
           GROUP BY product_id`
        )
        .all<{ product_id: string; packs: number }>()
        .catch(() => ({ results: [] as { product_id: string; packs: number }[] })),
    ]);

    let activeSubs = 0;
    let expiredSubs = 0;
    let canceledSubs = 0;
    let estimatedSubscriptionRevenueInr = 0;
    for (const p of packRow.results ?? []) {
      const packPrice = p.product_id.includes('25') ? 49 : 99;
      estimatedSubscriptionRevenueInr += (p.packs ?? 0) * packPrice;
    }

    for (const s of subRows.results ?? []) {
      if (s.status === 'ACTIVE') {
        activeSubs += s.count;
        const price = s.product_id.includes('lifetime')
          ? 1499
          : s.product_id.includes('yearly')
            ? 699
            : s.product_id.includes('weekly')
              ? 49
              : 99;
        estimatedSubscriptionRevenueInr += s.count * price;
      } else if (s.status === 'EXPIRED') {
        expiredSubs += s.count;
      } else if (s.status === 'CANCELED') {
        canceledSubs += s.count;
      }
    }

    // 6. Streak Distribution via SQL CASE GROUP BY
    const streakBuckets = await this.db
      .prepare(
        `SELECT
           SUM(CASE WHEN current_streak < 3 THEN 1 ELSE 0 END) as r0_2,
           SUM(CASE WHEN current_streak >= 3 AND current_streak < 7 THEN 1 ELSE 0 END) as r3_6,
           SUM(CASE WHEN current_streak >= 7 AND current_streak < 14 THEN 1 ELSE 0 END) as r7_13,
           SUM(CASE WHEN current_streak >= 14 AND current_streak < 30 THEN 1 ELSE 0 END) as r14_29,
           SUM(CASE WHEN current_streak >= 30 THEN 1 ELSE 0 END) as r30p
         FROM streaks`
      )
      .first<{
        r0_2: number | null;
        r3_6: number | null;
        r7_13: number | null;
        r14_29: number | null;
        r30p: number | null;
      }>();

    const streaks = {
      range0_2: streakBuckets?.r0_2 ?? 0,
      range3_6: streakBuckets?.r3_6 ?? 0,
      range7_13: streakBuckets?.r7_13 ?? 0,
      range14_29: streakBuckets?.r14_29 ?? 0,
      range30Plus: streakBuckets?.r30p ?? 0,
    };

    // 7. Referrals
    const referralRow = await this.db
      .prepare(
        `SELECT
           COUNT(*) as total,
           SUM(CASE WHEN status = 'REWARDED' THEN 1 ELSE 0 END) as rewarded
         FROM referrals`
      )
      .first<{ total: number; rewarded: number | null }>();

    // 8. 30-day Funnel Events Summary (best effort for backward-compat DB mocks)
    const analyticsRepo = new AnalyticsRepository(this.db);
    const funnel = await analyticsRepo.getFunnelSummarySince(thirtyDaysIso).catch(() => ({}));

    // 9. Historical Daily Stats (ordered chronologically oldest -> newest)
    const dailyHistoryRows = await this.db
      .prepare(
        `SELECT stat_date, dau, total_generations as generations, failed_generations as failed, estimated_revenue_inr as revenue_inr
         FROM daily_stats
         ORDER BY stat_date DESC
         LIMIT 14`
      )
      .all<{
        stat_date: string;
        dau: number;
        generations: number;
        failed: number;
        revenue_inr: number;
      }>();

    const chronologicalHistory = (dailyHistoryRows.results ?? []).slice().reverse();

    return {
      dau: dauRow?.count ?? 0,
      wau: wauRow?.count ?? 0,
      mau: mauRow?.count ?? 0,
      newInstallsToday: newInstallsRow?.count ?? 0,
      generations: {
        total: totalGenerations,
        success,
        failed,
        safetyRejected,
        byCategory,
        byTone,
        byLanguage,
        avgLatencyMs,
        p95LatencyMs,
      },
      quotas: {
        quotaExceededCount: quotaRow?.count ?? 0,
      },
      ads: {
        rewardedGranted,
        estimatedAdRevenueInr,
      },
      subscriptions: {
        active: activeSubs,
        expired: expiredSubs,
        canceled: canceledSubs,
        estimatedSubscriptionRevenueInr,
      },
      totalEstimatedRevenueInr: estimatedSubscriptionRevenueInr + estimatedAdRevenueInr,
      streaks,
      referrals: {
        totalCount: referralRow?.total ?? 0,
        rewardedCount: referralRow?.rewarded ?? 0,
      },
      funnel,
      dailyHistory: chronologicalHistory,
    };
  }

  public async aggregateAndSaveDailyStats(dateStr: string): Promise<void> {
    const targetEnd = new Date(`${dateStr}T23:59:59.999Z`);
    const startOfDay = `${dateStr}T00:00:00.000Z`;
    const endOfDay = targetEnd.toISOString();
    const sevenDaysStart = new Date(targetEnd.getTime() - 6 * 86400000).toISOString().substring(0, 10) + 'T00:00:00.000Z';
    const thirtyDaysStart = new Date(targetEnd.getTime() - 29 * 86400000).toISOString().substring(0, 10) + 'T00:00:00.000Z';

    const [dau, wau, mau, genStats, latRows, ads, subs, installs] = await Promise.all([
      this.db
        .prepare('SELECT COUNT(*) as c FROM installations WHERE last_active_at BETWEEN ? AND ?')
        .bind(startOfDay, endOfDay)
        .first<{ c: number }>(),
      this.db
        .prepare('SELECT COUNT(*) as c FROM installations WHERE last_active_at BETWEEN ? AND ?')
        .bind(sevenDaysStart, endOfDay)
        .first<{ c: number }>(),
      this.db
        .prepare('SELECT COUNT(*) as c FROM installations WHERE last_active_at BETWEEN ? AND ?')
        .bind(thirtyDaysStart, endOfDay)
        .first<{ c: number }>(),
      this.db
        .prepare(
          `SELECT
             COUNT(*) as total,
             SUM(CASE WHEN status != 'success' THEN 1 ELSE 0 END) as failed,
             AVG(latency_ms) as avg_lat
           FROM generation_metadata
           WHERE created_at BETWEEN ? AND ?`
        )
        .bind(startOfDay, endOfDay)
        .first<{ total: number; failed: number; avg_lat: number | null }>(),
      this.db
        .prepare(
          `SELECT latency_ms
           FROM generation_metadata
           WHERE created_at BETWEEN ? AND ? AND latency_ms > 0
           ORDER BY latency_ms ASC
           LIMIT 2000`
        )
        .bind(startOfDay, endOfDay)
        .all<{ latency_ms: number }>(),
      this.db
        .prepare('SELECT SUM(rewarded_ads_watched) as total_ads FROM daily_usage WHERE usage_date = ?')
        .bind(dateStr)
        .first<{ total_ads: number | null }>(),
      this.db
        .prepare("SELECT product_id, COUNT(*) as c FROM subscription_entitlements WHERE status = 'ACTIVE' GROUP BY product_id")
        .all<{ product_id: string; c: number }>(),
      this.db
        .prepare('SELECT COUNT(*) as c FROM installations WHERE created_at BETWEEN ? AND ?')
        .bind(startOfDay, endOfDay)
        .first<{ c: number }>(),
    ]);

    const totalGenerations = genStats?.total ?? 0;
    const failedGenerations = genStats?.failed ?? 0;
    const avgLatencyMs = Math.round(genStats?.avg_lat ?? 0);
    const dailyLatencies = (latRows?.results ?? []).map((r) => r.latency_ms);
    const p95Index = Math.floor(dailyLatencies.length * 0.95);
    const p95LatencyMs =
      dailyLatencies.length > 0 ? dailyLatencies[p95Index] ?? avgLatencyMs : avgLatencyMs;
    const rewardedAds = ads?.total_ads ?? 0;
    const subRowsList = subs?.results ?? [];
    let proActive = 0;
    let subRevenueInr = 0;
    for (const row of subRowsList) {
      const cnt = row.c ?? 0;
      proActive += cnt;
      const pid = row.product_id || '';
      const price = pid.includes('lifetime')
        ? 1499
        : pid.includes('yearly')
          ? 699
          : pid.includes('weekly')
            ? 49
            : 99;
      subRevenueInr += cnt * price;
    }
    const revenueInr = Math.round(rewardedAds * 1.5 + subRevenueInr);

    const now = new Date().toISOString();
    await this.db
      .prepare(
        `INSERT INTO daily_stats (
           stat_date, dau, wau, mau, new_installs, total_generations, failed_generations,
           avg_latency_ms, p95_latency_ms, rewarded_ads, pro_active_count, estimated_revenue_inr, computed_at
         ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
         ON CONFLICT(stat_date) DO UPDATE SET
           dau = excluded.dau,
           wau = excluded.wau,
           mau = excluded.mau,
           new_installs = excluded.new_installs,
           total_generations = excluded.total_generations,
           failed_generations = excluded.failed_generations,
           avg_latency_ms = excluded.avg_latency_ms,
           p95_latency_ms = excluded.p95_latency_ms,
           rewarded_ads = excluded.rewarded_ads,
           pro_active_count = excluded.pro_active_count,
           estimated_revenue_inr = excluded.estimated_revenue_inr,
           computed_at = excluded.computed_at`
      )
      .bind(
        dateStr,
        dau?.c ?? 0,
        wau?.c ?? 0,
        mau?.c ?? 0,
        installs?.c ?? 0,
        totalGenerations,
        failedGenerations,
        avgLatencyMs,
        p95LatencyMs,
        rewardedAds,
        proActive,
        revenueInr,
        now
      )
      .run();
  }
}
