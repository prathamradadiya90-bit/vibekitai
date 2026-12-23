import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../constants/app_colors.dart';

/// Clean editorial panel wrapper with subtle hairline header.
class PromptPanel extends StatelessWidget {
  const PromptPanel({
    super.key,
    required this.label,
    required this.icon,
    required this.tint,
    required this.child,
  });

  final String label;
  final IconData icon;
  final Color tint;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.surfaceBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: context.borderCol),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
            decoration: BoxDecoration(
              color: context.editorialAccentSoft,
              border: Border(bottom: BorderSide(color: context.borderCol)),
            ),
            child: Row(
              children: [
                CircleAvatar(
                    radius: 16,
                    backgroundColor: context.surfaceBg,
                    child:
                        Icon(icon, color: context.editorialAccent, size: 17)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.1,
                      color: context.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(padding: const EdgeInsets.all(14), child: child),
        ],
      ),
    );
  }
}
