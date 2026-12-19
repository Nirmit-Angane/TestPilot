import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/services/testpilot_state_service.dart';
import '../../features/test_execution/controllers/test_execution_controller.dart';
import '../../shared/widgets/session_video_player_card.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import '../../shared/widgets/tp_badges.dart';
import '../../shared/widgets/tp_buttons.dart';
import '../../shared/widgets/tp_cards.dart';
import '../../shared/widgets/tp_scaffold.dart';

/// 42._video_clip_player — Bug evidence video clip player with speed & steps drawer.
class VideoClipPlayerScreen extends StatefulWidget {
  const VideoClipPlayerScreen({super.key});

  @override
  State<VideoClipPlayerScreen> createState() => _VideoClipPlayerScreenState();
}

class _VideoClipPlayerScreenState extends State<VideoClipPlayerScreen> {
  bool _playing = false;
  double _progress = 0.77;
  bool _halfSpeed = true;
  bool _showSteps = false;

  @override
  Widget build(BuildContext context) {
    final argPath = Get.arguments is String ? Get.arguments as String : null;
    final recordedPath = argPath ??
        (Get.isRegistered<TestExecutionController>()
            ? Get.find<TestExecutionController>().recordedVideoPath.value
            : null);
    final bug = Get.find<TestPilotStateService>().activeBug;
    final clipTitle = recordedPath != null && recordedPath.isNotEmpty
        ? recordedPath.split(RegExp(r'[/\\]')).last
        : '${bug?.videoClipName ?? 'clip_23.mp4'} • ${bug?.videoDuration ?? '0:13'}';

    return TpScaffold(
      showBack: true,
      title: clipTitle,
      actions: <Widget>[
        IconButton(
          onPressed: () {
            Get.snackbar(
              'Share clip',
              'Video clip saved locally in TestPilot evidence folder.',
              snackPosition: SnackPosition.BOTTOM,
            );
          },
          icon: const Icon(Icons.share_outlined),
        ),
      ],
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.margin),
        child: recordedPath != null && recordedPath.isNotEmpty
            ? SingleChildScrollView(
                child: SessionVideoPlayerCard(videoPath: recordedPath),
              )
            : Column(
          children: <Widget>[
            Expanded(
              child: TpCard(
                color: AppColors.surface0,
                radius: AppDimensions.radiusCardLg,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    const TpSeverityBadge(
                      severity: BugSeverity.critical,
                      customLabel: 'Create account • Crash',
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      'AaravindhakrishnanSubramanian...',
                      style: AppTypography.monoMd,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.sevCritical.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(
                          AppDimensions.radiusInput,
                        ),
                      ),
                      child: Text(
                        bug?.errorBanner ?? 'BuggyShop keeps stopping',
                        style: AppTypography.labelMd.copyWith(
                          color: AppColors.sevCritical,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    IconButton.filled(
                      onPressed: () => setState(() => _playing = !_playing),
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.yellow500,
                        foregroundColor: AppColors.textOnYellow,
                        minimumSize: const Size(56, 56),
                      ),
                      icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Step ${bug?.stepNumber ?? 23} • tap Continue',
              style: AppTypography.monoSm,
            ),
            Slider(
              value: _progress,
              activeColor: AppColors.yellow500,
              inactiveColor: AppColors.surface4,
              onChanged: (double v) => setState(() => _progress = v),
            ),
            Row(
              children: <Widget>[
                OutlinedButton(
                  onPressed: () => setState(() => _halfSpeed = !_halfSpeed),
                  child: Text(_halfSpeed ? '0.5×' : '1.0×'),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: TpSecondaryButton(
                    label: _showSteps ? 'Hide steps' : 'Show steps',
                    onPressed: () => setState(() => _showSteps = !_showSteps),
                  ),
                ),
              ],
            ),
            if (_showSteps && bug != null) ...<Widget>[
              const SizedBox(height: AppSpacing.md),
              TpCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: bug.stepsToReproduce
                      .asMap()
                      .entries
                      .map((e) => Text('${e.key + 1}. ${e.value}', style: AppTypography.monoSm))
                      .toList(),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
