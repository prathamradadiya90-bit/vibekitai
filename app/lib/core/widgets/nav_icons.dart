import 'package:flutter/material.dart';

/// Destinations shared by the bottom bar, sidebar, and navigation sheet.
enum NavIconKind {
  compose,
  stats,
  cards,
  library,
  spark,
  radar,
  award,
  insights,
  pro,
  settings,
}

class NavVectorIcon extends StatelessWidget {
  const NavVectorIcon({
    super.key,
    required this.kind,
    required this.color,
    this.size = 19,
    this.active = false,
  });

  final NavIconKind kind;
  final Color color;
  final double size;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final (outline, filled) = switch (kind) {
      NavIconKind.compose => (
          Icons.quickreply_outlined,
          Icons.quickreply_rounded
        ),
      NavIconKind.stats => (
          Icons.local_fire_department_outlined,
          Icons.local_fire_department_rounded
        ),
      NavIconKind.cards => (
          Icons.photo_library_outlined,
          Icons.photo_library_rounded
        ),
      NavIconKind.library => (
          Icons.bookmarks_outlined,
          Icons.bookmarks_rounded
        ),
      NavIconKind.spark => (
          Icons.tips_and_updates_outlined,
          Icons.tips_and_updates_rounded
        ),
      NavIconKind.radar => (
          Icons.psychology_outlined,
          Icons.psychology_rounded
        ),
      NavIconKind.award => (
          Icons.emoji_events_outlined,
          Icons.emoji_events_rounded
        ),
      NavIconKind.insights => (
          Icons.query_stats_outlined,
          Icons.query_stats_rounded
        ),
      NavIconKind.pro => (
          Icons.workspace_premium_outlined,
          Icons.workspace_premium_rounded
        ),
      NavIconKind.settings => (Icons.tune_outlined, Icons.tune_rounded),
    };
    return Icon(active ? filled : outline, size: size, color: color);
  }
}
