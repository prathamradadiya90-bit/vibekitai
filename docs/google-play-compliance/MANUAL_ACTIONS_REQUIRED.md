# Manual Actions Required Before Google Play Submission

**App:** ReplyVibe AI (`com.vibekit.vibekit_ai`, `1.1.2+13`)  
**Date:** 2026-12-30  
**Note:** None of the items below can be completed safely from code alone because they require external credentials, live hosting, SDKs not installed in this environment, or developer-owned decisions.

---

## 1. Local Build, Testing & Signing Prerequisites
1. **Install missing toolchains** on your release machine / CI: Flutter SDK (compatible with Dart `>=3.3.0 <4.0.0` / `in_app_purchase_android: ^0.5.3`), Android SDK + NDK `28.2.13676358`, and Node.js dependencies (`cd backend && npm ci`).
2. **Provide `app/android/key.properties`** using your **existing** upload keystore (do **not** generate a new key for an existing published app) and your real non-test Android `admobAppId` (`ca-app-pub-2168884661772447~...`).
3. **Run full test & build suite:**
   - `cd backend && npm ci && npx tsc --noEmit && npx vitest run && npm audit`
   - `cd app && flutter pub get && flutter analyze && flutter test --coverage && flutter build appbundle --release`
   - `bash app/tool/check_android_release.sh app/build/app/outputs/bundle/release/app-release.aab`
4. **Inspect the shipped `.aab`** with Android Studio APK Analyzer to verify:
   - Merged `AndroidManifest.xml` permissions contain zero surprises.
   - All 64-bit native `.so` libraries meet **16 KB memory page size** alignment.
   - Resolved `com.android.billingclient:billing` version is **`>= 8.0.0`**.

## 2. Security Architecture (Play Integrity)
5. **`CRIT-03` & `HIGH-04`:** Integrate a native Android Play Integrity plugin in `app/`, wire `/v1/auth/attest` + session token headers, and run a staged rollout before enabling `REQUIRE_SESSION_TOKEN=true` and `REQUIRE_PLAY_INTEGRITY_FOR_REFERRALS` on the backend.
6. **Backend live environment audit:** Confirm `ENVIRONMENT=production`, `SKIP_SSV_VERIFY_FOR_DEV` unset/false, live Google Play service account keys, `DATABASE_URL`, and `ADMOB_SSV_KEY_URL` on Vercel/production host. *(If ever deploying to Cloudflare Workers, replace placeholder D1 UUIDs in `backend/wrangler.toml` first.)*

## 3. External Web Hosting, Contacts & Asset Verification
7. **Confirm live public URLs return HTTP 200 without login:**
   - `https://replyvibe-api.vercel.app/privacy-policy`
   - `https://replyvibe-api.vercel.app/terms`
   - `https://replyvibe-api.vercel.app/delete-data`
   - `https://replyvibe-api.vercel.app/app-ads.txt` (matching `pub-2168884661772447` at root of the Developer Website declared in Play Console)
8. **Confirm monitored email inboxes:** Both `privacy@vibekit.ai` and `support@vibekit.ai` appear across repo legal docs; confirm both are active and owned by you (or standardize to one verified mailbox).
9. **Verify third-party asset ownership:** Confirm original creation/license rights for `app/assets/art/chat-sculpture.png` and any store screenshots/graphics.

## 4. Google Play Console Actions
10. **Verify Developer Identity & Package Registration** (`com.vibekit.vibekit_ai`) on Play Console Home (mandatory since Sep 30, 2026).
11. **Submit / update Play Console App Content forms:**
    - Updated **Data Safety** (including 24-hour idempotency retry cache & configured AI providers — see `DATA_SAFETY_DECLARATION.md`).
    - **Ads Declaration** (`Yes`), **Advertising ID** (`Yes`), **Target Audience** (`13+`, never under 13), **Content Rating (IARC)**, **Privacy Policy URL**, **Data Deletion URL**.
12. **Confirm Play Billing SKUs** (`vibekit_pro_weekly`, `vibekit_pro_monthly`, `vibekit_pro_yearly`, `vibekit_pro_lifetime`, `vibekit_credits_50`) are active with accurate pricing.
13. **Check Closed Testing Requirement:** Confirm whether your developer account requires 12 continuously opted-in testers for 14 consecutive days before production access.
14. **Prepare verified graphics:** 512×512 PNG icon, 1024×500 feature graphic (no alpha), and real device screenshots (1080×2400) matching live features.
15. **Test EEA UMP Privacy Options** on a debug/test build using EEA debug geography and verify AdMob consent revocation works.
