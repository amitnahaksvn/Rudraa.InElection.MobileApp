import 'package:flutter/material.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/party_colors.dart';
import '../../data/manifesto_repository.dart';
import '../../domain/entities/manifesto.dart';
import '../widgets/promise_status_style.dart';

class ManifestoDetailPage extends StatefulWidget {
  final Manifesto manifesto;
  const ManifestoDetailPage({super.key, required this.manifesto});

  @override
  State<ManifestoDetailPage> createState() => _ManifestoDetailPageState();
}

class _ManifestoDetailPageState extends State<ManifestoDetailPage> {
  final _repo = ManifestoRepository(ApiClient());
  late List<ManifestoQuestion> _questions;

  @override
  void initState() {
    super.initState();
    _questions = [...widget.manifesto.questions];
  }

  Future<void> _askQuestion() async {
    final colors = AppColorScheme.light;
    final text = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => const _AskQuestionSheet(),
    );
    if (text == null || text.trim().isEmpty) return;

    // Optimistically show it, then persist.
    setState(() {
      _questions = [
        ManifestoQuestion(id: -1, question: text.trim(), askedBy: 'You', upvotes: 0),
        ..._questions,
      ];
    });
    try {
      await _repo.submitQuestion(widget.manifesto.id, text.trim(), askedBy: 'You');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.t('manifesto.questionSent'))),
        );
      }
    } catch (_) {
      // Leave the optimistic entry; it just isn't persisted server-side.
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColorScheme.light;
    final l = context.l10n;
    final m = widget.manifesto;
    final party = partyBrandColor(m.partyColors, fallback: colors.accent);
    final promises = [...m.promises]
      ..sort((a, b) {
        if (a.highlighted != b.highlighted) return a.highlighted ? -1 : 1;
        return b.progressPercent.compareTo(a.progressPercent);
      });

    return Scaffold(
      backgroundColor: colors.bg,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: _HeaderCard(manifesto: m, party: party, colors: colors),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Text(l.t('manifesto.promises').toUpperCase(),
                  style: AppTypography.monoLabel(colors.inkFaint, size: 11)),
            ),
          ),
          SliverList.separated(
            itemCount: promises.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, i) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _PromiseCard(promise: promises[i], party: party, colors: colors),
            ),
          ),
          SliverToBoxAdapter(
            child: _QuestionsSection(
              questions: _questions,
              colors: colors,
              party: party,
              onAsk: _askQuestion,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderCard extends StatelessWidget {
  final Manifesto manifesto;
  final Color party;
  final AppColorScheme colors;

  const _HeaderCard({required this.manifesto, required this.party, required this.colors});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final topInset = MediaQuery.of(context).padding.top;
    final abbr = manifesto.partyAbbreviation ?? manifesto.partyCode;
    final progress = manifesto.overallProgress;

    return Container(
      padding: EdgeInsets.fromLTRB(16, topInset + 8, 16, 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [party.withValues(alpha: 0.16), colors.bg],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: () => Navigator.of(context).pop(),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: colors.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: colors.border),
                  ),
                  child: Icon(Icons.arrow_back_ios_new, size: 14, color: colors.ink),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: colors.border),
                ),
                child: Text(
                  manifesto.stateName != null
                      ? '${manifesto.stateName} · ${manifesto.electionYear}'
                      : 'National · ${manifesto.electionYear}',
                  style: AppTypography.mono(colors.inkSoft, size: 11),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: party,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(abbr,
                    style: AppTypography.headline(onBrandColor(party), size: 20)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(manifesto.partyName,
                        style: AppTypography.headline(colors.ink, size: 18)),
                    const SizedBox(height: 2),
                    Text(manifesto.title, style: AppTypography.caption(colors.inkSoft)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Text(l.t('manifesto.overallProgress'),
                  style: AppTypography.bodyMed(colors.ink, size: 14)),
              const Spacer(),
              Text('$progress%', style: AppTypography.headline(party, size: 20)),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: progress / 100,
              minHeight: 9,
              backgroundColor: colors.surface2,
              valueColor: AlwaysStoppedAnimation(party),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _CountPill(PromiseStatus.completed, manifesto.completed, colors),
              _CountPill(PromiseStatus.inProgress, manifesto.inProgress, colors),
              _CountPill(
                PromiseStatus.notStarted,
                manifesto.promises.where((p) => p.status == PromiseStatus.notStarted).length,
                colors,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CountPill extends StatelessWidget {
  final PromiseStatus status;
  final int count;
  final AppColorScheme colors;
  const _CountPill(this.status, this.count, this.colors);

  @override
  Widget build(BuildContext context) {
    final c = kStatusColor(status, colors);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(kStatusIcon(status), size: 14, color: c),
          const SizedBox(width: 6),
          Text('$count ${context.l10n.t(status.l10nKey)}',
              style: AppTypography.bodyMed(c, size: 12)),
        ],
      ),
    );
  }
}

class _PromiseCard extends StatelessWidget {
  final Promise promise;
  final Color party;
  final AppColorScheme colors;

  const _PromiseCard({required this.promise, required this.party, required this.colors});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = kStatusColor(promise.status, colors);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: promise.highlighted ? party.withValues(alpha: 0.4) : colors.border,
          width: promise.highlighted ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.surface2,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(promise.category,
                    style: AppTypography.mono(colors.inkSoft, size: 10)),
              ),
              if (promise.highlighted) ...[
                const SizedBox(width: 8),
                Icon(Icons.star, size: 14, color: party),
              ],
              const Spacer(),
              if (promise.targetYear != null)
                Text('${l.t('manifesto.targetYear')} ${promise.targetYear}',
                    style: AppTypography.mono(colors.inkFaint, size: 10.5)),
            ],
          ),
          const SizedBox(height: 10),
          Text(promise.title, style: AppTypography.bodyMed(colors.ink, size: 14.5)),
          if (promise.description != null && promise.description!.trim().isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(promise.description!,
                style: AppTypography.body(colors.inkSoft, size: 12.5)),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(kStatusIcon(promise.status), size: 15, color: c),
              const SizedBox(width: 6),
              Text(l.t(promise.status.l10nKey),
                  style: AppTypography.bodyMed(c, size: 12)),
              const Spacer(),
              Text('${promise.progressPercent}%',
                  style: AppTypography.mono(colors.inkSoft, size: 12)),
            ],
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: promise.progressPercent / 100,
              minHeight: 6,
              backgroundColor: colors.surface2,
              valueColor: AlwaysStoppedAnimation(c),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuestionsSection extends StatelessWidget {
  final List<ManifestoQuestion> questions;
  final AppColorScheme colors;
  final Color party;
  final VoidCallback onAsk;

  const _QuestionsSection({
    required this.questions,
    required this.colors,
    required this.party,
    required this.onAsk,
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('${l.t('manifesto.questions')} (${questions.length})',
                  style: AppTypography.headline(colors.ink, size: 17)),
              const Spacer(),
              GestureDetector(
                onTap: onAsk,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(
                    color: party,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add, size: 16, color: onBrandColor(party)),
                      const SizedBox(width: 5),
                      Text(l.t('manifesto.askQuestion'),
                          style: AppTypography.bodyMed(onBrandColor(party), size: 13)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (questions.isEmpty)
            Text('Be the first to ask this party a question.',
                style: AppTypography.body(colors.inkFaint, size: 13))
          else
            ...questions.map((q) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _QuestionCard(question: q, colors: colors, party: party),
                )),
        ],
      ),
    );
  }
}

class _QuestionCard extends StatelessWidget {
  final ManifestoQuestion question;
  final AppColorScheme colors;
  final Color party;

  const _QuestionCard({required this.question, required this.colors, required this.party});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.help_outline, size: 17, color: party),
              const SizedBox(width: 8),
              Expanded(
                child: Text(question.question,
                    style: AppTypography.bodyMed(colors.ink, size: 14)),
              ),
            ],
          ),
          if (question.upvotes > 0 || question.askedBy != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                if (question.askedBy != null)
                  Text('— ${question.askedBy}',
                      style: AppTypography.caption(colors.inkFaint)),
                const Spacer(),
                if (question.upvotes > 0) ...[
                  Icon(Icons.thumb_up_alt_outlined, size: 13, color: colors.inkFaint),
                  const SizedBox(width: 4),
                  Text('${question.upvotes}',
                      style: AppTypography.mono(colors.inkFaint, size: 11)),
                ],
              ],
            ),
          ],
          if (question.answer != null && question.answer!.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: colors.accentSoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.verified_outlined, size: 15, color: colors.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(question.answer!,
                        style: AppTypography.body(colors.ink, size: 12.5)),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AskQuestionSheet extends StatefulWidget {
  const _AskQuestionSheet();

  @override
  State<_AskQuestionSheet> createState() => _AskQuestionSheetState();
}

class _AskQuestionSheetState extends State<_AskQuestionSheet> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColorScheme.light;
    final l = context.l10n;
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l.t('manifesto.askQuestion'),
              style: AppTypography.headline(colors.ink, size: 18)),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            maxLines: 3,
            style: AppTypography.body(colors.ink, size: 15),
            cursorColor: colors.accent,
            decoration: InputDecoration(
              hintText: l.t('manifesto.yourQuestion'),
              hintStyle: AppTypography.body(colors.inkFaint, size: 15),
              filled: true,
              fillColor: colors.surface2,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: () => Navigator.of(context).pop(_controller.text),
            child: Container(
              height: 50,
              decoration: BoxDecoration(
                color: colors.accent,
                borderRadius: BorderRadius.circular(12),
              ),
              alignment: Alignment.center,
              child: Text(l.t('manifesto.submitQuestion'),
                  style: AppTypography.bodyMed(colors.onAccent, size: 15)),
            ),
          ),
        ],
      ),
    );
  }
}
