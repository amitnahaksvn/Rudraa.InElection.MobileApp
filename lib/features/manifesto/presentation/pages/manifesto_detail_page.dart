import 'package:flutter/material.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/party_colors.dart';
import '../../data/manifesto_repository.dart';
import '../../domain/entities/manifesto.dart';
import '../widgets/promise_status_style.dart';
import '../widgets/promise_distribution.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../../../core/widgets/source_link.dart';
import '../../../../core/utils/keyboard.dart';

class ManifestoDetailPage extends StatefulWidget {
  final Manifesto manifesto;
  final ManifestoRepository? repository;
  const ManifestoDetailPage({
    super.key,
    required this.manifesto,
    this.repository,
  });

  @override
  State<ManifestoDetailPage> createState() => _ManifestoDetailPageState();
}

class _ManifestoDetailPageState extends State<ManifestoDetailPage> {
  late final ManifestoRepository _repo;
  late List<ManifestoQuestion> _questions;
  PromiseStatus? _status;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _repo = widget.repository ?? ManifestoRepository(ApiClient());
    _questions = [...widget.manifesto.questions];
  }

  Future<void> _askQuestion() async {
    if (_sending) return;
    final text = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: civicColors(context).surface,
      builder: (_) => const _AskQuestionSheet(),
    );
    if (!mounted || text == null || text.trim().isEmpty) return;
    await _sendQuestion(text.trim());
  }

  Future<void> _sendQuestion(String text) async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      final id = await _repo.submitQuestion(
        widget.manifesto.id,
        text,
        askedBy: 'You',
      );
      if (!mounted) return;
      setState(
        () => _questions = [
          ManifestoQuestion(id: id, question: text, askedBy: 'You'),
          ..._questions,
        ],
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.t('manifesto.questionSent'))),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Question was not saved. Please try again.'),
            duration: const Duration(seconds: 10),
            action: SnackBarAction(
              label: 'Retry',
              onPressed: () => _sendQuestion(text),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = civicColors(context);
    final l = context.l10n;
    final m = widget.manifesto;
    final party = partyBrandColor(m.partyColors, fallback: colors.accent);
    final promises =
        m.promises.where((p) => _status == null || p.status == _status).toList()
          ..sort((a, b) {
            if (a.highlighted != b.highlighted) return a.highlighted ? -1 : 1;
            return b.progressPercent.compareTo(a.progressPercent);
          });

    return Scaffold(
      backgroundColor: colors.page,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: _HeaderCard(manifesto: m, party: party, colors: colors),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Text(
                l.t('manifesto.promises'),
                style: AppTypography.headline(colors.ink, size: 18),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: CivicFilters<PromiseStatus?>(
                options: {
                  null: 'All promises',
                  for (final s in PromiseStatus.values)
                    s: promiseStatusLabel(s),
                },
                selected: _status,
                onSelected: (s) => setState(() => _status = s),
              ),
            ),
          ),
          if (promises.isEmpty)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text('No promises in this status.'),
              ),
            ),
          SliverList.separated(
            itemCount: promises.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, i) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _PromiseCard(
                promise: promises[i],
                party: party,
                colors: colors,
              ),
            ),
          ),
          if (_sending)
            const SliverToBoxAdapter(child: LinearProgressIndicator()),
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
  const _HeaderCard({
    required this.manifesto,
    required this.party,
    required this.colors,
  });
  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CivicHeader(
          title: manifesto.partyName,
          subtitle:
              '${manifesto.stateName ?? 'National'} • ${manifesto.electionYear}',
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                manifesto.title,
                style: AppTypography.headline(colors.ink, size: 23),
              ),
              if (manifesto.summary != null) ...[
                const SizedBox(height: 10),
                Text(
                  manifesto.summary!,
                  style: AppTypography.body(colors.inkSoft),
                ),
              ],
              const SizedBox(height: 20),
              PromiseDistribution(promises: manifesto.promises),
              const SizedBox(height: 16),
              const CivicNote(
                'Statuses reflect the tracked records. Open each source to assess the evidence; a progress percentage is not an independent audit.',
              ),
              Wrap(
                spacing: 8,
                children: [
                  if (manifesto.documentUrl != null)
                    SourceLink(
                      source: manifesto.documentUrl!,
                      label: 'Read manifesto',
                    ),
                  if (manifesto.sourceUrl != null)
                    SourceLink(source: manifesto.sourceUrl!),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _PromiseCard extends StatelessWidget {
  final Promise promise;
  final Color party;
  final AppColorScheme colors;

  const _PromiseCard({
    required this.promise,
    required this.party,
    required this.colors,
  });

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
          color: promise.highlighted
              ? party.withValues(alpha: 0.4)
              : colors.border,
          width: promise.highlighted ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.surface2,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  promise.category,
                  style: AppTypography.mono(colors.inkSoft, size: 10),
                ),
              ),
              if (promise.highlighted) ...[
                const SizedBox(width: 8),
                Icon(Icons.star, size: 14, color: party),
              ],
              if (promise.targetYear != null)
                Text(
                  '${l.t('manifesto.targetYear')} ${promise.targetYear}',
                  style: AppTypography.mono(colors.inkFaint, size: 10.5),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            promise.title,
            style: AppTypography.bodyMed(colors.ink, size: 14.5),
          ),
          if (promise.description != null &&
              promise.description!.trim().isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              promise.description!,
              style: AppTypography.body(colors.inkSoft, size: 12.5),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(kStatusIcon(promise.status), size: 15, color: c),
              const SizedBox(width: 6),
              Text(
                l.t(promise.status.l10nKey),
                style: AppTypography.bodyMed(c, size: 12),
              ),
              const Spacer(),
              Text(
                '${promise.progressPercent}%',
                style: AppTypography.mono(colors.inkSoft, size: 12),
              ),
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
          const SizedBox(height: 8),
          if (promise.source != null && promise.source!.trim().isNotEmpty)
            SourceLink(source: promise.source!, label: 'Inspect evidence')
          else
            Text(
              'Source not recorded',
              style: AppTypography.caption(colors.inkSoft),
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
              Text(
                '${l.t('manifesto.questions')} (${questions.length})',
                style: AppTypography.headline(colors.ink, size: 17),
              ),
              const Spacer(),
              GestureDetector(
                onTap: onAsk,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: party,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add, size: 16, color: onBrandColor(party)),
                      const SizedBox(width: 5),
                      Text(
                        l.t('manifesto.askQuestion'),
                        style: AppTypography.bodyMed(
                          onBrandColor(party),
                          size: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (questions.isEmpty)
            Text(
              'Be the first to ask this party a question.',
              style: AppTypography.body(colors.inkFaint, size: 13),
            )
          else
            ...questions.map(
              (q) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _QuestionCard(question: q, colors: colors, party: party),
              ),
            ),
        ],
      ),
    );
  }
}

class _QuestionCard extends StatelessWidget {
  final ManifestoQuestion question;
  final AppColorScheme colors;
  final Color party;

  const _QuestionCard({
    required this.question,
    required this.colors,
    required this.party,
  });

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
                child: Text(
                  question.question,
                  style: AppTypography.bodyMed(colors.ink, size: 14),
                ),
              ),
            ],
          ),
          if (question.upvotes > 0 || question.askedBy != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                if (question.askedBy != null)
                  Text(
                    '— ${question.askedBy}',
                    style: AppTypography.caption(colors.inkFaint),
                  ),
                const Spacer(),
                if (question.upvotes > 0) ...[
                  Icon(
                    Icons.thumb_up_alt_outlined,
                    size: 13,
                    color: colors.inkFaint,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${question.upvotes}',
                    style: AppTypography.mono(colors.inkFaint, size: 11),
                  ),
                ],
              ],
            ),
          ],
          if (question.answer != null &&
              question.answer!.trim().isNotEmpty) ...[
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
                    child: Text(
                      question.answer!,
                      style: AppTypography.body(colors.ink, size: 12.5),
                    ),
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
    final colors = civicColors(context);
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
          Text(
            l.t('manifesto.askQuestion'),
            style: AppTypography.headline(colors.ink, size: 18),
          ),
          const SizedBox(height: 12),
          TextField(
            onTapOutside: dismissKeyboard,
            controller: _controller,
            autofocus: true,
            maxLines: 3,
            maxLength: 1000,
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
              child: Text(
                l.t('manifesto.submitQuestion'),
                style: AppTypography.bodyMed(colors.onAccent, size: 15),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
