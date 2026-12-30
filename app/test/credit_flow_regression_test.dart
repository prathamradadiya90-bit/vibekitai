import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibekit_ai/core/network/api_client.dart';
import 'package:vibekit_ai/core/network/api_endpoints.dart';
import 'package:vibekit_ai/core/providers/app_providers.dart';
import 'package:vibekit_ai/core/services/admob_service.dart';
import 'package:vibekit_ai/core/storage/local_database.dart';
import 'package:vibekit_ai/core/storage/preferences_service.dart';
import 'package:vibekit_ai/core/widgets/quota_badge.dart';
import 'package:vibekit_ai/features/home/home_screen.dart';
import 'package:vibekit_ai/models/generation_models.dart';
import 'package:vibekit_ai/models/quota_model.dart';

class _RaceAds extends AdMobService {
  late VoidCallback earn;
  late VoidCallback close;
  bool fail = false;

  @override
  Future<void> init() async {}

  @override
  bool get isInitialized => true;

  @override
  Future<AdSize> resolveBannerSize(int width) async => AdSize.banner;

  @override
  Future<bool> showRewardedAd({
    String? userId,
    String? customData,
    required Function(RewardItem) onRewardEarned,
    VoidCallback? onAdClosed,
    VoidCallback? onAdFailed,
  }) async {
    if (fail) {
      onAdFailed?.call();
      return false;
    }
    earn = () => onRewardEarned(RewardItem(3, 'credits'));
    close = onAdClosed!;
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
      'syncCredits does not invent rewarded credits when server balance increases while local free > 0',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.create();
    int usageCalls = 0;
    final client = ApiClient(
      prefs: prefs,
      baseUrl: 'https://example.test',
      client: MockClient((req) async {
        if (req.url.path == ApiEndpoints.usage) {
          usageCalls++;
          return http.Response(
            jsonEncode({
              'free_credits_remaining': 2,
              'rewarded_credits_remaining': 0,
              'total_credits_remaining': 2,
              'is_pro': false,
              'pro_credits_remaining': 0,
              'rewarded_ads_watched_today': 0,
              'max_rewarded_ads_per_day': 2,
              'reset_at_utc': '2026-12-30T00:00:00.000Z',
            }),
            200,
          );
        }
        return http.Response('{}', 200);
      }),
    );
    addTearDown(client.close);

    final notifier = QuotaNotifier(client, prefs);
    notifier.updateLocally(const QuotaModel(
      freeCreditsRemaining: 1,
      rewardedCreditsRemaining: 0,
      totalCreditsRemaining: 1,
      isPro: false,
      proCreditsRemaining: 0,
      rewardedAdsWatchedToday: 0,
      maxRewardedAdsPerDay: 2,
      resetAtUtc: '2026-12-29T00:00:00.000Z',
    ));

    final beforeCalls = usageCalls;
    notifier.syncCredits(2);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(usageCalls, greaterThan(beforeCalls));
    expect(notifier.state.freeCreditsRemaining, 2);
    expect(notifier.state.rewardedCreditsRemaining, 0);
    expect(prefs.getCachedRewardedCredits(), 0);
  });

  test('ApiClient.generateReply persists rewarded_credits_remaining from server',
      () async {
    SharedPreferences.setMockInitialValues({
      'cached_credits': 3,
      'cached_rewarded_credits': 3,
      'cached_is_pro': false,
    });
    final prefs = await PreferencesService.create();
    final client = ApiClient(
      prefs: prefs,
      baseUrl: 'https://example.test',
      client: MockClient((req) async {
        if (req.url.path == ApiEndpoints.generateReply) {
          return http.Response(
            jsonEncode({
              'suggestions': ['a', 'b', 'c'],
              'tone': 'Witty',
              'language': 'English',
              'credits_remaining': 2,
              'is_pro': false,
              'pro_credits_remaining': 0,
              'free_credits_remaining': 0,
              'rewarded_credits_remaining': 2,
              'total_credits_remaining': 2,
            }),
            200,
          );
        }
        return http.Response('{}', 200);
      }),
    );
    addTearDown(client.close);

    await client.generateReply(
      const ReplyRequest(message: 'Hi', tone: 'Witty', language: 'English'),
    );

    expect(prefs.getCachedCredits(), 2);
    expect(prefs.getCachedRewardedCredits(), 2);
  });

  testWidgets('QuotaBadge includes bonus credits when Pro monthly credits are 0',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.create();
    final client = ApiClient(
      prefs: prefs,
      baseUrl: 'https://example.test',
      client: MockClient((_) async => http.Response('{}', 500)),
    );
    addTearDown(client.close);

    final notifier = QuotaNotifier(client, prefs)
      ..updateLocally(const QuotaModel(
        freeCreditsRemaining: 0,
        rewardedCreditsRemaining: 4,
        totalCreditsRemaining: 4,
        isPro: true,
        proCreditsRemaining: 0,
        rewardedAdsWatchedToday: 1,
        maxRewardedAdsPerDay: 2,
        resetAtUtc: '2026-12-30T00:00:00.000Z',
      ));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesServiceProvider.overrideWithValue(prefs),
          apiClientProvider.overrideWithValue(client),
          quotaProvider.overrideWith((_) => notifier),
        ],
        child: const MaterialApp(home: Scaffold(body: QuotaBadge())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pro · 4 bonus'), findsOneWidget);
  });

  testWidgets(
      'HomeScreen still verifies reward when onAdClosed fires before onRewardEarned',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'app_instance_id': 'race-test-user',
      'cached_credits': 0,
      'cached_rewarded_credits': 0,
    });
    final prefs = await PreferencesService.create();
    final ads = _RaceAds();
    int verifyCalls = 0;

    final client = ApiClient(
      prefs: prefs,
      baseUrl: 'https://example.test',
      client: MockClient((req) async {
        if (req.url.path == ApiEndpoints.usage) {
          return http.Response(
            jsonEncode({
              'free_credits_remaining': 0,
              'rewarded_credits_remaining': 0,
              'total_credits_remaining': 0,
              'is_pro': false,
              'pro_credits_remaining': 0,
              'rewarded_ads_watched_today': 0,
              'max_rewarded_ads_per_day': 2,
              'reset_at_utc': '2026-12-30T00:00:00.000Z',
            }),
            200,
          );
        }
        if (req.url.path == ApiEndpoints.requestAdNonce) {
          return http.Response('{"nonce":"nonce_race_1"}', 200);
        }
        if (req.url.path == ApiEndpoints.verifyReward) {
          verifyCalls++;
          return http.Response(
            jsonEncode({
              'verified': true,
              'credits_added': 3,
              'credits_remaining': 3,
              'free_credits_remaining': 0,
              'rewarded_credits_remaining': 3,
              'rewarded_ads_watched_today': 1,
              'max_rewarded_ads_per_day': 2,
            }),
            200,
          );
        }
        return http.Response('{}', 200);
      }),
    );
    addTearDown(client.close);

    await tester.binding.setSurfaceSize(const Size(480, 960));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesServiceProvider.overrideWithValue(prefs),
          localDatabaseProvider.overrideWithValue(LocalDatabase(prefs: prefs)),
          apiClientProvider.overrideWithValue(client),
          adMobServiceProvider.overrideWithValue(ads),
        ],
        child: const MaterialApp(home: HomeScreen(initialPrompt: 'Hello')),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Free +3 credits'));
    await tester.pumpAndSettle();

    // Simulate Android AdMob firing dismiss immediately before reward callback
    ads.close();
    ads.earn();
    await tester.pumpAndSettle();

    expect(verifyCalls, 1);
    expect(prefs.getCachedCredits(), 3);
    expect(find.text('+3 credits added'), findsOneWidget);
  });

  test(
      'syncCredits uses authoritative free/rewarded split for exhausted Pro user consuming bonus credit',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.create();
    final client = ApiClient(
      prefs: prefs,
      baseUrl: 'https://example.test',
      client: MockClient((_) async => http.Response('{}', 200)),
    );
    addTearDown(client.close);

    final notifier = QuotaNotifier(client, prefs);
    notifier.updateLocally(const QuotaModel(
      freeCreditsRemaining: 3,
      rewardedCreditsRemaining: 5,
      totalCreditsRemaining: 8,
      isPro: true,
      proCreditsRemaining: 0,
      rewardedAdsWatchedToday: 1,
      maxRewardedAdsPerDay: 2,
      resetAtUtc: '2026-12-30T00:00:00.000Z',
    ));

    final parsed = ReplyResponse.fromJson({
      'suggestions': ['nice'],
      'tone': 'Witty',
      'language': 'English',
      'credits_remaining': 4,
      'is_pro': true,
      'pro_credits_remaining': 0,
      'free_credits_remaining': 3,
      'rewarded_credits_remaining': 4,
      'total_credits_remaining': 7,
    });

    notifier.syncCredits(
      parsed.creditsRemaining,
      isPro: parsed.isPro,
      proCreditsRemaining: parsed.proCreditsRemaining,
      freeCreditsRemaining: parsed.freeCreditsRemaining,
      rewardedCreditsRemaining: parsed.rewardedCreditsRemaining,
      totalCreditsRemaining: parsed.totalCreditsRemaining,
    );

    expect(notifier.state.proCreditsRemaining, 0);
    expect(notifier.state.freeCreditsRemaining, 3);
    expect(notifier.state.rewardedCreditsRemaining, 4);
    expect(notifier.state.totalCreditsRemaining, 7);
    expect(prefs.getCachedRewardedCredits(), 4);
    expect(prefs.getCachedCredits(), 7);
  });

  testWidgets(
      'HomeScreen ignores duplicate reward callbacks even after ad dismisses',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'app_instance_id': 'dedup-race-user',
      'cached_credits': 0,
      'cached_rewarded_credits': 0,
    });
    final prefs = await PreferencesService.create();
    final ads = _RaceAds();
    int verifyCalls = 0;

    final client = ApiClient(
      prefs: prefs,
      baseUrl: 'https://example.test',
      client: MockClient((req) async {
        if (req.url.path == ApiEndpoints.usage) {
          return http.Response(
            jsonEncode({
              'free_credits_remaining': 0,
              'rewarded_credits_remaining': 0,
              'total_credits_remaining': 0,
              'is_pro': false,
              'pro_credits_remaining': 0,
              'rewarded_ads_watched_today': 0,
              'max_rewarded_ads_per_day': 2,
              'reset_at_utc': '2026-12-30T00:00:00.000Z',
            }),
            200,
          );
        }
        if (req.url.path == ApiEndpoints.requestAdNonce) {
          return http.Response('{"nonce":"nonce_dedup_1"}', 200);
        }
        if (req.url.path == ApiEndpoints.verifyReward) {
          verifyCalls++;
          return http.Response(
            jsonEncode({
              'verified': true,
              'credits_added': 3,
              'credits_remaining': 3,
              'free_credits_remaining': 0,
              'rewarded_credits_remaining': 3,
              'rewarded_ads_watched_today': 1,
              'max_rewarded_ads_per_day': 2,
            }),
            200,
          );
        }
        return http.Response('{}', 200);
      }),
    );
    addTearDown(client.close);

    await tester.binding.setSurfaceSize(const Size(480, 960));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesServiceProvider.overrideWithValue(prefs),
          localDatabaseProvider.overrideWithValue(LocalDatabase(prefs: prefs)),
          apiClientProvider.overrideWithValue(client),
          adMobServiceProvider.overrideWithValue(ads),
        ],
        child: const MaterialApp(home: HomeScreen(initialPrompt: 'Hello')),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Free +3 credits'));
    await tester.pumpAndSettle();

    ads.close();
    ads.earn();
    ads.earn();
    await tester.pumpAndSettle();

    expect(verifyCalls, 1);
    expect(prefs.getCachedCredits(), 3);
  });

  test(
      'generateReply rethrows 409 IDEMPOTENCY_IN_PROGRESS instead of serving fake offline fallback',
      () async {
    SharedPreferences.setMockInitialValues({'cached_credits': 3});
    final prefs = await PreferencesService.create();
    final client = ApiClient(
      prefs: prefs,
      baseUrl: 'https://example.test',
      client: MockClient((req) async {
        return http.Response(
          jsonEncode({
            'error': {
              'code': 'IDEMPOTENCY_IN_PROGRESS',
              'message': 'Request already in progress.',
            }
          }),
          409,
        );
      }),
    );
    addTearDown(client.close);

    expect(
      () => client.generateReply(
        const ReplyRequest(message: 'Hi', tone: 'Witty', language: 'English'),
      ),
      throwsA(isA<Exception>()),
    );
  });

  test(
      'grantRewardCredit returns false on verified=true with credits_added=0 (already_processed)',
      () async {
    SharedPreferences.setMockInitialValues({'cached_credits': 0});
    final prefs = await PreferencesService.create();
    final client = ApiClient(
      prefs: prefs,
      baseUrl: 'https://example.test',
      client: MockClient((req) async {
        if (req.url.path == ApiEndpoints.verifyReward) {
          return http.Response(
            jsonEncode({
              'verified': true,
              'already_processed': true,
              'credits_added': 0,
              'credits_remaining': 3,
              'free_credits_remaining': 0,
              'rewarded_credits_remaining': 3,
              'rewarded_ads_watched_today': 1,
            }),
            200,
          );
        }
        return http.Response('{}', 200);
      }),
    );
    addTearDown(client.close);

    final notifier = QuotaNotifier(client, prefs);
    final added = await notifier.grantRewardCredit(nonce: 'nonce_old_1');
    expect(added, isFalse);
    expect(notifier.state.totalCreditsRemaining, 3);
    expect(notifier.state.rewardedCreditsRemaining, 3);
  });

  test('setPro(false) clears stale proCreditsRemaining immediately', () async {
    SharedPreferences.setMockInitialValues({
      'cached_is_pro': true,
      'cached_pro_credits': 150,
    });
    final prefs = await PreferencesService.create();
    final client = ApiClient(
      prefs: prefs,
      baseUrl: 'https://example.test',
      client: MockClient((_) async => http.Response('{}', 500)),
    );
    addTearDown(client.close);

    final notifier = QuotaNotifier(client, prefs);
    expect(notifier.state.isPro, isTrue);
    expect(notifier.state.proCreditsRemaining, 150);

    notifier.setPro(false);
    expect(notifier.state.isPro, isFalse);
    expect(notifier.state.proCreditsRemaining, 0);
    expect(prefs.getCachedProCredits(), 0);
  });
}
