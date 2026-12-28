import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../constants/app_colors.dart';
import '../constants/app_typography.dart';
import '../providers/app_providers.dart';
import '../../features/streaks/providers/streak_provider.dart';
import 'nav_icons.dart';
import 'quota_badge.dart';

/// Subtle repeating dot-grid canvas texture matching the Dribbble reference.
/// Uses a single batched [ui.PointMode.points] draw call isolated behind a
/// [RepaintBoundary] so scrolling and animations never repaint the grid.
class DotGridBackground extends StatelessWidget {
  const DotGridBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: context.scaffoldBg,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  isComplex: true,
                  willChange: false,
                  painter: _DotGridPainter(color: context.dotColor),
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _DotGridPainter extends CustomPainter {
  _DotGridPainter({required this.color});

  final Color color;
  Size? _cachedSize;
  List<Offset> _cachedPoints = const [];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    const spacing = 22.0;
    if (_cachedSize != size) {
      _cachedSize = size;
      final points = <Offset>[];
      for (double y = spacing / 2; y < size.height; y += spacing) {
        for (double x = spacing / 2; x < size.width; x += spacing) {
          points.add(Offset(x, y));
        }
      }
      _cachedPoints = points;
    }
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    canvas.drawPoints(ui.PointMode.points, _cachedPoints, paint);
  }

  @override
  bool shouldRepaint(covariant _DotGridPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Signature mixed-weight headline (e.g. `Start ` + **Drafting** + ` in Minutes`).
class MixedWeightHeadline extends StatelessWidget {
  const MixedWeightHeadline({
    super.key,
    required this.segments,
    this.fontSize = 28,
    this.textAlign = TextAlign.start,
  });

  /// Each tuple is `(text, isBold)`.
  final List<(String, bool)> segments;
  final double fontSize;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    return RichText(
      textAlign: textAlign,
      text: TextSpan(
        style: TextStyle(
          fontSize: fontSize,
          height: 1.18,
          letterSpacing: -0.7,
          color: context.textPrimary,
        ),
        children: [
          for (final (text, isBold) in segments)
            TextSpan(
              text: text,
              style: TextStyle(
                fontWeight: isBold ? FontWeight.w700 : FontWeight.w400,
              ),
            ),
        ],
      ),
    );
  }
}

/// A message bubble with menu lines opens the ReplyVibe navigation.
class CircularMenuButton extends StatelessWidget {
  const CircularMenuButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton.filled(
      tooltip: 'Open navigation',
      onPressed: onTap,
      icon: const Icon(Icons.chat_outlined),
      style: IconButton.styleFrom(
        backgroundColor: context.activeInk,
        foregroundColor: context.activeOnInk,
        minimumSize: const Size.square(48),
      ),
    );
  }
}

/// Signature circular outline/soft icon button (Search / Settings).
class CircularTopIconButton extends StatelessWidget {
  const CircularTopIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final btn = Material(
      color: context.surfaceBg,
      shape: CircleBorder(side: BorderSide(color: context.borderCol)),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(icon, size: 19, color: context.textPrimary),
        ),
      ),
    );
    return tooltip != null ? Tooltip(message: tooltip!, child: btn) : btn;
  }
}

/// Soft neutral pill action button.
class SoftPillActionButton extends StatelessWidget {
  const SoftPillActionButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon = Icons.add_rounded,
  });

  final String label;
  final VoidCallback onTap;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.neutralPill,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: context.textPrimary),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: context.textPrimary,
                  letterSpacing: -0.15,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pinned workspace header. Wide layouts already have a menu in the sidebar.
class DribbbleTopBar extends StatelessWidget {
  const DribbbleTopBar({super.key, this.showMenu = true, this.maxWidth = 820});

  final bool showMenu;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.scaffoldBg,
        border: Border(
          bottom: BorderSide(color: context.borderCol.withValues(alpha: .55)),
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
            child: Row(
              children: [
                if (showMenu)
                  CircularMenuButton(
                    onTap: () => showAppNavigationSheet(context),
                  ),
                const Spacer(),
                const QuotaBadge(),
                const SizedBox(width: 8),
                CircularTopIconButton(
                  icon: Icons.settings_outlined,
                  tooltip: 'Settings',
                  onTap: () => context.go('/settings'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Signature dark capsule pill (`72% Used`, `32% Used`, `Active`).
class BlackStatPill extends StatelessWidget {
  const BlackStatPill({
    super.key,
    required this.label,
    this.color,
    this.textColor,
  });

  final String label;
  final Color? color;
  final Color? textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color ?? context.activeInk,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: textColor ?? context.activeOnInk,
          fontFeatures: AppTypography.tabularFigures,
        ),
      ),
    );
  }
}

/// Signature 10-block vertical rounded pill progress meter with dashed empty slots.
class SegmentedPillMeter extends StatelessWidget {
  const SegmentedPillMeter({
    super.key,
    required this.progress,
    required this.activeColor,
    this.segments = 10,
    this.height = 38,
    this.gap = 4,
  });

  final double progress;
  final Color activeColor;
  final int segments;
  final double height;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final filledCount = (progress.clamp(0.0, 1.0) * segments).round();
    final outlineColor = context.dashedOutline;

    return SizedBox(
      height: height,
      child: Row(
        children: [
          for (int i = 0; i < segments; i++) ...[
            if (i > 0) SizedBox(width: gap),
            Expanded(
              child: i < filledCount
                  ? Container(
                      decoration: BoxDecoration(
                        color: activeColor,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    )
                  : CustomPaint(
                      painter: _DashedRoundedRectPainter(
                        color: outlineColor,
                        radius: 10,
                      ),
                      child: const SizedBox.expand(),
                    ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DashedRoundedRectPainter extends CustomPainter {
  _DashedRoundedRectPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(radius),
        ),
      );
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final next = math.min(distance + 3.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += 5.5;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRoundedRectPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Signature Pastel Stat Metric Card (Lavender / Mist Blue / Blush).
class StatMetricCard extends StatelessWidget {
  const StatMetricCard({
    super.key,
    required this.backgroundColor,
    required this.icon,
    required this.title,
    required this.badgeLabel,
    required this.value,
    required this.totalLabel,
    required this.progress,
    required this.meterColor,
    this.onTap,
  });

  final Color backgroundColor;
  final IconData icon;
  final String title;
  final String badgeLabel;
  final String value;
  final String totalLabel;
  final double progress;
  final Color meterColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: context.surfaceBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 18, color: context.textPrimary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: context.textPrimary,
                    letterSpacing: -0.25,
                  ),
                ),
              ),
              BlackStatPill(label: badgeLabel),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: AppTypography.metricBig(color: context.textPrimary),
              ),
              const SizedBox(width: 8),
              Text(
                totalLabel,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: context.textMuted,
                  fontFeatures: AppTypography.tabularFigures,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          SegmentedPillMeter(
            progress: progress,
            activeColor: meterColor,
          ),
        ],
      ),
    );

    if (onTap == null) return card;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(28),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(28),
        child: card,
      ),
    );
  }
}

/// Signature Scalloped circular usage badge (`Used 1066` in the Dribbble shot).
class ScallopedBadge extends StatelessWidget {
  const ScallopedBadge({
    super.key,
    required this.topLine,
    required this.bottomLine,
  });

  final String topLine;
  final String bottomLine;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _ScallopedSealPainter(
        fillColor: context.surfaceBg.withValues(alpha: 0.72),
        borderColor: context.dashedOutline,
      ),
      child: SizedBox(
        width: 48,
        height: 48,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              topLine,
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w500,
                color: context.textMuted,
                height: 1.05,
              ),
            ),
            Text(
              bottomLine,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: context.textPrimary,
                height: 1.15,
                fontFeatures: AppTypography.tabularFigures,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScallopedSealPainter extends CustomPainter {
  _ScallopedSealPainter({required this.fillColor, required this.borderColor});

  final Color fillColor;
  final Color borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseR = size.width / 2 - 2.5;
    const lobes = 16;
    final path = Path();
    for (int i = 0; i <= 180; i++) {
      final angle = (i / 180) * math.pi * 2;
      final r = baseR + math.sin(angle * lobes) * 1.4;
      final pt = Offset(
        center.dx + math.cos(angle) * r,
        center.dy + math.sin(angle) * r,
      );
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = fillColor);
    canvas.drawPath(
      path,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(covariant _ScallopedSealPainter oldDelegate) =>
      oldDelegate.fillColor != fillColor ||
      oldDelegate.borderColor != borderColor;
}

/// Signature Pastel Template Card with dual white circular icons + scalloped
/// badge + crisp white pill `Start ▷` button.
class TemplateActionCard extends StatelessWidget {
  const TemplateActionCard({
    super.key,
    required this.backgroundColor,
    required this.topIcon,
    required this.topIconColor,
    required this.bottomIcon,
    required this.bottomIconColor,
    required this.title,
    required this.description,
    required this.badgeTop,
    required this.badgeBottom,
    required this.actionLabel,
    required this.onStart,
  });

  final Color backgroundColor;
  final IconData topIcon;
  final Color topIconColor;
  final IconData bottomIcon;
  final Color bottomIconColor;
  final String title;
  final String description;
  final String badgeTop;
  final String badgeBottom;
  final String actionLabel;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(28),
      child: InkWell(
        onTap: onStart,
        borderRadius: BorderRadius.circular(28),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Stacked pair of circular white icon badges
              Column(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: context.surfaceBg,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(topIcon, size: 22, color: topIconColor),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: context.surfaceBg,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(bottomIcon, size: 22, color: bottomIconColor),
                  ),
                ],
              ),
              const SizedBox(width: 16),
              // Title, description & footer actions
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                        letterSpacing: -0.3,
                        color: context.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      description,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.45,
                        color: context.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        ScallopedBadge(
                          topLine: badgeTop,
                          bottomLine: badgeBottom,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Material(
                              color: context.surfaceBg,
                              borderRadius: BorderRadius.circular(999),
                              child: InkWell(
                                onTap: onStart,
                                borderRadius: BorderRadius.circular(999),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 11,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        actionLabel,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                          color: context.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Icon(
                                        Icons.play_arrow_outlined,
                                        size: 16,
                                        color: context.textPrimary,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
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
    );
  }
}

/// Signature 2-column "Recommended for you" rounded white square tile.
class RecommendedToolTile extends StatelessWidget {
  const RecommendedToolTile({
    super.key,
    required this.icon,
    required this.circleColor,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final Color circleColor;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.surfaceBg,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: context.borderCol.withValues(alpha: 0.65)),
          ),
          child: Column(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: circleColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 22, color: context.textPrimary),
              ),
              const SizedBox(height: 12),
              Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: context.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Clean rounded navigation menu sheet opened by tapping the black circular `=` button.
Future<void> showAppNavigationSheet(BuildContext context) {
  final hasScope =
      context.findAncestorWidgetOfExactType<UncontrolledProviderScope>() !=
          null;
  final router = GoRouter.maybeOf(context);
  final currentPath = router?.routerDelegate.currentConfiguration.uri.path ?? '';

  final items = [
    ('/home', 'Compose', NavIconKind.compose),
    ('/history', 'Library & Saved', NavIconKind.library),
    ('/card-maker', 'Card Studio', NavIconKind.cards),
    ('/streaks', 'My Workspace', NavIconKind.stats),
    ('/challenge', 'Daily Spark', NavIconKind.spark),
    ('/aura-radar', 'Aura Quiz', NavIconKind.radar),
    ('/achievements', 'Achievements', NavIconKind.award),
    ('/insights', 'Statistics', NavIconKind.insights),
    ('/paywall', 'Pro Plan', NavIconKind.pro),
    ('/settings', 'Settings', NavIconKind.settings),
  ];

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
    ),
    builder: (context) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: context.borderCol,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Image.asset(
                    'assets/art/chat-sculpture.png',
                    width: 36,
                    height: 36,
                    cacheWidth: 108,
                    excludeFromSemantics: true,
                  ),
                  const SizedBox(width: 8),
                  const MixedWeightHeadline(
                    segments: [('Reply', false), ('Vibe', true)],
                    fontSize: 22,
                  ),
                  const Spacer(),
                  if (hasScope) const _SheetThemeToggle(),
                ],
              ),
              const SizedBox(height: 14),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      for (final (route, label, icon) in items)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Material(
                            color: currentPath == route
                                ? context.activeInk
                                : context.neutralPill.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(18),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: () {
                                HapticFeedback.selectionClick();
                                Navigator.pop(context);
                                router?.go(route);
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 13,
                                ),
                                child: Row(
                                  children: [
                                    NavVectorIcon(
                                      kind: icon,
                                      active: currentPath == route,
                                      size: 19,
                                      color: currentPath == route
                                          ? context.activeOnInk
                                          : context.textPrimary,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        label,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: currentPath == route
                                              ? context.activeOnInk
                                              : context.textPrimary,
                                        ),
                                      ),
                                    ),
                                    if (hasScope && route == '/streaks')
                                      const _SheetStreakPill(),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _SheetThemeToggle extends ConsumerWidget {
  const _SheetThemeToggle();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = context.isDarkMode;
    return CircularTopIconButton(
      icon: isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
      tooltip: isDark ? 'Light mode' : 'Dark mode',
      onTap: () => ref.read(themeModeProvider.notifier).toggleTheme(Theme.of(context).brightness),
    );
  }
}

class _SheetStreakPill extends ConsumerWidget {
  const _SheetStreakPill();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final streak = ref.watch(streakProvider);
    if (streak.currentStreak <= 0) return const SizedBox.shrink();
    return BlackStatPill(
      label: '${streak.currentStreak}d',
      color: AppColors.periwinkle,
      textColor: AppColors.ink,
    );
  }
}
