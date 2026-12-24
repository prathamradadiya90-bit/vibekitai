import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibekit_ai/core/storage/local_database.dart';
import 'package:vibekit_ai/core/storage/preferences_service.dart';
import 'package:vibekit_ai/core/widgets/launch_splash.dart';
import 'package:vibekit_ai/core/widgets/studio_banner.dart';
import 'package:vibekit_ai/features/onboarding/onboarding_screen.dart';
import 'package:vibekit_ai/features/home/home_screen.dart';
import 'package:vibekit_ai/main.dart';
import 'package:vibekit_ai/models/history_item.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('A bad legacy setting does not erase the installation or other settings',
      () async {
    SharedPreferences.setMockInitialValues({
      'app_instance_id': 'retained',
      'onboarding_done': 1,
      'theme_mode': true,
      'cached_credits': -4,
      'cached_is_pro': 'yes',
      'selected_language': 'Hindi',
      'studio_context_presets_v1': 'legacy',
    });
    final prefs = await PreferencesService.create();
    expect(prefs.isOnboardingCompleted(), isFalse);
    expect(prefs.getThemeMode(), 'light');
    expect(prefs.getCachedCredits(), 0);
    expect(prefs.getCachedIsPro(), isFalse);
    expect(prefs.getSavedPresets(), isEmpty);
    expect(prefs.getLanguage(), 'Hindi');
    expect(prefs.getAppInstanceId(), 'retained');
  });

  test('Cold history operations share one open and persist the entire batch',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.create();
    final db = LocalDatabase(prefs: prefs);
    final item = HistoryItem(
        id: 'first',
        title: 'Title',
        content: 'a',
        type: 'reply',
        category: 'Friendly',
        createdAt: DateTime.now());
    final write =
        db.insertItems([item, item.copyWith(id: 'second', content: 'b')]);
    expect(identical(db.init(), db.init()), isTrue);
    await write;
    final restored = await LocalDatabase(prefs: prefs).getItems();
    expect(restored.map((i) => i.content), unorderedEquals(['a', 'b']));
  });

  for (final onboarded in [true, false]) {
    testWidgets(
        'Cold startup shows branding before opening the saved route ($onboarded)',
        (tester) async {
      SharedPreferences.setMockInitialValues({'onboarding_done': onboarded});
      final prefs = await PreferencesService.create();
      final loading = Completer<PreferencesService>();
      await tester.pumpWidget(
          AppStartup(quickReply: false, load: () => loading.future));
      final splash = find.byType(LaunchSplash);
      final branding =
          find.descendant(of: splash, matching: find.text('ReplyVibe AI'));
      expect(branding, findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);
      expect(find.byType(OnboardingScreen), findsNothing);

      loading.complete(prefs);
      await tester.pumpAndSettle();
      expect(find.byType(onboarded ? HomeScreen : OnboardingScreen),
          findsOneWidget);
      expect(
          find.descendant(
              of: splash,
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is Image &&
                    widget.width == 96 &&
                    widget.height == 96,
              )),
          findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Startup recovers from a storage error without losing onboarding',
      (tester) async {
    SharedPreferences.setMockInitialValues({'onboarding_done': true});
    var attempts = 0;
    await tester.pumpWidget(AppStartup(
        quickReply: false,
        load: () async {
          if (++attempts == 1) throw StateError('storage unavailable');
          return PreferencesService.create();
        }));
    await tester.pumpAndSettle();
    expect(find.text('Try again'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'Typing updates prompt controls without rebuilding the studio banner',
      (tester) async {
    SharedPreferences.setMockInitialValues({'onboarding_done': true});
    await tester.pumpWidget(const AppStartup(quickReply: false));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Writing options'));
    await tester.tap(find.text('Writing options'));
    await tester.pumpAndSettle();
    final input = find.byType(TextField).first;
    await tester.enterText(input, 'Hello');
    await tester.pumpAndSettle();
    final banner = tester.widget<StudioBanner>(find.byType(StudioBanner));
    await tester.enterText(input, '[12/05, 9:41 PM] Alex: Hello');
    await tester.pump();
    expect(
        tester.widget<StudioBanner>(find.byType(StudioBanner)), same(banner));
    expect(find.text('Clean chat timestamps'), findsOneWidget);
    expect(find.text('Save prompt'), findsOneWidget);
    await tester.enterText(input, '');
    await tester.pump();
    expect(find.text('Clean chat timestamps'), findsNothing);
    expect(find.text('Save prompt'), findsNothing);
  });
}
