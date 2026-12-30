import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Asks before an action that cannot be undone. Cancel is the default.
Future<bool> tpConfirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (BuildContext ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: <Widget>[
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(
            action,
            style: const TextStyle(color: AppColors.sevCritical),
          ),
        ),
      ],
    ),
  );
  return ok == true;
}
