import 'dart:convert';

enum VoiceCasing {
  natural('natural', 'Natural Casing', 'Natural'),
  lowercase('lowercase', 'All Lowercase', 'Lowercase'),
  crisp('crisp', 'Crisp & Direct', 'Crisp');

  final String id;
  final String label;
  final String shortLabel;
  const VoiceCasing(this.id, this.label, this.shortLabel);

  static VoiceCasing fromId(String? id) {
    return VoiceCasing.values.firstWhere(
      (v) => v.id == id,
      orElse: () => VoiceCasing.natural,
    );
  }
}

enum VoiceEmojiHabit {
  clean('clean', 'Zero Emojis (Clean)', 'No Emojis'),
  keep('keep', 'Keep Natural Formatting', 'Natural');

  final String id;
  final String label;
  final String shortLabel;
  const VoiceEmojiHabit(this.id, this.label, this.shortLabel);

  static VoiceEmojiHabit fromId(String? id) {
    return VoiceEmojiHabit.values.firstWhere(
      (v) => v.id == id,
      orElse: () => VoiceEmojiHabit.clean,
    );
  }
}

class VoiceArchetypePreset {
  final String name;
  final String summary;
  final VoiceProfile profile;

  const VoiceArchetypePreset({
    required this.name,
    required this.summary,
    required this.profile,
  });
}

/// Persisted user voice configuration that shapes prompts and formats outputs
/// across online AI generations and offline fallback replies.
class VoiceProfile {
  final bool enabled;
  final VoiceCasing casing;
  final VoiceEmojiHabit emojiHabit;
  final String personaNote;

  const VoiceProfile({
    this.enabled = false,
    this.casing = VoiceCasing.natural,
    this.emojiHabit = VoiceEmojiHabit.clean,
    this.personaNote = '',
  });

  static const int maxPersonaLength = 70;

  static const List<VoiceArchetypePreset> presets = [
    VoiceArchetypePreset(
      name: 'Chill Lowercase',
      summary: 'Casual lowercase, zero emojis, relaxed confidence',
      profile: VoiceProfile(
        enabled: true,
        casing: VoiceCasing.lowercase,
        emojiHabit: VoiceEmojiHabit.clean,
        personaNote: 'relaxed, unbothered, natural texting',
      ),
    ),
    VoiceArchetypePreset(
      name: 'Executive Crisp',
      summary: 'Direct sentences, clean punctuation, zero fluff',
      profile: VoiceProfile(
        enabled: true,
        casing: VoiceCasing.crisp,
        emojiHabit: VoiceEmojiHabit.clean,
        personaNote: 'concise, confident, clear boundaries',
      ),
    ),
    VoiceArchetypePreset(
      name: 'Warm & Human',
      summary: 'Natural casing with genuine, approachable warmth',
      profile: VoiceProfile(
        enabled: true,
        casing: VoiceCasing.natural,
        emojiHabit: VoiceEmojiHabit.clean,
        personaNote: 'warm, approachable, thoughtful tone',
      ),
    ),
    VoiceArchetypePreset(
      name: 'Playful Creator',
      summary: 'Punchy rhythm tailored for captions, hooks & banter',
      profile: VoiceProfile(
        enabled: true,
        casing: VoiceCasing.natural,
        emojiHabit: VoiceEmojiHabit.keep,
        personaNote: 'punchy banter, sharp creator rhythm',
      ),
    ),
  ];

  String get statusLabel {
    if (!enabled) return 'Off';
    if (personaNote.trim().isNotEmpty && personaNote.trim().length <= 16) {
      return personaNote.trim();
    }
    if (casing != VoiceCasing.natural) return casing.shortLabel;
    if (emojiHabit == VoiceEmojiHabit.clean) return 'Clean';
    return 'Custom';
  }

  static String _safeTruncate(String input, int maxCodeUnits) {
    if (input.length <= maxCodeUnits) return input;
    var end = maxCodeUnits;
    // Avoid splitting a UTF-16 surrogate pair
    if (end > 0) {
      final prev = input.codeUnitAt(end - 1);
      if (prev >= 0xD800 && prev <= 0xDBFF) end--;
    }
    return input.substring(0, end);
  }

  VoiceProfile copyWith({
    bool? enabled,
    VoiceCasing? casing,
    VoiceEmojiHabit? emojiHabit,
    String? personaNote,
  }) {
    final trimmedNote = (personaNote ?? this.personaNote).trim();
    final safeNote = _safeTruncate(trimmedNote, maxPersonaLength);
    return VoiceProfile(
      enabled: enabled ?? this.enabled,
      casing: casing ?? this.casing,
      emojiHabit: emojiHabit ?? this.emojiHabit,
      personaNote: safeNote,
    );
  }

  Map<String, dynamic> toMap() => {
        'enabled': enabled,
        'casing': casing.id,
        'emoji_habit': emojiHabit.id,
        'persona_note': personaNote,
      };

  factory VoiceProfile.fromMap(Map<String, dynamic> map) {
    final note = (map['persona_note']?.toString() ?? '').trim();
    return VoiceProfile(
      enabled: map['enabled'] == true,
      casing: VoiceCasing.fromId(map['casing']?.toString()),
      emojiHabit: VoiceEmojiHabit.fromId(map['emoji_habit']?.toString()),
      personaNote: _safeTruncate(note, maxPersonaLength),
    );
  }

  String toJsonString() => jsonEncode(toMap());

  factory VoiceProfile.fromJsonString(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const VoiceProfile();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return VoiceProfile.fromMap(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {}
    return const VoiceProfile();
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is VoiceProfile &&
        other.enabled == enabled &&
        other.casing == casing &&
        other.emojiHabit == emojiHabit &&
        other.personaNote == personaNote;
  }

  @override
  int get hashCode => Object.hash(enabled, casing, emojiHabit, personaNote);
}
