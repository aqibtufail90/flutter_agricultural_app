import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/icons/phosphor_icons.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_shadows.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/pressable.dart';
import '../../core/widgets/user_avatar.dart';

/// Photos larger than this (after resizing) are refused: the photo is kept
/// in the profile document, which Firestore limits to 1 MB.
const maxProfilePhotoBytes = 140 * 1024;

/// Avatar with camera badge. Picks a photo from the camera or gallery,
/// shrinks it to a small JPEG and hands it to [onChanged] (null = removed).
/// The owner decides when to save it.
class ProfilePhotoPicker extends StatelessWidget {
  const ProfilePhotoPicker({
    super.key,
    required this.name,
    required this.photo,
    required this.onChanged,
    this.size = 108,
  });

  final String name;
  final Uint8List? photo;
  final ValueChanged<Uint8List?> onChanged;
  final double size;

  Future<void> _pick(BuildContext context, ImageSource source) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 256,
        maxHeight: 256,
        imageQuality: 75,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.length > maxProfilePhotoBytes) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('That photo is too large. Try a different one.'),
          ),
        );
        return;
      }
      onChanged(bytes);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Couldn\'t open photos. Check camera and photo permissions.',
          ),
        ),
      );
    }
  }

  Future<void> _openSheet(BuildContext context) async {
    final hasPhoto = photo != null;
    final source = await showAppBottomSheet<Object>(
      context: context,
      title: 'Profile photo',
      subtitle: 'A clear photo helps your farm team recognise you.',
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetActionTile(
            icon: PhosphorIconsRegular.camera,
            title: 'Take a photo',
            onTap: () => Navigator.pop(context, ImageSource.camera),
          ),
          SheetActionTile(
            icon: PhosphorIconsRegular.image,
            title: 'Choose from gallery',
            onTap: () => Navigator.pop(context, ImageSource.gallery),
          ),
          if (hasPhoto)
            SheetActionTile(
              icon: PhosphorIconsRegular.trash,
              title: 'Remove photo',
              destructive: true,
              onTap: () => Navigator.pop(context, 'remove'),
            ),
        ],
      ),
    );
    if (!context.mounted || source == null) return;
    if (source == 'remove') {
      onChanged(null);
    } else if (source is ImageSource) {
      await _pick(context, source);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Pressable(
        onTap: () => _openSheet(context),
        semanticLabel: 'Change profile photo',
        child: SizedBox(
          width: size + 8,
          height: size + 8,
          child: Stack(
            children: [
              UserAvatar(name: name, photo: photo, size: size, ring: true),
              Positioned(
                right: 0,
                bottom: 2,
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.forest,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: AppShadows.card,
                  ),
                  child: const Icon(
                    PhosphorIconsFill.camera,
                    size: 16,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
