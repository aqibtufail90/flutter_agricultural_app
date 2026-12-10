import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

/// The tab each top-level path segment belongs to.
const _branches = {'home', 'farms', 'activities', 'reports', 'profile'};

String? _branchOf(String location) {
  final segments = Uri.parse(location).pathSegments;
  if (segments.isEmpty) return null;
  return _branches.contains(segments.first) ? segments.first : null;
}

extension AppNavigation on BuildContext {
  /// Opens [location] the way a user expects:
  ///
  /// * within the current tab, the page is pushed, so Back returns here;
  /// * in another tab, that tab is selected and the page opens on its
  ///   stack (Back walks up that tab's hierarchy);
  /// * full-screen flows outside the tabs (forms) are pushed on top.
  void open(String location) {
    final router = GoRouter.of(this);
    final current = router.routerDelegate.currentConfiguration.uri.toString();
    final target = _branchOf(location);
    if (target == null || target == _branchOf(current)) {
      router.push(location);
    } else {
      router.go(location);
    }
  }
}

extension CloseForm on BuildContext {
  /// Closes the current page, or, when it was opened directly (a link or a
  /// browser refresh, so there is nothing to go back to), goes to [fallback].
  void closeOr(String fallback) {
    final router = GoRouter.of(this);
    router.canPop() ? router.pop() : router.go(fallback);
  }
}
