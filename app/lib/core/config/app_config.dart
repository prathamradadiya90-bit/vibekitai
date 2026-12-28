import 'package:flutter/foundation.dart';

/// Central application configuration.
/// Provides default development and production endpoints,
/// product IDs for Google Play Billing, and official AdMob test unit IDs.
class AppConfig {
  AppConfig._();

  static const String appName = 'ReplyVibe AI';
  static const String appTagline =
      'Create your next reply, caption and shareable card.';
  static const String appVersion = '1.1.2+13';

  static bool get isDev => !kReleaseMode;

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

  // Set to true to force Google Official Test Ads even in release builds.
  static const bool forceTestAdsOnly = false;

  // Production AdMob Ad Unit IDs (active in release builds only).
  static const String prodBannerAdUnitId =
      'ca-app-pub-2168884661772447/4597141855';
  static const String prodRewardedAdUnitId =
      'ca-app-pub-2168884661772447/2240084590';
  static const String prodInterstitialAdUnitId =
      'ca-app-pub-2168884661772447/5718651834';

  // Active AdMob Unit IDs (test IDs in debug/profile/test mode, live IDs in release).
  static String get bannerAdUnitId {
    if (!kReleaseMode || forceTestAdsOnly) return testBannerAdUnitId;
    const fromEnv = String.fromEnvironment('ADMOB_BANNER_ID');
    return fromEnv.isNotEmpty ? fromEnv : prodBannerAdUnitId;
  }

  static String get rewardedAdUnitId {
    if (!kReleaseMode || forceTestAdsOnly) return testRewardedAdUnitId;
    const fromEnv = String.fromEnvironment('ADMOB_REWARDED_ID');
    return fromEnv.isNotEmpty ? fromEnv : prodRewardedAdUnitId;
  }

  static String get interstitialAdUnitId {
    if (!kReleaseMode || forceTestAdsOnly) return testInterstitialAdUnitId;
    const fromEnv = String.fromEnvironment('ADMOB_INTERSTITIAL_ID');
    return fromEnv.isNotEmpty ? fromEnv : prodInterstitialAdUnitId;
  }

  /// Logs active AdMob mode (test ads in debug/profile, live ads in release).
  static void validateAdEnvironment() {
    if (!kReleaseMode || forceTestAdsOnly) {
      debugPrint(
        '[AdMob Test Mode] Serving Google Official Test Ads.',
      );
    } else {
      debugPrint(
        '[AdMob Live Mode] Serving production AdMob ad units.',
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
