import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../config/app_config.dart';
import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';
import '../providers/app_providers.dart';

/// Reusable banner ad widget with policy label, no-fill space collapse,
/// and automatic suppression for Pro subscribers.
class AdaptiveBannerWidget extends ConsumerStatefulWidget {
  const AdaptiveBannerWidget({super.key});

  @override
  ConsumerState<AdaptiveBannerWidget> createState() =>
      _AdaptiveBannerWidgetState();
}

class _AdaptiveBannerWidgetState extends ConsumerState<AdaptiveBannerWidget> {
  BannerAd? _bannerAd;
  bool _isLoaded = false;
  bool _loadFailed = false;
  int _retryCount = 0;
  Timer? _retryTimer;
  static const int _maxRetries = 3;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadBanner());
  }

  Future<void> _loadBanner() async {
    if (!mounted || kIsWeb || AppConfig.bannerAdUnitId.isEmpty) return;
    final isPro = ref.read(quotaProvider).isPro;
    if (isPro) return;

    final adMob = ref.read(adMobServiceProvider);
    if (!adMob.isInitialized) await adMob.init();
    if (!mounted ||
        !adMob.isInitialized ||
        ref.read(quotaProvider).isPro ||
        _bannerAd != null) {
      return;
    }

    final width = MediaQuery.sizeOf(context).width.truncate();
    final bannerSize = await adMob.resolveBannerSize(width);
    if (!mounted || ref.read(quotaProvider).isPro || _bannerAd != null) return;

    late final BannerAd banner;
    banner = adMob.createBannerAd(
      size: bannerSize,
      onAdLoaded: () {
        if (mounted && identical(_bannerAd, banner)) {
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
        if (mounted && identical(_bannerAd, banner)) {
          setState(() {
            _bannerAd = null;
            _isLoaded = false;
            _loadFailed = true;
          });
          if (_retryCount < _maxRetries && !ref.read(quotaProvider).isPro) {
            _retryCount++;
            final delaySec = 15 * _retryCount;
            _retryTimer?.cancel();
            _retryTimer = Timer(Duration(seconds: delaySec), () {
              if (mounted && !ref.read(quotaProvider).isPro && _bannerAd == null) {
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
  }

  @override
  void dispose() {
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
    if (isPro || _loadFailed || !_isLoaded || _bannerAd == null) {
      return const SizedBox
          .shrink(); // Policy requirement: No blank whitespace on no-fill
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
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
          SizedBox(
            width: _bannerAd!.size.width.toDouble(),
            height: _bannerAd!.size.height.toDouble(),
            child: AdWidget(ad: _bannerAd!),
          ),
        ],
      ),
    );
  }
}
