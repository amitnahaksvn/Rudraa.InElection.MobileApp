import 'package:flutter/material.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../data/scheme_repository.dart';
import '../../domain/entities/scheme.dart';
import '../widgets/scheme_card.dart';
import 'eligibility_check_page.dart';
import 'scheme_detail_page.dart';

class SchemesPage extends StatefulWidget {
  const SchemesPage({super.key});

  @override
  State<SchemesPage> createState() => _SchemesPageState();
}

class _SchemesPageState extends State<SchemesPage> {
  final _repo = SchemeRepository(ApiClient());
  String _level = 'national';
  String? _stateFilter; // stateCode when browsing state schemes
  late Future<List<Scheme>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Scheme>> _load() => _repo.getSchemes(level: _level);

  void _setLevel(String level) {
    if (_level == level) return;
    setState(() {
      _level = level;
      _stateFilter = null;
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
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: _EligibilityCta(
                colors: colors,
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => const EligibilityCheckPage(),
                )),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
              child: _LevelToggle(level: _level, colors: colors, onChanged: _setLevel),
            ),
            Expanded(
              child: FutureBuilder<List<Scheme>>(
                future: _future,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return Center(
                        child: CircularProgressIndicator(color: colors.accent));
                  }
                  if (snap.hasError) {
                    return _Message(
                        icon: Icons.wifi_off,
                        text: "Couldn't load schemes.",
                        colors: colors);
                  }
                  final all = snap.data ?? [];
                  if (all.isEmpty) {
                    return _Message(
                        icon: Icons.inbox_outlined,
                        text: l.t('schemes.noSchemes'),
                        colors: colors);
                  }

                  // State-level: chip filter by state.
                  final states = _level == 'state'
                      ? {for (final s in all) s.stateCode: s.stateName}
                      : <String?, String?>{};
                  final visible = _stateFilter == null
                      ? all
                      : all.where((s) => s.stateCode == _stateFilter).toList();

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 28),
                    children: [
                      if (_level == 'state' && states.length > 1)
                        _StateChips(
                          states: states,
                          selected: _stateFilter,
                          colors: colors,
                          onSelected: (code) => setState(() => _stateFilter = code),
                        ),
                      ...visible.map((s) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: SchemeCard(
                              scheme: s,
                              colors: colors,
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                    builder: (_) => SchemeDetailPage(scheme: s)),
                              ),
                            ),
                          )),
                    ],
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
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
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
                Text(l.t('schemes.title'),
                    style: AppTypography.headline(colors.ink, size: 22)),
                const SizedBox(height: 2),
                Text(l.t('schemes.subtitle'),
                    style: AppTypography.caption(colors.inkSoft)),
              ],
            ),
          ),
          Icon(Icons.volunteer_activism_outlined, color: colors.accent, size: 24),
        ],
      ),
    );
  }
}

class _EligibilityCta extends StatelessWidget {
  final AppColorScheme colors;
  final VoidCallback onTap;
  const _EligibilityCta({required this.colors, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [colors.accent, AppColors.accentStrongLight],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.fact_check, color: Colors.white, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.t('schemes.checkYourEligibility'),
                      style: AppTypography.bodyMed(Colors.white, size: 16)),
                  const SizedBox(height: 2),
                  Text(l.t('schemes.answerQuestions'),
                      style: AppTypography.caption(
                          Colors.white.withValues(alpha: 0.85))),
                ],
              ),
            ),
            const Icon(Icons.arrow_forward, color: Colors.white, size: 20),
          ],
        ),
      ),
    );
  }
}

class _LevelToggle extends StatelessWidget {
  final String level;
  final AppColorScheme colors;
  final ValueChanged<String> onChanged;

  const _LevelToggle(
      {required this.level, required this.colors, required this.onChanged});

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
          _seg(l.t('schemes.national'), 'national'),
          _seg(l.t('schemes.state'), 'state'),
        ],
      ),
    );
  }

  Widget _seg(String label, String value) {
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
          ),
          alignment: Alignment.center,
          child: Text(label,
              style: AppTypography.bodyMed(
                  selected ? colors.ink : colors.inkSoft, size: 14)),
        ),
      ),
    );
  }
}

class _StateChips extends StatelessWidget {
  final Map<String?, String?> states;
  final String? selected;
  final AppColorScheme colors;
  final ValueChanged<String?> onSelected;

  const _StateChips({
    required this.states,
    required this.selected,
    required this.colors,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final entries = states.entries
        .where((e) => e.key != null && e.value != null)
        .toList()
      ..sort((a, b) => a.value!.compareTo(b.value!));

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SizedBox(
        height: 36,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            _chip(context.l10n.t('common.viewAll'), null),
            ...entries.map((e) => _chip(e.value!, e.key)),
          ],
        ),
      ),
    );
  }

  Widget _chip(String label, String? code) {
    final active = selected == code;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () => onSelected(code),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? colors.accentSoft : colors.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: active ? colors.accent : colors.border),
          ),
          child: Text(label,
              style: AppTypography.bodyMed(
                  active ? colors.accent : colors.inkSoft, size: 13)),
        ),
      ),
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
