import { describe, it, expect } from 'vitest';
import app from '../src/index';
import { createMockEnv } from './fixtures';

describe('Phase 8 - Backend AdMob SSV & Reward Verification', () => {
  const env = createMockEnv();

  it('POST /v1/ads/request-nonce issues a valid single-use cryptographic nonce', async () => {
    const res = await app.request(
      '/v1/ads/request-nonce',
      {
        method: 'POST',
        headers: { 'X-App-Instance-Id': 'ad_user_test_1' },
      },
      env
    );

    expect(res.status).toBe(200);
    const json = (await res.json()) as any;
    expect(json.nonce).toMatch(/^nonce_/);
    expect(json.expires_in_seconds).toBe(600);
  });

  it('POST /v1/ads/verify-reward enforces daily reward caps', async () => {
    // 1st rewarded ad
    const res1 = await app.request(
      '/v1/ads/verify-reward',
      {
        method: 'POST',
        headers: { 'X-App-Instance-Id': 'ad_user_cap_test' },
        body: JSON.stringify({ reward_id: 'rw_1' }),
      },
      env
    );
    expect(res1.status).toBe(200);
    const json1 = (await res1.json()) as any;
    expect(json1.verified).toBe(true);
    expect(json1.credits_added).toBe(3);
    expect(json1.free_credits_remaining).toBe(3);
    expect(json1.rewarded_credits_remaining).toBe(3);

    // 2nd rewarded ad
    const res2 = await app.request(
      '/v1/ads/verify-reward',
      {
        method: 'POST',
        headers: { 'X-App-Instance-Id': 'ad_user_cap_test' },
        body: JSON.stringify({ reward_id: 'rw_2' }),
      },
      env
    );
    expect(res2.status).toBe(200);
    const json2 = (await res2.json()) as any;
    expect(json2.verified).toBe(true);
    expect(json2.rewarded_credits_remaining).toBe(6);

    // 3rd nonce request for credits should be rejected upfront with 429 (cap = 2)
    expect(json2.max_rewarded_ads_per_day).toBe(2);
    const nonceBlocked = await app.request(
      '/v1/ads/request-nonce',
      {
        method: 'POST',
        headers: { 'X-App-Instance-Id': 'ad_user_cap_test' },
        body: JSON.stringify({ purpose: 'credits' }),
      },
      env
    );
    expect(nonceBlocked.status).toBe(429);

    // Streak freeze nonce remains allowed even after credit-ad cap is reached
    const freezeNonce = await app.request(
      '/v1/ads/request-nonce',
      {
        method: 'POST',
        headers: { 'X-App-Instance-Id': 'ad_user_cap_test' },
        body: JSON.stringify({ purpose: 'streak_freeze' }),
      },
      env
    );
    expect(freezeNonce.status).toBe(200);
  });

  it('GET /v1/ads/ssv rejects missing or invalid query parameters', async () => {
    const res = await app.request('/v1/ads/ssv?key_id=1', { method: 'GET' }, env);
    expect(res.status).toBe(400);
  });

  it('GET /v1/ads/ssv processes valid test SSV callbacks', async () => {
    const ssvQuery = new URLSearchParams({
      ad_network: '5450213213286189855',
      ad_unit: '1234567890',
      custom_data: JSON.stringify({ nonce: 'nonce_test_valid' }),
      key_id: '3940256099942544',
      reward_amount: '3',
      reward_item: 'credits',
      timestamp: Date.now().toString(),
      transaction_id: `tx_${Date.now()}`,
      user_id: 'ad_user_ssv_test',
      signature: 'MEQCIDz8v+1234567890abcdefghijklmnopqrstuvwxyz1234567890=',
    });

    const res = await app.request(`/v1/ads/ssv?${ssvQuery.toString()}`, { method: 'GET' }, env);
    expect(res.status).toBe(200);
    const text = await res.text();
    expect(text).toBe('OK');
  });
});
