# Performance & Resource Audit Report — ReplyVibe AI (`vibekitai`)

**Date:** 2026-12-30  
**Methodology:** Static source inspection across `app/lib/` and `backend/src/`. No runtime profiler, DevTools trace, or load-test benchmark could be executed in this environment (`flutter`, `node_modules`, and live DB unavailable).

---

## 1. Flutter Controller, Timer & Listener Disposal Audit

Scanned all of `app/lib/` for `TextEditingController`, `ScrollController`, `FocusNode`, `AnimationController`, `Timer.periodic`, `StreamSubscription`, and `addListener`.

| File | Resource | Disposal / Cancel Status |
|---|---|---|
| `core/services/billing_service.dart` | `StreamSubscription<List<PurchaseDetails>>?` | Cancelled in `onDone`, before re-listen, and in `dispose()` |
| `core/services/admob_service.dart` | `_rewardedRetryTimer`, `_interstitialRetryTimer`, `_rewardedAd`, `_interstitialAd` | Cancelled/disposed on replace, error, and `dispose()` |
| `core/widgets/adaptive_banner_widget.dart` | `_retryTimer`, `_bannerAd` | Cancelled/disposed on reload and `dispose()` |
| `core/widgets/loading_shimmer.dart` | `AnimationController` | Disposed in `dispose()` |
| `features/bio_lab/presentation/bio_lab_screen.dart` | `_interestsController` | Disposed in `dispose()` |
| `features/caption_lab/caption_lab_screen.dart` | `_topicController` | Disposed in `dispose()` |
| `features/card_maker/card_maker_screen.dart` | `_textController`, `_authorController` | Disposed in `dispose()` |
| `features/history/history_screen.dart` | `_debounceTimer`, `_searchController` | Cancelled/disposed in `dispose()` |
| `features/home/home_screen.dart` | `_inputFocusNode`, `_textController`, `_scrollController` | All disposed in `dispose()` |
| `features/onboarding/onboarding_screen.dart` | `_pageController` | Disposed in `dispose()` |
| `features/quick_reply/quick_reply_panel.dart` | `_message` | Disposed in `dispose()` |
| `features/referrals/presentation/referral_modal.dart` | `_codeController` | Disposed in `dispose()` |
| `features/reply_studio/reply_studio_screen.dart` | `_textController` | Disposed in `dispose()` |
| `features/settings/help_support_screen.dart` | `_searchController`, modal `controller` | Disposed in `dispose()` and `whenComplete()` |
| `features/settings/settings_screen.dart` | 2 dialog `TextEditingController` instances | Disposed in `whenComplete()` (lines 258, 496) |
| `features/streaks/providers/streak_provider.dart` | `_midnightTimer` | Cancelled on reschedule and in `dispose()` |
| `features/studio/widgets/voice_profile_sheet.dart` | `_personaController` | Disposed in `dispose()` |
| `features/vibe_check/vibe_check_screen.dart` | `_textController` | Disposed in `dispose()` |
| `main.dart` | `_router` | Disposed in `dispose()` |

**Result:** No confirmed leaked controllers, streams, or timers were found in `app/lib/`.

---

## 2. Improvements Implemented During Remediation

1. **Avoided unnecessary DB writes on unresolved IPs (`HIGH-03`, `backend/src/middleware/rate_limit.ts`):** When client IP headers are absent, the middleware now resolves `Promise.resolve(null)` instead of executing a shared contended `INSERT ... ON CONFLICT DO UPDATE` row for `ip_unknown_ip_*` on every request, removing both a global hotspot and false self-DoS.
2. **Prevented redundant report submissions (`MED-09`, `app/lib/features/home/home_screen.dart`):** Tracks `_reportedVerdicts` in memory to disable repeat taps on already-reported Vibe Check verdicts.
3. **Prevented double ad launches on Streak screen (`HIGH-01`, `app/lib/features/streaks/presentation/streak_screen.dart`):** `_isWatchingFreezeAd` disables the `+1 Freeze` button while a rewarded ad session is active.
4. **Remote Config caching respected (`MED-02`, `backend/src/ai/pipeline.ts`):** Uses `RemoteConfigRepository.getLatestConfig()` which already caches the value in-isolate for 60 seconds, avoiding per-request DB overhead.
5. **Selective Riverpod watching preserved (`MED-07`, `app/lib/core/widgets/quota_badge.dart`):** Added targeted `ref.watch(quotaProvider.select((q) => ...))` calls for `rewardedCreditsRemaining` rather than watching the entire `QuotaModel`.

---

## 3. Before-and-After Measurements

Runtime profiling (frame timings, memory heap, P95 latency) was **not** available in this environment because Flutter SDK, `node_modules`, and live database bindings are absent.

---

## 4. Remaining Performance & Efficiency Concerns

1. **`LOW-01` (`OPEN`) — `LoadingShimmer` ignores reduced-motion:** `app/lib/core/widgets/loading_shimmer.dart` runs `_controller.repeat()` continuously even when `MediaQuery.disableAnimationsOf(context)` is enabled, increasing idle GPU/battery work for users with reduced motion enabled.
2. **Isolate-level rate limit memory fallback:** `rate_limit.ts` falls back to an in-memory map if DB writes fail; verify eviction/sizing behavior under sustained DB outage load tests.
3. **No runtime benchmark yet:** Recommend collecting Flutter DevTools frame timing / cold-start metrics on a low-end Android device and running a backend load test against staging Neon Postgres before broad rollout.
