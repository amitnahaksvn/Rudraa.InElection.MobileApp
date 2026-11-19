import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'cubit/profile_cubit.dart';
import 'pages/profile_edit_page.dart';

/// The profile as it stands once any load in flight has finished.
///
/// Right after sign-in the profile is still on its way; waiting for it keeps
/// someone who filled theirs in long ago from being asked to do it again.
Future<ProfileState> settledProfile(ProfileCubit profiles) async {
  final state = profiles.state;
  if (state.loaded || state.error != null) return state;
  if (!state.loading) profiles.load();
  return profiles.stream
      .firstWhere((s) => s.loaded || s.error != null)
      .timeout(const Duration(seconds: 10), onTimeout: () => profiles.state);
}

/// Called as sign-in finishes: someone whose profile has no name or date of
/// birth yet is shown the profile form once, with a Skip.
///
/// A profile that could not be read does not hold up sign-in. Neither does an
/// app without a [ProfileCubit] above [context] (some tests build the sign-in
/// pages alone).
Future<void> offerProfileAfterSignIn(BuildContext context) async {
  final ProfileCubit profiles;
  try {
    profiles = context.read<ProfileCubit>();
  } catch (_) {
    return;
  }
  final state = await settledProfile(profiles);
  if (!context.mounted || !state.loaded || state.profile.isComplete) return;
  await Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => const ProfileEditPage(completingSignIn: true),
    ),
  );
}
