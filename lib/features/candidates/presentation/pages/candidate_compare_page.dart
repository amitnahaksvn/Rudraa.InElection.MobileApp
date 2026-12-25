import 'dart:async';

import 'package:flutter/material.dart';
import 'package:in_election/core/theme/script_fonts.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/party_colors.dart';
import '../../../../core/utils/inr_format.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../../../core/widgets/detail_widgets.dart';
import '../../data/repositories/candidate_repository.dart';
import '../../domain/entities/candidate_detail.dart';
import '../../domain/entities/candidate_summary.dart';

/// Side-by-side comparison of two election candidates using their official
/// contest results and affidavit declarations (education, finances, criminal
/// record). Never treats missing affidavit fields as zero.
class CandidateComparePage extends StatefulWidget {
  final CandidateDetail first;
  final CandidateDetail? initialSecond;
  final CandidateRepository? repository;

  const CandidateComparePage({
    super.key,
    required this.first,
    this.initialSecond,
    this.repository,
  });

  @override
  State<CandidateComparePage> createState() => _CandidateComparePageState();
}

class _CandidateComparePageState extends State<CandidateComparePage> {
  late final CandidateRepository _repo =
      widget.repository ?? CandidateRepository(const ApiClient());

  CandidateDetail? _second;
  bool _loadingSecond = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _second = widget.initialSecond;
  }

  Future<void> _pickSecond() async {
    final chosen = await showModalBottomSheet<CandidateSummary>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: civicColors(context).surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _CandidatePickerSheet(
        first: widget.first,
        repository: _repo,
      ),
    );
    if (chosen == null || !mounted) return;
    setState(() {
      _loadingSecond = true;
      _loadError = null;
    });
    try {
      final detail = await _repo.getCandidate(chosen.id);
      if (!mounted) return;
      setState(() {
        _second = detail;
        _loadingSecond = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingSecond = false;
        _loadError = tr('Candidate could not load');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    final accent = partyBrandColor(
      widget.first.partyColors,
      fallback: partyFallbackColor(widget.first.partyCode ?? 'IND'),
    );
    return DetailScaffold(
      title: tr('Compare candidates'),
      colors: c,
      accent: accent,
      body: CivicViewport(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            _HeaderPair(
              first: widget.first,
              second: _second,
              loadingSecond: _loadingSecond,
              colors: c,
              onPickSecond: _pickSecond,
            ),
            if (_loadError != null) ...[
              const SizedBox(height: 12),
              Text(
                _loadError!,
                style: AppTypography.body(c.falseColor, size: 13),
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: 18),
            if (_second == null)
              _EmptyComparePrompt(
                first: widget.first,
                colors: c,
                onPick: _pickSecond,
              )
            else
              _ComparisonTable(
                first: widget.first,
                second: _second!,
                colors: c,
              ),
          ],
        ),
      ),
    );
  }
}

class _HeaderPair extends StatelessWidget {
  final CandidateDetail first;
  final CandidateDetail? second;
  final bool loadingSecond;
  final AppColorScheme colors;
  final VoidCallback onPickSecond;

  const _HeaderPair({
    required this.first,
    required this.second,
    required this.loadingSecond,
    required this.colors,
    required this.onPickSecond,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _CandidateMiniCard(candidate: first, colors: colors)),
        const SizedBox(width: 10),
        Expanded(
          child: loadingSecond
              ? Container(
                  height: 126,
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: colors.border),
                  ),
                  child: Center(
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colors.accent,
                    ),
                  ),
                )
              : second != null
              ? _CandidateMiniCard(
                  candidate: second!,
                  colors: colors,
                  onChange: onPickSecond,
                )
              : InkWell(
                  onTap: onPickSecond,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    height: 126,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: colors.accent.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.person_add_alt_1_rounded,
                          color: colors.accent,
                          size: 26,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          tr('Select candidate'),
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(
                            color: colors.accent,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

class _CandidateMiniCard extends StatelessWidget {
  final CandidateDetail candidate;
  final AppColorScheme colors;
  final VoidCallback? onChange;

  const _CandidateMiniCard({
    required this.candidate,
    required this.colors,
    this.onChange,
  });

  @override
  Widget build(BuildContext context) {
    final accent = partyBrandColor(
      candidate.partyColors,
      fallback: partyFallbackColor(candidate.partyCode ?? 'IND'),
    );
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  candidate.partyCode ?? candidate.partyLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                    color: accent,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (onChange != null)
                InkWell(
                  onTap: onChange,
                  child: Text(
                    tr('Change'),
                    style: GoogleFonts.inter(
                      color: colors.accent,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            candidate.personName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              color: colors.ink,
              fontSize: 14.5,
              fontWeight: FontWeight.w700,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${candidate.constituencyName} · ${candidate.electionYear}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.inter(
              color: colors.inkSoft,
              fontSize: 11.5,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyComparePrompt extends StatelessWidget {
  final CandidateDetail first;
  final AppColorScheme colors;
  final VoidCallback onPick;

  const _EmptyComparePrompt({
    required this.first,
    required this.colors,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        children: [
          Icon(Icons.compare_arrows_rounded, size: 32, color: colors.accent),
          const SizedBox(height: 10),
          Text(
            tr('Pick a second candidate to compare'),
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              color: colors.ink,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            tr(
              'Compare declared assets, liabilities, criminal cases, education, and election outcomes side by side.',
            ),
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              color: colors.inkSoft,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onPick,
            icon: const Icon(Icons.search_rounded, size: 18),
            label: Text(tr('Choose candidate')),
          ),
        ],
      ),
    );
  }
}

class _ComparisonTable extends StatelessWidget {
  final CandidateDetail first;
  final CandidateDetail second;
  final AppColorScheme colors;

  const _ComparisonTable({
    required this.first,
    required this.second,
    required this.colors,
  });

  static String _countOrUnknown(int? count) =>
      count == null ? tr('Not recorded') : '$count';

  static String _votesLabel(CandidateDetail c) {
    if (c.votesReceived == null) return tr('Not recorded');
    final share = c.voteSharePercent != null
        ? ' (${c.voteSharePercent!.toStringAsFixed(1)}%)'
        : '';
    return '${inrGroup(c.votesReceived)}$share';
  }

  @override
  Widget build(BuildContext context) {
    final rows = <(String, String, String)>[
      (tr('Party'), first.partyLabel, second.partyLabel),
      (
        tr('Constituency'),
        first.constituencyName,
        second.constituencyName,
      ),
      (
        tr('Election'),
        '${first.electionName} (${first.electionYear})',
        '${second.electionName} (${second.electionYear})',
      ),
      (tr('Outcome'), first.result, second.result),
      (tr('Votes'), _votesLabel(first), _votesLabel(second)),
      (
        tr('Margin'),
        first.marginVotes == null
            ? tr('Not recorded')
            : inrGroup(first.marginVotes),
        second.marginVotes == null
            ? tr('Not recorded')
            : inrGroup(second.marginVotes),
      ),
      (
        tr('Age'),
        first.ageAtNomination == null
            ? tr('Not recorded')
            : '${first.ageAtNomination}',
        second.ageAtNomination == null
            ? tr('Not recorded')
            : '${second.ageAtNomination}',
      ),
      (
        tr('Education'),
        first.highestEducation?.trim().isNotEmpty == true
            ? first.highestEducation!
            : tr('Not recorded'),
        second.highestEducation?.trim().isNotEmpty == true
            ? second.highestEducation!
            : tr('Not recorded'),
      ),
      (
        tr('Declared assets'),
        first.totalAssets == null
            ? tr('Not recorded')
            : inrCompact(first.totalAssets),
        second.totalAssets == null
            ? tr('Not recorded')
            : inrCompact(second.totalAssets),
      ),
      (
        tr('Liabilities'),
        first.totalLiabilities == null
            ? tr('Not recorded')
            : inrCompact(first.totalLiabilities),
        second.totalLiabilities == null
            ? tr('Not recorded')
            : inrCompact(second.totalLiabilities),
      ),
      (
        tr('Net worth'),
        first.netWorth == null
            ? tr('Not recorded')
            : inrCompact(first.netWorth),
        second.netWorth == null
            ? tr('Not recorded')
            : inrCompact(second.netWorth),
      ),
      (
        tr('Criminal cases'),
        _countOrUnknown(first.criminalCaseCount),
        _countOrUnknown(second.criminalCaseCount),
      ),
      (
        tr('Serious criminal cases'),
        _countOrUnknown(first.seriousCriminalCaseCount),
        _countOrUnknown(second.seriousCriminalCaseCount),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                _CompareRow(
                  label: rows[i].$1,
                  left: rows[i].$2,
                  right: rows[i].$3,
                  colors: colors,
                ),
                if (i < rows.length - 1)
                  Divider(height: 1, thickness: 1, color: colors.border),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          tr(
            'Figures reflect official election affidavits where recorded. "Not recorded" means no declaration record is stored, not zero.',
          ),
          style: GoogleFonts.inter(
            color: colors.inkFaint,
            fontSize: 11.5,
            height: 1.4,
          ),
        ),
      ],
    );
  }
}

class _CompareRow extends StatelessWidget {
  final String label;
  final String left;
  final String right;
  final AppColorScheme colors;

  const _CompareRow({
    required this.label,
    required this.left,
    required this.right,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.inter(
              color: colors.inkFaint,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 5),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  left,
                  style: GoogleFonts.inter(
                    color: colors.ink,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    height: 1.3,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  right,
                  style: GoogleFonts.inter(
                    color: colors.ink,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CandidatePickerSheet extends StatefulWidget {
  final CandidateDetail first;
  final CandidateRepository repository;

  const _CandidatePickerSheet({
    required this.first,
    required this.repository,
  });

  @override
  State<_CandidatePickerSheet> createState() => _CandidatePickerSheetState();
}

class _CandidatePickerSheetState extends State<_CandidatePickerSheet> {
  final _controller = TextEditingController();
  Timer? _debounce;
  int _requestId = 0;
  bool _loading = true;
  String? _error;
  List<CandidateSummary> _results = const [];

  @override
  void initState() {
    super.initState();
    // Start with opponents in the same constituency & election so the most
    // relevant comparison is one tap away.
    _load(sameConstituency: true);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load({String? search, bool sameConstituency = false}) async {
    final id = ++_requestId;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await widget.repository.getCandidates(
        electionId: sameConstituency && widget.first.electionId > 0
            ? widget.first.electionId
            : null,
        constituencyId: sameConstituency && widget.first.constituencyId > 0
            ? widget.first.constituencyId
            : null,
        search: search,
        limit: 30,
      );
      if (!mounted || id != _requestId) return;
      setState(() {
        _results = list.where((c) => c.id != widget.first.id).toList();
        _loading = false;
      });
    } catch (_) {
      if (!mounted || id != _requestId) return;
      setState(() {
        _loading = false;
        _error = tr('Could not load candidates. Check your connection.');
      });
    }
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 280), () {
      final q = value.trim();
      if (q.isEmpty) {
        _load(sameConstituency: true);
      } else {
        _load(search: q);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      builder: (context, scrollController) => SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('Choose candidate'),
                    style: GoogleFonts.lora(
                      color: c.ink,
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _controller,
                    onChanged: _onSearchChanged,
                    decoration: InputDecoration(
                      hintText: tr('Search candidate or constituency'),
                      prefixIcon: const Icon(Icons.search_rounded),
                      filled: true,
                      fillColor: c.surface2,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: c.accent,
                      ),
                    )
                  : _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style: AppTypography.body(c.inkSoft),
                        ),
                      ),
                    )
                  : _results.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          tr('No other candidates found. Try searching by name.'),
                          textAlign: TextAlign.center,
                          style: AppTypography.body(c.inkSoft),
                        ),
                      ),
                    )
                  : ListView.separated(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                      itemCount: _results.length,
                      separatorBuilder: (_, _) =>
                          Divider(height: 1, color: c.border),
                      itemBuilder: (context, index) {
                        final item = _results[index];
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 4,
                          ),
                          title: Text(
                            item.personName,
                            style: GoogleFonts.inter(
                              color: c.ink,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            '${item.partyCode ?? item.partyLabel} · ${item.constituencyName} (${item.electionYear})',
                            style: GoogleFonts.inter(
                              color: c.inkSoft,
                              fontSize: 12.5,
                            ),
                          ),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: c.inkFaint,
                          ),
                          onTap: () => Navigator.of(context).pop(item),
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
