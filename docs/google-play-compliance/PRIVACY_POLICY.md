# Privacy Policy — ReplyVibe AI (`com.vibekit.vibekit_ai`)

**Effective Date:** November 15, 2026 *(Updated December 30, 2026 for accuracy alignment)*  
**App Name:** ReplyVibe AI (also referred to as VibeKit AI)  
**Package ID:** `com.vibekit.vibekit_ai`  
**Contact Emails (existing repo values — verify ownership before publishing):** `privacy@vibekit.ai` / `support@vibekit.ai`  
**Source of Truth Alignment:** Matches `app/lib/features/settings/privacy_policy_screen.dart`, `backend/src/routes/privacy.ts`, `app/web/privacy.html`, `docs/privacy.html`, and `docs/index.html`.

---

## 1. Overview
ReplyVibe AI does not require account registration, passwords, email addresses, or phone numbers. We process only the minimum data needed to deliver AI writing features, track usage quotas, verify purchases, show optional free-tier ads, and handle user-submitted safety reports.

## 2. Information We Process and Why
- **Pseudonymous Installation Identifier:** A randomly generated UUID created on first launch. Used to track daily free credits, streaks, referral bonuses, subscriptions, and anti-abuse quotas. Contains no login PII.
- **Quick Reply (Keyboard Shortcut & Text Selection):** Opening Quick Reply from the optional ReplyVibe keyboard shortcut previews copied text once; “Reply with ReplyVibe” uses your selected text instead. Sensitive clipboard items (`IS_SENSITIVE`) are ignored. Only tapping **Generate** sends the message to our AI service. Quick replies are excluded from local History. Tapping **Copy** places the reply on the system clipboard.
- **AI Prompts & 24-Hour Retry Cache:** Text inputs submitted to Studio features are transmitted over encrypted HTTPS to our backend and configured AI inference providers (such as Google Gemini and OpenAI-compatible APIs including NVIDIA-hosted models). We do not store persistent chat transcripts or train our own models on your prompts. Short-lived idempotency retry responses expire and are purged automatically within **24 hours**.
- **Operational Telemetry & Safety Reports:** Non-text generation metadata (category, tone, latency, status) and voluntary user-submitted feedback or flagged AI content reports are recorded for service reliability and safety moderation.
- **Local Generation History & Saved Cards:** Saved replies, captions, bios, favorites, and exported cards are stored locally on your device in SQLite / SharedPreferences. Card Studio renders and exports images 100% offline.
- **In-App Purchases & Subscriptions:** Processed directly by Google Play Billing. We receive pseudonymous purchase tokens and order IDs to validate entitlements. We never collect or store payment card numbers.
- **Advertising Identifier (AdMob):** On the free tier, Google Mobile Ads may use your device's Google Advertising ID (GAID) to serve ads and verify rewarded ad credits, subject to consent collected via Google's User Messaging Platform (UMP). Pro users do not see ads.

## 3. Third-Party Service Providers
- **Configured AI Inference Providers:** Google Gemini and OpenAI-compatible APIs (such as NVIDIA-hosted models).
- **Cloud Hosting & Database Infrastructure:** Vercel / Cloudflare Edge & Neon Postgres / D1 (encrypted in transit via TLS).
- **Google Play Billing & Optional Play Integrity:** Handles subscriptions/one-time purchases (and optional server-side device integrity verification when enabled).
- **Google AdMob & UMP SDK:** Handles free-tier banner, interstitial, and rewarded ads, Server-Side Verification (SSV), and consent management.

## 4. Security & Data Backup
All network requests require HTTPS (`cleartextTrafficPermitted="false"` in release builds). Android cloud backup and device-to-device transfer are disabled (`allowBackup="false"` and `data_extraction_rules.xml`).

## 5. Data Retention & Deletion Rights
- **In-App Immediate Deletion:** Open *Settings → Delete My Data* to erase all local history/preferences and send `POST /v1/privacy/delete-data` to permanently delete cloud installation, usage, streak, and feedback records.
- **Web Deletion Request (Uninstalled App):** Visit the hosted `/delete-data` (or `/delete-account`) page on the backend domain or email `privacy@vibekit.ai` with subject `VibeKit AI Data Deletion Request`. Manual requests are documented for fulfillment within 48 hours.
- **Play Subscriptions:** Deleting app data does not automatically cancel recurring Google Play subscriptions; manage or cancel them via Google Play Subscriptions.

## 6. Children's Privacy
ReplyVibe AI is intended for general audiences aged **13 and older** and does not knowingly collect personal information from children under 13.

## 7. Updates & Contact
Updates to this policy are reflected by updating the effective date on both the in-app and publicly hosted privacy policy pages. For privacy inquiries, contact `privacy@vibekit.ai` or `support@vibekit.ai`.
