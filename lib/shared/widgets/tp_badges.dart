import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

/// Bug severity levels from `testpilot_design_system.md`.
enum BugSeverity { critical, high, medium, low, possible }

/// Semantic status badge (e.g. `AI ready`, `Offline`, `Connected`).
class TpStatusBadge extends StatelessWidget {
  const TpStatusBadge({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.showDot = true,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs + 1,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(AppDimensions.radiusChip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 6),
          ] else if (showDot) ...<Widget>[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label,
              style: AppTypography.labelMd.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// Severity pill pairing color with text label (never color alone).
class TpSeverityBadge extends StatelessWidget {
  const TpSeverityBadge({
    super.key,
    required this.severity,
    this.customLabel,
  });

  final BugSeverity severity;
  final String? customLabel;

  Color get _color => switch (severity) {
        BugSeverity.critical => AppColors.sevCritical,
        BugSeverity.high => AppColors.sevHigh,
        BugSeverity.medium => AppColors.sevMedium,
        BugSeverity.low => AppColors.sevLow,
        BugSeverity.possible => AppColors.sevPossible,
      };

  String get _label =>
      customLabel ??
      switch (severity) {
        BugSeverity.critical => 'Critical',
        BugSeverity.high => 'High',
        BugSeverity.medium => 'Medium',
        BugSeverity.low => 'Low',
        BugSeverity.possible => 'Possible',
      };

  IconData get _icon => switch (severity) {
        BugSeverity.critical => Icons.error_outline,
        BugSeverity.high => Icons.warning_amber_rounded,
        BugSeverity.medium => Icons.info_outline,
        BugSeverity.low => Icons.flag_outlined,
        BugSeverity.possible => Icons.help_outline,
      };

  @override
  Widget build(BuildContext context) {
    final color = _color;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm + 2,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppDimensions.radiusChip),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(_icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            _label,
            style: AppTypography.labelMd.copyWith(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Honest AI chip marking AI-generated summaries, expectations, or hypotheses.
class TpAiChip extends StatelessWidget {
  const TpAiChip({super.key, this.label = 'AI'});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.sevPossible.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(AppDimensions.radiusChip),
        border: Border.all(
          color: AppColors.sevPossible.withValues(alpha: 0.45),
        ),
      ),
      child: Text(
        label,
        style: AppTypography.caption.copyWith(
          color: AppColors.sevPossible,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
