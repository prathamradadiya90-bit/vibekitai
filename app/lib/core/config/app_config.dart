import 'package:flutter/foundation.dart';

/// Central application configuration.
/// Provides default development and production endpoints,
/// product IDs for Google Play Billing, and official AdMob test unit IDs.
class AppConfig {
  AppConfig._();

  static const String appName = 'ReplyVibe AI';
  static const String appTagline =
      'Create your next reply, caption and shareable card.';
  static const String appVersion = '1.0.5+6';

  static bool get isDev => kDebugMode;

  // Production Backend API URL deployed on Vercel Edge
  static String get defaultApiUrl {
    const fromEnv = String.fromEnvironment('API_URL');
    if (fromEnv.isNotEmpty) return fromEnv;
    return 'https://replyvibe-api.vercel.app';
  }

  // Play Billing Product IDs
  static const String proWeeklyId = 'vibekit_pro_weekly';
  static const String proMonthlyId = 'vibekit_pro_monthly';
  static const String proYearlyId = 'vibekit_pro_yearly';
  static const String proLifetimeId = 'vibekit_pro_lifetime';
  static const String creditPack50Id = 'vibekit_credits_50';

  // AdMob Official Google Test IDs (Safe for test & verification)
  static const String testBannerAdUnitId =
      'ca-app-pub-3940256099942544/6300978111';
  static const String testRewardedAdUnitId =
      'ca-app-pub-3940256099942544/5224354917';
  static const String testInterstitialAdUnitId =
      'ca-app-pub-3940256099942544/1033173712';

  // Enforce Google Official Test Ads across all build modes (live publisher IDs removed).
  static const bool forceTestAdsOnly = true;

  // Production unit aliases intentionally mapped to official test IDs while test-only mode is active.
  static const String prodBannerAdUnitId = testBannerAdUnitId;
  static const String prodRewardedAdUnitId = testRewardedAdUnitId;
  static const String prodInterstitialAdUnitId = testInterstitialAdUnitId;

  // Active AdMob Unit IDs (always resolves to official Google Test Ad IDs).
  static String get bannerAdUnitId => testBannerAdUnitId;

  static String get rewardedAdUnitId => testRewardedAdUnitId;

  static String get interstitialAdUnitId => testInterstitialAdUnitId;

  /// Logs test-ads-only mode status and warns if any custom --dart-define ad IDs are ignored.
  static void validateAdEnvironment() {
    const hasCustomDefine =
        String.fromEnvironment('ADMOB_BANNER_ID') != '' ||
        String.fromEnvironment('ADMOB_REWARDED_ID') != '' ||
        String.fromEnvironment('ADMOB_INTERSTITIAL_ID') != '';

    if (hasCustomDefine) {
      debugPrint(
        '[AdMob Test Mode] Custom --dart-define ADMOB_* ad unit IDs ignored; '
        'serving Google Official Test Ads only.',
      );
    } else {
      debugPrint(
        '[AdMob Test Mode] Serving Google Official Test Ads across all build modes.',
      );
    }
  }

  static const String androidPackageId = 'com.vibekit.vibekit_ai';

  // Feature limits
  static const int maxInputCharacters = 500;
  static const int defaultDailyCredits = 3;
  static const int rewardedAdCreditBonus = 3;
  static const int maxDailyRewardedAds = 2;
  static const int monthlyProCreditAllowance = 200;

  // Deep Link for Google Play Subscriptions management
  static const String playSubscriptionsUrl =
      'https://play.google.com/store/account/subscriptions?package=$androidPackageId';
}
