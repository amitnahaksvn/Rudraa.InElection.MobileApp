import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/branding/app_brand.dart';
import '../../../core/network/api_client.dart';
import '../../candidates/data/repositories/candidate_repository.dart';
import '../../candidates/domain/entities/candidate_person.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/party_colors.dart';
import '../../../core/theme/script_fonts.dart';
import '../../../core/widgets/app_back_button.dart';
import '../../../core/widgets/civic_widgets.dart';
import '../../../core/widgets/share_origin.dart';
import '../../news/presentation/pages/article_web_page.dart';
import '../data/election_outlook.dart';
import '../data/election_results.dart';
import '../data/manifesto_link.dart';

import '../../news/domain/entities/news_article.dart';
import '../../../core/localization/app_localizations.dart';

part 'manifestos_page.dart';
part 'polls_page.dart';

TextStyle _sans(
  double size, {
  required Color color,
  FontWeight weight = FontWeight.w500,
}) => GoogleFonts.inter(
  color: color,
  fontSize: size,
  fontWeight: weight,
  height: 1.4,
);

/// The colours the data gives parties and alliances, by name. The page on
/// screen sets them from its file before it draws.
Map<String, int> _partyColors = const {};

/// The colour readers know a party or alliance by: the data's, else one made
/// from its name.
Color _partyColor(String name) => switch (_partyColors[name]) {
  final int argb => Color(argb),
  _ => partyFallbackColor(name),
};

/// The parties' logos, which the state's past results already carry.
Future<Map<String, String>> _partyLogos(String? url) async {
  if (url == null) return const {};
  try {
    final results = await ElectionResult.load(url);
    return {
      for (final r in results.reversed)
        for (final p in r.parties)
          if (p.logoUrl case final logo?) ...{
            p.abbreviation: logo,
            p.name: logo,
          },
    };
  } catch (_) {
    // The pages read as well with initials.
    return const {};
  }
}

String pollRange(PollSeats s) =>
    s.low == s.high ? '${s.low}' : '${s.low}–${s.high}';

/// Largest first, with "Others" always at the foot.
List<PollSeats> rankedFigures(Poll poll) => [...poll.figures]
  ..sort((a, b) {
    if ((a.party == 'Others') != (b.party == 'Others')) {
      return a.party == 'Others' ? 1 : -1;
    }
    return (b.low + b.high).compareTo(a.low + a.high);
  });

/// A party's logo, or its name's first letters on its colour for an alliance
/// or a party without one.
class _PartyMark extends StatelessWidget {
  final String party;
  final Map<String, String> logos;
  final double size;

  /// The parties an alliance is marked by, from the data.
  final Map<String, List<String>> alliances;

  const _PartyMark(
    this.party,
    this.logos,
    this.size, {
    this.alliances = const {},
  });

  @override
  Widget build(BuildContext context) {
    final color = _partyColor(party);
    final initials = ColoredBox(
      color: color,
      child: Center(
        child: Text(
          party.length <= 4
              ? party
              : party.contains('+')
              ? party.split(' ').first
              : party
                    .split(' ')
                    .where((w) => w.isNotEmpty)
                    .take(3)
                    .map((w) => w[0].toUpperCase())
                    .join(),
          textScaler: TextScaler.noScaling,
          style: _sans(
            size * 0.28,
            color: onBrandColor(color),
            weight: FontWeight.w800,
          ),
        ),
      ),
    );
    // An alliance is marked by its main parties' logos.
    final members = alliances[party] ?? [party];
    final found = [for (final m in members) ?logos[m]];
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(size * 0.25),
      ),
      child: party == 'Others'
          ? ColoredBox(
              color: color,
              child: Icon(
                Icons.more_horiz_rounded,
                size: size * 0.6,
                color: onBrandColor(color),
              ),
            )
          : found.isEmpty
          ? initials
          : Padding(
              padding: EdgeInsets.all(size * 0.04),
              child: Row(
                children: [
                  for (final logo in found)
                    Expanded(
                      child: CachedNetworkImage(
                        imageUrl: logo,
                        height: size,
                        errorWidget: (_, _, _) => found.length == 1
                            ? initials
                            : const SizedBox.shrink(),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

/// The provider's own logo where the data has one, else its initials.
class _ProviderLogo extends StatelessWidget {
  final String agency;

  final double size;

  /// The logo's address, from the data.
  final String? url;

  const _ProviderLogo(this.agency, {this.size = 46, this.url});

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    final words = agency.split(RegExp('[^A-Za-z]+'))
      ..removeWhere((w) => w.isEmpty);
    const grounds = [
      Color(0xFF1F5BD8),
      Color(0xFF0E7C86),
      Color(0xFF6B3FC9),
      Color(0xFFB4531F),
    ];
    final initials = ColoredBox(
      color: grounds[agency.length % grounds.length],
      child: Center(
        child: Text(
          words.take(2).map((w) => w[0].toUpperCase()).join(),
          textScaler: TextScaler.noScaling,
          style: _sans(
            size * 0.36,
            color: Colors.white,
            weight: FontWeight.w800,
          ),
        ),
      ),
    );
    // The data's logo, then initials.
    final shipped = initials;
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        // Logos are drawn for a white page, in either theme.
        color: url == null ? c.surface2 : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.border),
      ),
      child: url == null
          ? shipped
          : CachedNetworkImage(
              imageUrl: url!,
              fit: BoxFit.cover,
              placeholder: (_, _) => shipped,
              errorWidget: (_, _, _) => shipped,
            ),
    );
  }
}

Widget _link(
  BuildContext context,
  AppColorScheme c,
  String label,
  String url,
  String source,
) => TextButton(
  onPressed: () => openArticleUrl(context, url: url, source: source, colors: c),
  style: TextButton.styleFrom(
    padding: EdgeInsets.zero,
    alignment: Alignment.centerLeft,
  ),
  child: Text(
    '$label →',
    style: _sans(13, color: c.accent, weight: FontWeight.w700),
  ),
);
