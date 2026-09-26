import '../../../../core/widgets/civic_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/localization/locale_cubit.dart';
import '../../../../core/storage/onboarding_storage.dart';
import '../../../../core/storage/token_storage.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_event.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../../auth/presentation/pages/phone_page.dart';
import '../../../profile/presentation/cubit/profile_cubit.dart';
import '../../../profile/presentation/pages/profile_edit_page.dart';
import '../../../reels/presentation/bloc/reel_bloc.dart';
import '../../../reels/presentation/bloc/reel_event.dart';
import '../../../reels/presentation/bloc/reel_state.dart';
import '../widgets/language_picker_sheet.dart';
import 'terms_page.dart';
import '../../../news/presentation/pages/saved_articles_page.dart';

/// The "You" hub: profile summary, the new modules (manifesto, schemes, map),
/// and app settings (in-app language switch, dark mode) plus logout.
class YouPage extends StatelessWidget {
  const YouPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: TokenStorage.changes,
      builder: (context, _, _) => BlocBuilder<ReelBloc, ReelState>(
        builder: (context, reelState) {
          final colors = civicColors(context);
          final l = context.l10n;

          return Scaffold(
            backgroundColor: colors.bg,
            appBar: AppBar(
              backgroundColor: colors.bg,
              elevation: 0,
              foregroundColor: colors.ink,
              title: Text(
                l.t('nav.you'),
                style: AppTypography.headline(colors.ink, size: 20),
              ),
            ),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
              children: [
                if (TokenStorage.isAuthenticated)
                  _ProfileHeader(colors: colors)
                else
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          TokenStorage.sessionExpired
                              ? 'Session expired'
                              : 'Browsing as guest',
                          style: AppTypography.headline(colors.ink, size: 24),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          TokenStorage.sessionExpired
                              ? 'Sign in again to access your profile, saved articles and likes.'
                              : 'Sign in to save articles, like stories and keep your profile across devices.',
                          style: AppTypography.body(colors.inkSoft),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: () => Navigator.of(context).push<bool>(
                            MaterialPageRoute(
                              builder: (_) => const PhonePage(),
                            ),
                          ),
                          icon: const Icon(Icons.login),
                          label: const Text('Sign in'),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                Text(
                  'Your stories. Your preferences.',
                  style: AppTypography.body(colors.inkSoft),
                ),
                const SizedBox(height: 24),

                // The user's own reading lists, populated by the Like and Save
                // buttons in the feed.
                _SectionLabel(l.t('you.activity'), colors),
                _Tile(
                  icon: Icons.bookmark_border,
                  title: l.t('you.savedArticles'),
                  trailingText: reelState.saved.isEmpty
                      ? null
                      : '${reelState.saved.length}',
                  colors: colors,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          const SavedArticlesPage(kind: ArticleListKind.saved),
                    ),
                  ),
                ),
                _Tile(
                  icon: Icons.favorite_border,
                  title: l.t('you.likedArticles'),
                  trailingText: reelState.liked.isEmpty
                      ? null
                      : '${reelState.liked.length}',
                  colors: colors,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          const SavedArticlesPage(kind: ArticleListKind.liked),
                    ),
                  ),
                ),

                const SizedBox(height: 14),
                _SectionLabel(l.t('settings.title'), colors),
                BlocBuilder<LocaleCubit, Locale>(
                  builder: (context, locale) {
                    final lang = OnboardingStorage.language;
                    return _Tile(
                      icon: Icons.language,
                      title: l.t('settings.language'),
                      trailingText: lang.nativeName,
                      colors: colors,
                      onTap: () => LanguagePickerSheet.show(context, colors),
                    );
                  },
                ),
                _Tile(
                  icon: Icons.brightness_auto_outlined,
                  title: 'Screen mode',
                  trailingText: switch (reelState.themeMode) {
                    ThemeMode.system => 'System',
                    ThemeMode.light => 'Light',
                    ThemeMode.dark => 'Dark',
                  },
                  colors: colors,
                  onTap: () => showModalBottomSheet<void>(
                    context: context,
                    showDragHandle: true,
                    builder: (sheetContext) => SafeArea(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final mode in ThemeMode.values)
                            ListTile(
                              title: Text(switch (mode) {
                                ThemeMode.system => 'System',
                                ThemeMode.light => 'Light',
                                ThemeMode.dark => 'Dark',
                              }),
                              subtitle: mode == ThemeMode.system
                                  ? const Text('Follow your device appearance')
                                  : null,
                              trailing: reelState.themeMode == mode
                                  ? const Icon(Icons.check_rounded)
                                  : null,
                              onTap: () {
                                context.read<ReelBloc>().add(
                                  ReelThemeModeChanged(mode),
                                );
                                Navigator.pop(sheetContext);
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 14),
                _SectionLabel(l.t('settings.about'), colors),
                _Tile(
                  icon: Icons.gavel_outlined,
                  title: l.t('settings.terms'),
                  colors: colors,
                  onTap: () => Navigator.of(
                    context,
                  ).push(MaterialPageRoute(builder: (_) => const TermsPage())),
                ),

                const SizedBox(height: 24),
                if (TokenStorage.isAuthenticated)
                  GestureDetector(
                    onTap: () async {
                      final auth = context.read<AuthBloc>();
                      final reel = context.read<ReelBloc>();
                      auth.add(const AuthLogoutRequested());
                      await auth.stream.firstWhere(
                        (state) => state.status == AuthStatus.unauthenticated,
                      );
                      reel.add(const ReelInteractionsRequested());
                      if (context.mounted) {
                        Navigator.of(
                          context,
                        ).popUntil((route) => route.isFirst);
                      }
                    },
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      decoration: BoxDecoration(
                        color: colors.falseColor.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: colors.falseColor.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.logout,
                            size: 18,
                            color: colors.falseColor,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            l.t('settings.logout'),
                            style: AppTypography.bodyMed(colors.falseColor),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  final AppColorScheme colors;
  const _ProfileHeader({required this.colors});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return BlocBuilder<ProfileCubit, ProfileState>(
      builder: (context, state) {
        final profile = state.profile;
        if (state.loading) {
          return const ListTile(
            title: Text('Signed in'),
            subtitle: Text('Loading your profile…'),
            trailing: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        }
        if (state.error != null || !state.loaded) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Signed in'),
              const Text('Could not load your profile. Please try again.'),
              TextButton(
                onPressed: () => context.read<ProfileCubit>().load(),
                child: const Text('Retry profile'),
              ),
            ],
          );
        }
        final hasName = profile.fullName.isNotEmpty;
        return GestureDetector(
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const ProfileEditPage())),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: colors.accentSoft,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: hasName
                      ? Text(
                          profile.initials,
                          style: AppTypography.headline(
                            colors.accent,
                            size: 20,
                          ),
                        )
                      : Icon(Icons.person, color: colors.accent, size: 28),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Signed in',
                        style: AppTypography.bodyMed(colors.accent, size: 13),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        hasName
                            ? profile.fullName
                            : l.t('profile.completeProfile'),
                        style: AppTypography.bodyMed(colors.ink, size: 16.5),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        profile.phoneNumber != null &&
                                profile.phoneNumber!.isNotEmpty
                            ? profile.phoneNumber!
                            : (hasName
                                  ? l.t('profile.loggedIn')
                                  : l.t('profile.addName')),
                        style: AppTypography.caption(colors.inkSoft),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Save articles, like stories and manage your profile.',
                        style: AppTypography.caption(colors.inkSoft),
                      ),
                      if (profile.affiliationPartyName != null) ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: colors.accentSoft,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            profile.affiliationPartyName!,
                            style: AppTypography.mono(
                              colors.accent,
                              size: 10.5,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Tooltip(
                  message: l.t('profile.edit'),
                  child: Icon(
                    Icons.edit_outlined,
                    color: colors.accent,
                    size: 20,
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

class _SectionLabel extends StatelessWidget {
  final String text;
  final AppColorScheme colors;
  const _SectionLabel(this.text, this.colors);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
    child: Text(text, style: AppTypography.bodyMed(colors.inkSoft, size: 14)),
  );
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? trailingText;
  final AppColorScheme colors;
  final VoidCallback onTap;

  const _Tile({
    required this.icon,
    required this.title,
    this.trailingText,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: colors.accentSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 20, color: colors.accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: AppTypography.bodyMed(colors.ink, size: 15),
                ),
              ),
              if (trailingText != null)
                Text(
                  trailingText!,
                  style: AppTypography.bodyMed(colors.inkSoft, size: 13),
                ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right, size: 18, color: colors.inkFaint),
            ],
          ),
        ),
      ),
    );
  }
}
