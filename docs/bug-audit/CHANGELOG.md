# Changelog — QA Audit & Remediation

**Date:** 2026-12-30  
**Base Commit:** `743c4ac` (`chore(store): add v1.1.1 phone screenshots`)  
**Dependencies Changed:** None (`package.json` and `pubspec.yaml` untouched)

---

## Files Modified (30 files, `+413 / -119`)

### Backend (13 files)
- `backend/src/security/admob_ssv.ts` — Reject duplicate query keys; enforce strict `&signature=...(&key_id=...)?` suffix regex (`CRIT-01`).
- `backend/src/routes/ads.ts` — Reject duplicate query keys (`400`); enforce ±15 min `timestamp` freshness and mandatory `nonce` outside dev/test; return `credits_added: 0` (and `already_processed: true` when nonce-only) for non-credit reward polls (`CRIT-01`, `MED-03`).
- `backend/src/db/ads.repo.ts` — Added `getVerifiedTransactionStatus()` returning `{ verified, isStreakFreeze, matchedByNonceOnly }`; delegated `isTransactionRecorded()` (`MED-03`).
- `backend/src/errors/app_error.ts` — Added `'MAINTENANCE_MODE'` to `ErrorCode` union (`MED-12`).
- `backend/src/ai/pipeline.ts` — Added cached `RemoteConfigRepository` check returning HTTP `503 MAINTENANCE_MODE` when `maintenance_mode === true` (`MED-02`).
- `backend/src/admin/ui.ts` — Marked `cfgAiProvider` `<select>` disabled with `(env-configured reference)` label (`MED-02`); switched admin token storage from `localStorage` to `sessionStorage` (`MED-06`).
- `backend/src/middleware/rate_limit.ts` — Under `TRUST_PROXY=true`, switched precedence to `X-Forwarded-For` → `X-Real-IP`; added `hasResolvedIp` guard skipping shared `unknown_ip` bucket and `recordAbuseSignal` when IP is unresolved (`HIGH-03`).
- `backend/src/quota/quota_manager.ts` — Added `getFreezeAdsWatchedToday()` excluding credit ads while keeping `getTotalRewardedAdsWatchedToday()` (`HIGH-01`); normalized `pro_expires_at = NULL` when active Lifetime VIP exists (`MED-04`).
- `backend/src/routes/streak.ts` — Switched `POST /v1/streak/earn-freeze` to `getFreezeAdsWatchedToday()` (`HIGH-01`).
- `backend/wrangler.toml` — Changed default `[vars]` to `ENVIRONMENT = "production"`; added `[env.dev.vars]` and documented `[[env.dev.d1_databases]]` requirement (`CRIT-02`, `LOW-02`).
- `backend/deploy-to-cloudflare.sh` — Passed `--env production` to `wrangler deploy` (`CRIT-02`).
- `backend/deploy.ps1` — Passed `--env production` to `wrangler deploy` (`CRIT-02`).
- `backend/deploy-to-cloudflare.ps1` — Passed `--env production` to `wrangler deploy` (`CRIT-02`).

### Flutter / Web (17 files)
- `app/lib/core/network/api_exception.dart` — Excluded `'DAILY_REWARD_LIMIT_REACHED'` from `isQuotaExceeded` (`MED-11`).
- `app/lib/core/providers/app_providers.dart` — Incremented `_refreshVersion++` inside `QuotaNotifier.setPro(bool)` (`CRIT-04`).
- `app/lib/core/services/billing_service.dart` — Added `VoidCallback? onEntitlementRefreshNeeded`; replaced blind downgrade on `402`/`is_verified: false` with server reconciliation (`CRIT-04`).
- `app/lib/main.dart` — Wired `billing.onEntitlementRefreshNeeded` to `quotaProvider.notifier.refresh()` (`CRIT-04`).
- `app/lib/core/services/voice_profile_service.dart` — Forwarded `isPro`, `proCreditsRemaining`, `totalCreditsRemaining` in all four `format*Response` methods (`HIGH-02`).
- `app/lib/core/widgets/quota_badge.dart` — Displayed Pro bonus credits and wrapped Pro pill in `InkWell` navigating to `/paywall` (`MED-07`).
- `app/lib/core/widgets/report_ai_dialog.dart` — Surrogate-safe truncation (`MED-05`).
- `app/lib/features/achievements/presentation/achievements_screen.dart` — Added `if (!mounted) return;` in `addPostFrameCallback` (`MED-08`).
- `app/lib/features/caption_lab/caption_lab_screen.dart` — Surrogate-safe truncation (`MED-05`).
- `app/lib/features/card_maker/card_maker_screen.dart` — Surrogate-safe truncation (`MED-05`).
- `app/lib/features/home/home_screen.dart` — Allowed late rewarded-ad callbacks to verify once (`MED-01`); added `_reportedVerdicts` Set to prevent duplicate Vibe Check reports (`MED-09`).
- `app/lib/features/reply_studio/reply_studio_screen.dart` — Surrogate-safe truncation (`MED-05`).
- `app/lib/features/settings/help_support_screen.dart` — Updated Privacy FAQ to match backend disclosures (`MED-10`).
- `app/lib/features/streaks/presentation/streak_screen.dart` — Added `_watchAdForStreakFreeze()` with `purpose: 'streak_freeze'`, double-tap guard, and post-close late-reward handling (`HIGH-01`).
- `app/lib/features/vibe_check/vibe_check_screen.dart` — Surrogate-safe truncation (`MED-05`).
- `app/lib/models/voice_profile.dart` — Added pure-Dart surrogate-safe `_safeTruncate` for `fromMap` and `copyWith` (`MED-05`).
- `app/web/privacy.html` — Aligned minimal-retention and third-party provider disclosures with `backend/src/routes/privacy.ts` (`MED-10`).

---

## Files Created (8 files)

### Regression Tests (2 files)
- `backend/test/qa_regression.test.ts` — 7 Vitest regression tests (`CRIT-01`, `HIGH-01`, `HIGH-03`, `MED-02`, `MED-03`, `MED-04`).
- `app/test/qa_regression_test.dart` — 4 Flutter regression tests (`HIGH-02`, `MED-05`, `MED-07`, `MED-11`).

### Audit Documentation (6 files)
- `docs/bug-audit/BUG_AUDIT_REPORT.md`
- `docs/bug-audit/QA_TEST_REPORT.md`
- `docs/bug-audit/PERFORMANCE_REPORT.md`
- `docs/bug-audit/SECURITY_REPORT.md`
- `docs/bug-audit/CHANGELOG.md`
- `docs/bug-audit/FINAL_READINESS_REPORT.md`

---

## Behavioral Changes Summary
- Pro / Lifetime VIP users are no longer downgraded client-side due to a single stale/expired purchase item on resume; server entitlement status is authoritative.
- Claiming a Streak Freeze now launches a dedicated `streak_freeze` rewarded ad; normal credit ads cannot be double-dipped for a freeze.
- `POST /v1/ads/verify-reward` returns `credits_added: 0` for `streak_freeze` transactions and nonce-only replays (`already_processed: true`).
- Generation endpoints return HTTP `503 MAINTENANCE_MODE` when remote config sets `maintenance_mode: true`.
- Rate limiting skips the shared `unknown_ip` bucket and abuse-signal recording when client IP headers are absent, and honors `X-Forwarded-For` first under `TRUST_PROXY=true`.
- Pro users with bonus credits see them in `QuotaBadge` and can tap the pill to open `/paywall`.
- `ApiException.isQuotaExceeded` returns `false` for `DAILY_REWARD_LIMIT_REACHED`.
