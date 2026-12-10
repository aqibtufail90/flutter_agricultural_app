import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/theme/app_theme.dart';
import 'data/auth/firebase_auth_repository.dart';
import 'features/splash/startup_error_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(AppTheme.darkStatusBar);
  try {
    await FirebaseAuthRepository.bootstrap();
  } catch (_) {
    // Firebase isn't configured for this platform or build.
    runApp(const StartupErrorApp());
    return;
  }
  runApp(const ProviderScope(child: GrowLedgerApp()));
}
