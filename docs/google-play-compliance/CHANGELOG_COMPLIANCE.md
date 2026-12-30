# Compliance Audit Changelog — ReplyVibe AI (`vibekitai`)

**Date:** 2026-12-30  
**Base Commit:** `743c4ac` (`chore(store): add v1.1.1 phone screenshots`)  
**Dependencies Changed:** None (`pubspec.yaml` and `package.json` unchanged)

---

## Changes Made in Google Play Compliance Pass

### Android Manifest & Flutter App
- `app/android/app/src/main/AndroidManifest.xml` — Added `android:enableOnBackInvokedCallback="true"` on `<application>` for Android 13–16 Predictive Back navigation.
- `app/lib/features/settings/privacy_policy_screen.dart` — Clarified that Google Play Integrity is optional server-side device integrity verification (preventing inaccurate implied client-side collection before the native plugin exists).
- `app/lib/core/widgets/loading_shimmer.dart` — Updated `_LoadingShimmerState` to pause `_controller` when `MediaQuery.disableAnimationsOf(context)` is enabled (`LOW-01` accessibility/battery fix).

### Public Web Legal Pages
- `app/web/privacy.html` — Replaced stale `"Quick Chat Bubble on Android"` overlay text with accurate Quick Reply keyboard shortcut & text selection disclosure matching `ChatShortcutService.kt` / `ProcessTextActivity` and `privacy_policy_screen.dart`.
- `app/web/terms.html` — Replaced hardcoded `"Google Gemini 2.0 generative AI technology"` with accurate configured generative AI models wording (Google Gemini & OpenAI-compatible inference providers).
- `docs/privacy.html` & `docs/index.html` — Synchronized stale privacy pages (removed inaccurate `"Zero-Retention Privacy Promise"` / `"NEVER permanently store"` / Gemini-only / Cloudflare-only text; added Quick Reply disclosure, 24h idempotency retry cache, operational telemetry & safety reports, Vercel/Neon Postgres, and configured AI inference providers).
- `docs/terms.html` — Replaced hardcoded `"Google Gemini 2.0 generative AI technology"` wording to match `app/web/terms.html`.

### Prior QA Bug-Remediation Changes Already in Working Tree (see `docs/bug-audit/CHANGELOG.md`)
- Backend: `admob_ssv.ts`, `routes/ads.ts`, `db/ads.repo.ts`, `errors/app_error.ts`, `ai/pipeline.ts`, `admin/ui.ts`, `middleware/rate_limit.ts`, `quota/quota_manager.ts`, `routes/streak.ts`, `wrangler.toml`, `deploy*.{sh,ps1}`, `test/qa_regression.test.ts`.
- Flutter: `api_exception.dart`, `app_providers.dart`, `billing_service.dart`, `main.dart`, `voice_profile_service.dart`, `quota_badge.dart`, `report_ai_dialog.dart`, `achievements_screen.dart`, `caption_lab_screen.dart`, `card_maker_screen.dart`, `home_screen.dart`, `reply_studio_screen.dart`, `help_support_screen.dart`, `streak_screen.dart`, `vibe_check_screen.dart`, `voice_profile.dart`, `test/qa_regression_test.dart`.

---

## Documentation Created (`docs/google-play-compliance/` — 15 files)
1. `POLICY_COMPLIANCE_MATRIX.md`
2. `SECURITY_AUDIT_REPORT.md`
3. `PRIVACY_POLICY.md`
4. `DATA_SAFETY_DECLARATION.md`
5. `PERMISSIONS_AUDIT.md`
6. `SDK_AND_DEPENDENCY_AUDIT.md`
7. `ADMOB_COMPLIANCE.md`
8. `STORE_LISTING.md`
9. `PLAY_CONSOLE_SETUP_GUIDE.md`
10. `CLOSED_TESTING_GUIDE.md`
11. `QA_TEST_REPORT.md`
12. `RELEASE_CHECKLIST.md`
13. `CHANGELOG_COMPLIANCE.md`
14. `MANUAL_ACTIONS_REQUIRED.md`
15. `FINAL_RELEASE_READINESS_REPORT.md`
