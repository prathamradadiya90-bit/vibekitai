import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/widgets/app_bottom_nav.dart';
import '../../../core/widgets/dribbble_widgets.dart';
import '../../../core/widgets/quota_badge.dart';
import '../../../core/widgets/weekly_activity_card.dart';
import '../../../core/config/app_config.dart';

/// Statistics & Vibe Insights screen implementing the Right Dribbble screen.
class VibeInsightsScreen extends ConsumerWidget {
  const VibeInsightsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isWide = AppNavigationScaffold.showsSidebar(context);
    final quota = ref.watch(quotaProvider);
    final totalCap = quota.isPro
        ? AppConfig.monthlyProCreditAllowance
        : AppConfig.defaultDailyCredits;
    final remaining =
        quota.isPro ? quota.proCreditsRemaining : quota.totalCreditsRemaining;
    final totalUsed = (totalCap - remaining).clamp(0, totalCap);
    final pct = totalCap == 0 ? 0 : ((totalUsed / totalCap) * 100).round();

    return AppNavigationScaffold(
      currentIndex: 1,
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            if (!isWide) ...[
              Container(
                color: context.scaffoldBg.withValues(alpha: 0.96),
                child: DribbbleTopBar(
                  trailing: const QuotaBadge(),
                  secondaryIcon: Icons.settings_outlined,
                  secondaryTooltip: 'Settings',
                  onSecondaryTap: () => context.go('/settings'),
                  primaryLabel: 'New draft',
                  onPrimaryTap: () => context.go('/home'),
                ),
              ),
              Divider(
                height: 1,
                color: context.borderCol.withValues(alpha: 0.55),
              ),
            ],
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
                          padding: EdgeInsets.fromLTRB(
                            isWide ? 4 : 18,
                            isWide ? 22 : 12,
                            isWide ? 4 : 18,
                            36,
                          ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('Your Vibe Insights',
                            style: Theme.of(context).textTheme.headlineMedium),
                        const SizedBox(height: 16),
                        const WeeklyActivityCard(showRecap: true),
                        const SizedBox(height: 18),
                        StatMetricCard(
                          backgroundColor: context.lavenderCard,
                          icon: Icons.auto_awesome_outlined,
                          title: 'Credits used',
                          badgeLabel: '$pct% Used',
                          value: '$totalUsed',
                          totalLabel: '/ $totalCap',
                          progress: totalCap == 0 ? 0 : totalUsed / totalCap,
                          meterColor: AppColors.periwinkle,
                        ),
                        const SizedBox(height: 22),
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
                                icon: Icons.forum_outlined,
                                circleColor: context.isDarkMode
                                    ? AppColors.pastelBlushDark
                                    : AppColors.blushPink
                                        .withValues(alpha: 0.45),
                                label: 'Templates',
                                onTap: () => context.go('/home'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: RecommendedToolTile(
                                icon: Icons.school_outlined,
                                circleColor: context.isDarkMode
                                    ? AppColors.pastelMistDark
                                    : AppColors.mistBlue
                                        .withValues(alpha: 0.45),
                                label: 'Aura Quiz',
                                onTap: () => context.push('/aura-radar'),
                              ),
                            ),
                          ],
                        ),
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
