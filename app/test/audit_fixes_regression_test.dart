import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibekit_ai/core/network/api_client.dart';
import 'package:vibekit_ai/core/providers/app_providers.dart';
import 'package:vibekit_ai/core/storage/preferences_service.dart';
import 'package:vibekit_ai/core/services/voice_profile_service.dart';
import 'package:vibekit_ai/features/card_maker/card_canvas.dart';
import 'package:vibekit_ai/features/card_maker/card_templates.dart';
import 'package:vibekit_ai/models/generation_models.dart';
import 'package:vibekit_ai/models/quota_model.dart';
import 'package:vibekit_ai/models/voice_profile.dart';
import 'package:vibekit_ai/core/widgets/result_card.dart';

void main() {
  test('Caption/Bio/VibeCheck fromJson preserve is_offline_fallback', () {
    final cap = CaptionResponse.fromJson({
      'captions': ['c1'],
      'credits_remaining': 2,
      'is_offline_fallback': true,
    });
    final bio = BioResponse.fromJson({
      'bios': ['b1'],
      'credits_remaining': 2,
      'is_offline_fallback': true,
    });
    final vibe = VibeCheckResponse.fromJson({
      'score': 80,
      'title': 'Solid',
      'verdict': 'Nice',
      'rewrites': ['r1'],
      'credits_remaining': 2,
      'is_offline_fallback': true,
    });
    expect(cap.isOfflineFallback, isTrue);
    expect(bio.isOfflineFallback, isTrue);
    expect(vibe.isOfflineFallback, isTrue);
  });

  test('VoiceProfileService truncates without splitting emoji surrogate pairs',
      () {
    final input = 'A' * 9 + '😎😎😎'; // length 15 UTF-16 code units
    final out = VoiceProfileService.applyToInputPrompt(
      input,
      profile: const VoiceProfile(enabled: false),
      maxLength: 10,
    );
    expect(out.length, lessThanOrEqualTo(10));
    expect(out, 'A' * 9);
  });

  test('QuotaNotifier.syncCredits does not invent Pro credits from bonus pool',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.create();
    final apiClient = ApiClient(prefs: prefs, baseUrl: 'https://example.test');
    final notifier = QuotaNotifier(apiClient, prefs);
    notifier.updateLocally(const QuotaModel(
      freeCreditsRemaining: 3,
      rewardedCreditsRemaining: 5,
      totalCreditsRemaining: 8,
      isPro: true,
      proCreditsRemaining: 1,
      rewardedAdsWatchedToday: 0,
      maxRewardedAdsPerDay: 2,
      resetAtUtc: '2026-12-27T00:00:00.000Z',
    ));
    // Backend exhausted last Pro credit and returned rewarded_credits_remaining (5)
    notifier.syncCredits(5);
    expect(notifier.state.proCreditsRemaining, 0);
    apiClient.close();
  });

  testWidgets('ResultCard copy does not increment review generation counter',
      (tester) async {
    SharedPreferences.setMockInitialValues({'vibekit_total_successful_gens': 1});
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: ResultCard(
              content: 'Sounds good to me',
              category: 'reply',
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Copy'));
    await tester.pump(const Duration(seconds: 3));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('vibekit_total_successful_gens'), 1);
  });

  testWidgets('CardCanvas handles emoji author and whitespace meme setup',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CardCanvas(
            repaintKey: GlobalKey(),
            text: 'Hello',
            author: '😎 Cool',
            template: CardTemplates.all.first,
            aspectRatio: 1.0,
            textAlign: TextAlign.center,
            fontSize: 18,
            showWatermark: false,
            style: CardStyle.socialPost,
          ),
        ),
      ),
    );
    expect(find.text('😎'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CardCanvas(
            repaintKey: GlobalKey(),
            text: 'Hello',
            author: '   ',
            template: CardTemplates.all.first,
            aspectRatio: 1.0,
            textAlign: TextAlign.center,
            fontSize: 18,
            showWatermark: false,
            style: CardStyle.memeImpact,
          ),
        ),
      ),
    );
    expect(find.text('POV: JUST ONE MORE DRAFT'), findsOneWidget);
  });

  test('QuotaNotifier.syncCredits handles stale Pro balance using explicit server split',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.create();
    final apiClient = ApiClient(prefs: prefs, baseUrl: 'https://example.test');
    final notifier = QuotaNotifier(apiClient, prefs);
    notifier.updateLocally(const QuotaModel(
      freeCreditsRemaining: 0,
      rewardedCreditsRemaining: 3,
      totalCreditsRemaining: 3,
      isPro: true,
      proCreditsRemaining: 5, // stale local Pro balance
      rewardedAdsWatchedToday: 1,
      maxRewardedAdsPerDay: 2,
      resetAtUtc: '2026-12-28T00:00:00.000Z',
    ));

    final parsed = ReplyResponse.fromJson({
      'suggestions': ['ok'],
      'tone': 'Witty',
      'language': 'English',
      'credits_remaining': 2,
      'is_pro': true,
      'pro_credits_remaining': 0,
      'total_credits_remaining': 2,
    });
    notifier.syncCredits(
      parsed.creditsRemaining,
      isPro: parsed.isPro,
      proCreditsRemaining: parsed.proCreditsRemaining,
      totalCreditsRemaining: parsed.totalCreditsRemaining,
    );
    expect(notifier.state.proCreditsRemaining, 0);
    expect(notifier.state.rewardedCreditsRemaining, 2);
    expect(notifier.state.totalCreditsRemaining, 2);
    expect(prefs.getCachedProCredits(), 0);
    expect(prefs.getCachedRewardedCredits(), 2);
    apiClient.close();
  });

  test('QuotaNotifier.grantRewardCredit verifies earned receipt even after refresh hits daily cap',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.create();
    final mockClient = MockClient((req) async {
      if (req.url.path == '/v1/ads/verify-reward') {
        return http.Response(
          jsonEncode({
            'verified': true,
            'credits_added': 3,
            'credits_remaining': 6,
            'free_credits_remaining': 3,
            'rewarded_credits_remaining': 3,
            'rewarded_ads_watched_today': 2,
            'max_rewarded_ads_per_day': 2,
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response(
        jsonEncode({
          'free_credits_remaining': 0,
          'rewarded_credits_remaining': 0,
          'total_credits_remaining': 0,
          'is_pro': false,
          'pro_credits_remaining': 0,
          'rewarded_ads_watched_today': 2,
          'max_rewarded_ads_per_day': 2,
          'reset_at_utc': '2026-12-29T00:00:00.000Z',
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final apiClient = ApiClient(
      client: mockClient,
      prefs: prefs,
      baseUrl: 'https://example.test',
    );
    final notifier = QuotaNotifier(apiClient, prefs);
    notifier.updateLocally(const QuotaModel(
      freeCreditsRemaining: 0,
      rewardedCreditsRemaining: 0,
      totalCreditsRemaining: 0,
      isPro: false,
      proCreditsRemaining: 0,
      rewardedAdsWatchedToday: 2,
      maxRewardedAdsPerDay: 2,
      resetAtUtc: '2026-12-29T00:00:00.000Z',
    ));

    final ok = await notifier.grantRewardCredit(
      nonce: 'nonce_123',
      rewardId: 'rew_123',
    );
    expect(ok, isTrue);
    expect(notifier.state.freeCreditsRemaining, 3);
    expect(notifier.state.rewardedCreditsRemaining, 3);
    expect(notifier.state.totalCreditsRemaining, 6);
    expect(prefs.getCachedRewardedCredits(), 3);
    expect(prefs.getCachedCredits(), 6);
    apiClient.close();
  });
}
