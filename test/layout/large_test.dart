// Lays out every route on the large device class and fails on any
// overflow or exception. Run: flutter test test/layout
import '../support/all_routes.dart';
import '../support/test_app.dart';

void main() => layoutTestsFor(phones[2]);
