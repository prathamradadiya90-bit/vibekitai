import '../../core/widgets/workspace_title.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/config/app_config.dart';
import '../../core/constants/app_colors.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/analytics_service.dart';
import '../../core/services/pip_service.dart';
import '../../core/services/share_service.dart';
import '../../core/widgets/app_bottom_nav.dart';
import '../../core/widgets/language_picker.dart';
import '../../core/widgets/motion_widgets.dart';
import '../streaks/providers/streak_provider.dart';
import '../referrals/presentation/referral_modal.dart';
import '../studio/widgets/voice_profile_sheet.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  int _versionTapCount = 0;
  bool _developerModeUnlocked = false;
  late final Future<bool> _privacyOptionsRequiredFuture;

  @override
  void initState() {
    super.initState();
    _privacyOptionsRequiredFuture =
        ref.read(adMobServiceProvider).isPrivacyOptionsRequired();
  }

  Future<void> _showKeyboardSetup() async {
    final openSettings = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Use ReplyVibe in a chat'),
        content: const SingleChildScrollView(
            child: Text(
          '1. Open Android keyboard settings and enable “ReplyVibe shortcut”.\n\n'
          '2. In a chat, tap the message box and use Android’s keyboard switcher to choose “ReplyVibe shortcut”.\n\n'
          '3. Tap “Quick reply to copied text” to preview your clipboard, or “Open ReplyVibe” for the full app.\n\n'
          'The shortcut does not read your chat. Use “Switch keyboard” to choose your typing keyboard.',
        )),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Open keyboard settings')),
        ],
      ),
    );
    if (openSettings != true || !mounted) return;
    try {
      await const MethodChannel('com.vibekit.vibekit_ai/keyboard')
          .invokeMethod<void>('openKeyboardSettings');
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Open your device settings and search for “keyboard”.'),
        ));
      }
    }
  }

  void _onVersionTapped() {
    if (!AppConfig.isDev) return;
    setState(() {
      _versionTapCount++;
      if (_versionTapCount >= 7 && !_developerModeUnlocked) {
        _developerModeUnlocked = true;
        HapticFeedback.heavyImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Developer Options Unlocked'),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    });
  }

  Future<void> _handleDeleteAllData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Delete All Data & History?'),
        content: const Text(
          'This will permanently erase your local creations, favorites, history, cached credits, and submit a data erasure request to our server. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete Everything'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      bool serverEraseFailed = false;
      try {
        final client = ref.read(apiClientProvider);
        await client.deleteUserData();
      } catch (_) {
        serverEraseFailed = true;
      }

      final db = ref.read(localDatabaseProvider);
      await db.clearAll();

      final prefs = ref.read(preferencesServiceProvider);
      if (serverEraseFailed) {
        // Keep app_instance_id until server deletion succeeds so cloud data is never orphaned.
        await prefs.clearAllKeepingInstanceIdForPendingDelete();
      } else {
        await prefs.clearAll();
      }

      ref.read(quotaProvider.notifier).reset();
      ref.read(streakProvider.notifier).reset();
      ref.read(adMobServiceProvider).updateProStatus(false);
      await ref.read(voiceProfileProvider.notifier).reset();
      await ref.read(languageProvider.notifier).setLanguage('English');
      await ref.read(themeModeProvider.notifier).setTheme(ThemeMode.light);
      ref.read(notificationEnabledProvider.notifier).state = true;
      ref.read(historyRevisionProvider.notifier).state++;

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              serverEraseFailed
                  ? 'Local data cleared. Server erasure will finish automatically when you reconnect.'
                  : 'All data successfully deleted.',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
        context.go('/onboarding');
      }
    }
  }

  void _showFeedbackDialog() {
    final controller = TextEditingController();
    bool isSubmitting = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => PopScope(
          canPop: !isSubmitting,
          child: AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Send Feedback'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'We read every piece of feedback to make ReplyVibe AI better for you!',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                maxLines: 4,
                maxLength: 500,
                decoration: const InputDecoration(
                  hintText:
                      'What can we improve or add next? (Min 3 characters)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed:
                  isSubmitting ? null : () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: isSubmitting
                  ? null
                  : () async {
                      final message = controller.text.trim();
                      if (message.length < 3) {
                        ScaffoldMessenger.of(this.context).showSnackBar(
                          const SnackBar(
                            content: Text(
                                'Feedback must be at least 3 characters long.'),
                            backgroundColor: AppColors.error,
                          ),
                        );
                        return;
                      }

                      setDialogState(() => isSubmitting = true);
                      final messenger = ScaffoldMessenger.of(context);
                      final navigator = Navigator.of(dialogContext);

                      try {
                        final client = ref.read(apiClientProvider);
                        await client.sendFeedback(message);
                        if (dialogContext.mounted) navigator.pop();
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text(
                                'Thank you! Your feedback has been received.'),
                            backgroundColor: AppColors.success,
                          ),
                        );
                      } catch (e) {
                        try {
                          setDialogState(() => isSubmitting = false);
                        } catch (_) {}
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text('Failed to submit feedback: $e'),
                            backgroundColor: AppColors.error,
                          ),
                        );
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              child: isSubmitting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Submit'),
            ),
          ],
          ),
        ),
      ),
    ).whenComplete(() {
      controller.dispose();
    });
  }

  void _showThemePickerModal(ThemeMode currentTheme) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Choose App Theme',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: context.textPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                _buildThemeOption(context,
                  title: 'Dark Theme',
                  subtitle: 'Velvet roasted espresso & glowing accents',
                  icon: Icons.nightlight_round,
                  isSelected: currentTheme == ThemeMode.dark,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    ref
                        .read(themeModeProvider.notifier)
                        .setTheme(ThemeMode.dark);
                    Navigator.pop(context);
                  },
                ),
                _buildThemeOption(context,
                  title: 'Light Theme',
                  subtitle: 'Silky warm oat latte & clean cream',
                  icon: Icons.wb_sunny_rounded,
                  isSelected: currentTheme == ThemeMode.light,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    ref
                        .read(themeModeProvider.notifier)
                        .setTheme(ThemeMode.light);
                    Navigator.pop(context);
                  },
                ),
                _buildThemeOption(context,
                  title: 'System Default',
                  subtitle: 'Match your device operating system setting',
                  icon: Icons.brightness_auto_rounded,
                  isSelected: currentTheme == ThemeMode.system,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    ref
                        .read(themeModeProvider.notifier)
                        .setTheme(ThemeMode.system);
                    Navigator.pop(context);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildThemeOption(BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeAccent = isDark ? AppColors.accentWarm : AppColors.primary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isSelected
                    ? activeAccent
                    : activeAccent.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 18,
                color: isSelected
                    ? (isDark ? AppColors.backgroundDark : Colors.white)
                    : activeAccent,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 12, color: context.textMuted),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Icon(Icons.check_circle_rounded, color: activeAccent, size: 20),
          ],
        ),
      ),
    );
  }

  Future<void> _setNotificationsEnabled(bool enabled) async {
    final prefs = ref.read(preferencesServiceProvider);
    final notifications = ref.read(notificationServiceProvider);
    if (enabled) {
      final granted = await notifications.requestPermission();
      if (!mounted) return;
      if (!granted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Enable notification permission in device settings to turn on reminders.'),
          ),
        );
        return;
      }
      await notifications.scheduleDailyStreakReminder();
    } else {
      await notifications.cancelAll();
    }
    await prefs.setNotificationsEnabled(enabled);
    if (!mounted) return;
    ref.read(notificationEnabledProvider.notifier).state = enabled;
  }

  Future<void> _showLanguagePickerModal(String current) async {
    final language = await chooseWritingLanguage(context, current);
    if (mounted && language != null) {
      await ref.read(languageProvider.notifier).setLanguage(language);
    }
  }

  void _showServerEndpointDialog() {
    final prefs = ref.read(preferencesServiceProvider);
    final current =
        prefs.getCustomApiUrl() ?? ref.read(apiClientProvider).baseUrl;
    final controller = TextEditingController(text: current);

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Developer Server Endpoint'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Custom API backend URL for development & testing.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              decoration: const InputDecoration(
                hintText: 'https://replyvibe-api.vercel.app',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await prefs.setCustomApiUrl(null);
              ref.invalidate(apiClientProvider);
              if (dialogContext.mounted) Navigator.pop(dialogContext);
              setState(() {});
            },
            child: const Text('Reset Default'),
          ),
          ElevatedButton(
            onPressed: () async {
              final newUrl = controller.text.trim();
              if (!AppConfig.isDev) {
                if (dialogContext.mounted) Navigator.pop(dialogContext);
                return;
              }
              if (newUrl.isEmpty) {
                await prefs.setCustomApiUrl(null);
                ref.invalidate(apiClientProvider);
                if (dialogContext.mounted) Navigator.pop(dialogContext);
                setState(() {});
                return;
              }
              final parsed = Uri.tryParse(newUrl);
              final isValidScheme = AppConfig.isDev
                  ? (parsed != null &&
                      (parsed.scheme == 'http' || parsed.scheme == 'https'))
                  : (parsed != null && parsed.scheme == 'https');
              if (!isValidScheme || parsed.host.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      AppConfig.isDev
                          ? 'Please enter a valid http:// or https:// URL.'
                          : 'Release builds require a valid https:// URL.',
                    ),
                  ),
                );
                return;
              }
              await prefs.setCustomApiUrl(newUrl);
              ref.invalidate(apiClientProvider);
              if (dialogContext.mounted) Navigator.pop(dialogContext);
              setState(() {});
            },
            child: const Text('Save & Apply'),
          ),
        ],
      ),
    ).whenComplete(() {
      controller.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final quota = ref.watch(quotaProvider);
    final themeMode = ref.watch(themeModeProvider);
    final selectedLanguage = ref.watch(languageProvider);
    final streak = ref.watch(streakProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderCol = isDark ? AppColors.borderDark : AppColors.borderLight;
    final mutedTextCol =
        isDark ? AppColors.textMutedDark : AppColors.textMutedLight;

    return AppNavigationScaffold(
      currentIndex: 3,
      backgroundColor: context.scaffoldBg,
      appBar: AppBar(
        title: const WorkspaceTitle('Account & Settings', Icons.tune_rounded),
      ),
      body: SafeArea(
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          children: [
            Card.filled(
              color: context.lavenderCard,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(quota.isPro ? 'ReplyVibe Pro' : 'Free Member',
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(color: context.textPrimary)),
                      const SizedBox(height: 14),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        FilledButton(
                            onPressed: () => context.push('/paywall'),
                            child: Text(quota.isPro ? 'Plan' : 'Upgrade')),
                        ActionChip(
                            label: Text('${streak.currentStreak} Day Streak'),
                            onPressed: () => context.push('/streaks')),
                        ActionChip(
                            label: const Text('Badges & XP'),
                            onPressed: () => context.push('/achievements')),
                      ]),
                    ]),
              ),
            ),
            const SizedBox(height: 22),
            _buildSectionLabel('Writing preferences'),
            _buildSettingsGroup(
              isDark: isDark,
              borderCol: borderCol,
              children: [
                if (!kIsWeb &&
                    defaultTargetPlatform == TargetPlatform.android) ...[
                  _buildSettingTile(
                    icon: Icons.keyboard_alt_outlined,
                    iconColor: AppColors.primary,
                    title: 'Chat keyboard shortcut',
                    subtitle: 'Open ReplyVibe while messaging',
                    trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                    onTap: _showKeyboardSetup,
                  ),
                  _buildDivider(borderCol),
                ],
                if (ref.watch(pipServiceProvider).isSupported) ...[
                  _buildSettingTile(
                    icon: Icons.picture_in_picture_alt_rounded,
                    iconColor: AppColors.primary,
                    title: 'Mini window (Picture-in-Picture)',
                    subtitle: 'Pin your latest reply beside messaging apps',
                    trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                    onTap: () async {
                      final entered =
                          await ref.read(pipServiceProvider).enterPip();
                      if (!entered && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Picture-in-Picture is unavailable right now.',
                            ),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    },
                  ),
                  _buildDivider(borderCol),
                ],
                _buildSettingTile(
                  icon: Icons.language_rounded,
                  iconColor: const Color(0xFF2E7D32),
                  title: 'Primary Language',
                  subtitle: 'Generated content • $selectedLanguage',
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () => _showLanguagePickerModal(selectedLanguage),
                ),
                _buildDivider(borderCol),
                _buildSettingTile(
                  icon: Icons.record_voice_over_rounded,
                  iconColor: const Color(0xFFB45309),
                  title: 'My Texting Voice',
                  subtitle: ref.watch(voiceProfileProvider).enabled
                      ? '${ref.watch(voiceProfileProvider).casing.label} • ${ref.watch(voiceProfileProvider).emojiHabit.shortLabel}'
                      : 'Off (standard formatting)',
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () => VoiceProfileSheet.show(context),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _buildSectionLabel('App & account'),
            _buildSettingsGroup(
              isDark: isDark,
              borderCol: borderCol,
              children: [
                _buildSettingTile(
                  icon: Icons.palette_outlined,
                  iconColor: AppColors.primary,
                  title: 'App Theme',
                  subtitle: themeMode == ThemeMode.dark
                      ? 'Dark Theme'
                      : themeMode == ThemeMode.light
                          ? 'Light Theme'
                          : 'System Default',
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () => _showThemePickerModal(themeMode),
                ),
                _buildDivider(borderCol),
                _buildSettingTile(
                  icon: Icons.insights_rounded,
                  iconColor: const Color(0xFF9C4D1E),
                  title: 'Your Vibe Insights',
                  subtitle: 'Creation trends, top vibes & weekly rhythm',
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () => context.push('/insights'),
                ),
                _buildDivider(borderCol),
                _buildSettingTile(
                  icon: Icons.notifications_active_outlined,
                  iconColor: const Color(0xFFE11D48),
                  title: 'Daily Streak Reminders',
                  subtitle: ref.watch(notificationEnabledProvider)
                      ? 'Scheduled daily to protect your streak'
                      : 'Paused',
                  trailing: Switch.adaptive(
                    value: ref.watch(notificationEnabledProvider),
                    onChanged: (enabled) async {
                      HapticFeedback.selectionClick();
                      await _setNotificationsEnabled(enabled);
                    },
                  ),
                  onTap: () => _setNotificationsEnabled(
                    !ref.read(notificationEnabledProvider),
                  ),
                ),
                _buildDivider(borderCol),
                _buildSettingTile(
                  icon: Icons.restore_rounded,
                  iconColor: const Color(0xFF0284C7),
                  title: 'Restore Purchases',
                  subtitle: kIsWeb
                      ? 'Available in the Android app via Google Play'
                      : 'Sync previous Google Play Pro subscription',
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () async {
                    HapticFeedback.lightImpact();
                    if (kIsWeb) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                              'Purchase restore is available on the Android app.'),
                        ),
                      );
                      return;
                    }
                    final billing = ref.read(billingServiceProvider);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text(
                              'Checking Google Play for active subscriptions...')),
                    );
                    await billing.restorePurchases();
                  },
                ),
              ],
            ),

            const SizedBox(height: 20),

            // 3. Support & Community Group Card
            _buildSectionLabel('Support & Community'),
            _buildSettingsGroup(
              isDark: isDark,
              borderCol: borderCol,
              children: [
                _buildSettingTile(
                  icon: Icons.card_giftcard_rounded,
                  iconColor: const Color(0xFFDB2777),
                  title: 'Refer & Earn Credits',
                  subtitle: 'Enter a friend\'s code or view your invite stats',
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () => ReferralModal.show(context),
                ),
                _buildDivider(borderCol),
                _buildSettingTile(
                  icon: Icons.share_rounded,
                  iconColor: const Color(0xFFD97706),
                  title: 'Share with Friends',
                  subtitle: 'Invite friends & earn +2 bonus credits each',
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () async {
                    HapticFeedback.selectionClick();
                    final messenger = ScaffoldMessenger.of(context);
                    final referralCode =
                        ref.read(preferencesServiceProvider).getReferralCode();
                    final link = ShareService.buildReferralLink(referralCode);
                    final text =
                        'I use ReplyVibe AI to craft witty replies and captions in seconds! Try it free: $link';
                    AnalyticsService.instance.logEvent('referral_shared');
                    if (kIsWeb) {
                      await Clipboard.setData(ClipboardData(text: text));
                      messenger.showSnackBar(
                        const SnackBar(
                            content: Text('Referral link copied to clipboard!')),
                      );
                      return;
                    }
                    try {
                      await ShareService.shareText(text);
                    } catch (_) {
                      await Clipboard.setData(ClipboardData(text: text));
                      messenger.showSnackBar(
                        const SnackBar(
                            content: Text('Referral link copied to clipboard!')),
                      );
                    }
                  },
                ),
                _buildDivider(borderCol),
                _buildSettingTile(
                  icon: Icons.help_outline_rounded,
                  iconColor: const Color(0xFF7C3AED),
                  title: 'Help & FAQ Center',
                  subtitle: 'Usage guides, billing questions, and tips',
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () => context.push('/help-support'),
                ),
                _buildDivider(borderCol),
                _buildSettingTile(
                  icon: Icons.chat_bubble_outline_rounded,
                  iconColor: const Color(0xFF059669),
                  title: 'Send Feedback',
                  subtitle: 'Request a feature or report an issue',
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: _showFeedbackDialog,
                ),
              ],
            ),

            const SizedBox(height: 20),

            // 4. Privacy & Data Controls Group Card
            _buildSectionLabel('Privacy & Legal'),
            _buildSettingsGroup(
              isDark: isDark,
              borderCol: borderCol,
              children: [
                _buildSettingTile(
                  icon: Icons.shield_outlined,
                  iconColor: const Color(0xFF475569),
                  title: 'Privacy Policy',
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () => context.push('/privacy-policy'),
                ),
                FutureBuilder<bool>(
                  future: _privacyOptionsRequiredFuture,
                  builder: (context, snapshot) {
                    if (snapshot.data != true) return const SizedBox.shrink();
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildDivider(borderCol),
                        _buildSettingTile(
                          icon: Icons.tune_rounded,
                          iconColor: const Color(0xFF475569),
                          title: 'Ad Privacy Options',
                          trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                          onTap: () => ref.read(adMobServiceProvider).showPrivacyOptionsForm(),
                        ),
                      ],
                    );
                  },
                ),
                _buildDivider(borderCol),
                _buildSettingTile(
                  icon: Icons.description_outlined,
                  iconColor: const Color(0xFF475569),
                  title: 'Terms of Service',
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () => context.push('/terms-of-service'),
                ),
                _buildDivider(borderCol),
                _buildSettingTile(
                  icon: Icons.auto_awesome_outlined,
                  iconColor: const Color(0xFF475569),
                  title: 'AI Processing Disclosure',
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () => context.push('/ai-disclosure'),
                ),
                _buildDivider(borderCol),
                _buildSettingTile(
                  icon: Icons.policy_outlined,
                  iconColor: const Color(0xFF475569),
                  title: 'Open Source Licenses',
                  trailing: const Icon(Icons.chevron_right_rounded, size: 20),
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: AppConfig.appName,
                    applicationVersion: AppConfig.appVersion,
                  ),
                ),
                _buildDivider(borderCol),
                _buildSettingTile(
                  icon: Icons.delete_outline_rounded,
                  iconColor: AppColors.error,
                  title: 'Delete My Data',
                  titleColor: AppColors.error,
                  subtitle:
                      'Clear all local history and erase server install key',
                  onTap: _handleDeleteAllData,
                ),
              ],
            ),

            // 5. Developer Options (Debug/Profile builds only — disabled in release)
            if (AppConfig.isDev && _developerModeUnlocked) ...[
              const SizedBox(height: 20),
              _buildSectionLabel('Developer Options (Debug)'),
              _buildSettingsGroup(
                isDark: isDark,
                borderCol: borderCol,
                children: [
                  _buildSettingTile(
                    icon: Icons.developer_mode_rounded,
                    iconColor: AppColors.amberGold,
                    title: 'API Server Endpoint',
                    subtitle: ref.watch(apiClientProvider).baseUrl,
                    trailing: const Icon(Icons.edit_outlined, size: 18),
                    onTap: _showServerEndpointDialog,
                  ),
                ],
              ),
            ],

            const SizedBox(height: 28),

            // 6. Clean App Footer
            GestureDetector(
              key: const Key('version_footer_gesture'),
              behavior: HitTestBehavior.opaque,
              onTap: _onVersionTapped,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Column(
                  children: [
                    Text(
                      '${AppConfig.appName} v${AppConfig.appVersion}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: mutedTextCol,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Crafted with care for creators',
                      style: TextStyle(
                        fontSize: 11,
                        color: mutedTextCol,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionLabel(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title.toUpperCase(),
        style: Theme.of(context).textTheme.titleMedium,
      ),
    );
  }

  Widget _buildSettingsGroup({
    required bool isDark,
    required Color borderCol,
    required List<Widget> children,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: context.surfaceBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: borderCol),
      ),
      child: Column(
        children: children,
      ),
    );
  }

  Widget _buildSettingTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    String? subtitle,
    Color? titleColor,
    Widget? trailing,
    required VoidCallback onTap,
  }) {
    return Builder(
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return TactileScale(
          pressedScale: 0.985,
          child: InkWell(
            onTap: () {
              HapticFeedback.lightImpact();
              onTap();
            },
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: iconColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: Icon(icon, color: isDark ? Color.lerp(iconColor, context.textPrimary, .55) : iconColor, size: 18),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: titleColor,
                          ),
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark
                                  ? AppColors.textSecondaryDark
                                  : AppColors.textSecondaryLight,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (trailing != null) trailing,
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDivider(Color color) {
    return Divider(
      height: 1,
      thickness: 0.8,
      indent: 64,
      endIndent: 16,
      color: color.withValues(alpha: 0.5),
    );
  }
}
