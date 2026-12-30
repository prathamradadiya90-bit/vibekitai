import { Hono } from 'hono';
import { z } from 'zod';
import { AppHonoEnv } from '../types';
import { verifyPlayIntegrityToken, sha256Hex } from '../security/play_integrity';
import { mintSessionToken } from '../security/session_tokens';
import { QuotaManager } from '../quota/quota_manager';
import { ValidationError, AuthError } from '../errors/app_error';

export const authRoute = new Hono<AppHonoEnv>();

const attestSchema = z.object({
  integrityToken: z.string().optional(),
  nonce: z.string().min(8).max(128).optional(),
});

// Issues a single-use attestation challenge nonce bound to the requesting installationId
// so a Play Integrity verdict cannot be replayed to mint a session for another account.
authRoute.get('/auth/challenge', async (c) => {
  const installation = c.get('installation');
  if (!installation?.id || installation.id === 'anonymous_default') {
    throw new AuthError('Valid X-App-Instance-Id header is required.');
  }
  const quotaManager = new QuotaManager(c.env);
  const nonce = await quotaManager.createAdNonce(installation.id);
  const expectedNonce = await sha256Hex(`${nonce}:${installation.id}`);
  return c.json({
    nonce,
    expectedIntegrityNonce: expectedNonce,
    expiresIn: 600,
  });
});

authRoute.post('/auth/attest', async (c) => {
  const installation = c.get('installation');
  if (!installation?.id || installation.id === 'anonymous_default') {
    throw new AuthError('Valid X-App-Instance-Id header is required.');
  }
  const body = await c.req.json();
  const parsed = attestSchema.safeParse(body);

  if (!parsed.success) {
    throw new ValidationError('Invalid attestation payload.', parsed.error.format());
  }

  const isDevOrTest = c.env.ENVIRONMENT === 'development' || c.env.ENVIRONMENT === 'test';
  const requireNonceBinding = !isDevOrTest && c.env.REQUIRE_SESSION_TOKEN === 'true';
  let expectedIntegrityNonce: string | undefined;

  if (parsed.data.nonce || requireNonceBinding) {
    if (!parsed.data.nonce) {
      throw new AuthError('Attestation challenge nonce is required.');
    }
    if (c.env.DB) {
      const nowIso = new Date().toISOString();
      const consumed = await c.env.DB
        .prepare(
          `UPDATE ad_nonces
           SET used_at = ?
           WHERE nonce = ? AND installation_id = ? AND used_at IS NULL AND expires_at >= ?`
        )
        .bind(nowIso, parsed.data.nonce, installation.id, nowIso)
        .run();
      if ((consumed.meta?.changes ?? 0) === 0 && !isDevOrTest) {
        throw new AuthError('Invalid or expired attestation challenge nonce.');
      }
    }
    expectedIntegrityNonce = await sha256Hex(`${parsed.data.nonce}:${installation.id}`);
  }

  const packageName = c.env.GOOGLE_PLAY_PACKAGE_NAME || 'com.vibekit.vibekit_ai';
  const verdict = await verifyPlayIntegrityToken(
    parsed.data.integrityToken,
    packageName,
    c.env,
    true, // isCreditGrant
    expectedIntegrityNonce
  );

  if (!verdict.isValid && !isDevOrTest) {
    throw new AuthError(`Hardware integrity attestation failed: ${verdict.error || 'INVALID_DEVICE'}`);
  }

  const deviceHash = await sha256Hex(parsed.data.integrityToken || installation.id);
  const secret =
    c.env.SESSION_SECRET ||
    c.env.ADMIN_SECRET ||
    (isDevOrTest ? 'vibekit_default_session_secret_rotate_in_prod' : '');
  if (!secret) {
    throw new AuthError('Server session signing is not configured in production.');
  }
  const sessionToken = await mintSessionToken(installation.id, deviceHash, secret, 900);

  return c.json({
    success: true,
    sessionToken,
    expiresIn: 900,
    integrityVerdict: verdict.isValid ? 'PASS' : 'TEST_BYPASS',
  });
});
