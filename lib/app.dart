import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'state/account_state.dart';
import 'state/app_state.dart';
import 'state/auth_state.dart';
import 'state/location_state.dart';

class GrowLedgerApp extends ConsumerStatefulWidget {
  const GrowLedgerApp({super.key, this.initialLocation = Routes.splash});

  final String initialLocation;

  @override
  ConsumerState<GrowLedgerApp> createState() => _GrowLedgerAppState();
}

class _GrowLedgerAppState extends ConsumerState<GrowLedgerApp> {
  /// Mirrors [authProvider] for the router, which re-runs its guard each
  /// time this changes (sign-in, sign-out, email verified).
  late final ValueNotifier<AuthSession> _session = ValueNotifier(
    ref.read(authProvider),
  );

  /// Mirrors [accountStatusProvider]: farm setup finished, or still loading.
  late final ValueNotifier<AccountStatus> _account = ValueNotifier(
    ref.read(accountStatusProvider),
  );

  /// Mirrors [locationGateProvider]: the post-login location step is open.
  late final ValueNotifier<bool> _locationGate = ValueNotifier(false);

  late final GoRouter _router = createRouter(
    initialLocation: widget.initialLocation,
    session: _session,
    account: _account,
    locationGate: _locationGate,
  );

  @override
  void initState() {
    super.initState();
    ref.listenManual(authProvider, (_, next) => _session.value = next);
    ref.listenManual(accountStatusProvider, (_, next) => _account.value = next);
    ref.listenManual(locationGateProvider, (_, next) {
      _locationGate.value = next;
    });
    // Location step: right after signing in, and quietly (no prompt) when
    // the app reopens with a saved session.
    final location = ref.read(deviceLocationProvider.notifier);
    if (ref.read(authProvider).status == AuthStatus.signedIn) {
      // After the first frame: providers can't change while building.
      Future.microtask(() => location.start(freshLogin: false));
    }
    ref.listenManual(authProvider, (prev, next) {
      final was = prev?.status == AuthStatus.signedIn;
      final now = next.status == AuthStatus.signedIn;
      if (now && !was) {
        location.start(freshLogin: true);
      } else if (!now && was) {
        location.reset();
      }
    });
    // Farms are used on almost every screen and form: keep one live
    // listener for the whole session instead of starting one per screen.
    ref.listenManual(farmsStreamProvider, (_, _) {});
  }

  @override
  void dispose() {
    _router.dispose();
    _session.dispose();
    _account.dispose();
    _locationGate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'GrowLedger',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: appMessengerKey,
      theme: AppTheme.light(),
      themeMode: ThemeMode.light,
      routerConfig: _router,
      builder: (context, child) {
        // Respect the user's text size, but cap it so dense data layouts
        // stay intact on very large accessibility settings.
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: media.textScaler.clamp(
              minScaleFactor: 0.9,
              maxScaleFactor: 1.3,
            ),
          ),
          child: GestureDetector(
            // Tap anywhere outside a field to dismiss the keyboard.
            onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
            behavior: HitTestBehavior.translucent,
            child: child,
          ),
        );
      },
    );
  }
}
