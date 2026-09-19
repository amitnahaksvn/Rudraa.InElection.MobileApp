import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/party_colors.dart';
import '../../data/repositories/party_repository.dart';
import '../../domain/entities/party.dart';
import '../bloc/party_bloc.dart';
import '../bloc/party_event.dart';
import '../bloc/party_state.dart';
import 'party_detail_page.dart';
import '../../../../core/widgets/civic_widgets.dart';

class PartyListPage extends StatelessWidget {
  const PartyListPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          PartyBloc(PartyRepository(ApiClient()))
            ..add(const PartiesLoadRequested()),
      child: const _PartyListView(),
    );
  }
}

class _PartyListView extends StatefulWidget {
  const _PartyListView();

  @override
  State<_PartyListView> createState() => _PartyListViewState();
}

class _PartyListViewState extends State<_PartyListView> {
  final _searchController = TextEditingController();
  String _query = '';
  String _recognition = 'all';
  bool _sortBySeats = false;

  @override
  void dispose() {
    _searchController.dispose();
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
      backgroundColor: colors.bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const CivicHeader(
              title: 'Political parties',
              subtitle:
                  'Explore the ideas, leadership and electoral record behind each party.',
            ),
            _SearchBar(
              controller: _searchController,
              colors: colors,
              onChanged: (v) => setState(() => _query = v),
              onClear: () {
                _searchController.clear();
                setState(() => _query = '');
                FocusScope.of(context).unfocus();
              },
            ),
            CivicFilters(
              options: const {
                'all': 'All parties',
                'national': 'National',
                'state': 'State',
              },
              selected: _recognition,
              onSelected: (v) => setState(() => _recognition = v),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => setState(() => _sortBySeats = !_sortBySeats),
                  icon: const Icon(Icons.sort, size: 18),
                  label: Text(
                    _sortBySeats ? 'Sort: Lok Sabha seats' : 'Sort: Name',
                  ),
                ),
              ),
            ),
            Expanded(
              child: BlocBuilder<PartyBloc, PartyState>(
                builder: (context, state) {
                  if (state.status == PartyStatus.loading ||
                      state.status == PartyStatus.initial) {
                    return Center(
                      child: CircularProgressIndicator(color: colors.accent),
                    );
                  }
                  if (state.status == PartyStatus.error) {
                    return _ErrorView(
                      message: state.errorMessage ?? 'Error loading parties',
                      colors: colors,
                      onRetry: () => context.read<PartyBloc>().add(
                        const PartiesLoadRequested(),
                      ),
                    );
                  }
                  final filtered = _filter(state.parties);
                  if (filtered.isEmpty) {
                    return _EmptyView(query: _query, colors: colors);
                  }
                  return RefreshIndicator(
                    onRefresh: () async {
                      final bloc = context.read<PartyBloc>();
                      bloc.add(const PartiesLoadRequested());
                      await bloc.stream.firstWhere(
                        (s) =>
                            s.status == PartyStatus.loaded ||
                            s.status == PartyStatus.error,
                      );
                    },
                    child: _PartyGrid(parties: filtered, colors: colors),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchBar extends StatelessWidget {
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
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          children: [
            Icon(Icons.search, size: 20, color: colors.inkFaint),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: controller,
                onChanged: onChanged,
                textInputAction: TextInputAction.search,
                style: AppTypography.body(colors.ink, size: 14),
                cursorColor: colors.accent,
                decoration: InputDecoration(
                  isCollapsed: true,
                  border: InputBorder.none,
                  hintText: 'Search by name or ideology…',
                  hintStyle: AppTypography.body(colors.inkFaint, size: 14),
                ),
              ),
            ),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (context, value, _) {
                if (value.text.isEmpty) return const SizedBox.shrink();
                return GestureDetector(
                  onTap: onClear,
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: colors.inkFaint,
                    ),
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

class _PartyGrid extends StatelessWidget {
  final List<Party> parties;
  final AppColorScheme colors;

  const _PartyGrid({required this.parties, required this.colors});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
      itemCount: parties.length,
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (context, i) => _PartyCard(
        party: parties[i],
        colors: colors,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => PartyDetailPage(party: parties[i])),
        ),
      ),
    );
  }
}

class _PartyCard extends StatelessWidget {
  final Party party;
  final AppColorScheme colors;
  final VoidCallback onTap;

  const _PartyCard({
    required this.party,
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
    final subtitle = party.ideologySummary ?? party.description;

    final chips = <Widget>[
      if (ls != null)
        _StatChip(
          icon: Icons.account_balance_outlined,
          label: '$ls Lok Sabha',
          color: brand,
          colors: colors,
          emphasized: true,
        ),
      if (rs != null && rs > 0)
        _StatChip(
          icon: Icons.gavel_outlined,
          label: '$rs Rajya Sabha',
          color: brand,
          colors: colors,
        ),
      if (founded != null)
        _StatChip(
          icon: Icons.flag_outlined,
          label: 'Est. $founded',
          color: brand,
          colors: colors,
        ),
      if (recognition != null)
        _StatChip(
          icon: Icons.verified_outlined,
          label: recognition,
          color: brand,
          colors: colors,
        ),
    ];

    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Container(
            decoration: BoxDecoration(
              color: colors.surface,
              border: Border.all(color: brand.withValues(alpha: 0.22)),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(height: 4, color: brand),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _PartyAvatar(party: party, brand: brand),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  party.name,
                                  style: AppTypography.headline(
                                    colors.ink,
                                    size: 17,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  party.abbreviation ?? party.partyCode,
                                  style: AppTypography.mono(
                                    colors.inkFaint,
                                    size: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (subtitle != null && subtitle.trim().isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          subtitle,
                          style: AppTypography.body(colors.inkSoft, size: 13.5),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      if (chips.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Wrap(spacing: 8, runSpacing: 8, children: chips),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String? _shortRecognition(String? s) {
    if (s == null) return null;
    final t = s.toLowerCase();
    if (t.contains('national')) return 'National party';
    if (t.contains('unrecognised') || t.contains('unrecognized')) {
      return 'Unrecognised';
    }
    if (t.contains('state')) return 'State party';
    if (t.contains('registered')) return 'Registered';
    return null;
  }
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
    final abbr = raw.length > 4 ? raw.substring(0, 4) : raw;
    final fallback = Text(abbr, style: AppTypography.bodyMed(brand, size: 15));

    return Container(
      width: 58,
      height: 58,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: brand.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(
            color: brand.withValues(alpha: 0.18),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: party.logoImageUrl != null
          ? Padding(
              padding: const EdgeInsets.all(6),
              child: CachedNetworkImage(
                imageUrl: party.logoImageUrl!,
                fit: BoxFit.contain,
                errorWidget: (ctx, url, err) => fallback,
              ),
            )
          : fallback,
    );
  }
}

class _StatChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final AppColorScheme colors;
  final bool emphasized;

  const _StatChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.colors,
    this.emphasized = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: emphasized ? color.withValues(alpha: 0.13) : colors.surface2,
        borderRadius: BorderRadius.circular(9),
        border: emphasized
            ? Border.all(color: color.withValues(alpha: 0.28))
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: emphasized ? color : colors.inkSoft),
          const SizedBox(width: 5),
          Text(
            label,
            style: AppTypography.mono(
              emphasized ? color : colors.inkSoft,
              size: 11,
            ).copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  final String query;
  final AppColorScheme colors;

  const _EmptyView({required this.query, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search_off, size: 44, color: colors.inkFaint),
            const SizedBox(height: 12),
            Text(
              'No parties match “$query”',
              style: AppTypography.body(colors.inkSoft),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final AppColorScheme colors;
  final VoidCallback onRetry;

  const _ErrorView({
    required this.message,
    required this.colors,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, size: 48, color: colors.inkFaint),
            const SizedBox(height: 12),
            Text(
              message,
              style: AppTypography.body(colors.inkSoft),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            GestureDetector(
              onTap: onRetry,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: colors.accent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Retry',
                  style: AppTypography.bodyMed(colors.onAccent),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
