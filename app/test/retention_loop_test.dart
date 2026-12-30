import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibekit_ai/core/providers/app_providers.dart';
import 'package:vibekit_ai/core/storage/local_database.dart';
import 'package:vibekit_ai/core/storage/preferences_service.dart';
import 'package:vibekit_ai/features/challenge/challenge_screen.dart';
import 'package:vibekit_ai/features/home/home_screen.dart';
import 'package:vibekit_ai/features/streaks/providers/streak_provider.dart';
import 'package:vibekit_ai/models/streak_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('HomeScreen Daily Pulse strip shows streak countdown, claimable reward, and Daily Spark link',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.create();

    String? navigatedRoute;
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(
          path: '/home',
          builder: (_, __) => const HomeScreen(),
        ),
        GoRoute(
          path: '/streaks',
          builder: (_, __) {
            navigatedRoute = '/streaks';
            return const Scaffold(body: Text('Streaks Page'));
          },
        ),
        GoRoute(
          path: '/challenge',
          builder: (_, __) {
            navigatedRoute = '/challenge';
            return const Scaffold(body: Text('Challenge Page'));
          },
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.binding.setSurfaceSize(const Size(480, 960));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesServiceProvider.overrideWithValue(prefs),
          localDatabaseProvider.overrideWithValue(LocalDatabase(prefs: prefs)),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    final container = ProviderScope.containerOf(
      tester.element(find.byType(HomeScreen)),
    );
    final todayUtc = DateTime.now().toUtc().toIso8601String().split('T').first;
    container.read(streakProvider.notifier).updateStreakLocally(
          StreakModel(
            currentStreak: 2,
            longestStreak: 2,
            lastCheckinDate: todayUtc,
            freezeCount: 0,
            checkedInToday: true,
            totalXp: 40,
            level: 1,
            claimedMilestones: const [],
          ),
        );
    await tester.pumpAndSettle();

    expect(find.text('2d done today'), findsOneWidget);
    expect(find.text('+1 credit in 1d'), findsOneWidget);
    expect(find.text('Daily Spark · +25 XP'), findsOneWidget);

    await tester.tap(find.text('Daily Spark · +25 XP'));
    await tester.pumpAndSettle();
    expect(navigatedRoute, '/challenge');

    // Verify claimable milestone state
    router.go('/home');
    await tester.pumpAndSettle();
    container.read(streakProvider.notifier).updateStreakLocally(
          StreakModel(
            currentStreak: 3,
            longestStreak: 3,
            lastCheckinDate: todayUtc,
            freezeCount: 0,
            checkedInToday: true,
            totalXp: 60,
            level: 1,
            claimedMilestones: const [],
          ),
        );
    await tester.pumpAndSettle();
    expect(find.text('Claim +1 credit'), findsOneWidget);

    await tester.tap(find.text('Claim +1 credit'));
    await tester.pumpAndSettle();
    expect(navigatedRoute, '/streaks');
  });

  testWidgets('ChallengeScreen highlights a rotating TODAY\'S PICK card at the top',
      (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(home: ChallengeScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text("TODAY'S PICK · FRESH DAILY"), findsOneWidget);
  });
}
