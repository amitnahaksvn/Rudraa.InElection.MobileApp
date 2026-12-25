import '../../../../core/widgets/civic_widgets.dart';
import 'package:flutter/material.dart';
import '../../../../core/navigation/app_shell.dart';
import '../../../../core/notifications/push_notifications.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:in_election/core/theme/script_fonts.dart';
import '../../../../core/branding/app_brand.dart';
import '../../../../core/branding/app_logo.dart';
import '../../../../core/branding/app_version.dart';
import '../../../../core/constants/api_constants.dart';
import '../../../../core/config/feature_flags.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/storage/data_saver_storage.dart';
import '../../../../core/storage/onboarding_storage.dart';
import '../../../news/data/story_follows.dart';
import '../../../news/presentation/pages/followed_stories_page.dart';
import '../../../comments/presentation/blocked_accounts_page.dart';
import '../../../../core/storage/token_storage.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/source_link.dart';
import '../../../../core/widgets/equal_height_row.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_event.dart';
import '../../../auth/presentation/bloc/auth_state.dart';
import '../../../auth/presentation/pages/phone_page.dart';
import '../../../profile/presentation/cubit/profile_cubit.dart';
import '../../../profile/presentation/pages/profile_edit_page.dart';
import '../share_app.dart';
import '../../../reels/presentation/bloc/reel_bloc.dart';
import '../../../reels/presentation/bloc/reel_event.dart';
import '../../../reels/presentation/bloc/reel_state.dart';
import '../widgets/language_picker_sheet.dart';
import '../widgets/location_sheet.dart';
import '../../../vitals/data/vitals_location.dart';
import '../../../news/data/around_you.dart';
import '../../../../core/localization/names.dart';
import '../../../feedback/presentation/pages/feedback_page.dart';
import 'terms_page.dart';
import '../../../news/presentation/pages/saved_articles_page.dart';
import '../../../news/presentation/widgets/immersive_article_view.dart';
import '../../../../core/widgets/app_back_button.dart';

/// The "You" hub: who you are, what you've kept, and how the app behaves.
///
/// A profile card (or a sign-in invitation), the saved, liked and disliked
/// lists as three counts, then settings and about as grouped lists, and sign
/// out.
class YouPage extends StatelessWidget {
  const YouPage({super.key});

  // The app's languages are the ones the news is translated into.
  static const _showLanguagePicker = true;

  static const Key deleteAccountKey = ValueKey('deleteAccount');
  static const Key followedStoriesKey = ValueKey('followedStories');
  static const Key blockedAccountsKey = ValueKey('blockedAccounts');
  static const Key versionKey = ValueKey('appVersion');

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: TokenStorage.changes,
      builder: (context, _, _) => BlocBuilder<ReelBloc, ReelState>(
        builder: (context, reelState) {
          final colors = civicColors(context);
          final l = context.l10n;

          void openList(ArticleListKind kind) => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => SavedArticlesPage(kind: kind)),
          );

          return Scaffold(
            backgroundColor: colors.page,
            appBar: AppBar(
              backgroundColor: colors.page,
              surfaceTintColor: colors.bg,
              elevation: 0,
              foregroundColor: colors.ink,
              automaticallyImplyLeading: false,
              leading: AppTabObserver.isTabRoot(context)
                  ? null
                  : appBarBack(context),
            ),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
              children: [
                Text(
                  l.t('you.title'),
                  style: GoogleFonts.lora(
                    color: colors.ink,
                    fontSize: 30,
                    fontWeight: FontWeight.w600,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 18),
                if (TokenStorage.isAuthenticated)
                  _ProfileHeader(colors: colors)
                else
                  _GuestHeader(colors: colors),
                const SizedBox(height: 14),

                // The user's own reading lists, populated by the Save, Like
                // and Dislike buttons in the feed. Equal heights, so a label
                // that wraps in one card doesn't leave the others short.
                EqualHeightRow(
                  children: [
                    Expanded(
                      child: _CountCard(
                        colors: colors,
                        icon: Icons.bookmark_rounded,
                        count: reelState.saved.length,
                        label: l.t('you.savedArticles'),
                        onTap: () => openList(ArticleListKind.saved),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _CountCard(
                        colors: colors,
                        icon: Icons.thumb_up_rounded,
                        count: reelState.liked.length,
                        label: l.t('you.likedArticles'),
                        onTap: () => openList(ArticleListKind.liked),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _CountCard(
                        colors: colors,
                        icon: Icons.thumb_down_rounded,
                        count: reelState.disliked.length,
                        label: l.t('you.dislikedArticles'),
                        onTap: () => openList(ArticleListKind.disliked),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),
                _Group(
                  colors: colors,
                  children: [
                    ValueListenableBuilder(
                      valueListenable: StoryFollows.follows,
                      builder: (context, follows, _) => _Tile(
                        key: YouPage.followedStoriesKey,
                        icon: Icons.notifications_active_rounded,
                        title: tr('Followed stories'),
                        trailingText: '${follows.length}',
                        colors: colors,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const FollowedStoriesPage(),
                          ),
                        ),
                      ),
                    ),
                    // Blocks belong to an account, so a guest has none, and
                    // they only matter while comments are shown.
                    if (TokenStorage.isAuthenticated &&
                        ImmersiveArticleView.showCommentButton)
                      _Tile(
                        key: YouPage.blockedAccountsKey,
                        icon: Icons.block,
                        title: tr('Blocked accounts'),
                        colors: colors,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const BlockedAccountsPage(),
                          ),
                        ),
                      ),
                  ],
                ),

                _SectionLabel(l.t('settings.title'), colors),
                _Group(
                  colors: colors,
                  children: [
                    // A language change rebuilds the whole app, this row too.
                    if (_showLanguagePicker)
                      _Tile(
                        icon: Icons.language,
                        title: l.t('settings.language'),
                        trailingText: OnboardingStorage.language.nativeName,
                        colors: colors,
                        onTap: () => LanguagePickerSheet.show(context, colors),
                      ),
                    _Tile(
                      icon: Icons.brightness_6_outlined,
                      title: tr('Screen mode'),
                      trailingText: switch (reelState.themeMode) {
                        ThemeMode.system => tr('System'),
                        ThemeMode.light => tr('Light'),
                        ThemeMode.dark => tr('Dark'),
                      },
                      colors: colors,
                      onTap: () => _pickScreenMode(context, reelState),
                    ),
                    _LocationTile(colors: colors),
                    if (FeatureFlags.current.value.dataSaver)
                      _DataSaverTile(colors: colors),
                    _AlertsTile(topic: AlertTopic.highPriority, colors: colors),
                    _AlertsTile(topic: AlertTopic.summaries, colors: colors),
                  ],
                ),

                _SectionLabel(tr('Help'), colors),
                _Group(
                  colors: colors,
                  children: [
                    Builder(
                      builder: (context) => _Tile(
                        icon: Icons.ios_share_rounded,
                        title: trf('Share {app}', {'app': kAppName}),
                        // The share sheet is positioned over the tile that
                        // opened it, which iPad requires of a popover.
                        colors: colors,
                        onTap: () => shareApp(context),
                      ),
                    ),
                    _Tile(
                      icon: Icons.forum_outlined,
                      title: tr('Feedback & contact'),
                      colors: colors,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const FeedbackPage()),
                      ),
                    ),
                  ],
                ),

                _SectionLabel(l.t('settings.about'), colors),
                _Group(
                  colors: colors,
                  children: [
                    _Tile(
                      icon: Icons.gavel_outlined,
                      title: l.t('settings.terms'),
                      colors: colors,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const TermsPage()),
                      ),
                    ),
                    _Tile(
                      icon: Icons.privacy_tip_outlined,
                      title: tr('Privacy policy'),
                      colors: colors,
                      onTap: () => openCivicSource(context, kPrivacyPolicyUrl),
                    ),
                  ],
                ),

                if (TokenStorage.isAuthenticated) ...[
                  const SizedBox(height: 20),
                  Center(
                    child: TextButton.icon(
                      onPressed: () async {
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
                      style: TextButton.styleFrom(
                        foregroundColor: colors.falseColor,
                        minimumSize: const Size(160, 48),
                      ),
                      icon: const Icon(Icons.logout_rounded, size: 19),
                      label: Text(
                        l.t('settings.logout'),
                        style: GoogleFonts.publicSans(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: TextButton(
                      key: YouPage.deleteAccountKey,
                      onPressed: () => _deleteAccount(context, colors),
                      style: TextButton.styleFrom(
                        foregroundColor: colors.inkSoft,
                        minimumSize: const Size(160, 44),
                      ),
                      child: Text(
                        tr('Delete account'),
                        style: GoogleFonts.publicSans(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 28),
                _Footer(colors: colors),
              ],
            ),
          );
        },
      ),
    );
  }

  /// Deletes the account after an explicit confirmation, then signs out.
  ///
  /// The server deletes first; only once it has succeeded does the app forget
  /// the session, so a failure leaves the reader signed in to try again.
  Future<void> _deleteAccount(
    BuildContext context,
    AppColorScheme colors,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('Delete your account?')),
        content: Text(
          tr(
            'This permanently deletes your profile, phone number, liked and saved stories. It cannot be undone. You can keep reading without an account.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(tr('Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: colors.falseColor),
            child: Text(tr('Delete account')),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final profile = context.read<ProfileCubit>();
    final auth = context.read<AuthBloc>();
    final reel = context.read<ReelBloc>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: Center(child: CircularProgressIndicator()),
      ),
    );
    try {
      await profile.deleteAccount();
    } catch (_) {
      navigator.pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(tr('Could not delete your account. Please try again.')),
        ),
      );
      return;
    }
    navigator.pop();
    auth.add(const AuthLogoutRequested());
    await auth.stream.firstWhere(
      (state) => state.status == AuthStatus.unauthenticated,
    );
    reel.add(const ReelInteractionsRequested());
    navigator.popUntil((route) => route.isFirst);
    messenger.showSnackBar(
      SnackBar(content: Text(tr('Your account has been deleted.'))),
    );
  }

  void _pickScreenMode(BuildContext context, ReelState reelState) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final mode in ThemeMode.values)
              ListTile(
                title: Text(switch (mode) {
                  ThemeMode.system => tr('System'),
                  ThemeMode.light => tr('Light'),
                  ThemeMode.dark => tr('Dark'),
                }),
                subtitle: mode == ThemeMode.system
                    ? Text(tr('Follow your device appearance'))
                    : null,
                trailing: reelState.themeMode == mode
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () {
                  context.read<ReelBloc>().add(ReelThemeModeChanged(mode));
                  Navigator.pop(sheetContext);
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// The lit card at the top of the page, shared by the guest and profile
/// versions so the page reads the same either way.
class _HeroCard extends StatelessWidget {
  final AppColorScheme colors;
  final Widget child;
  final VoidCallback? onTap;
  const _HeroCard({required this.colors, required this.child, this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = colors;
    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: c.border),
            gradient: RadialGradient(
              center: const Alignment(-0.9, -1),
              radius: 1.4,
              colors: [c.accent.withValues(alpha: 0.24), c.surface],
            ),
          ),
          padding: const EdgeInsets.all(20),
          child: child,
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  final AppColorScheme colors;
  final String? initials;
  final IconData icon;
  const _Avatar({required this.colors, this.initials, required this.icon});

  @override
  Widget build(BuildContext context) => Container(
    width: 64,
    height: 64,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: colors.accentSoft,
      border: Border.all(color: colors.accent.withValues(alpha: 0.5), width: 2),
    ),
    alignment: Alignment.center,
    child: initials != null
        ? Text(
            initials!,
            style: GoogleFonts.lora(
              color: colors.accent,
              fontSize: 23,
              fontWeight: FontWeight.w600,
            ),
          )
        : Icon(icon, color: colors.accent, size: 30),
  );
}

/// Stands in for [_ProfileHeader] when nobody is signed in.
class _GuestHeader extends StatelessWidget {
  final AppColorScheme colors;
  const _GuestHeader({required this.colors});

  @override
  Widget build(BuildContext context) {
    final expired = TokenStorage.sessionExpired;
    return _HeroCard(
      colors: colors,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _Avatar(
                colors: colors,
                icon: expired
                    ? Icons.lock_clock_outlined
                    : Icons.person_outline_rounded,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      expired ? tr('SIGNED OUT') : tr('GUEST'),
                      style: GoogleFonts.publicSans(
                        color: colors.accent,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      expired
                          ? tr('Your session expired')
                          : trf('Make {app} yours', {'app': kAppName}),
                      style: GoogleFonts.lora(
                        color: colors.ink,
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            expired
                ? tr(
                    'Sign in again to get back your profile, saved articles and likes.',
                  )
                : tr(
                    'Save the stories that matter, like what you agree with, and pick up where you left off on any device.',
                  ),
            style: GoogleFonts.publicSans(
              color: colors.inkSoft,
              fontSize: 14,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 50,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: colors.accent,
                foregroundColor: colors.onAccent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () => Navigator.of(context).push<bool>(
                MaterialPageRoute(builder: (_) => const PhonePage()),
              ),
              icon: const Icon(Icons.login_rounded, size: 20),
              label: Text(
                expired ? tr('Sign in again') : tr('Sign in'),
                style: GoogleFonts.publicSans(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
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
          return _HeroCard(
            colors: colors,
            child: Row(
              children: [
                _Avatar(colors: colors, icon: Icons.person_rounded),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _Eyebrow(tr('Signed in'), colors),
                      const SizedBox(height: 4),
                      Text(
                        tr('Loading your profile…'),
                        style: GoogleFonts.publicSans(color: colors.inkSoft),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: colors.accent,
                  ),
                ),
              ],
            ),
          );
        }
        if (state.error != null || !state.loaded) {
          return _HeroCard(
            colors: colors,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Eyebrow(tr('Signed in'), colors),
                const SizedBox(height: 6),
                Text(
                  tr('Could not load your profile. Please try again.'),
                  style: GoogleFonts.publicSans(color: colors.inkSoft),
                ),
                TextButton(
                  onPressed: () => context.read<ProfileCubit>().load(),
                  child: Text(tr('Retry profile')),
                ),
              ],
            ),
          );
        }
        final hasName = profile.fullName.isNotEmpty;
        final phone = profile.phoneNumber;
        return _HeroCard(
          colors: colors,
          onTap: () => Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const ProfileEditPage())),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _Avatar(
                    colors: colors,
                    initials: hasName ? profile.initials : null,
                    icon: Icons.person_rounded,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Eyebrow(tr('Signed in'), colors),
                        const SizedBox(height: 4),
                        Text(
                          hasName
                              ? profile.fullName
                              : l.t('profile.completeProfile'),
                          style: GoogleFonts.lora(
                            color: colors.ink,
                            fontSize: 21,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          phone != null && phone.isNotEmpty
                              ? phone
                              : (hasName
                                    ? l.t('profile.loggedIn')
                                    : l.t('profile.addName')),
                          style: GoogleFonts.publicSans(
                            color: colors.inkSoft,
                            fontSize: 13.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (profile.affiliationPartyName != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colors.accentSoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    profile.affiliationPartyName!,
                    style: GoogleFonts.publicSans(
                      color: colors.accent,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Text(
                tr('Save articles, like stories and manage your profile.'),
                style: GoogleFonts.publicSans(
                  color: colors.inkSoft,
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Icon(Icons.edit_outlined, size: 17, color: colors.accent),
                  const SizedBox(width: 6),
                  Text(
                    l.t('profile.edit'),
                    style: GoogleFonts.publicSans(
                      color: colors.accent,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Eyebrow extends StatelessWidget {
  final String text;
  final AppColorScheme colors;
  const _Eyebrow(this.text, this.colors);

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: GoogleFonts.publicSans(
      color: colors.accent,
      fontSize: 13,
      fontWeight: FontWeight.w600,
    ),
  );
}

/// Saved, liked or disliked, as a number you can tap into. Three share a row,
/// so the card carries no chevron: the whole card is the tap target.
class _CountCard extends StatelessWidget {
  final AppColorScheme colors;
  final IconData icon;
  final int count;
  final String label;
  final VoidCallback onTap;

  const _CountCard({
    required this.colors,
    required this.icon,
    required this.count,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = colors;
    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: c.border),
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: c.accentSoft,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: c.accent, size: 19),
              ),
              const SizedBox(height: 14),
              Text(
                '$count',
                style: GoogleFonts.lora(
                  color: c.ink,
                  fontSize: 26,
                  fontWeight: FontWeight.w600,
                  height: 1,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: GoogleFonts.publicSans(color: c.inkSoft, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  final AppColorScheme colors;
  const _SectionLabel(this.text, this.colors);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 28, 4, 10),
    child: Text(
      text.toUpperCase(),
      style: GoogleFonts.publicSans(
        color: colors.accent,
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.1,
      ),
    ),
  );
}

/// Rows grouped in one rounded card, divided by hairlines.
class _Group extends StatelessWidget {
  final AppColorScheme colors;
  final List<Widget> children;
  const _Group({required this.colors, required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.only(left: 64),
                child: Container(height: 1, color: colors.border),
              ),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? trailingText;
  final AppColorScheme colors;
  final VoidCallback onTap;

  const _Tile({
    super.key,
    required this.icon,
    required this.title,
    this.trailingText,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: colors.accentSoft,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, size: 19, color: colors.accent),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: GoogleFonts.publicSans(
                  color: colors.ink,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (trailingText != null)
              Text(
                trailingText!,
                style: GoogleFonts.publicSans(
                  color: colors.inkSoft,
                  fontSize: 14,
                ),
              ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, size: 20, color: colors.inkFaint),
          ],
        ),
      ),
    );
  }
}

/// The saved place, and the way to change it.
class _LocationTile extends StatefulWidget {
  final AppColorScheme colors;
  const _LocationTile({required this.colors});

  @override
  State<_LocationTile> createState() => _LocationTileState();
}

class _LocationTileState extends State<_LocationTile> {
  @override
  void initState() {
    super.initState();
    // Fills in the saved place and its name. Never prompts.
    VitalsPlace.read(ask: false);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      VitalsPlace.kept,
      AroundYou.state,
      AroundYou.choices,
    ]),
    builder: (context, _) {
      final place = VitalsPlace.kept.value;
      final picked = AroundYou.chosen ? AroundYou.state.value : null;
      final name = picked ?? place?.state ?? place?.city;
      return _Tile(
        key: const ValueKey('locationTile'),
        icon: Icons.location_on_outlined,
        title: tr('Location'),
        trailingText: name != null
            ? localName(name)
            : place == null
            ? tr('Not shared')
            : null,
        colors: widget.colors,
        onTap: () => showLocationSheet(context),
      );
    },
  );
}

/// The switch for one kind of alert: high-priority stories, or the evening
/// summaries.
///
/// The API decides what is sent (only critical stories; one
/// day summary each evening and one week summary on Sundays), so there is
/// nothing here to tune beyond on and off.
class _AlertsTile extends StatefulWidget {
  final AlertTopic topic;
  final AppColorScheme colors;
  const _AlertsTile({required this.topic, required this.colors});

  static Key switchKey(AlertTopic topic) =>
      ValueKey('${topic.name}AlertsSwitch');

  @override
  State<_AlertsTile> createState() => _AlertsTileState();
}

class _AlertsTileState extends State<_AlertsTile> {
  bool _busy = false;

  Future<void> _toggle(bool value) async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    final result = await PushNotifications.setEnabled(widget.topic, value);
    if (!mounted) return;
    setState(() => _busy = false);
    switch (result) {
      case PushToggleResult.done:
        break;
      case PushToggleResult.permissionDenied:
        _explainBlocked();
      case PushToggleResult.failed:
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              tr(
                'Could not update alerts. Check your connection and try again.',
              ),
            ),
          ),
        );
    }
  }

  void _explainBlocked() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('Notifications are off')),
        content: Text(
          trf(
            'Notifications for {app} are turned off in your device settings. Turn them on there, then switch alerts on here.',
            {'app': kAppName},
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(tr('OK')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final summaries = widget.topic == AlertTopic.summaries;
    return ValueListenableBuilder<PushStatus>(
      valueListenable: PushNotifications.statusOf(widget.topic),
      builder: (context, status, _) {
        final subtitle = switch (status) {
          PushStatus.unavailable => tr('Not available right now'),
          PushStatus.blocked => tr('Blocked in device settings'),
          PushStatus.on || PushStatus.off =>
            summaries
                ? tr('Every evening, and the week on Sundays')
                : tr('Only top stories'),
        };
        final enabled = status != PushStatus.unavailable && !_busy;
        return MergeSemantics(
          child: InkWell(
            onTap: !enabled
                ? null
                : status == PushStatus.blocked
                ? _explainBlocked
                : () => _toggle(status != PushStatus.on),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: colors.accentSoft,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      summaries
                          ? Icons.summarize_outlined
                          : Icons.notifications_active_outlined,
                      size: 19,
                      color: colors.accent,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          summaries
                              ? tr('Daily & weekly summary')
                              : tr('Top story alerts'),
                          style: GoogleFonts.publicSans(
                            color: colors.ink,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: GoogleFonts.publicSans(
                            color: colors.inkSoft,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch.adaptive(
                    key: _AlertsTile.switchKey(widget.topic),
                    value: status == PushStatus.on,
                    onChanged: !enabled
                        ? null
                        : status == PushStatus.blocked
                        ? (_) => _explainBlocked()
                        : _toggle,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Data Saver switch: uses smaller story thumbnails and skips background
/// photo prefetching on slow or metered cellular connections.
class _DataSaverTile extends StatelessWidget {
  final AppColorScheme colors;

  const _DataSaverTile({required this.colors});

  static const Key switchKey = ValueKey('dataSaverSwitch');

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: DataSaverStorage.enabled,
      builder: (context, on, _) => Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => DataSaverStorage.setEnabled(!on),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: colors.accentSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.data_saver_on_rounded,
                    size: 19,
                    color: colors.accent,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('Data saver'),
                        style: GoogleFonts.publicSans(
                          color: colors.ink,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        tr('Use smaller photos and skip background prefetch'),
                        style: GoogleFonts.publicSans(
                          color: colors.inkSoft,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch.adaptive(
                  key: switchKey,
                  value: on,
                  onChanged: (value) => DataSaverStorage.setEnabled(value),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The app's name and tagline at the foot of the page.
class _Footer extends StatelessWidget {
  final AppColorScheme colors;
  const _Footer({required this.colors});

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const AppLogo(size: 36, radius: 10),
      const SizedBox(height: 8),
      Text(
        kAppName,
        style: GoogleFonts.lora(
          color: colors.ink,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: 2),
      Text(
        kAppTagline,
        style: GoogleFonts.publicSans(color: colors.inkSoft, fontSize: 12.5),
      ),
      if (AppVersion.label.isNotEmpty) ...[
        const SizedBox(height: 6),
        Text(
          trf('Version {v}', {'v': AppVersion.label}),
          key: YouPage.versionKey,
          style: GoogleFonts.publicSans(color: colors.inkFaint, fontSize: 12),
        ),
      ],
    ],
  );
}
