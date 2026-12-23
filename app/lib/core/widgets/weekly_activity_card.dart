import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../constants/app_colors.dart';
import '../providers/app_providers.dart';

final _weeklyActivityProvider = FutureProvider.autoDispose
    .family<({List<int> counts, int saved, Map<String, int> modes}), DateTime>(
        (ref, today) async {
  ref.watch(historyRevisionProvider);
  final db = ref.watch(localDatabaseProvider);
  final firstDay = DateTime.utc(today.year, today.month, today.day - 6);
  var saved = 0;
  final modes = <String, int>{};
  final counts = List.filled(7, 0);
  const pageSize = 100;
  for (int offset = 0;; offset += pageSize) {
    final page = await db.getItems(limit: pageSize, offset: offset);
    for (final item in page) {
      if (item.isFavorite) saved++;
      modes.update(item.type, (count) => count + 1, ifAbsent: () => 1);
      final local = item.createdAt.toLocal();
      final index = DateTime.utc(local.year, local.month, local.day)
          .difference(firstDay)
          .inDays;
      if (index >= 0 && index < counts.length) counts[index]++;
    }
    if (page.length < pageSize) {
      return (counts: counts, saved: saved, modes: modes);
    }
  }
});

class WeeklyActivityCard extends ConsumerWidget {
  const WeeklyActivityCard({super.key, this.showRecap = false});

  final bool showRecap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = DateUtils.dateOnly(DateTime.now());
    final activity = ref.watch(_weeklyActivityProvider(today));
    return Card(
      margin: EdgeInsets.zero,
      color: context.surfaceBg,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('7-Day Creation Rhythm',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text('Creations per day',
              style: TextStyle(color: context.textSecondary)),
          const SizedBox(height: 16),
          activity.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, __) => TextButton(
              onPressed: () => ref.invalidate(_weeklyActivityProvider(today)),
              child: const Text('Retry loading activity'),
            ),
            data: (activity) {
              final counts = activity.counts;
              final peak = counts.reduce((a, b) => a > b ? a : b);

              return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (peak == 0)
                      const Text('No creations in the last 7 days.')
                    else
                      for (var i = 0; i < counts.length; i++)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(children: [
                            Expanded(
                                flex: 2,
                                child: Text(i == 6
                                    ? 'Today'
                                    : DateFormat.E().format(DateTime(today.year,
                                        today.month, today.day - 6 + i)))),
                            Expanded(
                                flex: 5,
                                child: ExcludeSemantics(
                                    child: LinearProgressIndicator(
                                  value: counts[i] / peak,
                                  minHeight: 8,
                                  borderRadius: BorderRadius.circular(8),
                                  backgroundColor: context.neutralPill,
                                  color: context.activeInk,
                                ))),
                            const SizedBox(width: 12),
                            Text('${counts[i]}'),
                          ]),
                        ),
                    if (showRecap) ...[
                      const Divider(height: 28),
                      Text('Saved Creations',
                          style: Theme.of(context).textTheme.titleMedium),
                      Text('${activity.saved} bookmarked'),
                      const SizedBox(height: 12),
                      Text('Creative Mode Breakdown',
                          style: Theme.of(context).textTheme.titleMedium),
                      if (activity.modes.isEmpty)
                        const Text('Your first creation will appear here.'),
                      for (final entry in activity.modes.entries)
                        Text(
                            '${entry.key.replaceAll('_', ' ')} · ${entry.value}'),
                      if (activity.modes.isNotEmpty)
                        Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              icon: const Icon(Icons.style_outlined),
                              label:
                                  const Text('Turn Recap into Shareable Card'),
                              onPressed: () =>
                                  context.push('/card-maker', extra: {
                                'text':
                                    'My week on ReplyVibe: ${counts.fold(0, (a, b) => a + b)} creations in the last 7 days.'
                              }),
                            )),
                    ],
                  ]);
            },
          ),
        ]),
      ),
    );
  }
}
