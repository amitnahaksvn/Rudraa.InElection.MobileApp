import 'dart:async';

import 'core/notifications/alerts_prompt.dart';
import 'core/analytics/analytics.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/localization/app_localizations.dart';
import 'core/localization/locale_cubit.dart';
import 'core/localization/remote_strings.dart';
import 'core/navigation/app_shell.dart';
import 'core/network/api_client.dart';
import 'core/storage/offline_feed_cache.dart';
import 'core/storage/onboarding_storage.dart';
import 'core/theme/app_theme.dart';
import 'core/update/app_update.dart';
import 'core/widgets/civic_widgets.dart';
import 'features/auth/data/repositories/auth_repository.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/auth/presentation/bloc/auth_state.dart';
import 'features/reels/presentation/bloc/reel_event.dart';
import 'features/onboarding/presentation/pages/onboarding_flow.dart';
import 'features/profile/data/profile_repository.dart';
import 'features/profile/presentation/cubit/profile_cubit.dart';
import 'features/news/data/repositories/news_interaction_repository.dart';
import 'features/news/data/repositories/news_repository.dart';
import 'features/news/presentation/deep_link_listener.dart';
import 'features/news/presentation/pages/news_feed_page.dart';
import 'features/reels/presentation/bloc/reel_bloc.dart';
import 'features/reels/presentation/bloc/reel_state.dart';
import 'core/branding/app_brand.dart';
import 'core/widgets/tablet_frame.dart';

class InElectionApp extends StatefulWidget {
  const InElectionApp({super.key});

  /// A shared link is pushed from outside the widget tree, so the navigator it
  /// lands on has to be reachable without a [BuildContext].
  static final navigatorKey = GlobalKey<NavigatorState>();

  @override
  State<InElectionApp> createState() => _InElectionAppState();
}

class _InElectionAppState extends State<InElectionApp> {
  static final navigatorKey = InElectionApp.navigatorKey;

  /// Tells the bottom menu which tab the route stack is in. One per app, so a
  /// rebuilt app starts from its own, empty stack.
  final tabObserver = AppTabObserver();

  @override
  void initState() {
    super.initState();
    RemoteStrings.changes.addListener(_relabel);
    tabObserver.activeTab.addListener(_reportTab);
    if (OnboardingStorage.onboardingComplete) {
      _reportTab();
    } else {
      Analytics.screen('onboarding');
    }
  }

  void _reportTab() => Analytics.bottomTab(tabObserver.activeTab.value);

  @override
  void dispose() {
    tabObserver.activeTab.removeListener(_reportTab);
    RemoteStrings.changes.removeListener(_relabel);
    super.dispose();
  }

  /// Labels the API corrected (or a language it added) show at once.
  void _relabel() {
    if (mounted) setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) => relabelAll(context));
  }

  @override
  Widget build(BuildContext context) {
    const apiClient = ApiClient(timeout: Duration(seconds: 30));

    return MultiBlocProvider(
      providers: [
        BlocProvider(create: (_) => AuthBloc(AuthRepository(apiClient))),
        BlocProvider(
          create: (_) =>
              ReelBloc(NewsRepository(), NewsInteractionRepository(apiClient)),
        ),
        BlocProvider(create: (_) => LocaleCubit()),
        BlocProvider(
          lazy: false,
          create: (_) => ProfileCubit(ProfileRepository(apiClient))..load(),
        ),
      ],
      // The news comes in the chosen language too, so a change reloads the
      // feed; everything else fetches afresh when it is next opened.
      child: BlocConsumer<LocaleCubit, Locale>(
        listener: (context, locale) {
          unawaited(OfflineFeedCache.clearAll());
          context.read<ReelBloc>()
            ..add(const ReelLeftTabsExpired())
            ..add(const ReelNewsRequested());
          // Labels read through tr() do not depend on Localizations, so
          // nothing would ask them to rebuild: rebuild every widget once.
          WidgetsBinding.instance.addPostFrameCallback(
            (_) => relabelAll(context),
          );
        },
        builder: (context, locale) {
          return BlocBuilder<ReelBloc, ReelState>(
            buildWhen: (prev, curr) => prev.themeMode != curr.themeMode,
            builder: (context, reelState) {
              return MaterialApp(
                builder: (context, child) =>
                    AnnotatedRegion<SystemUiOverlayStyle>(
                      value:
                          (Theme.of(context).brightness == Brightness.dark
                                  ? SystemUiOverlayStyle.light
                                  : SystemUiOverlayStyle.dark)
                              .copyWith(
                                statusBarColor: Colors.transparent,
                                systemNavigationBarColor: civicColors(
                                  context,
                                ).bg,
                              ),
                      child: TabletFrame(
                        background: civicColors(context).bg,
                        child: AppShell(
                          navigatorKey: navigatorKey,
                          observer: tabObserver,
                          child: child!,
                        ),
                      ),
                    ),
                title: kAppName,
                navigatorKey: navigatorKey,
                navigatorObservers: [tabObserver],
                debugShowCheckedModeBanner: false,
                theme: AppTheme.light(),
                darkTheme: AppTheme.dark(),
                themeMode: reelState.themeMode,
                // The labels follow [locale] whatever it is; Material's own
                // (date pickers, text selection) fall back to English for a
                // language the API added that Flutter has no translations for.
                locale: GlobalMaterialLocalizations.delegate.isSupported(locale)
                    ? locale
                    : const Locale('en'),
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: const [
                  AppLocalizations.delegate,
                  GlobalMaterialLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                ],
                home: DeepLinkListener(
                  navigatorKey: navigatorKey,
                  child: AlertsPromptHost(
                    navigatorKey: navigatorKey,
                    child: AppUpdateHost(
                      navigatorKey: navigatorKey,
                      child: const _AuthGate(),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listenWhen: (previous, current) =>
          previous.status != current.status &&
          (previous.status == AuthStatus.authenticated ||
              current.status == AuthStatus.authenticated),
      listener: (context, state) {
        // Followed stories follow the session themselves (StoryFollows).
        if (state.status != AuthStatus.authenticated) {
          context.read<ReelBloc>().add(const ReelInteractionsRequested());
        }
      },
      child: OnboardingStorage.onboardingComplete
          ? const NewsFeedPage()
          : OnboardingFlow(includeIntro: !OnboardingStorage.introSeen),
    );
  }
}
