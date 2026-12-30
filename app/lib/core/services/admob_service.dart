import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../config/app_config.dart';
import 'analytics_service.dart';

/// Single authoritative service managing the lifecycle, frequency caps,
/// exponential backoff preloading, and UMP consent for all Google AdMob units.
class AdMobService {
  bool _isInitialized = false;
  bool _needsInitRetry = false;
  Future<void>? _initialization;

  // Rewarded Ad State
  RewardedAd? _rewardedAd;
  DateTime? _rewardedLoadedAt;
  DateTime? _rewardedNoFillCooldownUntil;
  bool _isRewardedAdLoading = false;
  bool _isShowingRewardedAd = false;
  int _rewardedRetryCount = 0;
  int? _lastRewardedErrorCode;
  Completer<bool>? _rewardedLoadCompleter;
  static const int _maxRetries = 1;
  static const Duration _adExpiryDuration = Duration(minutes: 55);
  static const Duration _rewardedNoFillCooldown = Duration(seconds: 60);
  static const Duration _interstitialNoFillCooldown = Duration(seconds: 120);
  static const int _rewardedRetryDelaySeconds = 30;
  static const int _interstitialRetryDelaySeconds = 45;

  // Interstitial Ad State
  InterstitialAd? _interstitialAd;
  DateTime? _interstitialLoadedAt;
  DateTime? _interstitialNoFillCooldownUntil;
  bool _isInterstitialLoading = false;
  bool _isShowingInterstitialAd = false;
  int _interstitialRetryCount = 0;
  DateTime? _lastInterstitialShownAt;
  int _interstitialsShownToday = 0;
  bool _interstitialsEnabled = true;
  int _interstitialMinIntervalSeconds = 180;
  int _interstitialMaxPerDay = 3;
  String _todayDateStr =
      DateTime.now().toUtc().toIso8601String().substring(0, 10);
  Timer? _rewardedRetryTimer;
  Timer? _interstitialRetryTimer;

  // Pro status cache
  bool _isProUser = false;

  bool get isInitialized => _isInitialized;
  bool get isRewardedAdReady =>
      _rewardedAd != null &&
      !_isShowingRewardedAd &&
      !_isAdExpired(_rewardedLoadedAt);
  bool get isShowingAd => _isShowingRewardedAd || _isShowingInterstitialAd;
  bool get interstitialsEnabled => _interstitialsEnabled;
  int get interstitialMinIntervalSeconds => _interstitialMinIntervalSeconds;
  int get interstitialMaxPerDay => _interstitialMaxPerDay;
  int? get lastRewardedErrorCode => _lastRewardedErrorCode;

  bool _isAdExpired(DateTime? loadedAt) {
    if (loadedAt == null) return false;
    return DateTime.now().difference(loadedAt) >= _adExpiryDuration;
  }

  /// Applies remote AdMob settings fetched from `/v1/config` without extra network calls.
  void applyRemoteSettings({
    bool? interstitialsEnabled,
    int? interstitialMinIntervalSeconds,
    int? interstitialMaxPerDay,
  }) {
    if (interstitialsEnabled != null) {
      _interstitialsEnabled = interstitialsEnabled;
      if (!_interstitialsEnabled) {
        _interstitialRetryTimer?.cancel();
        _interstitialRetryTimer = null;
        _interstitialAd?.dispose();
        _interstitialAd = null;
        _interstitialLoadedAt = null;
      }
    }
    if (interstitialMinIntervalSeconds != null &&
        interstitialMinIntervalSeconds >= 60) {
      _interstitialMinIntervalSeconds = interstitialMinIntervalSeconds;
    }
    if (interstitialMaxPerDay != null && interstitialMaxPerDay >= 0) {
      _interstitialMaxPerDay = interstitialMaxPerDay.clamp(0, 5);
    }
  }

  bool _isInCooldown(DateTime? until) {
    if (until == null) return false;
    return DateTime.now().isBefore(until);
  }

  /// Returns true only for transient SDK/network errors worth an automatic retry.
  /// Avoids spamming background retries on ERROR_CODE_NO_FILL (3) or INVALID_REQUEST (1).
  bool _isTransientAdError(int code) => code == 0 || code == 2;

  void updateProStatus(bool isPro) {
    final wasPro = _isProUser;
    _isProUser = isPro;
    if (_isProUser) {
      // Free memory on Pro upgrade
      dispose();
    } else if (wasPro && _isInitialized) {
      // Reset cooldowns if a user's Pro pass expired or refunded.
      // Both rewarded and interstitial ads stay lazily preloaded at high-intent
      // moments to protect match rate and show rate.
      _rewardedNoFillCooldownUntil = null;
      _interstitialNoFillCooldownUntil = null;
    }
  }

  bool get _isMobilePlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Startup and the Home banner share one SDK and consent initialization.
  Future<void> init() => _initialization ??= _initialize();

  Future<void> _initialize() async {
    if (!_isMobilePlatform) {
      debugPrint('AdMobService: Non-mobile platform detected. MobileAds skipped.');
      return;
    }
    AppConfig.validateAdEnvironment();

    try {
      // 1. Policy Compliance: Child-directed and family audience declaration
      final configuration = RequestConfiguration(
        tagForChildDirectedTreatment: TagForChildDirectedTreatment.no,
        tagForUnderAgeOfConsent: TagForUnderAgeOfConsent.no,
        maxAdContentRating: MaxAdContentRating.t, // Teen (non-child app)
      );
      await MobileAds.instance.updateRequestConfiguration(configuration);

      // 2. Request UMP Consent for GDPR/EEA/UK compliance
      await _requestConsent();

      // 3. Respect EU User Consent Policy: only initialize & preload when allowed
      final canRequest = await ConsentInformation.instance.canRequestAds();
      if (!canRequest) {
        debugPrint('AdMobService: Consent does not permit ad requests yet.');
        _isInitialized = false;
        _needsInitRetry = true;
        _initialization = null; // Allow retry after user updates consent
        return;
      }

      // 4. Initialize Mobile Ads SDK
      final status = await MobileAds.instance.initialize();
      _isInitialized = true;
      _needsInitRetry = false;
      debugPrint('[AdMob] SDK initialized. Adapters: '
          '${status.adapterStatuses.map((name, adapter) => MapEntry(name, adapter.state.name))}');

      // 5. Keep both rewarded and interstitial ads lazily preloaded at high-intent
      // moments (low credits, out-of-credits sheet, streak freeze, card/quiz finish).
      // Eager cold-start preloads waste matched requests when users never watch an ad,
      // dragging down AdMob show rate and eCPM.
    } catch (e) {
      debugPrint('AdMobService: Initialization failed ($e). Ads disabled.');
      _isInitialized = false;
      _needsInitRetry = true;
      _initialization = null;
    }
  }

  Future<void> _requestConsent() async {
    final completer = Completer<void>();
    try {
      final params = ConsentRequestParameters();
      ConsentInformation.instance.requestConsentInfoUpdate(
        params,
        () async {
          try {
            if (await ConsentInformation.instance.isConsentFormAvailable()) {
              ConsentForm.loadAndShowConsentFormIfRequired((formError) {
                if (formError != null) {
                  debugPrint('Consent form error: ${formError.message}');
                }
                if (!completer.isCompleted) completer.complete();
              });
              return;
            }
          } catch (e) {
            debugPrint('Consent check error: $e');
          }
          if (!completer.isCompleted) completer.complete();
        },
        (formError) {
          debugPrint('Consent info update failed: ${formError.message}');
          if (!completer.isCompleted) completer.complete();
        },
      );
      await completer.future.timeout(
        const Duration(seconds: 5),
        onTimeout: () {},
      );
    } catch (e) {
      debugPrint('Consent error: $e');
      if (!completer.isCompleted) completer.complete();
    }
  }

  /// Returns true when Google UMP requires an in-app Privacy Options entry point (e.g. EEA/UK/CH).
  Future<bool> isPrivacyOptionsRequired() async {
    if (!_isMobilePlatform) return false;
    try {
      return await ConsentInformation.instance
              .getPrivacyOptionsRequirementStatus() ==
          PrivacyOptionsRequirementStatus.required;
    } catch (_) {
      return false;
    }
  }

  /// Opens the Google UMP Privacy Options form so users can update or revoke ad consent.
  Future<void> showPrivacyOptionsForm() async {
    if (!_isMobilePlatform) return;
    try {
      final completer = Completer<void>();
      ConsentForm.showPrivacyOptionsForm((formError) {
        if (formError != null) {
          debugPrint('Privacy options form error: ${formError.message}');
        }
        if (!completer.isCompleted) completer.complete();
      });
      await completer.future.timeout(
        const Duration(seconds: 30),
        onTimeout: () {},
      );
      // Re-sync SDK state if the user granted or revoked consent in Privacy Options
      final canRequest = await ConsentInformation.instance.canRequestAds();
      if (canRequest && !_isInitialized) {
        await init();
      } else if (!canRequest && _isInitialized) {
        _isInitialized = false;
        _needsInitRetry = true;
        _initialization = null;
        dispose();
      }
    } catch (e) {
      debugPrint('Privacy options form exception: $e');
    }
  }

  // ==========================================
  // REWARDED ADS
  // ==========================================

  /// Lazily preloads a rewarded ad at high-intent moments while respecting
  /// no-fill cooldowns to avoid inflating unfilled request counts.
  void ensureRewardedPreloaded() {
    if (kIsWeb ||
        !_isInitialized ||
        _isProUser ||
        _isRewardedAdLoading ||
        _isInCooldown(_rewardedNoFillCooldownUntil)) {
      return;
    }
    if (_rewardedAd != null && _isAdExpired(_rewardedLoadedAt)) {
      _rewardedAd?.dispose();
      _rewardedAd = null;
      _rewardedLoadedAt = null;
    }
    loadRewardedAd();
  }

  /// Preloads a rewarded ad. Pass [force] = true for explicit user taps so a
  /// previous background no-fill cooldown does not block a requested ad.
  void loadRewardedAd({bool force = false}) {
    final unitId = AppConfig.rewardedAdUnitId;
    if (!_isInitialized ||
        _isRewardedAdLoading ||
        _rewardedAd != null ||
        _isProUser ||
        unitId.isEmpty) {
      return;
    }
    if (!force && _isInCooldown(_rewardedNoFillCooldownUntil)) {
      return;
    }

    _rewardedRetryTimer?.cancel();
    _rewardedRetryTimer = null;
    _isRewardedAdLoading = true;
    final loadCompleter = Completer<bool>();
    _rewardedLoadCompleter = loadCompleter;

    try {
      RewardedAd.load(
        adUnitId: unitId,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            if (_isProUser) {
              _isRewardedAdLoading = false;
              if (!loadCompleter.isCompleted) loadCompleter.complete(false);
              if (identical(_rewardedLoadCompleter, loadCompleter)) {
                _rewardedLoadCompleter = null;
              }
              ad.dispose();
              return;
            }
            _rewardedAd = ad;
            _rewardedLoadedAt = DateTime.now();
            _rewardedNoFillCooldownUntil = null;
            _isRewardedAdLoading = false;
            _rewardedRetryCount = 0;
            _lastRewardedErrorCode = null;
            if (!loadCompleter.isCompleted) loadCompleter.complete(true);
            if (identical(_rewardedLoadCompleter, loadCompleter)) {
              _rewardedLoadCompleter = null;
            }
            AnalyticsService.instance.logAdLoadSuccess('rewarded');
          },
          onAdFailedToLoad: (error) {
            debugPrint(
                'RewardedAd failed to load: ${error.message} (code=${error.code}, domain=${error.domain})');
            _rewardedAd = null;
            _rewardedLoadedAt = null;
            _isRewardedAdLoading = false;
            _lastRewardedErrorCode = error.code;
            if (!loadCompleter.isCompleted) loadCompleter.complete(false);
            if (identical(_rewardedLoadCompleter, loadCompleter)) {
              _rewardedLoadCompleter = null;
            }
            AnalyticsService.instance.logAdLoadFail('rewarded', error.code);

            if (_isTransientAdError(error.code)) {
              // At most 1 delayed retry on transient network/internal errors
              if (_rewardedRetryCount < _maxRetries) {
                _rewardedRetryCount++;
                _rewardedRetryTimer = Timer(
                    const Duration(seconds: _rewardedRetryDelaySeconds), () {
                  if (!_isProUser) loadRewardedAd();
                });
              }
            } else {
              // Cool down automatic preloads after NO_FILL / INVALID_REQUEST
              // so match rate isn't diluted by rapid unfilled retries.
              _rewardedNoFillCooldownUntil =
                  DateTime.now().add(_rewardedNoFillCooldown);
            }
          },
        ),
      );
    } catch (e) {
      debugPrint('RewardedAd.load exception: $e');
      _isRewardedAdLoading = false;
      if (!loadCompleter.isCompleted) loadCompleter.complete(false);
      if (identical(_rewardedLoadCompleter, loadCompleter)) {
        _rewardedLoadCompleter = null;
      }
    }
  }

  /// Displays the rewarded ad with strict double-tap mutex protection,
  /// server-side verification options, and early dismissal tracking.
  Future<bool> showRewardedAd({
    String? userId,
    String? customData,
    required Function(RewardItem reward) onRewardEarned,
    VoidCallback? onAdClosed,
    VoidCallback? onAdFailed,
  }) async {
    if (_isProUser || AppConfig.rewardedAdUnitId.isEmpty) {
      if (!kIsWeb && !_isProUser) onAdFailed?.call();
      return false;
    }

    if (kIsWeb) {
      if (!kDebugMode) {
        onAdFailed?.call();
        return false;
      }
      debugPrint(
          '[AdMob] Web debug build detected. Simulating rewarded ad for local testing.');
      await Future.delayed(const Duration(milliseconds: 600));
      onRewardEarned(RewardItem(3, 'credits'));
      onAdClosed?.call();
      return true;
    }

    // Mutual exclusion / double-tap mutex lock
    if (_isShowingRewardedAd || _isShowingInterstitialAd) {
      debugPrint(
          '[AdMob] Another full-screen ad is already showing. Suppressing invocation.');
      return false;
    }

    // Discard expired cached rewarded ad (>55 min) per AdMob best practices
    if (_rewardedAd != null && _isAdExpired(_rewardedLoadedAt)) {
      _rewardedAd?.dispose();
      _rewardedAd = null;
      _rewardedLoadedAt = null;
    }

    if (_rewardedAd == null) {
      if (!_isInitialized &&
          _isMobilePlatform &&
          (_initialization != null || _needsInitRetry)) {
        await init();
      }
      if (!_isInitialized || _isProUser) {
        debugPrint('[AdMob] Rewarded ad unavailable (SDK not initialized).');
        onAdFailed?.call();
        return false;
      }
      debugPrint('[AdMob] Rewarded ad not ready. Loading and waiting briefly.');
      if (!_isRewardedAdLoading) {
        _rewardedRetryCount = 0;
        loadRewardedAd(force: true);
      }
      final pendingLoad = _rewardedLoadCompleter;
      if (pendingLoad != null) {
        await pendingLoad.future.timeout(
          const Duration(seconds: 6),
          onTimeout: () => false,
        );
      }
      if (_rewardedAd == null || _isProUser) {
        onAdFailed?.call();
        return false;
      }
    }

    _isShowingRewardedAd = true;
    bool userEarnedReward = false;

    // Set Server-Side Verification (SSV) parameters if provided
    if (userId != null || customData != null) {
      try {
        await _rewardedAd!.setServerSideOptions(
          ServerSideVerificationOptions(
            userId: userId,
            customData: customData,
          ),
        );
      } catch (e) {
        debugPrint('[AdMob] Error configuring SSV options: $e');
        _isShowingRewardedAd = false;
        onAdFailed?.call();
        return false;
      }
    }

    if (_isProUser || _rewardedAd == null) {
      _isShowingRewardedAd = false;
      return false;
    }
    _rewardedAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (ad) {
        AnalyticsService.instance.logAdImpression('rewarded');
      },
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _rewardedAd = null;
        _rewardedLoadedAt = null;
        _isShowingRewardedAd = false;

        if (!userEarnedReward) {
          AnalyticsService.instance.logAdDismissedEarly('rewarded');
        }

        // Do not eagerly preload the next rewarded ad here; the caller's
        // high-intent flow will call ensureRewardedPreloaded() when needed.
        onAdClosed?.call();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('[AdMob] Failed to show rewarded ad: $error');
        ad.dispose();
        _rewardedAd = null;
        _rewardedLoadedAt = null;
        _isShowingRewardedAd = false;
        onAdFailed?.call();
      },
    );

    try {
      await _rewardedAd!.show(
        onUserEarnedReward: (adWithoutView, reward) {
          userEarnedReward = true;
          AnalyticsService.instance.logAdRewardGranted();
          onRewardEarned(reward);
        },
      );
      return true;
    } catch (e) {
      debugPrint('[AdMob] Rewarded show exception: $e');
      _rewardedAd?.dispose();
      _rewardedAd = null;
      _rewardedLoadedAt = null;
      _isShowingRewardedAd = false;
      onAdFailed?.call();
      return false;
    }
  }

  // ==========================================
  // INTERSTITIAL ADS
  // ==========================================

  /// Lazily preloads an interstitial when entering a screen with a natural break
  /// (and only when frequency caps allow showing one).
  void ensureInterstitialPreloaded() {
    if (kIsWeb ||
        !_isInitialized ||
        _isProUser ||
        !_interstitialsEnabled ||
        _isInterstitialCapReached() ||
        _isInCooldown(_interstitialNoFillCooldownUntil)) {
      return;
    }
    if (_interstitialAd != null && _isAdExpired(_interstitialLoadedAt)) {
      _interstitialAd?.dispose();
      _interstitialAd = null;
      _interstitialLoadedAt = null;
    }
    loadInterstitialAd();
  }

  bool _isInterstitialCapReached() {
    final today = DateTime.now().toUtc().toIso8601String().substring(0, 10);
    if (today != _todayDateStr) {
      _todayDateStr = today;
      _interstitialsShownToday = 0;
    }
    if (_interstitialsShownToday >= _interstitialMaxPerDay) return true;
    if (_lastInterstitialShownAt != null) {
      final elapsedSeconds =
          DateTime.now().difference(_lastInterstitialShownAt!).inSeconds;
      if (elapsedSeconds < _interstitialMinIntervalSeconds) return true;
    }
    return false;
  }

  /// Preloads an interstitial ad with capped delayed retry on failure
  void loadInterstitialAd() {
    final unitId = AppConfig.interstitialAdUnitId;
    if (!_isInitialized ||
        !_interstitialsEnabled ||
        _isInterstitialLoading ||
        _interstitialAd != null ||
        _isProUser ||
        _isInCooldown(_interstitialNoFillCooldownUntil) ||
        unitId.isEmpty) {
      return;
    }

    _interstitialRetryTimer?.cancel();
    _interstitialRetryTimer = null;
    _isInterstitialLoading = true;
    try {
      InterstitialAd.load(
        adUnitId: unitId,
        request: const AdRequest(),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            if (_isProUser || !_interstitialsEnabled) {
              _isInterstitialLoading = false;
              ad.dispose();
              return;
            }
            _interstitialAd = ad;
            _interstitialLoadedAt = DateTime.now();
            _interstitialNoFillCooldownUntil = null;
            _isInterstitialLoading = false;
            _interstitialRetryCount = 0;
            AnalyticsService.instance.logAdLoadSuccess('interstitial');
          },
          onAdFailedToLoad: (error) {
            debugPrint(
                'InterstitialAd failed to load: ${error.message} (code=${error.code}, domain=${error.domain})');
            _interstitialAd = null;
            _interstitialLoadedAt = null;
            _isInterstitialLoading = false;
            AnalyticsService.instance.logAdLoadFail('interstitial', error.code);

            if (_isTransientAdError(error.code)) {
              if (_interstitialRetryCount < _maxRetries) {
                _interstitialRetryCount++;
                _interstitialRetryTimer = Timer(
                  const Duration(seconds: _interstitialRetryDelaySeconds),
                  () {
                    if (!_isProUser && _interstitialsEnabled) {
                      loadInterstitialAd();
                    }
                  },
                );
              }
            } else {
              _interstitialNoFillCooldownUntil =
                  DateTime.now().add(_interstitialNoFillCooldown);
            }
          },
        ),
      );
    } catch (e) {
      debugPrint('InterstitialAd.load exception: $e');
      _isInterstitialLoading = false;
    }
  }

  /// Convenience alias for showInterstitialIfEligible
  Future<bool> showInterstitialAd({VoidCallback? onDismissed}) =>
      showInterstitialIfEligible(onDismissed: onDismissed);

  /// Evaluates frequency capping rules and policy constraints:
  /// - Pro users: never shown
  /// - Remote kill-switch respected
  /// - Max 3 interstitials per UTC day (configurable)
  /// - Minimum 180s (3 minute) interval between shows (configurable)
  /// - Must be at natural breaks (caller's responsibility)
  Future<bool> showInterstitialIfEligible({
    VoidCallback? onDismissed,
  }) async {
    if (kIsWeb ||
        !_isInitialized ||
        _isProUser ||
        !_interstitialsEnabled ||
        _isShowingInterstitialAd ||
        _isShowingRewardedAd ||
        AppConfig.interstitialAdUnitId.isEmpty) {
      return false;
    }

    if (_isInterstitialCapReached()) {
      debugPrint('[AdMob] Interstitial suppressed: frequency cap or cooldown active.');
      return false;
    }

    if (_interstitialAd != null && _isAdExpired(_interstitialLoadedAt)) {
      _interstitialAd?.dispose();
      _interstitialAd = null;
      _interstitialLoadedAt = null;
    }

    if (_interstitialAd == null) {
      return false;
    }

    _interstitialAd!.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (ad) {
        AnalyticsService.instance.logAdImpression('interstitial');
      },
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _interstitialAd = null;
        _interstitialLoadedAt = null;
        _isShowingInterstitialAd = false;
        _lastInterstitialShownAt = DateTime.now();
        _interstitialsShownToday++;
        onDismissed?.call();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        ad.dispose();
        _interstitialAd = null;
        _interstitialLoadedAt = null;
        _isShowingInterstitialAd = false;
        onDismissed?.call();
      },
    );

    _isShowingInterstitialAd = true;
    try {
      await _interstitialAd!.show();
      return true;
    } catch (e) {
      debugPrint('[AdMob] Interstitial show exception: $e');
      _interstitialAd?.dispose();
      _interstitialAd = null;
      _interstitialLoadedAt = null;
      _isShowingInterstitialAd = false;
      return false;
    }
  }

  // ==========================================
  // ADAPTIVE BANNER ADS
  // ==========================================

  /// Resolves an anchored adaptive banner size for [width], falling back to AdSize.banner.
  Future<AdSize> resolveBannerSize(int width) async {
    if (width <= 0 || !_isMobilePlatform) return AdSize.banner;
    try {
      final adaptive =
          await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(width)
              .timeout(const Duration(milliseconds: 750));
      if (adaptive != null && adaptive.width <= width) {
        return adaptive;
      }
      return AdSize.banner;
    } catch (_) {
      return AdSize.banner;
    }
  }

  /// Creates a BannerAd instance configured with an anchored adaptive size when available
  BannerAd createBannerAd({
    AdSize size = AdSize.banner,
    required Function() onAdLoaded,
    Function(LoadAdError)? onAdFailed,
  }) {
    return BannerAd(
      adUnitId: AppConfig.bannerAdUnitId,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          AnalyticsService.instance.logAdLoadSuccess('banner');
          onAdLoaded();
        },
        onAdImpression: (ad) {
          AnalyticsService.instance.logAdImpression('banner');
        },
        onAdFailedToLoad: (ad, error) {
          AnalyticsService.instance.logAdLoadFail('banner', error.code);
          ad.dispose();
          onAdFailed?.call(error);
        },
      ),
    );
  }

  void dispose() {
    _rewardedRetryTimer?.cancel();
    _rewardedRetryTimer = null;
    _interstitialRetryTimer?.cancel();
    _interstitialRetryTimer = null;
    _rewardedAd?.dispose();
    _rewardedAd = null;
    _rewardedLoadedAt = null;
    _interstitialAd?.dispose();
    _interstitialAd = null;
    _interstitialLoadedAt = null;
    _isRewardedAdLoading = false;
    _isInterstitialLoading = false;
    _isShowingRewardedAd = false;
    _isShowingInterstitialAd = false;
    _rewardedRetryCount = 0;
    _interstitialRetryCount = 0;
    final pending = _rewardedLoadCompleter;
    _rewardedLoadCompleter = null;
    if (pending != null && !pending.isCompleted) {
      pending.complete(false);
    }
  }
}
