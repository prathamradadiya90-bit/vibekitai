# SDK & Dependency Compliance Audit — ReplyVibe AI

**Date:** 2026-12-30  
**Note:** `app/pubspec.lock` and `backend/node_modules` were unavailable locally; resolved transitive versions and CVE scans (`npm audit`, `osv-scanner`) could **not** be executed.

---

## 1. Flutter Direct Dependencies (`app/pubspec.yaml`)

| Package | Constraint | Purpose | Policy / Android 16 / 16 KB Notes | Status |
|---|---|---|---|---|
| `flutter_riverpod` | `^2.6.1` | State management | Pure Dart | PASS *(constraint)* |
| `go_router` | `^14.8.0` | Routing / deep navigation | Pure Dart; predictive back compatible | PASS *(constraint)* |
| `http` | `^1.3.0` | HTTPS REST client | Pure Dart | PASS *(constraint)* |
| `shared_preferences` | `^2.3.5` | Local preferences & cache | Uses Android DataStore / SharedPrefs | PASS *(constraint)* |
| `sqflite` | `^2.4.1` | Local SQLite history | Verify native `.so` 16 KB alignment in release `.aab` | NOT TESTED *(artifact)* |
| `path` / `path_provider` | `^1.9.0` / `^2.1.5` | Local filesystem paths | Standard Flutter plugins | PASS *(constraint)* |
| `share_plus` | `^10.1.4` | System share sheet | Verify no extra storage permissions merged | NOT TESTED *(merged manifest)* |
| `google_mobile_ads` | `^9.1.0` | AdMob + UMP consent | Bundles Android UMP v4.x and 16 KB-aligned binaries (9.0+) | PASS *(constraint)* / NOT TESTED *(artifact)* |
| `in_app_purchase` | `^3.2.0` | Play Billing facade | Standard Flutter plugin | PASS *(constraint)* |
| `in_app_purchase_android` | `^0.5.3` | Play Billing Android impl | 0.5.x ships Play Billing Library 8.x+ (meets Aug 31, 2026 deadline) | NEEDS DEVELOPER CONFIRMATION *(lockfile)* |
| `uuid` | `^4.5.1` | Installation ID generation | Pure Dart | PASS |
| `intl` | `^0.20.2` | Formatting & l10n | Pure Dart | PASS |
| `cupertino_icons` | `^1.0.8` | Icons | Asset-only | PASS |
| `url_launcher` | `^6.3.1` | External Play/policy URLs | `<queries>` intents properly declared in manifest | PASS |
| `flutter_local_notifications` | `^18.0.1` | Streak reminders | Requires `desugar_jdk_libs:2.1.4` (configured) & `WorkDatabase_Impl` R8 rule (configured) | NOT TESTED *(artifact)* |

**Notable Missing SDK (Architectural Blocker):**
- No Android Play Integrity Flutter plugin is installed (`CRIT-03`, `HIGH-04`).

---

## 2. Backend Dependencies (`backend/package.json`)

| Package | Constraint | Role | Notes |
|---|---|---|---|
| `@neondatabase/serverless` | `^1.2.2` | Neon Postgres serverless driver | Confirm CVE status via `npm audit` |
| `hono` | `^4.6.17` | HTTP routing framework | Confirm latest patch via `npm audit` |
| `zod` | `^3.24.1` | Request/response schema validation | Strict validation enabled across routes |
| `@cloudflare/workers-types` | `^4.20250109.0` (dev) | Types | Dev-only |
| `typescript` | `^5.7.3` (dev) | Type checking | Dev-only |
| `vitest` | `^2.1.8` (dev) | Test runner | Dev-only |
| `wrangler` | `^3.103.1` (dev) | Cloudflare Workers CLI | Dev-only |

---

## 3. Android Build Toolchain (`app/android/`)
- **Android Gradle Plugin:** `9.2.1` (`settings.gradle.kts`)
- **Gradle Wrapper:** `9.4.1` (`gradle-wrapper.properties`)
- **Kotlin Android Plugin:** `2.4.20` (`jvmTarget = JVM_17`)
- **Java Compatibility:** `JavaVersion.VERSION_17`
- **compileSdk / targetSdk:** `36` / `36` (`minSdk = 24`)
- **NDK:** `28.2.13676358` (16 KB page-alignment capable)
- **Desugaring:** `com.android.tools:desugar_jdk_libs:2.1.4`

---

## 4. Third-Party Asset & License Inventory
- **Bundled Fonts (`app/assets/fonts/licenses.txt`):** Plus Jakarta Sans, Space Grotesk, Outfit, Anton, Playfair Display, Space Mono — **all SIL Open Font License 1.1**.
- **Image Assets (`app/assets/art/chat-sculpture.png`):** Ownership/origin license not documented in repo — **NEEDS DEVELOPER CONFIRMATION**.
