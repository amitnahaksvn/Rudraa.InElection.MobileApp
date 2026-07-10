import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/party_colors.dart';
import '../../../../core/utils/inr_format.dart';
import '../../../../core/widgets/detail_widgets.dart';
import '../../data/repositories/candidate_repository.dart';
import '../../domain/entities/candidate_detail.dart';

/// Full profile of one candidature: identity, contest result and all the
/// affidavit-derived data (criminal record, finances, income, education,
/// expenses, contacts). Reached from a person's electoral history.
class CandidateDetailPage extends StatefulWidget {
  final int candidateId;

  // Optional preview values so the header renders instantly while loading.
  final String? previewName;
  final String? previewPhotoUrl;
  final String? previewPartyColors;
  final String? previewPartyCode;

  const CandidateDetailPage({
    super.key,
    required this.candidateId,
    this.previewName,
    this.previewPhotoUrl,
    this.previewPartyColors,
    this.previewPartyCode,
  });

  @override
  State<CandidateDetailPage> createState() => _CandidateDetailPageState();
}

class _CandidateDetailPageState extends State<CandidateDetailPage> {
  final _repo = CandidateRepository(ApiClient());
  late Future<CandidateDetail> _future;

  @override
  void initState() {
    super.initState();
    _future = _repo.getCandidate(widget.candidateId);
  }

  Color _accent(String? colors, String? code) =>
      partyBrandColor(colors, fallback: partyFallbackColor(code ?? 'IND'));

  @override
  Widget build(BuildContext context) {
    final colors = AppColorScheme.light;
    return FutureBuilder<CandidateDetail>(
      future: _future,
      builder: (context, snap) {
        final accent = _accent(
          snap.data?.partyColors ?? widget.previewPartyColors,
          snap.data?.partyCode ?? widget.previewPartyCode,
        );
        final title = snap.data?.personName ?? widget.previewName ?? 'Candidate';

        Widget body;
        if (snap.connectionState == ConnectionState.waiting) {
          body = Center(
            child: CircularProgressIndicator(strokeWidth: 2, color: accent),
          );
        } else if (snap.hasError) {
          body = EmptyState(
            icon: Icons.person_off_outlined,
            message: "Couldn't load this candidate",
            sub: 'Please check your connection and try again.',
            colors: colors,
          );
        } else {
          body = _CandidateBody(candidate: snap.data!, accent: accent, colors: colors);
        }

        return DetailScaffold(
          title: title,
          colors: colors,
          accent: accent,
          body: body,
        );
      },
    );
  }
}

class _CandidateBody extends StatelessWidget {
  final CandidateDetail candidate;
  final Color accent;
  final AppColorScheme colors;
  const _CandidateBody({required this.candidate, required this.accent, required this.colors});

  @override
  Widget build(BuildContext context) {
    final c = candidate;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      children: [
        _Header(candidate: c, accent: accent, colors: colors),
        const SizedBox(height: 16),
        _statStrip(c),
        const SizedBox(height: 22),

        _ContestSection(candidate: c, accent: accent, colors: colors),
        const SizedBox(height: 22),

        SectionHeader('Criminal record', colors,
            trailing: c.criminalCaseCount > 0
                ? Pill('${c.criminalCaseCount} case${c.criminalCaseCount == 1 ? '' : 's'}',
                    c.seriousCriminalCaseCount > 0 ? colors.disputed : colors.info)
                : null),
        _CriminalSection(candidate: c, colors: colors),
        const SizedBox(height: 22),

        SectionHeader('Assets & liabilities', colors),
        _FinancialSection(candidate: c, accent: accent, colors: colors),
        const SizedBox(height: 22),

        if (c.incomeRecords.isNotEmpty) ...[
          SectionHeader('Income (ITR)', colors),
          _IncomeSection(candidate: c, colors: colors),
          const SizedBox(height: 22),
        ],

        if (c.education.isNotEmpty) ...[
          SectionHeader('Education', colors),
          _EducationSection(candidate: c, accent: accent, colors: colors),
          const SizedBox(height: 22),
        ],

        if (c.expenses.isNotEmpty) ...[
          SectionHeader('Election expenses', colors),
          _ExpenseSection(candidate: c, colors: colors),
          const SizedBox(height: 22),
        ],

        if (c.contacts.isNotEmpty) ...[
          SectionHeader('Contact', colors),
          _ContactSection(candidate: c, accent: accent, colors: colors),
          const SizedBox(height: 22),
        ],

        _AffidavitSection(candidate: c, accent: accent, colors: colors),
      ],
    );
  }

  Widget _statStrip(CandidateDetail c) {
    final tiles = <StatTile>[
      StatTile(
        value: inrCompact(c.totalAssets),
        label: 'Assets',
        colors: colors,
        valueColor: accent,
      ),
      StatTile(
        value: '${c.criminalCaseCount}',
        label: 'Crim. cases',
        colors: colors,
        valueColor: c.criminalCaseCount > 0 ? colors.disputed : colors.ink,
      ),
      StatTile(
        value: c.highestEducation != null ? _shortEdu(c.highestEducation!) : '—',
        label: 'Education',
        colors: colors,
      ),
      StatTile(
        value: c.ageAtNomination != null ? '${c.ageAtNomination}' : '—',
        label: 'Age',
        colors: colors,
      ),
    ];
    return StatStrip(tiles: tiles, colors: colors);
  }

  static String _shortEdu(String edu) {
    if (edu.length <= 10) return edu;
    return edu.split(' ').first;
  }
}

// ─── Header ───────────────────────────────────────────────────────────────────

class _Header extends StatelessWidget {
  final CandidateDetail candidate;
  final Color accent;
  final AppColorScheme colors;
  const _Header({required this.candidate, required this.accent, required this.colors});

  @override
  Widget build(BuildContext context) {
    final c = candidate;
    final resultColor = _resultColor(c.result, colors);
    final subtitleParts = <String>[
      c.constituencyName,
      if (c.stateName != null) c.stateName!,
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Avatar(photoUrl: c.photoImageUrl, name: c.personName, accent: accent, size: 64),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(c.personName, style: AppTypography.headline(colors.ink, size: 21)),
              if (c.aliasName != null && c.aliasName!.trim().isNotEmpty)
                Text('alias ${c.aliasName}',
                    style: AppTypography.body(colors.inkFaint, size: 12.5)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  Pill(c.partyLabel, accent),
                  Pill(c.result, resultColor,
                      icon: c.isWinner ? Icons.emoji_events_outlined : null),
                  if (c.isSittingMember) Pill('Sitting member', colors.info),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${subtitleParts.join(' · ')}\n${c.electionName}',
                style: AppTypography.body(colors.inkSoft, size: 12.5),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─── Contest & result ─────────────────────────────────────────────────────────

class _ContestSection extends StatelessWidget {
  final CandidateDetail candidate;
  final Color accent;
  final AppColorScheme colors;
  const _ContestSection({required this.candidate, required this.accent, required this.colors});

  @override
  Widget build(BuildContext context) {
    final c = candidate;
    return InfoCard(
      colors: colors,
      child: Column(
        children: [
          KeyValueRow(label: 'Constituency', value: c.constituencyName, colors: colors, dense: true),
          if (c.constituencyType != null)
            KeyValueRow(label: 'Seat type', value: c.constituencyType!, colors: colors, dense: true),
          KeyValueRow(label: 'Election', value: c.electionName, colors: colors, dense: true),
          KeyValueRow(
              label: 'Result',
              value: c.result,
              colors: colors,
              valueColor: _resultColor(c.result, colors),
              dense: true),
          if (c.votesReceived != null)
            KeyValueRow(label: 'Votes', value: inrGroup(c.votesReceived), colors: colors, dense: true),
          if (c.voteSharePercent != null)
            KeyValueRow(
                label: 'Vote share',
                value: '${c.voteSharePercent!.toStringAsFixed(2)}%',
                colors: colors,
                dense: true),
          if (c.rankPosition != null)
            KeyValueRow(label: 'Rank', value: '#${c.rankPosition}', colors: colors, dense: true),
          if (c.marginVotes != null)
            KeyValueRow(label: 'Margin', value: '${inrGroup(c.marginVotes)} votes', colors: colors, dense: true),
          if (c.occupation != null)
            KeyValueRow(label: 'Occupation', value: c.occupation!, colors: colors, dense: true),
          if (c.symbolName != null)
            KeyValueRow(label: 'Symbol', value: c.symbolName!, colors: colors, dense: true),
        ],
      ),
    );
  }
}

// ─── Criminal record ──────────────────────────────────────────────────────────

class _CriminalSection extends StatelessWidget {
  final CandidateDetail candidate;
  final AppColorScheme colors;
  const _CriminalSection({required this.candidate, required this.colors});

  @override
  Widget build(BuildContext context) {
    final cases = candidate.criminalCases;
    if (cases.isEmpty) {
      return InfoCard(
        colors: colors,
        child: Row(
          children: [
            Icon(Icons.verified_user_outlined, size: 20, color: colors.verified),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'No criminal cases declared in the affidavit.',
                style: AppTypography.bodyMed(colors.inkSoft, size: 13.5),
              ),
            ),
          ],
        ),
      );
    }
    return Column(
      children: [
        for (final k in cases)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _CriminalCaseCard(item: k, colors: colors),
          ),
      ],
    );
  }
}

class _CriminalCaseCard extends StatelessWidget {
  final CriminalCase item;
  final AppColorScheme colors;
  const _CriminalCaseCard({required this.item, required this.colors});

  @override
  Widget build(BuildContext context) {
    final serious = item.isSerious;
    final accent = serious ? colors.disputed : colors.inkSoft;
    return InfoCard(
      colors: colors,
      borderColor: serious ? colors.disputed.withValues(alpha: 0.4) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(serious ? Icons.gavel : Icons.description_outlined, size: 16, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item.description ?? item.caseNumber ?? 'Criminal case',
                  style: AppTypography.bodyMed(colors.ink, size: 13.5),
                ),
              ),
              if (serious) Pill('Serious', colors.disputed),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              Pill(item.status, colors.info),
              if (item.chargesFramed) Pill('Charges framed', colors.disputed),
              for (final ch in item.charges) Pill(ch.label, colors.inkSoft),
            ],
          ),
          if (item.courtName != null || item.firNumber != null) ...[
            const SizedBox(height: 8),
            Text(
              [
                if (item.courtName != null) item.courtName,
                if (item.firNumber != null) 'FIR ${item.firNumber}',
                if (item.policeStation != null) item.policeStation,
              ].whereType<String>().join(' · '),
              style: GoogleFonts.robotoMono(fontSize: 11, color: colors.inkFaint),
            ),
          ],
          if (item.sentenceDetails != null) ...[
            const SizedBox(height: 6),
            Text('Sentence: ${item.sentenceDetails}',
                style: AppTypography.body(colors.inkSoft, size: 12.5)),
          ],
        ],
      ),
    );
  }
}

// ─── Financials ───────────────────────────────────────────────────────────────

class _FinancialSection extends StatelessWidget {
  final CandidateDetail candidate;
  final Color accent;
  final AppColorScheme colors;
  const _FinancialSection({required this.candidate, required this.accent, required this.colors});

  @override
  Widget build(BuildContext context) {
    final f = candidate.financials;
    if (f == null) {
      return EmptyState(
        icon: Icons.account_balance_wallet_outlined,
        message: 'No financial declaration on record',
        colors: colors,
        padding: const EdgeInsets.symmetric(vertical: 28),
      );
    }
    return Column(
      children: [
        InfoCard(
          colors: colors,
          child: Column(
            children: [
              KeyValueRow(label: 'Total assets', value: inrFull(f.totalAssets), colors: colors, valueColor: accent, dense: true),
              if (f.movableAssets != null)
                KeyValueRow(label: 'Movable', value: inrFull(f.movableAssets), colors: colors, dense: true),
              if (f.immovableAssets != null)
                KeyValueRow(label: 'Immovable', value: inrFull(f.immovableAssets), colors: colors, dense: true),
              KeyValueRow(label: 'Total liabilities', value: inrFull(f.totalLiabilities), colors: colors, valueColor: colors.disputed, dense: true),
              KeyValueRow(label: 'Net worth', value: inrFull(f.netWorth), colors: colors, dense: true),
            ],
          ),
        ),
        if (f.assets.isNotEmpty) ...[
          const SizedBox(height: 10),
          _LineItemsCard(
            title: 'Assets (${f.assets.length})',
            colors: colors,
            rows: [
              for (final a in f.assets)
                _LineItem(
                  label: a.description ?? a.category ?? a.kind,
                  sub: [a.owner, if (a.stateName != null) a.stateName!].join(' · '),
                  amount: inrFull(a.valueInr),
                ),
            ],
          ),
        ],
        if (f.liabilities.isNotEmpty) ...[
          const SizedBox(height: 10),
          _LineItemsCard(
            title: 'Liabilities (${f.liabilities.length})',
            colors: colors,
            amountColor: colors.disputed,
            rows: [
              for (final l in f.liabilities)
                _LineItem(
                  label: l.creditorName ?? l.kind,
                  sub: l.owner,
                  amount: inrFull(l.amountInr),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _LineItem {
  final String label;
  final String sub;
  final String amount;
  const _LineItem({required this.label, required this.sub, required this.amount});
}

class _LineItemsCard extends StatelessWidget {
  final String title;
  final List<_LineItem> rows;
  final AppColorScheme colors;
  final Color? amountColor;
  const _LineItemsCard({
    required this.title,
    required this.rows,
    required this.colors,
    this.amountColor,
  });

  @override
  Widget build(BuildContext context) => InfoCard(
        colors: colors,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title.toUpperCase(), style: AppTypography.monoLabel(colors.inkFaint, size: 10)),
            const SizedBox(height: 4),
            for (var i = 0; i < rows.length; i++) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(rows[i].label, style: AppTypography.bodyMed(colors.ink, size: 13)),
                          if (rows[i].sub.trim().isNotEmpty)
                            Text(rows[i].sub,
                                style: GoogleFonts.robotoMono(fontSize: 10.5, color: colors.inkFaint)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(rows[i].amount,
                        style: AppTypography.data(amountColor ?? colors.ink, size: 12.5)),
                  ],
                ),
              ),
              if (i < rows.length - 1) Divider(height: 1, color: colors.border),
            ],
          ],
        ),
      );
}

// ─── Income ───────────────────────────────────────────────────────────────────

class _IncomeSection extends StatelessWidget {
  final CandidateDetail candidate;
  final AppColorScheme colors;
  const _IncomeSection({required this.candidate, required this.colors});

  @override
  Widget build(BuildContext context) => InfoCard(
        colors: colors,
        child: Column(
          children: [
            for (var i = 0; i < candidate.incomeRecords.length; i++) ...[
              Builder(builder: (_) {
                final r = candidate.incomeRecords[i];
                final title = [r.owner, if (r.assessmentYear != null) 'AY ${r.assessmentYear}']
                    .join(' · ');
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, style: AppTypography.bodyMed(colors.ink, size: 13)),
                            Text(
                              [
                                if (r.itrFiled) 'ITR filed' else 'ITR not filed',
                                if (r.panQuoted) 'PAN quoted',
                                if (r.incomeSource != null) r.incomeSource!,
                              ].join(' · '),
                              style: GoogleFonts.robotoMono(fontSize: 10.5, color: colors.inkFaint),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(inrFull(r.totalIncomeInr), style: AppTypography.data(colors.ink, size: 12.5)),
                    ],
                  ),
                );
              }),
              if (i < candidate.incomeRecords.length - 1)
                Divider(height: 1, color: colors.border),
            ],
          ],
        ),
      );
}

// ─── Education ────────────────────────────────────────────────────────────────

class _EducationSection extends StatelessWidget {
  final CandidateDetail candidate;
  final Color accent;
  final AppColorScheme colors;
  const _EducationSection({required this.candidate, required this.accent, required this.colors});

  @override
  Widget build(BuildContext context) => InfoCard(
        colors: colors,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < candidate.education.length; i++) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.school_outlined, size: 16, color: accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(candidate.education[i].level,
                              style: AppTypography.bodyMed(colors.ink, size: 13.5)),
                          if (candidate.education[i].details != null ||
                              candidate.education[i].institution != null)
                            Text(
                              [
                                if (candidate.education[i].details != null)
                                  candidate.education[i].details!,
                                if (candidate.education[i].institution != null)
                                  candidate.education[i].institution!,
                                if (candidate.education[i].yearCompleted != null)
                                  '${candidate.education[i].yearCompleted}',
                              ].join(' · '),
                              style: AppTypography.body(colors.inkFaint, size: 12),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (i < candidate.education.length - 1)
                Divider(height: 1, color: colors.border),
            ],
          ],
        ),
      );
}

// ─── Expenses ─────────────────────────────────────────────────────────────────

class _ExpenseSection extends StatelessWidget {
  final CandidateDetail candidate;
  final AppColorScheme colors;
  const _ExpenseSection({required this.candidate, required this.colors});

  @override
  Widget build(BuildContext context) => InfoCard(
        colors: colors,
        child: Column(
          children: [
            for (final e in candidate.expenses) ...[
              KeyValueRow(
                  label: 'Declared spend',
                  value: inrFull(e.declaredExpenseInr),
                  colors: colors,
                  dense: true),
              KeyValueRow(
                  label: 'Legal ceiling',
                  value: inrFull(e.expenseLimitInr),
                  colors: colors,
                  dense: true),
            ],
          ],
        ),
      );
}

// ─── Contacts ─────────────────────────────────────────────────────────────────

class _ContactSection extends StatelessWidget {
  final CandidateDetail candidate;
  final Color accent;
  final AppColorScheme colors;
  const _ContactSection({required this.candidate, required this.accent, required this.colors});

  @override
  Widget build(BuildContext context) => InfoCard(
        colors: colors,
        child: Column(
          children: [
            for (final ct in candidate.contacts)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Icon(_iconFor(ct.kind), size: 15, color: accent),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(ct.value, style: AppTypography.body(colors.ink, size: 13)),
                    ),
                    Text(ct.kind, style: AppTypography.monoLabel(colors.inkFaint, size: 9.5)),
                  ],
                ),
              ),
          ],
        ),
      );

  IconData _iconFor(String kind) {
    switch (kind.toLowerCase()) {
      case 'email':
        return Icons.mail_outline;
      case 'phone':
        return Icons.call_outlined;
      case 'website':
        return Icons.link;
      case 'twitter':
      case 'facebook':
      case 'instagram':
      case 'youtube':
        return Icons.public;
      default:
        return Icons.place_outlined;
    }
  }
}

// ─── Affidavit provenance ─────────────────────────────────────────────────────

class _AffidavitSection extends StatelessWidget {
  final CandidateDetail candidate;
  final Color accent;
  final AppColorScheme colors;
  const _AffidavitSection({required this.candidate, required this.accent, required this.colors});

  @override
  Widget build(BuildContext context) {
    final a = candidate.affidavit;
    final sourceUrl = a?.sourceUrl ?? candidate.sourceUrl;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader('Source & affidavit', colors),
        InfoCard(
          colors: colors,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    a?.isVerified == true ? Icons.verified_outlined : Icons.info_outline,
                    size: 16,
                    color: a?.isVerified == true ? colors.verified : colors.inkFaint,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    a?.isVerified == true ? 'Verified affidavit data' : 'Unverified / partial',
                    style: AppTypography.bodyMed(colors.ink, size: 13),
                  ),
                  const Spacer(),
                  if (a?.dataConfidence != null)
                    Pill('${a!.dataConfidence!.toStringAsFixed(0)}% conf.', colors.info),
                ],
              ),
              if (a?.sourceName != null) ...[
                const SizedBox(height: 8),
                KeyValueRow(label: 'Source', value: a!.sourceName!, colors: colors, dense: true),
              ],
              if (a?.filingDate != null)
                KeyValueRow(label: 'Filed', value: _fmtDate(a!.filingDate!), colors: colors, dense: true),
              if (sourceUrl != null && sourceUrl.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                _LinkButton(label: 'View source document', url: sourceUrl, accent: accent, colors: colors),
              ],
              if (a?.originalPdfUrl != null && a!.originalPdfUrl!.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                _LinkButton(label: 'Original affidavit (PDF)', url: a.originalPdfUrl!, accent: accent, colors: colors),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _LinkButton extends StatelessWidget {
  final String label;
  final String url;
  final Color accent;
  final AppColorScheme colors;
  const _LinkButton({required this.label, required this.url, required this.accent, required this.colors});

  Future<void> _open(BuildContext context) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not open $url')));
    }
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: () => _open(context),
        behavior: HitTestBehavior.opaque,
        child: Row(
          children: [
            Icon(Icons.open_in_new, size: 15, color: accent),
            const SizedBox(width: 8),
            Expanded(
              child: Text(label,
                  style: AppTypography.bodyMed(accent, size: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      );
}

// ─── helpers ──────────────────────────────────────────────────────────────────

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

String _fmtDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
