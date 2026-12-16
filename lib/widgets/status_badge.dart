import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    required this.backgroundColor,
    required this.textColor,
  });

  factory StatusBadge.fromStatus(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
      case 'active':
      case 'open_now':
        return StatusBadge(
          label: status == 'open_now'
              ? 'Open now'
              : status[0].toUpperCase() + status.substring(1),
          backgroundColor: AppColors.mintSurface,
          textColor: AppColors.primary,
        );
      case 'pending':
      case 'suspended':
        return StatusBadge(
          label: status[0].toUpperCase() + status.substring(1),
          backgroundColor: AppColors.warningSurface,
          textColor: AppColors.warning,
        );
      case 'rejected':
        return const StatusBadge(
          label: 'Rejected',
          backgroundColor: AppColors.dangerSurface,
          textColor: AppColors.danger,
        );
      case 'inactive':
      case 'closed':
      default:
        return StatusBadge(
          label: status == 'closed'
              ? 'Closed'
              : (status.isEmpty
                  ? 'Inactive'
                  : status[0].toUpperCase() + status.substring(1)),
          backgroundColor: AppColors.neutralSurface,
          textColor: AppColors.textMuted,
        );
    }
  }

  final String label;
  final Color backgroundColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.isDark(context);
    Color effectiveBg = backgroundColor;
    Color effectiveFg = textColor;
    if (dark) {
      if (backgroundColor == AppColors.mintSurface) {
        effectiveBg = AppColors.darkSurface;
        effectiveFg = const Color(0xFF5EE0A0);
      } else if (backgroundColor == AppColors.warningSurface) {
        effectiveBg = AppColors.darkWarningSurface;
        effectiveFg = const Color(0xFFF6C25B);
      } else if (backgroundColor == AppColors.dangerSurface) {
        effectiveBg = AppColors.darkDangerSurface;
        effectiveFg = const Color(0xFFFF8A80);
      } else if (backgroundColor == AppColors.neutralSurface) {
        effectiveBg = AppColors.darkNeutralSurface;
        effectiveFg = AppColors.darkTextMuted;
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: effectiveBg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: effectiveFg,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
