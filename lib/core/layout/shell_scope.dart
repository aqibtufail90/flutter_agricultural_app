import 'package:flutter/widgets.dart';

/// Published by the main shell so pages inside a tab know how much space the
/// floating navigation bar takes. Pages pushed on the root navigator (forms,
/// full-screen flows) are outside the scope and get 0.
class ShellScope extends InheritedWidget {
  const ShellScope({
    super.key,
    required this.bottomClearance,
    required this.usesRail,
    required super.child,
  });

  /// Space to leave at the end of scrollable content so the last item can
  /// scroll clear of the floating bar.
  final double bottomClearance;

  /// True when the tablet navigation rail is used instead of the bottom bar.
  final bool usesRail;

  static ShellScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShellScope>();

  /// Bottom padding a scroll view should end with on this page.
  static double clearanceOf(BuildContext context) {
    final scope = maybeOf(context);
    if (scope != null && !scope.usesRail) return scope.bottomClearance;
    return MediaQuery.viewPaddingOf(context).bottom + 28;
  }

  @override
  bool updateShouldNotify(ShellScope oldWidget) =>
      bottomClearance != oldWidget.bottomClearance ||
      usesRail != oldWidget.usesRail;
}

/// Ends a scroll view with the right amount of space for the current page.
class NavClearance extends StatelessWidget {
  const NavClearance({super.key, this.extra = 0});

  final double extra;

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: ShellScope.clearanceOf(context) + extra);
}
