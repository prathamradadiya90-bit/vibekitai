import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:vibekit_ai/core/constants/writing_languages.dart';
import 'package:vibekit_ai/core/widgets/language_picker.dart';
import '../studio/widgets/voice_profile_sheet.dart';
import '../referrals/presentation/referral_modal.dart';
import '../../core/widgets/studio_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants/app_colors.dart';
import '../../core/network/api_exception.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/achievement_service.dart';
import '../../core/services/pip_service.dart';
import '../../core/services/share_service.dart';
import '../../core/services/voice_profile_service.dart';
import '../../core/utils/clipboard_parser.dart';
import '../../core/widgets/adaptive_banner_widget.dart';
import '../../core/widgets/app_bottom_nav.dart';
import '../../core/widgets/dribbble_widgets.dart';
import '../../core/widgets/error_view.dart';
import '../../core/widgets/report_ai_dialog.dart';
import '../../core/widgets/result_card.dart';
import '../../models/generation_models.dart';
import '../../models/history_item.dart';
import '../streaks/providers/streak_provider.dart';

/// Unified creator mode.
enum StudioTab {
  reply(
    'reply',
    'Reply',
    'Smart response to any text or DM',
    Icons.chat_bubble_outline_rounded,
  ),
  vibeCheck(
    'vibe_check',
    'Vibe',
    'Decode mixed signals & red flags',
    Icons.radar_rounded,
  ),
  caption(
    'caption',
    'Caption',
    'Sharp captions, hooks & hashtags',
    Icons.auto_awesome_outlined,
  ),
  bio(
    'bio',
    'Bio',
    'Clean profile bios & handles',
    Icons.person_outline_rounded,
  );

  final String id;
  final String label;
  final String description;
  final IconData icon;
  const StudioTab(this.id, this.label, this.description, this.icon);

  static StudioTab fromId(String? id) {
    if (id == null) return StudioTab.reply;
    return StudioTab.values.firstWhere(
      (t) => t.id == id,
      orElse: () => StudioTab.reply,
    );
  }
}

class _VibeModeOption {
  final String id;
  final String label;
  final IconData icon;
  final String hint;
  const _VibeModeOption(this.id, this.label, this.icon, this.hint);
}

class _QuickStarter {
  final StudioTab tab;
  final String title;
  final String prompt;
  final String option;
  final IconData topIcon;

  const _QuickStarter({
    required this.tab,
    required this.title,
    required this.prompt,
    required this.option,
    required this.topIcon,
  });
}

/// Focused, uncluttered Home / Compose screen in the Soft Pastel Dot-Grid UI.
/// Contains only what you need: one headline, one mode pill bar, one clean
/// pastel composer card, live results, and 2 curated starters for the active mode.
class HomeScreen extends ConsumerStatefulWidget {
  final String? initialTabId;
  final String? initialPrompt;
  final String? initialOption;
  final String? initialLanguage;
  final bool fromChallenge;

  const HomeScreen({
    super.key,
    this.initialTabId,
    this.initialPrompt,
    this.initialOption,
    this.initialLanguage,
    this.fromChallenge = false,
  });

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  late StudioTab _activeTab;
  final TextEditingController _textController = TextEditingController();
  final FocusNode _inputFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();

  final Set<String> _favoritedTexts = {};
  final Set<String> _reportedVerdicts = {};
  bool _showSaved = false;
  bool _challengeAwarded = false;
  bool _isWatchingAd = false;

  // Per-mode options
  String _replyTone = 'Witty';
  bool _showWritingOptions = false;
  String _replyLength = 'medium';
  String _replyContext = '';
  late List<String> _savedPrompts;
  String _vibeMode = 'flags';
  String _captionVibe = 'Aesthetic';
  String _captionPlatform = 'Instagram';
  String _bioVibe = 'Minimalist';
  String _bioPlatform = 'Instagram';
  String _selectedLanguage = 'English';

  static const _replyTones = [
    'Witty',
    'Funny',
    'Friendly',
    'Flirty',
    'Confident',
    'Savage',
    'Unbothered',
    'Chill',
    'Professional',
    'Polite',
    'Supportive',
    'Rizz',
    'Opener',
  ];

  static const _vibeModes = [
    _VibeModeOption('flags', 'Flag Scanner', Icons.flag_outlined,
        'Spot green, yellow & red flags'),
    _VibeModeOption('decoder', 'Text Decrypter', Icons.search_rounded,
        'Decode what they really meant'),
    _VibeModeOption('roast', 'Roast Me', Icons.local_fire_department_outlined,
        'Playful, brutally honest take'),
    _VibeModeOption('polish', 'Vibe Polish', Icons.auto_awesome_outlined,
        'Smooth out tone & warmth'),
    _VibeModeOption('dating', 'Date Doctor', Icons.favorite_border_rounded,
        'Flirty check, zero cringe'),
    _VibeModeOption('chemistry', 'Chemistry Match', Icons.bolt_rounded,
        'Read mutual effort & spark'),
    _VibeModeOption('story', 'Story Slider', Icons.camera_alt_outlined,
        'Smooth replies to any story'),
    _VibeModeOption('revival', 'Ghost Revival', Icons.replay_rounded,
        'Restart a faded chat cleanly'),
    _VibeModeOption('excuse', 'Graceful Bail', Icons.event_busy_outlined,
        'Cancel plans without guilt'),
    _VibeModeOption('apology', 'Mature Apology', Icons.handshake_outlined,
        'Own it without overdoing it'),
    _VibeModeOption('work', 'Boss Mode', Icons.work_outline_rounded,
        'Sharp, calm & professional'),
    _VibeModeOption('overthinking', 'Overthinking Fix',
        Icons.psychology_outlined, 'Calm down a spiral draft'),
  ];

  static const _captionVibes = [
    'Aesthetic',
    'Minimalist',
    'Witty',
    'Trendy',
    'Confident',
    'Humorous',
    'Savage',
    'Poetic',
    'Professional',
    'Inspirational',
    'Chill',
    'Hustle',
  ];

  static const _bioVibes = [
    'Minimalist',
    'Aesthetic',
    'Witty',
    'Professional',
    'Creative',
    'Bold',
  ];

  static const Map<StudioTab, List<_QuickStarter>> _startersByTab = {
    StudioTab.reply: [
      _QuickStarter(
        tab: StudioTab.reply,
        title: 'Meet the new neighbor',
        prompt:
            'Hey, I just moved in upstairs. Where do you go for good chai around here?',
        option: 'Friendly',
        topIcon: Icons.local_cafe_outlined,
      ),
      _QuickStarter(
        tab: StudioTab.reply,
        title: 'Answer a group chat dare',
        prompt:
            'We saved you a karaoke slot. What song should we put you down for?',
        option: 'Witty',
        topIcon: Icons.mic_none_rounded,
      ),
    ],
    StudioTab.vibeCheck: [
      _QuickStarter(
        tab: StudioTab.vibeCheck,
        title: 'Read between the lines',
        prompt:
            'I saw the photos from last night. Looks like everyone had fun.',
        option: 'decoder',
        topIcon: Icons.forum_outlined,
      ),
      _QuickStarter(
        tab: StudioTab.vibeCheck,
        title: 'Check a work follow-up',
        prompt:
            'Just checking again. Can you send the slides before our 3 pm call?',
        option: 'work',
        topIcon: Icons.work_outline_rounded,
      ),
    ],
    StudioTab.caption: [
      _QuickStarter(
        tab: StudioTab.caption,
        title: 'Post a kitchen outtake',
        prompt:
            'My first homemade pizza stuck to the tray. We ate it with spoons.',
        option: 'Humorous',
        topIcon: Icons.local_pizza_outlined,
      ),
      _QuickStarter(
        tab: StudioTab.caption,
        title: 'Capture the last train home',
        prompt:
            'Rain on the train window, one empty carriage, and my stop coming up.',
        option: 'Poetic',
        topIcon: Icons.train_outlined,
      ),
    ],
    StudioTab.bio: [
      _QuickStarter(
        tab: StudioTab.bio,
        title: 'Introduce a weekend maker',
        prompt:
            'I repair old radios and collect the handwritten notes I find inside them.',
        option: 'Creative',
        topIcon: Icons.radio_rounded,
      ),
      _QuickStarter(
        tab: StudioTab.bio,
        title: 'Find a running buddy',
        prompt:
            'New to running. Looking for a Saturday crew that stops for breakfast.',
        option: 'Witty',
        topIcon: Icons.directions_run_rounded,
      ),
    ],
  };

  int get _maxChars => switch (_activeTab) {
        StudioTab.reply => 500,
        StudioTab.vibeCheck => 600,
        StudioTab.caption => 400,
        StudioTab.bio => 300,
      };

  String get _placeholder => switch (_activeTab) {
        StudioTab.reply => switch (_replyTone) {
            'Savage' => 'Paste what they dared to text you...',
            'Flirty' => 'Drop the text or opener you\'re hesitating on...',
            'Rizz' => 'Paste their message — let\'s cook a comeback...',
            'Opener' => 'Describe their bio, prompt, or vibe...',
            'Unbothered' => 'Paste the drama you want to calmly close...',
            'Professional' => 'Paste the email, Slack, or client message...',
            _ => 'Paste a message to reply to...',
          },
        StudioTab.vibeCheck => switch (_vibeMode) {
            'revival' => 'Paste the last message before the chat went quiet...',
            'excuse' => 'Describe the plan you need to gracefully cancel...',
            'apology' => 'Share what happened and who you\'re apologizing to...',
            'story' => 'Describe their story photo, song, or caption...',
            _ => 'Paste a chat or draft to analyze...',
          },
        StudioTab.caption => 'Describe your photo or reel...',
        StudioTab.bio => 'Share your vibe, role, or interests...',
      };

  Color _pastelForTab(BuildContext context, StudioTab tab) => switch (tab) {
        StudioTab.reply => context.lavenderCard,
        StudioTab.vibeCheck => context.blushCard,
        StudioTab.caption => context.mistCard,
        StudioTab.bio => context.lavenderCard,
      };

  @override
  void initState() {
    super.initState();
    _activeTab = StudioTab.fromId(widget.initialTabId);
    _savedPrompts = ref.read(preferencesServiceProvider).getSavedPresets();
    final lang = (widget.initialLanguage != null &&
            writingLanguages.contains(widget.initialLanguage))
        ? widget.initialLanguage!
        : ref.read(languageProvider);
    if (writingLanguages.contains(lang)) _selectedLanguage = lang;

    if (widget.initialPrompt != null && widget.initialPrompt!.isNotEmpty) {
      final p = widget.initialPrompt!;
      _textController.text = p.characters.take(_maxChars).toString();
    }
    if (widget.initialOption != null) {
      _applyOption(widget.initialOption!);
    }
    _syncFavorites();
  }

  void _applyOption(String option) {
    if (_replyTones.contains(option)) _replyTone = option;
    if (_vibeModes.any((m) => m.id == option)) _vibeMode = option;
    if (_captionVibes.contains(option)) _captionVibe = option;
    if (_bioVibes.contains(option)) _bioVibe = option;
  }

  Future<void> _syncFavorites() async {
    try {
      final db = ref.read(localDatabaseProvider);
      final favs = await db.getItems(onlyFavorites: true, limit: 150);
      if (!mounted || (favs.isEmpty && _favoritedTexts.isEmpty)) return;
      setState(() {
        _favoritedTexts
          ..clear()
          ..addAll(favs.map((i) => i.content));
      });
    } catch (_) {}
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTabId != null &&
        widget.initialTabId != oldWidget.initialTabId) {
      _activeTab = StudioTab.fromId(widget.initialTabId);
    }
    if (widget.initialPrompt != null &&
        widget.initialPrompt != oldWidget.initialPrompt) {
      final p = widget.initialPrompt!;
      _textController.text = p.characters.take(_maxChars).toString();
    }
    if (widget.initialOption != null &&
        widget.initialOption != oldWidget.initialOption) {
      _applyOption(widget.initialOption!);
    }
  }

  @override
  void dispose() {
    _inputFocusNode.dispose();
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _useStarter(_QuickStarter starter) {
    HapticFeedback.selectionClick();
    setState(() {
      _activeTab = starter.tab;
      _applyOption(starter.option);
      _textController.text = starter.prompt;
      _textController.selection =
          TextSelection.collapsed(offset: starter.prompt.length);
    });
    _inputFocusNode.requestFocus();
  }

  Future<void> _savePrompt() async {
    final prompt = _textController.text.trim();
    final prompts = [prompt, ..._savedPrompts.where((item) => item != prompt)]
        .take(8)
        .toList();
    await ref.read(preferencesServiceProvider).setSavedPresets(prompts);
    if (mounted) setState(() => _savedPrompts = prompts);
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final raw = data?.text ?? '';
    if (!mounted) return;
    if (raw.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Clipboard is empty')),
      );
      return;
    }
    final cleaned = ClipboardParser.needsCleanup(raw)
        ? ClipboardParser.cleanChatSnippet(raw)
        : raw.trim();
    final bounded = cleaned.characters.take(_maxChars).toString();
    setState(() {
      _textController.text = bounded;
      _textController.selection =
          TextSelection.collapsed(offset: bounded.length);
    });
    _inputFocusNode.requestFocus();
  }

  String _safeTruncate(String input, int maxCodeUnits) {
    if (input.length <= maxCodeUnits) return input;
    final buf = StringBuffer();
    for (final ch in input.characters) {
      if (buf.length + ch.length > maxCodeUnits) break;
      buf.write(ch);
    }
    return buf.toString();
  }

  Future<void> _toggleFavorite(String text) async {
    final db = ref.read(localDatabaseProvider);
    final category = switch (_activeTab) {
      StudioTab.reply => '$_replyTone • $_selectedLanguage',
      StudioTab.vibeCheck => '$_vibeMode • $_selectedLanguage',
      StudioTab.caption => '$_captionVibe • $_captionPlatform',
      StudioTab.bio => '$_bioVibe • $_bioPlatform',
    };
    final newFav = await db.toggleFavoriteByContent(
      content: text,
      type: _activeTab.id,
      category: category,
      title: text.length > 40 ? '${_safeTruncate(text, 40)}...' : text,
    );
    if (!mounted) return;
    ref.read(historyRevisionProvider.notifier).state++;
    setState(() {
      if (newFav) {
        _favoritedTexts.add(text);
      } else {
        _favoritedTexts.remove(text);
      }
    });
  }

  Future<void> _handleGenerate({String? replyLengthOverride}) async {
    final text = _textController.text.trim();
    if (text.isEmpty) {
      _inputFocusNode.requestFocus();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Type a prompt or tap a starter below')),
      );
      return;
    }

    if (text.length > _maxChars) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Please shorten your ${_activeTab.label.toLowerCase()} input to $_maxChars characters.',
          ),
        ),
      );
      return;
    }

    FocusScope.of(context).unfocus();
    final voiceProfile = ref.read(voiceProfileProvider);
    final tab = _activeTab;
    bool success = false;

    switch (tab) {
      case StudioTab.reply:
        final contextual = '[Context: $_replyContext] $text';
        final contextFits =
            _replyContext.isNotEmpty && contextual.length <= _maxChars;
        if (_replyContext.isNotEmpty && !contextFits && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Message is near the limit; context tag omitted.'),
              duration: Duration(seconds: 2),
            ),
          );
        }
        final req = ReplyRequest(
          message: VoiceProfileService.applyToInputPrompt(
            contextFits ? contextual : text,
            profile: voiceProfile,
            maxLength: _maxChars,
          ),
          tone: _replyTone,
          language: _selectedLanguage,
          length: replyLengthOverride ?? _replyLength,
          count: 3,
        );
        success = await ref.read(replyGenerationProvider.notifier).execute(
              request: req,
              caller: () async {
                final res =
                    await ref.read(apiClientProvider).generateReply(req);
                return VoiceProfileService.formatReplyResponse(
                  res,
                  voiceProfile,
                );
              },
              getCreditsRemaining: (res) => res.creditsRemaining,
              isOfflineFallback: (res) => res.isOfflineFallback,
              buildHistoryItems: (res) => res.suggestions
                  .map(
                    (s) => HistoryItem(
                      id: const Uuid().v4(),
                      title: text.length > 40
                          ? '${_safeTruncate(text, 40)}...'
                          : text,
                      content: s,
                      type: 'reply',
                      category: '$_replyTone • $_selectedLanguage',
                      createdAt: DateTime.now(),
                    ),
                  )
                  .toList(),
              actionType: 'reply',
            );
        break;

      case StudioTab.vibeCheck:
        final req = VibeCheckRequest(
          text: VoiceProfileService.applyToInputPrompt(
            text,
            profile: voiceProfile,
            maxLength: _maxChars,
          ),
          mode: _vibeMode,
          language: _selectedLanguage,
        );
        success = await ref.read(vibeCheckGenerationProvider.notifier).execute(
              request: req,
              caller: () async {
                final res = await ref.read(apiClientProvider).checkVibe(req);
                return VoiceProfileService.formatVibeCheckResponse(
                  res,
                  voiceProfile,
                );
              },
              getCreditsRemaining: (res) => res.creditsRemaining,
              isOfflineFallback: (res) => res.isOfflineFallback,
              buildHistoryItems: (res) => [
                HistoryItem(
                  id: const Uuid().v4(),
                  title: 'Vibe Check: ${res.score}/100 (${res.title})',
                  content:
                      '${res.verdict}\n\nTop Rewrite:\n${res.rewrites.isNotEmpty ? res.rewrites.first : ''}',
                  type: 'vibe_check',
                  category: '$_vibeMode • $_selectedLanguage',
                  createdAt: DateTime.now(),
                ),
              ],
              actionType: 'vibe_check',
            );
        break;

      case StudioTab.caption:
        final req = CaptionRequest(
          topic: VoiceProfileService.applyToInputPrompt(
            text,
            profile: voiceProfile,
            maxLength: _maxChars,
          ),
          tone: _captionVibe,
          language: _selectedLanguage,
          platform: _captionPlatform,
          includeHooks: true,
          includeHashtags: true,
        );
        success = await ref.read(captionGenerationProvider.notifier).execute(
              request: req,
              caller: () async {
                final res =
                    await ref.read(apiClientProvider).generateCaption(req);
                return VoiceProfileService.formatCaptionResponse(
                  res,
                  voiceProfile,
                );
              },
              getCreditsRemaining: (res) => res.creditsRemaining,
              isOfflineFallback: (res) => res.isOfflineFallback,
              buildHistoryItems: (res) => res.captions
                  .map(
                    (c) => HistoryItem(
                      id: const Uuid().v4(),
                      title: text.length > 40
                          ? '${_safeTruncate(text, 40)}...'
                          : text,
                      content: res.hashtags.isEmpty
                          ? c
                          : '$c\n\n${res.hashtags.join(' ')}',
                      type: 'caption',
                      category: '$_captionVibe • $_captionPlatform',
                      createdAt: DateTime.now(),
                    ),
                  )
                  .toList(),
              actionType: 'caption',
            );
        break;

      case StudioTab.bio:
        final req = BioRequest(
          interests: VoiceProfileService.applyToInputPrompt(
            text,
            profile: voiceProfile,
            maxLength: _maxChars,
          ),
          platform: _bioPlatform,
          vibe: _bioVibe,
          language: _selectedLanguage,
          includeUsernames: true,
        );
        success = await ref.read(bioGenerationProvider.notifier).execute(
              request: req,
              caller: () async {
                final res = await ref.read(apiClientProvider).generateBio(req);
                return VoiceProfileService.formatBioResponse(res, voiceProfile);
              },
              getCreditsRemaining: (res) => res.creditsRemaining,
              isOfflineFallback: (res) => res.isOfflineFallback,
              buildHistoryItems: (res) => res.bios
                  .map(
                    (b) => HistoryItem(
                      id: const Uuid().v4(),
                      title: 'Bio for $_bioPlatform',
                      content: b,
                      type: 'bio',
                      category: '$_bioVibe • $_bioPlatform',
                      createdAt: DateTime.now(),
                    ),
                  )
                  .toList(),
              actionType: 'bio',
            );
        break;
    }

    if (!mounted) return;
    final quotaExceeded = switch (tab) {
      StudioTab.reply => ref.read(replyGenerationProvider).isQuotaExceeded,
      StudioTab.vibeCheck =>
        ref.read(vibeCheckGenerationProvider).isQuotaExceeded,
      StudioTab.caption => ref.read(captionGenerationProvider).isQuotaExceeded,
      StudioTab.bio => ref.read(bioGenerationProvider).isQuotaExceeded,
    };
    if (quotaExceeded) {
      _showOutOfCreditsSheet();
      return;
    }

    if (success) {
      HapticFeedback.lightImpact();
      final pipText = switch (tab) {
        StudioTab.reply =>
          ref.read(replyGenerationProvider).result?.suggestions.firstOrNull,
        StudioTab.vibeCheck =>
          ref.read(vibeCheckGenerationProvider).result?.rewrites.firstOrNull ??
              ref.read(vibeCheckGenerationProvider).result?.verdict,
        StudioTab.caption =>
          ref.read(captionGenerationProvider).result?.captions.firstOrNull,
        StudioTab.bio =>
          ref.read(bioGenerationProvider).result?.bios.firstOrNull,
      };
      if (pipText != null && pipText.trim().isNotEmpty) {
        final pipLabel = switch (tab) {
          StudioTab.reply => 'Latest reply',
          StudioTab.vibeCheck => 'Vibe check',
          StudioTab.caption => 'Latest caption',
          StudioTab.bio => 'Latest bio',
        };
        unawaited(
          ref
              .read(pipServiceProvider)
              .updateContent(text: pipText, label: pipLabel),
        );
      }
      final prefs = ref.read(preferencesServiceProvider);
      unawaited(prefs.recordLanguageUsed(_selectedLanguage));
      unawaited(prefs.recordToneUsed(switch (tab) {
        StudioTab.reply => _replyTone,
        StudioTab.vibeCheck => _vibeMode,
        StudioTab.caption => _captionVibe,
        StudioTab.bio => _bioVibe,
      }));
      unawaited(ref.read(streakProvider.notifier).recordAction('generate'));
      if (widget.fromChallenge && !_challengeAwarded) {
        _challengeAwarded = true;
        await ref.read(preferencesServiceProvider).incrementChallengesSolved();
        if (!mounted) return;
        ref.read(streakProvider.notifier).recordAction('challenge');
      }
      if (mounted) {
        final latestQuota = ref.read(quotaProvider);
        if (!latestQuota.isPro &&
            latestQuota.canWatchRewardedAd &&
            latestQuota.totalCreditsRemaining <= 1) {
          ref.read(adMobServiceProvider).ensureRewardedPreloaded();
        }
        ref.read(reviewServiceProvider).checkAndPromptReview(context);
        await ref
            .read(achievementServiceProvider)
            .checkAndUnlockAchievements(context: context);
      }
    }
  }

  void _handleRemix(String preset) {
    String? replyLengthOverride;
    setState(() {
      if (preset == 'shorter' && _activeTab == StudioTab.reply) {
        replyLengthOverride = 'short';
      } else if (preset == 'bolder') {
        if (_activeTab == StudioTab.reply) _replyTone = 'Savage';
        if (_activeTab == StudioTab.caption) _captionVibe = 'Confident';
        if (_activeTab == StudioTab.bio) _bioVibe = 'Bold';
        if (_activeTab == StudioTab.vibeCheck) _vibeMode = 'roast';
      }
    });
    _handleGenerate(replyLengthOverride: replyLengthOverride);
  }

  Future<void> _watchRewardedAd() async {
    final quota = ref.read(quotaProvider);
    if (_isWatchingAd || quota.isPro || !quota.canWatchRewardedAd) return;

    void notify(String message) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }

    if (kIsWeb && !kDebugMode) {
      notify('Rewarded ads are only available on mobile.');
      return;
    }

    setState(() => _isWatchingAd = true);
    try {
      final adMob = ref.read(adMobServiceProvider);
      final apiClient = ref.read(apiClientProvider);
      final quotaNotifier = ref.read(quotaProvider.notifier);
      final userId = ref.read(preferencesServiceProvider).getAppInstanceId();
      String? nonce;
      try {
        nonce = await apiClient.requestAdNonce(purpose: 'credits');
      } on ApiException catch (e) {
        if (e.statusCode == 429 || e.code == 'DAILY_REWARD_LIMIT_REACHED') {
          unawaited(quotaNotifier.refresh());
          notify(e.message);
          return;
        }
      }
      if (!mounted || ref.read(quotaProvider).isPro) return;

      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final rewardId = 'rew_$timestamp';
      // Android's show() returns before the full-screen ad closes, and
      // onAdDismissedFullScreenContent can arrive slightly before onUserEarnedReward.
      // Track explicit failure separately so earned rewards are never dropped.
      final closed = Completer<bool>();
      bool adFailed = false;
      bool notifiedResult = false;
      Future<bool>? verification;
      final shown = await adMob.showRewardedAd(
        userId: userId,
        customData: jsonEncode({
          'userId': userId,
          if (nonce != null) 'nonce': nonce,
          'rewardId': rewardId,
          'timestamp': timestamp,
        }),
        onRewardEarned: (_) {
          if (adFailed) return;
          if (verification != null) return;
          // Do not drop late onRewardEarned callbacks delivered after onAdClosed
          // by certain Android AdMob SDK versions or mediation adapters.
          verification = quotaNotifier
              .grantRewardCredit(nonce: nonce, rewardId: rewardId)
              .catchError((_) => false);
          if (closed.isCompleted && !notifiedResult) {
            notifiedResult = true;
            unawaited(verification!.then((ok) {
              notify(ok
                  ? '+3 credits added'
                  : 'Could not verify reward. Please try again.');
            }));
          }
        },
        onAdClosed: () {
          if (!closed.isCompleted) closed.complete(true);
        },
        onAdFailed: () {
          adFailed = true;
          if (!closed.isCompleted) closed.complete(false);
        },
      );
      if (!shown || !await closed.future) {
        adFailed = true;
        final errCode = adMob.lastRewardedErrorCode;
        final msg = errCode == 3
            ? 'No ad available right now. Please try again shortly.'
            : errCode != null
                ? 'Could not load ad right now (code $errCode). Please try again.'
                : 'Ad is loading. Please try again in a moment.';
        notify(msg);
      } else if (verification != null && !notifiedResult) {
        notifiedResult = true;
        notify(await verification!
            ? '+3 credits added'
            : 'Could not verify reward. Please try again.');
      }
    } catch (_) {
      notify('Could not load the ad. Please try again.');
    } finally {
      if (mounted) setState(() => _isWatchingAd = false);
    }
  }

  Future<void> _showOutOfCreditsSheet() async {
    final quota = ref.read(quotaProvider);
    if (!quota.isPro && quota.canWatchRewardedAd) {
      ref.read(adMobServiceProvider).ensureRewardedPreloaded();
    }
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const MixedWeightHeadline(
                segments: [
                  ('Out of ', false),
                  ('credits', true),
                  (' today', false),
                ],
                fontSize: 24,
              ),
              const SizedBox(height: 8),
              Text(
                'Upgrade to Pro for 200 monthly generations, or watch an ad when available.',
                style: TextStyle(
                  fontSize: 13.5,
                  color: context.textSecondary,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(sheetCtx);
                    context.push('/paywall');
                  },
                  child: const Text('Upgrade to Pro'),
                ),
              ),
              if (!quota.isPro && quota.canWatchRewardedAd) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: _isWatchingAd
                        ? null
                        : () async {
                            Navigator.pop(sheetCtx);
                            await _watchRewardedAd();
                          },
                    child: const Text('Watch ad for +3 credits'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  bool get _hasActiveResult => switch (_activeTab) {
        StudioTab.reply => ref.watch(replyGenerationProvider).result != null ||
            ref.watch(replyGenerationProvider).isGenerating ||
            ref.watch(replyGenerationProvider).errorMessage != null,
        StudioTab.vibeCheck =>
          ref.watch(vibeCheckGenerationProvider).result != null ||
              ref.watch(vibeCheckGenerationProvider).isGenerating ||
              ref.watch(vibeCheckGenerationProvider).errorMessage != null,
        StudioTab.caption =>
          ref.watch(captionGenerationProvider).result != null ||
              ref.watch(captionGenerationProvider).isGenerating ||
              ref.watch(captionGenerationProvider).errorMessage != null,
        StudioTab.bio => ref.watch(bioGenerationProvider).result != null ||
            ref.watch(bioGenerationProvider).isGenerating ||
            ref.watch(bioGenerationProvider).errorMessage != null,
      };

  bool get _isGenerating => switch (_activeTab) {
        StudioTab.reply => ref.watch(replyGenerationProvider).isGenerating,
        StudioTab.vibeCheck =>
          ref.watch(vibeCheckGenerationProvider).isGenerating,
        StudioTab.caption => ref.watch(captionGenerationProvider).isGenerating,
        StudioTab.bio => ref.watch(bioGenerationProvider).isGenerating,
      };

  String? get _activeError => switch (_activeTab) {
        StudioTab.reply => ref.watch(replyGenerationProvider).errorMessage,
        StudioTab.vibeCheck =>
          ref.watch(vibeCheckGenerationProvider).errorMessage,
        StudioTab.caption => ref.watch(captionGenerationProvider).errorMessage,
        StudioTab.bio => ref.watch(bioGenerationProvider).errorMessage,
      };

  @override
  Widget build(BuildContext context) {
    final isWide = AppNavigationScaffold.showsSidebar(context);
    final hasResults = _hasActiveResult;
    final isGenerating = _isGenerating;
    final errorMsg = _activeError;
    final starters = _startersByTab[_activeTab] ?? const [];

    return AppNavigationScaffold(
      currentIndex: 0,
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.enter, meta: true):
                _handleGenerate,
            const SingleActivator(LogicalKeyboardKey.enter, control: true):
                _handleGenerate,
          },
          child: Column(
            children: [
              DribbbleTopBar(showMenu: !isWide, maxWidth: 1050),
              Expanded(
                child: SingleChildScrollView(
                  controller: _scrollController,
                  physics: const BouncingScrollPhysics(),
                  padding: EdgeInsets.symmetric(horizontal: isWide ? 28 : 0),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1050),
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

                          StudioBanner(
                            title: switch (_activeTab) {
                              StudioTab.reply => 'What are we replying to?',
                              StudioTab.caption => 'Give your post a caption.',
                              StudioTab.vibeCheck => 'How does it sound?',
                              StudioTab.bio => 'Introduce yourself.',
                            },
                            description: switch (_activeTab) {
                              StudioTab.reply =>
                                'Paste a message and pick a reply that sounds like you.',
                              StudioTab.caption =>
                                'Describe your photo, video or idea.',
                              StudioTab.vibeCheck =>
                                'Explore how someone might read a message.',
                              StudioTab.bio =>
                                'Turn a few of your interests into a short profile.',
                            },
                            icon: _activeTab == StudioTab.reply
                                ? null
                                : _activeTab.icon,
                          ),
                          const SizedBox(height: 12),
                          _buildDailyPulseStrip(context),
                          const SizedBox(height: 14),
                          Wrap(spacing: 8, runSpacing: 4, children: [
                            for (final tab in StudioTab.values)
                              ChoiceChip(
                                label: Text(tab.label),
                                avatar: isWide
                                    ? Icon(tab.icon,
                                        size: 17,
                                        color: _activeTab == tab
                                            ? context.activeOnInk
                                            : context.textSecondary)
                                    : null,
                                labelPadding:
                                    const EdgeInsets.symmetric(horizontal: 5),
                                showCheckmark: false,
                                selected: tab == _activeTab,
                                selectedColor: context.activeInk,
                                labelStyle: TextStyle(
                                    color: tab == _activeTab
                                        ? context.activeOnInk
                                        : context.textPrimary),
                                onSelected: (_) {
                                  HapticFeedback.selectionClick();
                                  setState(() {
                                    _activeTab = tab;
                                    if (_textController.text.length >
                                        _maxChars) {
                                      final trimmed = _safeTruncate(
                                          _textController.text, _maxChars);
                                      _textController.value = TextEditingValue(
                                        text: trimmed,
                                        selection: TextSelection.collapsed(
                                            offset: trimmed.length),
                                      );
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                              'Shortened draft to $_maxChars chars for ${tab.label}.'),
                                          duration: const Duration(seconds: 2),
                                        ),
                                      );
                                    }
                                  });
                                },
                              ),
                          ]),
                          if (!ref.watch(quotaProvider).isPro &&
                              ref.watch(quotaProvider).canWatchRewardedAd &&
                              (!kIsWeb || kDebugMode)) ...[
                            const SizedBox(height: 10),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: ActionChip(
                                avatar: Icon(
                                    _isWatchingAd
                                        ? Icons.hourglass_top_rounded
                                        : Icons.play_circle_outline_rounded,
                                    size: 16),
                                label: const Text('Free +3 credits'),
                                onPressed:
                                    _isWatchingAd ? null : _watchRewardedAd,
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          LayoutBuilder(builder: (context, constraints) {
                            final composer = _buildComposerCard(context,
                                isGenerating: isGenerating);
                            if (hasResults || starters.isEmpty) return composer;
                            final examples = _exampleList(starters);
                            if (constraints.maxWidth < 720) {
                              return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    composer,
                                    const SizedBox(height: 18),
                                    examples,
                                  ]);
                            }
                            return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(flex: 5, child: composer),
                                  const SizedBox(width: 18),
                                  Expanded(flex: 3, child: examples),
                                ]);
                          }),
                          // 4. Live Results / Loading / Error OR 2 Mode Starters
                          if (isGenerating) ...[
                            const SizedBox(height: 18),
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: context.surfaceBg,
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(color: context.borderCol),
                              ),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: context.activeInk,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    'Drafting your ${_activeTab.label.toLowerCase()}…',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w500,
                                      color: context.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ] else if (errorMsg != null) ...[
                            const SizedBox(height: 18),
                            ErrorView(
                              message: errorMsg,
                              onRetry: _handleGenerate,
                            ),
                          ] else if (hasResults) ...[
                            const SizedBox(height: 22),
                            _buildResultsStream(context),
                          ],
                          const SizedBox(height: 16),
                          _buildDiscoveryStrip(context),
                          const SizedBox(height: 24),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
              ),
              const AdaptiveBannerWidget(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _exampleList(List<_QuickStarter> starters) {
    final showSaved = _showSaved && _favoritedTexts.isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.surfaceBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: context.borderCol),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  showSaved ? 'Saved creations' : 'Need a starting point?',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (_favoritedTexts.isNotEmpty)
                FilterChip(
                  label: const Text('Saved only'),
                  selected: _showSaved,
                  onSelected: (value) => setState(() => _showSaved = value),
                ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            showSaved
                ? 'Tap to reuse a saved creation.'
                : 'Choose an idea to fill your draft.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: context.textSecondary,
                ),
          ),
          const SizedBox(height: 16),
          if (showSaved)
            for (final prompt in _favoritedTexts.take(8))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: Colors.transparent,
                  child: ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: context.borderCol),
                    ),
                    title: Text(prompt,
                        maxLines: 2, overflow: TextOverflow.ellipsis),
                    trailing: const Icon(Icons.arrow_forward_rounded, size: 18),
                    onTap: () {
                      final text = _safeTruncate(prompt, _maxChars);
                      setState(() => _textController.value = TextEditingValue(
                            text: text,
                            selection:
                                TextSelection.collapsed(offset: text.length),
                          ));
                      _inputFocusNode.requestFocus();
                    },
                  ),
                ),
              )
          else
            for (final starter in starters)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: _pastelForTab(context, starter.tab),
                  borderRadius: BorderRadius.circular(16),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => _useStarter(starter),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(starter.topIcon,
                              size: 20, color: context.textPrimary),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(starter.title,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700)),
                                const SizedBox(height: 5),
                                Text(starter.prompt,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: context.textSecondary,
                                        )),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(Icons.arrow_outward_rounded,
                              size: 17, color: context.textPrimary),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Widget _buildComposerCard(
    BuildContext context, {
    required bool isGenerating,
  }) {
    final bg = _pastelForTab(context, _activeTab);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Clean rounded white input box
          Container(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
            decoration: BoxDecoration(
              color: context.surfaceBg,
              borderRadius: BorderRadius.circular(22),
            ),
            child: TextField(
              controller: _textController,
              focusNode: _inputFocusNode,
              maxLength: _maxChars,
              minLines: 3,
              maxLines: 7,
              style: TextStyle(
                fontSize: 15,
                height: 1.5,
                color: context.textPrimary,
              ),
              decoration: InputDecoration(
                hintText: _placeholder,
                hintStyle: TextStyle(
                  fontSize: 14.5,
                  color: context.textMuted,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                contentPadding: EdgeInsets.zero,
                counterText: '',
              ),
            ),
          ),

          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _textController,
            builder: (context, value, child) =>
                ClipboardParser.needsCleanup(value.text)
                    ? child!
                    : const SizedBox.shrink(),
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: ActionChip(
                  label: const Text('Clean chat timestamps'),
                  avatar: const Icon(Icons.cleaning_services_outlined, size: 14),
                  backgroundColor: context.surfaceBg,
                  onPressed: () {
                    _textController.text =
                        ClipboardParser.cleanChatSnippet(_textController.text);
                  },
                ),
              ),
            ),
          ),

          if (_activeTab == StudioTab.vibeCheck) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: _vibeModes.length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (context, idx) {
                  final mode = _vibeModes[idx];
                  final selected = mode.id == _vibeMode;
                  return ChoiceChip(
                    avatar: Icon(
                      mode.icon,
                      size: 14,
                      color: selected
                          ? context.activeOnInk
                          : context.textSecondary,
                    ),
                    label: Text(mode.label),
                    showCheckmark: false,
                    selected: selected,
                    selectedColor: context.activeInk,
                    backgroundColor: context.surfaceBg,
                    visualDensity: VisualDensity.compact,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: selected
                          ? context.activeOnInk
                          : context.textPrimary,
                    ),
                    onSelected: (_) {
                      HapticFeedback.selectionClick();
                      setState(() => _vibeMode = mode.id);
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _vibeModes.firstWhere((m) => m.id == _vibeMode).hint,
              style: TextStyle(
                fontSize: 12,
                color: context.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],

          const SizedBox(height: 14),

          Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (_activeTab != StudioTab.vibeCheck) _buildPrimaryModePicker(),
                LanguagePicker(
                  selectedLanguage: _selectedLanguage,
                  onChanged: (l) {
                    setState(() => _selectedLanguage = l);
                    ref.read(languageProvider.notifier).setLanguage(l);
                  },
                ),
                ActionChip(
                  avatar: Icon(
                    Icons.record_voice_over_outlined,
                    size: 15,
                    color: ref.watch(voiceProfileProvider).enabled
                        ? context.activeOnInk
                        : context.textPrimary,
                  ),
                  label: Text(
                    ref.watch(voiceProfileProvider).enabled
                        ? 'Voice On'
                        : 'Voice',
                  ),
                  backgroundColor: ref.watch(voiceProfileProvider).enabled
                      ? context.activeInk
                      : context.surfaceBg,
                  labelStyle: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: ref.watch(voiceProfileProvider).enabled
                        ? context.activeOnInk
                        : context.textPrimary,
                  ),
                  onPressed: () => VoiceProfileSheet.show(context),
                ),
                TextButton.icon(
                  onPressed: _pasteFromClipboard,
                  icon: const Icon(Icons.content_paste_rounded, size: 16),
                  label: const Text('Paste text'),
                ),
              ]),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: isGenerating ? null : _handleGenerate,
            style: FilledButton.styleFrom(
                backgroundColor: context.activeInk,
                foregroundColor: context.activeOnInk,
                minimumSize: const Size(0, 48)),
            icon: const Icon(Icons.auto_awesome_rounded, size: 18),
            label: Text(isGenerating
                ? 'Writing…'
                : switch (_activeTab) {
                    StudioTab.reply => 'Suggest replies',
                    StudioTab.caption => 'Write captions',
                    StudioTab.vibeCheck => 'Check the tone',
                    StudioTab.bio => 'Write a bio',
                  }),
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: Icon(
                  _showWritingOptions ? Icons.expand_less : Icons.expand_more),
              label: const Text('Writing options'),
              onPressed: () =>
                  setState(() => _showWritingOptions = !_showWritingOptions),
            ),
          ),
          if (_showWritingOptions)
            Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (_activeTab == StudioTab.reply)
                    _PillDropdown<String>(
                      value: _replyLength,
                      options: const ['short', 'medium', 'detailed'],
                      labelBuilder: (v) => v[0].toUpperCase() + v.substring(1),
                      onSelected: (v) => setState(() => _replyLength = v),
                    ),
                  if (_activeTab == StudioTab.reply)
                    _PillDropdown<String>(
                      value: _replyContext,
                      options: const [
                        '',
                        'Friend',
                        'Crush / Dating',
                        'Work / Client',
                        'Acquaintance'
                      ],
                      labelBuilder: (v) => v.isEmpty ? 'Context' : v,
                      onSelected: (v) => setState(() => _replyContext = v),
                    ),
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _textController,
                    builder: (context, value, _) {
                      final text = value.text.trim();
                      if (text.isEmpty) return const SizedBox.shrink();
                      final saved = _savedPrompts.contains(text);
                      return ActionChip(
                        label: Text(saved ? 'Prompt saved' : 'Save prompt'),
                        onPressed: saved ? null : _savePrompt,
                      );
                    },
                  ),
                  if (_savedPrompts.isNotEmpty)
                    PopupMenuButton<String>(
                      tooltip: 'Use a saved prompt',
                      onSelected: (prompt) {
                        final text = _safeTruncate(prompt, _maxChars);
                        setState(() => _textController.value = TextEditingValue(
                            text: text,
                            selection:
                                TextSelection.collapsed(offset: text.length)));
                      },
                      itemBuilder: (_) => [
                        for (final prompt in _savedPrompts)
                          PopupMenuItem(
                              value: prompt,
                              child: Text(prompt,
                                  maxLines: 2, overflow: TextOverflow.ellipsis))
                      ],
                      icon: const Icon(Icons.bookmarks_outlined),
                    ),
                  if (_activeTab == StudioTab.caption ||
                      _activeTab == StudioTab.bio)
                    _PillDropdown<String>(
                      value: _activeTab == StudioTab.caption
                          ? _captionPlatform
                          : _bioPlatform,
                      options: _activeTab == StudioTab.caption
                          ? const [
                              'Instagram',
                              'Instagram Reels',
                              'Instagram Post',
                              'TikTok',
                              'WhatsApp Status',
                              'YouTube Shorts',
                              'Threads & X',
                              'General Social Media'
                            ]
                          : const [
                              'Instagram',
                              'LinkedIn',
                              'Twitter/X',
                              'WhatsApp',
                              'Dating App',
                              'General Profile'
                            ],
                      labelBuilder: (v) => v,
                      onSelected: (v) => setState(() {
                        if (_activeTab == StudioTab.caption) {
                          _captionPlatform = v;
                        } else {
                          _bioPlatform = v;
                        }
                      }),
                    ),
                ]),
        ],
      ),
    );
  }

  Widget _buildDailyPulseStrip(BuildContext context) {
    final streak = ref.watch(streakProvider);
    const milestones = [(3, 1), (7, 1), (30, 2)];

    String? milestoneLabel;
    bool milestoneClaimable = false;
    for (final (day, credits) in milestones) {
      if (streak.claimedMilestones.contains(day)) continue;
      if (streak.currentStreak >= day) {
        milestoneLabel = 'Claim +$credits credit';
        milestoneClaimable = true;
      } else {
        final left = day - streak.currentStreak;
        milestoneLabel = '+$credits credit in ${left}d';
      }
      break;
    }

    final streakLabel = streak.checkedInToday
        ? '${streak.currentStreak}d done today'
        : streak.currentStreak > 0
            ? '${streak.currentStreak}d streak · keep alive'
            : 'Start streak';

    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        _PulsePill(
          icon: streak.checkedInToday
              ? Icons.check_circle_rounded
              : Icons.local_fire_department_rounded,
          label: streakLabel,
          backgroundColor: streak.checkedInToday
              ? AppColors.success.withValues(alpha: 0.14)
              : context.blushCard,
          foregroundColor:
              streak.checkedInToday ? AppColors.success : context.textPrimary,
          onTap: () => context.push('/streaks'),
        ),
        if (milestoneLabel != null)
          _PulsePill(
            icon: milestoneClaimable
                ? Icons.card_giftcard_rounded
                : Icons.stars_rounded,
            label: milestoneLabel,
            backgroundColor: milestoneClaimable
                ? context.activeInk
                : context.lavenderCard,
            foregroundColor: milestoneClaimable
                ? context.activeOnInk
                : context.textPrimary,
            onTap: () => context.push('/streaks'),
          ),
        _PulsePill(
          icon: Icons.bolt_rounded,
          label: 'Daily Spark · +25 XP',
          backgroundColor: context.mistCard,
          foregroundColor: context.textPrimary,
          onTap: () => context.push('/challenge'),
        ),
      ],
    );
  }

  Widget _buildDiscoveryStrip(BuildContext context) {
    final auraId = ref.watch(auraArchetypeProvider);
    final auraInfo = AuraArchetypeInfo.fromId(auraId);

    return LayoutBuilder(
      builder: (context, constraints) {
        final auraCard = _DiscoveryCard(
          backgroundColor: context.blushCard,
          icon: Icons.radar_rounded,
          badge: auraInfo != null ? 'YOUR AURA' : '60S QUIZ',
          title: auraInfo != null ? auraInfo.shortTitle : 'Aura Quiz',
          subtitle: auraInfo != null
              ? 'Tap to view radar or use ${auraInfo.defaultTone} tone'
              : 'Find your texting archetype & unlock voice preset',
          onTap: () => context.push('/aura-radar'),
        );
        final sparkCard = _DiscoveryCard(
          backgroundColor: context.mistCard,
          icon: Icons.lightbulb_outline_rounded,
          badge: '+25 XP',
          title: 'Daily Spark',
          subtitle: 'Try today’s prompt challenge & grow your streak',
          onTap: () => context.push('/challenge'),
        );
        final inviteCard = _DiscoveryCard(
          backgroundColor: context.lavenderCard,
          icon: Icons.card_giftcard_rounded,
          badge: '+2 CREDITS',
          title: 'Invite Friends',
          subtitle: 'Share your code — you both earn 2 free credits',
          onTap: () => ReferralModal.show(context),
        );

        if (constraints.maxWidth < 520) {
          return Column(
            children: [
              auraCard,
              const SizedBox(height: 10),
              sparkCard,
              const SizedBox(height: 10),
              inviteCard,
            ],
          );
        }
        return Column(
          children: [
            Row(
              children: [
                Expanded(child: auraCard),
                const SizedBox(width: 12),
                Expanded(child: sparkCard),
              ],
            ),
            const SizedBox(height: 12),
            inviteCard,
          ],
        );
      },
    );
  }

  Widget _buildPrimaryModePicker() {
    return switch (_activeTab) {
      StudioTab.reply => _PillDropdown<String>(
          value: _replyTone,
          options: _replyTones,
          labelBuilder: (t) => t,
          onSelected: (t) => setState(() => _replyTone = t),
        ),
      StudioTab.vibeCheck => _PillDropdown<String>(
          value: _vibeMode,
          options: _vibeModes.map((m) => m.id).toList(),
          labelBuilder: (id) => _vibeModes.firstWhere((m) => m.id == id).label,
          onSelected: (id) => setState(() => _vibeMode = id),
        ),
      StudioTab.caption => _PillDropdown<String>(
          value: _captionVibe,
          options: _captionVibes,
          labelBuilder: (v) => v,
          onSelected: (v) => setState(() => _captionVibe = v),
        ),
      StudioTab.bio => _PillDropdown<String>(
          value: _bioVibe,
          options: _bioVibes,
          labelBuilder: (v) => v,
          onSelected: (v) => setState(() => _bioVibe = v),
        ),
    };
  }

  Widget _buildResultsStream(BuildContext context) {
    final referralCode =
        ref.read(preferencesServiceProvider).getReferralCode();
    final pip = ref.watch(pipServiceProvider);
    final remixRow = Wrap(
      spacing: 8,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text('Results', style: Theme.of(context).textTheme.titleMedium),
        for (final (id, label) in [
          if (_activeTab == StudioTab.reply) ('shorter', 'Shorter'),
          ('bolder', 'Bolder'),
          ('retry', 'Retry'),
        ])
          ActionChip(label: Text(label), onPressed: () => _handleRemix(id)),
        if (pip.isSupported)
          ActionChip(
            avatar: const Icon(Icons.picture_in_picture_alt_rounded, size: 15),
            label: const Text('Pin'),
            onPressed: () {
              final currentText = switch (_activeTab) {
                StudioTab.reply => ref
                    .read(replyGenerationProvider)
                    .result
                    ?.suggestions
                    .firstOrNull,
                StudioTab.vibeCheck => ref
                        .read(vibeCheckGenerationProvider)
                        .result
                        ?.rewrites
                        .firstOrNull ??
                    ref.read(vibeCheckGenerationProvider).result?.verdict,
                StudioTab.caption => ref
                    .read(captionGenerationProvider)
                    .result
                    ?.captions
                    .firstOrNull,
                StudioTab.bio =>
                  ref.read(bioGenerationProvider).result?.bios.firstOrNull,
              };
              final currentLabel = switch (_activeTab) {
                StudioTab.reply => 'Latest reply',
                StudioTab.vibeCheck => 'Vibe check',
                StudioTab.caption => 'Latest caption',
                StudioTab.bio => 'Latest bio',
              };
              unawaited(pip.enterPip(text: currentText, label: currentLabel));
            },
          ),
      ],
    );

    switch (_activeTab) {
      case StudioTab.reply:
        final res = ref.watch(replyGenerationProvider).result;
        if (res == null) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            remixRow,
            const SizedBox(height: 12),
            for (int i = 0; i < res.suggestions.length; i++)
              ResultCard(
                key: ValueKey('reply_${i}_${res.suggestions[i].hashCode}'),
                content: res.suggestions[i],
                subtitle: 'Option 0${i + 1}',
                category: 'reply',
                referralCode: referralCode,
                cardAuthor: '$_replyTone · replyvibe',
                cardTemplateId: 'pastel_lavender',
                isFavorite: _favoritedTexts.contains(res.suggestions[i]),
                onFavoriteToggle: () => _toggleFavorite(res.suggestions[i]),
              ),
          ],
        );

      case StudioTab.vibeCheck:
        final res = ref.watch(vibeCheckGenerationProvider).result;
        if (res == null) return const SizedBox.shrink();
        final verdictShareText =
            '${res.title} (${res.score}/100)\n\n${res.verdict}';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            remixRow,
            const SizedBox(height: 12),
            StatMetricCard(
              backgroundColor: context.blushCard,
              icon: Icons.radar_rounded,
              title: res.title,
              badgeLabel: '${res.score}% Vibe',
              value: '${res.score}',
              totalLabel: '/ 100',
              progress: res.score / 100,
              meterColor: AppColors.blushPink,
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: context.surfaceBg,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: context.borderCol),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    res.verdict,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.55,
                      color: context.textSecondary,
                    ),
                  ),
                  if (res.tags.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final tag in res.tags)
                          Chip(
                            label: Text(tag,
                                style: const TextStyle(fontSize: 11.5)),
                            visualDensity: VisualDensity.compact,
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      TextButton.icon(
                        onPressed: () {
                          Clipboard.setData(
                              ClipboardData(text: verdictShareText));
                          HapticFeedback.lightImpact();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Verdict copied to clipboard'),
                              duration: Duration(seconds: 2),
                            ),
                          );
                        },
                        style: TextButton.styleFrom(
                          backgroundColor: context.blushCard,
                          foregroundColor: context.textPrimary,
                          minimumSize: const Size(48, 40),
                        ),
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        label: const Text('Copy'),
                      ),
                      TextButton.icon(
                        onPressed: () => ShareService.shareText(
                          ShareService.formatShareText(
                            verdictShareText,
                            referralCode: referralCode,
                          ),
                        ),
                        style: TextButton.styleFrom(
                          backgroundColor: context.blushCard,
                          foregroundColor: context.textPrimary,
                          minimumSize: const Size(48, 40),
                        ),
                        icon: const Icon(Icons.ios_share_rounded, size: 16),
                        label: const Text('Share'),
                      ),
                      TextButton.icon(
                        onPressed: () => context.push('/card-maker', extra: {
                          'text': res.verdict,
                          'author': '${res.score}/100 · ${res.title}',
                          'templateId': 'pastel_blush',
                          'aspectRatio': 9 / 16,
                        }),
                        style: TextButton.styleFrom(
                          backgroundColor: context.activeInk,
                          foregroundColor: context.activeOnInk,
                          minimumSize: const Size(48, 40),
                        ),
                        icon: const Icon(Icons.style_outlined, size: 16),
                        label: const Text('Make card'),
                      ),
                      Builder(
                        builder: (context) {
                          final verdictKey = '${res.title}: ${res.verdict}';
                          final isReported =
                              _reportedVerdicts.contains(verdictKey);
                          return TextButton.icon(
                            onPressed: isReported
                                ? null
                                : () async {
                                    final reported =
                                        await showReportAiContentDialog(
                                      context,
                                      category: 'vibe_check',
                                      content: verdictKey,
                                    );
                                    if (reported && mounted) {
                                      setState(() =>
                                          _reportedVerdicts.add(verdictKey));
                                    }
                                  },
                            icon: Icon(
                              isReported
                                  ? Icons.flag_rounded
                                  : Icons.flag_outlined,
                              size: 16,
                            ),
                            label: Text(
                              isReported ? 'Reported' : 'Report AI verdict',
                              style: const TextStyle(fontSize: 12),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            for (int i = 0; i < res.rewrites.length; i++)
              ResultCard(
                key: ValueKey('vibe_${i}_${res.rewrites[i].hashCode}'),
                content: res.rewrites[i],
                subtitle: 'Rewrite 0${i + 1}',
                category: 'vibe_check',
                referralCode: referralCode,
                cardAuthor: '${res.score}/100 · ${res.title}',
                cardTemplateId: 'pastel_blush',
                isFavorite: _favoritedTexts.contains(res.rewrites[i]),
                onFavoriteToggle: () => _toggleFavorite(res.rewrites[i]),
              ),
          ],
        );

      case StudioTab.caption:
        final res = ref.watch(captionGenerationProvider).result;
        if (res == null) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            remixRow,
            const SizedBox(height: 12),
            for (int i = 0; i < res.captions.length; i++)
              ResultCard(
                key: ValueKey('cap_${i}_${res.captions[i].hashCode}'),
                content: res.captions[i],
                subtitle: 'Caption 0${i + 1}',
                category: 'caption',
                referralCode: referralCode,
                cardAuthor: '$_captionPlatform · replyvibe',
                cardTemplateId: 'pastel_mist',
                isFavorite: _favoritedTexts.contains(res.captions[i]),
                onFavoriteToggle: () => _toggleFavorite(res.captions[i]),
              ),
            if (res.hooks.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('Hooks',
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary)),
              const SizedBox(height: 8),
              for (int i = 0; i < res.hooks.length; i++)
                ResultCard(
                  key: ValueKey('hook_${i}_${res.hooks[i].hashCode}'),
                  content: res.hooks[i],
                  subtitle: 'Hook 0${i + 1}',
                  category: 'caption',
                  isFavorite: _favoritedTexts.contains(res.hooks[i]),
                  onFavoriteToggle: () => _toggleFavorite(res.hooks[i]),
                ),
            ],
            if (res.callToActions.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('Call to actions',
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary)),
              const SizedBox(height: 8),
              for (int i = 0; i < res.callToActions.length; i++)
                ResultCard(
                  key: ValueKey('cta_${i}_${res.callToActions[i].hashCode}'),
                  content: res.callToActions[i],
                  subtitle: 'CTA 0${i + 1}',
                  category: 'caption',
                  isFavorite: _favoritedTexts.contains(res.callToActions[i]),
                  onFavoriteToggle: () => _toggleFavorite(res.callToActions[i]),
                ),
            ],
            if (res.hashtags.isNotEmpty) ...[
              const SizedBox(height: 12),
              ResultCard(
                key: ValueKey('tags_${res.hashtags.join(' ').hashCode}'),
                content: res.hashtags.join(' '),
                subtitle: 'Hashtags',
                category: 'caption',
                isFavorite:
                    _favoritedTexts.contains(res.hashtags.join(' ')),
                onFavoriteToggle: () =>
                    _toggleFavorite(res.hashtags.join(' ')),
              ),
            ],
          ],
        );

      case StudioTab.bio:
        final res = ref.watch(bioGenerationProvider).result;
        if (res == null) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            remixRow,
            const SizedBox(height: 12),
            for (int i = 0; i < res.bios.length; i++)
              ResultCard(
                key: ValueKey('bio_${i}_${res.bios[i].hashCode}'),
                content: res.bios[i],
                subtitle: 'Bio 0${i + 1}',
                category: 'bio',
                referralCode: referralCode,
                cardAuthor: '$_bioPlatform · replyvibe',
                cardTemplateId: 'pastel_lavender',
                isFavorite: _favoritedTexts.contains(res.bios[i]),
                onFavoriteToggle: () => _toggleFavorite(res.bios[i]),
              ),
            if (res.usernames.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('Username ideas',
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: context.textPrimary)),
              const SizedBox(height: 8),
              ResultCard(
                key: ValueKey('handles_${res.usernames.join('  ').hashCode}'),
                content: res.usernames.join('  '),
                subtitle: 'Handles',
                category: 'bio',
                isFavorite:
                    _favoritedTexts.contains(res.usernames.join('  ')),
                onFavoriteToggle: () =>
                    _toggleFavorite(res.usernames.join('  ')),
              ),
            ],
          ],
        );
    }
  }
}

class _DiscoveryCard extends StatelessWidget {
  const _DiscoveryCard({
    required this.backgroundColor,
    required this.icon,
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final Color backgroundColor;
  final IconData icon;
  final String badge;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: context.surfaceBg,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, size: 17, color: context.textPrimary),
                  ),
                  const Spacer(),
                  BlackStatPill(label: badge),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: context.textPrimary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.35,
                  color: context.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PillDropdown<T> extends StatelessWidget {
  const _PillDropdown({
    required this.value,
    required this.options,
    required this.labelBuilder,
    required this.onSelected,
  });

  final T value;
  final List<T> options;
  final String Function(T) labelBuilder;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<T>(
      onSelected: onSelected,
      color: context.surfaceBg,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      constraints: const BoxConstraints(maxHeight: 300, minWidth: 168),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: context.borderCol),
      ),
      itemBuilder: (ctx) => options
          .map(
            (opt) => PopupMenuItem<T>(
              value: opt,
              height: 40,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      labelBuilder(opt),
                      style: TextStyle(
                        fontSize: 13,
                        color: context.textPrimary,
                        fontWeight:
                            opt == value ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                  if (opt == value)
                    Icon(
                      Icons.check_rounded,
                      size: 15,
                      color: context.editorialAccent,
                    ),
                ],
              ),
            ),
          )
          .toList(),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: context.surfaceBg.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              labelBuilder(value),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: context.textPrimary,
              ),
            ),
            const SizedBox(width: 2),
            Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 15,
              color: context.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _PulsePill extends StatelessWidget {
  const _PulsePill({
    required this.icon,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: foregroundColor),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: foregroundColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
