import { Env } from '../types';
import { StatsRepository } from '../db/stats.repo';
import { QuotaManager } from '../quota/quota_manager';

export interface NightlyMaintenanceResult {
  checked: number;
  expired: number;
  aggregatedDates: string[];
  purgedTables: string[];
}

/**
 * Runs nightly entitlement reconciliation, daily stats aggregation, and expired-row cleanup.
 * Shared between Cloudflare Workers `scheduled()` triggers and the protected Vercel/Node cron endpoint.
 */
export async function runNightlyMaintenance(env: Env): Promise<NightlyMaintenanceResult> {
  if (!env.DB) {
    return { checked: 0, expired: 0, aggregatedDates: [], purgedTables: [] };
  }
  const statsRepo = new StatsRepository(env.DB);
  const quotaManager = new QuotaManager(env);

  const yesterday = new Date(Date.now() - 86400000).toISOString().substring(0, 10);
  const today = new Date().toISOString().substring(0, 10);
  const purgedTables: string[] = [];

  // Reconcile expired entitlements BEFORE saving today's active Pro snapshot
  const reconciled = await quotaManager.reconcileEntitlementsNightly();
  await statsRepo.aggregateAndSaveDailyStats(yesterday);
  await statsRepo.aggregateAndSaveDailyStats(today);

  const oneHourAgoSec = Math.floor(Date.now() / 1000) - 3600;
  await env.DB.prepare('DELETE FROM rate_limit_counters WHERE expires_at < ?')
    .bind(oneHourAgoSec)
    .run()
    .then(() => purgedTables.push('rate_limit_counters'))
    .catch((err) => console.warn('Failed to purge expired rate_limit_counters:', err));

  const nowIso = new Date().toISOString();
  const purgeTargets: Array<[string, string]> = [
    ['idempotency_keys', 'DELETE FROM idempotency_keys WHERE expires_at <= ?'],
    ['ad_nonces', 'DELETE FROM ad_nonces WHERE expires_at <= ?'],
    ['daily_challenge_cache', 'DELETE FROM daily_challenge_cache WHERE expires_at <= ?'],
    ['used_integrity_tokens', 'DELETE FROM used_integrity_tokens WHERE expires_at <= ?'],
  ];

  for (const [table, sql] of purgeTargets) {
    await env.DB.prepare(sql)
      .bind(nowIso)
      .run()
      .then(() => purgedTables.push(table))
      .catch((err) => console.warn(`Failed to purge expired ${table}:`, err));
  }

  return {
    checked: reconciled.checked,
    expired: reconciled.expired,
    aggregatedDates: [yesterday, today],
    purgedTables,
  };
}

export async function handleScheduledTask(
  controller: ScheduledController,
  env: Env,
  ctx: ExecutionContext
): Promise<void> {
  if (!env.DB) return;
  ctx.waitUntil(
    runNightlyMaintenance(env).catch((err) => {
      console.error('Failed nightly scheduled task:', err);
    })
  );
}
