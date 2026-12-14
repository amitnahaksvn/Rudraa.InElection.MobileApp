import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../../candidates/presentation/pages/person_profile_page.dart';
import '../../domain/entities/event_insight.dart';

/// Whether a story offers "Who & why". Off for now; set it to true to have the
/// pill back on the stories the API sends an insight for.
bool showWhoAndWhy = false;

/// The pill on a story's photo that opens its [EventInsight]: shown only when
/// the API sent one, and [showWhoAndWhy] is on.
class EventInsightBadge extends StatelessWidget {
  final EventInsight insight;
  final String title;

  static const badgeKey = ValueKey('event-insight-badge');

  const EventInsightBadge({
    super.key = badgeKey,
    required this.insight,
    required this.title,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: tr('Who & why'),
    child: GestureDetector(
      onTap: () => showEventInsight(context, insight, title),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xCC0B2533),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(9, 6, 12, 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.people_alt_outlined,
                color: Colors.white,
                size: 15,
              ),
              const SizedBox(width: 6),
              Text(
                tr('Who & why'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Future<void> showEventInsight(
  BuildContext context,
  EventInsight insight,
  String title,
) {
  final colors = civicColors(context);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: colors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      maxChildSize: 0.92,
      builder: (context, scroll) =>
          _InsightBody(insight: insight, title: title, scroll: scroll),
    ),
  );
}

class _InsightBody extends StatelessWidget {
  final EventInsight insight;
  final String title;
  final ScrollController scroll;

  const _InsightBody({
    required this.insight,
    required this.title,
    required this.scroll,
  });

  @override
  Widget build(BuildContext context) {
    final colors = civicColors(context);
    Widget fact(String label, String? value, IconData icon) => value == null
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 18, color: colors.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label.toUpperCase(),
                        style: AppTypography.mono(colors.inkFaint, size: 10.5),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        value,
                        style: AppTypography.body(
                          colors.ink,
                          size: 15,
                        ).copyWith(height: 1.4),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );

    final people = [...insight.people]
      ..sort((a, b) => _roleOrder(a.role).compareTo(_roleOrder(b.role)));
    return ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
      children: [
        Center(
          child: Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: colors.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Text(title, style: AppTypography.headline(colors.ink, size: 19)),
        const SizedBox(height: 18),
        fact(tr('What happened'), insight.what, Icons.article_outlined),
        fact(tr('Why'), insight.why, Icons.help_outline),
        fact(tr('Aimed at'), insight.target, Icons.adjust),
        if (people.isNotEmpty) ...[
          Text(
            tr('People in this story').toUpperCase(),
            style: AppTypography.mono(colors.inkFaint, size: 10.5),
          ),
          const SizedBox(height: 6),
          for (final person in people)
            _PersonRow(person: person, colors: colors),
        ],
        const SizedBox(height: 12),
        Text(
          tr(
            'Taken from the reporting of this story; a reason is shown only where the report gives one.',
          ),
          style: AppTypography.body(colors.inkFaint, size: 11.5),
        ),
      ],
    );
  }

  static int _roleOrder(String role) => switch (role) {
    'actor' => 0,
    'target' => 1,
    _ => 2,
  };
}

class _PersonRow extends StatelessWidget {
  final EventInsightPerson person;
  final AppColorScheme colors;

  const _PersonRow({required this.person, required this.colors});

  String get _roleLabel => switch (person.role) {
    'actor' => tr('Acted'),
    'target' => tr('Aimed at'),
    _ => tr('Mentioned'),
  };

  @override
  Widget build(BuildContext context) {
    final details = [?person.office, ?person.party].join(' · ');
    final linked = person.personId != null;
    final photo = person.photoUrl;
    return InkWell(
      onTap: linked
          ? () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => PersonProfilePage(
                  personId: person.personId!,
                  previewName: person.name,
                  previewPhotoUrl: photo,
                ),
              ),
            )
          : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: colors.surface2,
              backgroundImage: photo != null && photo.isNotEmpty
                  ? CachedNetworkImageProvider(photo)
                  : null,
              child: photo == null || photo.isEmpty
                  ? Icon(Icons.person_outline, color: colors.inkFaint, size: 20)
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    person.name,
                    style: AppTypography.bodyMed(colors.ink, size: 14.5),
                  ),
                  Text(
                    details.isEmpty ? _roleLabel : '$_roleLabel · $details',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.body(colors.inkFaint, size: 12.5),
                  ),
                ],
              ),
            ),
            if (linked) Icon(Icons.chevron_right, color: colors.inkFaint),
          ],
        ),
      ),
    );
  }
}
