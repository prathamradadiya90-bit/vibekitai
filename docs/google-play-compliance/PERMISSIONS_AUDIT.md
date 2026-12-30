# Android Permissions & Components Audit — ReplyVibe AI

**Date:** 2026-12-30  
**Source File:** `app/android/app/src/main/AndroidManifest.xml` *(plus `debug`/`profile` manifests)*  
**Status:** Source manifest verified; **final merged release `.aab` manifest NOT TESTED** (Flutter/Gradle SDK missing locally).

---

## 1. Declared Permissions

| Permission | Normal / Runtime / Special | Purpose & Feature | Justification / Handling | Play Console Declaration Required? | Status |
|---|---|---|---|---|---|
| `android.permission.INTERNET` | Normal | Backend AI API, Play Billing, AdMob, privacy links | Core app functionality | No | PASS |
| `android.permission.ACCESS_NETWORK_STATE` | Normal | Connectivity checks, offline graceful fallback, AdMob/Billing SDKs | Core reliability | No | PASS |
| `com.android.vending.BILLING` | Normal | Pro subscriptions, Lifetime VIP, consumable credit packs | Required by Google Play Billing | No | PASS |
| `android.permission.POST_NOTIFICATIONS` | Runtime (Android 13+) | Optional streak reminders (`flutter_local_notifications`) | Must request contextually; app works if denied | No | PASS *(verify denial UX on device)* |
| `android.permission.RECEIVE_BOOT_COMPLETED` | Normal | Reschedule local streak reminders after reboot | Required by `ScheduledNotificationBootReceiver` | No | PASS |
| `com.google.android.gms.permission.AD_ID` | Normal (Play Policy) | Free-tier AdMob ads & SSV attribution (gated by UMP) | Required by Google Mobile Ads on API 33+ | **Yes — Advertising ID Declaration** | NEEDS DEVELOPER CONFIRMATION |

---

## 2. High-Risk / Restricted Permissions Confirmed Absent
Verified programmatically via Node against `AndroidManifest.xml`:
- `SYSTEM_ALERT_WINDOW` (overlay) — **ABSENT**
- `READ_SMS` / `SEND_SMS` / `READ_CALL_LOG` — **ABSENT**
- `ACCESS_FINE_LOCATION` / `ACCESS_COARSE_LOCATION` / `ACCESS_BACKGROUND_LOCATION` — **ABSENT**
- `READ_CONTACTS` — **ABSENT**
- `CAMERA` / `RECORD_AUDIO` — **ABSENT**
- `MANAGE_EXTERNAL_STORAGE` — **ABSENT**
- `REQUEST_INSTALL_PACKAGES` — **ABSENT**
- `SCHEDULE_EXACT_ALARM` / `USE_FULL_SCREEN_INTENT` — **ABSENT**
- `BIND_ACCESSIBILITY_SERVICE` — **ABSENT**

---

## 3. Exported Android Components Audit

| Component | Type | `exported` | Permission / Intent Filter | Risk Assessment |
|---|---|---|---|---|
| `.MainActivity` | Activity | `true` | `MAIN`/`LAUNCHER`, `ACTION_SEND` (`text/plain`), `supportsPictureInPicture="true"` | Appropriate; validates `text/` MIME type safely |
| `.ProcessTextActivity` | Activity | `true` | `ACTION_PROCESS_TEXT` (`text/plain`) | Defined inside `QuickReplyActivity.kt`; forwards text capped at 4,096 chars to private `.QuickReplyActivity` |
| `.QuickReplyActivity` | Activity | `false` | None (internal only) | Protected by `FLAG_SECURE`, checks `callingActivity != null` & `EXTRA_PROCESS_TEXT_READONLY` |
| `.ChatShortcutService` | Service (IME) | `true` | `BIND_INPUT_METHOD` | Optional keyboard shortcut; OS-enforced binding permission |
| `ScheduledNotificationReceiver` | Receiver | `false` | None | Internal local notification receiver |
| `ScheduledNotificationBootReceiver` | Receiver | `false` | `BOOT_COMPLETED`, `MY_PACKAGE_REPLACED` | Safe (`exported="false"`) |

---

## 4. Transitive Manifest Merge Reminder
After running `flutter build appbundle --release`, inspect `build/app/outputs/logs/manifest-merger-release-report.txt` (or APK Analyzer on the `.aab`) to confirm no third-party dependency injected unexpected permissions (e.g., `WAKE_LOCK`, `FOREGROUND_SERVICE`).
