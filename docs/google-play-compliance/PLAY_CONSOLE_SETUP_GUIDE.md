# Google Play Console Setup & Declarations Guide — ReplyVibe AI

**App:** ReplyVibe AI (`com.vibekit.vibekit_ai`, `1.1.2+13`)  
**Date:** 2026-12-30  
**Warning:** Do **not** submit declarations or publish without developer review and explicit authorization.

---

## Field-by-Field App Content Declarations

| Play Console Section | Recommended Answer | Basis / Verification |
|---|---|---|
| **Privacy Policy** | `https://replyvibe-api.vercel.app/privacy-policy` (confirm live HTTP 200) | Verified route in `backend/src/routes/privacy.ts`; live URL reachability **NEEDS DEVELOPER CONFIRMATION** |
| **Ads Declaration** | **Yes, my app contains ads** | Verified (`google_mobile_ads: ^9.1.0` banner, interstitial, rewarded) |
| **Advertising ID (`AD_ID`)** | **Yes** → Purpose: Advertising or marketing, Analytics, Fraud prevention/security | Verified (`AndroidManifest.xml` declares `com.google.android.gms.permission.AD_ID`) |
| **App Access** | All functionality available without login *(note optional paid Pro/VIP pass via Google Play Billing)* | Verified — no authentication wall required |
| **Target Audience & Content** | **13–15, 16–17, 18+** (or 16+ / 18+ if preferred by developer — **do NOT select under 13**) | Matches `MaxAdContentRating.t`, `TagForChildDirectedTreatment.no` in `admob_service.dart`; **NEEDS DEVELOPER CONFIRMATION** |
| **Families Policy** | Not designed for children | Must match Target Audience & store screenshots |
| **Content Rating (IARC)** | Complete questionnaire honestly (utility/social AI text generator with open-ended text output, in-app reporting, no real-money gambling/violence) | **NEEDS DEVELOPER CONFIRMATION** |
| **Data Safety** | Follow exact mapping in `DATA_SAFETY_DECLARATION.md` (include Purchase history, 24h retry-cached Messages/Prompts, App interactions, Crash logs/Diagnostics, Installation UUID, `AD_ID`) | Verified from source; confirm AdMob SDK table |
| **Account / Data Deletion** | In-app *Settings → Delete My Data* (`POST /v1/privacy/delete-data`) + web URL `https://replyvibe-api.vercel.app/delete-data` | Verified routes in `backend/src/routes/privacy.ts` |
| **Generative AI Content** | Confirm in-app content reporting button (`ReportAiDialog` / flag icons) and automated backend safety filters | Verified across `ResultCard`, `QuickReplyPanel`, `HomeScreen`, `BioLabScreen`, `VibeCheckScreen` |
| **Financial Features** | **No** (no banking, loans, crypto, or investment advice) | Verified from codebase (`NOT APPLICABLE`) |
| **Health Features** | **No** (not a medical, fitness, or clinical assessment app) | Verified from codebase (`NOT APPLICABLE`) |
| **Government Apps** | **No** | Verified (`NOT APPLICABLE`) |
| **News Apps** | **No** | Verified (`NOT APPLICABLE`) |
| **Sensitive Permissions** | None declared (`SYSTEM_ALERT_WINDOW`, SMS, Call Log, Contacts, Location, Camera, Exact Alarms, Foreground Services all absent) | Verified via Node XML check on `AndroidManifest.xml` |
| **Foreground Services** | Not declared | Verified absent in `AndroidManifest.xml` (`NOT APPLICABLE`) |
| **Developer Verification & Package Registration** | Confirm `com.vibekit.vibekit_ai` is claimed/registered on Play Console Home (mandatory since Sep 30, 2026) | **NEEDS DEVELOPER CONFIRMATION** |
| **Play App Signing** | Keep existing upload keystore (`app/android/key.properties`) — do **not** generate a new key for an existing Play app | **BLOCKED** locally (`key.properties` missing) |
| **Pricing & Distribution** | Free app with IAP/Subscriptions (`vibekit_pro_weekly`, `vibekit_pro_monthly`, `vibekit_pro_yearly`, `vibekit_pro_lifetime`, `vibekit_credits_50`) | Confirm SKUs active & priced in Play Console |
| **Country Availability & Alternative Billing** | Standard Google Play Billing across target markets | **NEEDS DEVELOPER CONFIRMATION** |
