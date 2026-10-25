import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/localization/locale_cubit.dart';
import '../../../../core/storage/onboarding_storage.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';

/// A bottom sheet that lets the user switch the app language from *inside* the
/// app (not only during onboarding). Selecting a row swaps the live locale via
/// [LocaleCubit] and closes.
class LanguagePickerSheet extends StatelessWidget {
  final AppColorScheme colors;
  const LanguagePickerSheet({super.key, required this.colors});

  static Future<void> show(BuildContext context, AppColorScheme colors) {
    final localeCubit = context.read<LocaleCubit>();
    return showModalBottomSheet(
      context: context,
      backgroundColor: colors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => BlocProvider.value(
        value: localeCubit,
        child: LanguagePickerSheet(colors: colors),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return BlocBuilder<LocaleCubit, Locale>(
      builder: (context, locale) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: colors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
                  child: Text(
                    l.t('settings.chooseLanguage'),
                    style: AppTypography.headline(colors.ink, size: 19),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                  child: Text(
                    l.t('settings.languageHint'),
                    style: AppTypography.caption(colors.inkSoft),
                  ),
                ),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: OnboardingStorage.languages.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final lang = OnboardingStorage.languages[i];
                      final selected = lang.code == locale.languageCode;
                      return _LanguageRow(
                        language: lang,
                        selected: selected,
                        colors: colors,
                        onTap: () async {
                          await context.read<LocaleCubit>().setLanguage(
                            lang.code,
                          );
                          if (context.mounted) Navigator.of(context).pop();
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _LanguageRow extends StatelessWidget {
  final AppLanguage language;
  final bool selected;
  final AppColorScheme colors;
  final VoidCallback onTap;

  const _LanguageRow({
    required this.language,
    required this.selected,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final showSubtitle = language.nativeName != language.englishName;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        decoration: BoxDecoration(
          color: selected ? colors.accentSoft : colors.surface2,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? colors.accent : colors.border,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    language.nativeName,
                    style: AppTypography.bodyMed(colors.ink, size: 15.5),
                  ),
                  if (showSubtitle) ...[
                    const SizedBox(height: 1),
                    Text(
                      language.englishName,
                      style: AppTypography.caption(colors.inkFaint),
                    ),
                  ],
                ],
              ),
            ),
            if (selected)
              Icon(Icons.check_circle, color: colors.accent, size: 22)
            else
              Icon(Icons.circle_outlined, color: colors.inkFaint, size: 22),
          ],
        ),
      ),
    );
  }
}
