// Live check of FirebaseAuthRepository against the real Firebase project.
//
// Creates a throwaway account on an @example.com address (a reserved domain
// with no mailbox, so the verification and reset emails go nowhere), runs
// every email/password flow, then deletes the account.
//
// Android/iOS device or emulator:
//   flutter test integration_test/firebase_auth_live_test.dart -d <device-id>
// Chrome (needs a chromedriver matching your Chrome, running on port 4444):
//   flutter drive --driver=test_driver/integration_test.dart \
//     --target=integration_test/firebase_auth_live_test.dart -d chrome
//
// Google Sign-In needs a person to pick an account, so it's checked by hand
// (see README, "Authentication").
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_agricultural_app/data/auth/auth_failure.dart';
import 'package:flutter_agricultural_app/data/auth/auth_user.dart';
import 'package:flutter_agricultural_app/data/auth/firebase_auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

Matcher failsWith(AuthErrorKind kind) =>
    throwsA(isA<AuthFailure>().having((f) => f.kind, 'kind', kind));

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final stamp = DateTime.now().millisecondsSinceEpoch;
  final email = 'growledger.qa+$stamp@example.com';
  const password = 'Harvest2026';
  const fullName = 'QA Farmer';
  late FirebaseAuthRepository repo;

  setUpAll(() async {
    await FirebaseAuthRepository.bootstrap();
    repo = FirebaseAuthRepository();
    await repo.signOut();
  });

  tearDownAll(() async {
    // Always remove the throwaway account, even if a step failed.
    try {
      if (FirebaseAuth.instance.currentUser?.email != email) {
        await repo.signInWithEmail(email: email, password: password);
      }
      await FirebaseAuth.instance.currentUser?.delete();
    } catch (_) {}
  });

  testWidgets('email/password lifecycle on the live project', (tester) async {
    final events = <AuthUser?>[];
    final sub = repo.userChanges().listen(events.add);
    addTearDown(sub.cancel);

    // 1. Create an account; the user is created and signed in.
    await repo.signUpWithEmail(
      fullName: fullName,
      email: email,
      password: password,
    );
    final created = repo.currentUser!;
    expect(created.email, email);
    // 2. The display name is saved on the Firebase profile.
    expect(created.displayName, fullName);
    expect(created.hasPasswordSignIn, isTrue);
    expect(created.emailVerified, isFalse);
    expect(created.needsEmailVerification, isTrue);

    // 3. The verification email is accepted by Firebase.
    await repo.sendEmailVerification();

    // 4. Reloading from the server keeps the name; still unverified.
    final reloaded = (await repo.reloadUser())!;
    expect(reloaded.uid, created.uid);
    expect(reloaded.displayName, fullName);
    expect(reloaded.emailVerified, isFalse);

    // 5. Sign out.
    await repo.signOut();
    expect(repo.currentUser, isNull);

    // 6. Wrong password and unknown email fail the same way.
    await expectLater(
      repo.signInWithEmail(email: email, password: 'Wrong-pass-1'),
      failsWith(AuthErrorKind.invalidCredentials),
    );
    await expectLater(
      repo.signInWithEmail(
        email: 'nobody-$stamp@example.com',
        password: password,
      ),
      failsWith(AuthErrorKind.invalidCredentials),
    );

    // 7. Malformed email.
    await expectLater(
      repo.signInWithEmail(email: 'not-an-email', password: password),
      failsWith(AuthErrorKind.invalidEmail),
    );

    // 8. Registering the same email again is refused.
    await expectLater(
      repo.signUpWithEmail(
        fullName: fullName,
        email: email,
        password: password,
      ),
      failsWith(AuthErrorKind.emailAlreadyInUse),
    );

    // 9. A weak password is refused (no account is created).
    await expectLater(
      repo.signUpWithEmail(
        fullName: fullName,
        email: 'weak-$stamp@example.com',
        password: '123',
      ),
      failsWith(AuthErrorKind.weakPassword),
    );

    // 10. Sign in with the right password restores the same account.
    await repo.signInWithEmail(email: email, password: password);
    expect(repo.currentUser?.uid, created.uid);
    expect(repo.currentUser?.displayName, fullName);

    // 11. Password reset email is accepted.
    await repo.sendPasswordResetEmail(email);

    // 12. The session stream reported sign-ins and sign-outs.
    await tester.pump(const Duration(milliseconds: 200));
    expect(events.any((u) => u?.uid == created.uid), isTrue);
    expect(events.contains(null), isTrue);
  });
}
