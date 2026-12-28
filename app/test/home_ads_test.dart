import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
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
import 'package:vibekit_ai/core/widgets/adaptive_banner_widget.dart';
import 'package:vibekit_ai/features/home/home_screen.dart';

class _NoFill extends Fake implements LoadAdError {}

class _Banner extends Fake implements BannerAd {
  _Banner(this.fail);
  final VoidCallback fail;

  @override
  Future<void> load() async => fail();

  @override
  Future<void> dispose() async {}
}

class _Ads extends AdMobService {
  _Ads(this.events);
  final List<String> events;
  late final ready = Completer<void>();
  int bannerRequests = 0;
  late Map<String, dynamic> metadata;
  late VoidCallback earn;
  late VoidCallback close;
  bool fail = false;

  @override
  Future<void> init() => ready.future;

  @override
  bool get isInitialized => ready.isCompleted;

  @override
  Future<AdSize> resolveBannerSize(int width) async => AdSize.banner;

  @override
  BannerAd createBannerAd({
    AdSize size = AdSize.banner,
    required Function() onAdLoaded,
    Function(LoadAdError)? onAdFailed,
  }) {
    bannerRequests++;
    return _Banner(() => onAdFailed!(_NoFill()));
  }

  @override
  Future<bool> showRewardedAd({
    String? userId,
    String? customData,
    required Function(RewardItem) onRewardEarned,
    VoidCallback? onAdClosed,
    VoidCallback? onAdFailed,
  }) async {
    events.add('show');
    metadata = jsonDecode(customData!) as Map<String, dynamic>;
    expect(userId, 'test-installation');
    if (fail) {
      onAdFailed?.call();
      return false;
    }
    earn = () => onRewardEarned(RewardItem(1, 'test'));
    close = onAdClosed!;
    return true;
  }
}

void main() {
  final events = <String>[];
  late _Ads ads;
  late PreferencesService prefs;
  late Map<String, dynamic> verification;
  http.Response? nonceResponse;

  setUp(() async {
    events.clear();
    nonceResponse = null;
    ads = _Ads(events);
    SharedPreferences.setMockInitialValues(
        {'app_instance_id': 'test-installation'});
    prefs = await PreferencesService.create();
  });

  Future<void> showHome(WidgetTester tester, {bool simulateWeb = false}) async {
    final client = ApiClient(
        prefs: prefs,
        client: MockClient((request) async {
          switch (request.url.path) {
            case ApiEndpoints.usage:
              return http.Response(
                  '{"credits_remaining":0,"free_credits_remaining":0}', 200);
            case ApiEndpoints.requestAdNonce:
              events.add('nonce');
              return nonceResponse ??
                  http.Response('{"nonce":"test-nonce","accepts_test_rewards":true}', 200);
            case ApiEndpoints.verifyReward:
              events.add('verify');
              verification = jsonDecode(request.body) as Map<String, dynamic>;
              return http.Response(
                  '{"verified":true,"credits_remaining":3,"rewarded_ads_watched_today":1}',
                  200);
            default:
              return http.Response('{}', 200);
          }
        }));
    addTearDown(client.close);
    await tester.binding.setSurfaceSize(const Size(480, 960));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        preferencesServiceProvider.overrideWithValue(prefs),
        localDatabaseProvider.overrideWithValue(LocalDatabase(prefs: prefs)),
        apiClientProvider.overrideWithValue(client),
        adMobServiceProvider
            .overrideWithValue(simulateWeb ? AdMobService() : ads),
      ],
      child: const MaterialApp(home: HomeScreen(initialPrompt: 'Hello')),
    ));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(AdaptiveBannerWidget)).height, 0);
  }

  Future<void> watch(WidgetTester tester) async {
    await tester.tap(find.text('Suggest replies'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Watch ad for +3 credits'));
    await tester.pumpAndSettle();
  }

  testWidgets('Home waits for delayed initialization and collapses on no-fill',
      (tester) async {
    await showHome(tester);
    await tester.pump(const Duration(seconds: 7));
    expect(ads.bannerRequests, 0);
    ads.ready.complete();
    await tester.pumpAndSettle();
    expect(ads.bannerRequests, 1);
    expect(tester.getSize(find.byType(AdaptiveBannerWidget)).height, 0);
  }, skip: kIsWeb);

  testWidgets(
      'only an earned reward verifies the same nonce and reward ID once',
      (tester) async {
    await showHome(tester);
    await watch(tester);
    expect(events, ['nonce', 'show']);
    expect(ads.metadata['userId'], 'test-installation');
    expect(ads.metadata['nonce'], 'test-nonce');
    expect(ads.metadata['rewardId'], startsWith('rew_'));
    ads.earn();
    ads.earn();
    ads.close();
    await tester.pumpAndSettle();
    expect(events, ['nonce', 'show', 'verify']);
    expect(verification['reward_id'], ads.metadata['rewardId']);
    expect(verification['nonce'], 'test-nonce');
    expect(prefs.getCachedCredits(), 3);
    expect(find.text('+3 credits added'), findsOneWidget);
  });

  testWidgets('does not show an ad when the reward server is unavailable',
      (tester) async {
    nonceResponse = http.Response(
        '{"error":{"code":"REWARD_STORAGE_UNAVAILABLE","message":"Ad rewards are temporarily unavailable."}}',
        503);
    await showHome(tester);
    await watch(tester);
    expect(events, ['nonce']);
    expect(find.text('Ad rewards are temporarily unavailable.'), findsOneWidget);
    expect(prefs.getCachedCredits(), 0);
  });

  testWidgets(
      'early dismissal and failure allow retries without granting credits',
      (tester) async {
    await showHome(tester);
    await watch(tester);
    ads.close();
    await tester.pumpAndSettle();
    ads.fail = true;
    await watch(tester);
    expect(events, ['nonce', 'show', 'nonce', 'show']);
    expect(prefs.getCachedCredits(), 0);
    expect(find.textContaining('Ad is loading'), findsOneWidget);
  });

  testWidgets('debug web simulates the earned callback and uses verification',
      (tester) async {
    await showHome(tester, simulateWeb: true);
    await watch(tester);
    await tester.pump(const Duration(milliseconds: 650));
    await tester.pumpAndSettle();
    expect(events, ['nonce', 'verify']);
    expect(prefs.getCachedCredits(), 3);
    expect(find.text('+3 credits added'), findsOneWidget);
  }, skip: !kIsWeb);
}
