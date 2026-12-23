import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../constants/app_colors.dart';
import '../constants/app_typography.dart';
import '../providers/app_providers.dart';
import '../../features/streaks/providers/streak_provider.dart';
import 'dribbble_widgets.dart';
import 'nav_icons.dart';

class _NavEntry {
  final String route;
  final String label;
  final NavIconKind icon;

  const _NavEntry({
    required this.route,
    required this.label,
    required this.icon,
  });
}

/// Soft Pastel Automation navigation system:
/// - Desktop (`>= 860px`): sleek white rounded sidebar with black pill active
///   indicators, `+ New draft` soft pill button, and live Lavender meter card.
/// - Mobile (`< 860px`): clean rounded floating pill bottom navigation bar.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({super.key, required this.currentIndex});

  final int currentIndex;

  static const _primaryRoutes = [
    '/home',
    '/studio',
    '/card-maker',
    '/settings',
  ];

  static const _mobileDestinations = [
    _NavEntry(
      route: '/home',
      label: 'Compose',
      icon: NavIconKind.compose,
    ),
    _NavEntry(
      route: '/streaks',
      label: 'Stats',
      icon: NavIconKind.stats,
    ),
    _NavEntry(
      route: '/card-maker',
      label: 'Cards',
      icon: NavIconKind.cards,
    ),
    _NavEntry(
      route: '/history',
      label: 'Library',
      icon: NavIconKind.library,
    ),
  ];

  void _navigateTo(BuildContext context, String route) {
    final router = GoRouter.maybeOf(context);
    if (router == null) return;
    final currentPath = router.routerDelegate.currentConfiguration.uri.path;
    if (currentPath == route) return;
    HapticFeedback.selectionClick();
    router.go(route);
  }

  String _selectedRoute(BuildContext context) {
    final path = GoRouter.maybeOf(context) == null
        ? _primaryRoutes[currentIndex.clamp(0, 3)]
        : GoRouterState.of(context).uri.path;
    return switch (path) {
      '/studio' ||
      '/reply-studio' ||
      '/caption-lab' ||
      '/bio-lab' ||
      '/vibe-check' =>
        '/home',
      _ => path,
    };
  }

  Widget buildRail(BuildContext context) {
    return _PastelSidebar(
      selectedRoute: _selectedRoute(context),
      onNavigate: (route) => _navigateTo(context, route),
    );
  }

  @override
  Widget build(BuildContext context) {
    final route = _selectedRoute(context);
    final selectedRoute = route == '/insights' ? '/streaks' : route;

    return SafeArea(
      top: false,
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Container(
              height: 70,
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: context.surfaceBg,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                    color: context.borderCol.withValues(alpha: 0.55)),
                boxShadow: context.isDarkMode
                    ? null
                    : [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (int i = 0; i < _mobileDestinations.length; i++)
                    Expanded(
                        child: _FloatingPillNavItem(
                      entry: _mobileDestinations[i],
                      selected: _mobileDestinations[i].route == selectedRoute,
                      onTap: () => _navigateTo(
                        context,
                        _mobileDestinations[i].route,
                      ),
                    )),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FloatingPillNavItem extends StatelessWidget {
  const _FloatingPillNavItem({
    required this.entry,
    required this.selected,
    required this.onTap,
  });

  final _NavEntry entry;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? context.activeInk : Colors.transparent,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          alignment: Alignment.center,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            NavVectorIcon(
                kind: entry.icon,
                active: selected,
                size: 19,
                color: selected ? context.activeOnInk : context.textMuted),
            const SizedBox(height: 2),
            Text(entry.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color:
                        selected ? context.activeOnInk : context.textPrimary)),
          ]),
        ),
      ),
    );
  }
}

class _PastelSidebar extends StatelessWidget {
  const _PastelSidebar({
    required this.selectedRoute,
    required this.onNavigate,
  });

  final String selectedRoute;
  final ValueChanged<String> onNavigate;

  static const _mainItems = [
    _NavEntry(
      route: '/home',
      label: 'Compose',
      icon: NavIconKind.compose,
    ),
    _NavEntry(
      route: '/streaks',
      label: 'My Workspace',
      icon: NavIconKind.stats,
    ),
    _NavEntry(
      route: '/history',
      label: 'Library',
      icon: NavIconKind.library,
    ),
    _NavEntry(
      route: '/card-maker',
      label: 'Card Studio',
      icon: NavIconKind.cards,
    ),
  ];

  static const _exploreItems = [
    _NavEntry(
      route: '/challenge',
      label: 'Daily Spark',
      icon: NavIconKind.spark,
    ),
    _NavEntry(
      route: '/aura-radar',
      label: 'Aura Quiz',
      icon: NavIconKind.radar,
    ),
    _NavEntry(
      route: '/achievements',
      label: 'Achievements',
      icon: NavIconKind.award,
    ),
    _NavEntry(
      route: '/insights',
      label: 'Statistics',
      icon: NavIconKind.insights,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final hasScope =
        context.findAncestorWidgetOfExactType<UncontrolledProviderScope>() !=
            null;

    return Container(
      width: 256,
      color: context.surfaceBg,
      child: SafeArea(
        right: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Brand header matching the circular `=` button vibe
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 16, 14),
              child: InkWell(
                onTap: () => onNavigate('/home'),
                borderRadius: BorderRadius.circular(999),
                child: Row(
                  children: [
                    CircularMenuButton(
                      onTap: () => showAppNavigationSheet(context),
                    ),
                    const SizedBox(width: 12),
                    const Flexible(
                        child: MixedWeightHeadline(
                      segments: [('Reply', false), ('Vibe', true)],
                      fontSize: 19,
                    )),
                  ],
                ),
              ),
            ),

            // Soft pill "+ New scenario / draft" CTA
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: SoftPillActionButton(
                label: 'New draft',
                onTap: () => onNavigate('/home'),
              ),
            ),

            // Nav lists
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                children: [
                  for (final entry in _mainItems)
                    _SidebarPillItem(
                      entry: entry,
                      selected: selectedRoute == entry.route,
                      trailing: (hasScope && entry.route == '/streaks')
                          ? const _SidebarStreakPill()
                          : null,
                      onTap: () => onNavigate(entry.route),
                    ),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                    child: Text(
                      'Recommended',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: context.textMuted,
                      ),
                    ),
                  ),
                  for (final entry in _exploreItems)
                    _SidebarPillItem(
                      entry: entry,
                      selected: selectedRoute == entry.route,
                      onTap: () => onNavigate(entry.route),
                    ),
                ],
              ),
            ),

            // Bottom Pastel Operations Quota Card + Settings + Theme Toggle
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (hasScope)
                    _SidebarMeterCard(
                      onTap: () => onNavigate('/paywall'),
                    ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _SidebarPillItem(
                          entry: const _NavEntry(
                            route: '/settings',
                            label: 'Settings',
                            icon: NavIconKind.settings,
                          ),
                          selected: selectedRoute == '/settings',
                          onTap: () => onNavigate('/settings'),
                        ),
                      ),
                      if (hasScope) const SizedBox(width: 6),
                      if (hasScope) const _SidebarThemeCircle(),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SidebarPillItem extends StatelessWidget {
  const _SidebarPillItem({
    required this.entry,
    required this.selected,
    required this.onTap,
    this.trailing,
  });

  final _NavEntry entry;
  final bool selected;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: selected ? context.activeInk : Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(999),
          hoverColor: context.neutralPill,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                NavVectorIcon(
                  kind: entry.icon,
                  active: selected,
                  size: 18,
                  color: selected ? context.activeOnInk : context.textSecondary,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    entry.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      letterSpacing: -0.15,
                      color: selected
                          ? context.activeOnInk
                          : context.textSecondary,
                    ),
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SidebarStreakPill extends ConsumerWidget {
  const _SidebarStreakPill();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final streak = ref.watch(streakProvider);
    if (streak.currentStreak <= 0) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.blushPink,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '${streak.currentStreak}d',
        style: GoogleFonts.plusJakartaSans(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: AppColors.ink,
          fontFeatures: AppTypography.tabularFigures,
        ),
      ),
    );
  }
}

class _SidebarMeterCard extends ConsumerWidget {
  const _SidebarMeterCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quota = ref.watch(quotaProvider);
    final total = quota.isPro ? 200 : 3;
    final remaining =
        quota.isPro ? quota.proCreditsRemaining : quota.totalCreditsRemaining;
    final used = (total - remaining).clamp(0, total);
    final pctUsed = total == 0 ? 0 : ((used / total) * 100).round();

    return Material(
      color: context.lavenderCard,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      quota.isPro ? 'Pro Credits' : 'Daily Credits',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: context.textPrimary,
                      ),
                    ),
                  ),
                  BlackStatPill(label: '$pctUsed% Used'),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '$remaining',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 26,
                      fontWeight: FontWeight.w600,
                      color: context.textPrimary,
                      height: 1,
                      fontFeatures: AppTypography.tabularFigures,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    '/ $total left',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      color: context.textMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SegmentedPillMeter(
                progress: total == 0 ? 0 : (used / total),
                activeColor: AppColors.periwinkle,
                segments: 8,
                height: 18,
                gap: 3,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarThemeCircle extends ConsumerWidget {
  const _SidebarThemeCircle();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = context.isDarkMode;
    return CircularTopIconButton(
      icon: isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
      tooltip: isDark ? 'Switch to light mode' : 'Switch to dark mode',
      onTap: () => ref.read(themeModeProvider.notifier).toggleTheme(Theme.of(context).brightness),
    );
  }
}

/// Top-level adaptive scaffold pairing the desktop pastel sidebar
/// with the mobile floating pill navigation bar over the dot-grid canvas.
class AppNavigationScaffold extends StatelessWidget {
  const AppNavigationScaffold({
    super.key,
    required this.currentIndex,
    required this.body,
    this.appBar,
    this.backgroundColor,
  });

  final int currentIndex;
  final Widget body;
  final PreferredSizeWidget? appBar;
  final Color? backgroundColor;

  static bool showsSidebar(BuildContext context) {
    final viewport = MediaQuery.sizeOf(context);
    return viewport.width >= 860 && viewport.height >= 480;
  }

  @override
  Widget build(BuildContext context) {
    final wide = showsSidebar(context);
    final navigation = AppBottomNav(currentIndex: currentIndex);
    final edgeColor = wide ? context.surfaceBg : context.scaffoldBg;
    return Row(
      children: [
        if (wide) Material(child: navigation.buildRail(context)),
        Expanded(
          key: const ValueKey('workspace'),
          child: DotGridBackground(
            child: Scaffold(
              backgroundColor: backgroundColor ?? Colors.transparent,
              appBar: appBar,
              body: Stack(
                fit: StackFit.expand,
                children: [
                  body,
                  PositionedDirectional(
                    start: 0,
                    end: wide ? null : 0,
                    top: wide ? 0 : null,
                    bottom: 0,
                    width: wide ? 24 : null,
                    height: wide ? null : 18,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: wide
                                ? AlignmentDirectional.centerStart
                                : Alignment.bottomCenter,
                            end: wide
                                ? AlignmentDirectional.centerEnd
                                : Alignment.topCenter,
                            colors: [
                              edgeColor,
                              edgeColor.withValues(alpha: 0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              bottomNavigationBar: wide
                  ? null
                  : ColoredBox(color: context.scaffoldBg, child: navigation),
            ),
          ),
        ),
      ],
    );
  }
}
