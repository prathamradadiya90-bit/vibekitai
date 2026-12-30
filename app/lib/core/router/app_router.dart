import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../constants/app_durations.dart';
import '../widgets/responsive_app_shell.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/reply_studio/reply_studio_screen.dart';
import '../../features/caption_lab/caption_lab_screen.dart';
import '../../features/card_maker/card_maker_screen.dart';
import '../../features/challenge/challenge_screen.dart';
import '../../features/history/history_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/settings/privacy_policy_screen.dart';
import '../../features/settings/terms_of_service_screen.dart';
import '../../features/settings/ai_disclosure_screen.dart';
import '../../features/paywall/paywall_screen.dart';
import '../../features/streaks/presentation/streak_screen.dart';
import '../../features/bio_lab/presentation/bio_lab_screen.dart';
import '../../features/achievements/presentation/achievements_screen.dart';
import '../../features/settings/help_support_screen.dart';
import '../../features/vibe_check/vibe_check_screen.dart';
import '../../features/studio/studio_screen.dart';
import '../../features/aura_radar/presentation/aura_radar_screen.dart';
import '../../features/insights/presentation/vibe_insights_screen.dart';

enum _RouteTransitionKind { tabCrossFade, drillSlide, modalRise }

CustomTransitionPage<void> _buildTransitionPage({
  required GoRouterState state,
  required Widget child,
  _RouteTransitionKind kind = _RouteTransitionKind.drillSlide,
}) {
  final duration = switch (kind) {
    _RouteTransitionKind.tabCrossFade => const Duration(milliseconds: 180),
    _RouteTransitionKind.drillSlide => AppDurations.fast,
    _RouteTransitionKind.modalRise => const Duration(milliseconds: 240),
  };

  return CustomTransitionPage<void>(
    key: state.pageKey,
    transitionDuration: duration,
    reverseTransitionDuration: const Duration(milliseconds: 150),
    child: ResponsiveAppShell(
      maxWidth: switch (state.uri.path) {
        '/onboarding' => 1040,
        '/paywall' => 760,
        _ => double.infinity,
      },
      child: child,
    ),
    transitionsBuilder: (context, animation, secondaryAnimation, pageChild) {
      if (MediaQuery.disableAnimationsOf(context)) {
        return pageChild;
      }
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInQuad,
      );
      if (kind == _RouteTransitionKind.tabCrossFade) {
        return FadeTransition(opacity: curved, child: pageChild);
      }
      final beginOffset = kind == _RouteTransitionKind.modalRise
          ? const Offset(0.0, 0.04)
          : const Offset(0.025, 0.0);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: beginOffset,
            end: Offset.zero,
          ).animate(curved),
          child: pageChild,
        ),
      );
    },
  );
}

GoRouter createRouter({required bool initialOnboardingDone}) {
  final start = initialOnboardingDone ? '/home' : '/onboarding';
  return GoRouter(
    initialLocation: start,
    routes: [
      GoRoute(path: '/', redirect: (context, state) => start),
      GoRoute(
        path: '/onboarding',
        pageBuilder: (context, state) => _buildTransitionPage(
          state: state,
          kind: _RouteTransitionKind.tabCrossFade,
          child: const OnboardingScreen(),
        ),
      ),
      GoRoute(
        path: '/home',
        pageBuilder: (context, state) {
          final tab = state.uri.queryParameters['tab'];
          final prompt = state.uri.queryParameters['prompt'] ??
              state.uri.queryParameters['initialPrompt'];
          final option = state.uri.queryParameters['option'] ??
              state.uri.queryParameters['initialTone'];
          final lang = state.uri.queryParameters['lang'];
          final fromChallenge = state.uri.queryParameters['challenge'] == '1';
          return _buildTransitionPage(
            state: state,
            kind: _RouteTransitionKind.tabCrossFade,
            child: HomeScreen(
              initialTabId: tab,
              initialPrompt: prompt,
              initialOption: option,
              initialLanguage: lang,
              fromChallenge: fromChallenge,
            ),
          );
        },
      ),
      GoRoute(
        path: '/studio',
        pageBuilder: (context, state) {
          final tab = state.uri.queryParameters['tab'];
          final prompt = state.uri.queryParameters['prompt'] ??
              state.uri.queryParameters['initialPrompt'];
          final option = state.uri.queryParameters['option'] ??
              state.uri.queryParameters['initialTone'];
          final lang = state.uri.queryParameters['lang'];
          final fromChallenge = state.uri.queryParameters['challenge'] == '1';
          return _buildTransitionPage(
            state: state,
            kind: _RouteTransitionKind.tabCrossFade,
            child: StudioScreen(
              initialTabId: tab,
              initialPrompt: prompt,
              initialOption: option,
              initialLanguage: lang,
              fromChallenge: fromChallenge,
            ),
          );
        },
      ),
      GoRoute(
        path: '/reply-studio',
        pageBuilder: (context, state) {
          final prompt = state.uri.queryParameters['initialPrompt'];
          final tone = state.uri.queryParameters['initialTone'];
          return _buildTransitionPage(
            state: state,
            child: ReplyStudioScreen(initialPrompt: prompt, initialTone: tone),
          );
        },
      ),
      GoRoute(
        path: '/caption-lab',
        pageBuilder: (context, state) {
          final prompt = state.uri.queryParameters['initialPrompt'];
          final tone = state.uri.queryParameters['initialTone'];
          return _buildTransitionPage(
            state: state,
            child: CaptionLabScreen(initialPrompt: prompt, initialTone: tone),
          );
        },
      ),
      GoRoute(
        path: '/card-maker',
        pageBuilder: (context, state) {
          String? prompt = state.uri.queryParameters['initialPrompt'] ??
              state.uri.queryParameters['prompt'];
          String? author = state.uri.queryParameters['author'];
          String? templateId = state.uri.queryParameters['templateId'];
          double? aspectRatio;
          final fromChallenge = state.uri.queryParameters['challenge'] == '1';
          if (state.extra != null) {
            if (state.extra is String) {
              prompt ??= state.extra as String;
            } else if (state.extra is Map) {
              final extra = state.extra as Map;
              prompt ??= extra['text']?.toString();
              author ??= extra['author']?.toString();
              templateId ??= extra['templateId']?.toString();
              final rawRatio = extra['aspectRatio'];
              if (rawRatio is num) {
                aspectRatio = rawRatio.toDouble();
              }
            }
          }
          return _buildTransitionPage(
            state: state,
            kind: _RouteTransitionKind.tabCrossFade,
            child: CardMakerScreen(
              initialText: prompt,
              initialAuthor: author,
              initialAspectRatio: aspectRatio,
              initialTemplateId: templateId,
              fromChallenge: fromChallenge,
            ),
          );
        },
      ),
      GoRoute(
        path: '/bio-lab',
        pageBuilder: (context, state) => _buildTransitionPage(
          state: state,
          child: const BioLabScreen(),
        ),
      ),
      GoRoute(
        path: '/vibe-check',
        pageBuilder: (context, state) {
          final text = state.uri.queryParameters['text'] ??
              (state.extra is Map
                  ? (state.extra as Map)['text']?.toString()
                  : null);
          return _buildTransitionPage(
            state: state,
            child: VibeCheckScreen(initialText: text),
          );
        },
      ),
      GoRoute(
        path: '/challenge',
        pageBuilder: (context, state) => _buildTransitionPage(
          state: state,
          child: const ChallengeScreen(),
        ),
      ),
      GoRoute(
        path: '/history',
        pageBuilder: (context, state) => _buildTransitionPage(
          state: state,
          kind: _RouteTransitionKind.tabCrossFade,
          child: const HistoryScreen(),
        ),
      ),
      GoRoute(
        path: '/settings',
        pageBuilder: (context, state) => _buildTransitionPage(
          state: state,
          kind: _RouteTransitionKind.tabCrossFade,
          child: const SettingsScreen(),
        ),
      ),
      GoRoute(
        path: '/paywall',
        pageBuilder: (context, state) => _buildTransitionPage(
          state: state,
          kind: _RouteTransitionKind.modalRise,
          child: const PaywallScreen(),
        ),
      ),
      GoRoute(
        path: '/streaks',
        pageBuilder: (context, state) => _buildTransitionPage(
          state: state,
          kind: _RouteTransitionKind.modalRise,
          child: const StreakScreen(),
        ),
      ),
      GoRoute(
        path: '/achievements',
        pageBuilder: (context, state) => _buildTransitionPage(
          state: state,
          child: const AchievementsScreen(),
        ),
      ),
      GoRoute(
        path: '/help-support',
        pageBuilder: (context, state) => _buildTransitionPage(
          state: state,
          child: const HelpSupportScreen(),
        ),
      ),
      GoRoute(
        path: '/privacy-policy',
        pageBuilder: (context, state) => _buildTransitionPage(
          state: state,
          child: const PrivacyPolicyScreen(),
        ),
      ),
      GoRoute(
        path: '/terms-of-service',
        pageBuilder: (context, state) => _buildTransitionPage(
          state: state,
          child: const TermsOfServiceScreen(),
        ),
      ),
      GoRoute(
        path: '/ai-disclosure',
        pageBuilder: (context, state) => _buildTransitionPage(
          state: state,
          child: const AiDisclosureScreen(),
        ),
      ),
      GoRoute(
        path: '/aura-radar',
        pageBuilder: (context, state) => _buildTransitionPage(
          state: state,
          child: const AuraRadarScreen(),
        ),
      ),
      GoRoute(
        path: '/insights',
        pageBuilder: (context, state) => _buildTransitionPage(
          state: state,
          child: const VibeInsightsScreen(),
        ),
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Page Not Found')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.explore_off_rounded, size: 48),
              const SizedBox(height: 12),
              Text(
                'Route not found: ${state.uri.path}',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => context.go('/home'),
                icon: const Icon(Icons.home_rounded, size: 18),
                label: const Text('Back to Compose'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
