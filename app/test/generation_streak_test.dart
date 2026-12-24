import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibekit_ai/core/network/api_client.dart';
import 'package:vibekit_ai/core/providers/app_providers.dart';
import 'package:vibekit_ai/core/storage/local_database.dart';
import 'package:vibekit_ai/core/storage/preferences_service.dart';
import 'package:vibekit_ai/features/home/home_screen.dart';
import 'package:vibekit_ai/features/streaks/presentation/generation_streak_overlay.dart';
import 'package:vibekit_ai/models/streak_model.dart';

void main() {
  test('A missed UTC day breaks the streak unless a freeze can cover it', () {
    final checkedIn = StreakModel.initial().copyWith(
      currentStreak: 3,
      longestStreak: 3,
      lastCheckinDate: '2026-12-22',
    );
    expect(checkedIn.atUtcDate(DateTime.utc(2026, 12, 22, 23)).checkedInToday,
        isTrue);
    expect(checkedIn.atUtcDate(DateTime.utc(2026, 12, 23)).currentStreak, 3);
    final midnight = DateTime.parse('2026-12-24T05:30:00+05:30');
    expect(checkedIn.atUtcDate(midnight).isBroken, isTrue);
    expect(checkedIn.copyWith(freezeCount: 1).atUtcDate(midnight).currentStreak,
        3);
    expect(
        checkedIn
            .copyWith(freezeCount: 1)
            .atUtcDate(midnight.add(const Duration(days: 1)))
            .isBroken,
        isTrue);
  });

  for (final (tab, path, button) in [
    ('reply', 'reply', 'Suggest replies'),
    ('vibe_check', 'vibe-check', 'Check the tone'),
    ('caption', 'caption', 'Write captions'),
    ('bio', 'bio', 'Write a bio'),
  ]) {
    testWidgets('$tab generation plays and dismisses the streak pop-in',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 780));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({'cached_credits': 3});
      final prefs = await PreferencesService.create();
      final today = DateTime.now().toUtc().toIso8601String().split('T').first;
      var checkins = 0;
      final client = ApiClient(
        prefs: prefs,
        client: MockClient((request) async {
          final result = switch (request.url.path) {
            '/v1/usage' => {
                'total_credits_remaining': 3,
                'free_credits_remaining': 3
              },
            final endpoint when endpoint == '/v1/generations/$path' => {
                'suggestions': ['A generated answer'],
                'captions': ['A generated answer'],
                'bios': ['A generated answer'],
                'credits_remaining': 2,
              },
            '/v1/streak/checkin' => {
                'success': true,
                'current_streak': 2,
                'longest_streak': 2,
                'last_checkin_date': today,
                'xp_awarded': ++checkins == 1 ? 10 : 0,
              },
            _ => <String, dynamic>{},
          };
          return http.Response(jsonEncode(result), 200);
        }),
      );
      addTearDown(client.close);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          preferencesServiceProvider.overrideWithValue(prefs),
          apiClientProvider.overrideWithValue(client),
          localDatabaseProvider.overrideWithValue(LocalDatabase(prefs: prefs)),
        ],
        child: MaterialApp(
          builder: (_, child) => GenerationStreakOverlay(child: child!),
          home:
              HomeScreen(initialTabId: tab, initialPrompt: 'An example prompt'),
        ),
      ));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(button));
      await tester.tap(find.text(button));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(checkins, 1);
      expect(find.text('2 day streak'), findsOneWidget);
      expect(find.text('+10 XP'), findsOneWidget);
      expect(find.text('New'), findsNothing);
      expect(find.text('New draft'), findsNothing);
      await tester.pumpAndSettle();
      expect(find.text('2 day streak'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
