import 'package:flutter/widgets.dart';
import '../../models/generation_models.dart';
import '../../models/voice_profile.dart';

/// Formats Studio inputs and generated outputs according to the user's
/// active [VoiceProfile] while keeping backend request schemas untouched.
class VoiceProfileService {
  VoiceProfileService._();

  static final RegExp _emojiRegex = RegExp(
    r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}\u{FE0F}\u{200D}]',
    unicode: true,
  );

  static final RegExp _acronymWordRegex = RegExp(
    r'\b(AI|DM|DMS|OK|ID|VIP|CEO|HR|PR|UK|US|USA|TV|FYI|RSVP|ASAP|IRL|FAQ)\b',
  );

  static String _safeTruncateUtf16(String input, int maxCodeUnits) {
    if (input.length <= maxCodeUnits) return input;
    final buf = StringBuffer();
    for (final char in input.characters) {
      if (buf.length + char.length > maxCodeUnits) break;
      buf.write(char);
    }
    return buf.toString();
  }

  /// Prepends a concise voice framing tag when space within [maxLength] allows.
  static String applyToInputPrompt(
    String rawPrompt, {
    required VoiceProfile profile,
    required int maxLength,
  }) {
    final trimmed = rawPrompt.trim();
    if (!profile.enabled || trimmed.isEmpty) {
      return _safeTruncateUtf16(trimmed, maxLength);
    }

    final note = profile.personaNote.trim();
    if (note.isEmpty) {
      return _safeTruncateUtf16(trimmed, maxLength);
    }

    final prefix = '[Voice: $note] ';
    if (trimmed.length + prefix.length <= maxLength) {
      return '$prefix$trimmed';
    }
    return _safeTruncateUtf16(trimmed, maxLength);
  }

  /// Applies casing and emoji cleanup rules deterministically across any text output.
  static String formatText(
    String input, {
    required VoiceProfile profile,
  }) {
    if (!profile.enabled || input.trim().isEmpty) return input;
    var text = input;

    if (profile.emojiHabit == VoiceEmojiHabit.clean) {
      text = text.replaceAll(_emojiRegex, '');
      text = text
          .split('\n')
          .map((line) => line.replaceAll(RegExp(r' {2,}'), ' ').trim())
          .join('\n')
          .trim();
    }

    switch (profile.casing) {
      case VoiceCasing.natural:
        break;
      case VoiceCasing.lowercase:
        text = _applyCasualLowercase(text);
        break;
      case VoiceCasing.crisp:
        text = _applyCrispFormatting(text);
        break;
    }

    return text;
  }

  static String _applyCasualLowercase(String input) {
    final tokens = input.split(' ');
    final transformed = tokens.map((token) {
      if (token.isEmpty) return token;
      if (token.startsWith('http://') ||
          token.startsWith('https://') ||
          token.startsWith('@') ||
          token.startsWith('#')) {
        return token;
      }
      if (_acronymWordRegex.hasMatch(token)) {
        return token;
      }
      return token.toLowerCase();
    });
    return transformed.join(' ');
  }

  static String _applyCrispFormatting(String input) {
    var out = input.replaceAll(RegExp(r'!{2,}'), '!');
    out = out.replaceAll(RegExp(r'\.{4,}'), '...');
    final trimmed = out.trim();
    if (trimmed.isEmpty) return trimmed;
    final first = trimmed[0];
    if (RegExp(r'[a-z]').hasMatch(first)) {
      return '${first.toUpperCase()}${trimmed.substring(1)}';
    }
    return trimmed;
  }

  static ReplyResponse formatReplyResponse(
    ReplyResponse response,
    VoiceProfile profile,
  ) {
    if (!profile.enabled) return response;
    return ReplyResponse(
      suggestions: response.suggestions
          .map((s) => formatText(s, profile: profile))
          .toList(),
      tone: response.tone,
      language: response.language,
      creditsRemaining: response.creditsRemaining,
      isOfflineFallback: response.isOfflineFallback,
      isPro: response.isPro,
      proCreditsRemaining: response.proCreditsRemaining,
      freeCreditsRemaining: response.freeCreditsRemaining,
      rewardedCreditsRemaining: response.rewardedCreditsRemaining,
      totalCreditsRemaining: response.totalCreditsRemaining,
    );
  }

  static CaptionResponse formatCaptionResponse(
    CaptionResponse response,
    VoiceProfile profile,
  ) {
    if (!profile.enabled) return response;
    return CaptionResponse(
      captions: response.captions
          .map((c) => formatText(c, profile: profile))
          .toList(),
      hooks:
          response.hooks.map((h) => formatText(h, profile: profile)).toList(),
      callToActions: response.callToActions
          .map((c) => formatText(c, profile: profile))
          .toList(),
      hashtags: response.hashtags,
      creditsRemaining: response.creditsRemaining,
      isOfflineFallback: response.isOfflineFallback,
      isPro: response.isPro,
      proCreditsRemaining: response.proCreditsRemaining,
      freeCreditsRemaining: response.freeCreditsRemaining,
      rewardedCreditsRemaining: response.rewardedCreditsRemaining,
      totalCreditsRemaining: response.totalCreditsRemaining,
    );
  }

  static BioResponse formatBioResponse(
    BioResponse response,
    VoiceProfile profile,
  ) {
    if (!profile.enabled) return response;
    return BioResponse(
      bios: response.bios.map((b) => formatText(b, profile: profile)).toList(),
      usernames: response.usernames,
      creditsRemaining: response.creditsRemaining,
      isOfflineFallback: response.isOfflineFallback,
      isPro: response.isPro,
      proCreditsRemaining: response.proCreditsRemaining,
      freeCreditsRemaining: response.freeCreditsRemaining,
      rewardedCreditsRemaining: response.rewardedCreditsRemaining,
      totalCreditsRemaining: response.totalCreditsRemaining,
    );
  }

  static VibeCheckResponse formatVibeCheckResponse(
    VibeCheckResponse response,
    VoiceProfile profile,
  ) {
    if (!profile.enabled) return response;
    return VibeCheckResponse(
      score: response.score,
      title: response.title,
      verdict: formatText(response.verdict, profile: profile),
      tags: response.tags,
      rewrites: response.rewrites
          .map((r) => formatText(r, profile: profile))
          .toList(),
      creditsRemaining: response.creditsRemaining,
      isOfflineFallback: response.isOfflineFallback,
      isPro: response.isPro,
      proCreditsRemaining: response.proCreditsRemaining,
      freeCreditsRemaining: response.freeCreditsRemaining,
      rewardedCreditsRemaining: response.rewardedCreditsRemaining,
      totalCreditsRemaining: response.totalCreditsRemaining,
    );
  }
}
