// lib/main.dart  — v6 (Splash matches brand reference: pin-mark logo,
// AXION / TRACK / TECHNOLOGY lockup, two-tone tagline, animated route
// illustration with truck + pin, step indicator footer)
//
// v6 adds Android TV support: orientation locking is skipped on TV, and the
// whole app is wrapped in TvViewport so every route picks up the larger
// 10-foot type scale. See lib/utils/tv.dart.
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'services/app_state.dart';
import 'utils/theme.dart';
import 'utils/tv.dart';
import 'screens/login_screen.dart';
import 'screens/home_screen.dart';
import 'screens/settings_screen.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';
import 'services/push_notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Firebase — Android/iOS/macOS only.
  //
  // firebase_core has no Windows implementation, so calling initializeApp on a
  // desktop build throws before the first frame and the app dies on a red
  // screen. Everything Firebase powers (push notifications) is mobile-only, so
  // skipping it on desktop costs nothing and lets the same source run under
  // `flutter run -d windows` for TV-layout testing.
  final supportsFirebase = defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;
  if (supportsFirebase) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    // Initialize the Push Notification background handler
    PushNotificationService.initializeBackgroundHandler();

    // Crash telemetry. Enabled only after Firebase init succeeded, and
    // guarded: a Crashlytics misconfiguration must never be the reason the
    // app dies on a red screen before the first frame.
    try {
      await FirebaseCrashlytics.instance
          .setCrashlyticsCollectionEnabled(!kDebugMode);
      // Route framework and uncaught platform errors into Crashlytics so we
      // actually see the production failures instead of only a user report.
      final crashlytics = FirebaseCrashlytics.instance;

      final priorOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        crashlytics.recordFlutterFatalError(details);
        priorOnError?.call(details);
      };

      PlatformDispatcher.instance.onError = (error, stack) {
        crashlytics.recordError(error, stack, fatal: true);
        return false;
      };
    } catch (e) {
      debugPrint('[Crashlytics] disabled: $e');
    }
  }

  // Probe for Android TV *before* touching orientation. TV panels are
  // landscape-only; leaving a portrait lock in place there produces a rotated
  // or clipped UI on most boxes.
  final isTv = await TvPlatform.probe();
  if (!isTv) {
    SystemChrome.setPreferredOrientations(
        [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
  } else {
    // Let the TV decide the orientation rather than pinning one.
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
  }

  runApp(
    ChangeNotifierProvider(create: (_) => AppState(), child: const AxionTrackApp()),
  );
}

/// Global navigator key so non-widget code (AppState) can react to a session
/// that expired mid-flight by routing back to the login screen. Without this,
/// a 401 was invisible: the only place `AppState.error` is rendered is
/// LoginScreen, so an expired token left the user staring at a frozen dashboard.
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

class AxionTrackApp extends StatelessWidget {
  const AxionTrackApp({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    // Redirect to login once the token is rejected. Deferred to the end of the
    // frame because this runs during build, and pushing a route from build is
    // illegal.
    if (state.sessionExpired) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final nav = navigatorKey.currentState;
        if (nav == null) return;
        nav.pushNamedAndRemoveUntil('/login', (route) => false);
        state.acknowledgeSessionExpiry();
      });
    }

    return MaterialApp(
      title: 'Axion Track',
      navigatorKey: navigatorKey,
      theme: AppTheme.theme,
      darkTheme: AppTheme.darkTheme,
      themeMode: state.themeMode,
      debugShowCheckedModeBanner: false,
      // MaterialApp.builder runs inside the MediaQuery that WidgetsApp
      // installs, so overriding it here applies to every route — home and
      // anything pushed on top of it.
      builder: (context, child) => TvViewport(child: child ?? const SizedBox.shrink()),
      home: const _SplashRouter(),
      routes: {
        '/login': (_) => const LoginScreen(),
        '/home':  (_) => const HomeScreen(),
        '/settings': (_) => const SettingsScreen(),
      },
    );
  }
}

class _SplashRouter extends StatefulWidget {
  const _SplashRouter();
  @override
  State<_SplashRouter> createState() => _SplashRouterState();
}

/// Brand splash. Shown only for as long as startup actually takes (prefs
/// load + optional biometric unlock + session restore) — there is no
/// artificial delay. Navy to match the native launch screen, so there is no
/// flash between the two.
class _SplashRouterState extends State<_SplashRouter> {
  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final state = context.read<AppState>();

    // Wait for persisted prefs (rememberMe, biometricEnabled, etc.) to
    // finish loading before deciding how to proceed — these load async and
    // aren't guaranteed ready yet just because the widget built.
    await state.ready;

    bool loggedIn = false;
    if (state.rememberMe) {
      // Skip the biometric gate on TV — there is no fingerprint hardware, and
      // gating auto-login behind a prompt that can never succeed would lock
      // the user out of the app entirely.
      if (!state.tvMode && state.biometricEnabled && state.biometricAvailable) {
        // Gate the stored session behind a biometric scan. On failure or
        // cancellation, fall through to manual login WITHOUT touching the
        // stored token, so the next successful scan can still resume it.
        final unlocked = await state.authenticateWithBiometrics(reason: 'Unlock Axion Track');
        if (unlocked) loggedIn = await state.tryAutoLogin();
      } else {
        loggedIn = await state.tryAutoLogin();
      }
    }

    if (!mounted) return;
    Navigator.pushReplacementNamed(context, loggedIn ? '/home' : '/login');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.navy,
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Semantics(
              label: 'Axion Track',
              image: true,
              child: Image.asset('assets/branding/logo.png',
                  width: 160, fit: BoxFit.contain, excludeFromSemantics: true),
            ),
            const SizedBox(height: AppSpacing.lg),
            const Text('Axion Track',
              style: TextStyle(fontSize: AppType.h1, fontWeight: FontWeight.w700,
                color: AppColors.text1Dark, fontFamily: 'Inter')),
            const SizedBox(height: AppSpacing.xs),
            const Text('Fleet tracking & management',
              style: TextStyle(fontSize: AppType.secondary, color: AppColors.text3Dark, fontFamily: 'Inter')),
            const SizedBox(height: AppSpacing.xl),
            const SizedBox(
              width: AppIconSize.lg, height: AppIconSize.lg,
              child: CircularProgressIndicator(strokeWidth: 2.4, color: AppColors.brightBlue),
            ),
          ]),
        ),
      ),
    ),
  );
}
