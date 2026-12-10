import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../icons/phosphor_icons.dart';
import '../theme/app_colors.dart';
import '../theme/app_motion.dart';
import '../theme/app_radius.dart';
import '../theme/app_typography.dart';
import 'brand.dart';
import 'pressable.dart';

class NavDestination {
  const NavDestination(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

const appDestinations = [
  NavDestination('Home', PhosphorIconsRegular.house, PhosphorIconsFill.house),
  NavDestination(
    'Farms',
    PhosphorIconsRegular.mapTrifold,
    PhosphorIconsFill.mapTrifold,
  ),
  NavDestination(
    'Activities',
    PhosphorIconsRegular.calendarCheck,
    PhosphorIconsFill.calendarCheck,
  ),
  NavDestination(
    'Reports',
    PhosphorIconsRegular.chartPieSlice,
    PhosphorIconsFill.chartPieSlice,
  ),
  NavDestination(
    'Profile',
    PhosphorIconsRegular.userCircle,
    PhosphorIconsFill.userCircle,
  ),
];

/// Muted green-grey used for inactive navigation items.
const _inactive = Color(0xFF8A9A90);

/// Floating bottom navigation.
///
/// A white, softly elevated capsule. Every destination keeps its label so
/// the bar is readable at a glance; the active one is marked by a mint
/// lozenge that slides between tabs and a short forest-green tick on the
/// top edge.
class PremiumBottomNavigation extends StatelessWidget {
  const PremiumBottomNavigation({
    super.key,
    required this.index,
    required this.onSelect,
  });

  final int index;
  final ValueChanged<int> onSelect;

  /// Height of the bar itself, excluding the outer margins.
  static const double barHeight = 68;

  /// Total vertical space the bar occupies for the given safe-area inset.
  static double occupiedHeight(double bottomSafeArea) =>
      barHeight + (bottomSafeArea > 0 ? bottomSafeArea : 12);

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final bottom = media.viewPadding.bottom;
    final width = media.size.width;
    final compact = width < 360;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        compact ? 10 : 16,
        0,
        compact ? 10 : 16,
        bottom > 0 ? bottom : 12,
      ),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Container(
            height: barHeight,
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: AppColors.border.withValues(alpha: 0.9),
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1A14532D),
                  blurRadius: 32,
                  offset: Offset(0, 12),
                ),
                BoxShadow(
                  color: Color(0x0A14251A),
                  blurRadius: 4,
                  offset: Offset(0, 1),
                ),
              ],
            ),
            child: LayoutBuilder(
              builder: (context, c) {
                final count = appDestinations.length;
                final itemW = c.maxWidth / count;
                const inset = 5.0;
                return Stack(
                  children: [
                    // Sliding mint lozenge behind the active item.
                    AnimatedPositioned(
                      duration: AppMotion.slow,
                      curve: AppMotion.emphasized,
                      left: index * itemW + inset,
                      top: 7,
                      bottom: 7,
                      width: itemW - inset * 2,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppColors.mint,
                          borderRadius: BorderRadius.circular(19),
                          border: Border.all(
                            color: AppColors.lightGreen,
                            width: 1,
                          ),
                        ),
                      ),
                    ),
                    // Short tick on the top edge.
                    AnimatedPositioned(
                      duration: AppMotion.slow,
                      curve: AppMotion.emphasized,
                      left: index * itemW + itemW / 2 - 11,
                      top: 0,
                      width: 22,
                      height: 3,
                      child: const DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppColors.forest,
                          borderRadius: BorderRadius.vertical(
                            bottom: Radius.circular(3),
                          ),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        for (var i = 0; i < count; i++)
                          SizedBox(
                            width: itemW,
                            child: _BarItem(
                              destination: appDestinations[i],
                              selected: i == index,
                              compact: compact,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                onSelect(i);
                              },
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _BarItem extends StatelessWidget {
  const _BarItem({
    required this.destination,
    required this.selected,
    required this.compact,
    required this.onTap,
  });

  final NavDestination destination;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.forest : _inactive;
    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedSwitcher(
              duration: AppMotion.medium,
              switchInCurve: AppMotion.standard,
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: ScaleTransition(
                  scale: Tween(begin: 0.82, end: 1.0).animate(a),
                  child: child,
                ),
              ),
              child: Icon(
                selected ? destination.selectedIcon : destination.icon,
                key: ValueKey(selected),
                size: compact ? 21 : 22,
                color: color,
              ),
            ),
            const SizedBox(height: 3),
            AnimatedDefaultTextStyle(
              duration: AppMotion.medium,
              style: AppTypography.micro.copyWith(
                fontSize: compact ? 9.5 : 10.5,
                letterSpacing: 0,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? AppColors.forest : _inactive,
              ),
              child: Text(
                destination.label,
                maxLines: 1,
                overflow: TextOverflow.fade,
                softWrap: false,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Side navigation used on tablets and wide screens.
class PremiumNavigationRail extends StatelessWidget {
  const PremiumNavigationRail({
    super.key,
    required this.index,
    required this.onSelect,
  });

  final int index;
  final ValueChanged<int> onSelect;

  static const double width = 104;

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    return Container(
      width: width,
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(right: BorderSide(color: AppColors.border)),
      ),
      padding: EdgeInsets.only(
        top: padding.top + 20,
        bottom: padding.bottom + 20,
      ),
      child: Column(
        children: [
          const GrowLedgerMark(size: 44),
          const SizedBox(height: 32),
          for (var i = 0; i < appDestinations.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _RailItem(
                destination: appDestinations[i],
                selected: i == index,
                onTap: () {
                  HapticFeedback.selectionClick();
                  onSelect(i);
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });

  final NavDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        haptic: false,
        scale: 0.95,
        child: SizedBox(
          width: 80,
          child: Column(
            children: [
              AnimatedContainer(
                duration: AppMotion.medium,
                curve: AppMotion.standard,
                width: 60,
                height: 36,
                decoration: BoxDecoration(
                  color: selected ? AppColors.lightGreen : Colors.transparent,
                  borderRadius: AppRadius.brPill,
                ),
                child: Icon(
                  selected ? destination.selectedIcon : destination.icon,
                  size: 22,
                  color: selected ? AppColors.forest : _inactive,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                destination.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.micro.copyWith(
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? AppColors.forest : _inactive,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
