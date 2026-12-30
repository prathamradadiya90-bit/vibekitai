# QA & Compliance Test Report — ReplyVibe AI (`vibekitai`)

**Date:** 2026-12-30  
**Available Host Tools:** `node` v24.12.0, `npm` 11.6.2, `java`  
**Missing Tools / Artifacts:** `flutter`, `dart`, `gradle`, `tsc`, `vitest`, `backend/node_modules`, `app/.dart_tool`, `app/android/key.properties`, `backend/.env`, Android device/emulator

---

## 1. Automated Checks Actually Executed & Passed

### A. Google Play Compliance Script (Node v24.12.0 — **9/9 PASS**)
1. `AndroidManifest.xml` permission audit: confirmed only `INTERNET`, `ACCESS_NETWORK_STATE`, `com.android.vending.BILLING`, `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`, `com.google.android.gms.permission.AD_ID` (zero forbidden/restricted permissions).
2. Platform attributes: `allowBackup="false"`, `enableOnBackInvokedCallback="true"`, `networkSecurityConfig`, `dataExtractionRules`, `cleartextTrafficPermitted="false"`.
3. Gradle config: `compileSdk = 36`, `targetSdk = 36`, `minSdk = 24`, `ndkVersion = "28.2.13676358"`, `isMinifyEnabled = true`, `isShrinkResources = true`, `applicationId = "com.vibekit.vibekit_ai"`.
4. AdMob config: `pub-2168884661772447` matches `GET /app-ads.txt` in `backend/src/routes/privacy.ts`; debug/test separation verified; `forceTestAdsOnly = false`.
5. Legal doc sync: `app/web/privacy.html`, `docs/privacy.html`, `docs/index.html` cleared of stale `"Quick Chat Bubble"` and `"Zero-Retention Privacy Promise"` text, disclose 24h idempotency cache & NVIDIA/configured AI providers; `app/web/terms.html` & `docs/terms.html` cleared of Gemini-2.0-only wording.
6. Store listing text lengths verified: `enTitle` 26/30, `enShort` 76/80, `enShortAlt` 77/80, `hiShort` 78/80, `ptTitle` 27/30, `ptShort` 75/80, `esTitle` 28/30, `esShort` 77/80.
7. Key `pubspec.yaml` constraints: `google_mobile_ads: ^9.1.0`, `in_app_purchase_android: ^0.5.3`, `version: 1.1.2+13`.
8. Zero deprecated `WillPopScope` usages anywhere in `app/lib/`.
9. Delimiter balance verified on compliance-edited Dart files (`privacy_policy_screen.dart`, `loading_shimmer.dart`).

### B. Security & Backend Regression Checks (Node v24.12.0 — **6/6 PASS**)
1. `timingSafeEqual` (`backend/src/security/crypto_timing.ts`).
2. `validateOutboundUrl` SSRF validation (`backend/src/security/safe_fetch.ts`).
3. `mintSessionToken` / `verifySessionToken` JWT round-trip, tamper, wrong-secret, expiry (`backend/src/security/session_tokens.ts`).
4. `AppError('Maintenance', 'MAINTENANCE_MODE', 503)` union & runtime check (`backend/src/errors/app_error.ts`).
5. `admob_ssv.ts` duplicate-key guard & exact suffix regex verification.
6. Delimiter balance check across 27 modified/new `.ts`/`.dart` files.

---

## 2. Regression Test Suites Written (Not Executed Locally)
- **`backend/test/qa_regression.test.ts`:** 7 Vitest cases (`CRIT-01`, `HIGH-01`, `HIGH-03`, `MED-02`, `MED-03`, `MED-04`).
- **`app/test/qa_regression_test.dart`:** 4 Flutter tests (`HIGH-02`, `MED-05`, `MED-07`, `MED-11`).

---

## 3. Not Tested / Blocked Verification Commands
| Check | Status | Blocker |
|---|---|---|
| `backend`: `npm ci && npx tsc --noEmit && npx vitest run` | BLOCKED | `node_modules` / `tsc` / `vitest` not installed |
| `app`: `dart format`, `flutter analyze`, `flutter test --coverage` | BLOCKED | `flutter` / `dart` SDK not installed |
| `app`: `flutter build appbundle --release` | BLOCKED | `flutter` SDK, `gradle`, and `app/android/key.properties` missing |
| `app/tool/check_android_release.sh` | BLOCKED | No signed release `.aab` / `dexdump` |
| Merged release manifest & 16 KB `.so` alignment inspection | NOT TESTED | Requires generated `.aab` |
| Live Google Play Billing sandbox, AdMob SSV callback, EEA UMP form, TalkBack, 200% font scale, API 35/36 edge-to-edge & predictive back | NOT TESTED | No Android device/emulator/credentials |
| Dependency CVE scan (`npm audit`, `osv-scanner`) | NOT TESTED | `backend/node_modules` & `app/pubspec.lock` unavailable |
