import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/inr_format.dart';
import '../../../../core/widgets/detail_widgets.dart';
import '../../data/repositories/finance_repository.dart';
import '../../domain/entities/donor_summary.dart';
import 'donor_detail_page.dart';

/// Browse / search political donors — companies and individuals ranked by total
/// recorded contribution (donations + electoral bonds). Tapping a row opens the
/// full [DonorDetailPage]. Reached from the Explore hub.
class DonorsPage extends StatefulWidget {
  const DonorsPage({super.key});

  @override
  State<DonorsPage> createState() => _DonorsPageState();
}

class _DonorsPageState extends State<DonorsPage> {
  final _repo = FinanceRepository(ApiClient());
  final _searchController = TextEditingController();
  Timer? _debounce;

  List<DonorSummary> _results = const [];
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
      final r = await _repo.getDonors(search: search, limit: 100);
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
        message: "Couldn't load donors",
        sub: 'Please check your connection and try again.',
        colors: colors,
      );
    } else if (_results.isEmpty) {
      body = EmptyState(
        icon: Icons.search_off_outlined,
        message: _searchController.text.trim().isEmpty
            ? 'No donor data yet'
            : 'No donors match "${_searchController.text.trim()}"',
        sub: 'Try a company or individual name.',
        colors: colors,
      );
    } else {
      body = ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
        itemCount: _results.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, i) => _DonorListTile(donor: _results[i], rank: i + 1, colors: colors),
      );
    }

    return DetailScaffold(
      title: 'Political Funding',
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
        hintText: 'Search donors',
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

class _DonorListTile extends StatelessWidget {
  final DonorSummary donor;
  final int rank;
  final AppColorScheme colors;
  const _DonorListTile({required this.donor, required this.rank, required this.colors});

  @override
  Widget build(BuildContext context) {
    final d = donor;
    final accent = colors.accent;
    final sub = d.subtitle;
    return InfoCard(
      colors: colors,
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => DonorDetailPage(donorId: d.id, previewName: d.name),
      )),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 26,
            child: Text('$rank',
                textAlign: TextAlign.center,
                style: GoogleFonts.robotoMono(
                    fontSize: 13, fontWeight: FontWeight.w700, color: colors.inkFaint)),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(d.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.bodyMed(colors.ink, size: 14)),
                const SizedBox(height: 3),
                Text(
                  [
                    d.kind,
                    if (d.partiesFundedCount > 0)
                      '${d.partiesFundedCount} part${d.partiesFundedCount == 1 ? 'y' : 'ies'} funded',
                    ?sub,
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.robotoMono(fontSize: 10.5, color: colors.inkFaint),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(inrCompact(d.totalDonationsInr),
                  style: AppTypography.data(accent, size: 13.5)),
              Text('total', style: AppTypography.monoLabel(colors.inkFaint, size: 9)),
            ],
          ),
          Icon(Icons.chevron_right, size: 16, color: colors.inkFaint),
        ],
      ),
    );
  }
}
