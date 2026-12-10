import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../utils/formatters.dart';

/// Circular profile photo, falling back to a branded monogram.
class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.name,
    this.photo,
    this.size = 44,
    this.ring = false,
  });

  final String name;
  final Uint8List? photo;
  final double size;
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final inner = ClipOval(
      child: SizedBox.square(
        dimension: size,
        child: photo != null
            ? Image.memory(photo!, fit: BoxFit.cover, gaplessPlayback: true)
            : DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF2FA35D), AppColors.forest],
                  ),
                ),
                child: Center(
                  child: Text(
                    Fmt.initials(name),
                    style: TextStyle(
                      fontFamily: 'Manrope',
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: size * 0.36,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
              ),
      ),
    );
    final avatar = Semantics(
      label: '$name profile photo',
      image: true,
      child: ring
          ? Container(
              padding: EdgeInsets.all(size * 0.045),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                border: Border.all(
                  color: AppColors.lightGreen,
                  width: size * 0.035,
                ),
              ),
              child: inner,
            )
          : inner,
    );
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 350),
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: ScaleTransition(
          scale: Tween(begin: 0.9, end: 1.0).animate(a),
          child: child,
        ),
      ),
      child: KeyedSubtree(key: ValueKey(photo?.length ?? name), child: avatar),
    );
  }
}
