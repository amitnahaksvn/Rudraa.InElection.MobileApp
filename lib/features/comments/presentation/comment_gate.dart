import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/storage/token_storage.dart';
import '../../auth/presentation/pages/phone_page.dart';
import '../../profile/presentation/cubit/profile_cubit.dart';
import '../../profile/presentation/pages/profile_edit_page.dart';

/// Whether the reader may open the comments: signed in, with a profile that
/// has the name their comments will carry.
///
/// A guest is asked to sign in, and someone who has signed in but never filled
/// in their profile is asked to complete it — each in turn, and only as far as
/// needed. Returns true once both are done; false if the reader backs out of
/// either step.
Future<bool> ensureCanComment(BuildContext context) async {
  if (!TokenStorage.isAuthenticated) {
    final proceed = await _ask(
      context,
      icon: Icons.login,
      title: tr('Join the conversation'),
      body: tr(
        'Sign in to read and write comments on this story. Reading the news and sharing are always open.',
      ),
      action: tr('Continue to sign in'),
    );
    if (proceed != true || !context.mounted) return false;
    final signedIn = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => const PhonePage()));
    if (signedIn != true || !context.mounted) return false;
  }

  final profiles = context.read<ProfileCubit>();
  var state = profiles.state;
  if (!state.loaded && state.error == null) {
    // Just signed in: the profile is on its way. Wait for it rather than ask
    // someone who has filled theirs in to do it again.
    if (!state.loading) profiles.load();
    state = await profiles.stream
        .firstWhere((s) => s.loaded || s.error != null)
        .timeout(const Duration(seconds: 10), onTimeout: () => profiles.state);
  }
  if (!context.mounted) return false;
  // A profile that could not be read is not a reason to turn the reader away:
  // the API does not require it, the sheet only uses it to show a name.
  if (!state.loaded || state.profile.isComplete) return true;

  final complete = await _ask(
    context,
    icon: Icons.person_outline,
    title: tr('Complete your profile'),
    body: tr(
      'Your name appears beside your comments. Add your first name, last name and date of birth to continue.',
    ),
    action: tr('Complete profile'),
  );
  if (complete != true || !context.mounted) return false;
  await Navigator.of(
    context,
  ).push<void>(MaterialPageRoute(builder: (_) => const ProfileEditPage()));
  return profiles.state.profile.isComplete;
}

Future<bool?> _ask(
  BuildContext context, {
  required IconData icon,
  required String title,
  required String body,
  required String action,
}) => showModalBottomSheet<bool>(
  context: context,
  showDragHandle: true,
  builder: (sheet) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 32),
          const SizedBox(height: 16),
          Text(title, style: Theme.of(sheet).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(body, textAlign: TextAlign.center),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () => Navigator.pop(sheet, true),
            child: Text(action),
          ),
          TextButton(
            onPressed: () => Navigator.pop(sheet, false),
            child: Text(tr('Not now')),
          ),
        ],
      ),
    ),
  ),
);
