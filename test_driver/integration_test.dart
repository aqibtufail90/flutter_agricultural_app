// Host-side driver for running integration_test/ in a browser with
// `flutter drive`. Not needed on Android/iOS (use `flutter test -d`).
import 'package:integration_test/integration_test_driver.dart';

Future<void> main() => integrationDriver();
