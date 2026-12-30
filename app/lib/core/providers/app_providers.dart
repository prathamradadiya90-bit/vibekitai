import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config/app_config.dart';
import '../storage/preferences_service.dart';
import '../storage/local_database.dart';
import '../network/api_client.dart';
import '../network/api_exception.dart';
import '../services/admob_service.dart';
import '../services/billing_service.dart';
import '../services/notification_service.dart';
import '../services/review_service.dart';
import '../services/analytics_service.dart';
import '../../models/quota_model.dart';
import '../../models/generation_models.dart';
import '../../models/voice_profile.dart';
import '../controllers/generation_controller.dart';

// Singletons / Dependencies injected at startup
final preferencesServiceProvider = Provider<PreferencesService>((ref) {
  throw UnimplementedError('preferencesService must be initialized in main()');
});

final localDatabaseProvider = Provider<LocalDatabase>((ref) {
  throw UnimplementedError('localDatabase must be initialized in main()');
});

final apiClientProvider = Provider<ApiClient>((ref) {
  final prefs = ref.watch(preferencesServiceProvider);
  final client = ApiClient(prefs: prefs, baseUrl: prefs.getCustomApiUrl());
  ref.onDispose(client.close);
  return client;
});

final adMobServiceProvider = Provider<AdMobService>((ref) {
  return AdMobService();
});

final billingServiceProvider = ChangeNotifierProvider<BillingService>((ref) {
  final service = BillingService(ref.read(apiClientProvider));
  ref.listen<ApiClient>(apiClientProvider, (_, next) {
    service.updateApiClient(next);
  });
  return service;
});

final reviewServiceProvider = Provider<ReviewService>((ref) {
  final prefs = ref.watch(preferencesServiceProvider);
  return ReviewService(prefs);
});

final analyticsServiceProvider = Provider<AnalyticsService>((ref) {
  return AnalyticsService.instance;
});

final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService();
});

/// Incremented whenever LocalDatabase history items are added, modified, or cleared.
final historyRevisionProvider = StateProvider<int>((ref) => 0);

/// Shared persistent toggle for daily streak reminder notifications.
final notificationEnabledProvider = StateProvider<bool>((ref) {
  return ref.read(preferencesServiceProvider).getNotificationsEnabled();
});

// Quota State Notifier
class QuotaNotifier extends StateNotifier<QuotaModel> {
  final ApiClient _apiClient;
  final PreferencesService _prefs;
  int _refreshVersion = 0;

  QuotaNotifier(this._apiClient, this._prefs) : super(QuotaModel.initial()) {
    // Check and perform daily local reset immediately on initialization
    final didReset = _prefs.checkAndPerformDailyLocalReset();
    final cachedCredits = _prefs.getCachedCredits();
    final cachedRewarded =
        _prefs.getCachedRewardedCredits().clamp(0, cachedCredits);
    final cachedFree = didReset
        ? AppConfig.defaultDailyCredits
        : (cachedCredits - cachedRewarded).clamp(0, 999);

    state = state.copyWith(
      totalCreditsRemaining: cachedCredits,
      freeCreditsRemaining: cachedFree,
      rewardedCreditsRemaining: cachedRewarded,
      isPro: _prefs.getCachedIsPro(),
      proCreditsRemaining: _prefs.getCachedProCredits(),
      rewardedAdsWatchedToday:
          didReset ? 0 : _prefs.getCachedRewardedAdsWatchedToday(),
    );
    refresh();
  }

  Future<void> refresh() async {
    final version = ++_refreshVersion;
    bool isCurrent() => mounted && version == _refreshVersion;
    try {
      if (_prefs.checkAndPerformDailyLocalReset()) {
        final rewarded = _prefs.getCachedRewardedCredits();
        if (!isCurrent()) return;
        state = state.copyWith(
          totalCreditsRemaining: AppConfig.defaultDailyCredits + rewarded,
          freeCreditsRemaining: AppConfig.defaultDailyCredits,
          rewardedCreditsRemaining: rewarded,
          rewardedAdsWatchedToday: 0,
        );
      }
      final quota = await _apiClient.getUsage(isCurrent: isCurrent);
      if (!isCurrent()) return;
      if (quota.isCachedFallback) {
        // Keep existing authoritative resetAtUtc / proCycleResetsAt on transient network failure
        state = state.copyWith(
          totalCreditsRemaining: quota.totalCreditsRemaining,
          freeCreditsRemaining: quota.freeCreditsRemaining,
          rewardedCreditsRemaining: quota.rewardedCreditsRemaining,
          isPro: quota.isPro,
          proCreditsRemaining: quota.proCreditsRemaining,
          rewardedAdsWatchedToday: quota.rewardedAdsWatchedToday,
          isCachedFallback: true,
        );
      } else {
        state = quota;
      }
    } catch (_) {
      // Retain cached state on network failure
    }
  }

  void syncCredits(
    int remaining, {
    bool? isPro,
    int? proCreditsRemaining,
    int? freeCreditsRemaining,
    int? rewardedCreditsRemaining,
    int? totalCreditsRemaining,
  }) {
    if (!mounted) return;
    _refreshVersion++;
    final effectiveIsPro = isPro ?? state.isPro;
    if (isPro != null &&
        proCreditsRemaining != null &&
        totalCreditsRemaining != null) {
      final clampedPro = proCreditsRemaining.clamp(0, 99999);
      final clampedTotal = totalCreditsRemaining.clamp(0, 9999);
      if (freeCreditsRemaining != null && rewardedCreditsRemaining != null) {
        final clampedFree = freeCreditsRemaining.clamp(0, 9999);
        final clampedRewarded = rewardedCreditsRemaining.clamp(0, 9999);
        state = state.copyWith(
          isPro: effectiveIsPro,
          proCreditsRemaining: effectiveIsPro ? clampedPro : 0,
          totalCreditsRemaining: clampedTotal,
          freeCreditsRemaining: clampedFree,
          rewardedCreditsRemaining: clampedRewarded,
        );
        _prefs.setCachedIsPro(effectiveIsPro);
        _prefs.setCachedProCredits(effectiveIsPro ? clampedPro : 0);
        _prefs.setCachedCredits(clampedTotal);
        _prefs.setCachedRewardedCredits(clampedRewarded);
        return;
      }
      final delta = state.totalCreditsRemaining - clampedTotal;
      final newFree = delta >= 0
          ? (state.freeCreditsRemaining - delta)
              .clamp(0, state.freeCreditsRemaining)
          : state.freeCreditsRemaining.clamp(0, clampedTotal);
      final newRewarded = delta >= 0
          ? (clampedTotal - newFree).clamp(0, 9999)
          : state.rewardedCreditsRemaining.clamp(0, clampedTotal);
      state = state.copyWith(
        isPro: effectiveIsPro,
        proCreditsRemaining: effectiveIsPro ? clampedPro : 0,
        totalCreditsRemaining: clampedTotal,
        freeCreditsRemaining: newFree,
        rewardedCreditsRemaining: newRewarded,
      );
      _prefs.setCachedIsPro(effectiveIsPro);
      _prefs.setCachedProCredits(effectiveIsPro ? clampedPro : 0);
      _prefs.setCachedCredits(clampedTotal);
      _prefs.setCachedRewardedCredits(newRewarded);
      if (delta < 0) {
        refresh();
      }
      return;
    }

    final clamped = remaining.clamp(0, 9999);
    if (effectiveIsPro) {
      if (state.proCreditsRemaining > 0) {
        // If Pro user had bonus credits and crossed 0 Pro credits, backend returns
        // rewarded_credits_remaining which can exceed the previous proCreditsRemaining.
        if (state.rewardedCreditsRemaining > 0 &&
            clamped >= state.proCreditsRemaining) {
          state = state.copyWith(proCreditsRemaining: 0);
          _prefs.setCachedProCredits(0);
          refresh();
        } else {
          state = state.copyWith(proCreditsRemaining: clamped);
          _prefs.setCachedProCredits(clamped);
        }
      } else if (state.rewardedCreditsRemaining > 0) {
        final newRewarded = clamped.clamp(0, state.rewardedCreditsRemaining);
        state = state.copyWith(
          rewardedCreditsRemaining: newRewarded,
          totalCreditsRemaining: (state.freeCreditsRemaining + newRewarded)
              .clamp(0, 9999),
        );
        _prefs.setCachedCredits(state.totalCreditsRemaining);
        _prefs.setCachedRewardedCredits(newRewarded);
      }
    } else {
      final delta = state.totalCreditsRemaining - clamped;
      final newFree = delta > 0
          ? (state.freeCreditsRemaining - delta)
              .clamp(0, state.freeCreditsRemaining)
          : state.freeCreditsRemaining.clamp(0, clamped);
      final newRewarded = delta >= 0
          ? (clamped - newFree).clamp(0, 9999)
          : state.rewardedCreditsRemaining.clamp(0, clamped);
      state = state.copyWith(
        totalCreditsRemaining: clamped,
        freeCreditsRemaining: newFree,
        rewardedCreditsRemaining: newRewarded,
      );
      _prefs.setCachedCredits(clamped);
      _prefs.setCachedRewardedCredits(newRewarded);
      if (delta < 0) {
        // Server balance increased (e.g. UTC midnight reset or bonus grant); fetch exact split
        refresh();
      }
    }
  }

  void consumeOneCredit() {
    if (!mounted) return;
    _refreshVersion++;
    if (state.isPro) {
      if (state.proCreditsRemaining > 0) {
        final remaining = (state.proCreditsRemaining - 1).clamp(0, 9999);
        state = state.copyWith(proCreditsRemaining: remaining);
        _prefs.setCachedProCredits(remaining);
      } else if (state.rewardedCreditsRemaining > 0) {
        final newRewarded = (state.rewardedCreditsRemaining - 1).clamp(0, 9999);
        final newTotal = (state.totalCreditsRemaining - 1).clamp(0, 9999);
        state = state.copyWith(
          rewardedCreditsRemaining: newRewarded,
          totalCreditsRemaining: newTotal,
        );
        _prefs.setCachedCredits(newTotal);
        _prefs.setCachedRewardedCredits(newRewarded);
      }
      return;
    }
    final remaining = (state.totalCreditsRemaining - 1).clamp(0, 9999);
    final free = (state.freeCreditsRemaining - 1).clamp(0, 9999);
    final rewarded = state.freeCreditsRemaining > 0
        ? state.rewardedCreditsRemaining
        : (state.rewardedCreditsRemaining - 1).clamp(0, 9999);
    state = state.copyWith(
      totalCreditsRemaining: remaining,
      freeCreditsRemaining: free,
      rewardedCreditsRemaining: rewarded,
    );
    _prefs.setCachedCredits(remaining);
    _prefs.setCachedRewardedCredits(rewarded);
  }

  void reset() {
    if (!mounted) return;
    _refreshVersion++;
    state = QuotaModel.initial();
  }

  void updateLocally(QuotaModel updated) {
    if (!mounted) return;
    _refreshVersion++;
    state = updated;
    _prefs.setCachedCredits(updated.totalCreditsRemaining);
    _prefs.setCachedRewardedCredits(updated.rewardedCreditsRemaining);
    _prefs.setCachedIsPro(updated.isPro);
    _prefs.setCachedProCredits(updated.proCreditsRemaining);
  }

  Future<bool> grantRewardCredit(
      {String? nonce, String? transactionId, String? rewardId}) async {
    // A resume refresh can already include the ad that just finished.
    // The daily cap gates starting a new ad, while an earned receipt must still be verified.
    final hasReceipt =
        nonce != null || transactionId != null || rewardId != null;
    if (!state.canWatchRewardedAd && !hasReceipt) return false;
    final effectiveRewardId =
        rewardId ?? 'rew_${DateTime.now().millisecondsSinceEpoch}';

    // Poll up to 6 times (~15s) with progressive backoff to allow Google AdMob SSV webhook to arrive
    for (int attempt = 0; attempt < 6; attempt++) {
      if (attempt > 0) {
        await Future.delayed(Duration(milliseconds: 1000 * attempt));
      }
      if (!mounted) return false;
      try {
        final res = await _apiClient.verifyRewardedAd(
          rewardId: effectiveRewardId,
          transactionId: transactionId,
          nonce: nonce,
          adNetwork: 'admob',
        );
        if (!mounted) return false;
        if (res['verified'] == true) {
          _refreshVersion++;
          final alreadyProcessed = res['already_processed'] == true;
          final creditsAdded =
              (res['credits_added'] as num?)?.toInt() ?? (alreadyProcessed ? 0 : 3);
          final remaining = (res['credits_remaining'] as num?)?.toInt() ??
              (state.totalCreditsRemaining + creditsAdded);
          final serverFree = (res['free_credits_remaining'] as num?)?.toInt();
          final serverRewarded =
              (res['rewarded_credits_remaining'] as num?)?.toInt();
          final watched =
              (res['rewarded_ads_watched_today'] as num?)?.toInt() ??
                  (state.rewardedAdsWatchedToday + (creditsAdded > 0 ? 1 : 0));
          final free = serverFree ?? state.freeCreditsRemaining.clamp(0, remaining);
          final computedRewarded =
              serverRewarded ?? (remaining - free).clamp(0, 9999);
          final updated = state.copyWith(
            freeCreditsRemaining: free,
            totalCreditsRemaining: remaining,
            rewardedCreditsRemaining: computedRewarded,
            rewardedAdsWatchedToday: watched,
          );
          state = updated;
          await _prefs.setCachedCredits(remaining);
          await _prefs.setCachedRewardedCredits(computedRewarded);
          await _prefs.setCachedRewardedAdsWatchedToday(watched);
          return creditsAdded > 0;
        }
      } on ApiException catch (e) {
        // Authoritative client/quota rejection (e.g. daily ad limit reached) must fail immediately
        if (e.statusCode == 400 || e.statusCode == 403 || e.statusCode == 429) {
          return false;
        }
      } catch (_) {
        // Network error; retry polling
      }
    }

    // Debug-only offline fallback for local development when backend is unreachable
    if (AppConfig.isDev && mounted && state.canWatchRewardedAd) {
      _refreshVersion++;
      final updated = state.copyWith(
        totalCreditsRemaining: state.totalCreditsRemaining + 3,
        rewardedCreditsRemaining: state.rewardedCreditsRemaining + 3,
        rewardedAdsWatchedToday: state.rewardedAdsWatchedToday + 1,
      );
      state = updated;
      await _prefs.setCachedCredits(updated.totalCreditsRemaining);
      await _prefs.setCachedRewardedCredits(updated.rewardedCreditsRemaining);
      await _prefs
          .setCachedRewardedAdsWatchedToday(updated.rewardedAdsWatchedToday);
      return true;
    }
    if (mounted) {
      await refresh();
    }
    return false;
  }

  void setPro(bool isPro) {
    if (!mounted) return;
    _refreshVersion++;
    state = state.copyWith(
      isPro: isPro,
      proCreditsRemaining: isPro ? state.proCreditsRemaining : 0,
    );
    _prefs.setCachedIsPro(isPro);
    if (!isPro) {
      _prefs.setCachedProCredits(0);
    }
    refresh();
  }
}

final quotaProvider = StateNotifierProvider<QuotaNotifier, QuotaModel>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  final prefs = ref.watch(preferencesServiceProvider);
  return QuotaNotifier(apiClient, prefs);
});

// Theme Mode Notifier
class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  final PreferencesService _prefs;

  ThemeModeNotifier(this._prefs) : super(ThemeMode.light) {
    final saved = _prefs.getThemeMode();
    if (saved == 'dark') {
      state = ThemeMode.dark;
    } else if (saved == 'system') {
      state = ThemeMode.system;
    } else {
      state = ThemeMode.light;
    }
  }

  Future<void> setTheme(ThemeMode mode) async {
    state = mode;
    final str = mode == ThemeMode.light
        ? 'light'
        : mode == ThemeMode.dark
            ? 'dark'
            : 'system';
    await _prefs.setThemeMode(str);
  }

  Future<void> toggleTheme(Brightness currentBrightness) async {
    final next = currentBrightness == Brightness.dark ? ThemeMode.light : ThemeMode.dark;
    await setTheme(next);
  }
}

final themeModeProvider =
    StateNotifierProvider<ThemeModeNotifier, ThemeMode>((ref) {
  final prefs = ref.watch(preferencesServiceProvider);
  return ThemeModeNotifier(prefs);
});

// Selected Language Notifier
class LanguageNotifier extends StateNotifier<String> {
  final PreferencesService _prefs;

  LanguageNotifier(this._prefs) : super('English') {
    state = _prefs.getLanguage();
  }

  Future<void> setLanguage(String lang) async {
    state = lang;
    await _prefs.setLanguage(lang);
  }
}

final languageProvider = StateNotifierProvider<LanguageNotifier, String>((ref) {
  final prefs = ref.watch(preferencesServiceProvider);
  return LanguageNotifier(prefs);
});

/// Stores and persists the user's personalized AI Texting Voice style settings.
class VoiceProfileNotifier extends StateNotifier<VoiceProfile> {
  final PreferencesService _prefs;

  VoiceProfileNotifier(this._prefs)
      : super(VoiceProfile.fromJsonString(_prefs.getVoiceProfileJson()));

  Future<void> save(VoiceProfile profile) async {
    state = profile;
    await _prefs.setVoiceProfileJson(profile.toJsonString());
  }

  Future<void> toggleEnabled(bool enabled) async {
    await save(state.copyWith(enabled: enabled));
  }

  Future<void> reset() async {
    const empty = VoiceProfile();
    state = empty;
    await _prefs.setVoiceProfileJson(empty.toJsonString());
  }
}

final voiceProfileProvider =
    StateNotifierProvider<VoiceProfileNotifier, VoiceProfile>((ref) {
  final prefs = ref.watch(preferencesServiceProvider);
  return VoiceProfileNotifier(prefs);
});

/// Metadata linking an Aura Radar archetype to default studio behavior.
class AuraArchetypeInfo {
  final String id;
  final String title;
  final String shortTitle;
  final String defaultTone;
  final VoiceProfile recommendedVoice;

  const AuraArchetypeInfo({
    required this.id,
    required this.title,
    required this.shortTitle,
    required this.defaultTone,
    required this.recommendedVoice,
  });

  static const Map<String, AuraArchetypeInfo> all = {
    'rizz': AuraArchetypeInfo(
      id: 'rizz',
      title: 'The Magnetic Rizzler',
      shortTitle: 'Magnetic Rizzler',
      defaultTone: 'Rizz',
      recommendedVoice: VoiceProfile(
        enabled: true,
        casing: VoiceCasing.lowercase,
        emojiHabit: VoiceEmojiHabit.clean,
        personaNote: 'relaxed, unbothered, natural texting',
      ),
    ),
    'unbothered': AuraArchetypeInfo(
      id: 'unbothered',
      title: 'The Unbothered CEO',
      shortTitle: 'Unbothered CEO',
      defaultTone: 'Unbothered',
      recommendedVoice: VoiceProfile(
        enabled: true,
        casing: VoiceCasing.crisp,
        emojiHabit: VoiceEmojiHabit.clean,
        personaNote: 'concise, confident, clear boundaries',
      ),
    ),
    'golden': AuraArchetypeInfo(
      id: 'golden',
      title: 'The Golden Retriever',
      shortTitle: 'Golden Retriever',
      defaultTone: 'Friendly',
      recommendedVoice: VoiceProfile(
        enabled: true,
        casing: VoiceCasing.natural,
        emojiHabit: VoiceEmojiHabit.clean,
        personaNote: 'warm, approachable, thoughtful tone',
      ),
    ),
    'mystic': AuraArchetypeInfo(
      id: 'mystic',
      title: 'The Mystic Ghost',
      shortTitle: 'Mystic Ghost',
      defaultTone: 'Chill',
      recommendedVoice: VoiceProfile(
        enabled: true,
        casing: VoiceCasing.lowercase,
        emojiHabit: VoiceEmojiHabit.clean,
        personaNote: 'calm, minimal, intriguing, few words',
      ),
    ),
    'savage': AuraArchetypeInfo(
      id: 'savage',
      title: 'The Savage Virtuoso',
      shortTitle: 'Savage Virtuoso',
      defaultTone: 'Savage',
      recommendedVoice: VoiceProfile(
        enabled: true,
        casing: VoiceCasing.natural,
        emojiHabit: VoiceEmojiHabit.keep,
        personaNote: 'punchy banter, sharp creator rhythm',
      ),
    ),
  };

  static AuraArchetypeInfo? fromId(String? id) =>
      id == null ? null : all[id.toLowerCase()];
}

class AuraArchetypeNotifier extends StateNotifier<String?> {
  final PreferencesService _prefs;

  AuraArchetypeNotifier(this._prefs) : super(_prefs.getAuraArchetype());

  Future<void> save(String archetypeId) async {
    state = archetypeId;
    await _prefs.setAuraArchetype(archetypeId);
  }

  Future<void> clear() async {
    state = null;
    await _prefs.setAuraArchetype(null);
  }
}

final auraArchetypeProvider =
    StateNotifierProvider<AuraArchetypeNotifier, String?>((ref) {
  final prefs = ref.watch(preferencesServiceProvider);
  return AuraArchetypeNotifier(prefs);
});

// Auto-dispose Generic Generation Providers
final replyGenerationProvider = StateNotifierProvider.autoDispose<
    GenerationNotifier<ReplyRequest, ReplyResponse>,
    GenerationState<ReplyResponse>>((ref) {
  return GenerationNotifier<ReplyRequest, ReplyResponse>(ref);
});

final captionGenerationProvider = StateNotifierProvider.autoDispose<
    GenerationNotifier<CaptionRequest, CaptionResponse>,
    GenerationState<CaptionResponse>>((ref) {
  return GenerationNotifier<CaptionRequest, CaptionResponse>(ref);
});

final bioGenerationProvider = StateNotifierProvider.autoDispose<
    GenerationNotifier<BioRequest, BioResponse>,
    GenerationState<BioResponse>>((ref) {
  return GenerationNotifier<BioRequest, BioResponse>(ref);
});

final vibeCheckGenerationProvider = StateNotifierProvider.autoDispose<
    GenerationNotifier<VibeCheckRequest, VibeCheckResponse>,
    GenerationState<VibeCheckResponse>>((ref) {
  return GenerationNotifier<VibeCheckRequest, VibeCheckResponse>(ref);
});
