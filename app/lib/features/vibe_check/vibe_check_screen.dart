import 'package:vibekit_ai/core/constants/writing_languages.dart';
import 'package:vibekit_ai/core/widgets/language_picker.dart';
import '../../core/widgets/workspace_title.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_durations.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/constants/app_typography.dart';
import '../../core/providers/app_providers.dart';
import '../../core/widgets/app_bottom_nav.dart';
import '../../core/widgets/error_view.dart';
import '../../core/widgets/loading_shimmer.dart';
import '../../core/widgets/motion_widgets.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/quota_badge.dart';
import '../../core/widgets/report_ai_dialog.dart';
import '../../models/generation_models.dart';
import '../../models/history_item.dart';
import '../../core/services/achievement_service.dart';
import '../streaks/providers/streak_provider.dart';

class VibeCheckScreen extends ConsumerStatefulWidget {
  final String? initialText;

  const VibeCheckScreen({super.key, this.initialText});

  @override
  ConsumerState<VibeCheckScreen> createState() => _VibeCheckScreenState();
}

class _VibeCheckScreenState extends ConsumerState<VibeCheckScreen> {
  final TextEditingController _textController = TextEditingController();
  final int _maxChars = 600;
  final Set<String> _favoritedTexts = {};
  final Set<String> _reportedContents = {};

  String _reportKey(String category, String content) => '$category::$content';

  Future<void> _reportContent(String content, String category) async {
    final key = _reportKey(category, content);
    final reported = await showReportAiContentDialog(
      context,
      category: category,
      content: content,
    );
    if (reported && mounted) {
      setState(() => _reportedContents.add(key));
    }
  }

  Future<void> _toggleFavorite(String text) async {
    final db = ref.read(localDatabaseProvider);
    final newFav = await db.toggleFavoriteByContent(
      content: text,
      type: 'vibe_check',
      category: '$_selectedMode • $_selectedLanguage',
      title: text.length > 35 ? '${text.characters.take(35)}...' : text,
    );
    if (mounted) {
      HapticFeedback.selectionClick();
      ref.read(historyRevisionProvider.notifier).state++;
      setState(() {
        if (newFav) {
          _favoritedTexts.add(text);
        } else {
          _favoritedTexts.remove(text);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content:
              Text(newFav ? 'Saved to Favorites' : 'Removed from Favorites'),
          duration: const Duration(seconds: 1),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  String _selectedMode = 'roast';
  String _selectedLanguage = 'English';

  static const List<Map<String, dynamic>> _modes = [
    {
      'id': 'roast',
      'label': 'Roast Me',
      'desc': 'Brutally honest feedback',
      'icon': Icons.local_fire_department_rounded
    },
    {
      'id': 'polish',
      'label': 'Vibe Polish',
      'desc': 'Make it warm & charismatic',
      'icon': Icons.auto_awesome_rounded
    },
    {
      'id': 'dating',
      'label': 'Date Doctor',
      'desc': 'Flirty, playful, zero cringe',
      'icon': Icons.favorite_outline_rounded
    },
    {
      'id': 'work',
      'label': 'Boss Mode',
      'desc': 'Assertive & professional',
      'icon': Icons.work_outline_rounded
    },
  ];

  static const List<Map<String, dynamic>> _sampleDrafts = [
    {
      'label': 'Red Flag Scanner',
      'icon': Icons.flag_outlined,
      'text':
          'My ex was totally crazy, you are the only one who gets me so don\'t let me down.',
    },
    {
      'label': 'Story Reply Check',
      'icon': Icons.photo_camera_outlined,
      'text':
          'They posted a late-night rooftop cocktail story with no caption.',
    },
    {
      'label': 'Mixed Signals Check',
      'icon': Icons.auto_awesome_outlined,
      'text':
          'Texts me all night, but takes 8 hours to reply during the day and never makes plans.',
    },
    {
      'label': 'Decrypt "fine."',
      'icon': Icons.manage_search_rounded,
      'text': 'It\'s totally fine. Do whatever you want.',
    },
    {
      'label': 'Ghosting Revival',
      'icon': Icons.forum_outlined,
      'text':
          'Conversation died 3 weeks ago after great chemistry. Want a witty, zero-pressure text to reignite.',
    },
    {
      'label': 'Stop Overthinking',
      'icon': Icons.psychology_outlined,
      'text':
          'Hey sorry to bother you I know you are super busy and probably do not want to talk but if you have five minutes maybe we could call? If not totally fine no pressure!',
    },
    {
      'label': 'Crush DM',
      'icon': Icons.favorite_border_rounded,
      'text': 'Hey are you free tonight? Just wondering what you are doing lol',
    },
    {
      'label': 'Raise Request',
      'icon': Icons.work_outline_rounded,
      'text':
          'Hey boss, I have been taking on additional team leadership and delivered strong results this quarter. I would love to discuss a compensation review.',
    },
    {
      'label': 'Cancel Gracefully',
      'icon': Icons.event_busy_outlined,
      'text':
          'Hey sorry I really cannot make it tonight my social battery is at zero. Can we do Sunday instead?',
    },
    {
      'label': 'Sincere Apology',
      'icon': Icons.handshake_outlined,
      'text':
          'I lost my temper and snapped during our argument yesterday. Want a sincere, emotionally mature apology without excuses.',
    },
  ];

  @override
  void initState() {
    super.initState();
    _textController.text =
        (widget.initialText != null && widget.initialText!.isNotEmpty)
            ? widget.initialText!
            : _sampleDrafts.first['text'] as String;
    final savedLang = ref.read(languageProvider);
    if (writingLanguages.contains(savedLang)) {
      _selectedLanguage = savedLang;
    }
  }

  @override
  void didUpdateWidget(covariant VibeCheckScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialText != null &&
        widget.initialText != oldWidget.initialText) {
      _textController.text = widget.initialText!;
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  Future<void> _checkVibe() async {
    final text = _textController.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please paste or write a message to vibe check'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final request = VibeCheckRequest(
      text: text,
      mode: _selectedMode,
      language: _selectedLanguage,
    );

    final success =
        await ref.read(vibeCheckGenerationProvider.notifier).execute(
              request: request,
              caller: () => ref.read(apiClientProvider).checkVibe(request),
              getCreditsRemaining: (res) => res.creditsRemaining,
      isOfflineFallback: (res) => res.isOfflineFallback,
              buildHistoryItems: (res) => [
                HistoryItem(
                  id: const Uuid().v4(),
                  title: 'Vibe Check: ${res.score}/100 (${res.title})',
                  content:
                      '${res.verdict}\n\nTop Rewrite:\n${res.rewrites.isNotEmpty ? res.rewrites.first : ''}',
                  type: 'vibe_check',
                  category: '$_selectedMode • $_selectedLanguage',
                  createdAt: DateTime.now(),
                ),
              ],
              actionType: 'vibe_check',
            );

    if (mounted) {
      final genState = ref.read(vibeCheckGenerationProvider);
      if (genState.isQuotaExceeded) {
        _showOutOfCreditsDialog();
      } else if (success) {
        HapticFeedback.lightImpact();
        ref.read(streakProvider.notifier).recordAction('generate');
        ref.read(reviewServiceProvider).checkAndPromptReview(context);
        final prefs = ref.read(preferencesServiceProvider);
        await prefs.recordToneUsed(_selectedMode);
        await prefs.recordLanguageUsed(_selectedLanguage);
        if (mounted) {
          await ref
              .read(achievementServiceProvider)
              .checkAndUnlockAchievements(context: context);
        }
      }
    }
  }

  void _showOutOfCreditsDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Daily Credits Used'),
        content: const Text(
          'You have reached your daily free generation limit. Upgrade to ReplyVibe Pro or watch a rewarded video ad to continue.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              context.push('/paywall');
            },
            child: const Text('Upgrade to Pro'),
          ),
        ],
      ),
    );
  }

  Color _getScoreColor(int score, bool isDark) {
    if (score >= 80) return const Color(0xFF2E7D32); // Deep green
    if (score >= 60) return const Color(0xFFC77700); // Warm Amber
    if (score >= 40) return const Color(0xFFD9531E); // Warm terracotta
    return const Color(0xFFC62828); // Crimson
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final genState = ref.watch(vibeCheckGenerationProvider);

    return AppNavigationScaffold(
      currentIndex: 1,
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title:
            const WorkspaceTitle('Vibe Check & Roaster', Icons.radar_rounded),
        centerTitle: false,
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: Center(child: QuotaBadge()),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: context.surfaceBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: context.borderCol),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.radar_rounded, color: context.editorialAccent),
                      const SizedBox(height: 12),
                      Text('Test before you hit send',
                          style: theme.textTheme.headlineSmall),
                      const SizedBox(height: 6),
                      Text(
                          'Get an AI vibe rating, witty critique, and 3 leveled-up rewrites ready to copy.',
                          style: theme.textTheme.bodyMedium
                              ?.copyWith(color: context.textSecondary)),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Quick Scenario Chips
                Row(
                  children: [
                    Text(
                      'Try an example',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondaryLight,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      Icons.touch_app_outlined,
                      size: 14,
                      color: isDark
                          ? AppColors.textSecondaryDark
                          : AppColors.textSecondaryLight,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _sampleDrafts.map((sample) {
                      final sampleText = sample['text'] as String;
                      final sampleLabel = sample['label'] as String;
                      final sampleIcon = sample['icon'] as IconData;
                      final isSelected =
                          _textController.text.trim() == sampleText.trim();
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ActionChip(
                          avatar: Icon(
                            sampleIcon,
                            size: 14,
                            color: isSelected
                                ? (isDark
                                    ? AppColors.accentWarm
                                    : AppColors.primary)
                                : (isDark
                                    ? AppColors.textSecondaryDark
                                    : AppColors.textSecondaryLight),
                          ),
                          label: Text(
                            sampleLabel,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: isSelected
                                  ? (isDark
                                      ? AppColors.accentWarm
                                      : AppColors.primary)
                                  : (isDark
                                      ? AppColors.textPrimaryDark
                                      : AppColors.textPrimaryLight),
                            ),
                          ),
                          backgroundColor: isSelected
                              ? (isDark
                                  ? AppColors.primary.withValues(alpha: 0.25)
                                  : AppColors.primary.withValues(alpha: 0.12))
                              : (isDark
                                  ? AppColors.surfaceCardDark
                                  : AppColors.surfaceCardLight),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: BorderSide(
                              color: isSelected
                                  ? (isDark
                                      ? AppColors.accentWarm
                                      : AppColors.primary)
                                  : (isDark
                                      ? AppColors.borderDark
                                      : AppColors.borderLight),
                              width: isSelected ? 1.5 : 1.0,
                            ),
                          ),
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _textController.text = sampleText;
                            });
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Draft Input Field
                Container(
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.surfaceCardDark
                        : AppColors.surfaceCardLight,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color:
                          isDark ? AppColors.borderDark : AppColors.borderLight,
                    ),
                  ),
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      TextField(
                        controller: _textController,
                        maxLines: 4,
                        maxLength: _maxChars,
                        style: theme.textTheme.bodyMedium,
                        decoration: InputDecoration(
                          filled: false,
                          hintText:
                              'Paste your draft text, DM, email, or bio here...',
                          hintStyle: TextStyle(
                            color: isDark
                                ? AppColors.textSecondaryDark
                                : AppColors.textSecondaryLight,
                          ),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          counterText: '',
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (_textController.text.isNotEmpty)
                            TextButton.icon(
                              onPressed: () {
                                _textController.clear();
                                setState(() {});
                              },
                              icon: const Icon(Icons.clear, size: 14),
                              label: const Text('Clear',
                                  style: TextStyle(fontSize: 12)),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                            )
                          else
                            const SizedBox.shrink(),
                          Text(
                            '${_textController.text.length}/$_maxChars',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: isDark
                                  ? AppColors.textSecondaryDark
                                  : AppColors.textSecondaryLight,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Mode Selector
                Text(
                  'Vibe Check Mode',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? AppColors.textSecondaryDark
                        : AppColors.textSecondaryLight,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _modes.map((mode) {
                    final modeId = mode['id'] as String;
                    final modeLabel = mode['label'] as String;
                    final modeIcon = mode['icon'] as IconData;
                    final isSelected = _selectedMode == modeId;
                    return ChoiceChip(
                      selected: isSelected,
                      avatar: Icon(
                        modeIcon,
                        size: 15,
                        color: isSelected
                            ? (isDark
                                ? AppColors.textPrimaryLight
                                : Colors.white)
                            : (isDark
                                ? AppColors.accentWarm
                                : AppColors.primary),
                      ),
                      label: Text(modeLabel),
                      selectedColor: isDark
                          ? AppColors.surfaceCardLight
                          : AppColors.primary,
                      backgroundColor: isDark
                          ? AppColors.surfaceCardDark
                          : AppColors.surfaceCardLight,
                      labelStyle: TextStyle(
                        fontWeight:
                            isSelected ? FontWeight.w700 : FontWeight.w500,
                        color: isSelected
                            ? (isDark
                                ? AppColors.textPrimaryLight
                                : Colors.white)
                            : (isDark
                                ? AppColors.textPrimaryDark
                                : AppColors.textPrimaryLight),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                        side: BorderSide(
                          color: isSelected
                              ? (isDark
                                  ? AppColors.surfaceCardLight
                                  : AppColors.primary)
                              : (isDark
                                  ? AppColors.borderDark
                                  : AppColors.borderLight),
                        ),
                      ),
                      onSelected: (val) {
                        if (val) {
                          setState(() => _selectedMode = modeId);
                        }
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: AppSpacing.md),

                // Language Selector
                Row(
                  children: [
                    Text(
                      'Language:',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondaryLight,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                        child: LanguagePicker(
                            selectedLanguage: _selectedLanguage,
                            onChanged: (language) =>
                                setState(() => _selectedLanguage = language))),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // Submit Action Button
                PrimaryButton(
                  label: 'Check Vibe',
                  icon: Icons.auto_awesome,
                  isLoading: genState.isGenerating,
                  onPressed: genState.isGenerating ? null : _checkVibe,
                ),
                const SizedBox(height: AppSpacing.lg),

                // Error View
                if (genState.errorMessage != null &&
                    !genState.isQuotaExceeded) ...[
                  ErrorView(
                    message: genState.errorMessage!,
                    onRetry: _checkVibe,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],

                // Loading State
                if (genState.isGenerating) ...[
                  const Column(
                    children: [
                      ResultCardSkeleton(),
                      ResultCardSkeleton(),
                      ResultCardSkeleton(),
                    ],
                  ),
                ] else if (genState.result != null) ...[
                  // Results Display
                  _buildResultsView(context, genState.result!, isDark),
                ],
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildResultsView(
      BuildContext context, VibeCheckResponse result, bool isDark) {
    final theme = Theme.of(context);
    final scoreColor = _getScoreColor(result.score, isDark);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Score & Title Card
        StaggeredEntrance(
          key: ValueKey('vcheck_score_${result.score}_${result.title}'),
          index: 0,
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.surfaceCardDark
                  : AppColors.surfaceCardLight,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isDark ? AppColors.borderDark : AppColors.borderLight,
              ),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: scoreColor, width: 4),
                        color: scoreColor.withValues(alpha: 0.1),
                      ),
                      alignment: Alignment.center,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          TweenAnimationBuilder<int>(
                            tween: IntTween(begin: 0, end: result.score),
                            duration: AppDurations.chart,
                            curve: AppCurves.espressoPour,
                            builder: (context, val, _) => Text(
                              '$val',
                              style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w900,
                                fontFeatures: AppTypography.tabularFigures,
                                color: scoreColor,
                                height: 1.0,
                              ),
                            ),
                          ),
                          Text(
                            '/100',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: scoreColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: scoreColor.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              result.title,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: scoreColor,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            result.verdict,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontStyle: FontStyle.italic,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (result.tags.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Divider(height: 1),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: result.tags.map((tag) {
                      final displayTag = tag.startsWith('#') ? tag : '#$tag';
                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.black26 : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isDark
                                ? AppColors.borderDark
                                : AppColors.borderLight,
                          ),
                        ),
                        child: Text(
                          displayTag,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? AppColors.textPrimaryDark
                                : AppColors.primary,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    TextButton.icon(
                      onPressed: () {
                        final verdictText =
                            '${result.title} (${result.score}/100)\n\n${result.verdict}';
                        Clipboard.setData(ClipboardData(text: verdictText));
                        HapticFeedback.lightImpact();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Verdict copied to clipboard!'),
                            duration: Duration(seconds: 2),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      },
                      icon: const Icon(Icons.copy_rounded, size: 15),
                      label: const Text('Copy', style: TextStyle(fontSize: 12)),
                      style: TextButton.styleFrom(
                        foregroundColor: isDark
                            ? AppColors.textPrimaryDark
                            : AppColors.primary,
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                    TactileScale(
                      child: TextButton.icon(
                        onPressed: () {
                          context.push('/card-maker', extra: {
                            'text': result.verdict,
                            'author': '${result.score}/100 · ${result.title}',
                            'templateId': 'pastel_blush',
                            'aspectRatio': 9 / 16,
                          });
                        },
                        icon: const Icon(Icons.style_outlined, size: 15),
                        label: const Text('Make Card',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w700)),
                        style: TextButton.styleFrom(
                          backgroundColor:
                              (isDark ? AppColors.accent : AppColors.primary)
                                  .withValues(alpha: 0.12),
                          foregroundColor: isDark
                              ? AppColors.accentWarm
                              : AppColors.primary,
                          shape: const RoundedRectangleBorder(
                            borderRadius: AppSpacing.roundedFull,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _reportedContents.contains(_reportKey(
                              'vibe_check_verdict',
                              '${result.title}: ${result.verdict}'))
                          ? null
                          : () => _reportContent(
                              '${result.title}: ${result.verdict}',
                              'vibe_check_verdict'),
                      icon: Icon(
                        _reportedContents.contains(_reportKey(
                                'vibe_check_verdict',
                                '${result.title}: ${result.verdict}'))
                            ? Icons.flag_rounded
                            : Icons.flag_outlined,
                        size: 15,
                        color: _reportedContents.contains(_reportKey(
                                'vibe_check_verdict',
                                '${result.title}: ${result.verdict}'))
                            ? AppColors.accentPink
                            : null,
                      ),
                      label: Text(
                        _reportedContents.contains(_reportKey(
                                'vibe_check_verdict',
                                '${result.title}: ${result.verdict}'))
                            ? 'Reported'
                            : 'Report AI Verdict',
                        style: TextStyle(
                          fontSize: 12,
                          color: _reportedContents.contains(_reportKey(
                                  'vibe_check_verdict',
                                  '${result.title}: ${result.verdict}'))
                              ? AppColors.accentPink
                              : null,
                        ),
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: isDark
                            ? AppColors.textSecondaryDark
                            : AppColors.textSecondaryLight,
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),

        // Section Title: Leveled-Up Rewrites
        Row(
          children: [
            Icon(
              Icons.auto_fix_high,
              size: 18,
              color: isDark ? AppColors.accentWarm : AppColors.primary,
            ),
            const SizedBox(width: 6),
            Text(
              'Leveled-Up Rewrites',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        ...result.rewrites.asMap().entries.map((entry) {
          final index = entry.key;
          final rewrite = entry.value;

          return StaggeredEntrance(
            key: ValueKey('vcheck_rw_${index}_${rewrite.hashCode}'),
            index: index + 1,
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.surfaceCardDark
                    : AppColors.surfaceCardLight,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? AppColors.borderDark : AppColors.borderLight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Option ${index + 1}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? AppColors.accentWarm
                                : AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SelectableText(
                    rewrite,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      height: 1.4,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        // Favorite Action
                        TextButton.icon(
                          onPressed: () => _toggleFavorite(rewrite),
                          icon: Icon(
                            _favoritedTexts.contains(rewrite)
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            size: 15,
                            color: _favoritedTexts.contains(rewrite)
                                ? AppColors.accentPink
                                : null,
                          ),
                          label: Text(
                            _favoritedTexts.contains(rewrite)
                                ? 'Saved'
                                : 'Save',
                            style: TextStyle(
                              fontSize: 12,
                              color: _favoritedTexts.contains(rewrite)
                                  ? AppColors.accentPink
                                  : null,
                            ),
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor: isDark
                                ? AppColors.textPrimaryDark
                                : AppColors.primary,
                          ),
                        ),
                        // Copy Action
                        TextButton.icon(
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: rewrite));
                            HapticFeedback.lightImpact();
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Copied to clipboard!'),
                                duration: Duration(seconds: 2),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          },
                          icon: const Icon(Icons.copy_rounded, size: 15),
                          label: const Text('Copy',
                              style: TextStyle(fontSize: 12)),
                          style: TextButton.styleFrom(
                            foregroundColor: isDark
                                ? AppColors.textPrimaryDark
                                : AppColors.primary,
                          ),
                        ),
                        // Make Card Action
                        TactileScale(
                          child: TextButton.icon(
                            onPressed: () {
                              context.push('/card-maker', extra: {
                                'text': rewrite,
                                'author':
                                    '${result.score}/100 · ${result.title}',
                                'templateId': 'pastel_blush',
                              });
                            },
                            icon: const Icon(Icons.style_outlined, size: 15),
                            label: const Text('Card',
                                style: TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w700)),
                            style: TextButton.styleFrom(
                              backgroundColor: (isDark
                                      ? AppColors.accent
                                      : AppColors.primary)
                                  .withValues(alpha: 0.12),
                              foregroundColor: isDark
                                  ? AppColors.accentWarm
                                  : AppColors.primary,
                              shape: const RoundedRectangleBorder(
                                borderRadius: AppSpacing.roundedFull,
                              ),
                            ),
                          ),
                        ),
                        // Share Action
                        TextButton.icon(
                          onPressed: () {
                            Share.share(rewrite);
                          },
                          icon: const Icon(Icons.share_outlined, size: 15),
                          label: const Text('Share',
                              style: TextStyle(fontSize: 12)),
                          style: TextButton.styleFrom(
                            foregroundColor: isDark
                                ? AppColors.textPrimaryDark
                                : AppColors.primary,
                          ),
                        ),
                        // Report Action (Google Play Generative AI Policy)
                        TextButton.icon(
                          onPressed: _reportedContents.contains(
                                  _reportKey('vibe_check_rewrite', rewrite))
                              ? null
                              : () =>
                                  _reportContent(rewrite, 'vibe_check_rewrite'),
                          icon: Icon(
                            _reportedContents.contains(
                                    _reportKey('vibe_check_rewrite', rewrite))
                                ? Icons.flag_rounded
                                : Icons.flag_outlined,
                            size: 15,
                            color: _reportedContents.contains(
                                    _reportKey('vibe_check_rewrite', rewrite))
                                ? AppColors.accentPink
                                : null,
                          ),
                          label: Text(
                            _reportedContents.contains(
                                    _reportKey('vibe_check_rewrite', rewrite))
                                ? 'Reported'
                                : 'Report',
                            style: TextStyle(
                              fontSize: 12,
                              color: _reportedContents.contains(
                                      _reportKey('vibe_check_rewrite', rewrite))
                                  ? AppColors.accentPink
                                  : null,
                            ),
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor: isDark
                                ? AppColors.textSecondaryDark
                                : AppColors.textSecondaryLight,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}
