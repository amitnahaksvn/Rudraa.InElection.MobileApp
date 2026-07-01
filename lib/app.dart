import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'core/network/api_client.dart';
import 'core/storage/onboarding_storage.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/data/repositories/auth_repository.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/auth/presentation/bloc/auth_state.dart';
import 'features/auth/presentation/pages/phone_page.dart';
import 'features/onboarding/presentation/pages/language_page.dart';
import 'features/reels/presentation/bloc/reel_bloc.dart';
import 'features/reels/presentation/bloc/reel_state.dart';
import 'features/reels/presentation/pages/reels_page.dart';

class InElectionApp extends StatelessWidget {
  const InElectionApp({super.key});

  @override
  Widget build(BuildContext context) {
    final apiClient = ApiClient();

    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => AuthBloc(AuthRepository(apiClient)),
        ),
        BlocProvider(
          create: (_) => ReelBloc(),
        ),
      ],
      child: BlocBuilder<ReelBloc, ReelState>(
        buildWhen: (prev, curr) => prev.isDark != curr.isDark,
        builder: (context, reelState) {
          return MaterialApp(
            title: 'InElection',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: reelState.isDark ? ThemeMode.dark : ThemeMode.light,
            home: const _AuthGate(),
          );
        },
      ),
    );
  }
}

class _AuthGate extends StatelessWidget {
  const _AuthGate();

  /// The pre-auth landing page: brand-new users start the onboarding flow
  /// (language → welcome → phone); users who've already finished onboarding
  /// (e.g. after a logout) go straight to the phone screen.
  Widget _unauthenticatedStart() {
    return OnboardingStorage.onboardingComplete
        ? const PhonePage()
        : const LanguagePage();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state.status == AuthStatus.authenticated) {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const ReelsPage()),
            (_) => false,
          );
        }
        if (state.status == AuthStatus.unauthenticated) {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => _unauthenticatedStart()),
            (_) => false,
          );
        }
      },
      child: BlocBuilder<AuthBloc, AuthState>(
        builder: (context, state) {
          if (state.status == AuthStatus.authenticated) {
            return const ReelsPage();
          }
          return _unauthenticatedStart();
        },
      ),
    );
  }
}
