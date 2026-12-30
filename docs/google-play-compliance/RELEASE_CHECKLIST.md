# Production Release Checklist — ReplyVibe AI (`1.1.2+13`)

**Date:** 2026-12-30

## Mandatory Code & Config Gates
- [ ] `CRIT-03` & `HIGH-04`: Plan/ship native Android Play Integrity SDK before enforcing `REQUIRE_SESSION_TOKEN=true` and `REQUIRE_PLAY_INTEGRITY_FOR_REFERRALS`. (**BLOCKED**)
- [x] `CRIT-01`: AdMob SSV HPP duplicate-key & suffix validation implemented. *(Pending live `vitest` + ECDSA callback verification)*
- [x] `CRIT-02`: Cloudflare deploy scripts & default `[vars]` set to `ENVIRONMENT = "production"`. *(Replace placeholder D1 UUIDs only if deploying to Cloudflare)*
- [x] `CRIT-04`: Billing resume refresh avoids blind Pro/Lifetime downgrade. *(Pending `flutter test` + Play sandbox)*
- [x] `HIGH-01`: Streak Freeze uses dedicated `streak_freeze` rewarded ad flow (no double-dip). *(Pending `vitest` + device ad test)*
- [x] `HIGH-03`: Rate limiter skips shared `unknown_ip` bucket & abuse bans when IP unresolved. *(Pending `vitest`)*
- [x] `AndroidManifest.xml`: `allowBackup="false"`, `enableOnBackInvokedCallback="true"`, no restricted permissions. *(Pending merged `.aab` manifest check)*
- [x] `build.gradle.kts`: `compileSdk = 36`, `targetSdk = 36`, `minSdk = 24`, NDK r28 (`28.2.13676358`), R8 full mode + `WorkDatabase_Impl` rule.
- [x] `network_security_config.xml`: `cleartextTrafficPermitted="false"`.
- [x] `app_config.dart`: Test IDs in debug/profile, live IDs in release, `forceTestAdsOnly = false`, `pub-2168884661772447` matches `/app-ads.txt`.
- [x] `privacy_policy_screen.dart`, `app/web/privacy.html`, `docs/privacy.html`, `docs/index.html`, `app/web/terms.html`, `docs/terms.html` aligned with actual app/backend behavior.
- [x] `LoadingShimmer` honors `MediaQuery.disableAnimationsOf(context)` (`LOW-01`).

## Build & Verification Gates (Remaining — Cannot Run Here)
- [ ] `cd backend && npm ci && npx tsc --noEmit && npx vitest run`
- [ ] `cd backend && npm audit`
- [ ] `cd app && flutter pub get && dart format --output=none --set-exit-if-changed lib test`
- [ ] `cd app && flutter analyze && flutter test --coverage`
- [ ] Provide `app/android/key.properties` (existing upload keystore + live non-test `admobAppId`)
- [ ] `cd app && flutter build appbundle --release`
- [ ] `bash app/tool/check_android_release.sh app/build/app/outputs/bundle/release/app-release.aab`
- [ ] Verify 16 KB `.so` alignment and merged manifest permissions via Android Studio APK Analyzer
- [ ] Confirm `in_app_purchase_android` resolves Play Billing Library ≥ `8.0.0` in lockfile / Gradle dependency tree
- [ ] Smoke test signed release build on Android 15/16 device (edge-to-edge, predictive back, TalkBack, 200% font scale, offline Card Studio, Play Billing restore, AdMob UMP, `Delete My Data`)

## External Play Console Gates
- [ ] Verify developer identity & package name registration (`com.vibekit.vibekit_ai`)
- [ ] Confirm public HTTPS reachability (HTTP 200) of `/privacy-policy`, `/terms`, `/delete-data`, and `/app-ads.txt`
- [ ] Confirm live inboxes for `privacy@vibekit.ai` and `support@vibekit.ai`
- [ ] Submit updated Data Safety, Advertising ID, Ads, Content Rating, and Target Audience (13+) declarations
- [ ] Upload verified 512×512 icon, 1024×500 feature graphic, and real device screenshots
- [ ] Complete 12-tester / 14-day closed testing track if required by developer account type
