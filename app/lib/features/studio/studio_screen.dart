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
import '../../core/services/voice_profile_service.dart';
import '../../core/utils/clipboard_parser.dart';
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
import 'widgets/voice_profile_sheet.dart';

enum StudioTab {
  reply('reply', 'Reply', 'Smart response to any text or DM', Icons.chat_bubble_outline_rounded),
  vibeCheck('vibe_check', 'Vibe Check', 'Roast, rating & leveled rewrites', Icons.local_fire_department_rounded),
  caption('caption', 'Captions', 'Viral captions, hooks & hashtags', Icons.auto_awesome_outlined),
  bio('bio', 'Bio Lab', 'Aesthetic profile bios & handles', Icons.person_outline_rounded);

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

class _VibeMode {
  final String id;
  final String label;
  final IconData icon;
  const _VibeMode(this.id, this.label, this.icon);
}

class _StudioSample {
  final String label;
  final IconData icon;
  final String text;
  const _StudioSample(this.label, this.icon, this.text);
}

class StudioScreen extends ConsumerStatefulWidget {
  final String? initialTabId;
  final String? initialPrompt;
  final String? initialOption;
  final String? initialLanguage;
  final bool fromChallenge;

  const StudioScreen({
    super.key,
    this.initialTabId,
    this.initialPrompt,
    this.initialOption,
    this.initialLanguage,
    this.fromChallenge = false,
  });

  @override
  ConsumerState<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends ConsumerState<StudioScreen> {
  late StudioTab _activeTab;
  final TextEditingController _textController = TextEditingController();
  final GlobalKey _resultsAnchorKey = GlobalKey();
  final Set<String> _favoritedTexts = {};
  final Set<String> _reportedContents = {};
  final Set<String> _copiedContents = {};
  List<String> _savedPresets = [];
  bool _challengeAwarded = false;
  bool _isWatchingAd = false;

  // Mode/Tone state per tab
  String _replyTone = 'Funny';
  String _replyLength = 'medium';
  String? _replyContext;

  String _vibeMode = 'roast';

  String _captionVibe = 'Aesthetic';
  String _captionPlatform = 'Instagram Reels';
  bool _captionIncludeHooks = true;
  bool _captionIncludeHashtags = true;

  String _bioVibe = 'Aesthetic';
  String _bioPlatform = 'Instagram';
  bool _bioIncludeUsernames = true;

  String _selectedLanguage = 'English';

  static const List<String> _languages = [
    'English',
    'Hindi',
    'Hinglish',
    'Gujarati',
  ];

  static const List<String> _replyTones = [
    'Funny',
    'Friendly',
    'Flirty',
    'Confident',
    'Professional',
    'Polite',
    'Supportive',
    'Witty',
    'Rizz',
    'Savage',
    'Unbothered',
    'Opener',
    'Chill',
  ];

  int get _maxChars => switch (_activeTab) {
        StudioTab.reply => 500,
        StudioTab.vibeCheck => 600,
        StudioTab.caption => 400,
        StudioTab.bio => 300,
      };

  String _reportKey(String category, String content) => '$category::$content';

  static const List<_VibeMode> _vibeModes = [
    _VibeMode('flags', 'Flag Scanner', Icons.flag_outlined),
    _VibeMode('story', 'Story Slider', Icons.photo_camera_outlined),
    _VibeMode('chemistry', 'Chemistry Match', Icons.auto_awesome_outlined),
    _VibeMode('roast', 'Roast Me', Icons.local_fire_department_rounded),
    _VibeMode('polish', 'Vibe Polish', Icons.auto_fix_high_rounded),
    _VibeMode('dating', 'Date Doctor', Icons.favorite_border_rounded),
    _VibeMode('work', 'Boss Mode', Icons.work_outline_rounded),
    _VibeMode('decoder', 'Text Decrypter', Icons.manage_search_rounded),
    _VibeMode('excuse', 'Excuse Studio', Icons.event_busy_outlined),
    _VibeMode('revival', 'Ghosting Revival', Icons.forum_outlined),
    _VibeMode('apology', 'Conflict Defuser', Icons.handshake_outlined),
    _VibeMode('overthinking', 'Overthinking Fix', Icons.psychology_outlined),
  ];

  static const List<String> _captionVibes = [
    'Aesthetic',
    'Trendy',
    'Witty',
    'Confident',
    'Humorous',
    'Savage',
    'Inspirational',
    'Professional',
    'Chill',
    'Poetic',
    'Hustle',
    'Minimalist',
  ];

  static const List<String> _bioVibes = [
    'Aesthetic',
    'Witty',
    'Professional',
    'Minimalist',
    'Creative',
    'Bold',
  ];

  static const List<String> _replyLengths = ['short', 'medium', 'detailed'];
  static const List<String> _replyContexts = [
    'Crush / Dating',
    'Friend',
    'Work / Client',
    'Acquaintance',
  ];
  static const List<String> _captionPlatforms = [
    'Instagram',
    'Instagram Reels',
    'WhatsApp Status',
    'YouTube Shorts',
    'LinkedIn',
    'General',
  ];
  static const List<String> _bioPlatforms = [
    'Instagram',
    'X',
    'LinkedIn',
    'TikTok',
    'Dating',
  ];

  static const Map<StudioTab, List<_StudioSample>> _sampleChips = {
    StudioTab.reply: [
      _StudioSample('Reply to "k."', Icons.chat_bubble_outline_rounded, 'k.'),
      _StudioSample('Savage Comeback', Icons.bolt_rounded, 'You took 6 hours to reply with "cool".'),
      _StudioSample('Left on Read', Icons.visibility_outlined, 'Seen 4 hours ago. Guess you\'re practicing typing a masterpiece.'),
      _StudioSample('Smooth Rizz', Icons.auto_awesome_outlined, 'How do you manage to look this effortlessly stunning on a random Tuesday?'),
      _StudioSample('Unbothered Peace', Icons.spa_outlined, 'Leaving me on delivered all day? I respect the mystery.'),
      _StudioSample('1 AM "u up?"', Icons.nightlight_round, 'u up?'),
      _StudioSample('Hinge Opener', Icons.track_changes_rounded, 'Matched on Hinge: loves iced matcha, indie vinyl, and golden retrievers'),
      _StudioSample('Low-Pressure Invite', Icons.coffee_rounded, 'Are you free to grab coffee or drinks sometime this week?'),
      _StudioSample('Polite Raincheck', Icons.handshake_outlined, 'Hey, really sorry but feeling completely exhausted. Can we reschedule for this weekend?'),
      _StudioSample('Professional Follow-up', Icons.work_outline_rounded, 'Following up on our discussion regarding scope expansion and compensation review.'),
    ],
    StudioTab.vibeCheck: [
      _StudioSample('Red Flag Scanner', Icons.flag_outlined, 'My ex was totally crazy, you are the only one who gets me so don\'t let me down.'),
      _StudioSample('Story Reply Check', Icons.photo_camera_outlined, 'They posted a late-night rooftop cocktail story with no caption.'),
      _StudioSample('Mixed Signals Check', Icons.auto_awesome_outlined, 'Texts me all night, but takes 8 hours to reply during the day and never makes plans.'),
      _StudioSample('Decrypt "fine."', Icons.manage_search_rounded, 'It\'s totally fine. Do whatever you want.'),
      _StudioSample('Ghosting Revival', Icons.forum_outlined, 'Conversation died 3 weeks ago after great chemistry. Want a witty, zero-pressure text to reignite.'),
      _StudioSample('Stop Overthinking', Icons.psychology_outlined, 'Hey sorry to bother you I know you are super busy and probably do not want to talk but if you have five minutes maybe we could call? If not totally fine no pressure!'),
      _StudioSample('Sincere Apology', Icons.handshake_outlined, 'I lost my temper and snapped during our argument yesterday. Want a sincere, emotionally mature apology without excuses.'),
      _StudioSample('Cancel Gracefully', Icons.event_busy_outlined, 'Hey sorry I really cannot make it tonight my social battery is at zero. Can we do Sunday instead?'),
      _StudioSample('Crush DM Check', Icons.favorite_border_rounded, 'Hey are you free tonight? Just wondering what you are doing lol'),
      _StudioSample('Raise Request', Icons.work_outline_rounded, 'Hey boss, I have been taking on additional team leadership and delivered strong results this quarter. I would love to discuss a compensation review.'),
    ],
    StudioTab.caption: [
      _StudioSample('Cozy Coffee Dump', Icons.coffee_rounded, 'Slow Sunday morning with an oat flat white, warm rain, and chapter four.'),
      _StudioSample('Golden Hour Glow', Icons.wb_twilight_rounded, 'Sunsets are proof that endings can often be beautiful too.'),
      _StudioSample('Gym Grind & PR', Icons.fitness_center_rounded, '5 AM discipline over motivation. New personal best in the books.'),
      _StudioSample('Travel & Airport Dump', Icons.flight_takeoff_rounded, 'Window seat, noise-canceling headphones, and a boarding pass to somewhere new.'),
      _StudioSample('Streetwear Fit Check', Icons.checkroom_outlined, 'Effortless monochrome aesthetic for a chilly autumn afternoon.'),
      _StudioSample('Midnight Food Run', Icons.restaurant_outlined, 'Good food, better company, and midnight street tacos.'),
    ],
    StudioTab.bio: [
      _StudioSample('Visual Storyteller', Icons.photo_camera_outlined, 'Visual artist & storyteller. Documenting quiet moments and urban architecture across the globe.'),
      _StudioSample('Tech Founder', Icons.work_outline_rounded, 'Building next-gen AI tools for creators and modern thinkers. Obsessed with clean typography & coffee.'),
      _StudioSample('Witty & Self-Aware', Icons.auto_awesome_outlined, 'Professional overthinker, semi-professional meme curator, full-time matcha enthusiast.'),
      _StudioSample('Minimalist Vibe', Icons.eco_outlined, 'Living simply, reading deeply, chasing golden hour light. Based in SF / NYC.'),
      _StudioSample('Music & Culture', Icons.headphones_rounded, 'Curating late-night playlists, scouring vinyl bins, and finding the best hidden ramen spots.'),
    ],
  };

  @override
  void initState() {
    super.initState();
    _activeTab = StudioTab.fromId(widget.initialTabId);
    final prefs = ref.read(preferencesServiceProvider);
    _savedPresets = prefs.getSavedPresets();
    final preferredLang = (widget.initialLanguage != null && _languages.contains(widget.initialLanguage))
        ? widget.initialLanguage!
        : ref.read(languageProvider);
    if (_languages.contains(preferredLang)) {
      _selectedLanguage = preferredLang;
    }

    if (widget.initialPrompt != null) {
      final incoming = widget.initialPrompt!;
      _textController.text =
          incoming.length > _maxChars ? incoming.substring(0, _maxChars) : incoming;
    } else {
      _textController.text = _sampleChips[_activeTab]?.first.text ?? '';
    }

    if (widget.initialOption != null) {
      _applyOption(widget.initialOption!);
    }
    _syncFavoritesFromDb();
  }

  void _applyOption(String option) {
    if (_replyTones.contains(option)) _replyTone = option;
    if (_vibeModes.any((m) => m.id == option)) _vibeMode = option;
    if (_captionVibes.contains(option)) _captionVibe = option;
    if (_bioVibes.contains(option)) _bioVibe = option;
  }

  Future<void> _syncFavoritesFromDb() async {
    try {
      final db = ref.read(localDatabaseProvider);
      final favs = await db.getItems(onlyFavorites: true, limit: 150);
      if (!mounted) return;
      setState(() {
        _favoritedTexts
          ..clear()
          ..addAll(favs.map((i) => i.content));
      });
    } catch (_) {}
  }

  Future<void> _saveCurrentAsPreset() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    final prefs = ref.read(preferencesServiceProvider);
    final updated = [text, ..._savedPresets.where((p) => p != text)].take(8).toList();
    await prefs.setSavedPresets(updated);
    if (!mounted) return;
    HapticFeedback.selectionClick();
    setState(() => _savedPresets = updated);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Saved as quick preset for one-tap reuse'),
        duration: Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _deletePreset(String preset) async {
    final prefs = ref.read(preferencesServiceProvider);
    final updated = _savedPresets.where((p) => p != preset).toList();
    await prefs.setSavedPresets(updated);
    if (mounted) setState(() => _savedPresets = updated);
  }

  @override
  void didUpdateWidget(covariant StudioScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    bool shouldUpdate = false;
    setState(() {
      if (widget.initialTabId != null && widget.initialTabId != oldWidget.initialTabId) {
        final nextTab = StudioTab.fromId(widget.initialTabId);
        final currentText = _textController.text.trim();
        final isCurrentSampleOrEmpty = currentText.isEmpty ||
            (_sampleChips[_activeTab]?.any((s) => s.text.trim() == currentText) ?? false);
        _activeTab = nextTab;
        if (isCurrentSampleOrEmpty && widget.initialPrompt == null) {
          _textController.text = _sampleChips[nextTab]?.first.text ?? '';
        }
        shouldUpdate = true;
      }
      if (widget.initialPrompt != null && widget.initialPrompt != oldWidget.initialPrompt) {
        final incoming = widget.initialPrompt!;
        _textController.text = incoming.length > _maxChars ? incoming.substring(0, _maxChars) : incoming;
        shouldUpdate = true;
      } else if (_textController.text.length > _maxChars) {
        _textController.text = _textController.text.substring(0, _maxChars);
        shouldUpdate = true;
      }
      if (widget.initialOption != null && widget.initialOption != oldWidget.initialOption) {
        _applyOption(widget.initialOption!);
        shouldUpdate = true;
      }
      if (widget.initialLanguage != null &&
          widget.initialLanguage != oldWidget.initialLanguage &&
          _languages.contains(widget.initialLanguage)) {
        _selectedLanguage = widget.initialLanguage!;
        shouldUpdate = true;
      }
      if (widget.fromChallenge != oldWidget.fromChallenge) {
        _challengeAwarded = false;
      }
    });
    if (shouldUpdate) {
      _syncFavoritesFromDb();
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _switchTab(StudioTab tab) {
    if (_activeTab == tab) return;
    final currentText = _textController.text.trim();
    final isCurrentSampleOrEmpty = currentText.isEmpty ||
        (_sampleChips[_activeTab]?.any((s) => s.text.trim() == currentText) ?? false);
    final nextMax = switch (tab) {
      StudioTab.reply => 500,
      StudioTab.vibeCheck => 600,
      StudioTab.caption => 400,
      StudioTab.bio => 300,
    };
    setState(() {
      _activeTab = tab;
      if (isCurrentSampleOrEmpty) {
        _textController.text = _sampleChips[tab]?.first.text ?? '';
      } else if (_textController.text.length > nextMax) {
        _textController.text = _textController.text.substring(0, nextMax);
      }
    });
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
      title: text.length > 35 ? '${text.substring(0, 35)}...' : text,
    );
    ref.read(historyRevisionProvider.notifier).state++;
    if (mounted) {
      HapticFeedback.selectionClick();
      setState(() {
        if (newFav) {
          _favoritedTexts.add(text);
        } else {
          _favoritedTexts.remove(text);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(newFav ? 'Saved to Favorites' : 'Removed from Favorites'),
          duration: const Duration(seconds: 1),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final raw = data?.text ?? '';
    if (!mounted) return;
    if (raw.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Clipboard is empty. Copy a message first.'),
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    final needsClean = ClipboardParser.needsCleanup(raw);
    final cleaned = needsClean ? ClipboardParser.cleanChatSnippet(raw) : raw.trim();
    final bounded = cleaned.length > _maxChars ? cleaned.substring(0, _maxChars) : cleaned;
    HapticFeedback.selectionClick();
    setState(() {
      _textController.text = bounded;
      _textController.selection = TextSelection.fromPosition(
        TextPosition(offset: bounded.length),
      );
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          needsClean
              ? 'Pasted & cleaned chat timestamps.'
              : 'Pasted from clipboard.',
        ),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _cleanCurrentChatText() {
    final current = _textController.text;
    final cleaned = ClipboardParser.cleanChatSnippet(current);
    final bounded = cleaned.length > _maxChars ? cleaned.substring(0, _maxChars) : cleaned;
    HapticFeedback.selectionClick();
    setState(() {
      _textController.text = bounded;
      _textController.selection = TextSelection.fromPosition(
        TextPosition(offset: bounded.length),
      );
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Removed chat timestamps & boilerplate.'),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 2),
      ),
    );
  }

  Future<void> _handleGenerate() async {
    final text = _textController.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter text or pick an example'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    bool success = false;
    final voiceProfile = ref.read(voiceProfileProvider);

    switch (_activeTab) {
      case StudioTab.reply:
        final contextualMsg = _replyContext != null
            ? '[Context: $_replyContext] $text'
            : text;
        final trimmedMsg = VoiceProfileService.applyToInputPrompt(
          contextualMsg,
          profile: voiceProfile,
          maxLength: _maxChars,
        );
        final req = ReplyRequest(
          message: trimmedMsg,
          tone: _replyTone,
          language: _selectedLanguage,
          length: _replyLength,
          count: 3,
        );
        success = await ref.read(replyGenerationProvider.notifier).execute(
          request: req,
          caller: () async {
            final res = await ref.read(apiClientProvider).generateReply(req);
            return VoiceProfileService.formatReplyResponse(res, voiceProfile);
          },
          getCreditsRemaining: (res) => res.creditsRemaining,
          isOfflineFallback: (res) => res.isOfflineFallback,
          buildHistoryItems: (res) => res.suggestions
              .map((s) => HistoryItem(
                    id: const Uuid().v4(),
                    title: text.length > 35 ? '${text.substring(0, 35)}...' : text,
                    content: s,
                    type: 'reply',
                    category: '$_replyTone • $_selectedLanguage',
                    createdAt: DateTime.now(),
                  ))
              .toList(),
          actionType: 'reply',
        );
        break;

      case StudioTab.vibeCheck:
        final framedText = VoiceProfileService.applyToInputPrompt(
          text,
          profile: voiceProfile,
          maxLength: _maxChars,
        );
        final req = VibeCheckRequest(
          text: framedText,
          mode: _vibeMode,
          language: _selectedLanguage,
        );
        success = await ref.read(vibeCheckGenerationProvider.notifier).execute(
          request: req,
          caller: () async {
            final res = await ref.read(apiClientProvider).checkVibe(req);
            return VoiceProfileService.formatVibeCheckResponse(res, voiceProfile);
          },
          getCreditsRemaining: (res) => res.creditsRemaining,
          isOfflineFallback: (res) => res.isOfflineFallback,
          buildHistoryItems: (res) => [
            HistoryItem(
              id: const Uuid().v4(),
              title: 'Vibe Check: ${res.score}/100 (${res.title})',
              content: '${res.verdict}\n\nTop Rewrite:\n${res.rewrites.isNotEmpty ? res.rewrites.first : ''}',
              type: 'vibe_check',
              category: '$_vibeMode • $_selectedLanguage',
              createdAt: DateTime.now(),
            ),
          ],
          actionType: 'vibe_check',
        );
        break;

      case StudioTab.caption:
        final framedTopic = VoiceProfileService.applyToInputPrompt(
          text,
          profile: voiceProfile,
          maxLength: _maxChars,
        );
        final req = CaptionRequest(
          topic: framedTopic,
          tone: _captionVibe,
          language: _selectedLanguage,
          platform: _captionPlatform,
          includeHooks: _captionIncludeHooks,
          includeHashtags: _captionIncludeHashtags,
        );
        success = await ref.read(captionGenerationProvider.notifier).execute(
          request: req,
          caller: () async {
            final res = await ref.read(apiClientProvider).generateCaption(req);
            return VoiceProfileService.formatCaptionResponse(res, voiceProfile);
          },
          getCreditsRemaining: (res) => res.creditsRemaining,
          isOfflineFallback: (res) => res.isOfflineFallback,
          buildHistoryItems: (res) => res.captions
              .map((c) => HistoryItem(
                    id: const Uuid().v4(),
                    title: text.length > 35 ? '${text.substring(0, 35)}...' : text,
                    content: '$c\n\n${res.hashtags.join(' ')}',
                    type: 'caption',
                    category: '$_captionVibe • $_captionPlatform',
                    createdAt: DateTime.now(),
                  ))
              .toList(),
          actionType: 'caption',
        );
        break;

      case StudioTab.bio:
        final framedInterests = VoiceProfileService.applyToInputPrompt(
          text,
          profile: voiceProfile,
          maxLength: _maxChars,
        );
        final req = BioRequest(
          interests: framedInterests,
          platform: _bioPlatform,
          vibe: _bioVibe,
          language: _selectedLanguage,
          includeUsernames: _bioIncludeUsernames,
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
              .map((b) => HistoryItem(
                    id: const Uuid().v4(),
                    title: 'Bio for $_bioPlatform',
                    content: b,
                    type: 'bio',
                    category: '$_bioVibe • $_bioPlatform',
                    createdAt: DateTime.now(),
                  ))
              .toList(),
          actionType: 'bio',
        );
        break;
    }

    if (mounted) {
      final isQuotaExceeded = switch (_activeTab) {
        StudioTab.reply => ref.read(replyGenerationProvider).isQuotaExceeded,
        StudioTab.vibeCheck => ref.read(vibeCheckGenerationProvider).isQuotaExceeded,
        StudioTab.caption => ref.read(captionGenerationProvider).isQuotaExceeded,
        StudioTab.bio => ref.read(bioGenerationProvider).isQuotaExceeded,
      };
      if (isQuotaExceeded) {
        _showOutOfCreditsSheet();
        return;
      }
      if (success) {
        HapticFeedback.lightImpact();
        ref.read(streakProvider.notifier).recordAction('generate');
        final activeOption = switch (_activeTab) {
          StudioTab.reply => _replyTone,
          StudioTab.vibeCheck => _vibeMode,
          StudioTab.caption => _captionVibe,
          StudioTab.bio => _bioVibe,
        };
        final prefs = ref.read(preferencesServiceProvider);
        await prefs.recordToneUsed(activeOption);
        await prefs.recordLanguageUsed(_selectedLanguage);
        if (widget.fromChallenge && !_challengeAwarded) {
          _challengeAwarded = true;
          await prefs.incrementChallengesSolved();
          ref.read(streakProvider.notifier).recordAction('challenge');
        }
        if (mounted) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            final resultsCtx = _resultsAnchorKey.currentContext;
            if (resultsCtx != null) {
              Scrollable.ensureVisible(
                resultsCtx,
                duration: AppDurations.slow,
                curve: AppCurves.espressoPour,
                alignment: 0.08,
              );
            }
          });
          ref.read(reviewServiceProvider).checkAndPromptReview(context);
          await ref.read(achievementServiceProvider).checkAndUnlockAchievements(context: context);
        }
      }
    }
  }

  void _handleRefine(String preset) {
    setState(() {
      if (preset == 'shorter') {
        if (_activeTab == StudioTab.reply) {
          _replyLength = 'short';
        }
      } else if (preset == 'warmer') {
        if (_activeTab == StudioTab.reply) {
          _replyTone = 'Friendly';
        } else if (_activeTab == StudioTab.caption) {
          _captionVibe = 'Aesthetic';
        } else if (_activeTab == StudioTab.bio) {
          _bioVibe = 'Aesthetic';
        } else {
          _vibeMode = 'polish';
        }
      } else if (preset == 'bolder') {
        if (_activeTab == StudioTab.reply) {
          _replyTone = 'Confident';
        } else if (_activeTab == StudioTab.caption) {
          _captionVibe = 'Confident';
        } else if (_activeTab == StudioTab.bio) {
          _bioVibe = 'Bold';
        } else {
          _vibeMode = 'roast';
        }
      }
    });
    _handleGenerate();
  }

  Future<void> _showOutOfCreditsSheet() async {
    final quota = ref.read(quotaProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: isDark ? AppColors.surfaceElevatedDark : AppColors.surfaceLight,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Daily AI Credits Used Up',
                    style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    quota.canWatchRewardedAd
                        ? 'Watch a quick rewarded ad for +3 free credits now, or upgrade to Pro for 200 monthly credits.'
                        : 'Daily rewarded ad limit reached. Upgrade to Pro for 200 monthly credits and zero ads.',
                    style: Theme.of(ctx).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 18),
                  if (quota.canWatchRewardedAd) ...[
                    ElevatedButton.icon(
                      onPressed: _isWatchingAd
                          ? null
                          : () async {
                              setModalState(() => _isWatchingAd = true);
                              final apiClient = ref.read(apiClientProvider);
                              final adMob = ref.read(adMobServiceProvider);
                              final nonce = await apiClient.requestAdNonce();
                              final rewardId = 'rew_${DateTime.now().millisecondsSinceEpoch}';
                              final shown = await adMob.showRewardedAd(
                                userId: ref.read(preferencesServiceProvider).getAppInstanceId(),
                                customData: nonce ?? rewardId,
                                onRewardEarned: (_) async {
                                  final ok = await ref.read(quotaProvider.notifier).grantRewardCredit(
                                        nonce: nonce,
                                        rewardId: rewardId,
                                      );
                                  if (ctx.mounted) Navigator.pop(ctx);
                                  if (mounted && ok) {
                                    await _handleGenerate();
                                  }
                                },
                                onAdFailed: () {
                                  if (ctx.mounted) {
                                    setModalState(() => _isWatchingAd = false);
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Rewarded ad is loading. Try again in a moment.'),
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                  }
                                },
                              );
                              if (!shown && ctx.mounted) {
                                setModalState(() => _isWatchingAd = false);
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(48),
                      ),
                      icon: const Icon(Icons.play_circle_outline_rounded),
                      label: Text(_isWatchingAd ? 'Loading Ad...' : 'Watch Ad (+3 Credits)'),
                    ),
                    const SizedBox(height: 10),
                  ],
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      context.push('/paywall');
                    },
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                    icon: const Icon(Icons.workspace_premium_outlined),
                    label: const Text('View Pro & Credit Packs'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final isGenerating = _getIsGenerating();
    final errorMessage = _getErrorMessage();

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          'AI Studio',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: false,
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: Center(child: QuotaBadge()),
          ),
        ],
      ),
      bottomNavigationBar: const AppBottomNav(currentIndex: 1),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top Gliding Segmented Mode Switcher
                SlidingSegmentedPill<StudioTab>(
                  items: StudioTab.values,
                  selectedItem: _activeTab,
                  labelBuilder: (tab) => tab.label,
                  onSelected: _switchTab,
                ),
                const SizedBox(height: AppSpacing.md),

                // Description Banner
                AnimatedSwitcher(
                  duration: AppDurations.fast,
                  child: Container(
                    key: ValueKey<StudioTab>(_activeTab),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.surfaceCardDark : AppColors.surfaceCardLight,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isDark ? AppColors.borderDark : AppColors.borderLight,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: (isDark ? AppColors.accentWarm : AppColors.primary)
                                .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            _activeTab.icon,
                            size: 15,
                            color: isDark ? AppColors.accentWarm : AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _activeTab.description,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Quick Inspiration Chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: (_sampleChips[_activeTab] ?? []).map((sample) {
                      final isSelected = _textController.text.trim() == sample.text.trim();
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: TactileScale(
                          child: ActionChip(
                            avatar: Icon(
                              sample.icon,
                              size: 14,
                              color: isSelected
                                  ? (isDark ? AppColors.accentWarm : AppColors.primary)
                                  : (isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight),
                            ),
                            label: Text(
                              sample.label,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                color: isSelected
                                    ? (isDark ? AppColors.accentWarm : AppColors.primary)
                                    : (isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight),
                              ),
                            ),
                            backgroundColor: isSelected
                                ? (isDark
                                    ? AppColors.primary.withValues(alpha: 0.25)
                                    : AppColors.primary.withValues(alpha: 0.12))
                                : (isDark ? AppColors.surfaceCardDark : AppColors.surfaceCardLight),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                              side: BorderSide(
                                color: isSelected
                                    ? (isDark ? AppColors.accentWarm : AppColors.primary)
                                    : (isDark ? AppColors.borderDark : AppColors.borderLight),
                                width: isSelected ? 1.5 : 1.0,
                              ),
                            ),
                            onPressed: () {
                              HapticFeedback.selectionClick();
                              setState(() {
                                _textController.text = sample.text;
                              });
                            },
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Input Text Box
                Container(
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.surfaceCardDark : AppColors.surfaceCardLight,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark ? AppColors.borderDark : AppColors.borderLight,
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
                          hintText: _getInputPlaceholder(),
                          hintStyle: TextStyle(
                            color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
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
                          Expanded(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  TextButton.icon(
                                    onPressed: _pasteFromClipboard,
                                    icon: const Icon(Icons.content_paste_go_rounded, size: 14),
                                    label: const Text('Paste', style: TextStyle(fontSize: 12)),
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      minimumSize: Size.zero,
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    ),
                                  ),
                                  if (ClipboardParser.needsCleanup(_textController.text))
                                    TextButton.icon(
                                      onPressed: _cleanCurrentChatText,
                                      icon: const Icon(Icons.cleaning_services_outlined, size: 14),
                                      label: const Text('Clean Chat', style: TextStyle(fontSize: 12)),
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        minimumSize: Size.zero,
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      ),
                                    ),
                                  if (_textController.text.isNotEmpty) ...[
                                    TextButton.icon(
                                      onPressed: () {
                                        _textController.clear();
                                        setState(() {});
                                      },
                                      icon: const Icon(Icons.clear, size: 14),
                                      label: const Text('Clear', style: TextStyle(fontSize: 12)),
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        minimumSize: Size.zero,
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      ),
                                    ),
                                    TextButton.icon(
                                      onPressed: _saveCurrentAsPreset,
                                      icon: const Icon(Icons.bookmark_add_outlined, size: 14),
                                      label: const Text('Save Preset', style: TextStyle(fontSize: 12)),
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        minimumSize: Size.zero,
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${_textController.text.length}/$_maxChars',
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontFeatures: AppTypography.tabularFigures,
                              color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (_savedPresets.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: _savedPresets.map((preset) {
                        final shortLabel = preset.length > 26
                            ? '${preset.substring(0, 26)}...'
                            : preset;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: InputChip(
                            label: Text(shortLabel, style: const TextStyle(fontSize: 11.5)),
                            avatar: Icon(
                              Icons.bookmark_rounded,
                              size: 14,
                              color: isDark ? AppColors.accentWarm : AppColors.primary,
                            ),
                            onPressed: () {
                              HapticFeedback.selectionClick();
                              setState(() {
                                _textController.text = preset.length > _maxChars
                                    ? preset.substring(0, _maxChars)
                                    : preset;
                              });
                            },
                            onDeleted: () => _deletePreset(preset),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),

                // Mode / Tone Option Chips
                _buildModeOptions(isDark, theme),
                const SizedBox(height: AppSpacing.md),

                // Language & Texting Voice Selector Row
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.translate_rounded,
                          size: 15,
                          color: isDark ? AppColors.accentWarm : AppColors.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Language:',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                          decoration: BoxDecoration(
                            color: isDark ? AppColors.surfaceCardDark : AppColors.surfaceCardLight,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: isDark ? AppColors.borderDark : AppColors.borderLight,
                            ),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _selectedLanguage,
                              isDense: true,
                              borderRadius: BorderRadius.circular(14),
                              dropdownColor: isDark ? AppColors.surfaceCardDark : AppColors.surfaceCardLight,
                              items: _languages.map((l) {
                                return DropdownMenuItem<String>(
                                  value: l,
                                  child: Text(
                                    l,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight,
                                    ),
                                  ),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  HapticFeedback.selectionClick();
                                  setState(() => _selectedLanguage = val);
                                  ref.read(languageProvider.notifier).setLanguage(val);
                                }
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                    Consumer(
                      builder: (context, ref, _) {
                        final voiceProfile = ref.watch(voiceProfileProvider);
                        final accent = isDark ? AppColors.accentWarm : AppColors.primary;
                        return TactileScale(
                          child: InkWell(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              VoiceProfileSheet.show(context);
                            },
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: voiceProfile.enabled
                                    ? accent.withValues(alpha: 0.14)
                                    : (isDark ? AppColors.surfaceCardDark : AppColors.surfaceCardLight),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: voiceProfile.enabled
                                      ? accent
                                      : (isDark ? AppColors.borderDark : AppColors.borderLight),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.record_voice_over_rounded,
                                    size: 14,
                                    color: voiceProfile.enabled
                                        ? accent
                                        : (isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Voice: ${voiceProfile.statusLabel}',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: voiceProfile.enabled
                                          ? accent
                                          : (isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),

                // Primary Generate Button
                PrimaryButton(
                  label: _getButtonLabel(),
                  icon: Icons.auto_awesome,
                  isLoading: isGenerating,
                  onPressed: isGenerating ? null : _handleGenerate,
                ),
                const SizedBox(height: AppSpacing.lg),

                // Error View
                if (errorMessage != null) ...[
                  ErrorView(
                    message: errorMessage,
                    onRetry: _handleGenerate,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],

                // Output Rendering (Result Skeleton Theater → Staggered Cards)
                KeyedSubtree(
                  key: _resultsAnchorKey,
                  child: isGenerating
                      ? const Column(
                          children: [
                            ResultCardSkeleton(),
                            ResultCardSkeleton(),
                            ResultCardSkeleton(),
                          ],
                        )
                      : _buildResultsForActiveTab(isDark, theme),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _getInputPlaceholder() {
    switch (_activeTab) {
      case StudioTab.reply:
        return 'Paste the message or text you received...';
      case StudioTab.vibeCheck:
        return 'Paste your draft text, DM, email, or bio to vibe check...';
      case StudioTab.caption:
        return 'What is your photo, reel, or story about?...';
      case StudioTab.bio:
        return 'Enter your passions, keywords, or niche for bio suggestions...';
    }
  }

  String _getButtonLabel() {
    switch (_activeTab) {
      case StudioTab.reply:
        return 'Generate Replies';
      case StudioTab.vibeCheck:
        return 'Check Vibe';
      case StudioTab.caption:
        return 'Create Captions & Hooks';
      case StudioTab.bio:
        return 'Craft Bios & Handles';
    }
  }

  bool _getIsGenerating() {
    switch (_activeTab) {
      case StudioTab.reply:
        return ref.watch(replyGenerationProvider).isGenerating;
      case StudioTab.vibeCheck:
        return ref.watch(vibeCheckGenerationProvider).isGenerating;
      case StudioTab.caption:
        return ref.watch(captionGenerationProvider).isGenerating;
      case StudioTab.bio:
        return ref.watch(bioGenerationProvider).isGenerating;
    }
  }

  String? _getErrorMessage() {
    switch (_activeTab) {
      case StudioTab.reply:
        final s = ref.watch(replyGenerationProvider);
        return !s.isQuotaExceeded ? s.errorMessage : null;
      case StudioTab.vibeCheck:
        final s = ref.watch(vibeCheckGenerationProvider);
        return !s.isQuotaExceeded ? s.errorMessage : null;
      case StudioTab.caption:
        final s = ref.watch(captionGenerationProvider);
        return !s.isQuotaExceeded ? s.errorMessage : null;
      case StudioTab.bio:
        final s = ref.watch(bioGenerationProvider);
        return !s.isQuotaExceeded ? s.errorMessage : null;
    }
  }

  Widget _buildModeOptions(bool isDark, ThemeData theme) {
    switch (_activeTab) {
      case StudioTab.reply:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildChipSelector<String>(
              title: 'Select Tone',
              items: _replyTones,
              isSelectedFn: (tone) => _replyTone == tone,
              labelFn: (tone) => tone,
              onSelectedFn: (tone) => setState(() => _replyTone = tone),
              isDark: isDark,
              theme: theme,
            ),
            const SizedBox(height: AppSpacing.md),
            _buildChipSelector<String>(
              title: 'Reply Length',
              items: _replyLengths,
              isSelectedFn: (l) => _replyLength == l,
              labelFn: (l) => l[0].toUpperCase() + l.substring(1),
              onSelectedFn: (l) => setState(() => _replyLength = l),
              isDark: isDark,
              theme: theme,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Relationship Context (Optional)',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _replyContexts.map((ctx) {
                final selected = _replyContext == ctx;
                return FilterChip(
                  selected: selected,
                  label: Text(ctx, style: const TextStyle(fontSize: 12)),
                  onSelected: (v) {
                    HapticFeedback.selectionClick();
                    setState(() => _replyContext = v ? ctx : null);
                  },
                );
              }).toList(),
            ),
          ],
        );

      case StudioTab.vibeCheck:
        return _buildChipSelector<_VibeMode>(
          title: 'Vibe Check Mode',
          items: _vibeModes,
          isSelectedFn: (m) => _vibeMode == m.id,
          labelFn: (m) => m.label,
          iconFn: (m) => m.icon,
          onSelectedFn: (m) => setState(() => _vibeMode = m.id),
          isDark: isDark,
          theme: theme,
        );

      case StudioTab.caption:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildChipSelector<String>(
              title: 'Caption Vibe',
              items: _captionVibes,
              isSelectedFn: (vibe) => _captionVibe == vibe,
              labelFn: (vibe) => vibe,
              onSelectedFn: (vibe) => setState(() => _captionVibe = vibe),
              isDark: isDark,
              theme: theme,
            ),
            const SizedBox(height: AppSpacing.md),
            _buildChipSelector<String>(
              title: 'Platform',
              items: _captionPlatforms,
              isSelectedFn: (p) => _captionPlatform == p,
              labelFn: (p) => p,
              onSelectedFn: (p) => setState(() => _captionPlatform = p),
              isDark: isDark,
              theme: theme,
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: 8,
              children: [
                FilterChip(
                  label: const Text('Include Hooks'),
                  selected: _captionIncludeHooks,
                  onSelected: (v) => setState(() => _captionIncludeHooks = v),
                ),
                FilterChip(
                  label: const Text('Include Hashtags'),
                  selected: _captionIncludeHashtags,
                  onSelected: (v) => setState(() => _captionIncludeHashtags = v),
                ),
              ],
            ),
          ],
        );

      case StudioTab.bio:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildChipSelector<String>(
              title: 'Bio Vibe',
              items: _bioVibes,
              isSelectedFn: (vibe) => _bioVibe == vibe,
              labelFn: (vibe) => vibe,
              onSelectedFn: (vibe) => setState(() => _bioVibe = vibe),
              isDark: isDark,
              theme: theme,
            ),
            const SizedBox(height: AppSpacing.md),
            _buildChipSelector<String>(
              title: 'Profile Platform',
              items: _bioPlatforms,
              isSelectedFn: (p) => _bioPlatform == p,
              labelFn: (p) => p,
              onSelectedFn: (p) => setState(() => _bioPlatform = p),
              isDark: isDark,
              theme: theme,
            ),
            const SizedBox(height: AppSpacing.sm),
            FilterChip(
              label: const Text('Suggest Matching Usernames'),
              selected: _bioIncludeUsernames,
              onSelected: (v) => setState(() => _bioIncludeUsernames = v),
            ),
          ],
        );
    }
  }

  Widget _buildChipSelector<T>({
    required String title,
    required List<T> items,
    required bool Function(T item) isSelectedFn,
    required String Function(T item) labelFn,
    IconData Function(T item)? iconFn,
    required ValueChanged<T> onSelectedFn,
    required bool isDark,
    required ThemeData theme,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.labelMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: items.map((item) {
            final isSelected = isSelectedFn(item);
            final iconData = iconFn?.call(item);
            return TactileScale(
              pressedScale: 0.94,
              child: ChoiceChip(
                selected: isSelected,
                avatar: iconData != null
                    ? Icon(
                        iconData,
                        size: 14,
                        color: isSelected
                            ? (isDark ? AppColors.textPrimaryLight : Colors.white)
                            : (isDark ? AppColors.accentWarm : AppColors.primary),
                      )
                    : null,
                label: Text(labelFn(item)),
                selectedColor: isDark ? AppColors.surfaceCardLight : AppColors.primary,
                backgroundColor: isDark ? AppColors.surfaceCardDark : AppColors.surfaceCardLight,
                labelStyle: TextStyle(
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? (isDark ? AppColors.textPrimaryLight : Colors.white)
                      : (isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(
                    color: isSelected
                        ? (isDark ? AppColors.surfaceCardLight : AppColors.primary)
                        : (isDark ? AppColors.borderDark : AppColors.borderLight),
                  ),
                ),
                onSelected: (val) {
                  if (val) {
                    HapticFeedback.selectionClick();
                    onSelectedFn(item);
                  }
                },
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildRefineBar(bool isDark, bool isOfflineFallback) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isOfflineFallback)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.amber.withValues(alpha: isDark ? 0.16 : 0.14),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.amber.withValues(alpha: 0.4)),
            ),
            child: Row(
              children: [
                const Icon(Icons.cloud_off_rounded, size: 16, color: Colors.amber),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Offline Mode — local suggestions shown (0 credits deducted).',
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? Colors.amber[200] : Colors.brown[900],
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Text(
                'Remix:',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
                ),
              ),
              const SizedBox(width: 8),
              ActionChip(
                avatar: const Icon(Icons.refresh_rounded, size: 14),
                label: const Text('Regenerate', style: TextStyle(fontSize: 12)),
                onPressed: _handleGenerate,
              ),
              const SizedBox(width: 6),
              ActionChip(
                avatar: const Icon(Icons.short_text_rounded, size: 14),
                label: const Text('Shorter', style: TextStyle(fontSize: 12)),
                onPressed: () => _handleRefine('shorter'),
              ),
              const SizedBox(width: 6),
              ActionChip(
                avatar: const Icon(Icons.favorite_outline_rounded, size: 14),
                label: const Text('Warmer', style: TextStyle(fontSize: 12)),
                onPressed: () => _handleRefine('warmer'),
              ),
              const SizedBox(width: 6),
              ActionChip(
                avatar: const Icon(Icons.bolt_rounded, size: 14),
                label: const Text('Bolder', style: TextStyle(fontSize: 12)),
                onPressed: () => _handleRefine('bolder'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
      ],
    );
  }

  Widget _buildResultsForActiveTab(bool isDark, ThemeData theme) {
    switch (_activeTab) {
      case StudioTab.reply:
        final res = ref.watch(replyGenerationProvider).result;
        if (res == null) return const SizedBox.shrink();
        return Column(
          children: [
            _buildRefineBar(isDark, res.isOfflineFallback),
            ...res.suggestions.asMap().entries.map((e) {
              return StaggeredEntrance(
                key: ValueKey('reply_${e.key}_${e.value.hashCode}'),
                index: e.key,
                child: _buildOutputCard(
                  context: context,
                  title: 'Option ${e.key + 1}',
                  content: e.value,
                  isDark: isDark,
                  theme: theme,
                ),
              );
            }),
          ],
        );

      case StudioTab.vibeCheck:
        final res = ref.watch(vibeCheckGenerationProvider).result;
        if (res == null) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildRefineBar(isDark, res.isOfflineFallback),
            // Score & Roast Summary with Animated Score Dial
            StaggeredEntrance(
              key: ValueKey('vc_summary_${res.title}_${res.score}'),
              index: 0,
              child: Container(
                padding: const EdgeInsets.all(16),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.surfaceCardDark : AppColors.surfaceCardLight,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark ? AppColors.borderDark : AppColors.borderLight,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isDark ? AppColors.accentWarm : AppColors.primary,
                          width: 3,
                        ),
                        color: (isDark ? AppColors.accentWarm : AppColors.primary).withOpacity(0.1),
                      ),
                      alignment: Alignment.center,
                      child: TweenAnimationBuilder<int>(
                        tween: IntTween(begin: 0, end: res.score),
                        duration: AppDurations.chart,
                        curve: AppCurves.espressoPour,
                        builder: (context, val, _) => Text(
                          '$val',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            fontFeatures: AppTypography.tabularFigures,
                            color: isDark ? AppColors.accentWarm : AppColors.primary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            res.title,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: isDark ? AppColors.accentWarm : AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            res.verdict,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: _reportedContents.contains(_reportKey('studio_vibe_check_verdict', '${res.title}: ${res.verdict}'))
                          ? 'Reported'
                          : 'Report content',
                      onPressed: _reportedContents.contains(_reportKey('studio_vibe_check_verdict', '${res.title}: ${res.verdict}'))
                          ? null
                          : () => _reportContent('${res.title}: ${res.verdict}', 'studio_vibe_check_verdict'),
                      icon: Icon(
                        _reportedContents.contains(_reportKey('studio_vibe_check_verdict', '${res.title}: ${res.verdict}'))
                            ? Icons.flag_rounded
                            : Icons.flag_outlined,
                        size: 18,
                        color: _reportedContents.contains(_reportKey('studio_vibe_check_verdict', '${res.title}: ${res.verdict}'))
                            ? AppColors.accentPink
                            : (isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (res.tags.isNotEmpty) ...[
              StaggeredEntrance(
                index: 1,
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: res.tags.map((tag) {
                    final cleanTag = tag.startsWith('#') ? tag : '#$tag';
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.surfaceElevatedDark : AppColors.surfaceCardLight,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isDark ? AppColors.borderDark : AppColors.borderLight,
                        ),
                      ),
                      child: Text(
                        cleanTag,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isDark ? AppColors.accentWarm : AppColors.primary,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 12),
            ],
            ...res.rewrites.asMap().entries.map((e) {
              return StaggeredEntrance(
                key: ValueKey('vc_rewrite_${e.key}_${e.value.hashCode}'),
                index: e.key + 2,
                child: _buildOutputCard(
                  context: context,
                  title: 'Rewrite ${e.key + 1}',
                  content: e.value,
                  isDark: isDark,
                  theme: theme,
                ),
              );
            }),
          ],
        );

      case StudioTab.caption:
        final res = ref.watch(captionGenerationProvider).result;
        if (res == null) return const SizedBox.shrink();
        final cards = <Widget>[
          ...res.captions.asMap().entries.map(
                (e) => _buildOutputCard(
                  context: context,
                  title: 'Caption ${e.key + 1}',
                  content: e.value,
                  isDark: isDark,
                  theme: theme,
                ),
              ),
          ...res.hooks.asMap().entries.map(
                (e) => _buildOutputCard(
                  context: context,
                  title: 'Reel Hook ${e.key + 1}',
                  content: e.value,
                  isDark: isDark,
                  theme: theme,
                ),
              ),
          ...res.callToActions.asMap().entries.map(
                (e) => _buildOutputCard(
                  context: context,
                  title: 'Call to Action ${e.key + 1}',
                  content: e.value,
                  isDark: isDark,
                  theme: theme,
                ),
              ),
          if (res.hashtags.isNotEmpty)
            _buildOutputCard(
              context: context,
              title: 'Viral Hashtags',
              content: res.hashtags.map((h) => h.startsWith('#') ? h : '#$h').join(' '),
              isDark: isDark,
              theme: theme,
            ),
        ];
        return Column(
          children: [
            _buildRefineBar(isDark, res.isOfflineFallback),
            for (int i = 0; i < cards.length; i++)
              StaggeredEntrance(
                key: ValueKey('cap_${i}_${res.captions.hashCode}'),
                index: i,
                child: cards[i],
              ),
          ],
        );

      case StudioTab.bio:
        final res = ref.watch(bioGenerationProvider).result;
        if (res == null) return const SizedBox.shrink();
        final cards = <Widget>[
          ...res.bios.asMap().entries.map(
                (e) => _buildOutputCard(
                  context: context,
                  title: 'Bio ${e.key + 1}',
                  content: e.value,
                  isDark: isDark,
                  theme: theme,
                ),
              ),
          if (res.usernames.isNotEmpty)
            _buildOutputCard(
              context: context,
              title: 'Suggested Handles',
              content: res.usernames.join('   •   '),
              isDark: isDark,
              theme: theme,
            ),
        ];
        return Column(
          children: [
            _buildRefineBar(isDark, res.isOfflineFallback),
            for (int i = 0; i < cards.length; i++)
              StaggeredEntrance(
                key: ValueKey('bio_${i}_${res.bios.hashCode}'),
                index: i,
                child: cards[i],
              ),
          ],
        );
    }
  }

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

  Widget _buildOutputCard({
    required BuildContext context,
    required String title,
    required String content,
    required bool isDark,
    required ThemeData theme,
  }) {
    final isCopied = _copiedContents.contains(content);
    final isFav = _favoritedTexts.contains(content);

    return AnimatedContainer(
      duration: AppDurations.fast,
      curve: AppCurves.espressoPour,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isCopied
            ? AppColors.success.withValues(alpha: isDark ? 0.10 : 0.05)
            : (isDark ? AppColors.surfaceCardDark : AppColors.surfaceCardLight),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isCopied
              ? AppColors.success
              : (isDark ? AppColors.borderDark : AppColors.borderLight),
          width: isCopied ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: (isDark ? AppColors.accentWarm : AppColors.primary).withOpacity(0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isDark ? AppColors.accentWarm : AppColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SelectableText(
            content,
            style: theme.textTheme.bodyMedium?.copyWith(
              height: 1.4,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: 4,
              runSpacing: 2,
              children: [
                TactileScale(
                  child: TextButton.icon(
                    onPressed: () => _toggleFavorite(content),
                    icon: AnimatedSwitcher(
                      duration: AppDurations.normal,
                      switchInCurve: AppCurves.cremaSpring,
                      transitionBuilder: (child, animation) =>
                          ScaleTransition(scale: animation, child: child),
                      child: Icon(
                        isFav ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                        key: ValueKey<bool>(isFav),
                        size: 15,
                        color: isFav ? AppColors.accentPink : null,
                      ),
                    ),
                    label: Text(
                      isFav ? 'Saved' : 'Save',
                      style: TextStyle(
                        fontSize: 12,
                        color: isFav ? AppColors.accentPink : null,
                      ),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: isDark ? AppColors.textPrimaryDark : AppColors.primary,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ),
                TactileScale(
                  child: TextButton.icon(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: content));
                      HapticFeedback.lightImpact();
                      setState(() => _copiedContents.add(content));
                      Future.delayed(const Duration(seconds: 2), () {
                        if (mounted) {
                          setState(() => _copiedContents.remove(content));
                        }
                      });
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Copied to clipboard!'),
                          duration: Duration(seconds: 2),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                    icon: AnimatedSwitcher(
                      duration: AppDurations.fast,
                      switchInCurve: AppCurves.cremaSpring,
                      transitionBuilder: (child, animation) =>
                          ScaleTransition(scale: animation, child: child),
                      child: Icon(
                        isCopied ? Icons.check_rounded : Icons.copy_rounded,
                        key: ValueKey<bool>(isCopied),
                        size: 15,
                        color: isCopied ? AppColors.success : null,
                      ),
                    ),
                    label: Text(
                      isCopied ? 'Copied' : 'Copy',
                      style: TextStyle(
                        fontSize: 12,
                        color: isCopied ? AppColors.success : null,
                      ),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: isDark ? AppColors.textPrimaryDark : AppColors.primary,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ),
                TactileScale(
                  child: TextButton.icon(
                    onPressed: () {
                      context.push('/card-maker', extra: {'text': content});
                    },
                    icon: const Icon(Icons.style_outlined, size: 15),
                    label: const Text('Card', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                    style: TextButton.styleFrom(
                      backgroundColor: (isDark ? AppColors.accent : AppColors.primary)
                          .withValues(alpha: 0.12),
                      foregroundColor: isDark ? AppColors.accentWarm : AppColors.primary,
                      shape: const RoundedRectangleBorder(
                        borderRadius: AppSpacing.roundedFull,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ),
                TactileScale(
                  child: TextButton.icon(
                    onPressed: () {
                      Share.share(content);
                    },
                    icon: const Icon(Icons.share_outlined, size: 15),
                    label: const Text('Share', style: TextStyle(fontSize: 12)),
                    style: TextButton.styleFrom(
                      foregroundColor: isDark ? AppColors.textPrimaryDark : AppColors.primary,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ),
                TactileScale(
                  child: TextButton.icon(
                    onPressed: _reportedContents.contains(_reportKey('studio_${_activeTab.id}', content))
                        ? null
                        : () => _reportContent(content, 'studio_${_activeTab.id}'),
                    icon: Icon(
                      _reportedContents.contains(_reportKey('studio_${_activeTab.id}', content))
                          ? Icons.flag_rounded
                          : Icons.flag_outlined,
                      size: 15,
                      color: _reportedContents.contains(_reportKey('studio_${_activeTab.id}', content)) ? AppColors.accentPink : null,
                    ),
                    label: Text(
                      _reportedContents.contains(_reportKey('studio_${_activeTab.id}', content)) ? 'Reported' : 'Report',
                      style: TextStyle(
                        fontSize: 12,
                        color: _reportedContents.contains(_reportKey('studio_${_activeTab.id}', content)) ? AppColors.accentPink : null,
                      ),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
