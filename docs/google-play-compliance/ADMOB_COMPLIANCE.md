# AdMob & Advertising Compliance Report — ReplyVibe AI

**Date:** 2026-12-30  
**SDK:** `google_mobile_ads: ^9.1.0` (Android UMP v4.x bundled)  
**Publisher ID:** `pub-2168884661772447`

---

## 1. Ad Formats & Policy Safeguards

| Ad Format | Live Unit ID (Release Only) | Test Unit ID (Debug/Profile) | Safeguards Verified in `admob_service.dart` | Status |
|---|---|---|---|---|
| Adaptive Banner | `ca-app-pub-2168884661772447/4597141855` | `ca-app-pub-3940256099942544/6300978111` | Disabled for Pro users; anchored adaptive sizing with `AdSize.banner` fallback | PASS *(source)* |
| Rewarded Video | `ca-app-pub-2168884661772447/2240084590` | `ca-app-pub-3940256099942544/5224354917` | User opt-in only, clear reward label (+3 credits or +1 Streak Freeze), double-tap mutex, 55-min expiry check, SSV nonce/purpose verification, late-reward callback handling | FIXED AND VERIFIED *(static)* / NOT TESTED *(live ad)* |
| Interstitial | `ca-app-pub-2168884661772447/5718651834` | `ca-app-pub-3940256099942544/1033173712` | Disabled for Pro users, lazy-loaded at natural breaks, remote kill-switch, min **180s** cooldown, max **3/UTC day**, mutual exclusion with rewarded ads | PASS *(source)* |

---

## 2. Consent, Audience & Privacy Compliance

- **Audience configuration:** `TagForChildDirectedTreatment.no`, `TagForUnderAgeOfConsent.no`, `MaxAdContentRating.t` (`admob_service.dart:118-121`) — matches **13+ Teen** target audience.
- **Google UMP Consent:** Requests `ConsentInformation.instance.requestConsentInfoUpdate`, displays consent form if required, and gates `MobileAds.instance.initialize()` strictly behind `canRequestAds()`.
- **Privacy Options Withdrawal Entry:** Exposed as **`Ad Privacy Options`** in `Settings → Privacy & Legal` when `isPrivacyOptionsRequired()` is `true` (`settings_screen.dart:788-790`), and re-syncs/disposes SDK if consent is revoked.
- **Development vs. Production Separation:** `AppConfig` serves Google official test IDs whenever `!kReleaseMode || forceTestAdsOnly` (`forceTestAdsOnly = false` confirmed). `build.gradle.kts` rejects release/bundle tasks with missing or test `admobAppId`.
- **Fail-Gracefully Behavior:** Core app remains usable when consent fails, SDK init fails, or ads fail to fill (max 1 delayed retry per unit type).

---

## 3. `app-ads.txt` Verification

- **Backend endpoint:** `backend/src/routes/privacy.ts` serves `GET /app-ads.txt`:
  ```
  google.com, pub-2168884661772447, DIRECT, f08c47fec0942fa0
  ```
- **Publisher ID parity:** Verified programmatically via Node against `AppConfig.prodBannerAdUnitId` (`pub-2168884661772447`).
- **Action Required:** Confirm the Developer Website URL entered in Play Console serves this exact `app-ads.txt` at its domain root (`https://<domain>/app-ads.txt`) with HTTP `200` and no redirects.

---

## 4. Critical AdMob Bugs Fixed During Audit
- **`CRIT-01`:** Closed HTTP Parameter Pollution signature bypass in `admob_ssv.ts` & `ads.ts`.
- **`HIGH-01`:** Separated `streak_freeze` ads from credit ads (`getFreezeAdsWatchedToday()`) and wired actual rewarded ad launch on `StreakScreen`.
- **`MED-01`:** Fixed dropped late `onRewardEarned` callback on `HomeScreen`.
- **`MED-03`:** Fixed inflated `credits_added` response on `streak_freeze` and nonce-only `verify-reward` polls.
