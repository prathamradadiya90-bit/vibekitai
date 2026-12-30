# Security Audit Report — ReplyVibe AI (`vibekitai`)

**Date:** 2026-12-30  
**Standard Reference:** OWASP MASVS / Google Play Security Policies  
**Cross-reference:** [docs/bug-audit/SECURITY_REPORT.md](file:///Users/pc/Documents/vibekitai/docs/bug-audit/SECURITY_REPORT.md)

---

## 1. Android Platform & Network Security Posture

| Control | Implementation Evidence | Status |
|---|---|---|
| Cleartext HTTP blocked in release | `network_security_config.xml`: `<base-config cleartextTrafficPermitted="false">` | PASS |
| Cloud backup & device transfer disabled | `AndroidManifest.xml`: `android:allowBackup="false"` + `data_extraction_rules.xml` excluding all domains | PASS |
| Exported components restricted | `MainActivity` (launcher/share), `ProcessTextActivity` (`PROCESS_TEXT`), `ChatShortcutService` (`BIND_INPUT_METHOD`); `QuickReplyActivity` and notification receivers `exported="false"` | PASS |
| Dynamic BroadcastReceiver protection | `MainActivity.kt` registers PiP copy receiver with `Context.RECEIVER_NOT_EXPORTED` on Android 13+ | PASS |
| Screen-capture protection on Quick Reply | `QuickReplyActivity.kt` applies `WindowManager.LayoutParams.FLAG_SECURE` | PASS |
| Clipboard privacy guard | `QuickReplyActivity.kt` skips `IS_SENSITIVE` clipboard items on read and limits payload to 4,096 chars | PASS |
| Release signing & R8 full mode | `build.gradle.kts` requires `key.properties` for release builds (`isMinifyEnabled = true`, `isShrinkResources = true`, `android.enableR8.fullMode=true`, `WorkDatabase_Impl` keep rule) | PASS *(config)* / BLOCKED *(missing `key.properties`)* |
| Debug/developer options gated | `settings_screen.dart` gates developer server endpoint behind `AppConfig.isDev && _developerModeUnlocked` (`!kReleaseMode`) | PASS |
| No hardcoded backend secrets in app | Only public AdMob unit IDs, Play product IDs, and API URL in `app_config.dart` | PASS |

---

## 2. Backend & Monetization Security Vulnerabilities

| ID | Description | Severity | Affected Files | Root Cause & Fix | Verification | Status |
|---|---|---|---|---|---|---|
| CRIT-01 | AdMob SSV HTTP Parameter Pollution partial-signature bypass | P0 | `backend/src/security/admob_ssv.ts`, `backend/src/routes/ads.ts` | Rejects duplicate keys (`400`/`false`), validates strict suffix regex `/^&signature=[^&]+(?:&key_id=[^&]+)?$/`, enforces ±15 min timestamp & mandatory nonce outside dev/test. | Node regex & guard check PASS; `vitest` blocked | FIXED BUT NOT FULLY VERIFIED |
| CRIT-02 | Cloudflare deploy scripts defaulted to `ENVIRONMENT="development"` | P0 | `backend/wrangler.toml`, `backend/deploy*.{sh,ps1}` | Set default `[vars]` to `"production"`, isolated `[env.dev.vars]`, updated scripts to `--env production`. | Static diff inspection | FIXED BUT NOT FULLY VERIFIED |
| CRIT-03 | Unauthenticated `X-App-Instance-Id` & `'anonymous_default'` | P0 | `backend/src/middleware/installation.ts`, `app/pubspec.yaml` | Flutter lacks native Android Play Integrity plugin; cannot flip `REQUIRE_SESSION_TOKEN=true` without breaking live apps. | Confirmed absent in codebase | BLOCKED |
| HIGH-01 | Streak Freeze rewarded ad double-dip | P1 | `backend/src/quota/quota_manager.ts`, `backend/src/routes/streak.ts` | Added `getFreezeAdsWatchedToday()` filtering `ad_network LIKE 'streak_freeze%'`. | Code review + grep; `vitest` blocked | FIXED BUT NOT FULLY VERIFIED |
| HIGH-03 | Rate limiter `unknown_ip` global self-DoS, abuse-ban pollution & proxy header precedence | P1 | `backend/src/middleware/rate_limit.ts` | Skips shared IP bucket and `recordAbuseSignal` when `!hasResolvedIp`; prioritizes `X-Forwarded-For` → `X-Real-IP` under `TRUST_PROXY=true`. | Code review + `qa_regression.test.ts`; `vitest` blocked | FIXED BUT NOT FULLY VERIFIED |
| HIGH-04 | Referral farming without Play Integrity attestation | P1 | `backend/src/routes/referrals.ts`, `app/pubspec.yaml` | Depends on `CRIT-03` client attestation before enabling `REQUIRE_PLAY_INTEGRITY_FOR_REFERRALS`. | Confirmed absent in codebase | BLOCKED |
| MED-03 | `verify-reward` inflated `credits_added` for freeze/nonce-only matches | P2 | `backend/src/db/ads.repo.ts`, `backend/src/routes/ads.ts` | Added `getVerifiedTransactionStatus()` returning `credits_added: 0` when non-credit or replay. | Code review + `qa_regression.test.ts` | FIXED BUT NOT FULLY VERIFIED |
| MED-06 | Admin token stored in `localStorage` | P2 | `backend/src/admin/ui.ts` | Migrated to `sessionStorage`; HttpOnly cookie migration recommended as follow-up. | Static diff inspection | FIXED BUT NOT FULLY VERIFIED |

---

## 3. Executable Security Verification Performed (Node v24.12.0)

- `timingSafeEqual` (`backend/src/security/crypto_timing.ts`): PASS
- `validateOutboundUrl` SSRF defense (`backend/src/security/safe_fetch.ts`): PASS
- `mintSessionToken` / `verifySessionToken` HMAC-SHA256 JWT round-trip, tamper, wrong-secret, expiry (`backend/src/security/session_tokens.ts`): PASS
- Zero SQL template interpolation (`.prepare(\`...\${`) in `backend/src/`: PASS
- All `/v1/admin/*` endpoints guarded by `adminAuthMiddleware()`: PASS

---

## 4. Remaining Limitations

- Full `tsc --noEmit`, `vitest run`, `flutter analyze`, dependency CVE scan (`npm audit` / `osv-scanner`), and signed `.aab` inspection (`dexdump`, `bundletool`) could not run locally due to missing `node_modules`, Flutter SDK, and `app/android/key.properties`.
