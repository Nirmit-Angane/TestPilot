import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/widgets/session_video_player_card.dart';
import '../../shared/widgets/tp_scaffold.dart';

/// 42._video_clip_player — Plays the recording passed as the route argument.
class VideoClipPlayerScreen extends StatelessWidget {
  const VideoClipPlayerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final path = Get.arguments is String ? Get.arguments as String : '';

    return TpScaffold(
      showBack: true,
      title: 'Recording',
      // A clip that was deleted reads the same as one never made.
      body: path.isEmpty || !File(path).existsSync()
          ? Center(
              child: Text('No video for this bug', style: AppTypography.bodyMd),
            )
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.margin),
              children: <Widget>[SessionVideoPlayerCard(videoPath: path)],
            ),
    );
  }
}
