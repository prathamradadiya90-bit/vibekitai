import { isNeonDatabase } from './neon_d1_adapter';

export interface StreakRecord {
  installation_id: string;
  current_streak: number;
  longest_streak: number;
  last_checkin_date: string;
  freeze_count: number;
  pro_freeze_refilled_at?: string | null;
  last_freeze_used_date?: string | null;
  last_freeze_ad_date?: string | null;
  last_freeze_ads_count?: number | null;
  created_at: string;
  updated_at: string;
}

export class StreaksRepository {
  constructor(private readonly db: D1Database) {}

  async getStreak(installationId: string): Promise<StreakRecord | null> {
    return await this.db
      .prepare('SELECT * FROM streaks WHERE installation_id = ?')
      .bind(installationId)
      .first<StreakRecord>();
  }

  async getOrCreateStreak(installationId: string, isPro: boolean): Promise<StreakRecord> {
    const existing = await this.getStreak(installationId);
    if (existing) {
      return existing;
    }

    const nowIso = new Date().toISOString();
    const initialFreezes = isPro ? 1 : 0;

    await this.db
      .prepare(
        `INSERT INTO installations (id, created_at, last_active_at)
         VALUES (?, ?, ?)
         ON CONFLICT(id) DO UPDATE SET last_active_at = excluded.last_active_at`
      )
      .bind(installationId, nowIso, nowIso)
      .run();

    await this.db
      .prepare(
        `INSERT INTO streaks (installation_id, current_streak, longest_streak, last_checkin_date, freeze_count, pro_freeze_refilled_at, created_at, updated_at)
         VALUES (?, 0, 0, '', ?, ?, ?, ?)
         ON CONFLICT(installation_id) DO NOTHING`
      )
      .bind(installationId, initialFreezes, isPro ? nowIso : null, nowIso, nowIso)
      .run();

    return (
      (await this.getStreak(installationId)) ?? {
        installation_id: installationId,
        current_streak: 0,
        longest_streak: 0,
        last_checkin_date: '',
        freeze_count: initialFreezes,
        created_at: nowIso,
        updated_at: nowIso,
      }
    );
  }

  async refillProFreeze(installationId: string, nowIso: string, cutoffIso?: string): Promise<boolean> {
    const sevenDaysAgoIso =
      cutoffIso ?? new Date(new Date(nowIso).getTime() - 7 * 24 * 60 * 60 * 1000).toISOString();
    const res = await this.db
      .prepare(
        `UPDATE streaks
         SET freeze_count = freeze_count + 1, pro_freeze_refilled_at = ?, updated_at = ?
         WHERE installation_id = ?
           AND freeze_count < 2
           AND (pro_freeze_refilled_at IS NULL OR pro_freeze_refilled_at <= ?)`
      )
      .bind(nowIso, nowIso, installationId, sevenDaysAgoIso)
      .run();
    return (res.meta?.changes ?? 0) > 0;
  }

  async getTotalXp(installationId: string): Promise<number> {
    const res = await this.db
      .prepare('SELECT COALESCE(SUM(xp_points), 0) AS total_xp FROM xp_events WHERE installation_id = ?')
      .bind(installationId)
      .first<{ total_xp: number }>();
    return res?.total_xp ?? 0;
  }

  async getClaimedMilestones(installationId: string): Promise<number[]> {
    const rows = await this.db
      .prepare('SELECT milestone_day FROM milestone_claims WHERE installation_id = ?')
      .bind(installationId)
      .all<{ milestone_day: number }>();
    return (rows.results || []).map((m) => m.milestone_day);
  }

  async expireStreak(installationId: string, todayUtc: string): Promise<void> {
    await this.db
      .prepare(
        `UPDATE streaks SET current_streak = 0
         WHERE installation_id = ? AND current_streak > 0
           AND julianday(?) - julianday(last_checkin_date) >
               CASE WHEN freeze_count > 0 THEN 2 ELSE 1 END`
      )
      .bind(installationId, todayUtc)
      .run();
  }

  async updateStreakAndRecordXp(params: {
    streak: StreakRecord;
    newStreak: number;
    newLongest: number;
    checkinDate: string;
    freezeCount: number;
    freezeUsed: boolean;
    nowIso: string;
    action: string;
    xpAwarded: number;
  }): Promise<number | null> {
    const { streak } = params;
    const xpId = `xp_${Date.now()}_${Math.random().toString(36).substring(7)}`;
    const startOfDay = `${params.nowIso.slice(0, 10)}T00:00:00.000Z`;
    if (isNeonDatabase(this.db)) {
      const res = await this.db
        .prepare(
          `WITH upd AS (
             UPDATE streaks
             SET current_streak = ?, longest_streak = ?, last_checkin_date = ?,
                 freeze_count = ?, updated_at = ?,
                 last_freeze_used_date = CASE WHEN ? = 1 THEN ? ELSE last_freeze_used_date END
             WHERE installation_id = ? AND last_checkin_date = ?
               AND current_streak = ? AND freeze_count = ?
             RETURNING 1
           ),
           ins AS (
             INSERT INTO xp_events (id, installation_id, action_type, xp_points, created_at)
             SELECT ?, ?, ?, ?, ?
             WHERE EXISTS (SELECT 1 FROM upd) AND ? > 0 AND NOT EXISTS (
               SELECT 1 FROM xp_events
               WHERE installation_id = ? AND action_type = ? AND created_at >= ?
             )
             RETURNING 1
           )
           SELECT
             (SELECT COUNT(*) FROM upd) AS updated,
             (SELECT COUNT(*) FROM ins) AS awarded`
        )
        .bind(
          params.newStreak,
          params.newLongest,
          params.checkinDate,
          params.freezeCount,
          params.nowIso,
          params.freezeUsed ? 1 : 0,
          params.checkinDate,
          streak.installation_id,
          streak.last_checkin_date,
          streak.current_streak,
          streak.freeze_count,
          xpId,
          streak.installation_id,
          params.action,
          params.xpAwarded,
          params.nowIso,
          params.xpAwarded,
          streak.installation_id,
          params.action,
          startOfDay
        )
        .first<{ updated: number; awarded: number }>();
      if (!res?.updated) return null;
      return res.awarded ? params.xpAwarded : 0;
    }

    const [update, award] = await this.db.batch([
      this.db.prepare(
        `UPDATE streaks
         SET current_streak = ?, longest_streak = ?, last_checkin_date = ?,
             freeze_count = ?, updated_at = ?,
             last_freeze_used_date = CASE WHEN ? = 1 THEN ? ELSE last_freeze_used_date END
         WHERE installation_id = ? AND last_checkin_date = ?
           AND current_streak = ? AND freeze_count = ?`
      ).bind(
        params.newStreak, params.newLongest, params.checkinDate,
        params.freezeCount, params.nowIso, Number(params.freezeUsed), params.checkinDate,
        streak.installation_id, streak.last_checkin_date, streak.current_streak, streak.freeze_count
      ),
      this.db.prepare(
        `INSERT INTO xp_events (id, installation_id, action_type, xp_points, created_at)
         SELECT ?, ?, ?, ?, ?
         WHERE changes() = 1 AND ? > 0 AND NOT EXISTS (
           SELECT 1 FROM xp_events
           WHERE installation_id = ? AND action_type = ? AND created_at >= ?
         )`
      ).bind(
        xpId, streak.installation_id, params.action, params.xpAwarded, params.nowIso,
        params.xpAwarded, streak.installation_id, params.action, startOfDay
      ),
    ]);
    if (!update?.meta.changes) return null;
    return award?.meta.changes ? params.xpAwarded : 0;
  }

  async claimMilestone(params: {
    installationId: string;
    milestoneDay: number;
    rewardType: string;
    bonusCredits: number;
    nowIso: string;
    todayIso: string;
  }): Promise<void> {
    const claimId = `mc_${Date.now()}_${Math.random().toString(36).substring(7)}`;

    const statements: D1PreparedStatement[] = [
      this.db
        .prepare(
          `INSERT INTO milestone_claims (id, installation_id, milestone_day, reward_type, bonus_credits, claimed_at)
           VALUES (?, ?, ?, ?, ?, ?)`
        )
        .bind(
          claimId,
          params.installationId,
          params.milestoneDay,
          params.rewardType,
          params.bonusCredits,
          params.nowIso
        ),
    ];

    if (params.bonusCredits > 0) {
      statements.push(
        this.db
          .prepare(
            `INSERT INTO daily_usage (id, installation_id, usage_date, rewarded_credits_earned, updated_at)
             VALUES (?, ?, ?, ?, ?)
             ON CONFLICT(installation_id, usage_date) DO UPDATE SET
               rewarded_credits_earned = daily_usage.rewarded_credits_earned + excluded.rewarded_credits_earned,
               updated_at = excluded.updated_at`
          )
          .bind(
            `${params.installationId}_${params.todayIso}`,
            params.installationId,
            params.todayIso,
            params.bonusCredits,
            params.nowIso
          )
      );
    }

    await this.db.batch(statements);
  }

  async earnFreeze(
    installationId: string,
    nowIso: string,
    todayUtc: string,
    currentAdsWatched: number,
    skipAdCheck: boolean = false
  ): Promise<{ granted: boolean; reason?: 'max_freezes' | 'ad_required'; freezeCount: number }> {
    await this.db
      .prepare(
        `INSERT INTO installations (id, created_at, last_active_at)
         VALUES (?, ?, ?)
         ON CONFLICT(id) DO UPDATE SET last_active_at = excluded.last_active_at`
      )
      .bind(installationId, nowIso, nowIso)
      .run();

    await this.db
      .prepare(
        `INSERT INTO streaks (installation_id, current_streak, longest_streak, last_checkin_date, freeze_count, last_freeze_ad_date, last_freeze_ads_count, created_at, updated_at)
         VALUES (?, 0, 0, '', 0, NULL, 0, ?, ?)
         ON CONFLICT(installation_id) DO NOTHING`
      )
      .bind(installationId, nowIso, nowIso)
      .run();

    // Enforce freeze_count < 2 and (in non-dev) 1 freeze per watched ad atomically in SQL
    const stmt = skipAdCheck
      ? this.db
          .prepare(
            `UPDATE streaks
             SET freeze_count = freeze_count + 1,
                 updated_at = ?
             WHERE installation_id = ?
               AND freeze_count < 2`
          )
          .bind(nowIso, installationId)
      : this.db
          .prepare(
            `UPDATE streaks
             SET freeze_count = freeze_count + 1,
                 last_freeze_ad_date = ?,
                 last_freeze_ads_count = ?,
                 updated_at = ?
             WHERE installation_id = ?
               AND freeze_count < 2
               AND (last_freeze_ad_date IS NULL OR last_freeze_ad_date != ? OR last_freeze_ads_count < ?)`
          )
          .bind(
            todayUtc,
            currentAdsWatched,
            nowIso,
            installationId,
            todayUtc,
            currentAdsWatched
          );

    const res = await stmt.run();
    const updated = await this.getStreak(installationId);
    const freezeCount = updated?.freeze_count ?? 1;
    if ((res.meta?.changes ?? 0) > 0) {
      return { granted: true, freezeCount };
    }
    return {
      granted: false,
      reason: freezeCount >= 2 ? 'max_freezes' : 'ad_required',
      freezeCount,
    };
  }
}
