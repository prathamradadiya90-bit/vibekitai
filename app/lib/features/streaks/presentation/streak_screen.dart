import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/config/app_config.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/widgets/app_bottom_nav.dart';
import '../../../core/widgets/dribbble_widgets.dart';
import '../../../core/widgets/quota_badge.dart';
import '../../../core/widgets/weekly_activity_card.dart';
import '../providers/streak_provider.dart';

final notificationEnabledProvider = StateProvider<bool>((ref) {
  return ref.read(preferencesServiceProvider).getNotificationsEnabled();
});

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

  @override
  Widget build(BuildContext context) {
    final isWide = AppNavigationScaffold.showsSidebar(context);
    final streak = ref.watch(streakProvider);
    final quota = ref.watch(quotaProvider);
    final notifsEnabled = ref.watch(notificationEnabledProvider);

    final totalCredits =
        quota.isPro ? AppConfig.monthlyProCreditAllowance : AppConfig.defaultDailyCredits;
    final remainingCredits =
        quota.isPro ? quota.proCreditsRemaining : quota.totalCreditsRemaining;
    final usedCredits = (totalCredits - remainingCredits).clamp(0, totalCredits);
    final creditsPct =
        totalCredits == 0 ? 0 : ((usedCredits / totalCredits) * 100).round();

    final xpInLevel = streak.totalXp % 100;
    final xpPct = xpInLevel.clamp(0, 100);

    const tabs = ['Workspace', 'Streaks', 'Statistics'];

    return AppNavigationScaffold(
      currentIndex: 1,
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            // Static Top Bar (stays pinned on scroll)
            Container(
              color: context.scaffoldBg.withValues(alpha: 0.96),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 820),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: isWide ? 28 : 0),
                    child: !isWide
                        ? DribbbleTopBar(
                            trailing: const QuotaBadge(),
                            secondaryIcon: Icons.settings_outlined,
                            secondaryTooltip: 'Settings',
                            onSecondaryTap: () => context.go('/settings'),
                            primaryLabel: 'New draft',
                            onPrimaryTap: () => context.go('/home'),
                          )
                        : Padding(
                            padding: const EdgeInsets.fromLTRB(4, 14, 4, 10),
                            child: Row(
                              children: [
                                const Spacer(),
                                const QuotaBadge(),
                                const SizedBox(width: 8),
                                CircularTopIconButton(
                                  icon: Icons.settings_outlined,
                                  tooltip: 'Settings',
                                  onTap: () => context.go('/settings'),
                                ),
                                const SizedBox(width: 8),
                                SoftPillActionButton(
                                  label: 'New draft',
                                  onTap: () => context.go('/home'),
                                ),
                              ],
                            ),
                          ),
                  ),
                ),
              ),
            ),
            Divider(
              height: 1,
              color: context.borderCol.withValues(alpha: 0.55),
            ),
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
                                        style: GoogleFonts.plusJakartaSans(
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
                            totalLabel: '/ $totalCredits',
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
                            title: 'Active Streak',
                            badgeLabel: '${streak.freezeCount} Freezes',
                            value: '${streak.currentStreak}',
                            totalLabel:
                                'days (best ${streak.longestStreak})',
                            progress: streak.longestStreak == 0
                                ? (streak.currentStreak > 0 ? 0.3 : 0.1)
                                : (streak.currentStreak /
                                        streak.longestStreak)
                                    .clamp(0.1, 1.0),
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
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: context.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        'Gentle nudge before midnight UTC',
                                        style: GoogleFonts.plusJakartaSans(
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
                        ],

                        if (_selectedTab == 0 || _selectedTab == 2) ...[
                          SizedBox(height: _selectedTab == 0 ? 24 : 0),
                          // SIGNATURE STATISTICS BAR CHART (Right Dribbble Screen!)
                          const WeeklyActivityCard(),
                        const SizedBox(height: 22),

                          // RECOMMENDED FOR YOU (exact 2-column Dribbble layout)
                          Text(
                            'Recommended for you',
                            style: GoogleFonts.plusJakartaSans(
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
                        ],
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
