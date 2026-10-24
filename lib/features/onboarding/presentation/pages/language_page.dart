import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/branding/app_logo.dart';
import '../../../../core/localization/locale_cubit.dart';
import '../../../../core/storage/onboarding_storage.dart';
import '../../../../core/theme/login_style.dart';
import 'welcome_page.dart';
import '../../../../core/localization/app_localizations.dart';

/// First-run screen (WhatsApp "Choose your language", skinned in the dark-teal
/// login look). Picking a row persists the preference immediately; the FAB
/// advances to the welcome screen.
class LanguagePage extends StatefulWidget {
  const LanguagePage({super.key});

  @override
  State<LanguagePage> createState() => _LanguagePageState();
}

class _LanguagePageState extends State<LanguagePage> {
  late String _selected = OnboardingStorage.languageCode;

  void _select(String code) {
    setState(() => _selected = code);
    // Persist *and* swap the live app locale so the rest of the UI (and any
    // in-app text) updates immediately, not just this preference row.
    context.read<LocaleCubit>().setLanguage(code);
  }

  void _continue() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const WelcomePage()));
  }

  @override
  Widget build(BuildContext context) {
    final lc = LoginColors.of(context);
    return LoginBackground(
      padding: EdgeInsets.zero,
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(26, 16, 26, 0),
                child: AppWordmark(logoSize: 42),
              ),
              const SizedBox(height: 26),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 26),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('Choose your language'),
                      style: GoogleFonts.inter(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: lc.text,
                        letterSpacing: -0.02 * 26,
                        height: 1.23,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      tr('Pick the language you read most comfortably. You can change it later in Settings.'),
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: lc.textSoft,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(26, 0, 26, 120),
                  itemCount: kAppLanguages.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final lang = kAppLanguages[i];
                    return _LanguageTile(
                      language: lang,
                      selected: lang.code == _selected,
                      onTap: () => _select(lang.code),
                    );
                  },
                ),
              ),
            ],
          ),
          // Continue FAB (bottom-right, like WhatsApp).
          Positioned(
            right: 26,
            bottom: 28,
            child: GestureDetector(
              onTap: _continue,
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: lc.accent,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: lc.accent.withValues(alpha: 0.35),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: const Icon(Icons.arrow_forward, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LanguageTile extends StatelessWidget {
  final AppLanguage language;
  final bool selected;
  final VoidCallback onTap;

  const _LanguageTile({
    required this.language,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final lc = LoginColors.of(context);
    // English's native and English names are identical — avoid showing it twice.
    final showSubtitle = language.nativeName != language.englishName;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: selected ? lc.accentBg : lc.inputBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? lc.accent : lc.border,
            width: selected ? 2 : 1.5,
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
                    style: GoogleFonts.inter(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: lc.text,
                    ),
                  ),
                  if (showSubtitle) ...[
                    const SizedBox(height: 2),
                    Text(
                      language.englishName,
                      style: GoogleFonts.inter(
                        fontSize: 12.5,
                        color: lc.textFaint,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            _Radio(selected: selected),
          ],
        ),
      ),
    );
  }
}

class _Radio extends StatelessWidget {
  final bool selected;
  const _Radio({required this.selected});

  @override
  Widget build(BuildContext context) {
    final lc = LoginColors.of(context);
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: selected ? lc.accent : lc.textFaint,
          width: 2,
        ),
      ),
      alignment: Alignment.center,
      child: selected
          ? Container(
              width: 11,
              height: 11,
              decoration: BoxDecoration(
                color: lc.accent,
                shape: BoxShape.circle,
              ),
            )
          : null,
    );
  }
}
