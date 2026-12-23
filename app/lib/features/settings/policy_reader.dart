import 'package:flutter/material.dart';
import '../../core/widgets/studio_banner.dart';

class PolicyReader extends StatelessWidget {
  const PolicyReader({
    super.key,
    required this.title,
    required this.heading,
    required this.detail,
    required this.sections,
  });

  final String title;
  final String heading;
  final String detail;
  final List<(String, String)> sections;

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
          children: [
            StudioBanner(title: heading, description: detail, icon: Icons.description_outlined),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (index, section) in sections.indexed) ...[
                      if (index > 0) const Divider(height: 36),
                      Semantics(
                          header: true,
                          child: Text(section.$1, style: type.titleMedium)),
                      const SizedBox(height: 8),
                      Text(section.$2,
                          style: type.bodyMedium?.copyWith(height: 1.6)),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
