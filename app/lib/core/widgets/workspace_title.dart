import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

class WorkspaceTitle extends StatelessWidget {
  const WorkspaceTitle(this.label, this.icon, {super.key});

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      return Row(mainAxisSize: MainAxisSize.min, children: [
        if (constraints.maxWidth >= 240) ...[
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: context.editorialAccentSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 18, color: context.editorialAccent),
          ),
          const SizedBox(width: 10),
        ],
        Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis)),
      ]);
    });
  }
}
