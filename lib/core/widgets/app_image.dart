import 'package:flutter/material.dart';

import '../../data/models/models.dart';
import '../icons/phosphor_icons.dart';
import '../theme/app_colors.dart';
import 'illustrations/crop_art.dart';

/// Local photograph with a soft fade-in, memory-friendly decoding and an
/// elegant branded fallback if the asset can't be decoded.
class AppImage extends StatelessWidget {
  const AppImage(
    this.asset, {
    super.key,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.borderRadius,
    this.decodeWidth,
    this.semanticLabel,
  });

  final String asset;
  final BoxFit fit;
  final Alignment alignment;
  final BorderRadius? borderRadius;

  /// Logical width hint used to decode a smaller bitmap for thumbnails.
  final double? decodeWidth;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2;
    Widget image = Image.asset(
      asset,
      fit: fit,
      alignment: alignment,
      width: double.infinity,
      height: double.infinity,
      cacheWidth: decodeWidth == null ? null : (decodeWidth! * dpr).round(),
      semanticLabel: semanticLabel,
      excludeFromSemantics: semanticLabel == null,
      gaplessPlayback: true,
      frameBuilder: (context, child, frame, wasSync) {
        if (wasSync) return child;
        return AnimatedOpacity(
          opacity: frame == null ? 0 : 1,
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOut,
          child: child,
        );
      },
      errorBuilder: (context, error, stack) => const ImageFallback(),
    );
    if (borderRadius != null) {
      image = ClipRRect(borderRadius: borderRadius!, child: image);
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.lightGreen,
        borderRadius: borderRadius,
      ),
      child: image,
    );
  }
}

/// Branded placeholder shown when imagery is unavailable.
class ImageFallback extends StatelessWidget {
  const ImageFallback({super.key, this.icon = PhosphorIconsRegular.plant});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.lightGreen, AppColors.mint],
        ),
      ),
      alignment: Alignment.center,
      child: Icon(
        icon,
        size: 32,
        color: AppColors.primary.withValues(alpha: 0.6),
      ),
    );
  }
}

/// Shows a crop's photograph, or its painted illustration when it has none.
class CropImage extends StatelessWidget {
  const CropImage({
    super.key,
    required this.crop,
    this.borderRadius,
    this.decodeWidth,
  });

  final CropType crop;
  final BorderRadius? borderRadius;
  final double? decodeWidth;

  @override
  Widget build(BuildContext context) {
    if (crop.image != null) {
      return AppImage(
        crop.image!,
        borderRadius: borderRadius,
        decodeWidth: decodeWidth,
        semanticLabel: crop.name,
      );
    }
    final art = Semantics(
      label: crop.name,
      image: true,
      child: CropArtView(art: crop.art!),
    );
    return borderRadius == null
        ? art
        : ClipRRect(borderRadius: borderRadius!, child: art);
  }
}
