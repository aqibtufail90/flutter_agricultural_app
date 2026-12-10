import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/widgets/save_feedback.dart';
import '../../data/models/models.dart';
import '../../state/account_state.dart';

/// Applies [change] to the stored profile and saves it.
///
/// The screen updates straight away (Firestore applies the change to its
/// local copy first, even offline). Returns false, after telling the user,
/// if the save was refused.
Future<bool> updateProfile(
  BuildContext context,
  WidgetRef ref,
  UserProfile Function(UserProfile p) change,
) async {
  final repo = ref.read(profileRepositoryProvider);
  final current = ref.read(profileProvider).value;
  final outcome = await saveWithFeedback(context, () {
    if (repo == null || current == null) {
      throw const DataFailure(
        DataErrorKind.unavailable,
        'Your profile hasn\'t loaded yet. Please try again in a moment.',
      );
    }
    return repo.save(change(current));
  });
  return outcome != null;
}
