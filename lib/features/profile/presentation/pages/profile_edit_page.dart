import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../parties/data/repositories/party_repository.dart';
import '../../../parties/domain/entities/party.dart';
import '../../domain/entities/user_profile.dart';
import '../cubit/profile_cubit.dart';
import '../../../../core/widgets/civic_widgets.dart';

class ProfileEditPage extends StatefulWidget {
  const ProfileEditPage({super.key});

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

  String? _gender;
  DateTime? _dob;
  String? _partyCode;
  String? _partyName;

  @override
  void initState() {
    super.initState();
    final p = context.read<ProfileCubit>().state;
    _first = TextEditingController(text: p.firstName ?? '');
    _last = TextEditingController(text: p.lastName ?? '');
    _phone = TextEditingController(text: p.phoneNumber ?? '');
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
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(now.year - 25, now.month, now.day),
      firstDate: DateTime(1920),
      lastDate: now,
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
      backgroundColor: colors.bg,
      appBar: AppBar(
        backgroundColor: colors.bg,
        elevation: 0,
        foregroundColor: colors.ink,
        title: Text(
          l.t('profile.edit'),
          style: AppTypography.headline(colors.ink, size: 19),
        ),
        actions: [
          TextButton(
            onPressed: _save,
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
          _SectionLabel(l.t('profile.personal'), colors),
          Row(
            children: [
              Expanded(
                child: _Field(
                  label: l.t('profile.firstName'),
                  controller: _first,
                  colors: colors,
                  textCapitalization: TextCapitalization.words,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Field(
                  label: l.t('profile.lastName'),
                  controller: _last,
                  colors: colors,
                  textCapitalization: TextCapitalization.words,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _Field(
            label: l.t('profile.phone'),
            controller: _phone,
            colors: colors,
            keyboardType: TextInputType.phone,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')),
            ],
          ),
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
            label: l.t('profile.dob'),
            value: _dob != null ? _formatDate(_dob!) : l.t('common.optional'),
            icon: Icons.cake_outlined,
            colors: colors,
            onTap: _pickDob,
            muted: _dob == null,
          ),

          const SizedBox(height: 24),
          _SectionLabel(l.t('profile.affiliation'), colors),
          _PickerTile(
            label: l.t('profile.selectParty'),
            value: _partyName ?? l.t('profile.noAffiliation'),
            icon: Icons.how_to_vote_outlined,
            colors: colors,
            onTap: _pickParty,
            muted: _partyName == null,
          ),

          const SizedBox(height: 24),
          _SectionLabel(l.t('profile.social'), colors),
          _Field(
            label: l.t('profile.twitter'),
            controller: _twitter,
            colors: colors,
            hint: '@handle',
            prefixIcon: Icons.alternate_email,
          ),
          const SizedBox(height: 12),
          _Field(
            label: l.t('profile.facebook'),
            controller: _facebook,
            colors: colors,
            hint: 'facebook.com/…',
            prefixIcon: Icons.facebook_outlined,
          ),
          const SizedBox(height: 12),
          _Field(
            label: l.t('profile.instagram'),
            controller: _instagram,
            colors: colors,
            hint: '@handle',
            prefixIcon: Icons.camera_alt_outlined,
          ),
          const SizedBox(height: 12),
          _Field(
            label: l.t('profile.youtube'),
            controller: _youtube,
            colors: colors,
            hint: 'youtube.com/@…',
            prefixIcon: Icons.smart_display_outlined,
          ),
          const SizedBox(height: 28),
          GestureDetector(
            onTap: _save,
            child: Container(
              height: 52,
              decoration: BoxDecoration(
                color: colors.accent,
                borderRadius: BorderRadius.circular(14),
              ),
              alignment: Alignment.center,
              child: Text(
                l.t('common.save'),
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
  final TextEditingController controller;
  final AppColorScheme colors;
  final String? hint;
  final IconData? prefixIcon;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final List<TextInputFormatter>? inputFormatters;

  const _Field({
    required this.label,
    required this.controller,
    required this.colors,
    this.hint,
    this.prefixIcon,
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
          controller: controller,
          keyboardType: keyboardType,
          textCapitalization: textCapitalization,
          inputFormatters: inputFormatters,
          style: AppTypography.body(colors.ink, size: 15),
          cursorColor: colors.accent,
          decoration: InputDecoration(
            isDense: true,
            hintText: hint,
            hintStyle: AppTypography.body(colors.inkFaint, size: 15),
            prefixIcon: prefixIcon != null
                ? Icon(prefixIcon, size: 18, color: colors.inkFaint)
                : null,
            prefixIconConstraints: const BoxConstraints(
              minWidth: 38,
              minHeight: 38,
            ),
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
