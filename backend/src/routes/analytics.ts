import { Hono } from 'hono';
import { z } from 'zod';
import { AppHonoEnv } from '../types';
import { AnalyticsRepository } from '../db/analytics.repo';

export const analyticsRoute = new Hono<AppHonoEnv>();

const ALLOWED_EVENTS = [
  'onboarding_complete',
  'generate_success',
  'quota_exceeded',
  'ad_load_success',
  'ad_load_fail',
  'ad_impression',
  'ad_reward_granted',
  'ad_dismissed_early',
  'paywall_view',
  'paywall_cta_tap',
  'purchase_success',
  'streak_day_n',
  'share_card',
  'referral_claimed',
  'referral_shared',
  'in_app_review_prompt_shown',
  'in_app_review_dismissed',
  'in_app_review_accepted',
] as const;

const SafeTagSchema = z
  .string()
  .trim()
  .max(64)
  .regex(/^[a-zA-Z0-9_.\-:]+$/)
  .optional();

const SingleAnalyticsEventSchema = z
  .object({
    event_name: z.enum(ALLOWED_EVENTS),
    action_type: SafeTagSchema,
    plan_id: SafeTagSchema,
    source: SafeTagSchema,
    variant: SafeTagSchema,
    error_code: SafeTagSchema,
  })
  .strict();

const AnalyticsBatchSchema = z
  .object({
    events: z.array(SingleAnalyticsEventSchema).min(1).max(20),
  })
  .strict();

// Supports single event payload or batched array payload while strictly rejecting PII/freeform text
analyticsRoute.post('/analytics', async (c) => {
  const installationId =
    c.get('installationId') || c.req.header('X-App-Instance-Id') || 'anonymous_default';
  const rawBody = await c.req.json().catch(() => null);
  if (!rawBody || typeof rawBody !== 'object') {
    return c.json(
      { error: { code: 'VALIDATION_ERROR', message: 'Invalid analytics payload.' } },
      400
    );
  }

  let parsedEvents;
  if (Array.isArray((rawBody as any).events)) {
    const batchResult = AnalyticsBatchSchema.safeParse(rawBody);
    if (!batchResult.success) {
      return c.json(
        { error: { code: 'VALIDATION_ERROR', message: 'Invalid analytics batch.' } },
        400
      );
    }
    parsedEvents = batchResult.data.events;
  } else {
    const singleResult = SingleAnalyticsEventSchema.safeParse(rawBody);
    if (!singleResult.success) {
      return c.json(
        { error: { code: 'VALIDATION_ERROR', message: 'Invalid analytics event.' } },
        400
      );
    }
    parsedEvents = [singleResult.data];
  }

  const repo = new AnalyticsRepository(c.env.DB);
  const recorded = await repo.recordEvents(installationId, parsedEvents);

  return c.json({
    success: true,
    accepted: parsedEvents.length,
    persisted: recorded,
  });
});

