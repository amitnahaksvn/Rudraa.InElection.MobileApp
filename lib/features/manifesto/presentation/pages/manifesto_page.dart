import 'package:flutter/material.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/party_colors.dart';
import '../../data/manifesto_repository.dart';
import '../../domain/entities/manifesto.dart';
import '../widgets/promise_status_style.dart';
import 'manifesto_detail_page.dart';

class ManifestoPage extends StatefulWidget {
  const ManifestoPage({super.key});

  @override
  State<ManifestoPage> createState() => _ManifestoPageState();
}

class _ManifestoPageState extends State<ManifestoPage> {
  final _repo = ManifestoRepository(ApiClient());
  ManifestoLevel _level = ManifestoLevel.national;
  late Future<List<Manifesto>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Manifesto>> _load() =>
      _repo.getManifestos(level: _level == ManifestoLevel.national ? 'national' : 'state');

  void _setLevel(ManifestoLevel level) {
    if (_level == level) return;
    setState(() {
      _level = level;
      _future = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColorScheme.light;
    final l = context.l10n;

    return Scaffold(
      backgroundColor: colors.bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Header(colors: colors),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: _LevelToggle(
                level: _level,
                colors: colors,
                onChanged: _setLevel,
              ),
            ),
            Expanded(
              child: FutureBuilder<List<Manifesto>>(
                future: _future,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return Center(
                        child: CircularProgressIndicator(color: colors.accent));
                  }
                  if (snap.hasError) {
                    return _Message(
                      icon: Icons.wifi_off,
                      text: "Couldn't load manifestos.",
                      colors: colors,
                    );
                  }
                  final items = snap.data ?? [];
                  if (items.isEmpty) {
                    return _Message(
                      icon: Icons.inbox_outlined,
                      text: l.t('manifesto.noPromises'),
                      colors: colors,
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, i) =>
                        _ManifestoCard(manifesto: items[i], colors: colors),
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

class _Header extends StatelessWidget {
  final AppColorScheme colors;
  const _Header({required this.colors});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.of(context).maybePop(),
            child: Icon(Icons.arrow_back_ios_new, size: 18, color: colors.ink),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.t('manifesto.title'),
                    style: AppTypography.headline(colors.ink, size: 22)),
                const SizedBox(height: 2),
                Text(l.t('manifesto.subtitle'),
                    style: AppTypography.caption(colors.inkSoft)),
              ],
            ),
          ),
          Icon(Icons.fact_check_outlined, color: colors.accent, size: 24),
        ],
      ),
    );
  }
}

class _LevelToggle extends StatelessWidget {
  final ManifestoLevel level;
  final AppColorScheme colors;
  final ValueChanged<ManifestoLevel> onChanged;

  const _LevelToggle({
    required this.level,
    required this.colors,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.surface2,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          _seg(l.t('manifesto.national'), ManifestoLevel.national),
          _seg(l.t('manifesto.state'), ManifestoLevel.state),
        ],
      ),
    );
  }

  Widget _seg(String label, ManifestoLevel value) {
    final selected = level == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => onChanged(value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? colors.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            boxShadow: selected
                ? [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 6)]
                : null,
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: AppTypography.bodyMed(
                selected ? colors.ink : colors.inkSoft, size: 14),
          ),
        ),
      ),
    );
  }
}

class _ManifestoCard extends StatelessWidget {
  final Manifesto manifesto;
  final AppColorScheme colors;

  const _ManifestoCard({required this.manifesto, required this.colors});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final party = partyBrandColor(manifesto.partyColors, fallback: colors.accent);
    final progress = manifesto.overallProgress;
    final abbr = manifesto.partyAbbreviation ?? manifesto.partyCode;

    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ManifestoDetailPage(manifesto: manifesto),
      )),
      child: Container(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(height: 4, color: party),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: party.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(abbr,
                            style: AppTypography.bodyMed(party, size: 13)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(manifesto.partyName,
                                style: AppTypography.bodyMed(colors.ink, size: 15),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis),
                            Text(
                              manifesto.stateName != null
                                  ? '${manifesto.stateName} · ${manifesto.electionYear}'
                                  : 'National · ${manifesto.electionYear}',
                              style: AppTypography.caption(colors.inkFaint),
                            ),
                          ],
                        ),
                      ),
                      Text('$progress%',
                          style: AppTypography.headline(party, size: 20)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: progress / 100,
                      minHeight: 7,
                      backgroundColor: colors.surface2,
                      valueColor: AlwaysStoppedAnimation(party),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _Stat(
                        value: '${manifesto.total}',
                        label: l.t('manifesto.promises'),
                        colors: colors,
                      ),
                      const SizedBox(width: 18),
                      _Stat(
                        value: '${manifesto.completed}',
                        label: l.t('manifesto.status.completed'),
                        color: kStatusColor(PromiseStatus.completed, colors),
                        colors: colors,
                      ),
                      const SizedBox(width: 18),
                      _Stat(
                        value: '${manifesto.inProgress}',
                        label: l.t('manifesto.status.inProgress'),
                        color: kStatusColor(PromiseStatus.inProgress, colors),
                        colors: colors,
                      ),
                      const Spacer(),
                      Icon(Icons.chevron_right, color: colors.inkFaint, size: 20),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;
  final Color? color;
  final AppColorScheme colors;

  const _Stat({
    required this.value,
    required this.label,
    required this.colors,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value,
            style: AppTypography.bodyMed(color ?? colors.ink, size: 16)),
        Text(label, style: AppTypography.caption(colors.inkFaint).copyWith(fontSize: 11)),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String text;
  final AppColorScheme colors;

  const _Message({required this.icon, required this.text, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 44, color: colors.inkFaint),
            const SizedBox(height: 12),
            Text(text,
                textAlign: TextAlign.center,
                style: AppTypography.body(colors.inkSoft)),
          ],
        ),
      ),
    );
  }
}
