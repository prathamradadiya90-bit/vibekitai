import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibekit_ai/core/network/api_client.dart';
import 'package:vibekit_ai/core/network/api_exception.dart';
import 'package:vibekit_ai/core/providers/app_providers.dart';
import 'package:vibekit_ai/core/services/voice_profile_service.dart';
import 'package:vibekit_ai/core/storage/preferences_service.dart';
import 'package:vibekit_ai/core/widgets/quota_badge.dart';
import 'package:vibekit_ai/models/generation_models.dart';
import 'package:vibekit_ai/models/quota_model.dart';
import 'package:vibekit_ai/models/voice_profile.dart';

void main() {
  test('ApiException.isQuotaExceeded excludes DAILY_REWARD_LIMIT_REACHED', () {
    const rewardCap = ApiException(
      code: 'DAILY_REWARD_LIMIT_REACHED',
      message: 'Daily rewarded ads limit reached.',
      statusCode: 429,
    );
    const rateLimit = ApiException(
      code: 'RATE_LIMIT_EXCEEDED',
      message: 'Too many requests.',
      statusCode: 429,
    );
    const quota = ApiException(
      code: 'QUOTA_EXCEEDED',
      message: 'Out of credits.',
      statusCode: 429,
    );
    expect(rewardCap.isQuotaExceeded, isFalse);
    expect(rateLimit.isQuotaExceeded, isFalse);
    expect(quota.isQuotaExceeded, isTrue);
  });

  test('HIGH-02: VoiceProfileService.format*Response preserve quota split fields', () {
    const profile = VoiceProfile(enabled: true, casing: VoiceCasing.lowercase);

    final reply = VoiceProfileService.formatReplyResponse(
      const ReplyResponse(
        suggestions: ['Hey There'],
        tone: 'Witty',
        language: 'English',
        creditsRemaining: 5,
        isPro: true,
        proCreditsRemaining: 2,
        totalCreditsRemaining: 5,
      ),
      profile,
    );
    expect(reply.suggestions.first, 'hey there');
    expect(reply.isPro, isTrue);
    expect(reply.proCreditsRemaining, 2);
    expect(reply.totalCreditsRemaining, 5);

    final caption = VoiceProfileService.formatCaptionResponse(
      const CaptionResponse(
        captions: ['Nice Shot'],
        hooks: [],
        callToActions: [],
        hashtags: [],
        creditsRemaining: 6,
        isPro: true,
        proCreditsRemaining: 3,
        totalCreditsRemaining: 6,
      ),
      profile,
    );
    expect(caption.captions.first, 'nice shot');
    expect(caption.isPro, isTrue);
    expect(caption.proCreditsRemaining, 3);
    expect(caption.totalCreditsRemaining, 6);

    final bio = VoiceProfileService.formatBioResponse(
      const BioResponse(
        bios: ['Builder Mode'],
        usernames: [],
        creditsRemaining: 4,
        isPro: true,
        proCreditsRemaining: 1,
        totalCreditsRemaining: 4,
      ),
      profile,
    );
    expect(bio.bios.first, 'builder mode');
    expect(bio.isPro, isTrue);
    expect(bio.proCreditsRemaining, 1);
    expect(bio.totalCreditsRemaining, 4);

    final vibe = VoiceProfileService.formatVibeCheckResponse(
      const VibeCheckResponse(
        score: 88,
        title: 'Strong',
        verdict: 'Keep it crisp.',
        tags: [],
        rewrites: ['Sounds Great!'],
        creditsRemaining: 7,
        isPro: true,
        proCreditsRemaining: 4,
        totalCreditsRemaining: 7,
      ),
      profile,
    );
    expect(vibe.rewrites.first, 'sounds great!');
    expect(vibe.isPro, isTrue);
    expect(vibe.proCreditsRemaining, 4);
    expect(vibe.totalCreditsRemaining, 7);
  });

  test('MED-05: VoiceProfile truncates personaNote without splitting UTF-16 surrogates', () {
    const limit = VoiceProfile.maxPersonaLength;
    final raw = '${'A' * (limit - 1)}🚀✨';
    final fromMap = VoiceProfile.fromMap({
      'enabled': true,
      'persona_note': raw,
    });
    expect(fromMap.personaNote.length, lessThanOrEqualTo(limit));
    expect(fromMap.personaNote, 'A' * (limit - 1));

    final copied = const VoiceProfile().copyWith(personaNote: raw);
    expect(copied.personaNote.length, lessThanOrEqualTo(limit));
    expect(copied.personaNote, 'A' * (limit - 1));
  });

  testWidgets('MED-07: QuotaBadge displays Pro bonus credits and navigates to /paywall on tap',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.create();
    final mockClient = MockClient(
      (_) async => http.Response('{"error":{"code":"NOT_FOUND","message":"stub"}}', 404),
    );
    final apiClient = ApiClient(
      prefs: prefs,
      baseUrl: 'https://example.test',
      client: mockClient,
    );
    addTearDown(apiClient.close);

    final notifier = QuotaNotifier(apiClient, prefs);
    notifier.updateLocally(
      const QuotaModel(
        freeCreditsRemaining: 0,
        rewardedCreditsRemaining: 3,
        totalCreditsRemaining: 15,
        isPro: true,
        proCreditsRemaining: 12,
        rewardedAdsWatchedToday: 1,
        maxRewardedAdsPerDay: 2,
        resetAtUtc: '2026-12-31T00:00:00.000Z',
      ),
    );

    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => const Scaffold(body: Center(child: QuotaBadge())),
        ),
        GoRoute(
          path: '/paywall',
          builder: (_, __) => const Scaffold(body: Text('Paywall Screen')),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          quotaProvider.overrideWith((ref) => notifier),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pro · 12 (+3)'), findsOneWidget);

    await tester.tap(find.text('Pro · 12 (+3)'));
    await tester.pumpAndSettle();

    expect(find.text('Paywall Screen'), findsOneWidget);

    // Exhausted Pro credits with bonus credits still available
    notifier.updateLocally(
      const QuotaModel(
        freeCreditsRemaining: 0,
        rewardedCreditsRemaining: 3,
        totalCreditsRemaining: 3,
        isPro: true,
        proCreditsRemaining: 0,
        rewardedAdsWatchedToday: 1,
        maxRewardedAdsPerDay: 2,
        resetAtUtc: '2026-12-31T00:00:00.000Z',
      ),
    );
    router.go('/');
    await tester.pumpAndSettle();
    expect(find.text('Pro · 3 bonus'), findsOneWidget);
  });
}
