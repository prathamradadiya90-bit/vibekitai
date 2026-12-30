import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../config/app_config.dart';
import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';
import '../providers/app_providers.dart';

/// Reusable banner ad widget with policy label, container-aware adaptive sizing,
/// no-fill space collapse, lifecycle-aware retries, and automatic suppression for Pro users.
class AdaptiveBannerWidget extends ConsumerStatefulWidget {
  const AdaptiveBannerWidget({super.key});

  @visibleForTesting
  static void resetCooldownForTest() {
    _AdaptiveBannerWidgetState._globalNoFillCooldownUntil = null;
  }

  @override
  ConsumerState<AdaptiveBannerWidget> createState() =>
      _AdaptiveBannerWidgetState();
}

class _AdaptiveBannerWidgetState extends ConsumerState<AdaptiveBannerWidget>
    with WidgetsBindingObserver {
  BannerAd? _bannerAd;
  bool _isLoaded = false;
  bool _isLoading = false;
  bool _loadFailed = false;
  bool _isResumed = true;
  int? _lastContainerWidth;
  int _retryCount = 0;
  Timer? _retryTimer;
  bool _loadScheduled = false;
  static const int _maxRetries = 1;
  static const int _retryDelaySeconds = 60;
  static const Duration _noFillCooldown = Duration(seconds: 45);
  static DateTime? _globalNoFillCooldownUntil;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isResumed = state == AppLifecycleState.resumed;
    if (!_isResumed) {
      _retryTimer?.cancel();
      _retryTimer = null;
    }
  }

  void _scheduleLoad(int width) {
    if (_loadScheduled ||
        _isLoading ||
        _bannerAd != null ||
        _loadFailed ||
        width <= 0) {
      return;
    }
    _loadScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadScheduled = false;
      if (mounted) _loadBanner(maxWidth: width);
    });
  }

  Future<void> _loadBanner({int? maxWidth}) async {
    if (!mounted ||
        kIsWeb ||
        !_isResumed ||
        _isLoading ||
        AppConfig.bannerAdUnitId.isEmpty) {
      return;
    }
    final cooldownUntil = _globalNoFillCooldownUntil;
    if (cooldownUntil != null && DateTime.now().isBefore(cooldownUntil)) {
      return;
    }
    final isPro = ref.read(quotaProvider).isPro;
    if (isPro || _bannerAd != null) return;

    final resolvedWidth = maxWidth ?? _lastContainerWidth;
    if (resolvedWidth == null || resolvedWidth < AdSize.banner.width) return;

    _isLoading = true;
    try {
      final adMob = ref.read(adMobServiceProvider);
      if (!adMob.isInitialized) await adMob.init();
      if (!mounted ||
          !_isResumed ||
          !adMob.isInitialized ||
          ref.read(quotaProvider).isPro ||
          _bannerAd != null) {
        return;
      }

      final bannerSize = await adMob.resolveBannerSize(resolvedWidth);
      if (!mounted ||
          !_isResumed ||
          ref.read(quotaProvider).isPro ||
          _bannerAd != null ||
          bannerSize.width > resolvedWidth) {
        return;
      }

      late final BannerAd banner;
      banner = adMob.createBannerAd(
        size: bannerSize,
        onAdLoaded: () {
          if (mounted && identical(_bannerAd, banner)) {
            _globalNoFillCooldownUntil = null;
            _retryTimer?.cancel();
            _retryTimer = null;
            _retryCount = 0;
            setState(() {
              _isLoaded = true;
              _loadFailed = false;
            });
          }
        },
        onAdFailed: (error) {
          int? code;
          try {
            code = error.code;
          } catch (_) {
            // Test fakes may leave LoadAdError.code unimplemented.
          }
          final isTransient = code == 0 || code == 2;
          if (!isTransient) {
            _globalNoFillCooldownUntil = DateTime.now().add(_noFillCooldown);
          }
          if (mounted && identical(_bannerAd, banner)) {
            setState(() {
              _bannerAd = null;
              _isLoaded = false;
              _loadFailed = true;
            });
            if (isTransient &&
                _retryCount < _maxRetries &&
                _isResumed &&
                !ref.read(quotaProvider).isPro) {
              _retryCount++;
              _retryTimer?.cancel();
              _retryTimer =
                  Timer(const Duration(seconds: _retryDelaySeconds), () {
                if (mounted &&
                    _isResumed &&
                    !ref.read(quotaProvider).isPro &&
                    _bannerAd == null) {
                  _loadFailed = false;
                  _loadBanner();
                }
              });
            }
          }
        },
      );

      _bannerAd = banner;
      try {
        await banner.load();
      } catch (error) {
        debugPrint('[AdMob] Banner load failed: $error');
        if (mounted && identical(_bannerAd, banner)) {
          _bannerAd = null;
          banner.dispose();
          setState(() => _isLoaded = false);
        }
      }
    } finally {
      _isLoading = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _retryTimer?.cancel();
    _retryTimer = null;
    _bannerAd?.dispose();
    _bannerAd = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(quotaProvider.select((q) => q.isPro), (prev, next) {
      if (next) {
        _retryTimer?.cancel();
        _retryTimer = null;
        if (_bannerAd != null) {
          _bannerAd?.dispose();
          _bannerAd = null;
          if (mounted) setState(() => _isLoaded = false);
        }
      } else if (prev == true && !next && _bannerAd == null) {
        _retryCount = 0;
        _loadFailed = false;
        _loadBanner();
      }
    });

    final isPro = ref.watch(quotaProvider.select((q) => q.isPro));
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.hasBoundedWidth && constraints.maxWidth.isFinite) {
          final measuredWidth = constraints.maxWidth.truncate();
          _lastContainerWidth = measuredWidth;
          if (!isPro && _bannerAd == null && !_loadFailed && !_isLoading) {
            _scheduleLoad(measuredWidth);
          }
        }
        if (isPro || _loadFailed || !_isLoaded || _bannerAd == null) {
          return const SizedBox.shrink(); // Policy: collapse blank space on no-fill
        }
        final adWidth = _bannerAd!.size.width.toDouble();
        final adHeight = _bannerAd!.size.height.toDouble();
        if (constraints.hasBoundedWidth && adWidth > constraints.maxWidth) {
          return const SizedBox.shrink(); // Avoid clipping an oversized banner
        }

        return Semantics(
          label: 'Advertisement',
          container: true,
          child: Container(
            width: double.infinity,
            margin: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Policy requirement: Ad label must be clearly visible
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    'ADVERTISEMENT',
                    style: TextStyle(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? AppColors.textMutedDark
                          : AppColors.textMutedLight,
                      fontSize: 10,
                      letterSpacing: 1.0,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Center(
                  child: SizedBox(
                    width: adWidth,
                    height: adHeight,
                    child: AdWidget(ad: _bannerAd!),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
