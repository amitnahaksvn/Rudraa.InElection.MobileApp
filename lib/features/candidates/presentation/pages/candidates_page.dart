import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/party_colors.dart';
import '../../../../core/utils/inr_format.dart';
import '../../../../core/widgets/detail_widgets.dart';
import '../../data/repositories/candidate_repository.dart';
import '../../domain/entities/candidate_summary.dart';
import 'candidate_detail_page.dart';
import 'person_profile_page.dart';

/// Browse / search the full candidature dataset — every contestant with their
/// affidavit-derived record (assets, criminal cases, education). Tapping a row
/// opens the full [CandidateDetailPage]. Reached from the Explore hub.
class CandidatesPage extends StatefulWidget {
  const CandidatesPage({super.key});

  @override
  State<CandidatesPage> createState() => _CandidatesPageState();
}

class _CandidatesPageState extends State<CandidatesPage> {
  final _repo = CandidateRepository(ApiClient());
  final _searchController = TextEditingController();
  Timer? _debounce;

  List<CandidateSummary> _results = const [];
  bool _loading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load({String? search}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await _repo.getCandidates(search: search, limit: 100);
      if (mounted) setState(() => _results = r);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      _load(search: value);
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColorScheme.light;
    final accent = colors.accent;

    Widget body;
    if (_loading) {
      body = Center(child: CircularProgressIndicator(strokeWidth: 2, color: accent));
    } else if (_error != null) {
      body = EmptyState(
        icon: Icons.cloud_off_outlined,
        message: "Couldn't load candidates",
        sub: 'Please check your connection and try again.',
        colors: colors,
      );
    } else if (_results.isEmpty) {
      body = EmptyState(
        icon: Icons.person_search_outlined,
        message: _searchController.text.trim().isEmpty
            ? 'No candidate data yet'
            : 'No candidates match "${_searchController.text.trim()}"',
        sub: 'Try a candidate name or a constituency.',
        colors: colors,
      );
    } else {
      body = ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
        itemCount: _results.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, i) => CandidateListTile(candidate: _results[i], colors: colors),
      );
    }

    return DetailScaffold(
      title: 'Candidates',
      colors: colors,
      accent: accent,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: _SearchField(
              controller: _searchController,
              colors: colors,
              onChanged: _onSearchChanged,
              onClear: () {
                _searchController.clear();
                _load();
              },
            ),
          ),
          Expanded(child: body),
        ],
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final AppColorScheme colors;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  const _SearchField({
    required this.controller,
    required this.colors,
    required this.onChanged,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: AppTypography.body(colors.ink, size: 14),
      decoration: InputDecoration(
        hintText: 'Search by name or constituency',
        hintStyle: AppTypography.body(colors.inkFaint, size: 14),
        prefixIcon: Icon(Icons.search, size: 20, color: colors.inkFaint),
        suffixIcon: ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (_, value, _) => value.text.isEmpty
              ? const SizedBox.shrink()
              : IconButton(
                  icon: Icon(Icons.close, size: 18, color: colors.inkFaint),
                  onPressed: onClear,
                ),
        ),
        filled: true,
        fillColor: colors.surface,
        contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 12),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colors.accent, width: 1.4),
        ),
      ),
    );
  }
}

/// A tappable candidate row for global browse/search lists — person-first, with
/// party, contest, result and the two "MyNeta" badges (assets, criminal cases).
class CandidateListTile extends StatelessWidget {
  final CandidateSummary candidate;
  final AppColorScheme colors;
  const CandidateListTile({super.key, required this.candidate, required this.colors});

  @override
  Widget build(BuildContext context) {
    final c = candidate;
    final accent =
        partyBrandColor(c.partyColors, fallback: partyFallbackColor(c.partyCode ?? 'IND'));
    final resultColor = _resultColor(c.result, colors);
    final where = [c.constituencyName, if (c.stateName != null) c.stateName!].join(' · ');

    return InfoCard(
      colors: colors,
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => CandidateDetailPage(
          candidateId: c.id,
          previewName: c.personName,
          previewPhotoUrl: c.photoImageUrl,
          previewPartyColors: c.partyColors,
          previewPartyCode: c.partyCode,
        ),
      )),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Tapping the photo opens the person's full profile (designation,
          // bio, activity, timeline); tapping the row opens this one contest.
          // Without this the enriched profiles are only reachable for the few
          // candidates who also hold a party-leadership role.
          GestureDetector(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => PersonProfilePage(
                personId: c.personId,
                previewName: c.personName,
                previewPhotoUrl: c.photoImageUrl,
                accent: accent,
              ),
            )),
            child: Avatar(
                photoUrl: c.photoImageUrl,
                name: c.personName,
                accent: accent,
                size: 46),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.personName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodyMed(colors.ink, size: 14.5)),
                const SizedBox(height: 2),
                Text('${c.partyLabel} · ${c.electionYear}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.robotoMono(fontSize: 11, color: accent)),
                Text(where,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.robotoMono(fontSize: 10.5, color: colors.inkFaint)),
                const SizedBox(height: 7),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    Pill(c.result, resultColor,
                        icon: c.isWinner ? Icons.emoji_events_outlined : null),
                    if (c.totalAssets != null) Pill(inrCompact(c.totalAssets), colors.inkSoft),
                    if (c.criminalCaseCount > 0)
                      Pill('${c.criminalCaseCount} case${c.criminalCaseCount == 1 ? '' : 's'}',
                          colors.disputed,
                          icon: Icons.gavel),
                  ],
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, size: 16, color: colors.inkFaint),
        ],
      ),
    );
  }
}

Color _resultColor(String result, AppColorScheme colors) {
  switch (result.toLowerCase()) {
    case 'won':
      return colors.verified;
    case 'runnerup':
      return colors.info;
    case 'lost':
    case 'forfeiteddeposit':
      return colors.inkFaint;
    case 'disqualified':
      return colors.disputed;
    default:
      return colors.inkSoft;
  }
}
