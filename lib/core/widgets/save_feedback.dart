import 'package:flutter/material.dart';

import '../../data/firestore/data_failure.dart';

/// Runs [save] and reports failure in a snack bar. Returns the outcome, or
/// null when the save failed (the form stays open so nothing typed is lost).
Future<WriteOutcome?> saveWithFeedback(
  BuildContext context,
  Future<WriteOutcome> Function() save,
) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    return await save();
  } on DataFailure catch (e) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(e.message)));
    return null;
  }
}

/// [message], plus a note when the change is waiting for a connection.
String savedMessage(WriteOutcome outcome, String message) =>
    outcome == WriteOutcome.saved
    ? message
    : '$message Saved on this device; it will sync when you\'re back online.';
