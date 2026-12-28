import { Hono } from 'hono';
import { z } from 'zod';
import { AppHonoEnv } from '../types';
import { adminAuthMiddleware } from '../admin/auth';
import { StatsRepository } from '../db/stats.repo';
import { BansRepository } from '../db/bans.repo';
import { AdminAuditRepository } from '../db/admin_audit.repo';
import { RemoteConfigRepository } from '../db/remote_config.repo';
import { ValidationError, NotFoundError } from '../errors/app_error';
import { QuotaManager } from '../quota/quota_manager';
import { LIFETIME_PRODUCTS, verifyProductPurchase, verifySubscriptionPurchase } from '../security/google_play';

function parseBoundedInt(raw: string | undefined, fallback: number, min: number, max: number): number {
  const n = raw ? parseInt(raw, 10) : fallback;
  if (!Number.isFinite(n)) return fallback;
  return Math.min(Math.max(n, min), max);
}

export const adminRoute = new Hono<AppHonoEnv>();

// Apply admin authentication to all /admin and /v1/admin routes
adminRoute.use('*', adminAuthMiddleware());
adminRoute.use('*', async (c, next) => {
  if (!c.env.DB && !c.req.path.endsWith('/me')) {
    return c.json(
      { error: { code: 'SERVICE_UNAVAILABLE', message: 'Database binding is not configured.' } },
      503
    );
  }
  await next();
});

// Zod Schemas for admin mutations
const grantCreditsSchema = z.object({
  creditsDelta: z.number().int().min(-1000).max(1000),
  reason: z.string().min(3).max(255),
});

const banInstallationSchema = z.object({
  banned: z.boolean(),
  reason: z.string().min(3).max(255),
});

const updateConfigSchema = z.object({
  configKey: z.string().min(1).max(64).default('app_remote_config'),
  values: z.record(z.any()),
  reason: z.string().min(3).max(255),
});

const revertConfigSchema = z.object({
  configKey: z.string().min(1).max(64).default('app_remote_config'),
  version: z.number().int().positive(),
  reason: z.string().min(3).max(255),
});

// 1. Current Session Identity
adminRoute.get('/me', (c) => {
  const adminUser = c.get('adminUser')!;
  return c.json({
    email: adminUser.email,
    role: adminUser.role,
    source: adminUser.source,
  });
});

// 2. Dashboard Analytics & KPIs
adminRoute.get('/dashboard', async (c) => {
  const statsRepo = new StatsRepository(c.env.DB);
  const rawFree = parseInt(c.env.MAX_DAILY_FREE_CREDITS ?? '3', 10);
  const maxDailyFree = Number.isFinite(rawFree) && rawFree > 0 ? rawFree : 3;
  const summary = await statsRepo.getDashboardSummary(maxDailyFree);
  return c.json(summary);
});

// Trigger daily aggregation
adminRoute.post('/aggregate-daily', async (c) => {
  const adminUser = c.get('adminUser')!;
  const body = (await c.req.json().catch(() => ({}))) as { date?: unknown } | null;
  const rawDate = body && typeof body === 'object' ? body.date : undefined;
  const dateStr =
    typeof rawDate === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(rawDate)
      ? rawDate
      : new Date().toISOString().substring(0, 10);

  const statsRepo = new StatsRepository(c.env.DB);
  await statsRepo.aggregateAndSaveDailyStats(dateStr);

  const auditRepo = new AdminAuditRepository(c.env.DB);
  await auditRepo.recordLog({
    adminEmail: adminUser.email,
    action: 'AGGREGATE_DAILY_STATS',
    details: { targetDate: dateStr },
  });

  return c.json({ success: true, message: `Aggregated stats for ${dateStr}` });
});

// 3. Installations List & Search
adminRoute.get('/installations', async (c) => {
  const search = c.req.query('search')?.trim() || '';
  const isPro = c.req.query('is_pro');
  const limit = parseBoundedInt(c.req.query('limit'), 50, 1, 100);
  const offset = parseBoundedInt(c.req.query('offset'), 0, 0, 100000);

  const todayUtc = new Date().toISOString().slice(0, 10);
  let query = `
    SELECT i.id, i.created_at, i.last_active_at, i.is_pro, i.pro_expires_at,
           b.reason as ban_reason, b.created_at as banned_at,
           COALESCE(u.free_credits_used, 0) as today_free_credits_used,
           COALESCE(u.rewarded_ads_watched, 0) as today_ads_watched,
           COALESCE(s.current_streak, 0) as streak
    FROM installations i
    LEFT JOIN bans b ON i.id = b.installation_id
    LEFT JOIN daily_usage u ON i.id = u.installation_id AND u.usage_date = ?
    LEFT JOIN streaks s ON i.id = s.installation_id
    WHERE 1=1
  `;
  const binds: (string | number)[] = [todayUtc];

  if (search.length > 0) {
    const escapedSearch = search.replace(/\\/g, '\\\\').replace(/%/g, '\\%').replace(/_/g, '\\_');
    query += " AND i.id LIKE ? ESCAPE '\\'";
    binds.push(`%${escapedSearch}%`);
  }

  if (isPro === 'true' || isPro === '1') {
    query += ' AND i.is_pro = 1';
  } else if (isPro === 'false' || isPro === '0') {
    query += ' AND i.is_pro = 0';
  }

  query += ' ORDER BY i.last_active_at DESC LIMIT ? OFFSET ?';
  binds.push(limit, offset);

  const stmt = c.env.DB.prepare(query);
  const rows = await (binds.length > 0 ? stmt.bind(...binds) : stmt).all();

  return c.json({
    installations: rows.results ?? [],
    limit,
    offset,
  });
});

// 4. Single Installation Detail
adminRoute.get('/installations/:id', async (c) => {
  const id = c.req.param('id');
  const inst = await c.env.DB
    .prepare('SELECT * FROM installations WHERE id = ?')
    .bind(id)
    .first();

  if (!inst) {
    throw new NotFoundError(`Installation ${id} not found.`);
  }

  const [ban, streak, usage, entitlements, referrals] = await Promise.all([
    c.env.DB.prepare('SELECT * FROM bans WHERE installation_id = ?').bind(id).first(),
    c.env.DB.prepare('SELECT * FROM streaks WHERE installation_id = ?').bind(id).first(),
    c.env.DB.prepare('SELECT * FROM daily_usage WHERE installation_id = ? ORDER BY usage_date DESC LIMIT 7').bind(id).all(),
    c.env.DB.prepare('SELECT * FROM subscription_entitlements WHERE installation_id = ?').bind(id).all(),
    c.env.DB.prepare('SELECT * FROM referrals WHERE referrer_installation_id = ? OR referred_installation_id = ?').bind(id, id).all(),
  ]);

  return c.json({
    installation: inst,
    ban: ban ?? null,
    streak: streak ?? null,
    recentUsage: usage.results ?? [],
    entitlements: entitlements.results ?? [],
    referrals: referrals.results ?? [],
  });
});

// 5. Grant / Revoke Credits
adminRoute.post('/installations/:id/grant-credits', async (c) => {
  const adminUser = c.get('adminUser')!;
  const id = c.req.param('id');
  const body = await c.req.json().catch(() => {
    throw new ValidationError('Malformed JSON payload.');
  });

  const parsed = grantCreditsSchema.safeParse(body);
  if (!parsed.success) {
    throw new ValidationError('Invalid credit grant request.', parsed.error.issues);
  }

  const { creditsDelta, reason } = parsed.data;
  const today = new Date().toISOString().substring(0, 10);
  const now = new Date().toISOString();

  // Ensure installation exists first to satisfy foreign-key constraints
  await c.env.DB
    .prepare(
      `INSERT INTO installations (id, created_at, last_active_at)
       VALUES (?, ?, ?)
       ON CONFLICT(id) DO UPDATE SET last_active_at = excluded.last_active_at`
    )
    .bind(id, now, now)
    .run();

  if (creditsDelta >= 0) {
    await c.env.DB
      .prepare(
        `INSERT INTO daily_usage (
           id, installation_id, usage_date, free_credits_used, rewarded_credits_earned,
           rewarded_ads_watched, pro_credits_used, updated_at
         ) VALUES (?, ?, ?, 0, ?, 0, 0, ?)
         ON CONFLICT(installation_id, usage_date) DO UPDATE SET
           rewarded_credits_earned = MAX(0, daily_usage.rewarded_credits_earned + ?),
           updated_at = ?`
      )
      .bind(`usage_${id}_${today}`, id, today, creditsDelta, now, creditsDelta, now)
      .run();
  } else {
    // Deduct across all usage rows carrying rewarded credits (earliest first)
    let toDeduct = Math.abs(creditsDelta);
    const rows = await c.env.DB
      .prepare(
        `SELECT id, rewarded_credits_earned
         FROM daily_usage
         WHERE installation_id = ? AND rewarded_credits_earned > 0
         ORDER BY usage_date ASC`
      )
      .bind(id)
      .all<{ id: string; rewarded_credits_earned: number }>();

    for (const row of rows.results ?? []) {
      if (toDeduct <= 0) break;
      const take = Math.min(toDeduct, row.rewarded_credits_earned);
      await c.env.DB
        .prepare(
          'UPDATE daily_usage SET rewarded_credits_earned = MAX(0, rewarded_credits_earned - ?), updated_at = ? WHERE id = ?'
        )
        .bind(take, now, row.id)
        .run();
      toDeduct -= take;
    }
  }

  const auditRepo = new AdminAuditRepository(c.env.DB);
  await auditRepo.recordLog({
    adminEmail: adminUser.email,
    action: creditsDelta >= 0 ? 'GRANT_CREDITS' : 'REVOKE_CREDITS',
    targetId: id,
    details: { creditsDelta, reason },
  });

  return c.json({
    success: true,
    message: `Adjusted credits for ${id} by ${creditsDelta >= 0 ? '+' : ''}${creditsDelta}`,
  });
});

// 6. Ban / Unban Installation
adminRoute.post('/installations/:id/ban', async (c) => {
  const adminUser = c.get('adminUser')!;
  const id = c.req.param('id');
  const body = await c.req.json().catch(() => {
    throw new ValidationError('Malformed JSON payload.');
  });

  const parsed = banInstallationSchema.safeParse(body);
  if (!parsed.success) {
    throw new ValidationError('Invalid ban request.', parsed.error.issues);
  }

  const { banned, reason } = parsed.data;
  const bansRepo = new BansRepository(c.env.DB);

  if (banned) {
    await bansRepo.ban(id, reason, adminUser.email);
  } else {
    await bansRepo.unban(id);
  }

  const auditRepo = new AdminAuditRepository(c.env.DB);
  await auditRepo.recordLog({
    adminEmail: adminUser.email,
    action: banned ? 'BAN_INSTALLATION' : 'UNBAN_INSTALLATION',
    targetId: id,
    details: { banned, reason },
  });

  return c.json({
    success: true,
    message: `Installation ${id} has been ${banned ? 'banned' : 'unbanned'}.`,
  });
});

// 7. Force-Resync Entitlements from Google Play
adminRoute.post('/installations/:id/resync', async (c) => {
  const adminUser = c.get('adminUser')!;
  const id = c.req.param('id');

  const entsRes = await c.env.DB
    .prepare('SELECT * FROM subscription_entitlements WHERE installation_id = ? ORDER BY verified_at DESC')
    .bind(id)
    .all<{ id: string; product_id: string; status: string; purchase_token: string; order_id: string | null }>();

  const ents = entsRes.results ?? [];
  let syncedStatus = ents[0]?.status || 'NO_SUBSCRIPTION';
  let syncedCount = 0;
  let failedCount = 0;
  const errors: string[] = [];

  if (ents.length > 0) {
    const quotaManager = new QuotaManager(c.env);
    for (const ent of ents) {
      if (LIFETIME_PRODUCTS.has(ent.product_id)) {
        const v = await verifyProductPurchase(c.env, ent.product_id, ent.purchase_token, { acknowledge: true });
        if (v.ok) {
          syncedCount++;
          if (v.purchased) {
            await quotaManager.activatePro(id, ent.product_id, ent.purchase_token, v.orderId ?? ent.order_id, null, 'ACTIVE');
            syncedStatus = 'ACTIVE';
          } else {
            await quotaManager.handleSubscriptionLifecycleUpdate({
              purchaseToken: ent.purchase_token,
              status: 'REVOKED',
              expiresAt: new Date().toISOString(),
            });
            if (syncedCount === 1) syncedStatus = 'REVOKED';
          }
        } else {
          failedCount++;
          errors.push(`${ent.product_id}: ${v.reason}`);
        }
      } else {
        const v = await verifySubscriptionPurchase(c.env, ent.product_id, ent.purchase_token);
        if (v.ok) {
          syncedCount++;
          await quotaManager.handleSubscriptionLifecycleUpdate({
            purchaseToken: ent.purchase_token,
            status: v.status,
            expiresAt: v.expiresAt ?? undefined,
          });
          if (syncedCount === 1 || v.status === 'ACTIVE') syncedStatus = v.status;
        } else {
          failedCount++;
          errors.push(`${ent.product_id}: ${v.reason}`);
        }
      }
    }
  }

  const auditRepo = new AdminAuditRepository(c.env.DB);
  await auditRepo.recordLog({
    adminEmail: adminUser.email,
    action: 'RESYNC_ENTITLEMENT',
    targetId: id,
    details: { hasEntitlement: ents.length > 0, syncedCount, failedCount, syncedStatus, errors },
  });

  if (failedCount > 0 && syncedCount === 0) {
    return c.json(
      {
        success: false,
        message: `Failed to resynchronize entitlements for ${id}.`,
        status: syncedStatus,
        errors,
      },
      502
    );
  }

  return c.json({
    success: true,
    message:
      failedCount > 0
        ? `Partially synchronized entitlements for ${id} (${syncedCount} ok, ${failedCount} failed).`
        : `Entitlements for ${id} re-synchronized.`,
    status: syncedStatus,
    ...(errors.length > 0 ? { errors } : {}),
  });
});

// 8. Delete Installation Data (Zero-trace GDPR privacy purge)
adminRoute.delete('/installations/:id/data', async (c) => {
  const adminUser = c.get('adminUser')!;
  const id = c.req.param('id');

  const quotaManager = new QuotaManager(c.env);
  await quotaManager.deleteUserData(id);

  const auditRepo = new AdminAuditRepository(c.env.DB);
  await auditRepo.recordLog({
    adminEmail: adminUser.email,
    action: 'PURGE_INSTALLATION_DATA',
    targetId: id,
    details: { purgeTimestamp: new Date().toISOString() },
  });

  return c.json({
    success: true,
    message: `All data for installation ${id} permanently erased.`,
  });
});

// 9. Subscriptions List
adminRoute.get('/subscriptions', async (c) => {
  const status = c.req.query('status')?.trim().toUpperCase();
  const limit = parseBoundedInt(c.req.query('limit'), 50, 1, 100);
  const offset = parseBoundedInt(c.req.query('offset'), 0, 0, 100000);

  let query = 'SELECT id, installation_id, product_id, order_id, status, verified_at, expires_at FROM subscription_entitlements WHERE 1=1';
  const binds: (string | number)[] = [];

  if (status) {
    query += ' AND status = ?';
    binds.push(status);
  }

  query += ' ORDER BY verified_at DESC LIMIT ? OFFSET ?';
  binds.push(limit, offset);

  const stmt = c.env.DB.prepare(query);
  const rows = await (binds.length > 0 ? stmt.bind(...binds) : stmt).all();

  return c.json({
    subscriptions: rows.results ?? [],
    limit,
    offset,
  });
});

// 10. Remote Config Management & Versioning
adminRoute.get('/config', async (c) => {
  const configRepo = new RemoteConfigRepository(c.env.DB);
  const latest = await configRepo.getLatestConfig('app_remote_config');
  const history = await configRepo.getHistory('app_remote_config', 10);

  return c.json({
    current: latest?.value ?? null,
    version: latest?.version ?? 0,
    updated_by: latest?.updated_by ?? 'defaults',
    history: history.map((h) => ({
      version: h.version,
      updated_by: h.updated_by,
      created_at: h.created_at,
    })),
  });
});

adminRoute.post('/config', async (c) => {
  const adminUser = c.get('adminUser')!;
  const body = await c.req.json().catch(() => {
    throw new ValidationError('Malformed JSON payload.');
  });

  const parsed = updateConfigSchema.safeParse(body);
  if (!parsed.success) {
    throw new ValidationError('Invalid remote config payload.', parsed.error.issues);
  }

  const { configKey, values, reason } = parsed.data;
  const configRepo = new RemoteConfigRepository(c.env.DB);
  const { version } = await configRepo.saveConfig(configKey, values, adminUser.email);

  const auditRepo = new AdminAuditRepository(c.env.DB);
  await auditRepo.recordLog({
    adminEmail: adminUser.email,
    action: 'UPDATE_REMOTE_CONFIG',
    targetId: configKey,
    details: { version, reason, keys: Object.keys(values) },
  });

  return c.json({
    success: true,
    version,
    message: `Remote config updated to version ${version}.`,
  });
});

adminRoute.post('/config/revert', async (c) => {
  const adminUser = c.get('adminUser')!;
  const body = await c.req.json().catch(() => {
    throw new ValidationError('Malformed JSON payload.');
  });

  const parsed = revertConfigSchema.safeParse(body);
  if (!parsed.success) {
    throw new ValidationError('Invalid revert request.', parsed.error.issues);
  }

  const { configKey, version, reason } = parsed.data;
  const configRepo = new RemoteConfigRepository(c.env.DB);
  const result = await configRepo.revertToVersion(configKey, version, adminUser.email);

  const auditRepo = new AdminAuditRepository(c.env.DB);
  await auditRepo.recordLog({
    adminEmail: adminUser.email,
    action: 'REVERT_REMOTE_CONFIG',
    targetId: configKey,
    details: { revertedToVersion: version, newVersion: result.version, reason },
  });

  return c.json({
    success: true,
    version: result.version,
    message: `Config reverted to v${version} (now v${result.version}).`,
  });
});

// 11. Feedback Inbox
adminRoute.get('/feedback', async (c) => {
  const limit = parseBoundedInt(c.req.query('limit'), 50, 1, 100);
  const offset = parseBoundedInt(c.req.query('offset'), 0, 0, 100000);

  const rows = await c.env.DB
    .prepare('SELECT id, installation_id, message, created_at, status, resolved_by, resolved_at FROM feedback_records ORDER BY created_at DESC LIMIT ? OFFSET ?')
    .bind(limit, offset)
    .all();

  return c.json({
    feedback: rows.results ?? [],
    limit,
    offset,
  });
});

adminRoute.post('/feedback/:id/resolve', async (c) => {
  const adminUser = c.get('adminUser')!;
  const id = c.req.param('id');
  const now = new Date().toISOString();

  const res = await c.env.DB
    .prepare('UPDATE feedback_records SET status = ?, resolved_by = ?, resolved_at = ? WHERE id = ?')
    .bind('resolved', adminUser.email, now, id)
    .run();

  if ((res.meta?.changes ?? 0) === 0) {
    throw new NotFoundError(`Feedback ${id} not found.`);
  }

  const auditRepo = new AdminAuditRepository(c.env.DB);
  await auditRepo.recordLog({
    adminEmail: adminUser.email,
    action: 'RESOLVE_FEEDBACK',
    targetId: id,
    details: { resolvedAt: now },
  });

  return c.json({ success: true, message: `Feedback ${id} marked as resolved.` });
});

// 12. AI Provider Health & Fallbacks
adminRoute.get('/ai-health', async (c) => {
  const today = new Date().toISOString().substring(0, 10);
  const rows = await c.env.DB
    .prepare(
      `SELECT status, AVG(latency_ms) as avg_latency, COUNT(*) as count
       FROM generation_metadata
       WHERE created_at >= ?
       GROUP BY status`
    )
    .bind(`${today}T00:00:00.000Z`)
    .all<{ status: string; avg_latency: number | null; count: number }>();

  let total = 0;
  let successes = 0;
  let failures = 0;
  let avgLatency = 0;

  for (const r of rows.results ?? []) {
    total += r.count;
    if (r.status === 'success') {
      successes += r.count;
      avgLatency = Math.round(r.avg_latency ?? 0);
    } else {
      failures += r.count;
    }
  }

  const successRate = total > 0 ? Math.round((successes / total) * 100) : 100;

  const primaryProvider =
    c.env.AI_PROVIDER?.toLowerCase().trim() ||
    (c.env.GEMINI_API_KEY
      ? 'gemini'
      : c.env.NVIDIA_API_KEY
      ? 'nvidia'
      : c.env.GROQ_API_KEY
      ? 'groq'
      : c.env.OPENROUTER_API_KEY
      ? 'openrouter'
      : c.env.OPENAI_API_KEY
      ? 'openai'
      : 'gemini');

  const activeFallback =
    c.env.FALLBACK_AI_PROVIDER?.toLowerCase().trim() ||
    (primaryProvider !== 'nvidia' && c.env.NVIDIA_API_KEY
      ? 'nvidia'
      : primaryProvider !== 'groq' && c.env.GROQ_API_KEY
      ? 'groq'
      : primaryProvider !== 'openrouter' && c.env.OPENROUTER_API_KEY
      ? 'openrouter'
      : primaryProvider !== 'openai' && c.env.OPENAI_API_KEY
      ? 'openai'
      : '');
  const fallbackConfigured = Boolean(
    activeFallback &&
      (c.env.FALLBACK_AI_API_KEY ||
        (activeFallback === 'nvidia' && c.env.NVIDIA_API_KEY) ||
        (activeFallback === 'groq' && c.env.GROQ_API_KEY) ||
        (activeFallback === 'openrouter' && c.env.OPENROUTER_API_KEY) ||
        (activeFallback === 'openai' && c.env.OPENAI_API_KEY) ||
        (activeFallback === 'gemini' && c.env.GEMINI_API_KEY))
  );

  return c.json({
    primaryProvider,
    fallbackProvider: fallbackConfigured ? activeFallback : 'none',
    todayMetrics: {
      totalCalls: total,
      successCount: successes,
      failureCount: failures,
      successRatePct: successRate,
      avgLatencyMs: avgLatency,
    },
  });
});

// 13. Abuse Signals & One-Click Bans
adminRoute.get('/abuse', async (c) => {
  const limit = parseBoundedInt(c.req.query('limit'), 50, 1, 100);

  const rows = await c.env.DB
    .prepare(
      `SELECT id, ip_hash, request_count, window_start, updated_at
       FROM abuse_signals
       ORDER BY request_count DESC
       LIMIT ?`
    )
    .bind(limit)
    .all();

  return c.json({
    flaggedIps: rows.results ?? [],
  });
});

// 14. Audit Log Viewer (Append-only records)
adminRoute.get('/audit-log', async (c) => {
  const limit = parseBoundedInt(c.req.query('limit'), 50, 1, 100);
  const offset = parseBoundedInt(c.req.query('offset'), 0, 0, 100000);

  const auditRepo = new AdminAuditRepository(c.env.DB);
  const logs = await auditRepo.listLogs(limit, offset);

  return c.json({
    auditLogs: logs,
    limit,
    offset,
  });
});
