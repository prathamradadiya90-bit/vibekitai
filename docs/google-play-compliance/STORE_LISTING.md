# Google Play Store Listing Draft — ReplyVibe AI

**Date:** 2026-12-30  
**Package ID:** `com.vibekit.vibekit_ai`  
**Character Limits Verified Programmatically via Node:** Title ≤ 30 chars, Short Description ≤ 80 chars, Full Description ≤ 4,000 chars.  
**Existing Source Reference:** `docs/PLAY_STORE_LISTING.md`

---

## 1. Metadata & Verified Text Limits

| Locale | Field | Value | Length | Limit | Status |
|---|---|---|---|---|---|
| `en-US` / `en-IN` | Title | `ReplyVibe: AI Reply & Rizz` | 26 | 30 | PASS |
| `en-US` / `en-IN` | Short Description | `AI replies, Hinglish rizz, vibe check, captions, bios & status cards — free!` | 76 | 80 | PASS |
| `en-US` (A/B) | Short Description Alt | `Smart WhatsApp replies, red flag scanner, Reels captions & bios in 95+ langs.` | 77 | 80 | PASS |
| `hi-IN` | Short Description | `Hinglish और Hindi में smart reply, red flag check, Reels caption और bio बनाएं!` | 78 | 80 | PASS |
| `pt-PT` / `pt-BR` | Title | `ReplyVibe: Respostas e Rizz` | 27 | 30 | PASS |
| `pt-PT` / `pt-BR` | Short Description | `Respostas com IA, vibe check, legendas para Reels, bios e cartões — grátis!` | 75 | 80 | PASS |
| `es-419` / `es-ES` | Title | `ReplyVibe: Respuestas y Rizz` | 28 | 30 | PASS |
| `es-419` / `es-ES` | Short Description | `Respuestas con IA, vibe check, leyendas para Reels, bios y tarjetas — gratis.` | 77 | 80 | PASS |

**Recommended Category:** Productivity *(alternative test: Lifestyle)*  
**Suggested Tags (max 5):** `AI Assistant`, `Dating`, `Social`, `Writing`, `Photo & Video`  
**Support Contact Email (confirm live inbox):** `support@vibekit.ai`  
**Privacy Policy URL:** `https://replyvibe-api.vercel.app/privacy-policy`  
**Data Deletion URL:** `https://replyvibe-api.vercel.app/delete-data`  
**Website (`app-ads.txt` root):** `https://replyvibe-api.vercel.app`

---

## 2. Policy-Compliant Full Description Adjustments

Keep the full description from `docs/PLAY_STORE_LISTING.md` (all features exist in the Flutter app), with one accuracy refinement under **PRIVACY-FIRST**:
- Replace *"Messages are processed ephemerally over HTTPS — zero permanent chat logs."* with:
  > *No mandatory login, email, or phone number. Messages are sent over HTTPS with no persistent chat history; short-lived idempotency retry responses expire within 24 hours. Delete local and cloud data anytime inside Settings.*

---

## 3. Release Notes Draft (`v1.1.2+13`, max 500 chars)

```text
• Improved billing reliability so existing Pro and Lifetime VIP passes stay protected during purchase refreshes.
• Dedicated rewarded ad flow for Streak Freeze shields.
• Improved emoji handling, AI report confirmation, and Pro bonus credit visibility.
• Accessibility improvements honoring system reduced-motion settings, plus predictive back support on Android 13–16.
• Security hardening for rewarded-ad verification and API rate limiting.
```

---

## 4. Graphic Asset Checklist

- [ ] **App Icon:** 512 × 512 px, 32-bit PNG with alpha, ≤ 1,024 KB (`NEEDS DEVELOPER CONFIRMATION`).
- [ ] **Feature Graphic:** 1024 × 500 px, JPEG or 24-bit PNG (no alpha) (`NEEDS DEVELOPER CONFIRMATION`).
- [ ] **Phone Screenshots (2–8 required, 1080 × 2400 px):** Capture real app screens showing Reply Studio, Vibe Check, 95+ Languages, Aura Quiz, Caption/Bio Lab, and offline Card Studio. No fabricated UI (`NEEDS DEVELOPER CONFIRMATION`).
- [ ] **Claim Review:** Zero fake ratings, download counts, or unverified superlatives. Verify brand ownership of "ReplyVibe" and third-party names ("WhatsApp", "Instagram", "TikTok", "Hinge") are used descriptively only without implying endorsement.
