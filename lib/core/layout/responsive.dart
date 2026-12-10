import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/app_spacing.dart';

/// Device classes the layouts adapt to.
enum SizeClass {
  /// Under 360 logical px wide: older or compact Android phones.
  compact,

  /// 360–599: the vast majority of phones.
  phone,

  /// 600–1023: large phones in landscape, small and medium tablets.
  tablet,

  /// 1024 and wider.
  wide,
}

/// Breakpoints and adaptive measurements. Everything is derived from the
/// width the page actually has, so a page inside the tablet navigation rail
/// adapts to its content area rather than the whole screen.
abstract final class Responsive {
  static const double compactMax = 360;
  static const double phoneMax = 600;
  static const double tabletMax = 1024;

  /// Content never stretches wider than this; it's centred instead.
  static const double maxContentWidth = 760;

  /// Forms read best at a narrower measure.
  static const double maxFormWidth = 560;

  static SizeClass classOf(double width) {
    if (width < compactMax) return SizeClass.compact;
    if (width < phoneMax) return SizeClass.phone;
    if (width < tabletMax) return SizeClass.tablet;
    return SizeClass.wide;
  }

  static double widthOf(BuildContext context) =>
      MediaQuery.sizeOf(context).width;

  static SizeClass of(BuildContext context) => classOf(widthOf(context));

  static bool isCompact(BuildContext context) =>
      of(context) == SizeClass.compact;

  static bool isTablet(BuildContext context) => widthOf(context) >= phoneMax;

  /// Horizontal gutter for the current width.
  static double gutterFor(double width) {
    if (width < compactMax) return 16;
    if (width < phoneMax) return AppSpacing.gutter;
    return 32;
  }

  static double gutter(BuildContext context) => gutterFor(widthOf(context));

  /// Horizontal padding that keeps content within [maxWidth] and centred.
  static double sidePaddingFor(double width, {double? maxWidth}) {
    final g = gutterFor(width);
    final max = maxWidth ?? maxContentWidth;
    return math.max(g, (width - max) / 2);
  }

  static double sidePadding(BuildContext context, {double? maxWidth}) =>
      sidePaddingFor(widthOf(context), maxWidth: maxWidth);

  /// Page insets: adaptive gutter, centred on wide screens.
  static EdgeInsets page(
    BuildContext context, {
    double top = 0,
    double bottom = 0,
    double? maxWidth,
  }) {
    final side = sidePadding(context, maxWidth: maxWidth);
    return EdgeInsets.fromLTRB(side, top, side, bottom);
  }

  /// Number of columns that fit [available] width with items no narrower
  /// than [minItemWidth].
  static int columnsFor(
    double available, {
    required double minItemWidth,
    double spacing = 12,
    int min = 1,
    int max = 4,
  }) {
    final n = ((available + spacing) / (minItemWidth + spacing)).floor();
    return n.clamp(min, max);
  }
}

extension ResponsiveContext on BuildContext {
  SizeClass get sizeClass => Responsive.of(this);
  bool get isCompactWidth => Responsive.isCompact(this);
  bool get isTabletWidth => Responsive.isTablet(this);
  double get gutter => Responsive.gutter(this);
  EdgeInsets get pagePadding => Responsive.page(this);
}

/// Lays children out in equal-width columns. The column count adapts to the
/// available width, so the same grid shows 2 tiles on a phone and 4 on a
/// tablet without any per-screen breakpoints.
class ResponsiveGrid extends StatelessWidget {
  const ResponsiveGrid({
    super.key,
    required this.children,
    this.minItemWidth = 150,
    this.spacing = 12,
    this.runSpacing,
    this.minColumns = 1,
    this.maxColumns = 4,
    this.equalHeight = false,
  });

  final List<Widget> children;
  final double minItemWidth;
  final double spacing;
  final double? runSpacing;
  final int minColumns;
  final int maxColumns;

  /// Stretches every tile in a row to the tallest one. Only enable for
  /// children that support intrinsic sizing (no LayoutBuilder inside).
  final bool equalHeight;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final cols = Responsive.columnsFor(
          c.maxWidth,
          minItemWidth: minItemWidth,
          spacing: spacing,
          min: minColumns,
          max: maxColumns,
        );
        final rows = <Widget>[];
        for (var i = 0; i < children.length; i += cols) {
          final cells = <Widget>[];
          for (var j = 0; j < cols; j++) {
            if (j > 0) cells.add(SizedBox(width: spacing));
            final k = i + j;
            cells.add(
              Expanded(
                child: k < children.length ? children[k] : const SizedBox(),
              ),
            );
          }
          Widget row = Row(
            crossAxisAlignment: equalHeight
                ? CrossAxisAlignment.stretch
                : CrossAxisAlignment.start,
            children: cells,
          );
          if (equalHeight) row = IntrinsicHeight(child: row);
          if (rows.isNotEmpty) {
            rows.add(SizedBox(height: runSpacing ?? spacing));
          }
          rows.add(row);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: rows,
        );
      },
    );
  }
}

/// Centres a child and limits its width on large screens.
class MaxWidth extends StatelessWidget {
  const MaxWidth({
    super.key,
    required this.child,
    this.maxWidth = Responsive.maxContentWidth,
  });

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
