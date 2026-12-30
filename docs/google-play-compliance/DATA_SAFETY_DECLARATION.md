# Google Play Data Safety Declaration Guide — ReplyVibe AI

**App:** ReplyVibe AI (`com.vibekit.vibekit_ai`)  
**Date Audited:** 2026-12-30  
**Basis:** Verified against actual Dart, Kotlin, `AndroidManifest.xml`, and backend TypeScript source code (replaces stale claims in legacy `docs/PLAY_DATA_SAFETY.md`).

---

## 1. Global Play Console Questions

- **Does your app collect or share any of the required user data types?** → **Yes**
- **Is all of the user data collected by your app encrypted in transit?** → **Yes** (`cleartextTrafficPermitted="false"` in release NSC; HTTPS-only API endpoints)
- **Do you provide a way for users to request that their data be deleted?** → **Yes** (In-app *Settings → Delete My Data* calling `POST /v1/privacy/delete-data`, plus public web page `/delete-data` / `/delete-account`)
- **Account creation:** No app account/login is required (`installationId` is a pseudonymous random UUID). Confirm in Play Console whether your submission classifies this as non-account data deletion.

---

## 2. Field-by-Field Data Type Mapping

| Category | Data Type | Collected? | Shared? | Ephemeral? | Required / Optional | Purposes | Code Basis |
|---|---|---|---|---|---|---|---|
| Personal Info | Name, email, phone, address | **No** | No | N/A | N/A | — | No login or profile PII fields |
| Financial Info | Credit card / bank account | **No** | No | N/A | N/A | — | Processed exclusively by Google Play Billing |
| Financial Info | Purchase history | **Yes** | No | No | Required (for paid features) | App functionality, fraud prevention | `subscription_entitlements`, `credit_pack_purchases` via Play Billing tokens |
| Messages | Other in-app messages / user prompts | **Yes** *(idempotency cache lasts up to 24h)* | **Yes** *(sent to configured AI inference providers as service processors — review Google's service-provider exemption before answering "Shared")* | **No** *(if 24h idempotency cache stores response payload)* | Optional (only when tapping Generate) | App functionality | `backend/src/ai/pipeline.ts` + `idempotency_keys` (24h TTL) |
| App Activity | App interactions (events, tone, category, latency) | **Yes** | No | No | Required / analytics | Analytics, app functionality | `backend/src/routes/analytics.ts`, `generation_metadata` |
| App Activity | Other user-generated content (voluntary feedback / AI report flags) | **Yes** | No | No | Optional | App functionality, fraud prevention / safety | `feedback_records`, `ReportAiDialog` |
| App Info & Performance | Crash logs & diagnostics | **Yes** *(verify SDK collection for AdMob/Crash reporting)* | Verify AdMob SDK | No | Required / diagnostic | Analytics, app functionality | `crash_reporting_service.dart`, AdMob SDK |
| Device or other IDs | Installation ID (UUID), AdMob Advertising ID (`AD_ID`) | **Yes** | **Yes** (`AD_ID` with Google AdMob for free tier) | No | Required (UUID); free tier (`AD_ID`, consent-gated via UMP) | App functionality, advertising/marketing, fraud prevention | `preferences_service.dart`, `AD_ID` permission, `google_mobile_ads` |
| Photos / Videos / Audio / Contacts / Location / Files | Any | **No** | No | N/A | N/A | — | No permissions requested; Card Studio renders & saves locally |

> [!WARNING]
> **Critical update vs. legacy `docs/PLAY_DATA_SAFETY.md`:** The old doc declared **Messages/Prompts = Not collected (Ephemeral)**. Because `backend/src/ai/pipeline.ts` persists idempotency retry responses for up to **24 hours**, you should accurately account for non-ephemeral 24-hour transient caching (or confirm whether Google Play's service-provider / transient-retry rules apply) before finalizing the Play Console form.

---

## 3. Verification Requirement
- **NEEDS DEVELOPER CONFIRMATION:** Confirm exact Play Console AdMob SDK data-safety disclosures matching the latest Google Mobile Ads Android SDK disclosure table for the resolved `google_mobile_ads: ^9.1.0` transitive version.
