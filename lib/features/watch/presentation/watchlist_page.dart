import 'package:flutter/material.dart';
import 'package:in_election/core/theme/script_fonts.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/storage/token_storage.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_back_button.dart';
import '../../../core/widgets/civic_widgets.dart';
import '../data/watchlist.dart';
import 'watch_details_sheet.dart';

/// The reader's watchlist, a category at a time: what they want to watch,
/// are watching and have watched. A title opens its details, where it can be
/// moved to another category or taken off.
class WatchlistPage extends StatefulWidget {
  const WatchlistPage({super.key});

  @override
  State<WatchlistPage> createState() => _WatchlistPageState();
}

class _WatchlistPageState extends State<WatchlistPage> {
  var _category = WatchCategory.want;

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return Scaffold(
      backgroundColor: c.page,
      appBar: AppBar(
        backgroundColor: c.page,
        foregroundColor: c.ink,
        leading: appBarBack(context),
        title: Text(
          tr('Watchlist'),
          style: GoogleFonts.publicSans(fontWeight: FontWeight.w700),
        ),
      ),
      body: ValueListenableBuilder(
        valueListenable: Watchlist.entries,
        builder: (context, _, _) {
          final titles = Watchlist.inCategory(_category);
          return ListView(
            key: const ValueKey('watchlist-page'),
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              if (!TokenStorage.isAuthenticated) _guestNote(c),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final category in WatchCategory.values)
                    _tab(category, c),
                ],
              ),
              const SizedBox(height: 16),
              if (titles.isEmpty)
                _empty(c)
              else
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 16,
                  childAspectRatio: 0.5,
                  children: [
                    for (final entry in titles) _title(context, entry, c),
                  ],
                ),
            ],
          );
        },
      ),
    );
  }

  /// A category, with how many titles are in it.
  Widget _tab(WatchCategory category, AppColorScheme c) {
    final selected = category == _category;
    return ChoiceChip(
      key: ValueKey('watchlist-tab-${category.apiValue}'),
      selected: selected,
      showCheckmark: false,
      label: Text(
        '${tr(category.label)}  ${Watchlist.inCategory(category).length}',
      ),
      labelStyle: GoogleFonts.publicSans(
        color: selected ? c.onAccent : c.ink,
        fontSize: 13.5,
        fontWeight: FontWeight.w700,
      ),
      selectedColor: c.accent,
      backgroundColor: c.surface,
      side: BorderSide(color: selected ? c.accent : c.border),
      onSelected: (_) => setState(() => _category = category),
    );
  }

  /// A title's poster, name, and whether it is a film or a series and where
  /// it streams; a tap opens its details.
  Widget _title(BuildContext context, WatchlistEntry entry, AppColorScheme c) {
    final f = entry.film;
    final poster = f.tall;
    return InkWell(
      key: ValueKey('watchlist-title-${Watchlist.keyOf(f)}'),
      borderRadius: BorderRadius.circular(10),
      onTap: () => WatchDetailsSheet.show(context, f, DateTime.now()),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(
                    color: c.surface2,
                    child: Icon(Icons.movie_outlined, color: c.inkFaint),
                  ),
                  if (poster != null)
                    Image.network(
                      poster,
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.medium,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            f.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.publicSans(
              color: c.ink,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              height: 1.25,
            ),
          ),
          Text(
            [
              f.isSeries ? tr('Series') : tr('Film'),
              if (f.year.length == 4) f.year,
              ?f.provider,
            ].join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.publicSans(color: c.inkSoft, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _empty(AppColorScheme c) => Padding(
    key: const ValueKey('watchlist-empty'),
    padding: const EdgeInsets.fromLTRB(16, 40, 16, 0),
    child: Column(
      children: [
        Icon(Icons.video_library_outlined, size: 40, color: c.inkFaint),
        const SizedBox(height: 12),
        Text(
          tr('Nothing here yet'),
          style: GoogleFonts.publicSans(
            color: c.ink,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          tr('Open a film or series on Watch Next to add it here.'),
          textAlign: TextAlign.center,
          style: GoogleFonts.publicSans(color: c.inkSoft, fontSize: 14),
        ),
      ],
    ),
  );

  /// A guest's watchlist is on this phone only, until they sign in.
  Widget _guestNote(AppColorScheme c) => Container(
    key: const ValueKey('watchlist-guest'),
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: c.accentSoft,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      tr(
        'Your watchlist is kept on this phone. Sign in to keep it in your account and see it on every device.',
      ),
      style: GoogleFonts.publicSans(color: c.ink, fontSize: 13.5),
    ),
  );
}
