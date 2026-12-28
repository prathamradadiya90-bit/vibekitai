import 'package:flutter/material.dart';

/// Compact, overflow-free mini UI rendered while ReplyVibe AI is pinned in
/// Android Picture-in-Picture (PiP) mode beside messaging apps.
class PipMiniView extends StatelessWidget {
  final String label;
  final String text;

  const PipMiniView({
    super.key,
    required this.label,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    final trimmed = text.trim();
    final hasText = trimmed.isNotEmpty;

    return Material(
      color: const Color(0xFF172448),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isTiny = constraints.maxHeight < 120;
          final pad = isTiny ? 10.0 : 14.0;
          final bodySize = isTiny ? 11.5 : 13.0;
          final maxLines = isTiny ? 2 : 4;

          return Container(
            width: double.infinity,
            height: double.infinity,
            padding: EdgeInsets.all(pad),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF172448), Color(0xFF0F172A)],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Color(0xFFD6FF5B),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        hasText ? label : 'ReplyVibe AI',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: const Color(0xFFD6FF5B),
                          fontSize: isTiny ? 10 : 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Flexible(
                  child: Text(
                    hasText
                        ? trimmed
                        : 'Tap to open ReplyVibe AI and generate your next reply.',
                    maxLines: maxLines,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: const Color(0xFFFAF8F0),
                      fontSize: bodySize,
                      height: 1.28,
                      fontWeight: hasText ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ),
                if (!isTiny) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(
                        Icons.open_in_full_rounded,
                        size: 11,
                        color: Color(0xFF94A3B8),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          hasText ? 'Use Copy below · Tap to expand' : 'Tap to expand',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xFF94A3B8),
                            fontSize: 9.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
