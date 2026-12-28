import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibekit_ai/core/network/api_client.dart';
import 'package:vibekit_ai/core/providers/app_providers.dart';
import 'package:vibekit_ai/core/services/admob_service.dart';
import 'package:vibekit_ai/core/storage/local_database.dart';
import 'package:vibekit_ai/core/storage/preferences_service.dart';
import 'package:vibekit_ai/core/widgets/language_picker.dart';
import 'package:vibekit_ai/features/onboarding/onboarding_screen.dart';
import 'package:vibekit_ai/features/paywall/paywall_screen.dart';
import 'package:vibekit_ai/features/referrals/presentation/referral_modal.dart';
import 'package:vibekit_ai/features/studio/studio_screen.dart';
import 'package:vibekit_ai/models/generation_models.dart';
import 'package:vibekit_ai/models/history_item.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Product Upgrade & Integrity Regression Suite', () {
    test(
        'OfflineFallback on 500 error marks isOfflineFallback=true and charges zero credits',
        () async {
      SharedPreferences.setMockInitialValues({
        'cached_credits': 3,
        'cached_is_pro': false,
      });
      final prefs = await PreferencesService.create();
      final mockHttp =
          MockClient((_) async => http.Response('{"error":"upstream"}', 500));
      final client = ApiClient(
          client: mockHttp, prefs: prefs, baseUrl: 'https://example.test');

      final res = await client.generateReply(
        const ReplyRequest(message: 'hey', tone: 'Funny', language: 'English'),
      );

      expect(res.isOfflineFallback, isTrue);
      expect(res.creditsRemaining, equals(3));
      expect(prefs.getCachedCredits(), equals(3));
    });

    test(
        'getReferralStats caches public referral code and throws cleanly on network error',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await PreferencesService.create();

      final okHttp = MockClient((_) async => http.Response(
            jsonEncode({
              'referral_code': 'RV_CREATOR_42',
              'total_referred': 2,
              'max_referrals': 10,
              'credits_earned': 4,
              'can_refer_more': true,
            }),
            200,
          ));
      final okClient = ApiClient(
          client: okHttp, prefs: prefs, baseUrl: 'https://example.test');
      final stats = await okClient.getReferralStats();
      expect(stats['referral_code'], equals('RV_CREATOR_42'));
      expect(prefs.getReferralCode(), equals('RV_CREATOR_42'));

      final failHttp = MockClient((_) async => throw Exception('network_down'));
      final failClient = ApiClient(
          client: failHttp, prefs: prefs, baseUrl: 'https://example.test');
      await expectLater(failClient.getReferralStats(), throwsException);
    });

    test('ThemeModeNotifier preserves system theme selection across restarts',
        () async {
      SharedPreferences.setMockInitialValues({'theme_mode': 'system'});
      final prefs = await PreferencesService.create();
      final notifier = ThemeModeNotifier(prefs);
      expect(notifier.state, equals(ThemeMode.system));

      await notifier.setTheme(ThemeMode.dark);
      expect(prefs.getThemeMode(), equals('dark'));
      await notifier.setTheme(ThemeMode.system);
      expect(prefs.getThemeMode(), equals('system'));
    });

    test(
        'LocalDatabase search matches category metadata as well as title and content',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await PreferencesService.create();
      final db = LocalDatabase(prefs: prefs);
      await db.insertItem(
        HistoryItem(
          id: 'hist_cat_1',
          title: 'Afternoon DM',
          content: 'Running 10 minutes late!',
          type: 'reply',
          category: 'Supportive • Gujarati',
          createdAt: DateTime.utc(2026, 11, 28),
        ),
      );

      final matches = await db.getItems(query: 'gujarati');
      expect(matches.length, equals(1));
      expect(matches.first.id, equals('hist_cat_1'));
    });

    testWidgets(
        'PaywallScreen renders Weekly Pass alongside Annual/Lifetime/Monthly and removes fake testimonials',
        (tester) async {
      SharedPreferences.setMockInitialValues(
          {'cached_credits': 3, 'cached_is_pro': false});
      final prefs = await PreferencesService.create();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesServiceProvider.overrideWithValue(prefs),
          ],
          child: const MaterialApp(home: PaywallScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Weekly Pass'), findsOneWidget);
      expect(find.text('Monthly Pass'), findsOneWidget);
      expect(find.text('Annual Creator Pass'), findsOneWidget);
      expect(find.text('Lifetime VIP Pass'), findsOneWidget);
      expect(find.text('Built for Daily Creators'), findsOneWidget);
      expect(find.text('What Creators Say'), findsNothing);
    });

    testWidgets(
        'ReferralModal shows explicit error state with Retry button when stats request fails',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await PreferencesService.create();
      final failHttp = MockClient((_) async => throw Exception('offline'));
      final client = ApiClient(
          client: failHttp, prefs: prefs, baseUrl: 'https://example.test');

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesServiceProvider.overrideWithValue(prefs),
            apiClientProvider.overrideWithValue(client),
          ],
          child: const MaterialApp(
            home: Scaffold(body: ReferralModal()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets(
        'StudioScreen renders Reply Length, Relationship Context, Platform filters, and Save Preset',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        'cached_credits': 3,
        'cached_is_pro': false,
        'selected_language': 'English',
      });
      final prefs = await PreferencesService.create();
      final db = LocalDatabase(prefs: prefs);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesServiceProvider.overrideWithValue(prefs),
            localDatabaseProvider.overrideWithValue(db),
            adMobServiceProvider.overrideWithValue(AdMobService()),
          ],
          child: const MaterialApp(home: StudioScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Writing options'));
      await tester.tap(find.text('Writing options'));
      await tester.pumpAndSettle();
      expect(find.text('Medium'), findsOneWidget);
      expect(find.text('Context'), findsOneWidget);
      await tester.enterText(
          find.byType(TextField).first, 'Hey, what time works?');
      await tester.pumpAndSettle();
      expect(find.text('Save prompt'), findsOneWidget);
    });

    testWidgets(
        'OnboardingScreen Slide 3 persists selected AI language into languageProvider',
        (tester) async {
      SharedPreferences.setMockInitialValues({'onboarding_done': false});
      final prefs = await PreferencesService.create();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [preferencesServiceProvider.overrideWithValue(prefs)],
          child: const MaterialApp(home: OnboardingScreen()),
        ),
      );
      await tester.pumpAndSettle();

      for (int i = 0; i < 2; i++) {
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
      }

      expect(find.text('Write in your natural voice.'), findsOneWidget);
      await tester.tap(find.byType(LanguagePicker));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Gujlish');
      await tester.pump();
      await tester.tap(find.widgetWithText(ListTile, 'Gujlish'));
      await tester.pumpAndSettle();
      expect(prefs.getLanguage(), equals('Gujlish'));
    });
  });
}
