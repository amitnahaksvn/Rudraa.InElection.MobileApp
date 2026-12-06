import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:in_election/core/theme/script_fonts.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/party_colors.dart';
import '../../data/repositories/party_repository.dart';
import '../../domain/entities/party.dart';
import '../bloc/party_bloc.dart';
import '../bloc/party_event.dart';
import '../bloc/party_state.dart';
import 'party_detail_page.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../../../core/utils/keyboard.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/equal_height_row.dart';
import '../../../../core/localization/names.dart';

class PartyListPage extends StatelessWidget {
  /// Where the parties come from; the whole party list where null.
  final PartyRepository? repository;

  /// A party's seats in past state elections, for each card to show.
  final List<({int year, int? seats})> Function(Party)? history;

  const PartyListPage({super.key, this.repository, this.history});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          PartyBloc(repository ?? PartyRepository(ApiClient()))
            ..add(const PartiesLoadRequested()),
      child: _PartyListView(history),
    );
  }
}

class _PartyListView extends StatefulWidget {
  final List<({int year, int? seats})> Function(Party)? history;

  const _PartyListView(this.history);

  @override
  State<_PartyListView> createState() => _PartyListViewState();
}

class _PartyListViewState extends State<_PartyListView> {
  final _searchController = TextEditingController();
  final _scroll = ScrollController();
  String _query = '';
  String _recognition = 'all';
  bool _sortBySeats = true;

  @override
  void dispose() {
    _searchController.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<Party> _filter(List<Party> parties) {
    final q = _query.trim().toLowerCase();
    final visible = parties.where((p) {
      if (_recognition != 'all' &&
          !(p.recognitionStatus ?? '').toLowerCase().contains(_recognition)) {
        return false;
      }
      final haystack = [
        p.name,
        p.shortName ?? '',
        p.abbreviation ?? '',
        p.partyCode,
        p.ideologySummary ?? '',
        p.politicalPosition ?? '',
      ].join(' ').toLowerCase();
      return haystack.contains(q);
    }).toList();
    visible.sort(
      (a, b) => _sortBySeats
          ? (b.lokSabhaSeatsCurrentCount ?? -1).compareTo(
              a.lokSabhaSeatsCurrentCount ?? -1,
            )
          : a.name.compareTo(b.name),
    );
    return visible;
  }

  @override
  Widget build(BuildContext context) {
    final colors = civicColors(context);

    return Scaffold(
      backgroundColor: colors.page,
      body: SafeArea(
        child: CivicViewport(
          child: BlocBuilder<PartyBloc, PartyState>(
            builder: (context, state) {
              final loaded = state.status == PartyStatus.loaded;
              final filtered = loaded ? _filter(state.parties) : <Party>[];

              Widget body;
              if (state.status == PartyStatus.loading ||
                  state.status == PartyStatus.initial) {
                body = SliverList.separated(
                  itemCount: 5,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, _) => _SkeletonCard(colors: colors),
                );
              } else if (state.status == PartyStatus.error) {
                body = SliverFillRemaining(
                  hasScrollBody: false,
                  child: _Message(
                    colors: colors,
                    icon: Icons.cloud_off_rounded,
                    title: "Couldn't load parties",
                    body: state.errorMessage ?? tr('Check your connection and try again.'),
                    actionLabel: tr('Retry'),
                    onAction: () => context.read<PartyBloc>().add(
                      const PartiesLoadRequested(),
                    ),
                  ),
                );
              } else if (filtered.isEmpty) {
                body = SliverFillRemaining(
                  hasScrollBody: false,
                  child: _Message(
                    colors: colors,
                    icon: Icons.search_off_rounded,
                    title: tr('No parties found'),
                    body: _query.trim().isEmpty
                        ? tr('Try another filter.')
                        : trf('Nothing matches “{query}”. Try a name, abbreviation or ideology.', {'query': _query.trim()}),
                  ),
                );
              } else {
                body = SliverList.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, i) => _PartyCard(
                    party: filtered[i],
                    history: widget.history?.call(filtered[i]) ?? const [],
                    colors: colors,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => PartyDetailPage(party: filtered[i]),
                      ),
                    ),
                  ),
                );
              }

              return RefreshIndicator(
                color: colors.accent,
                backgroundColor: colors.surface,
                onRefresh: () async {
                  final bloc = context.read<PartyBloc>();
                  bloc.add(const PartiesLoadRequested());
                  await bloc.stream.firstWhere(
                    (s) =>
                        s.status == PartyStatus.loaded ||
                        s.status == PartyStatus.error,
                  );
                },
                child: CustomScrollView(
                  controller: _scroll,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    // The way back and the title stay at the top while the
                    // list scrolls.
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _Pinned(
                        extent: _TitleBar.extentFor(context),
                        colors: colors,
                        scroll: _scroll,
                        child: _TitleBar(colors: colors),
                      ),
                    ),
                    SliverToBoxAdapter(child: _Header(colors: colors)),
                    // So does the search box, once the lines about the page
                    // have scrolled away above it.
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _Pinned(
                        extent: _SearchBar.extent,
                        colors: colors,
                        child: _SearchBar(
                          controller: _searchController,
                          colors: colors,
                          onChanged: (v) => setState(() => _query = v),
                          onClear: () {
                            _searchController.clear();
                            setState(() => _query = '');
                            FocusScope.of(context).unfocus();
                          },
                        ),
                      ),
                    ),
                    // And the filters, beneath it.
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _Pinned(
                        extent: _Controls.extentFor(context),
                        colors: colors,
                        child: _Controls(
                          colors: colors,
                          recognition: _recognition,
                          sortBySeats: _sortBySeats,
                          onRecognition: (v) =>
                              setState(() => _recognition = v),
                          onSort: () =>
                              setState(() => _sortBySeats = !_sortBySeats),
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                      sliver: body,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Holds a bar at the top of the list while the rest scrolls beneath it. The
/// bar is clear over the page's artwork until something scrolls under it, and
/// solid from then on.
class _Pinned extends SliverPersistentHeaderDelegate {
  final double extent;
  final AppColorScheme colors;

  /// The list's scroll position, for a bar at the very top; a bar further
  /// down turns solid when it is told content lies beneath it.
  final ScrollController? scroll;
  final Widget child;
  const _Pinned({
    required this.extent,
    required this.colors,
    this.scroll,
    required this.child,
  });

  @override
  double get minExtent => extent;
  @override
  double get maxExtent => extent;

  Widget _bar(double solid) => DecoratedBox(
    decoration: BoxDecoration(color: colors.bg.withValues(alpha: solid)),
    child: SizedBox.expand(child: child),
  );

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final scroll = this.scroll;
    if (scroll == null) {
      return TweenAnimationBuilder<double>(
        tween: Tween(end: overlapsContent ? 1 : 0),
        duration: const Duration(milliseconds: 140),
        builder: (context, solid, _) => _bar(solid),
      );
    }
    return AnimatedBuilder(
      animation: scroll,
      builder: (context, _) => _bar(
        ((scroll.hasClients ? scroll.offset : 0.0) / 24).clamp(0.0, 1.0),
      ),
    );
  }

  @override
  bool shouldRebuild(_Pinned old) =>
      old.extent != extent ||
      old.colors != colors ||
      old.scroll != scroll ||
      old.child != child;
}

/// The way back and the page's title, on one line.
class _TitleBar extends StatelessWidget {
  static const _size = 30.0;
  static const _line = 1.15;

  final AppColorScheme colors;
  const _TitleBar({required this.colors});

  /// Tall enough for the title at the reader's text size, or the button.
  static double extentFor(BuildContext context) =>
      math.max(48.0, MediaQuery.textScalerOf(context).scale(_size) * _line) +
      12;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 8, 20, 4),
    child: Row(
      children: [
        if (Navigator.of(context).canPop())
          IconButton(
            tooltip: tr('Back'),
            onPressed: () => Navigator.of(context).maybePop(),
            icon: Icon(Icons.arrow_back_ios_new, size: 18, color: colors.ink),
          )
        else
          const SizedBox(width: 12),
        Expanded(
          child: Text(
            tr('Political Parties'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.lora(
              color: colors.ink,
              fontSize: _size,
              fontWeight: FontWeight.w600,
              height: _line,
            ),
          ),
        ),
      ],
    ),
  );
}

/// What the page is: the line under the title, which scrolls away.
class _Header extends StatelessWidget {
  final AppColorScheme colors;
  const _Header({required this.colors});

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      Navigator.of(context).canPop() ? 56 : 20,
      0,
      20,
      16,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr('The ideas, people and seats behind each party.'),
          style: GoogleFonts.publicSans(
            color: colors.inkSoft,
            fontSize: 14,
            height: 1.4,
          ),
        ),
      ],
    ),
  );
}

class _SearchBar extends StatelessWidget {
  /// The box and the space beneath it.
  static const extent = 62.0;

  final TextEditingController controller;
  final AppColorScheme colors;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  const _SearchBar({
    required this.controller,
    required this.colors,
    required this.onChanged,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Container(
        height: 50,
        padding: const EdgeInsets.only(left: 14, right: 4),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          children: [
            Icon(Icons.search_rounded, size: 21, color: colors.inkSoft),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                onTapOutside: dismissKeyboard,
                controller: controller,
                onChanged: onChanged,
                textInputAction: TextInputAction.search,
                style: GoogleFonts.publicSans(color: colors.ink, fontSize: 15),
                cursorColor: colors.accent,
                decoration: InputDecoration(
                  isCollapsed: true,
                  border: InputBorder.none,
                  hintText: tr('Search by name or ideology'),
                  hintStyle: GoogleFonts.publicSans(
                    color: colors.inkFaint,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (context, value, _) {
                if (value.text.isEmpty) return const SizedBox(width: 10);
                return IconButton(
                  tooltip: tr('Clear search'),
                  onPressed: onClear,
                  icon: Icon(
                    Icons.close_rounded,
                    size: 19,
                    color: colors.inkSoft,
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Recognition filters and the sort, on one scrolling line.
class _Controls extends StatelessWidget {
  final AppColorScheme colors;
  final String recognition;
  final bool sortBySeats;
  final ValueChanged<String> onRecognition;
  final VoidCallback onSort;

  const _Controls({
    required this.colors,
    required this.recognition,
    required this.sortBySeats,
    required this.onRecognition,
    required this.onSort,
  });

  static const _options = {
    'all': 'All',
    'national': 'National',
    'state': 'State',
  };

  /// The row's height: a chip, at the reader's text size, and its margins.
  static double extentFor(BuildContext context) =>
      math.max(40.0, MediaQuery.textScalerOf(context).scale(14) * 1.5 + 8) +
      16;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      child: Row(
        children: [
          for (final e in _options.entries) ...[
            _Chip(
              colors: colors,
              label: tr(e.value),
              selected: recognition == e.key,
              onTap: () => onRecognition(e.key),
            ),
            const SizedBox(width: 8),
          ],
          Container(
            width: 1,
            height: 24,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            color: colors.border,
          ),
          const SizedBox(width: 4),
          _Chip(
            colors: colors,
            label: sortBySeats ? tr('Most seats') : 'A–Z',
            icon: Icons.swap_vert_rounded,
            selected: false,
            onTap: onSort,
            tooltip: sortBySeats
                ? tr('Sorted by Lok Sabha seats. Tap to sort by name.')
                : tr('Sorted by name. Tap to sort by Lok Sabha seats.'),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final AppColorScheme colors;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final String? tooltip;

  const _Chip({
    required this.colors,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final chip = Material(
      color: selected ? colors.accent : colors.surface,
      shape: StadiumBorder(
        side: BorderSide(color: selected ? colors.accent : colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 17, color: colors.accent),
                  const SizedBox(width: 6),
                ],
                Text(
                  label,
                  style: GoogleFonts.publicSans(
                    color: selected ? colors.onAccent : colors.ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Semantics(
      selected: selected,
      button: true,
      child: tooltip == null ? chip : Tooltip(message: tooltip, child: chip),
    );
  }
}

class _PartyCard extends StatelessWidget {
  /// Elected seats in the Lok Sabha and seats in the Rajya Sabha, against
  /// which a party's strength in each house is drawn.
  static const _lokSabhaSeats = 543;
  static const _rajyaSabhaSeats = 245;

  final Party party;
  final AppColorScheme colors;
  final VoidCallback onTap;
  final List<({int year, int? seats})> history;

  const _PartyCard({
    required this.party,
    required this.history,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final brand = partyBrandColor(
      party.colors,
      fallback: partyFallbackColor(party.partyCode),
    );
    final ls = party.lokSabhaSeatsCurrentCount;
    final rs = party.rajyaSabhaSeatsCurrentCount;
    final founded = party.foundedDate?.year;
    final recognition = _shortRecognition(party.recognitionStatus);
    final summary = party.ideologySummary ?? party.description;
    final meta = [party.abbreviation ?? party.partyCode, ?recognition];
    // Two zeros say one thing: no seats in either house.
    final noSeats = ls == 0 && rs == 0;
    final figures = [
      if (noSeats)
        _Figure(colors: colors, value: '0', label: tr('No seats in Parliament'))
      else ...[
        if (ls != null)
          _Figure(
            colors: colors,
            value: '$ls',
            label: tr('Lok Sabha'),
            share: ls / _lokSabhaSeats,
            brand: brand,
          ),
        if (rs != null)
          _Figure(
            colors: colors,
            value: '$rs',
            label: tr('Rajya Sabha'),
            share: rs / _rajyaSabhaSeats,
            brand: brand,
          ),
      ],
      if (founded != null)
        _Figure(colors: colors, value: '$founded', label: tr('Est.')),
    ];

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [brand.withValues(alpha: 0.85), colors.border, colors.border],
        ),
        boxShadow: [
          BoxShadow(
            color: brand.withValues(alpha: 0.12),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.all(1.3),
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18.7),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
              // The card is lit in the party's colour.
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(1, -1),
                        radius: 1.1,
                        colors: [
                          brand.withValues(alpha: 0.22),
                          brand.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _PartyAvatar(party: party, brand: brand),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                localName(party.name),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.publicSans(
                                  color: colors.ink,
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w700,
                                  height: 1.25,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                meta.join(' · '),
                                style: GoogleFonts.publicSans(
                                  color: colors.inkSoft,
                                  fontSize: 13,
                                ),
                              ),
                              if (party.isRulingAtCentre) ...[
                                const SizedBox(height: 6),
                                _Pill(
                                  colors: colors,
                                  text: tr('Ruling at centre'),
                                  icon: Icons.account_balance_rounded,
                                  strong: true,
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: colors.accent,
                              width: 1.4,
                            ),
                          ),
                          child: Icon(
                            Icons.arrow_forward_rounded,
                            size: 15,
                            color: colors.accent,
                          ),
                        ),
                      ],
                    ),
                    if (summary != null && summary.trim().isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        summary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.publicSans(
                          color: colors.inkSoft,
                          fontSize: 13.5,
                          height: 1.45,
                        ),
                      ),
                    ],
                    if (history.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        'Assembly seats won',
                        style: GoogleFonts.publicSans(
                          color: colors.inkSoft,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          for (final past in history)
                            Expanded(
                              child: _Figure(
                                colors: colors,
                                value: '${past.seats ?? '—'}',
                                label: '${past.year}',
                              ),
                            ),
                        ],
                      ),
                    ],
                    if (figures.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      // Its strength in each house, and its age, side by side.
                      Container(
                        decoration: BoxDecoration(
                          color: colors.surface2.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: colors.border),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        child: EqualHeightRow(
                          children: [
                                                        for (final (i, figure) in figures.indexed) ...[
                                                          if (i > 0)
                                                            VerticalDivider(
                                                              width: 21,
                                                              color: colors.border,
                                                            ),
                                                          Expanded(
                                                            // A house's seats get the room; the year
                                                            // needs less.
                                                            flex: figure.share != null || noSeats && i == 0
                                                                ? 3
                                                                : 2,
                                                            child: figure,
                                                          ),
                                                        ],
                                                      ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String? _shortRecognition(String? s) {
    if (s == null) return null;
    final t = s.toLowerCase();
    if (t.contains('national')) return tr('National party');
    if (t.contains('unrecognised') || t.contains('unrecognized')) {
      return tr('Unrecognised');
    }
    if (t.contains('state')) return tr('State party');
    if (t.contains('registered')) return tr('Registered');
    return null;
  }
}

/// One figure about a party: the number, what it counts and, for seats in a
/// house, a bar of the share of that house it holds.
class _Figure extends StatelessWidget {
  final AppColorScheme colors;
  final String value;
  final String label;
  final double? share;
  final Color? brand;
  const _Figure({
    required this.colors,
    required this.value,
    required this.label,
    this.share,
    this.brand,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Text(
        value,
        style: GoogleFonts.publicSans(
          color: colors.ink,
          fontSize: 17,
          fontWeight: FontWeight.w800,
          height: 1.15,
        ),
      ),
      const SizedBox(height: 1),
      Text(
        label,
        style: GoogleFonts.publicSans(color: colors.inkSoft, fontSize: 11.5),
      ),
      if (share != null) ...[
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: share!.clamp(0.0, 1.0),
            minHeight: 4,
            backgroundColor: colors.border,
            valueColor: AlwaysStoppedAnimation(brand ?? colors.accent),
          ),
        ),
      ],
    ],
  );
}

class _Pill extends StatelessWidget {
  final AppColorScheme colors;
  final String text;
  final IconData? icon;
  final bool strong;
  const _Pill({
    required this.colors,
    required this.text,
    this.icon,
    this.strong = false,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: strong ? colors.accentSoft : colors.surface2,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 13, color: colors.accent),
          const SizedBox(width: 5),
        ],
        Text(
          text,
          style: GoogleFonts.publicSans(
            color: strong ? colors.accent : colors.ink,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

class _PartyAvatar extends StatelessWidget {
  final Party party;
  final Color brand;

  const _PartyAvatar({required this.party, required this.brand});

  @override
  Widget build(BuildContext context) {
    // Prefer the abbreviation, then the party code, then the name — and never
    // call substring on a string that might be empty/short.
    final raw = (party.abbreviation != null && party.abbreviation!.isNotEmpty)
        ? party.abbreviation!
        : (party.partyCode.isNotEmpty ? party.partyCode : party.name);
    // Letters only ("ASP(KR)" → "ASPKR"), at most five, shrunk to fit.
    final letters = raw.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
    final clean = letters.isEmpty ? raw : letters;
    final abbr = clean.length > 5 ? clean.substring(0, 5) : clean;
    final fallback = Padding(
      padding: const EdgeInsets.all(5),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          abbr,
          style: GoogleFonts.publicSans(
            color: brand,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );

    // A ring in the party's colour around a white tile, so every logo sits on
    // the background it was drawn for.
    return Container(
      width: 56,
      height: 56,
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: brand, width: 2),
      ),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        clipBehavior: Clip.antiAlias,
        alignment: Alignment.center,
        child: party.logoImageUrl != null
            ? Padding(
                padding: const EdgeInsets.all(5),
                child: CachedNetworkImage(
                  imageUrl: party.logoImageUrl!,
                  fit: BoxFit.contain,
                  errorWidget: (ctx, url, err) => fallback,
                ),
              )
            : fallback,
      ),
    );
  }
}

/// A quiet placeholder card shown while parties load.
class _SkeletonCard extends StatelessWidget {
  final AppColorScheme colors;
  const _SkeletonCard({required this.colors});

  @override
  Widget build(BuildContext context) {
    Widget bar(double w, double h) => Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: BorderRadius.circular(6),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: colors.surface2,
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [bar(170, 14), const SizedBox(height: 8), bar(110, 11)],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          bar(double.infinity, 11),
          const SizedBox(height: 7),
          bar(220, 11),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  final AppColorScheme colors;
  final IconData icon;
  final String title;
  final String body;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _Message({
    required this.colors,
    required this.icon,
    required this.title,
    required this.body,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 24, 12, 60),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: colors.accentSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 38, color: colors.accent),
          ),
          const SizedBox(height: 20),
          Text(
            title,
            textAlign: TextAlign.center,
            style: GoogleFonts.lora(
              color: colors.ink,
              fontSize: 21,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            body,
            textAlign: TextAlign.center,
            style: GoogleFonts.publicSans(
              color: colors.inkSoft,
              fontSize: 14.5,
              height: 1.5,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 20),
            FilledButton(
              onPressed: onAction,
              style: FilledButton.styleFrom(
                backgroundColor: colors.accent,
                foregroundColor: colors.onAccent,
                minimumSize: const Size(140, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                actionLabel!,
                style: GoogleFonts.publicSans(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
