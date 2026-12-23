import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_typography.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/services/voice_profile_service.dart';
import '../../../core/widgets/motion_widgets.dart';
import '../../../models/voice_profile.dart';

/// Modal bottom sheet allowing users to customize "My Texting Voice"
/// (lowercase casual vs crisp formatting, emoji policy, and persona signature).
class VoiceProfileSheet extends ConsumerStatefulWidget {
  const VoiceProfileSheet({super.key});

  static Future<void> show(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor:
          isDark ? AppColors.surfaceElevatedDark : AppColors.surfaceLight,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const VoiceProfileSheet(),
    );
  }

  @override
  ConsumerState<VoiceProfileSheet> createState() => _VoiceProfileSheetState();
}

class _VoiceProfileSheetState extends ConsumerState<VoiceProfileSheet> {
  late VoiceProfile _draft;
  late TextEditingController _personaController;

  static const String _sampleRaw =
      "Hey! Sounds good to me — let's grab coffee around 5 PM!!";

  @override
  void initState() {
    super.initState();
    _draft = ref.read(voiceProfileProvider);
    _personaController = TextEditingController(text: _draft.personaNote);
  }

  @override
  void dispose() {
    _personaController.dispose();
    super.dispose();
  }

  void _applyPreset(VoiceArchetypePreset preset) {
    HapticFeedback.selectionClick();
    setState(() {
      _draft = preset.profile;
      _personaController.text = preset.profile.personaNote;
    });
  }

  Future<void> _saveAndClose() async {
    HapticFeedback.mediumImpact();
    final updated = _draft.copyWith(personaNote: _personaController.text);
    await ref.read(voiceProfileProvider.notifier).save(updated);
    if (mounted) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            updated.enabled
                ? 'My Texting Voice updated (${updated.casing.shortLabel}).'
                : 'My Texting Voice turned off.',
          ),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppColors.accentWarm : AppColors.primary;
    final cardCol =
        isDark ? AppColors.surfaceCardDark : AppColors.surfaceCardLight;
    final borderCol = isDark ? AppColors.borderDark : AppColors.borderLight;
    final mutedCol =
        isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;
    final previewText = VoiceProfileService.formatText(
      _sampleRaw,
      profile: _draft.copyWith(personaNote: _personaController.text),
    );

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 14,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: borderCol,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.lilac,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.record_voice_over_rounded,
                        color: AppColors.ink, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'My Texting Voice',
                          style: GoogleFonts.outfit(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: isDark
                                ? AppColors.textPrimaryDark
                                : AppColors.textPrimaryLight,
                          ),
                        ),
                        Text(
                          'Match AI outputs to how you naturally text',
                          style: TextStyle(fontSize: 12, color: mutedCol),
                        ),
                      ],
                    ),
                  ),
                  Switch.adaptive(
                    value: _draft.enabled,
                    activeTrackColor: accent,
                    onChanged: (v) {
                      HapticFeedback.selectionClick();
                      setState(() => _draft = _draft.copyWith(enabled: v));
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Starter Presets
              Text(
                'Quick Voice Styles',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: mutedCol,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: VoiceProfile.presets.map((preset) {
                  final selected = _draft.enabled &&
                      _draft.casing == preset.profile.casing &&
                      _draft.emojiHabit == preset.profile.emojiHabit &&
                      _draft.personaNote == preset.profile.personaNote;
                  return TactileScale(
                    child: ChoiceChip(
                      label: Text(preset.name,
                          style: const TextStyle(fontSize: 12)),
                      selected: selected,
                      selectedColor: accent.withValues(alpha: 0.2),
                      onSelected: (_) => _applyPreset(preset),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),

              // Casing Choice
              Text(
                'Casing & Cadence',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: mutedCol,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: VoiceCasing.values.map((c) {
                  final isSelected = _draft.casing == c;
                  return ChoiceChip(
                    label: Text(c.label, style: const TextStyle(fontSize: 12)),
                    selected: isSelected,
                    selectedColor: accent.withValues(alpha: 0.2),
                    onSelected: (_) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _draft = _draft.copyWith(enabled: true, casing: c);
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),

              // Emoji Policy
              Text(
                'Emoji Formatting',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: mutedCol,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: VoiceEmojiHabit.values.map((habit) {
                  final isSelected = _draft.emojiHabit == habit;
                  return ChoiceChip(
                    label:
                        Text(habit.label, style: const TextStyle(fontSize: 12)),
                    selected: isSelected,
                    selectedColor: accent.withValues(alpha: 0.2),
                    onSelected: (_) {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _draft =
                            _draft.copyWith(enabled: true, emojiHabit: habit);
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),

              // Persona Note
              Text(
                'Personal Signature Note (Optional)',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: mutedCol,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _personaController,
                maxLength: VoiceProfile.maxPersonaLength,
                onChanged: (_) => setState(() {
                  if (!_draft.enabled) {
                    _draft = _draft.copyWith(enabled: true);
                  }
                }),
                decoration: InputDecoration(
                  hintText: 'e.g. calm, concise, never over-apologetic',
                  counterStyle: TextStyle(
                    fontSize: 11,
                    fontFeatures: AppTypography.tabularFigures,
                    color: mutedCol,
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // Live Preview Card
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cardCol,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderCol),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.visibility_outlined,
                            size: 14, color: accent),
                        const SizedBox(width: 6),
                        Text(
                          _draft.enabled
                              ? 'LIVE VOICE PREVIEW'
                              : 'VOICE DISABLED (STANDARD)',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                            color: accent,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '"$previewText"',
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: isDark
                            ? AppColors.textPrimaryDark
                            : AppColors.textPrimaryLight,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              ElevatedButton.icon(
                onPressed: _saveAndClose,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
                icon: const Icon(Icons.check_rounded, size: 18),
                label: const Text(
                  'Apply Texting Voice',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
