import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_messages.dart';
import '../../core/theme/app_theme.dart';
import '../../models/center_model.dart';
import '../../providers/org_centers_provider.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/status_badge.dart';
import 'center_form_screen.dart';

class RegistrationStatusScreen extends StatelessWidget {
  const RegistrationStatusScreen({
    super.key,
    required this.centerId,
    required this.initialCenter,
    this.tileLayerOverride,
  });

  final int centerId;
  final CenterModel initialCenter;
  final Widget? tileLayerOverride;

  String _formatDate(DateTime? dt) {
    if (dt == null) return 'Pending';
    return DateFormat('d MMM yyyy · h:mm a').format(dt.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OrgCentersProvider>();
    final center = provider.centers
            .where((c) => c.id == centerId)
            .firstOrNull ??
        initialCenter;

    final isRejected = center.registrationStatus == 'rejected';
    final isApprovedActive =
        center.registrationStatus == 'approved' && center.isActive;
    final card = AppColors.cardOf(context);
    final border = AppColors.borderOf(context);
    final heading = AppColors.headingOf(context);
    final textPrimary = AppColors.textPrimaryOf(context);
    final muted = AppColors.textMutedOf(context);

    return Scaffold(
      backgroundColor: card,
      appBar: AppBar(
        backgroundColor: card,
        title: const Text('Registration status'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    StatusBadge.fromStatus(center.displayStatus),
                    const SizedBox(height: 12),
                    Text(
                      center.name,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: heading,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${center.barangay}, ${center.city}',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: muted,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${center.address} · ${center.formattedHours}',
                      style: TextStyle(
                        fontSize: 13,
                        color: textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              if (isRejected && (center.rejectionReason ?? '').isNotEmpty) ...[
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.dangerSurfaceOf(context),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Reason for rejection',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AppColors.danger,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        center.rejectionReason!,
                        style: const TextStyle(
                          fontSize: 13.5,
                          height: 1.4,
                          color: AppColors.danger,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 22),
              Text(
                'Registration history',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: heading,
                ),
              ),
              const SizedBox(height: 14),
              _HistoryRow(
                icon: Icons.check_rounded,
                iconColor: AppColors.primary,
                title: 'Submitted for review',
                subtitle: _formatDate(center.createdAt),
              ),
              const SizedBox(height: 12),
              _HistoryRow(
                icon: center.registrationStatus == 'pending'
                    ? Icons.hourglass_bottom_rounded
                    : (isRejected ? Icons.close_rounded : Icons.check_rounded),
                iconColor: isRejected
                    ? AppColors.danger
                    : (center.registrationStatus == 'approved'
                        ? AppColors.primary
                        : AppColors.warning),
                title: center.registrationStatus == 'pending'
                    ? 'Awaiting administrator verification'
                    : (isRejected
                        ? 'Changes requested'
                        : 'Approved and published'),
                subtitle: center.reviewedAt != null
                    ? _formatDate(center.reviewedAt)
                    : 'Pending review',
              ),
              const SizedBox(height: 24),
              if (isRejected || isApprovedActive || center.registrationStatus == 'pending')
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => CenterFormScreen(
                          existingCenter: center,
                          tileLayerOverride: tileLayerOverride,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.edit_outlined),
                  label: Text(
                    isRejected ? 'Update & resubmit' : 'Update center information',
                  ),
                ),
              if (isApprovedActive) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                  ),
                  onPressed: () async {
                    final confirmed = await showGivePointConfirmDialog(
                      context: context,
                      icon: Icons.pause_rounded,
                      title: 'Pause this center?',
                      message:
                          '${center.name} will be hidden from donors. Its registration and details will be kept.',
                      confirmLabel: 'Deactivate center',
                      cancelLabel: 'Keep center active',
                    );
                    if (!context.mounted) return;
                    if (!confirmed) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(AppMessages.actionCancelled),
                        ),
                      );
                      return;
                    }
                    final orgProvider = context.read<OrgCentersProvider>();
                    final updated = await orgProvider.deactivateCenter(center.id);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          updated != null
                              ? '${center.name} has been deactivated.'
                              : (orgProvider.submitError ??
                                  'Unable to deactivate center.'),
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.pause_rounded),
                  label: const Text('Deactivate center'),
                ),
              ],
              if (!isApprovedActive) ...[
                const SizedBox(height: 14),
                Center(
                  child: Text(
                    'This center is not visible to donors.',
                    style: TextStyle(fontSize: 13, color: muted),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: iconColor),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimaryOf(context),
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textMutedOf(context),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
