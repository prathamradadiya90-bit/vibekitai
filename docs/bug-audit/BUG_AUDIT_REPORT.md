# Bug Audit Report — ReplyVibe AI (`vibekitai`)

**Date:** 2026-12-30  
**Repository:** `/Users/pc/Documents/vibekitai` (`main` @ `743c4ac` + uncommitted remediation changes)  
**Scope:** Flutter mobile/web client (`app/`) and Hono/Cloudflare Workers/Neon Postgres backend (`backend/`)

> [!IMPORTANT]
> Per strict verification rules, fixes that could not be exercised end-to-end with `tsc --noEmit`, `vitest`, `flutter analyze`, `flutter test`, or a release Android build in this environment are classified as **`FIXED BUT NOT FULLY VERIFIED`**, not `FIXED AND VERIFIED`.

---

## Summary Table

| ID | Title | Severity | Module | Final Status |
|---|---|---|---|---|
| CRIT-01 | AdMob SSV HTTP Parameter Pollution partial-signature bypass | P0 — Critical | Backend / Security / Ads | FIXED BUT NOT FULLY VERIFIED |
| CRIT-02 | Cloudflare deploy scripts deploying `ENVIRONMENT="development"` | P0 — Critical | Backend / Infra | FIXED BUT NOT FULLY VERIFIED |
| CRIT-03 | Unauthenticated `X-App-Instance-Id` & `'anonymous_default'` (no Play Integrity client) | P0 — Critical | Backend + Android / Auth | BLOCKED |
| CRIT-04 | Active Pro / Lifetime VIP downgraded to Free on app resume | P0 — Critical | Flutter / Billing | FIXED BUT NOT FULLY VERIFIED |
| HIGH-01 | Streak Freeze rewarded ad double-dip & missing ad launch | P1 — High | Backend + Flutter / Streaks | FIXED BUT NOT FULLY VERIFIED |
| HIGH-02 | `VoiceProfileService.format*Response` dropping quota split fields | P1 — High | Flutter / Quota | FIXED BUT NOT FULLY VERIFIED |
| HIGH-03 | Rate limiter `unknown_ip` global self-DoS, abuse-ban pollution & proxy header precedence | P1 — High | Backend / Middleware | FIXED BUT NOT FULLY VERIFIED |
| HIGH-04 | Referral farming without Play Integrity attestation | P1 — High | Backend + Android / Referrals | BLOCKED |
| MED-01 | Late rewarded-ad callback dropped after `onAdClosed` on Home screen | P2 — Medium | Flutter / Ads | FIXED BUT NOT FULLY VERIFIED |
| MED-02 | Remote config `maintenance_mode` ignored & editable-looking AI provider select | P2 — Medium | Backend + Admin UI | FIXED BUT NOT FULLY VERIFIED |
| MED-03 | `POST /v1/ads/verify-reward` reported `credits_added: 3` for streak freeze & nonce-only matches | P2 — Medium | Backend / Ads | FIXED BUT NOT FULLY VERIFIED |
| MED-04 | `handleSubscriptionLifecycleUpdate` kept stale `pro_expires_at` with active Lifetime VIP | P2 — Medium | Backend / Billing | FIXED BUT NOT FULLY VERIFIED |
| MED-05 | Unsafe UTF-16 `.substring(0, N)` splitting emoji surrogate pairs | P2 — Medium | Flutter / UI & Models | FIXED BUT NOT FULLY VERIFIED |
| MED-06 | Admin bearer token persisted in `localStorage` | P2 — Medium | Backend / Admin UI | FIXED BUT NOT FULLY VERIFIED |
| MED-07 | `QuotaBadge` hid Pro bonus credits and lacked `/paywall` tap action | P2 — Medium | Flutter / UI | FIXED BUT NOT FULLY VERIFIED |
| MED-08 | Missing `mounted` check inside `addPostFrameCallback` on Achievements screen | P2 — Medium | Flutter / Lifecycle | FIXED BUT NOT FULLY VERIFIED |
| MED-09 | Vibe Check verdict report button allowed duplicate submissions | P2 — Medium | Flutter / Safety UX | FIXED BUT NOT FULLY VERIFIED |
| MED-10 | In-app FAQ and web Privacy Policy out of sync with backend Privacy Policy | P2 — Medium | Flutter + Web / Privacy | FIXED BUT NOT FULLY VERIFIED |
| MED-11 | `ApiException.isQuotaExceeded` returned `true` for `429 DAILY_REWARD_LIMIT_REACHED` | P2 — Medium | Flutter / Networking | FIXED BUT NOT FULLY VERIFIED |
| MED-12 | `'MAINTENANCE_MODE'` missing from `ErrorCode` union (introduced during remediation) | P2 — Medium | Backend / Types | FIXED BUT NOT FULLY VERIFIED |
| LOW-01 | `LoadingShimmer` repeats `AnimationController` without reduced-motion check | P3 — Low | Flutter / A11y & Perf | OPEN |
| LOW-02 | Placeholder Cloudflare D1 `database_id` values in `backend/wrangler.toml` | P3 — Low | Backend / Infra | BLOCKED |

---

## Detailed Findings

### CRIT-01 — AdMob SSV HTTP Parameter Pollution partial-signature bypass
- **Severity:** P0 — Critical
- **Affected module:** `backend/src/security/admob_ssv.ts`, `backend/src/routes/ads.ts`
- **Reproduction steps:** Send `GET /v1/ads/ssv` with duplicate query keys (e.g., `user_id=victim&user_id=attacker`) or extra unsigned parameters appended after `&signature=...` (before or after `&key_id=...`).
- **Expected behavior:** Reject duplicate keys (`400`) and reject any unexpected trailing parameters after `&signature=` (`false` / `403`), enforce timestamp freshness (±15 min) and mandatory `nonce` outside dev/test.
- **Actual behavior:** Prior code sliced `queryString.substring(0, sigParamIdx)` without validating suffix structure or duplicate keys, enabling parameter smuggling.
- **Root cause:** Missing HPP duplicate-key detection and unvalidated trailing query suffix in SSV verification path.
- **Affected files:** `backend/src/security/admob_ssv.ts`, `backend/src/routes/ads.ts`
- **Implemented fix:** Added `seenKeys` duplicate-key rejection in both `ads.ts` (`400`) and `admob_ssv.ts` (`false`); added strict suffix regex `/^&signature=[^&]+(?:&key_id=[^&]+)?$/`; enforced ±15 min `timestamp` freshness and mandatory `nonce` outside dev/test after signature verification.
- **Verification evidence:** Exact suffix regex and duplicate-key check extracted and verified in Node v24.12.0; regression tests added in `backend/test/qa_regression.test.ts`. Full `vitest` run unavailable (`node_modules` missing).
- **Final status:** `FIXED BUT NOT FULLY VERIFIED`

### CRIT-02 — Cloudflare deploy scripts deploying `ENVIRONMENT="development"`
- **Severity:** P0 — Critical
- **Affected module:** Backend deployment configuration
- **Reproduction steps:** Run `backend/deploy-to-cloudflare.sh`, `backend/deploy.ps1`, or `backend/deploy-to-cloudflare.ps1`.
- **Expected behavior:** Production deploys use `ENVIRONMENT="production"` so dev bypasses (`SKIP_SSV_VERIFY_FOR_DEV`, test auth shortcuts) cannot activate.
- **Actual behavior:** Default `[vars]` had `ENVIRONMENT = "development"` and deploy scripts ran `npx wrangler deploy` without `--env production`.
- **Root cause:** Unsafe default environment setting in `wrangler.toml` and missing `--env production` flag.
- **Affected files:** `backend/wrangler.toml`, `backend/deploy-to-cloudflare.sh`, `backend/deploy.ps1`, `backend/deploy-to-cloudflare.ps1`
- **Implemented fix:** Changed default `[vars]` to `ENVIRONMENT = "production"`, added `[env.dev.vars]` (plus `[[env.dev.d1_databases]]` placeholder note since named Wrangler envs do not inherit top-level bindings), and updated all 3 deploy scripts to pass `--env production`.
- **Verification evidence:** Static inspection of `git diff`. Live Cloudflare deploy not executed.
- **Final status:** `FIXED BUT NOT FULLY VERIFIED`

### CRIT-03 — Unauthenticated `X-App-Instance-Id` & `'anonymous_default'` fallback
- **Severity:** P0 — Critical
- **Affected module:** Backend auth middleware + Android client
- **Reproduction steps:** Call endpoints without a session token, rotating `X-App-Instance-Id` headers.
- **Expected behavior:** Authenticated device-attested session tokens bound to Play Integrity verdicts.
- **Actual behavior:** Client lacks a native Android Play Integrity plugin (`app/pubspec.yaml`), never calls `/v1/auth/attest`, and never attaches session tokens.
- **Root cause:** Missing client-side attestation integration. Enabling `REQUIRE_SESSION_TOKEN=true` right now would break 100% of live app traffic.
- **Affected files:** `app/pubspec.yaml`, `backend/src/middleware/installation.ts`, `backend/src/routes/auth.ts`
- **Implemented fix:** None applied in-repo to avoid bricking live clients.
- **Verification evidence:** Confirmed absent in codebase inspection.
- **Final status:** `BLOCKED`

### CRIT-04 — Active Pro / Lifetime VIP downgraded to Free on app resume
- **Severity:** P0 — Critical
- **Affected module:** Flutter billing & entitlement state
- **Reproduction steps:** User has Lifetime VIP plus an expired/canceled subscription in Google Play history; app resumes and restores purchases.
- **Expected behavior:** A single `402` or `is_verified: false` purchase item triggers an authoritative server entitlement refresh rather than revoking Pro locally.
- **Actual behavior:** `_settleEntitlement` called `onProStatusChanged?.call(false)` and flipped `_subscriptionState = inactive` immediately.
- **Root cause:** Client treated individual historical purchase failures as global entitlement loss.
- **Affected files:** `app/lib/core/services/billing_service.dart`, `app/lib/main.dart`, `app/lib/core/providers/app_providers.dart`
- **Implemented fix:** Added `VoidCallback? onEntitlementRefreshNeeded;` wired to `quotaProvider.notifier.refresh()`, removed blind downgrade calls on `402`/`is_verified: false`, and incremented `_refreshVersion++` inside `QuotaNotifier.setPro(bool)`.
- **Verification evidence:** Code review + delimiter balance check. `flutter test` unavailable.
- **Final status:** `FIXED BUT NOT FULLY VERIFIED`

### HIGH-01 — Streak Freeze rewarded ad double-dip & missing ad launch
- **Severity:** P1 — High
- **Affected module:** Backend streaks + Flutter Streak screen
- **Reproduction steps:** Watch a normal credit rewarded ad (+3 credits), then call `POST /v1/streak/earn-freeze`; or tap `+1 Freeze` on `StreakScreen`.
- **Expected behavior:** Freeze claims require a dedicated verified `streak_freeze` rewarded ad, and tapping `+1 Freeze` launches an actual rewarded ad.
- **Actual behavior:** `earn-freeze` checked total rewarded ads watched (allowing double-dip), and `StreakScreen` never launched a rewarded ad.
- **Root cause:** Missing purpose-scoped counter on backend and missing ad-launch workflow on client.
- **Affected files:** `backend/src/quota/quota_manager.ts`, `backend/src/routes/streak.ts`, `app/lib/features/streaks/presentation/streak_screen.dart`
- **Implemented fix:** Added `getFreezeAdsWatchedToday()` (keeping `getTotalRewardedAdsWatchedToday()` intact for existing tests), switched `streak.ts` to use it, and implemented `_watchAdForStreakFreeze()` with `purpose: 'streak_freeze'`, double-tap guard, and post-close late-reward callback handling (fixed during final audit pass).
- **Verification evidence:** Code review, symbol grep confirming no stale callers, delimiter balance check. `vitest`/`flutter test` unavailable.
- **Final status:** `FIXED BUT NOT FULLY VERIFIED`

### HIGH-02 — `VoiceProfileService.format*Response` dropping quota split fields
- **Severity:** P1 — High
- **Affected module:** `app/lib/core/services/voice_profile_service.dart`
- **Reproduction steps:** Enable Voice Profile and generate a reply, caption, bio, or vibe check as a Pro user.
- **Expected behavior:** `isPro`, `proCreditsRemaining`, and `totalCreditsRemaining` remain intact on the returned response object.
- **Actual behavior:** Formatted response constructors omitted those 3 fields, resetting them to `null`.
- **Root cause:** Missing field forwarding during response transformation.
- **Affected files:** `app/lib/core/services/voice_profile_service.dart`
- **Implemented fix:** Forwarded `isPro`, `proCreditsRemaining`, and `totalCreditsRemaining` in all four `format*Response` methods.
- **Verification evidence:** Code review + regression test added in `app/test/qa_regression_test.dart`. `flutter test` unavailable.
- **Final status:** `FIXED BUT NOT FULLY VERIFIED`

### HIGH-03 — Rate limiter `unknown_ip` global self-DoS, abuse-ban pollution & proxy header precedence
- **Severity:** P1 — High
- **Affected module:** `backend/src/middleware/rate_limit.ts`
- **Reproduction steps:** Send requests without IP headers until one installation hits its rate limit, or spoof `CF-Connecting-IP` under `TRUST_PROXY=true`.
- **Expected behavior:** Missing IP never pools unrelated users into one global bucket or records `'unknown_ip'` abuse signals; under `TRUST_PROXY=true`, `X-Forwarded-For` takes precedence over `CF-Connecting-IP`.
- **Actual behavior:** All unidentified traffic shared `ip_unknown_ip_*` and `recordAbuseSignal` could flag `'unknown_ip'`; `CF-Connecting-IP` took precedence over `X-Forwarded-For`.
- **Root cause:** Unconditional IP bucket keying, unguarded `recordAbuseSignal`, and inverted header precedence under `TRUST_PROXY=true`.
- **Affected files:** `backend/src/middleware/rate_limit.ts`
- **Implemented fix:** Added `hasResolvedIp` guard skipping shared IP bucket AND skipping `recordAbuseSignal` (caught in final audit pass) when IP is unresolved; prioritized `X-Forwarded-For` then `X-Real-IP` under `TRUST_PROXY=true`.
- **Verification evidence:** Code review + regression test added in `backend/test/qa_regression.test.ts`. `vitest` unavailable.
- **Final status:** `FIXED BUT NOT FULLY VERIFIED`

### HIGH-04 — Referral farming without Play Integrity attestation
- **Severity:** P1 — High
- **Affected module:** Referrals + Android client
- **Reproduction steps:** Claim referrals from freshly generated `X-App-Instance-Id` values on the same device.
- **Expected behavior:** Referrals require hardware/Play Integrity attestation.
- **Actual behavior:** `REQUIRE_PLAY_INTEGRITY_FOR_REFERRALS` cannot be enabled safely until the Flutter client sends Play Integrity tokens.
- **Root cause:** Same native SDK dependency as `CRIT-03`.
- **Affected files:** `backend/src/routes/referrals.ts`, `app/pubspec.yaml`
- **Implemented fix:** Kept opt-in until Android client attestation lands.
- **Verification evidence:** Confirmed via codebase inspection.
- **Final status:** `BLOCKED`

### MED-01 — Late rewarded-ad callback dropped after `onAdClosed` on Home screen
- **Severity:** P2 — Medium
- **Affected module:** `app/lib/features/home/home_screen.dart`
- **Reproduction steps:** Rewarded ad fires `onRewardEarned` after `onAdClosed` resolves.
- **Expected behavior:** Server reward verification still executes once (`verification ??= ...`).
- **Actual behavior:** Early `if (closed.isCompleted) return;` skipped verification.
- **Root cause:** Overly aggressive completion guard.
- **Affected files:** `app/lib/features/home/home_screen.dart`
- **Implemented fix:** Removed `if (closed.isCompleted) return;` so late callbacks trigger idempotent verification.
- **Verification evidence:** Code review + delimiter balance check.
- **Final status:** `FIXED BUT NOT FULLY VERIFIED`

### MED-02 — Remote config `maintenance_mode` ignored & misleading AI provider select
- **Severity:** P2 — Medium
- **Affected module:** `backend/src/ai/pipeline.ts`, `backend/src/admin/ui.ts`
- **Reproduction steps:** Set `maintenance_mode: true` in remote config and call `/v1/reply`.
- **Expected behavior:** Generation pipeline returns HTTP `503` with `MAINTENANCE_MODE`; admin UI indicates provider is env-configured.
- **Actual behavior:** `maintenance_mode` was never checked and provider `<select>` appeared editable.
- **Root cause:** Missing guard in `runGeneration()` and unlabeled read-only control.
- **Affected files:** `backend/src/ai/pipeline.ts`, `backend/src/admin/ui.ts`, `backend/src/errors/app_error.ts`
- **Implemented fix:** Added cached `RemoteConfigRepository` check returning `503 MAINTENANCE_MODE`; marked `cfgAiProvider` `disabled` with `(env-configured reference)`; added `'MAINTENANCE_MODE'` to `ErrorCode`.
- **Verification evidence:** `AppError('Maintenance', 'MAINTENANCE_MODE', 503)` executed in Node v24.12.0; regression test added in `backend/test/qa_regression.test.ts`.
- **Final status:** `FIXED BUT NOT FULLY VERIFIED`

### MED-03 — `verify-reward` reported `credits_added: 3` for streak freeze & nonce-only matches
- **Severity:** P2 — Medium
- **Affected module:** `backend/src/db/ads.repo.ts`, `backend/src/routes/ads.ts`
- **Reproduction steps:** Poll `/v1/ads/verify-reward` with a `streak_freeze` transaction or an already-consumed nonce only.
- **Expected behavior:** Return `credits_added: 0` (and `already_processed: true` for nonce-only polls).
- **Actual behavior:** Returned `credits_added: 3` whenever any row or consumed nonce existed.
- **Root cause:** `isTransactionRecorded()` returned only a boolean without distinguishing transaction purpose or match source.
- **Affected files:** `backend/src/db/ads.repo.ts`, `backend/src/routes/ads.ts`
- **Implemented fix:** Added `getVerifiedTransactionStatus()` returning `{ verified, isStreakFreeze, matchedByNonceOnly }`; delegated `isTransactionRecorded()` to it; adjusted `credits_added` and `already_processed` in `ads.ts`.
- **Verification evidence:** Code review + regression test added in `backend/test/qa_regression.test.ts`.
- **Final status:** `FIXED BUT NOT FULLY VERIFIED`

### MED-04 — `handleSubscriptionLifecycleUpdate` kept stale `pro_expires_at` with active Lifetime VIP
- **Severity:** P2 — Medium
- **Affected module:** `backend/src/quota/quota_manager.ts`
- **Reproduction steps:** User holds active `lifetime_vip` and an expiring subscription receives a lifecycle update.
- **Expected behavior:** `pro_expires_at` becomes `NULL` when active Lifetime VIP exists.
- **Actual behavior:** SQL preserved the previous non-null `pro_expires_at`.
- **Root cause:** `CASE WHEN ? = 1 THEN pro_expires_at` instead of `THEN NULL`.
- **Affected files:** `backend/src/quota/quota_manager.ts`
- **Implemented fix:** Updated SQL to `CASE WHEN ? = 1 THEN NULL ELSE COALESCE(?, pro_expires_at) END`.
- **Verification evidence:** Code review + regression test added in `backend/test/qa_regression.test.ts`.
- **Final status:** `FIXED BUT NOT FULLY VERIFIED`

### MED-05 — Unsafe UTF-16 `.substring(0, N)` splitting emoji surrogate pairs
- **Severity:** P2 — Medium
- **Affected module:** Flutter screens & `VoiceProfile` model
- **Reproduction steps:** Truncate strings containing emojis/non-BMP code points at a boundary inside a surrogate pair.
- **Expected behavior:** Truncation preserves valid grapheme/surrogate boundaries.
- **Actual behavior:** `.substring(0, N)` sliced mid-surrogate pair.
- **Root cause:** UTF-16 code-unit slicing instead of grapheme/rune-aware truncation.
- **Affected files:** `app/lib/features/reply_studio/reply_studio_screen.dart`, `app/lib/features/caption_lab/caption_lab_screen.dart`, `app/lib/features/card_maker/card_maker_screen.dart`, `app/lib/features/vibe_check/vibe_check_screen.dart`, `app/lib/core/widgets/report_ai_dialog.dart`, `app/lib/models/voice_profile.dart`
- **Implemented fix:** Switched screens to `.characters.take(N)` / `_safeTruncate` and added pure-Dart surrogate-safe `_safeTruncate` in `voice_profile.dart`. Fixed `maxPersonaLength` (`70`) usage in `app/test/qa_regression_test.dart`.
- **Verification evidence:** Code review + regression test added. `flutter test` unavailable.
- **Final status:** `FIXED BUT NOT FULLY VERIFIED`

### MED-06 — Admin bearer token stored in `localStorage`
- **Severity:** P2 — Medium
- **Affected module:** `backend/src/admin/ui.ts`
- **Reproduction steps:** Log into Admin UI and inspect browser storage after closing the tab.
- **Expected behavior:** Token does not persist indefinitely across browser sessions.
- **Actual behavior:** Stored in `localStorage`.
- **Root cause:** Persistent storage choice in Admin UI script.
- **Affected files:** `backend/src/admin/ui.ts`
- **Implemented fix:** Migrated token storage to `sessionStorage` (HttpOnly cookie session remains a recommended future hardening step).
- **Verification evidence:** Static inspection of `git diff`.
- **Final status:** `FIXED BUT NOT FULLY VERIFIED`

### MED-07 — `QuotaBadge` hid Pro bonus credits and lacked `/paywall` tap action
- **Severity:** P2 — Medium
- **Affected module:** `app/lib/core/widgets/quota_badge.dart`
- **Reproduction steps:** View `QuotaBadge` as a Pro user holding rewarded bonus credits, then tap it.
- **Expected behavior:** Displays bonus credits (`Pro · $pro (+$rewarded)` / `Pro · $rewarded bonus`) and navigates to `/paywall`.
- **Actual behavior:** Showed only Pro credits and was not tappable.
- **Root cause:** Missing bonus credit formatting and `InkWell` wrapper.
- **Affected files:** `app/lib/core/widgets/quota_badge.dart`
- **Implemented fix:** Added bonus credit label variants and wrapped Pro pill in `InkWell` calling `context.push('/paywall')`.
- **Verification evidence:** Code review + widget test added in `app/test/qa_regression_test.dart`. `flutter test` unavailable.
- **Final status:** `FIXED BUT NOT FULLY VERIFIED`

### MED-08 — Missing `mounted` check in `achievements_screen.dart` `addPostFrameCallback`
- **Severity:** P2 — Medium
- **Affected module:** `app/lib/features/achievements/presentation/achievements_screen.dart`
- **Reproduction steps:** Navigate rapidly away from Achievements immediately after opening.
- **Expected behavior:** Post-frame callback returns safely if disposed.
- **Actual behavior:** Executed without `if (!mounted) return;`.
- **Root cause:** Missing lifecycle guard.
- **Affected files:** `app/lib/features/achievements/presentation/achievements_screen.dart`
- **Implemented fix:** Added `if (!mounted) return;` at start of callback.
- **Verification evidence:** Code review + delimiter balance check.
- **Final status:** `FIXED BUT NOT FULLY VERIFIED`

### MED-09 — Vibe Check verdict report button allowed duplicate submissions
- **Severity:** P2 — Medium
- **Affected module:** `app/lib/features/home/home_screen.dart`
- **Reproduction steps:** Tap report button repeatedly on the same Vibe Check verdict.
- **Expected behavior:** Marks verdict `"Reported"` and disables repeat submission.
- **Actual behavior:** Remained enabled for repeated taps.
- **Root cause:** No per-verdict tracking set.
- **Affected files:** `app/lib/features/home/home_screen.dart`
- **Implemented fix:** Added `_reportedVerdicts` Set and disabled button after reporting.
- **Verification evidence:** Code review + delimiter balance check.
- **Final status:** `FIXED BUT NOT FULLY VERIFIED`

### MED-10 — In-app FAQ and web Privacy Policy out of sync with backend Privacy Policy
- **Severity:** P2 — Medium
- **Affected module:** `app/lib/features/settings/help_support_screen.dart`, `app/web/privacy.html`
- **Reproduction steps:** Compare `help_support_screen.dart`, `app/web/privacy.html`, and `backend/src/routes/privacy.ts`.
- **Expected behavior:** Consistent disclosure of 24-hour idempotency retry cache, Vercel/Neon Postgres, and configured AI inference providers (Gemini & OpenAI-compatible APIs such as NVIDIA-hosted models).
- **Actual behavior:** In-app FAQ and `app/web/privacy.html` claimed zero DB storage / Google Gemini only.
- **Root cause:** Static docs drifted behind backend implementation.
- **Affected files:** `app/lib/features/settings/help_support_screen.dart`, `app/web/privacy.html`
- **Implemented fix:** Updated both disclosures to align with `backend/src/routes/privacy.ts`.
- **Verification evidence:** Side-by-side manual verification of all 3 files.
- **Final status:** `FIXED BUT NOT FULLY VERIFIED`

### MED-11 — `ApiException.isQuotaExceeded` returned `true` for `429 DAILY_REWARD_LIMIT_REACHED`
- **Severity:** P2 — Medium
- **Affected module:** `app/lib/core/network/api_exception.dart`
- **Reproduction steps:** Receive HTTP `429` with `code: 'DAILY_REWARD_LIMIT_REACHED'` from `/v1/ads/request-nonce` or `/v1/ads/verify-reward`.
- **Expected behavior:** `isQuotaExceeded` returns `false` because this indicates daily rewarded-ad cap exhaustion, not generation credit exhaustion.
- **Actual behavior:** `statusCode == 429 && code != 'RATE_LIMIT_EXCEEDED'` evaluated to `true`.
- **Root cause:** Only excluded `RATE_LIMIT_EXCEEDED`.
- **Affected files:** `app/lib/core/network/api_exception.dart`
- **Implemented fix:** Added `&& code != 'DAILY_REWARD_LIMIT_REACHED'`.
- **Verification evidence:** Code review + regression test added in `app/test/qa_regression_test.dart`.
- **Final status:** `FIXED BUT NOT FULLY VERIFIED`

### MED-12 — `'MAINTENANCE_MODE'` missing from `ErrorCode` union (TypeScript compile error)
- **Severity:** P2 — Medium
- **Affected module:** `backend/src/errors/app_error.ts`
- **Reproduction steps:** Compile `backend/src/ai/pipeline.ts` after MED-02 edit.
- **Expected behavior:** `'MAINTENANCE_MODE'` is a valid `ErrorCode` union member.
- **Actual behavior:** `pipeline.ts` threw `new AppError(..., 'MAINTENANCE_MODE', 503)` while `ErrorCode` omitted `'MAINTENANCE_MODE'`.
- **Root cause:** Missed updating the union type during the MED-02 fix.
- **Affected files:** `backend/src/errors/app_error.ts`
- **Implemented fix:** Added `| 'MAINTENANCE_MODE'` to `ErrorCode`.
- **Verification evidence:** Live Node v24.12.0 assertion verified union source match and `new AppError('Maintenance', 'MAINTENANCE_MODE', 503)` runtime behavior. `tsc --noEmit` still unavailable in environment.
- **Final status:** `FIXED BUT NOT FULLY VERIFIED`

### LOW-01 — `LoadingShimmer` ignores reduced-motion preference
- **Severity:** P3 — Low
- **Affected module:** `app/lib/core/widgets/loading_shimmer.dart`
- **Reproduction steps:** Enable OS reduced-motion (`MediaQuery.disableAnimationsOf(context) == true`) and render `LoadingShimmer`.
- **Expected behavior:** Stop continuous shimmer animation when reduced motion is enabled.
- **Actual behavior:** `_controller.repeat()` runs unconditionally.
- **Root cause:** Missing `didChangeDependencies` check for `MediaQuery.disableAnimationsOf(context)`.
- **Affected files:** `app/lib/core/widgets/loading_shimmer.dart`
- **Implemented fix:** Deferred (non-blocking polish; tracked here).
- **Verification evidence:** Code inspection.
- **Final status:** `OPEN`

### LOW-02 — Placeholder Cloudflare D1 `database_id` values in `backend/wrangler.toml`
- **Severity:** P3 — Low
- **Affected module:** `backend/wrangler.toml`
- **Reproduction steps:** Attempt `npx wrangler deploy --env production` without replacing placeholder UUIDs.
- **Expected behavior:** Valid Cloudflare D1 UUIDs configured for production and dev environments.
- **Actual behavior:** `vibekit-d1-placeholder-id` and `vibekit-d1-dev-placeholder-id` remain placeholders (never fabricate UUIDs).
- **Root cause:** Requires live Cloudflare account D1 provisioning.
- **Affected files:** `backend/wrangler.toml`
- **Implemented fix:** Documented clearly with inline comments; real UUIDs must be supplied by the developer before Cloudflare deployment.
- **Verification evidence:** Manual file inspection.
- **Final status:** `BLOCKED`
