import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/layout/shell_scope.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_bottom_nav.dart';

/// Hosts the five primary destinations.
///
/// Phones get the floating bottom bar; screens 840 px and wider get a side
/// rail. Each tab keeps its own navigation stack, so returning to a tab
/// restores exactly where the user left it.
class MainShell extends StatelessWidget {
  const MainShell({
    super.key,
    required this.navigationShell,
    required this.children,
  });

  final StatefulNavigationShell navigationShell;
  final List<Widget> children;

  static const double railBreakpoint = 840;

  void _onSelect(int index) {
    navigationShell.goBranch(
      index,
      // Tapping the active tab returns it to its root screen.
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final useRail = media.size.width >= railBreakpoint;
    final stack = FadeIndexedStack(
      index: navigationShell.currentIndex,
      children: children,
    );

    if (useRail) {
      final contentWidth = media.size.width - PremiumNavigationRail.width;
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppTheme.darkStatusBar,
        child: Scaffold(
          body: Row(
            children: [
              PremiumNavigationRail(
                index: navigationShell.currentIndex,
                onSelect: _onSelect,
              ),
              Expanded(
                // Pages size themselves from MediaQuery; give them the
                // content area rather than the full screen.
                child: MediaQuery(
                  data: media.copyWith(
                    size: Size(contentWidth, media.size.height),
                  ),
                  child: ShellScope(
                    bottomClearance: 0,
                    usesRail: true,
                    child: stack,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final keyboardOpen = media.viewInsets.bottom > 0;
    final clearance =
        PremiumBottomNavigation.occupiedHeight(media.viewPadding.bottom) + 24;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.darkStatusBar,
      child: Scaffold(
        extendBody: true,
        resizeToAvoidBottomInset: false,
        body: ShellScope(
          bottomClearance: clearance,
          usesRail: false,
          child: stack,
        ),
        bottomNavigationBar: IgnorePointer(
          ignoring: keyboardOpen,
          child: AnimatedSlide(
            duration: AppMotion.medium,
            curve: AppMotion.standard,
            offset: keyboardOpen ? const Offset(0, 1.4) : Offset.zero,
            child: AnimatedOpacity(
              duration: AppMotion.fast,
              opacity: keyboardOpen ? 0 : 1,
              child: PremiumBottomNavigation(
                index: navigationShell.currentIndex,
                onSelect: _onSelect,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// IndexedStack that keeps every branch alive (scroll position, filters…)
/// while cross-fading and gently lifting the incoming tab.
class FadeIndexedStack extends StatefulWidget {
  const FadeIndexedStack({
    super.key,
    required this.index,
    required this.children,
  });

  final int index;
  final List<Widget> children;

  @override
  State<FadeIndexedStack> createState() => _FadeIndexedStackState();
}

class _FadeIndexedStackState extends State<FadeIndexedStack>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
    value: 1,
  );

  @override
  void didUpdateWidget(covariant FadeIndexedStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(0, 0.012),
          end: Offset.zero,
        ).animate(curved),
        child: IndexedStack(
          index: widget.index,
          children: [
            for (var i = 0; i < widget.children.length; i++)
              TickerMode(enabled: i == widget.index, child: widget.children[i]),
          ],
        ),
      ),
    );
  }
}
