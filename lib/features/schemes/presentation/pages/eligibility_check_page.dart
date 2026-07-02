import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../data/scheme_repository.dart';
import '../../domain/entities/scheme.dart';
import '../widgets/scheme_card.dart';
import 'scheme_detail_page.dart';

class EligibilityCheckPage extends StatefulWidget {
  const EligibilityCheckPage({super.key});

  @override
  State<EligibilityCheckPage> createState() => _EligibilityCheckPageState();
}

class _EligibilityCheckPageState extends State<EligibilityCheckPage> {
  final _repo = SchemeRepository(ApiClient());
  final _client = ApiClient();
  final _age = TextEditingController();
  final _income = TextEditingController();

  String? _gender;
  String? _occupation;
  String? _stateCode;
  Map<String, String> _states = {};

  bool _loading = false;
  EligibilityResult? _result;

  static const _occupations = [
    'farmer',
    'student',
    'entrepreneur',
    'artisan',
    'street vendor',
    'salaried',
    'homemaker',
    'unemployed',
  ];

  @override
  void initState() {
    super.initState();
    _loadStates();
  }

  Future<void> _loadStates() async {
    try {
      final data = await _client.get('/api/StateGovernments') as List<dynamic>;
      final map = <String, String>{};
      for (final g in data) {
        final m = g as Map<String, dynamic>;
        final code = m['stateCode'] as String?;
        final name = m['stateName'] as String?;
        if (code != null && name != null) map[code] = name;
      }
      if (mounted) setState(() => _states = map);
    } catch (_) {}
  }

  @override
  void dispose() {
    _age.dispose();
    _income.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _loading = true);
    final answers = EligibilityAnswers(
      age: int.tryParse(_age.text.trim()),
      annualIncome: double.tryParse(_income.text.trim()),
      gender: _gender,
      occupation: _occupation,
      stateCode: _stateCode,
    );
    try {
      final result = await _repo.checkEligibility(answers);
      if (mounted) setState(() => _result = result);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Couldn't check eligibility — try again.")),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColorScheme.light;
    final l = context.l10n;

    return Scaffold(
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.bg,
        elevation: 0,
        foregroundColor: colors.ink,
        title: Text(
          _result == null ? l.t('schemes.checkEligibility') : l.t('schemes.result'),
          style: AppTypography.headline(colors.ink, size: 19),
        ),
      ),
      body: _result == null ? _buildForm(colors, l) : _buildResults(colors, l),
    );
  }

  Widget _buildForm(AppColorScheme colors, AppLocalizations l) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
      children: [
        Text(l.t('schemes.answerQuestions'),
            style: AppTypography.body(colors.inkSoft, size: 14)),
        const SizedBox(height: 18),
        _NumberField(
          label: l.t('schemes.age'),
          controller: _age,
          colors: colors,
        ),
        const SizedBox(height: 16),
        _NumberField(
          label: l.t('schemes.annualIncome'),
          controller: _income,
          colors: colors,
        ),
        const SizedBox(height: 18),
        _ChipGroup(
          label: l.t('schemes.answerGender'),
          options: {
            'male': l.t('profile.male'),
            'female': l.t('profile.female'),
          },
          selected: _gender,
          colors: colors,
          onSelected: (v) => setState(() => _gender = v),
        ),
        const SizedBox(height: 18),
        _ChipGroup(
          label: l.t('schemes.occupation'),
          options: {for (final o in _occupations) o: _cap(o)},
          selected: _occupation,
          colors: colors,
          onSelected: (v) => setState(() => _occupation = v),
        ),
        const SizedBox(height: 18),
        _StateDropdown(
          label: l.t('schemes.answerState'),
          states: _states,
          selected: _stateCode,
          colors: colors,
          onChanged: (v) => setState(() => _stateCode = v),
        ),
        const SizedBox(height: 28),
        GestureDetector(
          onTap: _loading ? null : _submit,
          child: Container(
            height: 52,
            decoration: BoxDecoration(
              color: _loading ? colors.accent.withValues(alpha: 0.5) : colors.accent,
              borderRadius: BorderRadius.circular(14),
            ),
            alignment: Alignment.center,
            child: _loading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                : Text(l.t('schemes.checkEligibility'),
                    style: AppTypography.bodyMed(colors.onAccent, size: 16)),
          ),
        ),
      ],
    );
  }

  Widget _buildResults(AppColorScheme colors, AppLocalizations l) {
    final result = _result!;
    return Column(
      children: [
        Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: colors.accentSoft,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Icon(Icons.verified, color: colors.accent, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${result.matchedCount} ${l.t('schemes.matched')}',
                        style: AppTypography.bodyMed(colors.ink, size: 16)),
                    Text(l.t('schemes.checkAgainst'),
                        style: AppTypography.caption(colors.inkSoft)),
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
            children: result.results
                .map((r) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _ResultCard(
                        result: r,
                        colors: colors,
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => SchemeDetailPage(scheme: r.scheme),
                        )),
                      ),
                    ))
                .toList(),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: GestureDetector(
              onTap: () => setState(() => _result = null),
              child: Container(
                height: 48,
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: colors.border),
                ),
                alignment: Alignment.center,
                child: Text(l.t('schemes.recheck'),
                    style: AppTypography.bodyMed(colors.ink, size: 15)),
              ),
            ),
          ),
        ),
      ],
    );
  }

  static String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

class _NumberField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final AppColorScheme colors;

  const _NumberField({
    required this.label,
    required this.controller,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label.toUpperCase(),
            style: AppTypography.monoLabel(colors.inkFaint, size: 10.5)),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: AppTypography.body(colors.ink, size: 15),
          cursorColor: colors.accent,
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: colors.surface,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: colors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: colors.accent, width: 1.6),
            ),
          ),
        ),
      ],
    );
  }
}

class _ChipGroup extends StatelessWidget {
  final String label;
  final Map<String, String> options;
  final String? selected;
  final AppColorScheme colors;
  final ValueChanged<String> onSelected;

  const _ChipGroup({
    required this.label,
    required this.options,
    required this.selected,
    required this.colors,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label.toUpperCase(),
            style: AppTypography.monoLabel(colors.inkFaint, size: 10.5)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: options.entries.map((e) {
            final active = selected == e.key;
            return GestureDetector(
              onTap: () => onSelected(e.key),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  color: active ? colors.accentSoft : colors.surface,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: active ? colors.accent : colors.border,
                    width: active ? 1.6 : 1,
                  ),
                ),
                child: Text(e.value,
                    style: AppTypography.bodyMed(
                        active ? colors.accent : colors.inkSoft, size: 13.5)),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _StateDropdown extends StatelessWidget {
  final String label;
  final Map<String, String> states;
  final String? selected;
  final AppColorScheme colors;
  final ValueChanged<String?> onChanged;

  const _StateDropdown({
    required this.label,
    required this.states,
    required this.selected,
    required this.colors,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final entries = states.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label.toUpperCase(),
            style: AppTypography.monoLabel(colors.inkFaint, size: 10.5)),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String?>(
              value: selected,
              isExpanded: true,
              hint: Text('—', style: AppTypography.body(colors.inkFaint, size: 15)),
              icon: Icon(Icons.keyboard_arrow_down, color: colors.inkFaint),
              items: [
                DropdownMenuItem(
                  value: null,
                  child: Text('—', style: AppTypography.body(colors.inkSoft, size: 15)),
                ),
                ...entries.map((e) => DropdownMenuItem(
                      value: e.key,
                      child: Text(e.value,
                          style: AppTypography.body(colors.ink, size: 15)),
                    )),
              ],
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }
}

class _ResultCard extends StatelessWidget {
  final SchemeEligibility result;
  final AppColorScheme colors;
  final VoidCallback onTap;

  const _ResultCard({
    required this.result,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final eligible = result.verdict == 'eligible';
    final verdictColor = eligible ? colors.verified : colors.disputed;
    final accent = schemeCategoryColor(result.scheme.category, colors);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
              child: Row(
                children: [
                  Icon(schemeCategoryIcon(result.scheme.category), size: 20, color: accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(result.scheme.displayName,
                        style: AppTypography.bodyMed(colors.ink, size: 14.5)),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: verdictColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(eligible ? Icons.check_circle : Icons.help_outline,
                            size: 13, color: verdictColor),
                        const SizedBox(width: 4),
                        Text(eligible ? l.t('schemes.eligible') : l.t('schemes.maybe'),
                            style: AppTypography.bodyMed(verdictColor, size: 11.5)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (result.reasons.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: result.reasons
                      .take(4)
                      .map((r) => Text('• $r',
                          style: AppTypography.caption(colors.inkSoft)))
                      .toList(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
