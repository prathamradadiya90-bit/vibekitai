# Closed Testing & Production Access Guide — ReplyVibe AI

**Date:** 2026-12-30  
**Policy Rule Verified:** Personal Google Play developer accounts created after **November 13, 2023** must run a **Closed Testing** track with at least **12 testers** continuously opted-in for **14 consecutive days** before applying for production access (organization accounts and older personal accounts are exempt). *Internal testing does not count.*

---

## 1. Internal Testing Checklist (Pre-Closed Test)
- [ ] Run `npm ci && npx tsc --noEmit && npx vitest run` in `backend/`.
- [ ] Run `flutter pub get && flutter analyze && flutter test` in `app/`.
- [ ] Configure `app/android/key.properties` with existing upload keystore and live non-test `admobAppId`.
- [ ] Build signed release AAB (`flutter build appbundle --release`).
- [ ] Run `app/tool/check_android_release.sh <path-to.aab>` to verify `WorkDatabase_Impl()` survives R8 full mode.
- [ ] Verify 16 KB `.so` alignment and merged manifest permissions via Android Studio APK Analyzer.
- [ ] Upload to **Internal Testing** and verify Play Billing test purchases, UMP consent, rewarded ads, Streak Freeze ad flow, and `Delete My Data`.

---

## 2. Closed Testing Execution Checklist (If Applicable)
- [ ] Verify developer account type/creation date in Play Console to confirm whether the 12-tester / 14-day rule applies (**NEEDS DEVELOPER CONFIRMATION**).
- [ ] Recruit **≥ 12 real testers** (recommend 15–18 for dropout buffer) on Android devices.
- [ ] Ensure testers opt in via Play Store closed test link and remain opted-in for **14 consecutive days** without uninstalling prematurely.
- [ ] Never fabricate testers, automated clicks, or fake feedback.

---

## 3. Suggested Tester Scenarios
1. Fresh install, onboarding completion, and switching light/dark themes + large system font scale.
2. Generate replies in English, Hinglish, and Hindi; test `Voice Profile` as Pro and Free users.
3. Run Vibe Check & tap the flag/report button; confirm `"Reported"` disables duplicate submission.
4. Watch a rewarded ad for **+3 credits**, then verify `POST /v1/streak/earn-freeze` does **not** double-dip; then tap `+1 Freeze` on Streak screen to watch a dedicated freeze ad.
5. Create and export a Card Studio PNG offline (airplane mode).
6. Test Play Billing sandbox purchase, restore purchases on app resume, and `Manage or Cancel on Google Play` link.
7. Trigger *Settings → Delete My Data* and confirm local history clears and backend returns success.
8. Test Android Back gesture / predictive back across nested screens and dialogs.
9. Test denying `POST_NOTIFICATIONS` permission on Android 13+.
10. Test `Ad Privacy Options` (using EEA UMP debug geography on a test build).

---

## 4. Feedback & Bug Tracking Template
| Date | Tester Alias | Device / Android Version | App Version | Area | Steps / Feedback | Severity | Resolution |
|---|---|---|---|---|---|---|---|
| YYYY-MM-DD | T01 | Pixel / API 36 | 1.1.2+13 | Example | Describe exact issue | P0–P3 | Open / Fixed |

---

## 5. Production Access Application Prep
Record truthful, specific answers grounded in actual closed-test logs:
- How testers were recruited and how frequently they used core features.
- Bugs uncovered during the 14-day window and fixes shipped in subsequent releases.
- Changes made based on tester feedback before requesting production access.
