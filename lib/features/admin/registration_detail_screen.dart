import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_messages.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/admin_provider.dart';
import '../../services/admin_service.dart';
import '../../widgets/status_badge.dart';

class RegistrationDetailScreen extends StatefulWidget {
  const RegistrationDetailScreen({
    super.key,
    required this.initialRegistration,
  });

  final RegistrationDetailResult initialRegistration;

  @override
  State<RegistrationDetailScreen> createState() =>
      _RegistrationDetailScreenState();
}

class _RegistrationDetailScreenState extends State<RegistrationDetailScreen> {
  late RegistrationDetailResult _registration;
  Uint8List? _proofBytes;
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    _registration = widget.initialRegistration;
    WidgetsBinding.instance.addPostFrameCallback((_) => _recheck());
  }

  Future<void> _recheck() async {
    setState(() => _isRefreshing = true);
    final provider = context.read<AdminProvider>();
    final latest =
        await provider.fetchRegistrationDetail(_registration.center.id);
    if (_registration.center.hasProof && _proofBytes == null) {
      _proofBytes = await provider.fetchProofBytes(_registration.center.id);
    }
    if (mounted) {
      setState(() {
        if (latest != null) _registration = latest;
        _isRefreshing = false;
      });
    }
  }

  bool get _isImageProof {
    final name = (_registration.center.proofFileName ?? '').toLowerCase();
    return name.endsWith('.jpg') ||
        name.endsWith('.jpeg') ||
        name.endsWith('.png');
  }

  void _openProofViewer() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final card = AppColors.cardOf(dialogContext);
        final bg = AppColors.backgroundOf(dialogContext);
        final border = AppColors.borderOf(dialogContext);
        final heading = AppColors.headingOf(dialogContext);
        final muted = AppColors.textMutedOf(dialogContext);
        return Dialog(
          backgroundColor: card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _registration.center.proofFileName ?? 'Proof of legitimacy',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: heading,
                  ),
                ),
                const SizedBox(height: 12),
                if (_proofBytes != null && _isImageProof)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 360),
                      child: Image.memory(_proofBytes!, fit: BoxFit.contain),
                    ),
                  )
                else
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: border),
                    ),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.picture_as_pdf_outlined,
                          size: 44,
                          color: AppColors.primary,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _proofBytes != null
                              ? 'Document verified (${(_proofBytes!.length / 1024).toStringAsFixed(1)} KB)'
                              : 'Document stored securely on server.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Close'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _approve() async {
    final provider = context.read<AdminProvider>();
    final updated =
        await provider.approveRegistration(_registration.center.id);
    if (!mounted) return;
    if (updated != null) {
      setState(() => _registration = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${updated.center.name} approved and published on the map.',
          ),
        ),
      );
    } else if (provider.actionError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(provider.actionError!)),
      );
      await _recheck();
    }
  }

  Future<void> _showRejectDialog() async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _RejectRegistrationDialog(
        organizationName: _registration.center.organizationName,
      ),
    );

    if (reason == null || reason.trim().isEmpty || !mounted) return;

    final provider = context.read<AdminProvider>();
    final updated = await provider.rejectRegistration(
      _registration.center.id,
      reason.trim(),
    );
    if (!mounted) return;
    if (updated != null) {
      setState(() => _registration = updated);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Registration rejected and organization notified.'),
        ),
      );
    } else if (provider.actionError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(provider.actionError!)),
      );
      await _recheck();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AdminProvider>();
    final center = _registration.center;
    final verification = _registration.verification;
    final isPending = center.registrationStatus == 'pending';
    final submittedLabel = center.createdAt != null
        ? 'Submitted ${DateFormat('d MMM yyyy').format(center.createdAt!.toLocal())}'
        : '';
    final card = AppColors.cardOf(context);
    final bg = AppColors.backgroundOf(context);
    final border = AppColors.borderOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);

    return Scaffold(
      backgroundColor: card,
      appBar: AppBar(
        backgroundColor: card,
        title: const Text('Review registration'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              StatusBadge.fromStatus(center.registrationStatus),
              const SizedBox(height: 10),
              Text(
                center.name,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: heading,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${center.organizationName}${submittedLabel.isNotEmpty ? ' · $submittedLabel' : ''}',
                style: TextStyle(fontSize: 13.5, color: muted),
              ),
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _DetailItem('ADDRESS', center.fullAddress),
                    const SizedBox(height: 12),
                    _DetailItem(
                      'CONTACT',
                      '${center.contactNumber}${center.owner != null ? ' · ${center.owner!.name}' : ''}',
                    ),
                    const SizedBox(height: 12),
                    _DetailItem('HOURS', center.formattedHours),
                    const SizedBox(height: 12),
                    _DetailItem(
                      'ACCEPTED ITEMS',
                      center.categories.map((c) => c.name).join(', '),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Proof of legitimacy',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: heading,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.description_outlined,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            center.proofFileName ?? 'No proof uploaded',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: heading,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_proofBytes != null && _isImageProof) ...[
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(
                          height: 120,
                          width: double.infinity,
                          child: Image.memory(_proofBytes!, fit: BoxFit.cover),
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 36),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: _openProofViewer,
                      child: const Text('Open full document'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: verification.passed
                      ? AppColors.mintSurfaceOf(context)
                      : AppColors.warningSurfaceOf(context),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          verification.passed
                              ? Icons.check_circle_outline_rounded
                              : Icons.warning_amber_rounded,
                          color: verification.passed
                              ? AppColors.primary
                              : AppColors.warning,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          verification.passed
                              ? 'Information checked'
                              : 'Verification attention needed',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: heading,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Required details ${verification.requiredDetailsComplete ? 'complete' : 'incomplete'} · '
                      'Proof ${verification.proofAttached ? 'attached' : 'missing'}\n'
                      '${verification.noDuplicateFound ? 'No duplicate name and address found' : 'Duplicate listing detected'}\n'
                      '${verification.contactFormatValid ? 'Contact valid' : 'Invalid contact'} · '
                      '${verification.operatingHoursValid ? 'Hours valid' : 'Invalid hours'}',
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        color: heading,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _isRefreshing ? null : _recheck,
                      child: Text(
                        _isRefreshing ? 'Checking...' : 'Recheck information',
                      ),
                    ),
                  ],
                ),
              ),
              if (center.registrationStatus == 'rejected' &&
                  (center.rejectionReason ?? '').isNotEmpty) ...[
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.dangerSurfaceOf(context),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    'Rejection reason: ${center.rejectionReason}',
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              if (isPending) ...[
                const SizedBox(height: 22),
                ElevatedButton.icon(
                  onPressed: provider.isMutating ? null : _approve,
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Approve registration'),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: provider.isMutating ? null : _showRejectDialog,
                  icon: const Icon(Icons.close_rounded),
                  label: const Text('Reject with a reason'),
                ),
                const SizedBox(height: 10),
                Center(
                  child: Text(
                    'The organization will be notified of your decision.',
                    style: TextStyle(fontSize: 12.5, color: muted),
                  ),
                ),
              ] else ...[
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: null,
                    style: ElevatedButton.styleFrom(
                      disabledBackgroundColor:
                          center.registrationStatus == 'approved'
                              ? AppColors.mintSurfaceOf(context)
                              : AppColors.dangerSurfaceOf(context),
                      disabledForegroundColor:
                          center.registrationStatus == 'approved'
                              ? AppColors.primary
                              : AppColors.danger,
                      side: BorderSide(
                        color: center.registrationStatus == 'approved'
                            ? AppColors.mintBorderOf(context)
                            : AppColors.danger.withValues(alpha: 0.35),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: Icon(
                      center.registrationStatus == 'approved'
                          ? Icons.verified_rounded
                          : Icons.cancel_rounded,
                    ),
                    label: Text(
                      center.registrationStatus == 'approved'
                          ? 'Confirmed (Approved)'
                          : 'Rejected (Closed)',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Center(
                  child: Text(
                    'This registration has already been reviewed.',
                    style: TextStyle(fontSize: 12.5, color: muted),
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

class _DetailItem extends StatelessWidget {
  const _DetailItem(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            color: AppColors.textMutedOf(context),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimaryOf(context),
          ),
        ),
      ],
    );
  }
}

class _RejectRegistrationDialog extends StatefulWidget {
  const _RejectRegistrationDialog({required this.organizationName});

  final String organizationName;

  @override
  State<_RejectRegistrationDialog> createState() =>
      _RejectRegistrationDialogState();
}

class _RejectRegistrationDialogState extends State<_RejectRegistrationDialog> {
  final _reasonController = TextEditingController();
  String? _inlineError;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);
    return Dialog(
      backgroundColor: AppColors.cardOf(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
      ),
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'What needs to change?',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: heading,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Let ${widget.organizationName} know why this center cannot be approved yet.',
              style: TextStyle(
                fontSize: 13.5,
                color: muted,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Reason for rejection',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: heading,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _reasonController,
              maxLines: 3,
              onChanged: (_) {
                if (_inlineError != null) {
                  setState(() => _inlineError = null);
                }
              },
              decoration: InputDecoration(
                hintText: 'Describe what needs to be corrected...',
                errorText: _inlineError,
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.danger,
              ),
              onPressed: () {
                final trimmed = _reasonController.text.trim();
                if (trimmed.isEmpty) {
                  setState(() {
                    _inlineError = AppMessages.blankRejectionReason;
                  });
                  return;
                }
                Navigator.of(context).pop(trimmed);
              },
              icon: const Icon(Icons.close_rounded, size: 18),
              label: const Text('Reject registration'),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(null),
              child: const Text('Keep reviewing'),
            ),
          ],
        ),
      ),
    );
  }
}
