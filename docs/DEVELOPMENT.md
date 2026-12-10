# GrowLedger: developer notes

How the code is organised and how to work on it. For the project overview,
see the [README](../README.md); for where each module's data lives, see
[DATA_INTEGRATION.md](DATA_INTEGRATION.md).

## Structure

```
lib/
  core/
    ui.dart                 one import for screens: tokens, icons, widgets
    theme/                  colours, type scale, spacing, radius, shadows, motion
    layout/responsive.dart  breakpoints, adaptive gutters, ResponsiveGrid
    layout/shell_scope.dart space the floating nav bar needs (NavClearance)
    router/routes.dart      every path in the app
    router/app_router.dart  route tree (tabs, nested pages, full-screen forms)
    router/nav.dart         context.open(): push within a tab, switch tab across
    widgets/premium/        PremiumPage, FormPage, list tiles, hero/metric cards,
                            charts, search, filters, timeline, dialogs, toasts
  data/auth/                AuthRepository + FirebaseAuthRepository (the only
                            code that calls Firebase Auth / Google Sign-In),
                            AuthUser, AuthFailure (error → message mapping)
  data/models               domain models
  data/firestore            Firestore repositories, error mapping, offline writes
  data/catalog              bundled option lists (crops, regions, languages)
  state/auth_state.dart     AuthSession + AuthNotifier: the single auth listener
  state/                    Riverpod notifiers (in-memory, update instantly)
  core/router/auth_guard.dart  navigation guard (who may open which screen)
  features/<module>/        screens per module
```

## Navigation

Five tabs: **Home, Farms, Activities, Reports, Profile**. Phones get a floating
bottom bar; screens ≥ 840 px get a side rail. Each tab keeps its own stack.

* Browsing pages live under their tab (`/home/inventory/items/:id`,
  `/farms/:farmId/fields/:fieldId`, …) so the bar stays visible.
* Create/edit flows (`/farm/new`, `/inventory/:id/stock/in`, …) open above the
  tabs, without the bar.
* Home links to every module: Finance, Crops, Inventory, Workforce, Equipment,
  Irrigation, Marketplace, Market prices, Weather.

## Authentication

Firebase project **agricultural-app-24479**, configured with the FlutterFire
CLI (`lib/firebase_options.dart`, `android/app/google-services.json`,
`firebase.json`). Providers enabled in the console: **Email/Password** and
**Google**.

Flow:

```
launch ─ Firebase restores the saved session ─ splash
  ├─ signed out ───────────── onboarding → welcome → sign in / sign up
  ├─ password, unverified ─── /verify-email (polls every 5 s and on resume)
  └─ signed in ────────────── /home   (new accounts: /setup/profile first)
```

* `main()` calls `FirebaseAuthRepository.bootstrap()` (initialise Firebase and
  wait for the restored session) before `runApp`. If Firebase can't start, a
  "couldn't start" screen is shown instead.
* `AuthNotifier` (`authProvider`) is the only subscriber to Firebase's
  `userChanges()`. Screens call its methods (`signInWithEmail`,
  `signUpWithEmail`, `signInWithGoogle`, `sendPasswordResetEmail`,
  `resendVerificationEmail`, `checkEmailVerified`, `signOut`) and catch
  `AuthFailure`, whose `message` is user-ready. One request runs at a time.
* The router re-runs `authRedirect` whenever the session changes, so signing
  in, verifying or signing out moves the user without explicit navigation.
* Sessions persist across restarts (Firebase stores them in the Keychain /
  Android storage / IndexedDB). The app never stores passwords or tokens.

### Platform setup

| Platform | Status |
| --- | --- |
| Android | `google-services.json` + Gradle plugin. Google Sign-In reads the web client ID from it (`default_web_client_id`). The **debug** keystore SHA-1 (`FC:69:E5:…:AB:F9`) is registered. **Release builds need their own SHA-1 (and Play App Signing SHA-1) added in Firebase Console → Project settings → Android app, then re-download `google-services.json`.** |
| iOS | Uses `firebase_options.dart` (no plist needed). `Info.plist` has the reversed iOS client ID URL scheme for Google Sign-In. Deployment target raised to **iOS 15.0** (required by Firebase). Bundle ID `com.example.flutterAgriculturalApp` matches the Firebase iOS app. |
| Web | Works; Google uses a pop-up. Add any production domain under Authentication → Settings → Authorized domains. |
| Windows/macOS/Linux | Not targeted. Google Sign-In is unavailable on Windows/Linux (the button explains this). |

If you change the application ID / bundle ID, register the new app in
Firebase and rerun `flutterfire configure`.

### Testing auth

```bash
flutter test test/auth_test.dart     # guard, errors, session, every screen flow
# Live check against the real project (creates and deletes a throwaway
# @example.com account). On a device/emulator:
flutter test integration_test/firebase_auth_live_test.dart -d <device-id>
```

Google Sign-In needs a person to choose an account, so check it by hand on a
device: Sign in → Continue with Google → pick an account → dashboard (or farm
setup for a first-time account); Profile → Sign out → Welcome; sign in with
Google again → the account picker shows.

## Building screens

```dart
import '../../core/ui.dart';

PremiumPage(
  eyebrow: 'Inventory',
  title: 'Low stock',
  children: [ /* Section, ListCard, MetricGrid, … */ ],
);
```

Use `Responsive.sidePadding(context)` for custom slivers, `ResponsiveGrid` for
anything multi-column, and `context.open(Routes.x)` to navigate.

## Tests

```bash
flutter analyze
flutter test                     # behaviour + every route on 7 device sizes
flutter test test/layout         # layout sweep only (320 → 1024 px)
```

Screenshots for review (Git Bash on Windows needs `MSYS_NO_PATHCONV=1`, or the
leading `/` of routes is rewritten into a Windows path):

```bash
MSYS_NO_PATHCONV=1 SCREENSHOT_DIR=out SHOT_ROUTES="home=/home,fin=/home/finance" \
  SHOT_DEVICES=standard,compact,tablet flutter test test/route_shots_test.dart
SCREENSHOT_DIR=out flutter test test/onboarding_shots_test.dart
```

Manrope has no glyphs for symbols such as ★ → ≤ ↑ ↓; use words or Phosphor
icons instead so text never falls back to another font.
