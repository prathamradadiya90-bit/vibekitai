import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/widgets/adaptive_banner_widget.dart';
import '../../../core/widgets/app_bottom_nav.dart';
import '../../../core/widgets/dribbble_widgets.dart';
import '../../../core/widgets/weekly_activity_card.dart';
import '../../referrals/presentation/referral_modal.dart';
import '../providers/streak_provider.dart';

/// My Workspace & Statistics — implements the Center & Right Dribbble screens:
/// Mixed-weight `My Workspace` headline, pill tabs (`Overview`, `Streaks`, `Stats`),
/// Lavender Operations/Credits card with 10-block Periwinkle dashed meter,
/// Mist Blue XP/Streak card with 10-block Slate Blue dashed meter,
/// Diagonal-striped stacked bar Statistics chart, and `Recommended for you` tiles.
class StreakScreen extends ConsumerStatefulWidget {
  const StreakScreen({super.key});

  @override
  ConsumerState<StreakScreen> createState() => _StreakScreenState();
}

class _StreakScreenState extends ConsumerState<StreakScreen> {
  int _selectedTab = 0; // 0 = Overview, 1 = Streaks, 2 = Statistics
  bool _isWatchingFreezeAd = false;

  Future<void> _watchAdForStreakFreeze() async {
    if (_isWatchingFreezeAd) return;
    final messenger = ScaffoldMessenger.of(context);
    if (kIsWeb && !kDebugMode) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Rewarded ads are only available on mobile.'),
        ),
      );
      return;
    }

    setState(() => _isWatchingFreezeAd = true);
    try {
      final adMob = ref.read(adMobServiceProvider);
      final apiClient = ref.read(apiClientProvider);
      final notifier = ref.read(streakProvider.notifier);
      final userId = ref.read(preferencesServiceProvider).getAppInstanceId();
      String? nonce;
      try {
        nonce = await apiClient.requestAdNonce(purpose: 'streak_freeze');
      } on ApiException catch (e) {
        if (mounted) {
          messenger.showSnackBar(SnackBar(content: Text(e.message)));
        }
        return;
      }
      if (!mounted) return;

      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final rewardId = 'frz_$timestamp';
      final closed = Completer<bool>();
      Future<bool>? claimFuture;
      bool handledPostClose = false;

      void notifyResult(bool ok) {
        if (!mounted) return;
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              ok
                  ? '+1 Streak Freeze added!'
                  : (notifier.lastError ??
                      'Could not verify streak freeze reward. Please try again.'),
            ),
          ),
        );
      }

      final shown = await adMob.showRewardedAd(
        userId: userId,
        customData: jsonEncode({
          'userId': userId,
          if (nonce != null) 'nonce': nonce,
          'rewardId': rewardId,
          'purpose': 'streak_freeze',
          'timestamp': timestamp,
        }),
        onRewardEarned: (_) {
          claimFuture ??= notifier
              .earnFreeze(retryForSsv: true)
              .catchError((_) => false);
          if (handledPostClose) {
            claimFuture!.then(notifyResult);
          }
        },
        onAdClosed: () {
          if (!closed.isCompleted) closed.complete(true);
        },
        onAdFailed: () {
          if (!closed.isCompleted) closed.complete(false);
        },
      );
      if (!shown || !await closed.future) {
        if (mounted) {
          messenger.showSnackBar(
            const SnackBar(
              content: Text('No ad available right now. Please try again shortly.'),
            ),
          );
        }
        return;
      }
      if (claimFuture != null) {
        final ok = await claimFuture!;
        handledPostClose = true;
        notifyResult(ok);
      } else {
        handledPostClose = true;
      }
    } catch (_) {
      if (mounted) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Could not load the ad. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isWatchingFreezeAd = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWide = AppNavigationScaffold.showsSidebar(context);
    final streak = ref.watch(streakProvider);
    final quota = ref.watch(quotaProvider);
    final notifsEnabled = ref.watch(notificationEnabledProvider);

    final totalCredits = quota.isPro
        ? AppConfig.monthlyProCreditAllowance
        : AppConfig.defaultDailyCredits;
    final remainingCredits = quota.isPro
        ? quota.proCreditsRemaining
        : quota.freeCreditsRemaining;
    final usedCredits = (totalCredits - remainingCredits).clamp(0, totalCredits);
    final creditsPct =
        totalCredits == 0 ? 0 : ((usedCredits / totalCredits) * 100).round();
    final bonusNote = quota.rewardedCreditsRemaining > 0
        ? ' (+${quota.rewardedCreditsRemaining} bonus)'
        : '';

    final xpInLevel = streak.totalXp % 100;
    final xpPct = xpInLevel.clamp(0, 100);

    const tabs = ['Workspace', 'Streaks', 'Statistics'];

    return AppNavigationScaffold(
      currentIndex: 1,
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            DribbbleTopBar(showMenu: !isWide),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.symmetric(horizontal: isWide ? 28 : 0),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 820),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: EdgeInsets.symmetric(
                              horizontal: isWide ? 4 : 18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SizedBox(height: 12),
                        // Mixed-Weight Headline matching `My Organization`
                        MixedWeightHeadline(
                          fontSize: isWide ? 34 : 29,
                          segments: const [
                            ('My ', false),
                            ('Workspace', true),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Rounded Pill Tabs matching `Organization | Teams | Users`
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (int i = 0; i < tabs.length; i++) ...[
                                if (i > 0) const SizedBox(width: 8),
                                Material(
                                  color: _selectedTab == i
                                      ? context.activeInk
                                      : context.neutralPill,
                                  borderRadius: BorderRadius.circular(999),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(999),
                                    onTap: () =>
                                        setState(() => _selectedTab = i),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 18,
                                        vertical: 10,
                                      ),
                                      child: Text(
                                        tabs[i],
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: _selectedTab == i
                                              ? context.activeOnInk
                                              : context.textPrimary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        if (_selectedTab == 0 || _selectedTab == 1) ...[
                          // LAVENDER METRIC CARD (like `Operations` in Dribbble shot)
                          StatMetricCard(
                            backgroundColor: context.lavenderCard,
                            icon: Icons.auto_awesome_outlined,
                            title: quota.isPro
                                ? 'Pro Generations'
                                : 'Daily Credits',
                            badgeLabel: '$creditsPct% Used',
                            value: '$usedCredits',
                            totalLabel: '/ $totalCredits$bonusNote',
                            progress:
                                totalCredits == 0 ? 0 : usedCredits / totalCredits,
                            meterColor: AppColors.periwinkle,
                            onTap: () => context.push('/paywall'),
                          ),
                          const SizedBox(height: 14),

                          // MIST BLUE METRIC CARD (like `Data transfer` in Dribbble shot)
                          StatMetricCard(
                            backgroundColor: context.mistCard,
                            icon: Icons.swap_horiz_rounded,
                            title: 'Level ${streak.level} Progress',
                            badgeLabel: '$xpPct% Done',
                            value: '$xpInLevel',
                            totalLabel: '/ 100 XP',
                            progress: xpInLevel / 100,
                            meterColor: context.isDarkMode
                                ? const Color(0xFF7B98AC)
                                : AppColors.mistBlue,
                          ),
                          const SizedBox(height: 14),

                          // Compact Streak & Freeze Blush Card
                          StatMetricCard(
                            backgroundColor: context.blushCard,
                            icon: Icons.local_fire_department_outlined,
                            title: streak.isBroken
                                ? 'Streak broken'
                                : 'Active Streak',
                            badgeLabel:
                                '${streak.freezeCount} ${streak.freezeCount == 1 ? 'Freeze' : 'Freezes'}',
                            value: '${streak.currentStreak}',
                            totalLabel: streak.isBroken
                                ? '${streak.currentStreak == 1 ? 'day' : 'days'} · Generate to restart'
                                : '${streak.currentStreak == 1 ? 'day' : 'days'} (best ${streak.longestStreak})',
                            progress: streak.currentStreak == 0
                                ? 0
                                : (streak.currentStreak /
                                        (streak.currentStreak < 7
                                            ? 7
                                            : streak.currentStreak < 14
                                                ? 14
                                                : (streak.longestStreak > 0
                                                    ? streak.longestStreak
                                                    : streak.currentStreak)))
                                    .clamp(0.08, 1.0),
                            meterColor: context.isDarkMode
                                ? const Color(0xFFD88EA9)
                                : AppColors.blushPink,
                          ),
                          const SizedBox(height: 16),

                          // Reminder toggle pill card
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 14,
                            ),
                            decoration: BoxDecoration(
                              color: context.surfaceBg,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: context.borderCol.withValues(alpha: 0.7),
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: context.neutralPill,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.notifications_none_rounded,
                                    size: 19,
                                    color: context.textPrimary,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Daily streak reminder',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: context.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        'Gentle nudge before midnight UTC',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: context.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Switch.adaptive(
                                  value: notifsEnabled,
                                  activeThumbColor: context.activeOnInk,
                                  activeTrackColor: context.activeInk,
                                  onChanged: (val) async {
                                    final notifications =
                                        ref.read(notificationServiceProvider);
                                    if (val) {
                                      final granted = await notifications
                                          .requestPermission();
                                      if (!mounted) return;
                                      if (!granted) {
                                        ScaffoldMessenger.of(this.context)
                                            .showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                                'Enable notification permission in device settings to turn on reminders.'),
                                          ),
                                        );
                                        return;
                                      }
                                      await notifications
                                          .scheduleDailyStreakReminder();
                                    } else {
                                      await notifications.cancelAll();
                                    }
                                    ref
                                        .read(notificationEnabledProvider
                                            .notifier)
                                        .state = val;
                                    await ref
                                        .read(preferencesServiceProvider)
                                        .setNotificationsEnabled(val);
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          // Milestones & Freeze Claiming (surfaces Day 3/7/14/30 rewards & freezes)
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: context.surfaceBg,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: context.borderCol.withValues(alpha: 0.7),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Milestones & Freezes',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w700,
                                          color: context.textPrimary,
                                        ),
                                      ),
                                    ),
                                    if (streak.freezeCount < 2)
                                      TextButton.icon(
                                        onPressed: _isWatchingFreezeAd
                                            ? null
                                            : _watchAdForStreakFreeze,
                                        icon: Icon(
                                            _isWatchingFreezeAd
                                                ? Icons.hourglass_top_rounded
                                                : Icons.ac_unit_rounded,
                                            size: 16),
                                        label: const Text('+1 Freeze'),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    for (final (day, label) in const [
                                      (3, 'Day 3 · +1 Credit'),
                                      (7, 'Day 7 · Aura Template'),
                                      (14, 'Day 14 · Cyberpunk'),
                                      (30, 'Day 30 · +2 Credits'),
                                    ])
                                      ActionChip(
                                        avatar: Icon(
                                          streak.isMilestoneClaimed(day)
                                              ? Icons.check_circle_rounded
                                              : (streak.currentStreak >= day
                                                  ? Icons.card_giftcard_rounded
                                                  : Icons.lock_outline_rounded),
                                          size: 16,
                                        ),
                                        label: Text(label),
                                        onPressed: streak
                                                    .isMilestoneClaimed(day) ||
                                                streak.currentStreak < day
                                            ? null
                                            : () async {
                                                final ok = await ref
                                                    .read(streakProvider
                                                        .notifier)
                                                    .claimMilestone(day);
                                                if (!context.mounted) return;
                                                ScaffoldMessenger.of(context)
                                                    .showSnackBar(
                                                  SnackBar(
                                                    content: Text(ok
                                                        ? 'Day $day reward claimed!'
                                                        : 'Could not claim Day $day reward right now.'),
                                                  ),
                                                );
                                              },
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],

                        if (_selectedTab == 0 || _selectedTab == 2) ...[
                          SizedBox(height: _selectedTab == 0 ? 24 : 0),
                          // SIGNATURE STATISTICS BAR CHART (Right Dribbble Screen!)
                          const WeeklyActivityCard(),
                        const SizedBox(height: 22),

                          // RECOMMENDED FOR YOU (exact 2-column Dribbble layout)
                          Text(
                            'Recommended for you',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                              color: context.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: RecommendedToolTile(
                                  icon: Icons.bolt_outlined,
                                  circleColor: context.isDarkMode
                                      ? AppColors.pastelBlushDark
                                      : AppColors.blushPink
                                          .withValues(alpha: 0.45),
                                  label: 'Daily Spark',
                                  onTap: () => context.push('/challenge'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: RecommendedToolTile(
                                  icon: Icons.workspace_premium_outlined,
                                  circleColor: context.isDarkMode
                                      ? AppColors.pastelMistDark
                                      : AppColors.mistBlue
                                          .withValues(alpha: 0.45),
                                  label: 'Achievements',
                                  onTap: () => context.push('/achievements'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          RecommendedToolTile(
                            icon: Icons.card_giftcard_rounded,
                            circleColor: context.lavenderCard,
                            label: 'Invite Friends · +2 Credits Each',
                            onTap: () => ReferralModal.show(context),
                          ),
                        ],
                        const SizedBox(height: 18),
                        const AdaptiveBannerWidget(),
                        const SizedBox(height: 36),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
            ),
          ],
        ),
      ),
    );
  }
}
