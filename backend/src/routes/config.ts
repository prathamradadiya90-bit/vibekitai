import { Hono } from 'hono';
import { AppHonoEnv } from '../types';
import { getAppConfig } from '../config/app_config';
import { RemoteConfigRepository } from '../db/remote_config.repo';

export const configRoute = new Hono<AppHonoEnv>();

configRoute.get('/config', async (c) => {
  const cfg = getAppConfig(c.env);

  c.header('Cache-Control', 'public, max-age=60, s-maxage=60');

  const baseConfig = {
    app_name: 'VibeKit AI',
    display_name: 'ReplyVibe AI',
    version: '1.1.2',
    model: cfg.geminiModel,
    maintenance_mode: false,
    daily_free_credits: cfg.maxDailyFreeCredits,
    reward_credits_per_ad: cfg.rewardCreditsPerAd,
    max_daily_rewards: cfg.maxDailyRewards,
    monthly_pro_credits: cfg.monthlyProCredits,
    pricing: {
      weekly: { id: 'vibekit_pro_weekly', default_inr: 49 },
      monthly: { id: 'vibekit_pro_monthly', default_inr: 99 },
      yearly: { id: 'vibekit_pro_yearly', default_inr: 699, trial_days: 3 },
      lifetime: { id: 'vibekit_pro_lifetime', default_inr: 1499 },
    },
    feature_flags: {
      bio_lab: true,
      streaks_and_rewards: true,
      interstitial_ads: true,
      referrals: true,
      credit_packs: c.env.ENABLE_CREDIT_PACKS === 'true',
    },
    ad_settings: {
      interstitial_min_interval_seconds: 180,
      interstitial_max_per_day: 3,
      rewarded_max_per_day: cfg.maxDailyRewards,
    },
    paywall: {
      variant: 'default',
      max_full_screens_per_session: 1,
    },
    privacy_policy_url: 'https://replyvibe-api.vercel.app/privacy-policy',
    terms_of_service_url: 'https://replyvibe-api.vercel.app/terms',
  };

  try {
    const remoteRepo = new RemoteConfigRepository(c.env?.DB);
    const dynamicOverrides = await remoteRepo.getLatestConfig<Record<string, any>>('app_remote_config');
    if (dynamicOverrides?.value && typeof dynamicOverrides.value === 'object') {
      const ov = dynamicOverrides.value;
      const flatVariant = typeof ov.paywall_variant === 'string' ? { variant: ov.paywall_variant } : {};
      const pick = <T extends Record<string, unknown>>(src: unknown, keys: string[]): Partial<T> => {
        if (!src || typeof src !== 'object') return {};
        const out: Record<string, unknown> = {};
        for (const k of keys) {
          if (Object.prototype.hasOwnProperty.call(src, k)) {
            out[k] = (src as Record<string, unknown>)[k];
          }
        }
        return out as Partial<T>;
      };

      const safeTopLevel = pick<typeof baseConfig>(ov, [
        'maintenance_mode',
        'daily_free_credits',
        'reward_credits_per_ad',
        'max_daily_rewards',
        'monthly_pro_credits',
      ]);

      const remoteFlags = pick<typeof baseConfig.feature_flags>(ov.feature_flags, [
        'bio_lab',
        'streaks_and_rewards',
        'interstitial_ads',
        'referrals',
        'credit_packs',
      ]);
      // Env flag ENABLE_CREDIT_PACKS is the authoritative master switch so clients never
      // purchase a credit pack that POST /v1/purchases/credit-pack would reject with 403.
      const envCreditPacksEnabled = c.env.ENABLE_CREDIT_PACKS === 'true';

      return c.json({
        ...baseConfig,
        ...safeTopLevel,
        pricing: {
          ...baseConfig.pricing,
          ...pick<typeof baseConfig.pricing>(ov.pricing, ['weekly', 'monthly', 'yearly', 'lifetime']),
        },
        feature_flags: {
          ...baseConfig.feature_flags,
          ...remoteFlags,
          credit_packs: envCreditPacksEnabled && (remoteFlags.credit_packs ?? true),
        },
        ad_settings: {
          ...baseConfig.ad_settings,
          ...pick<typeof baseConfig.ad_settings>(ov.ad_settings, [
            'interstitial_min_interval_seconds',
            'interstitial_max_per_day',
            'rewarded_max_per_day',
          ]),
        },
        paywall: {
          ...baseConfig.paywall,
          ...flatVariant,
          ...pick<typeof baseConfig.paywall>(ov.paywall, ['variant', 'max_full_screens_per_session']),
        },
      });
    }
  } catch {
    // Fall back to base config if DB read fails
  }

  return c.json(baseConfig);
});
