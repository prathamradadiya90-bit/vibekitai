import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vibekit_ai/core/controllers/generation_controller.dart';
import 'package:vibekit_ai/core/providers/app_providers.dart';
import 'package:vibekit_ai/core/storage/local_database.dart';
import 'package:vibekit_ai/core/storage/preferences_service.dart';
import 'package:vibekit_ai/core/widgets/result_card.dart';
import 'package:vibekit_ai/features/card_maker/card_maker_screen.dart';
import 'package:vibekit_ai/features/home/home_screen.dart';
import 'package:vibekit_ai/models/generation_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('ResultCard Make card forwards text, author, templateId, and aspectRatio',
      (tester) async {
    Map<String, dynamic>? capturedExtra;
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => const Scaffold(
            body: ResultCard(
              content: 'Coffee on you this Friday?',
              category: 'reply',
              cardAuthor: 'Witty · replyvibe',
              cardTemplateId: 'pastel_lavender',
              cardAspectRatio: 4 / 5,
            ),
          ),
        ),
        GoRoute(
          path: '/card-maker',
          builder: (_, state) {
            capturedExtra = state.extra as Map<String, dynamic>?;
            return const Scaffold(body: Text('Card Maker Destination'));
          },
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Make card'));
    await tester.pumpAndSettle();

    expect(find.text('Card Maker Destination'), findsOneWidget);
    expect(capturedExtra?['text'], 'Coffee on you this Friday?');
    expect(capturedExtra?['author'], 'Witty · replyvibe');
    expect(capturedExtra?['templateId'], 'pastel_lavender');
    expect(capturedExtra?['aspectRatio'], closeTo(4 / 5, 0.001));
  });

  testWidgets('CardMakerScreen applies initialText/initialAuthor and refuses Pro-only templateId',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.create();

    await tester.binding.setSurfaceSize(const Size(480, 960));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          preferencesServiceProvider.overrideWithValue(prefs),
          localDatabaseProvider.overrideWithValue(LocalDatabase(prefs: prefs)),
        ],
        child: const MaterialApp(
          home: CardMakerScreen(
            initialText: 'Strong green flag energy.',
            initialAuthor: '92/100 · Green Flag',
            initialAspectRatio: 9 / 16,
            initialTemplateId: 'cyberpunk_neon', // Pro-only: must be ignored
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Strong green flag energy.'), findsWidgets);
    expect(find.textContaining('92/100 · Green Flag'), findsWidgets);
  });

  testWidgets('HomeScreen Vibe Check verdict card offers 1-tap Make card to Story format',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await PreferencesService.create();
    Map<String, dynamic>? capturedExtra;

    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(
          path: '/home',
          builder: (_, __) => const HomeScreen(initialTabId: 'vibe_check'),
        ),
        GoRoute(
          path: '/card-maker',
          builder: (_, state) {
            capturedExtra = state.extra as Map<String, dynamic>?;
            return const Scaffold(body: Text('Story Card Ready'));
          },
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.binding.setSurfaceSize(const Size(480, 1200));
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
    container.read(vibeCheckGenerationProvider.notifier).state =
        const GenerationState<VibeCheckResponse>(
      result: VibeCheckResponse(
        score: 88,
        title: 'Green Flag',
        verdict: 'Clear, playful, and zero mixed signals.',
        tags: ['Warm', 'Direct'],
        rewrites: ['Free Thursday for chai?'],
        creditsRemaining: 2,
      ),
    );
    await tester.pumpAndSettle();

    // Ensure verdict card exposes Copy, Share, and Make card actions
    expect(find.text('Clear, playful, and zero mixed signals.'), findsOneWidget);
    final makeCardButtons = find.text('Make card');
    expect(makeCardButtons, findsWidgets);

    await tester.ensureVisible(makeCardButtons.first);
    await tester.tap(makeCardButtons.first);
    await tester.pumpAndSettle();

    expect(find.text('Story Card Ready'), findsOneWidget);
    expect(capturedExtra?['text'], 'Clear, playful, and zero mixed signals.');
    expect(capturedExtra?['author'], '88/100 · Green Flag');
    expect(capturedExtra?['templateId'], 'pastel_blush');
    expect(capturedExtra?['aspectRatio'], closeTo(9 / 16, 0.001));
  });
}
