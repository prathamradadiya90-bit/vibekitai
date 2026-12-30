import { Hono } from 'hono';
import { AppHonoEnv } from '../types';
import { StreakCheckinSchema, MilestoneClaimSchema } from '../schemas/validation';
import { QuotaManager } from '../quota/quota_manager';
import { StreaksRepository, type StreakRecord } from '../db/streaks.repo';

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

function getDayDiff(todayUtc: string, lastCheckin: string): number {
  return (Date.parse(todayUtc) - Date.parse(lastCheckin)) / 86_400_000;
}

function activeStreak(streak: StreakRecord, todayUtc: string): number {
  const days = getDayDiff(todayUtc, streak.last_checkin_date);
  return days > (streak.freeze_count > 0 ? 2 : 1) ? 0 : streak.current_streak;
}

// 1. GET /v1/streak
streakRoute.get('/streak', handleGetStreak);
streakRoute.get('/streaks', handleGetStreak);
async function handleGetStreak(c: any) {
  const installationId = c.get('installationId') || c.req.header('X-App-Instance-Id') || 'anonymous_default';
  if (!installationId || installationId === 'anonymous_default') {
    return c.json(
      { error: { code: 'UNAUTHORIZED', message: 'Valid X-App-Instance-Id header is required.' } },
      401
    );
  }
  const nowIso = new Date().toISOString();
  const todayUtc = nowIso.slice(0, 10);

  if (!c.env.DB) {
    return c.json({
      current_streak: 1,
      longest_streak: 1,
      last_checkin_date: todayUtc,
      freeze_count: 1,
      checked_in_today: true,
      total_xp: 50,
      level: 1,
      claimed_milestones: [],
    });
  }

  const quotaManager = new QuotaManager(c.env);
  const quota = await quotaManager.getQuotaStatus(installationId);
  const repo = new StreaksRepository(c.env.DB);

  await repo.expireStreak(installationId, todayUtc);
  const streakRow = await repo.getOrCreateStreak(installationId, quota.is_pro);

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
  const checkedInToday = streakRow.last_checkin_date === todayUtc;

  return c.json({
    current_streak: activeStreak(streakRow, todayUtc),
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
  if (!installationId || installationId === 'anonymous_default') {
    return c.json(
      { error: { code: 'UNAUTHORIZED', message: 'Valid X-App-Instance-Id header is required.' } },
      401
    );
  }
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

  const { action } = bodyResult.data;
  const isGeneration = action === 'generate';
  const xpAwarded = ACTION_XP[action] || 10;
  const nowIso = new Date().toISOString();
  const todayUtc = nowIso.slice(0, 10);

  if (!c.env.DB) {
    return c.json({
      success: true,
      xp_awarded: xpAwarded,
      streak_preserved_by_freeze: false,
      ...(isGeneration && {
        current_streak: 1,
        longest_streak: 1,
        last_checkin_date: todayUtc,
        checked_in_today: true,
      }),
    });
  }

  const isDevOrTest = c.env.ENVIRONMENT === 'development' || c.env.ENVIRONMENT === 'test';
  // HIGH-03: In production, require a verified successful generation today before
  // advancing the daily 'generate' streak via client check-in.
  if (isGeneration && !isDevOrTest) {
    const genRow = await c.env.DB
      .prepare(
        `SELECT id FROM generation_metadata
         WHERE installation_id = ? AND status = 'success' AND created_at >= ?
         LIMIT 1`
      )
      .bind(installationId, `${todayUtc}T00:00:00.000Z`)
      .first();
    if (!genRow) {
      return c.json(
        {
          error: {
            code: 'GENERATION_REQUIRED',
            message: 'Complete a generation today to advance your daily streak.',
          },
        },
        400
      );
    }
  }

  const quotaManager = new QuotaManager(c.env);
  const quota = await quotaManager.getQuotaStatus(installationId);
  const repo = new StreaksRepository(c.env.DB);
  // Retry if a concurrent check-in or freeze award changed the row.
  for (let attempt = 0; attempt < 3; attempt++) {
    const streak = await repo.getOrCreateStreak(installationId, quota.is_pro);
    const days = getDayDiff(todayUtc, streak.last_checkin_date);
    const remainingStreak = activeStreak(streak, todayUtc);
    const advancesStreak = isGeneration && (streak.last_checkin_date === '' || days > 0);
    const freezeUsed = advancesStreak && days === 2 && remainingStreak > 0;
    const newStreak = advancesStreak ? remainingStreak + 1 : remainingStreak;
    const newLongest = Math.max(newStreak, streak.longest_streak);
    const checkinDate = advancesStreak ? todayUtc : streak.last_checkin_date;
    const freezeCount = streak.freeze_count - Number(freezeUsed);
    const awarded = await repo.updateStreakAndRecordXp({
      streak,
      newStreak,
      newLongest,
      checkinDate,
      freezeCount,
      freezeUsed,
      nowIso,
      action,
      xpAwarded: days < 0 ? 0 : xpAwarded,
    });
    if (awarded === null) continue;

    return c.json({
      success: true,
      current_streak: newStreak,
      longest_streak: newLongest,
      last_checkin_date: checkinDate,
      freeze_count: freezeCount,
      checked_in_today: checkinDate === todayUtc,
      xp_awarded: awarded,
      streak_preserved_by_freeze: freezeUsed,
    });
  }

  return c.json({ error: { code: 'STREAK_BUSY', message: 'Please try again.' } }, 409);
}

// 3. POST /v1/streak/claim-milestone
streakRoute.post('/streak/claim-milestone', async (c) => {
  const installationId = c.get('installationId') || c.req.header('X-App-Instance-Id') || 'anonymous_default';
  if (!installationId || installationId === 'anonymous_default') {
    return c.json(
      { error: { code: 'UNAUTHORIZED', message: 'Valid X-App-Instance-Id header is required.' } },
      401
    );
  }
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

  const nowIso = new Date().toISOString();
  const todayIso = nowIso.slice(0, 10);
  const currentStreak = streak ? activeStreak(streak, todayIso) : 0;
  if (currentStreak < milestone_day) {
    return c.json(
      {
        error: {
          code: 'MILESTONE_NOT_REACHED',
          message: `Your current streak of ${currentStreak} has not reached milestone ${milestone_day}.`,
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
  if (!installationId || installationId === 'anonymous_default') {
    return c.json(
      { error: { code: 'UNAUTHORIZED', message: 'Valid X-App-Instance-Id header is required.' } },
      401
    );
  }
  if (!c.env.DB) {
    return c.json({ success: true, freeze_count: 1 });
  }

  const quotaManager = new QuotaManager(c.env);
  const freezeAdsWatchedToday = await quotaManager.getFreezeAdsWatchedToday(installationId);
  const isDevOrTest = c.env.ENVIRONMENT === 'development' || c.env.ENVIRONMENT === 'test';
  const todayUtc = new Date().toISOString().split('T')[0] ?? '';

  const repo = new StreaksRepository(c.env.DB);
  const streak = await repo.getStreak(installationId);

  if (!isDevOrTest) {
    const adsRedeemedToday =
      streak?.last_freeze_ad_date === todayUtc ? (streak.last_freeze_ads_count ?? 0) : 0;
    if (freezeAdsWatchedToday <= adsRedeemedToday) {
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
  await repo.expireStreak(installationId, todayUtc);
  const result = await repo.earnFreeze(
    installationId,
    nowIso,
    todayUtc,
    freezeAdsWatchedToday,
    isDevOrTest
  );

  if (!result.granted) {
    if (result.reason === 'ad_required') {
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
