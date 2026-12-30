import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';
import 'tp_cards.dart';

/// Inline playable card displaying the captured MP4 session screen recording.
class SessionVideoPlayerCard extends StatefulWidget {
  const SessionVideoPlayerCard({
    required this.videoPath,
    this.onOpenFullReplay,
    super.key,
  });

  final String videoPath;
  final VoidCallback? onOpenFullReplay;

  @override
  State<SessionVideoPlayerCard> createState() => _SessionVideoPlayerCardState();
}

class _SessionVideoPlayerCardState extends State<SessionVideoPlayerCard> {
  VideoPlayerController? _controller;
  String? _loadError;
  bool _halfSpeed = false;

  @override
  void initState() {
    super.initState();
    _initController();
  }

  @override
  void didUpdateWidget(covariant SessionVideoPlayerCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoPath != widget.videoPath) {
      _disposeController();
      _initController();
    }
  }

  @override
  void dispose() {
    _disposeController();
    super.dispose();
  }

  Future<void> _initController() async {
    final file = File(widget.videoPath);
    if (!file.existsSync() || file.lengthSync() == 0) {
      if (mounted) {
        setState(() => _loadError = 'Recording file is empty or unavailable.');
      }
      return;
    }

    final ctrl = VideoPlayerController.file(file);
    try {
      await ctrl.initialize();
      await ctrl.setLooping(true);
      if (!mounted) {
        await ctrl.dispose();
        return;
      }
      ctrl.addListener(_onPlayerTick);
      setState(() {
        _controller = ctrl;
        _loadError = null;
      });
    } catch (e) {
      await ctrl.dispose();
      if (mounted) {
        setState(() => _loadError = 'Unable to load recording: $e');
      }
    }
  }

  void _disposeController() {
    _controller?.removeListener(_onPlayerTick);
    _controller?.dispose();
    _controller = null;
  }

  void _onPlayerTick() {
    if (mounted) setState(() {});
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _controller;
    final fileName = widget.videoPath.split(RegExp(r'[/\\]')).last;

    return TpCard(
      borderColor: AppColors.yellow500.withValues(alpha: 0.45),
      radius: AppDimensions.radiusCardLg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.play_circle_filled,
                color: AppColors.yellow500,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      // Bug clips are written as clip_<bug id>.mp4.
                      fileName.startsWith('clip_')
                          ? 'Bug video'
                          : 'Session recording',
                      style: AppTypography.titleSm,
                    ),
                    Text(
                      fileName,
                      style: AppTypography.monoSm,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (widget.onOpenFullReplay != null)
                TextButton(
                  onPressed: widget.onOpenFullReplay,
                  child: const Text('Full view'),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (_loadError != null)
            Text(
              _loadError!,
              style: AppTypography.caption.copyWith(color: AppColors.sevHigh),
            )
          else if (ctrl == null || !ctrl.value.isInitialized)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...<Widget>[
            ClipRRect(
              borderRadius: BorderRadius.circular(AppDimensions.radiusInput),
              child: Container(
                color: AppColors.surface0,
                constraints: const BoxConstraints(maxHeight: 260),
                alignment: Alignment.center,
                child: AspectRatio(
                  aspectRatio: ctrl.value.aspectRatio > 0
                      ? ctrl.value.aspectRatio
                      : 9 / 16,
                  child: VideoPlayer(ctrl),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            VideoProgressIndicator(
              ctrl,
              allowScrubbing: true,
              colors: const VideoProgressColors(
                playedColor: AppColors.yellow500,
                bufferedColor: AppColors.surface3,
                backgroundColor: AppColors.surface0,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: <Widget>[
                IconButton.filled(
                  onPressed: () {
                    if (ctrl.value.isPlaying) {
                      ctrl.pause();
                    } else {
                      ctrl.play();
                    }
                  },
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.yellow500,
                    foregroundColor: AppColors.textOnYellow,
                  ),
                  icon: Icon(
                    ctrl.value.isPlaying ? Icons.pause : Icons.play_arrow,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  '${_fmt(ctrl.value.position)} / ${_fmt(ctrl.value.duration)}',
                  style: AppTypography.monoSm,
                ),
                const Spacer(),
                TextButton(
                  onPressed: () async {
                    _halfSpeed = !_halfSpeed;
                    await ctrl.setPlaybackSpeed(_halfSpeed ? 0.5 : 1.0);
                    if (mounted) setState(() {});
                  },
                  child: Text(_halfSpeed ? '0.5x' : '1.0x'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
