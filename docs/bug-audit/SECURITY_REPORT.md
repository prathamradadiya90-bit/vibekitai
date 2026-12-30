# Security Report — ReplyVibe AI (`vibekitai`)

**Date:** 2026-12-30  
**Scope:** Backend API, authentication/authorization, AdMob SSV, billing, rate limiting, admin console, SSRF defenses, privacy disclosures, and Flutter client storage/network boundaries.

---

## 1. Vulnerabilities Identified & Remediated

| ID | Vulnerability | Severity | Fix Implemented | Status |
|---|---|---|---|---|
| CRIT-01 | AdMob SSV HTTP Parameter Pollution (duplicate query keys & unsigned trailing parameters after `&signature=`) | P0 — Critical | Reject duplicate query keys in `ads.ts` (`400`) and `admob_ssv.ts` (`false`); enforce strict suffix regex `/^&signature=[^&]+(?:&key_id=[^&]+)?$/`; enforce ±15 min `timestamp` freshness and mandatory `nonce` outside dev/test. | FIXED BUT NOT FULLY VERIFIED |
| CRIT-02 | Cloudflare production deploy scripts defaulted to `ENVIRONMENT="development"` (risking dev SSV/auth bypasses) | P0 — Critical | Set default `[vars]` to `ENVIRONMENT = "production"`; added `[env.dev.vars]` for local dev; updated `deploy-to-cloudflare.sh`, `deploy.ps1`, and `deploy-to-cloudflare.ps1` to pass `--env production`. | FIXED BUT NOT FULLY VERIFIED |
| HIGH-01 | Streak Freeze ad double-dip (single credit rewarded ad could also claim a streak freeze) | P1 — High | Added `getFreezeAdsWatchedToday()` filtering `ad_network LIKE 'streak_freeze%'` in `quota_manager.ts`; switched `/v1/streak/earn-freeze` to enforce dedicated freeze ads. | FIXED BUT NOT FULLY VERIFIED |
| HIGH-03 | Rate-limiter `unknown_ip` global self-DoS, `'unknown_ip'` abuse-signal ban risk, and `CF-Connecting-IP` overriding `X-Forwarded-For` under `TRUST_PROXY=true` | P1 — High | Skipped shared IP bucket and `recordAbuseSignal` when `!hasResolvedIp`; switched `TRUST_PROXY=true` precedence to `X-Forwarded-For` → `X-Real-IP`. | FIXED BUT NOT FULLY VERIFIED |
| MED-03 | `verify-reward` inflated `credits_added` response on `streak_freeze` receipts and nonce-only replays | P2 — Medium | Added `getVerifiedTransactionStatus()` returning `{ verified, isStreakFreeze, matchedByNonceOnly }` and returning `credits_added: 0` when not a credit grant. | FIXED BUT NOT FULLY VERIFIED |
| MED-06 | Admin bearer token persisted in `localStorage` | P2 — Medium | Migrated Admin UI token storage to `sessionStorage` so tokens clear when the browser tab closes. | FIXED BUT NOT FULLY VERIFIED |
| MED-10 | Privacy disclosure drift (in-app FAQ & `app/web/privacy.html` vs backend Privacy Policy) | P2 — Medium | Disclosed 24-hour idempotency retry cache, Vercel/Neon Postgres, and configured AI inference providers (Gemini & OpenAI-compatible APIs such as NVIDIA-hosted models). | FIXED BUT NOT FULLY VERIFIED |

---

## 2. Existing Security Controls Verified Clean

- **Live Node v24.12.0 verification executed:**
  - `timingSafeEqual` constant-time string comparison (`backend/src/security/crypto_timing.ts`) — PASS.
  - `validateOutboundUrl` SSRF protection blocking loopback, RFC1918 private networks, localhost, and cloud metadata `169.254.169.254` (`backend/src/security/safe_fetch.ts`) — PASS.
  - `mintSessionToken` / `verifySessionToken` HMAC-SHA256 JWT round-trip, tamper rejection, wrong-secret rejection, and expiration check (`backend/src/security/session_tokens.ts`) — PASS.
- **Static review confirmed:**
  - Zero SQL template interpolation (`.prepare(\`...\${`) found in `backend/src/`.
  - All `/v1/admin/*` routes sit behind `adminAuthMiddleware()` (`backend/src/routes/admin.ts:22`).
  - No hardcoded production secrets or `app/android/key.properties` committed in repo.
  - `POST /v1/privacy/delete-data` scoped correctly under `/v1`, feedback/analytics schemas validated strictly with Zod.

---

## 3. Remaining Unresolved Security Risks

| ID | Risk | Severity | Why Unresolved / Required Action |
|---|---|---|---|
| CRIT-03 | Unauthenticated `X-App-Instance-Id` & `'anonymous_default'` allow identity spoofing/rotation | P0 — Critical | Flutter client lacks native Android Play Integrity plugin (`app/pubspec.yaml`) and does not call `/v1/auth/attest`. Enabling `REQUIRE_SESSION_TOKEN=true` right now would break 100% of live clients. Integrate Play Integrity SDK + staged rollout before enforcing. |
| HIGH-04 | Referral bonus farming across spoofed installation IDs | P1 — High | Depends on `CRIT-03` native Play Integrity tokens before enabling `REQUIRE_PLAY_INTEGRITY_FOR_REFERRALS`. |
| FOLLOW-UP | Admin token still accessible to JS in `sessionStorage` | P2 — Medium (hardening) | `sessionStorage` limits persistence compared to `localStorage`; migrating to `HttpOnly; Secure; SameSite=Strict` cookies is recommended for stronger XSS defense. |
| FOLLOW-UP | Release signing & live secrets audit | Release Gate | `app/android/key.properties` and `backend/.env` were not present locally; verify production keys, AdMob SSV key URL, and `ENVIRONMENT=production` on the live host before publishing. |
