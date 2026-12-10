import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../icons/phosphor_icons.dart';
import '../../layout/responsive.dart';
import '../../layout/shell_scope.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_motion.dart';
import '../../theme/app_shadows.dart';
import '../../theme/app_typography.dart';
import '../app_bottom_nav.dart';
import '../app_buttons.dart';
import '../app_header.dart';

/// The standard page used by every list, overview and detail screen.
///
/// * A slim pinned bar with a back button and actions. The page title
///   fades into the bar once the large title has scrolled away.
/// * A large editorial title block with an optional green eyebrow.
/// * Content centred and capped at [Responsive.maxContentWidth] so it
///   never stretches on tablets.
/// * The right bottom spacing for the floating navigation bar, or for the
///   safe area when the page is shown full-screen.
class PremiumPage extends StatefulWidget {
  const PremiumPage({
    super.key,
    required this.title,
    this.subtitle,
    this.eyebrow,
    this.actions = const [],
    this.children = const [],
    this.slivers = const [],
    this.header,
    this.filters,
    this.bottomBar,
    this.floatingAction,
    this.onRefresh,
    this.showBack,
    this.maxWidth,
    this.backgroundColor = AppColors.background,
  });

  final String title;
  final String? subtitle;

  /// Small uppercase label above the title, e.g. the module name.
  final String? eyebrow;
  final List<Widget> actions;

  /// Box widgets laid out in a padded column under the title.
  final List<Widget> children;

  /// Extra slivers appended after [children], for long or lazy lists. They
  /// are responsible for their own horizontal padding (see
  /// [Responsive.page]).
  final List<Widget> slivers;

  /// Widget pinned directly under the title (search, filters…).
  final Widget? header;

  /// Full-width row under the header, typically a [FilterBar] with
  /// `fullWidth: true` so its chips can scroll edge-to-edge.
  final Widget? filters;

  /// Sticky action area at the bottom (forms, detail CTAs).
  final Widget? bottomBar;
  final Widget? floatingAction;
  final Future<void> Function()? onRefresh;

  /// Defaults to showing a back button whenever the route can pop.
  final bool? showBack;
  final double? maxWidth;
  final Color backgroundColor;

  @override
  State<PremiumPage> createState() => _PremiumPageState();
}

class _PremiumPageState extends State<PremiumPage> {
  final _collapsed = ValueNotifier(false);

  @override
  void dispose() {
    _collapsed.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth == 0 && n.metrics.axis == Axis.vertical) {
      _collapsed.value = n.metrics.pixels > 44;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final side = Responsive.sidePadding(context, maxWidth: widget.maxWidth);
    final canPop =
        GoRouter.maybeOf(context)?.canPop() ?? Navigator.of(context).canPop();
    final showBack = widget.showBack ?? canPop;
    final compact = Responsive.isCompact(context);

    Widget scroll = CustomScrollView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: [
        SliverAppBar(
          pinned: true,
          automaticallyImplyLeading: false,
          backgroundColor: widget.backgroundColor,
          surfaceTintColor: Colors.transparent,
          toolbarHeight: 60,
          titleSpacing: 0,
          title: Padding(
            padding: EdgeInsets.symmetric(horizontal: side),
            child: Row(
              children: [
                if (showBack) ...[
                  CircleIconButton(
                    icon: PhosphorIconsBold.arrowLeft,
                    tooltip: 'Back',
                    size: 42,
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: ValueListenableBuilder<bool>(
                    valueListenable: _collapsed,
                    builder: (context, collapsed, _) => AnimatedOpacity(
                      duration: AppMotion.fast,
                      opacity: collapsed ? 1 : 0,
                      child: Text(
                        widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.title.copyWith(fontSize: 17),
                      ),
                    ),
                  ),
                ),
                for (var i = 0; i < widget.actions.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  widget.actions[i],
                ],
              ],
            ),
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: ValueListenableBuilder<bool>(
              valueListenable: _collapsed,
              builder: (context, collapsed, _) => AnimatedOpacity(
                duration: AppMotion.fast,
                opacity: collapsed ? 1 : 0,
                child: const Divider(height: 1),
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(side, 6, side, 0),
          sliver: SliverToBoxAdapter(
            child: PageTitle(
              title: widget.title,
              subtitle: widget.subtitle,
              eyebrow: widget.eyebrow,
              compact: compact,
            ),
          ),
        ),
        if (widget.header != null)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(side, 18, side, 0),
            sliver: SliverToBoxAdapter(child: widget.header),
          ),
        if (widget.filters != null)
          SliverPadding(
            padding: const EdgeInsets.only(top: 14),
            sliver: SliverToBoxAdapter(child: widget.filters),
          ),
        if (widget.children.isNotEmpty)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(side, 20, side, 0),
            sliver: SliverList(
              delegate: SliverChildListDelegate(widget.children),
            ),
          ),
        ...widget.slivers,
        SliverToBoxAdapter(
          child: widget.bottomBar != null
              ? const SizedBox(height: 28)
              : const NavClearance(),
        ),
      ],
    );

    if (widget.onRefresh != null) {
      scroll = RefreshIndicator(
        color: AppColors.forest,
        backgroundColor: Colors.white,
        onRefresh: widget.onRefresh!,
        child: scroll,
      );
    }

    return Scaffold(
      backgroundColor: widget.backgroundColor,
      floatingActionButton: widget.floatingAction == null
          ? null
          : Padding(
              padding: EdgeInsets.only(
                bottom: widget.bottomBar != null
                    ? 0
                    : (ShellScope.maybeOf(context)?.usesRail == false
                          ? ShellScope.clearanceOf(context) - 20
                          : 0),
              ),
              child: widget.floatingAction,
            ),
      bottomNavigationBar: widget.bottomBar == null
          ? null
          : StickyActionBar(child: widget.bottomBar!),
      body: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: SafeArea(bottom: false, child: scroll),
      ),
    );
  }
}

/// Large page title block.
class PageTitle extends StatelessWidget {
  const PageTitle({
    super.key,
    required this.title,
    this.subtitle,
    this.eyebrow,
    this.compact = false,
    this.light = false,
  });

  final String title;
  final String? subtitle;
  final String? eyebrow;
  final bool compact;
  final bool light;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (eyebrow != null) ...[
          Eyebrow(eyebrow!, light: light),
          const SizedBox(height: 8),
        ],
        Text(
          title,
          style:
              (compact
                      ? AppTypography.h2.copyWith(fontSize: 24)
                      : AppTypography.h1)
                  .copyWith(color: light ? Colors.white : null),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 6),
          Text(
            subtitle!,
            style: AppTypography.bodyMuted.copyWith(
              color: light ? Colors.white.withValues(alpha: 0.82) : null,
            ),
          ),
        ],
      ],
    );
  }
}

/// Uppercase green label with a short leading rule.
class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key, this.light = false});

  final String text;
  final bool light;

  @override
  Widget build(BuildContext context) {
    final color = light ? AppColors.sprout : AppColors.primary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 16,
          height: 2,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(1),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            text.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.overline.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}

/// A titled block of content inside a page.
class Section extends StatelessWidget {
  const Section({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.actionLabel,
    this.onAction,
    this.trailing,
    this.top = 28,
  });

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget? trailing;
  final Widget child;
  final double top;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: title,
            subtitle: subtitle,
            actionLabel: actionLabel,
            onAction: onAction,
            trailing: trailing,
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

/// White bar pinned to the bottom of a page, above the safe area and the
/// keyboard, holding the page's primary actions.
class StickyActionBar extends StatelessWidget {
  const StickyActionBar({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final side = Responsive.sidePadding(
      context,
      maxWidth: Responsive.maxFormWidth,
    );
    final keyboard = media.viewInsets.bottom > 0;
    // Inside a tab, the floating navigation bar covers the bottom of the
    // screen: sit the actions just above it instead of underneath.
    final shell = ShellScope.maybeOf(context);
    final aboveNav = shell != null && !shell.usesRail && !keyboard;
    final bottom = keyboard
        ? 12.0
        : (aboveNav
              ? PremiumBottomNavigation.occupiedHeight(
                      media.viewPadding.bottom,
                    ) +
                    12
              : 12 + media.viewPadding.bottom);
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(top: BorderSide(color: AppColors.divider)),
        boxShadow: AppShadows.nav,
      ),
      padding: EdgeInsets.fromLTRB(side, 12, side, bottom),
      child: child,
    );
  }
}

/// Small round action for page headers.
class HeaderAction extends StatelessWidget {
  const HeaderAction({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.badge = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool badge;

  @override
  Widget build(BuildContext context) => CircleIconButton(
    icon: icon,
    tooltip: tooltip,
    size: 42,
    badge: badge,
    onPressed: onPressed,
  );
}
