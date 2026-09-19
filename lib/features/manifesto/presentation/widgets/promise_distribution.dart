import 'package:flutter/material.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/entities/manifesto.dart';
import 'promise_status_style.dart';

String promiseStatusLabel(PromiseStatus s) => switch (s) {
  PromiseStatus.completed => 'Completed',
  PromiseStatus.inProgress => 'In progress',
  PromiseStatus.notStarted => 'Not started',
  PromiseStatus.stalled => 'Stalled',
  PromiseStatus.broken => 'Broken',
};

class PromiseDistribution extends StatelessWidget {
  final List<Promise> promises;
  const PromiseDistribution({super.key, required this.promises});
  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    final counts = {
      for (final s in PromiseStatus.values)
        s: promises.where((p) => p.status == s).length,
    };
    if (promises.isEmpty) return const Text('No promises tracked yet');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label: counts.entries
              .where((e) => e.value > 0)
              .map((e) => '${e.value} ${promiseStatusLabel(e.key)}')
              .join(', '),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Row(
              children: [
                for (final e in counts.entries)
                  if (e.value > 0)
                    Expanded(
                      flex: e.value,
                      child: Container(
                        height: 10,
                        color: kStatusColor(e.key, c),
                      ),
                    ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 14,
          runSpacing: 8,
          children: [
            for (final e in counts.entries)
              if (e.value > 0)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.circle, size: 7, color: kStatusColor(e.key, c)),
                    const SizedBox(width: 5),
                    Text(
                      '${e.value} ${promiseStatusLabel(e.key)}',
                      style: AppTypography.caption(c.inkSoft),
                    ),
                  ],
                ),
          ],
        ),
      ],
    );
  }
}
