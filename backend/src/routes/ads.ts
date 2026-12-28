import { Hono } from 'hono';
import { AppHonoEnv } from '../types';
import { AdMobSsvQuerySchema, RewardVerifySchema } from '../schemas/validation';
import { QuotaManager } from '../quota/quota_manager';
import { verifyAdMobSsvSignature } from '../security/admob_ssv';
import { AdsRepository } from '../db/ads.repo';

export const adsRoute = new Hono<AppHonoEnv>();

// 1. Issue a cryptographically fresh single-use nonce for the client to pass in AdMob custom_data
adsRoute.post('/ads/request-nonce', async (c) => {
  const installationId = c.get('installationId') || c.req.header('X-App-Instance-Id') || 'anonymous_default';
  let purpose: string | undefined;
  try {
    const rawText = await c.req.text();
    if (rawText.trim().length > 0) {
      const parsed = JSON.parse(rawText) as { purpose?: unknown };
      if (parsed && typeof parsed.purpose === 'string') {
        purpose = parsed.purpose;
      }
    }
  } catch {
    // Ignore optional body parse errors for legacy empty POST clients
  }

  const quotaManager = new QuotaManager(c.env);
  if (purpose !== 'streak_freeze') {
    const quota = await quotaManager.getQuotaStatus(installationId);
    if (quota.rewarded_ads_watched_today >= quota.max_rewarded_ads_per_day) {
      return c.json(
        {
          error: {
            code: 'DAILY_REWARD_LIMIT_REACHED',
            message: 'Daily rewarded ads limit reached. Upgrade to Pro for 200 monthly AI credits.',
          },
          rewarded_ads_watched_today: quota.rewarded_ads_watched_today,
          max_rewarded_ads_per_day: quota.max_rewarded_ads_per_day,
        },
        429
      );
    }
  }

  const nonce = await quotaManager.createAdNonce(installationId);

  return c.json({
    nonce,
    installation_id: installationId,
    expires_in_seconds: 600,
  });
});

// 2. Official Google AdMob Server-Side Verification (SSV) callback endpoint
adsRoute.get('/ads/ssv', async (c) => {
  const url = new URL(c.req.url);
  const queryResult = AdMobSsvQuerySchema.safeParse(Object.fromEntries(url.searchParams.entries()));

  if (!queryResult.success) {
    return c.text('Invalid SSV query parameters', 400);
  }

  const {
    user_id: installationId,
    transaction_id: transactionId,
    key_id: keyId,
    signature,
    custom_data: customData,
    ad_network: adNetwork,
  } = queryResult.data;

  let isSignatureValid = false;
  const isDevOrTest = c.env.ENVIRONMENT === 'development' || c.env.ENVIRONMENT === 'test';
  const allowBypass = isDevOrTest && (c.env.SKIP_SSV_VERIFY_FOR_DEV === 'true' || c.env.ENVIRONMENT === 'test');
  if (allowBypass) {
    isSignatureValid = true;
  } else {
    isSignatureValid = await verifyAdMobSsvSignature(
      url.search.slice(1),
      keyId,
      signature,
      c.env.ADMOB_SSV_KEY_URL,
      isDevOrTest
    );
  }

  if (!isSignatureValid) {
    console.warn(`AdMob SSV signature rejected for transaction ${transactionId}`);
    return c.text('Signature verification failed', 403);
  }

  let nonce: string | undefined;
  let rewardId: string | undefined;
  let purpose: string | undefined;
  let targetInstallationId = installationId;

  if (customData) {
    try {
      const parsed = JSON.parse(customData);
      if (parsed && typeof parsed === 'object') {
        nonce = parsed.nonce;
        rewardId = parsed.reward_id || parsed.rewardId;
        purpose = parsed.purpose;
        if (!targetInstallationId && (parsed.userId || parsed.installationId || parsed.user_id)) {
          targetInstallationId = parsed.userId || parsed.installationId || parsed.user_id;
        }
      }
    } catch {
      if (customData.startsWith('nonce_')) {
        nonce = customData;
      }
    }
  }

  if (!targetInstallationId) {
    // AdMob console "Verify URL" allows omitting user_id; acknowledge verified probe with 200.
    return c.text('OK: Verified without user_id');
  }

  const quotaManager = new QuotaManager(c.env);
  const recordResult = await quotaManager.recordSsvReward({
    installationId: targetInstallationId,
    transactionId,
    rewardId,
    keyId: parseInt(keyId, 10) || 0,
    adNetwork: adNetwork || 'admob',
    nonce,
    isStreakFreeze: purpose === 'streak_freeze',
  });

  if (!recordResult.success) {
    if (recordResult.reason === 'DUPLICATE_TRANSACTION') {
      return c.text('OK: Duplicate transaction ignored');
    }
    return c.text(`Reward rejected: ${recordResult.reason}`, 400);
  }

  return c.text('OK');
});

// 3. Client polling / verification endpoint: checks if reward was recorded by SSV
adsRoute.post('/ads/verify-reward', async (c) => {
  const installationId = c.get('installationId') || c.req.header('X-App-Instance-Id') || 'anonymous_default';
  const rawText = await c.req.text();
  let rawBody: unknown = {};
  if (rawText.trim().length > 0) {
    try {
      rawBody = JSON.parse(rawText);
    } catch {
      return c.json(
        { error: { code: 'MALFORMED_JSON', message: 'Request body must be valid JSON.' } },
        400
      );
    }
  }
  const bodyResult = RewardVerifySchema.safeParse(rawBody);

  if (!bodyResult.success) {
    return c.json(
      {
        error: {
          code: 'VALIDATION_ERROR',
          message: 'Invalid reward verification payload.',
          details: bodyResult.error.format(),
        },
      },
      400
    );
  }

  const quotaManager = new QuotaManager(c.env);
  const quota = await quotaManager.getQuotaStatus(installationId);
  const creditsPerAd = parseInt(c.env.REWARD_CREDITS_PER_AD || '3', 10);

  const isDevOrTest = c.env.ENVIRONMENT === 'development' || c.env.ENVIRONMENT === 'test';
  const allowBypass = isDevOrTest && (c.env.SKIP_SSV_VERIFY_FOR_DEV === 'true' || c.env.ENVIRONMENT === 'test');
  if (allowBypass) {
    const rewardId = bodyResult.data.reward_id || `dev_reward_${Date.now()}`;
    const recordResult = await quotaManager.recordSsvReward({
      installationId,
      transactionId: `tx_dev_${installationId}_${rewardId}`,
      rewardId,
      keyId: 1,
      adNetwork: 'admob_dev',
    });
    const updatedQuota = await quotaManager.getQuotaStatus(installationId);
    if (!recordResult.success) {
      if (recordResult.reason === 'DUPLICATE_TRANSACTION') {
        return c.json({
          verified: true,
          credits_added: 0,
          already_processed: true,
          credits_remaining: updatedQuota.total_credits_remaining,
          free_credits_remaining: updatedQuota.free_credits_remaining,
          rewarded_credits_remaining: updatedQuota.rewarded_credits_remaining,
          rewarded_ads_watched_today: updatedQuota.rewarded_ads_watched_today,
          max_rewarded_ads_per_day: updatedQuota.max_rewarded_ads_per_day,
        });
      }
      return c.json(
        {
          verified: false,
          error: {
            code: 'DAILY_REWARD_LIMIT_REACHED',
            message: 'Daily rewarded ads limit reached. Upgrade to Pro for 200 monthly AI credits.',
          },
          credits_remaining: updatedQuota.total_credits_remaining,
          free_credits_remaining: updatedQuota.free_credits_remaining,
          rewarded_credits_remaining: updatedQuota.rewarded_credits_remaining,
          rewarded_ads_watched_today: updatedQuota.rewarded_ads_watched_today,
          max_rewarded_ads_per_day: updatedQuota.max_rewarded_ads_per_day,
        },
        429
      );
    }

    return c.json({
      verified: true,
      credits_added: creditsPerAd,
      credits_remaining: updatedQuota.total_credits_remaining,
      free_credits_remaining: updatedQuota.free_credits_remaining,
      rewarded_credits_remaining: updatedQuota.rewarded_credits_remaining,
      rewarded_ads_watched_today: updatedQuota.rewarded_ads_watched_today,
      max_rewarded_ads_per_day: updatedQuota.max_rewarded_ads_per_day,
    });
  }

  let isVerified = false;
  if (c.env.DB) {
    const adsRepo = new AdsRepository(c.env.DB);
    isVerified = await adsRepo.isTransactionRecorded(
      installationId,
      bodyResult.data.transaction_id,
      bodyResult.data.reward_id,
      bodyResult.data.nonce
    );
  }

  const currentQuota = isVerified ? await quotaManager.getQuotaStatus(installationId) : quota;

  return c.json({
    verified: isVerified,
    credits_added: isVerified ? creditsPerAd : 0,
    credits_remaining: currentQuota.total_credits_remaining,
    free_credits_remaining: currentQuota.free_credits_remaining,
    rewarded_credits_remaining: currentQuota.rewarded_credits_remaining,
    rewarded_ads_watched_today: currentQuota.rewarded_ads_watched_today,
    max_rewarded_ads_per_day: currentQuota.max_rewarded_ads_per_day,
  });
});
