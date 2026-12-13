import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:in_election/core/theme/script_fonts.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/token_storage.dart';
import '../../../auth/presentation/pages/phone_page.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../parties/data/repositories/party_repository.dart';
import '../../../parties/domain/entities/party.dart';
import '../../domain/entities/user_profile.dart';
import '../cubit/profile_cubit.dart';
import '../../../../core/widgets/civic_widgets.dart';
import '../../../../core/utils/keyboard.dart';
import '../../../../core/widgets/app_back_button.dart';

class ProfileEditPage extends StatefulWidget {
  const ProfileEditPage({super.key, this.completingSignIn = false});

  /// Shown as the last step of signing in, to someone whose profile has no
  /// name or date of birth yet: just the personal details, with a Skip.
  final bool completingSignIn;

  @override
  State<ProfileEditPage> createState() => _ProfileEditPageState();
}

class _ProfileEditPageState extends State<ProfileEditPage> {
  late final TextEditingController _first;
  late final TextEditingController _last;
  late final TextEditingController _phone;
  late final TextEditingController _twitter;
  late final TextEditingController _facebook;
  late final TextEditingController _instagram;
  late final TextEditingController _youtube;

  late final String? _accountId;
  bool _saving = false;
  bool _validate = false;
  String? _saveError;
  String? _gender;
  DateTime? _dob;
  String? _partyCode;
  String? _partyName;

  @override
  void initState() {
    super.initState();
    _accountId = TokenStorage.accountId;
    final p = context.read<ProfileCubit>().state.profile;
    _first = TextEditingController(text: p.firstName ?? '');
    _last = TextEditingController(text: p.lastName ?? '');
    _phone = TextEditingController(
      text: TokenStorage.phoneNumber ?? p.phoneNumber ?? '',
    );
    _twitter = TextEditingController(text: p.twitter ?? '');
    _facebook = TextEditingController(text: p.facebook ?? '');
    _instagram = TextEditingController(text: p.instagram ?? '');
    _youtube = TextEditingController(text: p.youtube ?? '');
    _gender = p.gender;
    _dob = p.dateOfBirth;
    _partyCode = p.affiliationPartyCode;
    _partyName = p.affiliationPartyName;
  }

  @override
  void dispose() {
    for (final c in [
      _first,
      _last,
      _phone,
      _twitter,
      _facebook,
      _instagram,
      _youtube,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _clean(String s) => s.trim().isEmpty ? null : s.trim();

  Future<void> _save() async {
    if (_saving) return;
    if (_accountId != null &&
        TokenStorage.accountId != null &&
        _accountId != TokenStorage.accountId) {
      setState(
        () => _saveError = tr(
          'You signed in to a different account. Reopen your profile before editing.',
        ),
      );
      return;
    }
    setState(() {
      _validate = true;
      _saveError = null;
    });
    if (_clean(_first.text) == null ||
        _clean(_last.text) == null ||
        _dob == null) {
      return;
    }
    setState(() => _saving = true);
    try {
      final profile = UserProfile(
        firstName: _clean(_first.text),
        lastName: _clean(_last.text),
        phoneNumber: _clean(_phone.text),
        gender: _gender,
        dateOfBirth: _dob,
        twitter: _clean(_twitter.text),
        facebook: _clean(_facebook.text),
        instagram: _clean(_instagram.text),
        youtube: _clean(_youtube.text),
        affiliationPartyCode: _partyCode,
        affiliationPartyName: _partyName,
      );
      await context.read<ProfileCubit>().save(profile);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(context.l10n.t('profile.savedToast'))),
        );
      Navigator.of(context).pop();
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _saveError = error is ApiException && error.statusCode == 401
            ? tr(
                'Your session has expired. Sign in again to save your profile.',
              )
            : tr(
                'Could not save your profile. Your changes are still here. Please try again.',
              ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(now.year - 25, now.month, now.day),
      firstDate: DateTime(1920),
      lastDate: now,
      // Its months and weekdays in English, as every date in the app is.
      locale: const Locale('en'),
      helpText: context.l10n.t('profile.selectDob'),
    );
    if (picked != null) setState(() => _dob = picked);
  }

  Future<void> _pickParty() async {
    final colors = civicColors(context);
    final result = await showModalBottomSheet<_PartyPick>(
      context: context,
      backgroundColor: colors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => const _PartyPickerSheet(),
    );
    if (result != null) {
      setState(() {
        _partyCode = result.cleared ? null : result.code;
        _partyName = result.cleared ? null : result.name;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = civicColors(context);
    final l = context.l10n;

    return Scaffold(
      backgroundColor: colors.page,
      appBar: AppBar(
        backgroundColor: colors.page,
        elevation: 0,
        foregroundColor: colors.ink,
        automaticallyImplyLeading: false,
        leading: widget.completingSignIn ? null : appBarBack(context),
        title: Text(
          widget.completingSignIn
              ? tr('Complete your profile')
              : l.t('profile.edit'),
          style: AppTypography.headline(colors.ink, size: 19),
        ),
        actions: [
          if (widget.completingSignIn)
            TextButton(
              onPressed: _saving ? null : () => Navigator.of(context).pop(),
              child: Text(
                tr('Skip'),
                style: AppTypography.bodyMed(colors.inkSoft, size: 15),
              ),
            )
          else
            TextButton(
              onPressed: _saving ? null : _save,
              child: Text(
                l.t('common.save'),
                style: AppTypography.bodyMed(colors.accent, size: 15),
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          if (_saveError != null) ...[
            Text(_saveError!, style: TextStyle(color: colors.falseColor)),
            if (!TokenStorage.isAuthenticated)
              TextButton(
                onPressed: () async {
                  await Navigator.of(context).push<bool>(
                    MaterialPageRoute(builder: (_) => const PhonePage()),
                  );
                  if (mounted) setState(() {});
                },
                child: Text(tr('Sign in')),
              ),
            const SizedBox(height: 12),
          ],
          if (widget.completingSignIn) ...[
            Text(
              tr(
                'Tell us a little about yourself. You can change this any time in You > Edit profile.',
              ),
              style: AppTypography.body(colors.inkSoft, size: 14.5),
            ),
            const SizedBox(height: 8),
          ],
          Text(
            tr('First name, last name and date of birth are required.'),
            style: AppTypography.caption(colors.inkSoft),
          ),
          const SizedBox(height: 12),
          _SectionLabel(l.t('profile.personal'), colors),
          Row(
            children: [
              Expanded(
                child: _Field(
                  label: '${l.t('profile.firstName')} *',
                  errorText: _validate && _first.text.trim().isEmpty
                      ? tr('First name is required')
                      : null,
                  controller: _first,
                  colors: colors,
                  textCapitalization: TextCapitalization.words,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Field(
                  label: '${l.t('profile.lastName')} *',
                  errorText: _validate && _last.text.trim().isEmpty
                      ? tr('Last name is required')
                      : null,
                  controller: _last,
                  colors: colors,
                  textCapitalization: TextCapitalization.words,
                ),
              ),
            ],
          ),
          if (!widget.completingSignIn) ...[
            const SizedBox(height: 14),
            _Field(
              label: l.t('profile.phone'),
              controller: _phone,
              readOnly: true,
              colors: colors,
              keyboardType: TextInputType.phone,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Text(
            l.t('profile.gender').toUpperCase(),
            style: AppTypography.monoLabel(colors.inkFaint, size: 10.5),
          ),
          const SizedBox(height: 8),
          _GenderChips(
            value: _gender,
            colors: colors,
            onChanged: (g) => setState(() => _gender = g),
          ),
          const SizedBox(height: 14),
          _PickerTile(
            label: '${l.t('profile.dob')} *',
            value: _dob != null
                ? _formatDate(_dob!)
                : tr('Select date of birth'),
            icon: Icons.cake_outlined,
            colors: colors,
            onTap: _pickDob,
            muted: _dob == null,
          ),

          const SizedBox(height: 24),
          if (_validate && _dob == null)
            Text(
              tr('Date of birth is required'),
              style: TextStyle(color: colors.falseColor),
            ),
          if (!widget.completingSignIn) ...[
            _SectionLabel(l.t('profile.affiliation'), colors),
            _PickerTile(
              label: l.t('profile.selectParty'),
              value: _partyName ?? l.t('profile.noAffiliation'),
              icon: Icons.how_to_vote_outlined,
              colors: colors,
              onTap: _pickParty,
              muted: _partyName == null,
            ),
          ],

          const SizedBox(height: 28),
          GestureDetector(
            onTap: _saving ? null : _save,
            child: Container(
              height: 52,
              decoration: BoxDecoration(
                color: colors.accent,
                borderRadius: BorderRadius.circular(14),
              ),
              alignment: Alignment.center,
              child: Text(
                _saving ? tr('Saving…') : l.t('common.save'),
                style: AppTypography.bodyMed(colors.onAccent, size: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _formatDate(DateTime d) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }
}

// ─── Form primitives ──────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String text;
  final AppColorScheme colors;
  const _SectionLabel(this.text, this.colors);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(
      text.toUpperCase(),
      style: AppTypography.monoLabel(colors.inkFaint, size: 11),
    ),
  );
}

class _Field extends StatelessWidget {
  final String label;
  final bool readOnly;
  final String? errorText;
  final TextEditingController controller;
  final AppColorScheme colors;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;

  const _Field({
    required this.label,
    required this.controller,
    required this.colors,
    this.readOnly = false,
    this.errorText,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: AppTypography.monoLabel(colors.inkFaint, size: 10.5),
        ),
        const SizedBox(height: 6),
        TextField(
          onTapOutside: dismissKeyboard,
          controller: controller,
          readOnly: readOnly,
          keyboardType: keyboardType,
          textCapitalization: textCapitalization,
          inputFormatters: inputFormatters,
          style: AppTypography.body(colors.ink, size: 15),
          cursorColor: colors.accent,
          decoration: InputDecoration(
            isDense: true,
            errorText: errorText,
            errorMaxLines: 2,
            hintStyle: AppTypography.body(colors.inkFaint, size: 15),
            filled: true,
            fillColor: colors.surface,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 13,
            ),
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

class _GenderChips extends StatelessWidget {
  final String? value;
  final AppColorScheme colors;
  final ValueChanged<String> onChanged;

  const _GenderChips({
    required this.value,
    required this.colors,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final options = <MapEntry<String, String>>[
      MapEntry('male', l.t('profile.male')),
      MapEntry('female', l.t('profile.female')),
      MapEntry('other', l.t('profile.other')),
      MapEntry('prefer_not_to_say', l.t('profile.preferNotToSay')),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: options.map((o) {
        final selected = value == o.key;
        return GestureDetector(
          onTap: () => onChanged(o.key),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: selected ? colors.accentSoft : colors.surface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected ? colors.accent : colors.border,
                width: selected ? 1.6 : 1,
              ),
            ),
            child: Text(
              o.value,
              style: GoogleFonts.inter(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: selected ? colors.accent : colors.inkSoft,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _PickerTile extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final AppColorScheme colors;
  final VoidCallback onTap;
  final bool muted;

  const _PickerTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.colors,
    required this.onTap,
    this.muted = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          children: [
            Icon(icon, size: 19, color: colors.inkFaint),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label.toUpperCase(),
                    style: AppTypography.monoLabel(colors.inkFaint, size: 10),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    value,
                    style: AppTypography.body(
                      muted ? colors.inkFaint : colors.ink,
                      size: 14.5,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, size: 18, color: colors.inkFaint),
          ],
        ),
      ),
    );
  }
}

// ─── Party picker ─────────────────────────────────────────────────────────────

class _PartyPick {
  final String? code;
  final String? name;
  final bool cleared;
  const _PartyPick({this.code, this.name, this.cleared = false});
}

class _PartyPickerSheet extends StatefulWidget {
  const _PartyPickerSheet();

  @override
  State<_PartyPickerSheet> createState() => _PartyPickerSheetState();
}

class _PartyPickerSheetState extends State<_PartyPickerSheet> {
  final _repo = PartyRepository(ApiClient());
  final _search = TextEditingController();
  List<Party> _all = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
    _search.addListener(() => setState(() {}));
  }

  Future<void> _load() async {
    try {
      final parties = await _repo.getParties();
      if (mounted) setState(() => _all = parties);
    } catch (_) {
      // Leave the list empty; the "No affiliation" option still works.
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = civicColors(context);
    final l = context.l10n;
    final q = _search.text.trim().toLowerCase();
    final filtered = q.isEmpty
        ? _all
        : _all
              .where(
                (p) =>
                    p.name.toLowerCase().contains(q) ||
                    (p.abbreviation ?? '').toLowerCase().contains(q),
              )
              .toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.92,
      builder: (context, scroll) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: colors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              TextField(
                onTapOutside: dismissKeyboard,
                controller: _search,
                style: AppTypography.body(colors.ink, size: 15),
                cursorColor: colors.accent,
                decoration: InputDecoration(
                  hintText: l.t('profile.selectParty'),
                  hintStyle: AppTypography.body(colors.inkFaint, size: 15),
                  prefixIcon: Icon(
                    Icons.search,
                    color: colors.inkFaint,
                    size: 20,
                  ),
                  filled: true,
                  fillColor: colors.surface2,
                  contentPadding: const EdgeInsets.symmetric(vertical: 4),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: _loading
                    ? Center(
                        child: CircularProgressIndicator(color: colors.accent),
                      )
                    : ListView(
                        controller: scroll,
                        children: [
                          _row(
                            context,
                            colors,
                            title: l.t('profile.noAffiliation'),
                            subtitle: null,
                            onTap: () => Navigator.of(
                              context,
                            ).pop(const _PartyPick(cleared: true)),
                          ),
                          for (final p in filtered)
                            _row(
                              context,
                              colors,
                              title: p.name,
                              subtitle: p.abbreviation,
                              onTap: () => Navigator.of(context).pop(
                                _PartyPick(code: p.partyCode, name: p.name),
                              ),
                            ),
                        ],
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _row(
    BuildContext context,
    AppColorScheme colors, {
    required String title,
    required String? subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      onTap: onTap,
      title: Text(title, style: AppTypography.bodyMed(colors.ink, size: 15)),
      subtitle: subtitle != null && subtitle.isNotEmpty
          ? Text(subtitle, style: AppTypography.caption(colors.inkFaint))
          : null,
      trailing: Icon(Icons.chevron_right, size: 18, color: colors.inkFaint),
    );
  }
}
