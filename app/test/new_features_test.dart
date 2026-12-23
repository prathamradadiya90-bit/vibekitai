import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibekit_ai/core/providers/app_providers.dart';
import 'package:vibekit_ai/core/services/voice_profile_service.dart';
import 'package:vibekit_ai/core/storage/local_database.dart';
import 'package:vibekit_ai/core/storage/preferences_service.dart';
import 'package:vibekit_ai/core/utils/clipboard_parser.dart';
import 'package:vibekit_ai/features/history/history_screen.dart';
import 'package:vibekit_ai/features/home/home_screen.dart';
import 'package:vibekit_ai/features/insights/presentation/vibe_insights_screen.dart';
import 'package:vibekit_ai/features/settings/settings_screen.dart';
import 'package:vibekit_ai/features/studio/studio_screen.dart';
import 'package:vibekit_ai/models/history_item.dart';
import 'package:vibekit_ai/models/voice_profile.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Smart Clipboard Parser Tests', () {
    test(
        'cleanChatSnippet strips WhatsApp timestamps and messenger noise while keeping dialogue',
        () {
      const raw = '''
[12/05, 9:41 PM] Alex: Hey are we still meeting tonight?
9:42 PM
Delivered
12/05/2026, 9:45 pm - Sam: Yeah let's do 8pm at the coffee spot!
<Media omitted>
''';

      expect(ClipboardParser.needsCleanup(raw), isTrue);
      final cleaned = ClipboardParser.cleanChatSnippet(raw);
      expect(cleaned, contains('Alex: Hey are we still meeting tonight?'));
      expect(cleaned, contains("Sam: Yeah let's do 8pm at the coffee spot!"));
      expect(cleaned, isNot(contains('[12/05')));
      expect(cleaned, isNot(contains('Delivered')));
      expect(cleaned, isNot(contains('<Media omitted>')));
    });

    test('needsCleanup returns false for plain messages', () {
      expect(
          ClipboardParser.needsCleanup('Want to grab coffee after work today?'),
          isFalse);
    });
  });

  group('My Texting Voice Engine Tests', () {
    test(
        'VoiceProfile serializes and restores cleanly and VoiceProfileNotifier persists changes',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await PreferencesService.create();
      final notifier = VoiceProfileNotifier(prefs);

      expect(notifier.state.enabled, isFalse);

      const updated = VoiceProfile(
        enabled: true,
        casing: VoiceCasing.lowercase,
        emojiHabit: VoiceEmojiHabit.clean,
        personaNote: 'short, calm boundaries',
      );
      await notifier.save(updated);

      final restored = VoiceProfile.fromJsonString(prefs.getVoiceProfileJson());
      expect(restored, equals(updated));

      await notifier.reset();
      expect(notifier.state.enabled, isFalse);
      expect(notifier.state.personaNote, isEmpty);
    });

    test(
        'VoiceProfileService applies lowercase while preserving acronyms, hashtags, handles, and Indic scripts',
        () {
      const lowercaseProfile = VoiceProfile(
        enabled: true,
        casing: VoiceCasing.lowercase,
        emojiHabit: VoiceEmojiHabit.clean,
        personaNote: 'relaxed chill tone',
      );

      final formatted = VoiceProfileService.formatText(
        'Hey @alex_vibe, DM me on AI updates #DailyVibes \u{1F525}\u{2728}',
        profile: lowercaseProfile,
      );
      expect(
          formatted, equals('hey @alex_vibe, DM me on AI updates #DailyVibes'));

      const indicText = 'કેમ છો? ખૂબ મસ્ત वाइब \u{1F600}';
      final indicFormatted = VoiceProfileService.formatText(
        indicText,
        profile: lowercaseProfile,
      );
      expect(indicFormatted, contains('કેમ છો?'));
      expect(indicFormatted, contains('वाइब'));
      expect(indicFormatted.contains('\u{1F600}'), isFalse);
    });

    test(
        'VoiceProfileService applies Crisp formatting and respects applyToInputPrompt maxLength',
        () {
      const crispProfile = VoiceProfile(
        enabled: true,
        casing: VoiceCasing.crisp,
        emojiHabit: VoiceEmojiHabit.clean,
        personaNote: 'concise executive tone',
      );

      final crispOut = VoiceProfileService.formatText(
        'sounds good!! Let us sync tomorrow....',
        profile: crispProfile,
      );
      expect(crispOut, equals('Sounds good! Let us sync tomorrow...'));

      final longMsg = 'x' * 490;
      final framed = VoiceProfileService.applyToInputPrompt(
        longMsg,
        profile: crispProfile,
        maxLength: 500,
      );
      expect(framed.length, lessThanOrEqualTo(500));
    });
  });

  group('New Features Widget Integration Tests', () {
    testWidgets(
        'StudioScreen opens My Texting Voice sheet and updates active Voice chip',
        (tester) async {
      SharedPreferences.setMockInitialValues({'cached_credits': 3});
      final prefs = await PreferencesService.create();
      final db = LocalDatabase(prefs: prefs);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesServiceProvider.overrideWithValue(prefs),
            localDatabaseProvider.overrideWithValue(db),
          ],
          child: const MaterialApp(home: StudioScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Paste text'), findsOneWidget);
      await tester.ensureVisible(find.text('Writing options'));
      await tester.tap(find.text('Writing options'));
      await tester.pumpAndSettle();
      expect(find.text('Texting voice'), findsOneWidget);

      await tester.ensureVisible(find.text('Texting voice'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Texting voice'));
      await tester.pumpAndSettle();

      expect(find.text('My Texting Voice'), findsOneWidget);
      await tester.ensureVisible(find.text('Chill Lowercase'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chill Lowercase'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Apply Texting Voice'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apply Texting Voice'));
      await tester.pumpAndSettle();

      expect(find.text('Texting voice on'), findsOneWidget);
      expect(prefs.getVoiceProfileJson(), contains('lowercase'));
    });

    testWidgets(
        'VibeInsightsScreen aggregates real LocalDatabase history across light and dark modes',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        'cached_credits': 3,
        'cards_exported_count': 4,
        'challenges_solved_count': 2,
        'tones_used_set': ['Funny', 'Confident'],
        'languages_used_set': ['English', 'Hinglish'],
      });
      final prefs = await PreferencesService.create();
      final db = LocalDatabase(prefs: prefs);

      await db.insertItem(
        HistoryItem(
          id: 'ins_1',
          title: 'Reply Test',
          content: 'Matching energy smoothly.',
          type: 'reply',
          category: 'Confident • English',
          createdAt: DateTime.now(),
          isFavorite: true,
        ),
      );
      await db.insertItem(
        HistoryItem(
          id: 'ins_2',
          title: 'Caption Test',
          content: 'Golden hour coffee.',
          type: 'caption',
          category: 'Aesthetic • Instagram',
          createdAt: DateTime.now().subtract(const Duration(days: 1)),
        ),
      );

      for (final brightness in [Brightness.light, Brightness.dark]) {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              preferencesServiceProvider.overrideWithValue(prefs),
              localDatabaseProvider.overrideWithValue(db),
            ],
            child: MaterialApp(
              key: ValueKey(brightness),
              theme: ThemeData(brightness: brightness),
              home: VibeInsightsScreen(key: ValueKey(brightness)),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Your Vibe Insights'), findsOneWidget);
        expect(find.text('Saved Creations'), findsOneWidget);
        expect(find.text('Turn Recap into Shareable Card'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('7-Day Creation Rhythm'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('7-Day Creation Rhythm'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Creative Mode Breakdown'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Creative Mode Breakdown'), findsOneWidget);
      }
    });

    testWidgets(
        'HomeScreen displays Saved Playbook toggle when favorites exist',
        (tester) async {
      SharedPreferences.setMockInitialValues(
          {'cached_credits': 3, 'onboarding_done': true});
      final prefs = await PreferencesService.create();
      final db = LocalDatabase(prefs: prefs);

      await db.insertItem(
        HistoryItem(
          id: 'fav_home_1',
          title: 'Coffee Boundary',
          content: 'Swamped this week, catch up Sunday instead?',
          type: 'reply',
          category: 'Unbothered • English',
          createdAt: DateTime.now(),
          isFavorite: true,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesServiceProvider.overrideWithValue(prefs),
            localDatabaseProvider.overrideWithValue(db),
          ],
          child: const MaterialApp(home: HomeScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Saved only'));
      await tester.pumpAndSettle();
      expect(find.text('Saved only'), findsOneWidget);
      await tester.tap(find.text('Saved only'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Swamped this week, catch up Sunday instead?'));
      await tester.pumpAndSettle();
      expect(find.text('Swamped this week, catch up Sunday instead?'), findsOneWidget);
    });

    testWidgets(
        'StudioScreen reveals Clean Chat button for WhatsApp timestamps and tidies text in place',
        (tester) async {
      SharedPreferences.setMockInitialValues({'cached_credits': 3});
      final prefs = await PreferencesService.create();
      final db = LocalDatabase(prefs: prefs);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesServiceProvider.overrideWithValue(prefs),
            localDatabaseProvider.overrideWithValue(db),
          ],
          child: const MaterialApp(home: StudioScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
          find.byType(TextField).first, '[12/05, 9:41 PM] Alex: wyd later?');
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Clean chat timestamps'));
      await tester.pumpAndSettle();
      expect(find.text('Clean chat timestamps'), findsOneWidget);

      await tester.tap(find.text('Clean chat timestamps'));
      await tester.pumpAndSettle();

      final controllerText = tester
          .widget<TextField>(find.byType(TextField).first)
          .controller!
          .text;
      expect(controllerText, equals('Alex: wyd later?'));
    });

    testWidgets(
        'SettingsScreen and HistoryScreen expose Voice Profile, Insights, and Playbook Export actions',
        (tester) async {
      SharedPreferences.setMockInitialValues({'cached_credits': 3});
      final prefs = await PreferencesService.create();
      final db = LocalDatabase(prefs: prefs);
      await db.insertItem(
        HistoryItem(
          id: 'hist_exp_1',
          title: 'Test Playbook Export',
          content: 'Calm and confident reply.',
          type: 'reply',
          category: 'Confident • English',
          createdAt: DateTime.now(),
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesServiceProvider.overrideWithValue(prefs),
            localDatabaseProvider.overrideWithValue(db),
          ],
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('My Texting Voice'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('My Texting Voice'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Your Vibe Insights'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Your Vibe Insights'), findsOneWidget);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            preferencesServiceProvider.overrideWithValue(prefs),
            localDatabaseProvider.overrideWithValue(db),
          ],
          child: const MaterialApp(home: HistoryScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.insights_rounded), findsOneWidget);
      expect(find.byIcon(Icons.ios_share_rounded), findsOneWidget);
    });
  });
}
