import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../data/scheme_repository.dart';
import '../../domain/entities/scheme.dart';
import 'scheme_detail_page.dart';
import '../../../../core/utils/keyboard.dart';

class EligibilityCheckPage extends StatefulWidget {
  const EligibilityCheckPage({super.key});
  @override
  State<EligibilityCheckPage> createState() => _EligibilityCheckPageState();
}

class _EligibilityCheckPageState extends State<EligibilityCheckPage> {
  final _age = TextEditingController(), _income = TextEditingController();
  final _form = GlobalKey<FormState>();
  String? _gender, _occupation, _stateCode;
  bool? _isBpl;
  Map<String, String> _states = {};
  bool _statesFailed = false, _statesLoading = true, _loading = false;
  int _step = 0;
  String _verdict = 'all';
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

  @override
  void dispose() {
    _age.dispose();
    _income.dispose();
    super.dispose();
  }

  Future<void> _loadStates() async {
    setState(() {
      _statesLoading = true;
      _statesFailed = false;
    });
    try {
      final data = await ApiClient().get('/api/States') as List;
      if (mounted) {
        setState(
          () => _states = {
            for (final s in data)
              s['stateCode'] as String: s['stateName'] as String,
          },
        );
      }
    } catch (_) {
      if (mounted) setState(() => _statesFailed = true);
    } finally {
      if (mounted) setState(() => _statesLoading = false);
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final result = await SchemeRepository(ApiClient()).checkEligibility(
        EligibilityAnswers(
          age: int.tryParse(_age.text.trim()),
          annualIncome: double.tryParse(_income.text.trim()),
          gender: _gender,
          occupation: _occupation,
          stateCode: _stateCode,
          isBpl: _isBpl,
        ),
      );
      if (mounted) {
        setState(() {
          _result = result;
          _verdict = 'all';
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not check schemes. Your answers are still here; try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = civicColors(context);
    return Scaffold(
      backgroundColor: c.page,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                CivicHeader(
                  title: _result == null
                      ? 'Find support for you'
                      : 'Your scheme matches',
                  subtitle:
                      'A preliminary check of recorded rules. The scheme authority confirms eligibility.',
                ),
                Expanded(child: _result == null ? _questions() : _results()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _questions() {
    final c = civicColors(context);
    final titles = ['About you', 'Your household', 'Work and livelihood'];
    return Form(
      key: _form,
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < 3; i++)
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(right: i == 2 ? 0 : 10),
                          child: Semantics(
                            label:
                                'Step ${i + 1} of 3: ${titles[i]}${i == _step ? ', current step' : ''}',
                            excludeSemantics: true,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  height: 4,
                                  decoration: BoxDecoration(
                                    color: i <= _step ? c.accent : c.border,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Icon(
                                  i < _step
                                      ? Icons.check_circle_rounded
                                      : [
                                          Icons.person_outline_rounded,
                                          Icons.home_outlined,
                                          Icons.work_outline_rounded,
                                        ][i],
                                  color: i <= _step ? c.accent : c.inkSoft,
                                  size: 24,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  ['About you', 'Household', 'Work'][i],
                                  style: AppTypography.bodyMed(
                                    i == _step ? c.ink : c.inkSoft,
                                    size: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(titles[_step], style: AppTypography.headline(c.ink)),
                const SizedBox(height: 8),
                Text(
                  'Every answer is optional. Missing details will be shown as “Needs checking”.',
                  style: AppTypography.body(c.inkSoft, size: 13),
                ),
                const SizedBox(height: 24),
                if (_step == 0) ...[
                  TextFormField(
                    onTapOutside: dismissKeyboard,
                    key: const ValueKey('age'),
                    controller: _age,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Age in years',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        v!.isNotEmpty &&
                            (int.tryParse(v) == null || int.parse(v) > 120)
                        ? 'Enter an age from 0 to 120.'
                        : null,
                  ),
                  const SizedBox(height: 24),
                  _choices(
                    'Gender',
                    const {
                      'male': 'Male',
                      'female': 'Female',
                      'other': 'Other',
                    },
                    _gender,
                    (v) => setState(() => _gender = _gender == v ? null : v),
                  ),
                  const SizedBox(height: 24),
                  if (_statesLoading)
                    const LinearProgressIndicator()
                  else if (_statesFailed)
                    TextButton.icon(
                      onPressed: _loadStates,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Load states again'),
                    )
                  else
                    DropdownButtonFormField<String>(
                      initialValue: _stateCode,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'State or union territory',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('Not specified'),
                        ),
                        ..._states.entries.map(
                          (e) => DropdownMenuItem(
                            value: e.key,
                            child: Text(e.value),
                          ),
                        ),
                      ],
                      onChanged: (v) => setState(() => _stateCode = v),
                    ),
                  const SizedBox(height: 12),
                  const Text(
                    'Choose your state to include its schemes. Without it, only national schemes are checked.',
                  ),
                ],
                if (_step == 1) ...[
                  TextFormField(
                    onTapOutside: dismissKeyboard,
                    key: const ValueKey('income'),
                    controller: _income,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Annual household income',
                      prefixText: '₹ ',
                      helperText: 'Total household income for one year',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) =>
                        v!.isNotEmpty &&
                            (double.tryParse(v) == null ||
                                !double.parse(v).isFinite ||
                                double.parse(v) > 9999999999)
                        ? 'Enter a valid annual income.'
                        : null,
                  ),
                  const SizedBox(height: 24),
                  _choices(
                    'Does your household have BPL status?',
                    const {'yes': 'Yes', 'no': 'No', 'unknown': 'Not sure'},
                    _isBpl == null
                        ? 'unknown'
                        : _isBpl!
                        ? 'yes'
                        : 'no',
                    (v) => setState(
                      () => _isBpl = v == 'unknown' ? null : v == 'yes',
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'BPL means Below Poverty Line. Choose “Not sure” if you cannot confirm this status.',
                  ),
                ],
                if (_step == 2) ...[
                  _choices(
                    'Your occupation',
                    {
                      for (final o in _occupations)
                        o: '${o[0].toUpperCase()}${o.substring(1)}',
                    },
                    _occupation,
                    (v) => setState(
                      () => _occupation = _occupation == v ? null : v,
                    ),
                  ),
                  const SizedBox(height: 24),
                  const CivicNote(
                    'Matches use the age, income, gender, occupation and BPL rules available in our records. Review exclusions and documents on each scheme before applying.',
                  ),
                ],
                const SizedBox(height: 24),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                if (_step > 0) ...[
                  OutlinedButton(
                    onPressed: _loading ? null : () => setState(() => _step--),
                    child: const Text('Back'),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: FilledButton(
                    onPressed: _loading
                        ? null
                        : () {
                            if (!_form.currentState!.validate()) return;
                            FocusScope.of(context).unfocus();
                            if (_step < 2) {
                              setState(() => _step++);
                            } else {
                              _submit();
                            }
                          },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Text(
                        _loading
                            ? 'Checking…'
                            : _step == 2
                            ? 'Find matching schemes'
                            : 'Continue',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _choices(
    String title,
    Map<String, String> options,
    String? selected,
    ValueChanged<String> onSelect,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: AppTypography.bodyMed(civicColors(context).ink)),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: options.entries
            .map(
              (e) => ChoiceChip(
                label: Text(e.value),
                selected: selected == e.key,
                selectedColor: civicColors(context).accentSoft,
                backgroundColor: civicColors(context).surface,
                side: BorderSide(
                  color: selected == e.key
                      ? civicColors(context).accent
                      : civicColors(context).border,
                ),
                onSelected: (_) => onSelect(e.key),
              ),
            )
            .toList(),
      ),
    ],
  );
  Widget _results() {
    final c = civicColors(context), result = _result!;
    final visible = result.results
        .where((r) => _verdict == 'all' || r.verdict == _verdict)
        .toList();
    int count(String v) => result.results.where((r) => r.verdict == v).length;
    return Column(
      children: [
        CivicFilters(
          options: {
            'all': 'All (${result.results.length})',
            'eligible': 'Potential matches (${count('eligible')})',
            'maybe': 'Needs checking (${count('maybe')})',
            'not_eligible': 'Not matched (${count('not_eligible')})',
          },
          selected: _verdict,
          onSelected: (v) => setState(() => _verdict = v),
        ),
        Expanded(
          child: visible.isEmpty
              ? const CivicMessage(
                  title: 'No schemes in this group',
                  message: 'Try another result group or edit your answers.',
                )
              : ListView(
                  padding: const EdgeInsets.all(20),
                  children: visible.map((r) {
                    final color = r.verdict == 'eligible'
                        ? c.verified
                        : r.verdict == 'not_eligible'
                        ? c.falseColor
                        : c.disputed;
                    final label = r.verdict == 'eligible'
                        ? 'Potential match'
                        : r.verdict == 'not_eligible'
                        ? 'Does not match your answers'
                        : 'Needs checking';
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Material(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(16),
                        clipBehavior: Clip.antiAlias,
                        child: ExpansionTile(
                          title: Text(
                            r.scheme.displayName,
                            style: AppTypography.bodyMed(c.ink),
                          ),
                          subtitle: Text(
                            label,
                            style: AppTypography.bodyMed(color, size: 12),
                          ),
                          childrenPadding: const EdgeInsets.fromLTRB(
                            16,
                            0,
                            16,
                            16,
                          ),
                          children: [
                            for (final reason in r.reasons)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(reason),
                                ),
                              ),
                            OutlinedButton(
                              onPressed: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      SchemeDetailPage(scheme: r.scheme),
                                ),
                              ),
                              child: const Text(
                                'View benefits and how to apply',
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          child: OutlinedButton.icon(
            onPressed: () => setState(() {
              _result = null;
              _step = 0;
            }),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit answers'),
          ),
        ),
      ],
    );
  }
}
