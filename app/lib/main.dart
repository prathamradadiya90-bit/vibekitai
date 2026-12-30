import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/config/app_config.dart';
import 'core/providers/app_providers.dart';
import 'core/router/app_router.dart';
import 'core/services/analytics_service.dart';
import 'core/storage/local_database.dart';
import 'core/storage/preferences_service.dart';
import 'core/services/crash_reporting_service.dart';
import 'core/services/pip_service.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/launch_splash.dart';
import 'core/widgets/pip_mini_view.dart';
import 'features/streaks/providers/streak_provider.dart';
import 'features/streaks/presentation/generation_streak_overlay.dart';
import 'features/quick_reply/quick_reply_panel.dart';

@pragma('vm:entry-point')
void quickReplyMain() => _start(quickReply: true);

void main() => _start(quickReply: false);

void _start({required bool quickReply}) {
  WidgetsFlutterBinding.ensureInitialized();
  CrashReportingService.instance.initialize();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
      const ['Bundled fonts'],
      await rootBundle.loadString('assets/fonts/licenses.txt'),
    );
  });
  if (!quickReply && !kIsWeb) unawaited(_configureSystemUi());
  runApp(AppStartup(quickReply: quickReply));
}

Future<void> _configureSystemUi() async {
  try {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarDividerColor: Colors.transparent,
      ),
    );
  } catch (error, stack) {
    CrashReportingService.instance.recordError(error, stack);
  }
}

/// Keep the installation ID and existing data intact if storage is unavailable.
class AppStartup extends StatefulWidget {
  const AppStartup({
    super.key,
    required this.quickReply,
    this.load = PreferencesService.create,
  });

  final bool quickReply;
  final Future<PreferencesService> Function() load;

  @override
  State<AppStartup> createState() => _AppStartupState();
}

class _AppStartupState extends State<AppStartup> {
  late Future<PreferencesService> _prefs = _load();

  Future<PreferencesService> _load() async {
    try {
      return await widget.load().timeout(const Duration(seconds: 10));
    } catch (error, stack) {
      CrashReportingService.instance.recordError(error, stack);
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PreferencesService>(
      future: _prefs,
      builder: (context, snapshot) {
        Widget screen = const SizedBox.expand();
        final ready = snapshot.connectionState == ConnectionState.done;
        if (ready && snapshot.hasError) {
          screen = MaterialApp(
            debugShowCheckedModeBanner: false,
            home: Scaffold(
              body: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('Couldn’t open your saved settings.'),
                  FilledButton(
                    onPressed: () {
                      final retry = _load();
                      setState(() {
                        _prefs = retry;
                      });
                    },
                    child: const Text('Try again'),
                  ),
                ]),
              ),
            ),
          );
        } else if (ready && snapshot.hasData) {
          final prefs = snapshot.requireData;
          screen = ProviderScope(
            overrides: [
              preferencesServiceProvider.overrideWithValue(prefs),
              if (!widget.quickReply)
                localDatabaseProvider
                    .overrideWithValue(LocalDatabase(prefs: prefs)),
            ],
            child: widget.quickReply
                ? Consumer(
                    builder: (context, ref, _) => MaterialApp(
                      debugShowCheckedModeBanner: false,
                      theme: AppTheme.lightTheme,
                      darkTheme: AppTheme.darkTheme,
                      themeMode: ref.watch(themeModeProvider),
                      home: const QuickReplyPanel(),
                    ),
                  )
                : VibeKitApp(
                    initialOnboardingDone: prefs.isOnboardingCompleted(),
                  ),
          );
        }

        if (widget.quickReply) return screen;
        return LaunchSplash(
          ready: ready,
          child: screen,
        );
      },
    );
  }
}

class VibeKitApp extends ConsumerStatefulWidget {
  final bool initialOnboardingDone;

  const VibeKitApp({super.key, required this.initialOnboardingDone});

  @override
  ConsumerState<VibeKitApp> createState() => _VibeKitAppState();
}

class _VibeKitAppState extends ConsumerState<VibeKitApp>
    with WidgetsBindingObserver {
  static final GlobalKey<ScaffoldMessengerState> _scaffoldMessengerKey =
      GlobalKey<ScaffoldMessengerState>();
  static const MethodChannel _shareChannel =
      MethodChannel('com.vibekit.vibekit_ai/share_intent');

  late final _router =
      createRouter(initialOnboardingDone: widget.initialOnboardingDone);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Initialize Billing, Notifications, Analytics & AdMob asynchronously after first frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final adMob = ref.read(adMobServiceProvider);
      final billing = ref.read(billingServiceProvider);
      final notifications = ref.read(notificationServiceProvider);
      final prefs = ref.read(preferencesServiceProvider);

      AnalyticsService.instance.configureDispatcher(
        (eventName, params) => ref.read(apiClientProvider).logAnalyticsEvent(
              eventName,
              parameters: params,
            ),
      );

      billing.onProStatusChanged = (isPro) {
        if (!mounted) return;
        ref.read(quotaProvider.notifier).setPro(isPro);
      };
      billing.onEntitlementRefreshNeeded = () {
        if (!mounted) return;
        ref.read(quotaProvider.notifier).refresh();
      };
      billing.onCreditsGranted = () {
        if (!mounted) return;
        ref.read(quotaProvider.notifier).refresh();
      };
      billing.onAdSettingsLoaded = ({
        bool? interstitialsEnabled,
        int? interstitialMinIntervalSeconds,
        int? interstitialMaxPerDay,
      }) {
        adMob.applyRemoteSettings(
          interstitialsEnabled: interstitialsEnabled,
          interstitialMinIntervalSeconds: interstitialMinIntervalSeconds,
          interstitialMaxPerDay: interstitialMaxPerDay,
        );
      };
      billing.onBillingMessage = (message) {
        _scaffoldMessengerKey.currentState?.showSnackBar(
          SnackBar(
            content: Text(message),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 4),
          ),
        );
      };

      // Asynchronous non-blocking SDK initializations
      ref.listenManual(quotaProvider.select((q) => q.isPro), (_, isPro) {
        adMob.updateProStatus(isPro);
      }, fireImmediately: true);
      billing.init();
      adMob.init();
      if (prefs.hasPendingServerDelete()) {
        unawaited(
          ref.read(apiClientProvider).deleteUserData().then((_) async {
            await prefs.setPendingServerDelete(false);
          }).catchError((_) {}),
        );
      }
      notifications.init().then((_) {
        if (prefs.getNotificationsEnabled()) {
          notifications.scheduleDailyStreakReminder();
        }
      });

      // Consume incoming Android ACTION_SEND text share intents (cold start & warm start)
      _initAndroidShareTarget();
      unawaited(ref.read(pipServiceProvider).init());
    });
  }

  @override
  void dispose() {
    AnalyticsService.instance.configureDispatcher(null);
    WidgetsBinding.instance.removeObserver(this);
    _shareChannel.setMethodCallHandler(null);
    _router.dispose();
    super.dispose();
  }

  bool _wasPaused = false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _wasPaused = true;
    if (state == AppLifecycleState.resumed && mounted && _wasPaused) {
      _wasPaused = false;
      ref.read(quotaProvider.notifier).refresh();
      ref.read(streakProvider.notifier).fetchStreak();
      ref.read(billingServiceProvider).restorePurchases();
    }
  }

  Future<void> _initAndroidShareTarget() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    _shareChannel.setMethodCallHandler((call) async {
      if (call.method == 'onSharedText' && call.arguments is String) {
        _openSharedTextInStudio(call.arguments as String);
      }
    });
    try {
      final initialText =
          await _shareChannel.invokeMethod<String>('getInitialSharedText');
      if (initialText != null && initialText.trim().isNotEmpty) {
        _openSharedTextInStudio(initialText);
      }
    } catch (_) {
      // Ignored cleanly in test / non-Android plugin contexts
    }
  }

  void _openSharedTextInStudio(String sharedText) {
    if (!mounted) return;
    final trimmed = sharedText
        .trim()
        .characters
        .take(AppConfig.maxInputCharacters)
        .toString();
    if (trimmed.isEmpty) return;
    ref.read(preferencesServiceProvider).setOnboardingCompleted(true);
    _router.go('/studio?tab=reply&prompt=${Uri.encodeComponent(trimmed)}');
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: AppConfig.appName,
      scaffoldMessengerKey: _scaffoldMessengerKey,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      themeAnimationDuration: Duration.zero,
      builder: (context, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final pip = ref.watch(pipServiceProvider);
        final overlayStyle = SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
          statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarDividerColor: Colors.transparent,
          systemNavigationBarIconBrightness:
              isDark ? Brightness.light : Brightness.dark,
        );
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlayStyle,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Offstage(
                offstage: pip.isInPipMode,
                child: GenerationStreakOverlay(child: child!),
              ),
              if (pip.isInPipMode)
                PipMiniView(
                  label: pip.previewLabel,
                  text: pip.previewText,
                ),
            ],
          ),
        );
      },
      routerConfig: _router,
    );
  }
}
