import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/entities/party.dart';

class PartyDetailPage extends StatelessWidget {
  final Party party;
  const PartyDetailPage({super.key, required this.party});

  @override
  Widget build(BuildContext context) {
    final colors = AppColorScheme.light;
    final leanColor = colors.leaningColor(party.leanLabel);

    return Scaffold(
      backgroundColor: colors.bg,
      body: CustomScrollView(
        slivers: [
          _PartyAppBar(party: party, colors: colors, leanColor: leanColor),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 48),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _PositionRow(party: party, colors: colors, leanColor: leanColor),
                  if (party.ideologySummary != null) ...[
                    const SizedBox(height: 20),
                    _Section(
                      label: 'Ideology',
                      colors: colors,
                      child: Text(party.ideologySummary!,
                          style: AppTypography.body(colors.ink)),
                    ),
                  ],
                  if (party.description != null) ...[
                    const SizedBox(height: 20),
                    _Section(
                      label: 'About',
                      colors: colors,
                      child: Text(party.description!,
                          style: AppTypography.body(colors.inkSoft)),
                    ),
                  ],
                  const SizedBox(height: 20),
                  _FactGrid(party: party, colors: colors),
                  if (party.officialWebsite != null) ...[
                    const SizedBox(height: 20),
                    _WebsiteRow(url: party.officialWebsite!, colors: colors),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PartyAppBar extends StatelessWidget {
  final Party party;
  final AppColorScheme colors;
  final Color leanColor;

  const _PartyAppBar({
    required this.party,
    required this.colors,
    required this.leanColor,
  });

  @override
  Widget build(BuildContext context) {
    return SliverAppBar(
      expandedHeight: 200,
      pinned: true,
      backgroundColor: colors.surface,
      leading: GestureDetector(
        onTap: () => Navigator.of(context).pop(),
        child: Container(
          margin: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: colors.bg.withValues(alpha: 0.8),
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.arrow_back_ios_new,
              size: 16, color: colors.ink),
        ),
      ),
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          color: leanColor.withValues(alpha: 0.08),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 40),
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: leanColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: leanColor.withValues(alpha: 0.4), width: 1.5),
                ),
                alignment: Alignment.center,
                child: Text(
                  party.abbreviation ?? party.partyCode.substring(0, 2),
                  style: AppTypography.headline(leanColor, size: 22),
                ),
              ),
              const SizedBox(height: 12),
              Text(party.name,
                  style: AppTypography.headline(colors.ink, size: 18),
                  textAlign: TextAlign.center),
              if (party.slogan != null) ...[
                const SizedBox(height: 4),
                Text('"${party.slogan}"',
                    style: AppTypography.hook(colors.inkSoft)
                        .copyWith(fontSize: 13),
                    textAlign: TextAlign.center),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PositionRow extends StatelessWidget {
  final Party party;
  final AppColorScheme colors;
  final Color leanColor;

  const _PositionRow({
    required this.party,
    required this.colors,
    required this.leanColor,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        if (party.politicalPosition != null)
          _Chip(
            label: party.politicalPosition!,
            color: leanColor,
            colors: colors,
          ),
        const SizedBox(width: 8),
        if (party.recognitionStatus != null)
          _Chip(
            label: party.recognitionStatus!,
            color: colors.inkSoft,
            colors: colors,
          ),
        const SizedBox(width: 8),
        if (party.partyType != null)
          _Chip(
            label: party.partyType!,
            color: colors.inkSoft,
            colors: colors,
          ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final Color color;
  final AppColorScheme colors;

  const _Chip({required this.label, required this.color, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Text(
        label,
        style: AppTypography.caption(color).copyWith(
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String label;
  final Widget child;
  final AppColorScheme colors;

  const _Section({
    required this.label,
    required this.child,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label.toUpperCase(),
            style: AppTypography.monoLabel(colors.inkFaint, size: 11)),
        const SizedBox(height: 8),
        child,
      ],
    );
  }
}

class _FactGrid extends StatelessWidget {
  final Party party;
  final AppColorScheme colors;

  const _FactGrid({required this.party, required this.colors});

  @override
  Widget build(BuildContext context) {
    final facts = <_Fact>[
      if (party.foundedDate != null)
        _Fact('Founded', '${party.foundedDate!.year}'),
      if (party.formationPlace != null)
        _Fact('Origin', party.formationPlace!),
      if (party.electionSymbolName != null)
        _Fact('Symbol', party.electionSymbolName!),
      if (party.colors != null)
        _Fact('Colors', party.colors!),
    ];

    if (facts.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('FACTS'.toUpperCase(),
            style: AppTypography.monoLabel(colors.inkFaint, size: 11)),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          childAspectRatio: 2.8,
          children: facts
              .map((f) => _FactTile(fact: f, colors: colors))
              .toList(),
        ),
      ],
    );
  }
}

class _Fact {
  final String label;
  final String value;
  const _Fact(this.label, this.value);
}

class _FactTile extends StatelessWidget {
  final _Fact fact;
  final AppColorScheme colors;

  const _FactTile({required this.fact, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(fact.label,
              style: AppTypography.caption(colors.inkFaint).copyWith(fontSize: 10)),
          const SizedBox(height: 2),
          Text(fact.value,
              style: AppTypography.bodyMed(colors.ink, size: 13),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }
}

class _WebsiteRow extends StatelessWidget {
  final String url;
  final AppColorScheme colors;

  const _WebsiteRow({required this.url, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.accentSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.accent.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Icon(Icons.language, size: 18, color: colors.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              url,
              style: AppTypography.body(colors.accent, size: 13),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Icon(Icons.open_in_new, size: 14, color: colors.accent),
        ],
      ),
    );
  }
}
