# QA Test Report — ReplyVibe AI (`vibekitai`)

**Date:** 2026-12-30  
**Host OS:** macOS  
**Available Toolchains:** `node` v24.12.0, `npm` 11.6.2, `java`  
**Unavailable Toolchains / Artifacts:** `flutter`, `dart`, `gradle`, `tsc`, `vitest`, `backend/node_modules`, `app/.dart_tool`, `app/android/key.properties`, `backend/.env`, Android emulator/device

---

## 1. Executable Checks Actually Run (Passed)

Executed directly with `node` v24.12.0 (native TypeScript type-stripping, zero mock fabrications):

| # | Check / Scenario | Target | Result |
|---|---|---|---|
| 1 | `timingSafeEqual` (equal, unequal, length-mismatch) | `backend/src/security/crypto_timing.ts` | PASS |
| 2 | `validateOutboundUrl` SSRF defense (blocks `127.0.0.1`, `169.254.169.254`, `10.0.0.1`, `localhost`; allows HTTPS public API) | `backend/src/security/safe_fetch.ts` | PASS |
| 3 | `mintSessionToken` / `verifySessionToken` round-trip, tamper rejection, wrong-secret rejection, expiry rejection | `backend/src/security/session_tokens.ts` | PASS |
| 4 | `AppError('Maintenance', 'MAINTENANCE_MODE', 503)` runtime instantiation and `ErrorCode` union member check | `backend/src/errors/app_error.ts` | PASS |
| 5 | AdMob SSV duplicate-key guard presence & exact suffix regex extracted from source (accepts standard `&signature=...&key_id=...`, rejects injected params and empty sig) | `backend/src/security/admob_ssv.ts` | PASS |
| 6 | Delimiter balance (`()`, `{}`, `[]`) syntax check across all 27 modified and newly created `.ts`/`.dart` files | All modified/new `.ts` & `.dart` | PASS |

**Prior-session static checks also confirmed:**
- Enum parity check (Node): Dart ↔ backend Zod parity for writing languages, reply tones, caption vibes, bio vibes, and vibe modes.
- Schema parser check (Node): all 26 tables/columns aligned in `backend/src/db/postgres_schema.sql`.
- Reference grep: confirmed `getTotalRewardedAdsWatchedToday` retained for `backend/test/critical_bugs_fixes.test.ts:1359`, zero stale callers elsewhere, and zero SQL template interpolation (`.prepare(\`...\${...}`) in `backend/src/`.

---

## 2. Automated Regression Tests Added (Written, Not Executed — Missing SDKs)

### Backend — `backend/test/qa_regression.test.ts` (7 Vitest cases)
1. `CRIT-01`: `verifyAdMobSsvSignature` rejects duplicate query parameters and trailing params after `&signature=`.
2. `CRIT-01`: `GET /v1/ads/ssv` returns `400` on duplicate query parameter keys.
3. `HIGH-01`: Credit-only rewarded ads do NOT qualify for `POST /v1/streak/earn-freeze` (no double-dip); dedicated `streak_freeze` ad succeeds.
4. `MED-03`: `AdsRepository.getVerifiedTransactionStatus` distinguishes `streak_freeze`, credit transactions, and nonce-only matches.
5. `MED-04`: `handleSubscriptionLifecycleUpdate` clears `pro_expires_at` to `NULL` when active Lifetime VIP exists.
6. `MED-02`: `POST /v1/reply` returns `503 MAINTENANCE_MODE` when remote config sets `maintenance_mode: true`.
7. `HIGH-03`: `rateLimiterMiddleware` avoids shared `unknown_ip` bucket and prioritizes `X-Forwarded-For` over `CF-Connecting-IP` under `TRUST_PROXY=true`.

### Flutter — `app/test/qa_regression_test.dart` (4 test cases)
1. `MED-11`: `ApiException.isQuotaExceeded` excludes `DAILY_REWARD_LIMIT_REACHED` and `RATE_LIMIT_EXCEEDED`, while remaining `true` for `QUOTA_EXCEEDED`.
2. `HIGH-02`: `VoiceProfileService.format*Response` (with `VoiceProfile(enabled: true)`) preserves `isPro`, `proCreditsRemaining`, and `totalCreditsRemaining` across all 4 formatters.
3. `MED-05`: `VoiceProfile.fromMap` and `copyWith` truncate `personaNote` at `VoiceProfile.maxPersonaLength` (`70`) without splitting UTF-16 surrogate pairs.
4. `MED-07`: `QuotaBadge` displays `'Pro · 12 (+3)'`, navigates to `/paywall` on tap, and displays `'Pro · 3 bonus'` when Pro credits hit `0`.

---

## 3. Blocked / Skipped Commands (Environment Limitations)

| Command | Status | Reason |
|---|---|---|
| `npx tsc --noEmit` (backend) | BLOCKED | `tsc` not installed and `backend/node_modules` missing |
| `npx vitest run` (backend) | BLOCKED | `vitest` not installed and `backend/node_modules` missing |
| `dart format --output=none --set-exit-if-changed .` | BLOCKED | `dart` SDK not installed |
| `flutter analyze` | BLOCKED | `flutter` SDK not installed |
| `flutter test` / `flutter test --coverage` | BLOCKED | `flutter` SDK not installed |
| `flutter build appbundle --release` | BLOCKED | `flutter` SDK, `gradle`, and `app/android/key.properties` missing |
| `app/tool/check_android_release.sh` | BLOCKED | Android release signing keystore / `key.properties` missing |
| Android emulator / real-device release QA | BLOCKED | No device/emulator/SDK available |
| Node `--experimental-transform-types` / `node:module` `registerHooks` importing `ads.repo.ts` | BLOCKED | Crashed in sandbox with macOS `SecItemCopyMatching failed -50` (exit 139); `ads.repo.ts` uses TS parameter properties unsupported in strip-only mode |

---

## 4. Recommended Developer Verification Commands

Run in an environment with Flutter SDK, Node dependencies (`npm ci` in `backend/`), and Android release keystore configured:

```bash
# Backend
cd backend && npm ci && npx tsc --noEmit && npx vitest run

# Flutter
cd app && flutter pub get && dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test --coverage
flutter build appbundle --release
```
