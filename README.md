# ReplyVibe AI

> **Create your next reply, caption, bio, vibe check, and shareable card.**

ReplyVibe AI (`com.vibekit.vibekit_ai`) is a full-stack mobile and web application built with **Flutter (Material 3, Riverpod, GoRouter, SQLite)** and an edge API running on **Hono / TypeScript / Cloudflare Workers & D1 / Vercel**, powered by **Google Gemini** with multi-provider fallbacks.

---

## Features

- **Unified AI Studio (4 Modes):**
  - **Reply Studio:** Context-aware responses across 13 tones, 3 length options (`short`, `medium`, `detailed`), optional relationship contexts, 4 languages (`English`, `Hindi`, `Hinglish`, `Gujarati`), and 1-tap Remix actions (`Regenerate`, `Shorter`, `Warmer`, `Bolder`).
  - **Vibe Check:** 12 specialized modes (Flag Scanner, Story Slider, Chemistry Match, Roast Me, Date Doctor, Boss Mode, Text Decrypter, and more).
  - **Caption Lab:** Platform-specific captions, reel hooks, CTAs, and hashtags with toggle controls.
  - **Bio Lab:** Profile bios and handle ideas tailored across Instagram, X, LinkedIn, TikTok, and Dating apps.
- **Meme & Card Studio:** Offline-first visual canvas (`CardCanvas`) with 14 color palettes, 4 card styles (Quote, Post, Meme, Note), 4 aspect ratios (1:1, 9:16, 4:5, 16:9), saved favorites/exports, and PNG sharing.
- **Retention & Gamification:** Daily UTC-aligned streak tracker, Streak Freezes (Pro weekly refill or ad-earned), XP levels, Achievements, Daily Creative Challenges, Aura Radar quiz, Saved Context Presets, and scheduled daily notifications.
- **Privacy & Monetization:** Zero mandatory login, ephemeral prompt processing, single-use Play Integrity replay protection, AdMob Rewarded SSV verification, Play Billing verification (`vibekit_pro_weekly`, `vibekit_pro_monthly`, `vibekit_pro_yearly`, `vibekit_pro_lifetime`, `vibekit_credits_50`), and GDPR/Play Store data deletion (`/v1/privacy/delete-data`).

---

## Architecture & Project Structure

```
replyvibe-ai/
├── app/                        # Flutter Client (Android & Web)
│   ├── android/                # Gradle build config, share-intent receiver, targetSdk 35
│   ├── assets/                 # Bundled challenges & assets
│   ├── lib/
│   │   ├── core/               # Theme, custom vector emblems, API client, SQLite, Riverpod providers
│   │   ├── features/           # Home, Unified Studio, Card Maker, History, Paywall, Streaks, Settings, etc.
│   │   └── main.dart           # Entry point, lifecycle & share-intent handler
│   ├── test/                   # Automated unit & widget regression tests
│   └── pubspec.yaml            # Dependencies
├── backend/                    # Hono Edge API (Workers/D1 + Vercel Node)
│   ├── migrations/             # Sequential SQLite/D1 migrations (0001..0012)
│   ├── src/
│   │   ├── admin/              # RBAC auth & HTML/SVG Admin Console + funnel charts
│   │   ├── ai/                 # Gemini adapter, Groq/OpenRouter fallback chain & pipeline
│   │   ├── quota/              # Atomic rate limiting & daily/Pro credit accounting
│   │   ├── routes/             # REST endpoints (/v1/*, /privacy, /terms, /health)
│   │   ├── security/           # AdMob SSV ECDSA, Play Integrity, Play Billing & RTDN verification
│   │   └── index.ts            # Hono application, CORS & security headers
│   ├── test/                   # Vitest unit, security & concurrency test suites
│   ├── wrangler.toml           # Worker & D1 database configuration
│   └── package.json            # Dependencies
└── docs/                       # Architecture, API, setup, audit, and rollout docs
```

---

## Quick Start & Verification

### 1. Flutter App (`app/`)
```bash
cd app
flutter pub get
flutter analyze --no-pub lib test
flutter test --no-pub --timeout 20s --concurrency=1
flutter run -d web-server --web-port=8888 --dart-define=API_URL=http://127.0.0.1:8787
```

### 2. Backend Edge API (`backend/`)
```bash
cd backend
npm install
npx wrangler d1 migrations apply vibekit-prod --local
npm run typecheck
npm test
npx wrangler dev --port 8787
```

---

## 📚 Documentation Index

- [Initial Project Audit](docs/INITIAL_AUDIT.md)
- [Official Requirements Check](docs/OFFICIAL_REQUIREMENTS.md)
- [System Architecture](docs/ARCHITECTURE.md)
- [Implementation Plan](docs/IMPLEMENTATION_PLAN.md)
- [Dependencies & Package Hygiene](docs/DEPENDENCIES.md)
- [Risks & Mitigations](docs/RISKS_AND_BLOCKERS.md)
- [API Specification](docs/API_DOCUMENTATION.md)
- [Google Gemini Setup](docs/AI_PROVIDER_SETUP.md)
- [Free AI Providers Guide](docs/FREE_AI_PROVIDERS.md)
- [AdMob Integration Runbook](docs/ADMOB_SETUP.md)
- [Google Play Billing Setup](docs/PLAY_BILLING_SETUP.md)
- [Google Play Console Setup](docs/GOOGLE_PLAY_SETUP.md)
- [Privacy & Data Flow](docs/PRIVACY_AND_DATA_FLOW.md)
- [Security Review](docs/SECURITY_REVIEW.md)
- [Master Test Plan](docs/TEST_PLAN.md)
- [Automated Test Results](docs/TEST_RESULTS.md)
- [Three-Pass Audit Report](docs/THREE_PASS_AUDIT.md)
- [Production & Monetization Audit](docs/PLAY_STORE_AND_ADMOB_AUDIT.md)
- [Deployment Guide](docs/DEPLOYMENT_GUIDE.md)
- [Cost Control Guide](docs/COST_CONTROL.md)
- [Play Store Listing Copy](docs/PLAY_STORE_LISTING.md)
- [Play Store Release Checklist](docs/PLAY_STORE_RELEASE_CHECKLIST.md)
- [Known Issues Log](docs/KNOWN_ISSUES.md)
