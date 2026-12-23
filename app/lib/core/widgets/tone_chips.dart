import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../constants/app_colors.dart';

/// Soft rounded pill selector chips matching the reference filter bar.
class ToneChips extends StatelessWidget {
  final List<String> tones;
  final String selectedTone;
  final ValueChanged<String> onSelected;

  const ToneChips({
    super.key,
    required this.tones,
    required this.selectedTone,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: tones.map((tone) {
          final isSelected = tone == selectedTone;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Material(
              color: isSelected ? context.activeInk : context.neutralPill,
              borderRadius: BorderRadius.circular(999),
              child: InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  onSelected(tone);
                },
                borderRadius: BorderRadius.circular(999),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
                  child: Text(
                    tone,
                    style: GoogleFonts.plusJakartaSans(
                      color: isSelected
                          ? context.activeOnInk
                          : context.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
