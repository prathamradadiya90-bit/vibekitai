import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_durations.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/widgets/espresso_emblems.dart';
import '../../../core/widgets/motion_widgets.dart';
import '../../../models/history_item.dart';
import '../../streaks/providers/streak_provider.dart';

class _DayBucket {
  final String label;
  final int count;
  const _DayBucket(this.label, this.count);
}

class _ModeMeta {
  final String id;
  final String label;
  final IconData icon;
  final Color color;
  final String route;
  const _ModeMeta(this.id, this.label, this.icon, this.color, this.route);
}

class VibeInsightsScreen extends ConsumerStatefulWidget {
  const VibeInsightsScreen({super.key});

  @override
  ConsumerState<VibeInsightsScreen> createState() => _VibeInsightsScreenState();
}

class _VibeInsightsScreenState extends ConsumerState<VibeInsightsScreen> {
  bool _isLoading = true;
  List<HistoryItem> _items = [];
  List<String> _tonesUsed = [];
  List<String> _languagesUsed = [];
  int _cardsExported = 0;
  int _challengesSolved = 0;

  static const List<_ModeMeta> _modes = [
    _ModeMeta('reply', 'Reply Studio', Icons.chat_bubble_outline_rounded, AppColors.primary, '/studio?tab=reply'),
    _ModeMeta('vibe_check', 'Vibe Check', Icons.local_fire_department_rounded, AppColors.emberOrange, '/studio?tab=vibe_check'),
    _ModeMeta('caption', 'Caption Lab', Icons.auto_awesome_outlined, AppColors.accent, '/studio?tab=caption'),
    _ModeMeta('bio', 'Bio Lab', Icons.badge_outlined, AppColors.sageGreen, '/studio?tab=bio'),
    _ModeMeta('card', 'Card Maker', Icons.brush_outlined, AppColors.accentPink, '/card-maker'),
  ];

  @override
  void initState() {
    super.initState();
    _loadInsights();
  }

  Future<void> _loadInsights() async {
    final db = ref.read(localDatabaseProvider);
    final prefs = ref.read(preferencesServiceProvider);
    final items = await db.getItems(limit: 500);
    if (!mounted) return;
    setState(() {
      _items = items;
      _tonesUsed = prefs.getTonesUsed();
      _languagesUsed = prefs.getLanguagesUsed();
      _cardsExported = prefs.getCardsExportedCount();
      _challengesSolved = prefs.getChallengesSolvedCount();
      _isLoading = false;
    });
  }

  List<_DayBucket> _buildLast7Days() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final buckets = <_DayBucket>[];

    for (int offset = 6; offset >= 0; offset--) {
      final day = today.subtract(Duration(days: offset));
      final count = _items.where((item) {
        final d = item.createdAt.toLocal();
        return d.year == day.year && d.month == day.month && d.day == day.day;
      }).length;
      final label = offset == 0 ? 'Today' : DateFormat('E').format(day);
      buckets.add(_DayBucket(label, count));
    }
    return buckets;
  }

  Map<String, int> _buildModeCounts() {
    final counts = <String, int>{
      for (final mode in _modes) mode.id: 0,
    };
    for (final item in _items) {
      counts[item.type] = (counts[item.type] ?? 0) + 1;
    }
    return counts;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(historyRevisionProvider, (_, __) {
      if (mounted) _loadInsights();
    });

    final streak = ref.watch(streakProvider);
    final voiceProfile = ref.watch(voiceProfileProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardCol = isDark ? AppColors.surfaceCardDark : AppColors.surfaceCardLight;
    final borderCol = isDark ? AppColors.borderDark : AppColors.borderLight;
    final primaryTextCol = isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
    final mutedCol = isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;
    final accent = isDark ? AppColors.accentWarm : AppColors.primary;

    final favoriteCount = _items.where((i) => i.isFavorite).length;
    final modeCounts = _buildModeCounts();
    final dayBuckets = _buildLast7Days();
    final maxDayCount = dayBuckets.fold<int>(1, (prev, b) => math.max(prev, b.count));

    String? topModeLabel;
    int topModeCount = 0;
    for (final mode in _modes) {
      final count = modeCounts[mode.id] ?? 0;
      if (count > topModeCount) {
        topModeCount = count;
        topModeLabel = mode.label;
      }
    }

    final recapQuote = _items.isNotEmpty
        ? 'Level ${streak.level} Creator • ${_items.length} creations, ${streak.currentStreak}-day streak, led by ${topModeLabel ?? 'Reply Studio'}.'
        : 'Level ${streak.level} Creator • Starting fresh on ReplyVibe AI (${streak.currentStreak}-day streak).';

    return Scaffold(
      backgroundColor: context.scaffoldBg,
      appBar: AppBar(
        title: const Text('Your Vibe Insights'),
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, size: 20, color: primaryTextCol),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _loadInsights,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  children: [
                    // 1. Creator Recap Hero Card
                    StaggeredEntrance(
                      index: 0,
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: AppColors.primaryGradient,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: AppColors.accent.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.14),
                                    shape: BoxShape.circle,
                                  ),
                                  child: EspressoRankEmblem(
                                    level: streak.level,
                                    size: 26,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Creator Snapshot',
                                        style: GoogleFonts.outfit(
                                          fontSize: 19,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                        ),
                                      ),
                                      Text(
                                        'Level ${streak.level} • ${streak.totalXp} XP • Voice ${voiceProfile.enabled ? voiceProfile.statusLabel : 'Standard'}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Colors.white70,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Text(
                              recapQuote,
                              style: const TextStyle(
                                fontSize: 13.5,
                                height: 1.4,
                                color: Colors.white,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 14),
                            TactileScale(
                              child: SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  onPressed: () {
                                    HapticFeedback.lightImpact();
                                    context.push('/card-maker', extra: {'text': recapQuote});
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: AppColors.primary,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  icon: const Icon(Icons.brush_outlined, size: 17),
                                  label: const Text(
                                    'Turn Recap into Shareable Card',
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 2. 2x2 Key Metrics Grid
                    StaggeredEntrance(
                      index: 1,
                      child: Row(
                        children: [
                          Expanded(
                            child: _MetricTile(
                              label: 'Saved Creations',
                              value: '${_items.length}',
                              icon: Icons.layers_outlined,
                              accent: accent,
                              cardCol: cardCol,
                              borderCol: borderCol,
                              primaryTextCol: primaryTextCol,
                              mutedCol: mutedCol,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _MetricTile(
                              label: 'Favorites',
                              value: '$favoriteCount',
                              icon: Icons.favorite_outline_rounded,
                              accent: AppColors.accentPink,
                              cardCol: cardCol,
                              borderCol: borderCol,
                              primaryTextCol: primaryTextCol,
                              mutedCol: mutedCol,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    StaggeredEntrance(
                      index: 2,
                      child: Row(
                        children: [
                          Expanded(
                            child: _MetricTile(
                              label: 'Cards Exported',
                              value: '$_cardsExported',
                              icon: Icons.style_outlined,
                              accent: AppColors.accent,
                              cardCol: cardCol,
                              borderCol: borderCol,
                              primaryTextCol: primaryTextCol,
                              mutedCol: mutedCol,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _MetricTile(
                              label: 'Best Streak',
                              value: '${streak.longestStreak}d',
                              icon: Icons.local_fire_department_outlined,
                              accent: AppColors.emberOrange,
                              cardCol: cardCol,
                              borderCol: borderCol,
                              primaryTextCol: primaryTextCol,
                              mutedCol: mutedCol,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // 3. 7-Day Activity Rhythm
                    StaggeredEntrance(
                      index: 3,
                      child: Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: cardCol,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: borderCol),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '7-Day Creation Rhythm',
                                  style: GoogleFonts.outfit(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: primaryTextCol,
                                  ),
                                ),
                                Text(
                                  '$_challengesSolved challenges',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: AppTypography.tabularFigures,
                                    color: accent,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              height: 112,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: dayBuckets.map((bucket) {
                                  final fraction = bucket.count == 0
                                      ? 0.08
                                      : (bucket.count / maxDayCount).clamp(0.18, 1.0);
                                  return Expanded(
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        Text(
                                          '${bucket.count}',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            fontFeatures: AppTypography.tabularFigures,
                                            color: bucket.count > 0 ? accent : mutedCol,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        TweenAnimationBuilder<double>(
                                          tween: Tween<double>(begin: 0.08, end: fraction),
                                          duration: AppDurations.chart,
                                          curve: AppCurves.espressoPour,
                                          builder: (context, animH, _) {
                                            return Container(
                                              width: 20,
                                              height: 64 * animH,
                                              decoration: BoxDecoration(
                                                color: bucket.count > 0
                                                    ? accent
                                                    : (isDark ? Colors.white12 : const Color(0xFFEAE0D4)),
                                                borderRadius: BorderRadius.circular(6),
                                              ),
                                            );
                                          },
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          bucket.label,
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: bucket.label == 'Today' ? FontWeight.bold : FontWeight.w500,
                                            color: bucket.label == 'Today' ? primaryTextCol : mutedCol,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 4. Studio Mode Mix
                    StaggeredEntrance(
                      index: 4,
                      child: Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: cardCol,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: borderCol),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Creative Mode Breakdown',
                              style: GoogleFonts.outfit(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: primaryTextCol,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Tap any studio to jump straight into a new creation',
                              style: TextStyle(fontSize: 12, color: mutedCol),
                            ),
                            const SizedBox(height: 14),
                            ..._modes.map((mode) {
                              final count = modeCounts[mode.id] ?? 0;
                              final ratio = _items.isEmpty ? 0.0 : (count / _items.length).clamp(0.0, 1.0);
                              return InkWell(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  context.push(mode.route);
                                },
                                borderRadius: BorderRadius.circular(10),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 7),
                                  child: Column(
                                    children: [
                                      Row(
                                        children: [
                                          Icon(mode.icon, size: 16, color: mode.color),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              mode.label,
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                                color: primaryTextCol,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            '$count',
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.bold,
                                              fontFeatures: AppTypography.tabularFigures,
                                              color: count > 0 ? primaryTextCol : mutedCol,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      AnimatedProgressBar(
                                        value: ratio,
                                        minHeight: 6,
                                        backgroundColor: isDark ? Colors.white10 : const Color(0xFFEEE5DA),
                                        color: mode.color,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 5. Tones & Languages Explored
                    StaggeredEntrance(
                      index: 5,
                      child: Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: cardCol,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: borderCol),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Tones & Languages Used',
                              style: GoogleFonts.outfit(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: primaryTextCol,
                              ),
                            ),
                            const SizedBox(height: 10),
                            if (_tonesUsed.isEmpty && _languagesUsed.isEmpty)
                              Text(
                                'Generate replies, captions, or vibe checks in Studio to map your favorite styles here.',
                                style: TextStyle(fontSize: 12.5, color: mutedCol, height: 1.4),
                              )
                            else ...[
                              if (_tonesUsed.isNotEmpty) ...[
                                Text(
                                  'Vibes',
                                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: mutedCol),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: _tonesUsed
                                      .map((t) => Chip(
                                            label: Text(t, style: const TextStyle(fontSize: 11.5)),
                                            visualDensity: VisualDensity.compact,
                                          ))
                                      .toList(),
                                ),
                                const SizedBox(height: 10),
                              ],
                              if (_languagesUsed.isNotEmpty) ...[
                                Text(
                                  'Languages',
                                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: mutedCol),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: _languagesUsed
                                      .map((l) => Chip(
                                            avatar: Icon(Icons.translate_rounded, size: 13, color: accent),
                                            label: Text(l, style: const TextStyle(fontSize: 11.5)),
                                            visualDensity: VisualDensity.compact,
                                          ))
                                      .toList(),
                                ),
                              ],
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color accent;
  final Color cardCol;
  final Color borderCol;
  final Color primaryTextCol;
  final Color mutedCol;

  const _MetricTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
    required this.cardCol,
    required this.borderCol,
    required this.primaryTextCol,
    required this.mutedCol,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardCol,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderCol),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: accent),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: GoogleFonts.outfit(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    fontFeatures: AppTypography.tabularFigures,
                    color: primaryTextCol,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: mutedCol),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
