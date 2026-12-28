import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/reply_tones.dart';
import '../../core/constants/writing_languages.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/voice_profile_service.dart';
import '../../core/widgets/dribbble_widgets.dart';
import '../../core/widgets/report_ai_dialog.dart';
import '../../core/widgets/tone_chips.dart';
import '../../models/generation_models.dart';

class QuickReplyPanel extends ConsumerStatefulWidget {
  const QuickReplyPanel({super.key});

  @override
  ConsumerState<QuickReplyPanel> createState() => _QuickReplyPanelState();
}

class _QuickReplyPanelState extends ConsumerState<QuickReplyPanel> {
  static const _channel = MethodChannel('com.vibekit.vibekit_ai/quick_reply');
  static const _limit = AppConfig.maxInputCharacters;
  final _message = TextEditingController();
  String _tone = 'Friendly';
  bool _ready = false;
  bool _canInsert = false;
  String? _actionError;

  @override
  void initState() {
    super.initState();
    _loadInput();
  }

  Future<void> _loadInput() async {
    try {
      final input =
          await _channel.invokeMapMethod<String, dynamic>('initialInput');
      if (!mounted) return;
      _message.text = (input?['message'] as String? ?? '').trim();
      _canInsert = input?['canInsert'] == true;
    } on PlatformException {
      // Manual entry and the platform paste menu remain available.
    }
    if (mounted) setState(() => _ready = true);
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    try {
      await _channel.invokeMethod<void>('close');
    } on PlatformException {
      // Ignore if host activity is already closing
    }
  }

  Future<void> _useReply(String reply, {bool insert = false}) async {
    try {
      if (insert) {
        await _channel.invokeMethod<void>('insert', reply);
      } else {
        await Clipboard.setData(ClipboardData(text: reply));
        if (mounted) await _close();
      }
    } on PlatformException {
      if (!mounted) return;
      setState(() => _actionError = insert
          ? 'Could not replace the selection. Try Copy.'
          : 'Could not copy. Select the reply to copy it manually.');
    }
  }

  Future<void> _generate(String language) async {
    final message = _message.text.trim();
    if (message.isEmpty || message.length > _limit) return;
    FocusScope.of(context).unfocus();
    final voice = ref.read(voiceProfileProvider);
    final request = ReplyRequest(
      message: VoiceProfileService.applyToInputPrompt(
        message,
        profile: voice,
        maxLength: _limit,
      ),
      language: language,
      tone: _tone,
      length: 'short',
    );
    await ref.read(replyGenerationProvider.notifier).execute(
          request: request,
          caller: () async {
            final response =
                await ref.read(apiClientProvider).generateReply(request);
            return VoiceProfileService.formatReplyResponse(response, voice);
          },
          getCreditsRemaining: (r) => r.creditsRemaining,
          isOfflineFallback: (r) => r.isOfflineFallback,
          buildHistoryItems: (_) => const [],
          actionType: 'reply',
        );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onTap: _close,
            child: const ColoredBox(color: Color(0x550B1226)),
          ),
          SafeArea(
            bottom: false,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540),
                child: ClipRRect(
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(28)),
                  child: DotGridBackground(
                    child: SafeArea(
                      top: false,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                        child: _sheetContent(context),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sheetContent(BuildContext context) {
    final state = ref.watch(replyGenerationProvider);
    final saved = ref.watch(languageProvider);
    final language = writingLanguages.contains(saved) ? saved : 'English';
    final replies =
        state.result?.suggestions.where((s) => s.trim().isNotEmpty).toList();
    final hasReplies = replies != null && replies.isNotEmpty;
    final busy = state.isGenerating;
    final error = state.isQuotaExceeded
        ? 'Out of credits. Open ReplyVibe to manage your plan or earn more.'
        : state.errorMessage ??
            (replies != null && replies.isEmpty
                ? 'No replies returned. Try another tone.'
                : null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _header(language),
        const SizedBox(height: 14),
        if (!_ready)
          const LinearProgressIndicator()
        else if (hasReplies) ...[
          if (state.result!.isOfflineFallback)
            const Text('Offline suggestions · No credit used'),
          if (_actionError != null) Text(_actionError!),
          for (final reply in replies) _replyCard(reply),
          TextButton.icon(
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('Edit message or tone'),
            onPressed: () {
              _actionError = null;
              ref.read(replyGenerationProvider.notifier).reset();
            },
          ),
        ] else
          ..._compose(language, busy, error),
      ],
    );
  }

  Widget _header(String language) {
    final theme = Theme.of(context);
    return Row(children: [
      CircleAvatar(
        backgroundColor: context.lavenderCard,
        foregroundColor: context.editorialAccent,
        child: const Icon(Icons.auto_awesome_rounded, size: 20),
      ),
      const SizedBox(width: 10),
      Expanded(
          child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Quick reply', style: theme.textTheme.titleLarge),
          Text('ReplyVibe AI  ·  $language', style: theme.textTheme.bodySmall),
        ],
      )),
      IconButton(
          onPressed: _close,
          tooltip: 'Close',
          icon: const Icon(Icons.close_rounded)),
    ]);
  }

  List<Widget> _compose(String language, bool busy, String? error) {
    final theme = Theme.of(context);
    final length = _message.text.trim().length;
    return [
      TextField(
        controller: _message,
        readOnly: busy,
        minLines: 2,
        maxLines: 4,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          filled: true,
          fillColor: context.lavenderCard,
          hintText: 'Paste or type a message',
          errorText: length > _limit
              ? 'Shorten the message to $_limit characters.'
              : null,
          suffixIcon: _message.text.isEmpty || busy
              ? null
              : IconButton(
                  tooltip: 'Clear message',
                  icon: const Icon(Icons.clear, size: 18),
                  onPressed: () => setState(_message.clear),
                ),
        ),
      ),
      const SizedBox(height: 12),
      IgnorePointer(
        ignoring: busy,
        child: ToneChips(
          tones: replyTones,
          selectedTone: _tone,
          onSelected: (tone) => setState(() => _tone = tone),
        ),
      ),
      const SizedBox(height: 12),
      Text(
          error ??
              'Generate sends this message to AI. Quick replies stay out of History.',
          style: theme.textTheme.bodySmall?.copyWith(
            color:
                error == null ? context.textSecondary : theme.colorScheme.error,
          )),
      const SizedBox(height: 10),
      FilledButton.icon(
        onPressed: busy || length == 0 || length > _limit
            ? null
            : () => _generate(language),
        icon: busy
            ? const SizedBox.square(
                dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.auto_awesome_rounded, size: 18),
        label: Text(busy ? 'Writing…' : 'Generate replies'),
      ),
    ];
  }

  Widget _replyCard(String reply) {
    return Card.filled(
      color: context.mistCard,
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
        child: Row(children: [
          Expanded(child: SelectableText(reply)),
          if (_canInsert)
            IconButton(
              tooltip: 'Replace selected text',
              icon: const Icon(Icons.input_rounded),
              onPressed: () => _useReply(reply, insert: true),
            ),
          IconButton(
            tooltip: 'Copy reply',
            icon: const Icon(Icons.copy_rounded, size: 20),
            onPressed: () => _useReply(reply),
          ),
          IconButton(
            tooltip: 'Report AI content',
            icon: const Icon(Icons.flag_outlined, size: 18),
            onPressed: () => showReportAiContentDialog(
              context,
              category: 'quick_reply',
              content: reply,
            ),
          ),
        ]),
      ),
    );
  }
}
