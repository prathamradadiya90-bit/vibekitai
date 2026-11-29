import { Hono } from 'hono';
import { AppHonoEnv } from '../types';
import { StreakCheckinSchema, MilestoneClaimSchema } from '../schemas/validation';
import { QuotaManager } from '../quota/quota_manager';
import { StreaksRepository } from '../db/streaks.repo';

export const streakRoute = new Hono<AppHonoEnv>();

const ACTION_XP: Record<string, number> = {
  generate: 10,
  card_export: 15,
  challenge: 25,
  share: 15,
  save: 5,
  checkin: 10,
  aura_radar: 20,
};

function clampTimezoneOffset(offsetMinutes: number): number {
  if (!Number.isFinite(offsetMinutes)) return 0;
  return Math.max(-840, Math.min(840, Math.trunc(offsetMinutes)));
}

function getLocalDateString(offsetMinutes: number): string {
  const clamped = clampTimezoneOffset(offsetMinutes);
  const now = new Date();
  const localTime = new Date(now.getTime() + clamped * 60 * 1000);
  return localTime.toISOString().split('T')[0] ?? '';
}

function getDayDiff(date1Str: string, date2Str: string): number {
  const d1 = new Date(date1Str);
  const d2 = new Date(date2Str);
  const diffTime = d1.getTime() - d2.getTime();
  return Math.round(diffTime / (1000 * 60 * 60 * 24));
}

// 1. GET /v1/streak
streakRoute.get('/streak', handleGetStreak);
streakRoute.get('/streaks', handleGetStreak);
async function handleGetStreak(c: any) {
  const installationId = c.get('installationId') || c.req.header('X-App-Instance-Id') || 'anonymous_default';
  const offsetHeader = c.req.header('X-Timezone-Offset');
  const parsedOffset = offsetHeader ? parseInt(offsetHeader, 10) : 0;
  const offsetMinutes = clampTimezoneOffset(isNaN(parsedOffset) ? 0 : parsedOffset);
  const todayLocal = getLocalDateString(offsetMinutes);

  if (!c.env.DB) {
    return c.json({
      current_streak: 1,
      longest_streak: 1,
      last_checkin_date: todayLocal,
      freeze_count: 1,
      checked_in_today: false,
      total_xp: 50,
      level: 1,
      claimed_milestones: [],
    });
  }

  const quotaManager = new QuotaManager(c.env);
  const quota = await quotaManager.getQuotaStatus(installationId);
  const repo = new StreaksRepository(c.env.DB);

  const streakRow = await repo.getOrCreateStreak(installationId, quota.is_pro);
  const nowIso = new Date().toISOString();

  if (quota.is_pro) {
    const lastRefill = streakRow.pro_freeze_refilled_at
      ? new Date(streakRow.pro_freeze_refilled_at).getTime()
      : 0;
    const sevenDaysMs = 7 * 24 * 60 * 60 * 1000;
    if (Date.now() - lastRefill > sevenDaysMs && streakRow.freeze_count < 2) {
      const refilled = await repo.refillProFreeze(installationId, nowIso);
      if (refilled) streakRow.freeze_count += 1;
    }
  }

  const totalXp = await repo.getTotalXp(installationId);
  const level = Math.floor(totalXp / 100) + 1;
  const claimedMilestones = await repo.getClaimedMilestones(installationId);
  const checkedInToday = streakRow.last_checkin_date === todayLocal;

  return c.json({
    current_streak: streakRow.current_streak,
    longest_streak: streakRow.longest_streak,
    last_checkin_date: streakRow.last_checkin_date,
    freeze_count: streakRow.freeze_count,
    checked_in_today: checkedInToday,
    total_xp: totalXp,
    level,
    claimed_milestones: claimedMilestones,
  });
}

// 2. POST /v1/streak/checkin
streakRoute.post('/streak/checkin', handleCheckin);
streakRoute.post('/streaks/checkin', handleCheckin);
async function handleCheckin(c: any) {
  const installationId = c.get('installationId') || c.req.header('X-App-Instance-Id') || 'anonymous_default';
  const rawBody = await c.req.json().catch(() => null);
  const bodyResult = StreakCheckinSchema.safeParse(rawBody ?? {});

  if (!bodyResult.success) {
    return c.json(
      {
        error: {
          code: 'VALIDATION_ERROR',
          message: 'Invalid checkin payload.',
          details: bodyResult.error.format(),
        },
      },
      400
    );
  }

  const { utc_offset_minutes, action } = bodyResult.data;
  const clampedOffset = clampTimezoneOffset(utc_offset_minutes);
  const todayLocal = getLocalDateString(clampedOffset);
  const xpAwarded = ACTION_XP[action] || 10;
  const nowIso = new Date().toISOString();

  const localMidnightUtcMs =
    new Date(`${todayLocal}T00:00:00.000Z`).getTime() - clampedOffset * 60 * 1000;
  const localStartOfDayUtcIso = new Date(localMidnightUtcMs).toISOString();

  if (!c.env.DB) {
    return c.json({
      success: true,
      current_streak: 1,
      longest_streak: 1,
      xp_awarded: xpAwarded,
      streak_preserved_by_freeze: false,
    });
  }

  const quotaManager = new QuotaManager(c.env);
  const quota = await quotaManager.getQuotaStatus(installationId);
  const repo = new StreaksRepository(c.env.DB);
  const streak = await repo.getOrCreateStreak(installationId, quota.is_pro);

  let newStreak = streak.current_streak;
  let newLongest = streak.longest_streak;
  let freezeUsed = false;
  let effectiveXp = xpAwarded;
  let effectiveCheckinDate = todayLocal;

  if (streak.last_checkin_date === todayLocal) {
    const existingXp = await c.env.DB
      .prepare('SELECT id FROM xp_events WHERE installation_id = ? AND action_type = ? AND created_at >= ? LIMIT 1')
      .bind(installationId, action, localStartOfDayUtcIso)
      .first();
    if (existingXp) {
      effectiveXp = 0;
    }
  } else if (streak.last_checkin_date === '') {
    newStreak = 1;
    newLongest = 1;
  } else {
    const diff = getDayDiff(todayLocal, streak.last_checkin_date);
    if (diff < 0) {
      // Clock / west-moving timezone shift: never grant fresh XP for shifting backwards
      newStreak = streak.current_streak;
      effectiveCheckinDate = streak.last_checkin_date;
      effectiveXp = 0;
    } else if (diff === 0) {
      newStreak = streak.current_streak;
      effectiveXp = 0;
    } else {
      // Enforce minimum 16h UTC progression cooldown in non-test mode to prevent +/-timezone streak farming
      const isDevOrTest = c.env.ENVIRONMENT === 'development' || c.env.ENVIRONMENT === 'test';
      const twentyHoursAgoIso = new Date(Date.now() - 20 * 60 * 60 * 1000).toISOString();
      const recentActionXp = await c.env.DB
        .prepare('SELECT id FROM xp_events WHERE installation_id = ? AND action_type = ? AND created_at >= ? LIMIT 1')
        .bind(installationId, action, twentyHoursAgoIso)
        .first();
      if (recentActionXp) {
        effectiveXp = 0;
      }

      const hoursSinceLastUpdate = streak.updated_at
        ? (Date.now() - new Date(streak.updated_at).getTime()) / (1000 * 60 * 60)
        : 24;

      if (!isDevOrTest && hoursSinceLastUpdate < 16) {
        newStreak = streak.current_streak;
        effectiveCheckinDate = streak.last_checkin_date;
      } else if (diff === 1) {
        newStreak += 1;
        if (newStreak > newLongest) newLongest = newStreak;
      } else if (diff === 2 && streak.freeze_count > 0) {
        freezeUsed = true;
        streak.freeze_count -= 1;
        newStreak += 1;
        if (newStreak > newLongest) newLongest = newStreak;
      } else {
        newStreak = 1;
      }
    }
  }

  await repo.updateStreakAndRecordXp({
    installationId,
    newStreak,
    newLongest,
    todayLocal: effectiveCheckinDate,
    freezeCount: streak.freeze_count,
    freezeUsed,
    nowIso,
    action,
    xpAwarded: effectiveXp,
  });

  return c.json({
    success: true,
    current_streak: newStreak,
    longest_streak: newLongest,
    xp_awarded: effectiveXp,
    streak_preserved_by_freeze: freezeUsed,
  });
}

// 3. POST /v1/streak/claim-milestone
streakRoute.post('/streak/claim-milestone', async (c) => {
  const installationId = c.get('installationId') || c.req.header('X-App-Instance-Id') || 'anonymous_default';
  const rawBody = await c.req.json().catch(() => null);
  const bodyResult = MilestoneClaimSchema.safeParse(rawBody ?? {});

  if (!bodyResult.success) {
    return c.json(
      {
        error: {
          code: 'VALIDATION_ERROR',
          message: 'Invalid milestone day. Allowed days: 3, 7, 14, 30.',
        },
      },
      400
    );
  }

  const { milestone_day } = bodyResult.data;

  if (!c.env.DB) {
    return c.json({
      success: true,
      milestone_day,
      reward_type: 'credit',
      bonus_credits: 1,
    });
  }

  const repo = new StreaksRepository(c.env.DB);
  const streak = await repo.getStreak(installationId);

  if (!streak || streak.current_streak < milestone_day) {
    return c.json(
      {
        error: {
          code: 'MILESTONE_NOT_REACHED',
          message: `Your current streak of ${streak?.current_streak ?? 0} has not reached milestone ${milestone_day}.`,
        },
      },
      400
    );
  }

  let rewardType = 'credit';
  let bonusCredits = 0;
  if (milestone_day === 3) {
    rewardType = 'credit';
    bonusCredits = 1;
  } else if (milestone_day === 7) {
    rewardType = 'template_pack';
    bonusCredits = 1;
  } else if (milestone_day === 14) {
    rewardType = 'template_pack';
    bonusCredits = 0;
  } else if (milestone_day === 30) {
    rewardType = 'badge';
    bonusCredits = 2;
  }

  const nowIso = new Date().toISOString();
  const todayIso = nowIso.split('T')[0] ?? '';

  try {
    await repo.claimMilestone({
      installationId,
      milestoneDay: milestone_day,
      rewardType,
      bonusCredits,
      nowIso,
      todayIso,
    });

    return c.json({
      success: true,
      milestone_day,
      reward_type: rewardType,
      bonus_credits: bonusCredits,
    });
  } catch (err: any) {
    const msg = String(err?.message || err).toLowerCase();
    if (msg.includes('unique') || msg.includes('constraint')) {
      return c.json(
        {
          error: {
            code: 'ALREADY_CLAIMED',
            message: `Milestone ${milestone_day} has already been claimed for this installation.`,
          },
        },
        400
      );
    }
    throw err;
  }
});

// 4. POST /v1/streak/earn-freeze - Require a fresh unredeemed rewarded ad watch
streakRoute.post('/streak/earn-freeze', async (c) => {
  const installationId = c.get('installationId') || c.req.header('X-App-Instance-Id') || 'anonymous_default';
  if (!c.env.DB) {
    return c.json({ success: true, freeze_count: 1 });
  }

  const quotaManager = new QuotaManager(c.env);
  const quota = await quotaManager.getQuotaStatus(installationId);
  const isDevOrTest = c.env.ENVIRONMENT === 'development' || c.env.ENVIRONMENT === 'test';
  const todayUtc = new Date().toISOString().split('T')[0] ?? '';

  const repo = new StreaksRepository(c.env.DB);
  const streak = await repo.getStreak(installationId);

  if (!isDevOrTest) {
    const adsRedeemedToday =
      streak?.last_freeze_ad_date === todayUtc ? (streak.last_freeze_ads_count ?? 0) : 0;
    if (quota.rewarded_ads_watched_today <= adsRedeemedToday) {
      return c.json(
        {
          error: {
            code: 'AD_REQUIRED',
            message: 'Watch a rewarded ad to earn a streak freeze.',
          },
        },
        400
      );
    }
  }

  if (streak && streak.freeze_count >= 2) {
    return c.json(
      {
        error: {
          code: 'MAX_FREEZES_REACHED',
          message: 'You already have the maximum of 2 streak freezes.',
        },
      },
      400
    );
  }

  const nowIso = new Date().toISOString();
  const result = await repo.earnFreeze(
    installationId,
    nowIso,
    todayUtc,
    quota.rewarded_ads_watched_today
  );

  if (!result.granted) {
    return c.json(
      {
        error: {
          code: 'MAX_FREEZES_REACHED',
          message: 'You already have the maximum of 2 streak freezes.',
        },
      },
      400
    );
  }

  return c.json({
    success: true,
    freeze_count: result.freezeCount,
  });
});
