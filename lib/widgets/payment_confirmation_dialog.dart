import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../core/theme/app_theme.dart';
import '../models/billing_models.dart';
import '../models/user.dart';
import 'gradient_button.dart';

/// Displays an official Payment Confirmation & Receipt modal after a
/// subscription upgrade or community support tip is paid (and when viewing
/// a paid receipt from Billing History).
Future<void> showPaymentConfirmationDialog(
  BuildContext context, {
  required PaymentTransactionModel transaction,
  UserModel? user,
  String? planName,
  DateTime? expiresAt,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (dlgCtx) => _PaymentConfirmationDialog(
      transaction: transaction,
      user: user,
      planName: planName,
      expiresAt: expiresAt,
    ),
  );
}

class _PaymentConfirmationDialog extends StatefulWidget {
  const _PaymentConfirmationDialog({
    required this.transaction,
    this.user,
    this.planName,
    this.expiresAt,
  });

  final PaymentTransactionModel transaction;
  final UserModel? user;
  final String? planName;
  final DateTime? expiresAt;

  @override
  State<_PaymentConfirmationDialog> createState() =>
      _PaymentConfirmationDialogState();
}

class _PaymentConfirmationDialogState
    extends State<_PaymentConfirmationDialog> {
  bool _copiedRef = false;

  String _formatMethod(String raw) {
    switch (raw.toLowerCase()) {
      case 'gcash':
        return 'GCash';
      case 'paymaya':
        return 'Maya';
      case 'grab_pay':
        return 'GrabPay';
      case 'card':
        return 'Debit / Credit Card';
      default:
        return raw.toUpperCase();
    }
  }

  String _resolvedPlanTitle() {
    final tx = widget.transaction;
    if (tx.kind == 'tip') return 'GivePoint Support Tip';
    if (widget.planName != null && widget.planName!.trim().isNotEmpty) {
      return widget.planName!.trim();
    }
    if (tx.planCode == 'org_pro') return 'Organization Pro';
    if (tx.planCode == 'partner_plus') return 'Partner Plus';
    return 'GivePoint Subscription';
  }

  String _slotSummary() {
    final tx = widget.transaction;
    if (tx.planCode == 'org_pro' || (widget.user?.maxCenters ?? 0) >= 999) {
      return 'Unlimited centers';
    }
    if (tx.planCode == 'partner_plus') {
      return 'Up to 5 centers';
    }
    final slots = widget.user?.maxCenters ?? 1;
    return '$slots ${slots == 1 ? 'center' : 'centers'}';
  }

  Future<void> _copyReference() async {
    await Clipboard.setData(
      ClipboardData(text: widget.transaction.referenceCode),
    );
    HapticFeedback.selectionClick();
    if (!mounted) return;
    setState(() => _copiedRef = true);
  }

  @override
  Widget build(BuildContext context) {
    final tx = widget.transaction;
    final isSubscription = tx.kind != 'tip';
    final planTitle = _resolvedPlanTitle();
    final cycleLabel = tx.billingCycle == 'annual' ? 'Annual' : 'Monthly';
    final paidTimestamp = (tx.paidAt ?? tx.createdAt).toLocal();
    final formattedDate =
        DateFormat('MMM d, y · h:mm a').format(paidTimestamp);
    final effectiveExpiry =
        widget.expiresAt ?? widget.user?.subscriptionExpiresAt;
    final formattedExpiry = effectiveExpiry != null
        ? DateFormat('MMM d, y').format(effectiveExpiry.toLocal())
        : null;
    final amountFormatted = NumberFormat('#,##0').format(tx.amountPhp);

    final card = AppColors.cardOf(context);
    final border = AppColors.borderOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);
    final mintSurface = AppColors.mintSurfaceOf(context);
    final mintBorder = AppColors.mintBorderOf(context);

    return Dialog(
      backgroundColor: card,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
                decoration: const BoxDecoration(
                  gradient: AppColors.heroGradient,
                ),
                child: Column(
                  children: [
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.35),
                          width: 2,
                        ),
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 34,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Payment Confirmed!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isSubscription
                          ? 'Your $planTitle plan is now active and ad-free.'
                          : 'Thank you for helping keep GivePoint free for Davao!',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFFD7F3E5),
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: mintSurface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: mintBorder),
                      ),
                      child: Column(
                        children: [
                          Text(
                            'AMOUNT PAID',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                              color: muted,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '₱$amountFormatted.00',
                            style: TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w900,
                              color: heading,
                              height: 1.1,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            alignment: WrapAlignment.center,
                            children: [
                              _ReceiptPill(
                                icon: Icons.verified_rounded,
                                label: 'PAID',
                                background: AppColors.primary,
                                foreground: Colors.white,
                              ),
                              if (isSubscription)
                                _ReceiptPill(
                                  icon: Icons.block_rounded,
                                  label: 'Ad-Free Unlocked',
                                  background: card,
                                  foreground: AppColors.primary,
                                  borderColor: mintBorder,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.backgroundOf(context),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: border),
                      ),
                      child: Column(
                        children: [
                          _ReceiptRow(
                            label: isSubscription ? 'Plan' : 'Contribution',
                            value: isSubscription
                                ? '$planTitle ($cycleLabel)'
                                : planTitle,
                            heading: heading,
                            muted: muted,
                          ),
                          Divider(height: 16, color: border),
                          _ReceiptRow(
                            label: 'Payment Method',
                            value:
                                '${_formatMethod(tx.paymentMethod)} · PayMongo',
                            heading: heading,
                            muted: muted,
                          ),
                          Divider(height: 16, color: border),
                          _ReceiptRow(
                            label: 'Reference No.',
                            value: tx.referenceCode,
                            heading: heading,
                            muted: muted,
                            monospace: true,
                          ),
                          Divider(height: 16, color: border),
                          _ReceiptRow(
                            label: 'Date & Time',
                            value: formattedDate,
                            heading: heading,
                            muted: muted,
                          ),
                          if (isSubscription) ...[
                            Divider(height: 16, color: border),
                            _ReceiptRow(
                              label: 'Center Slots',
                              value: _slotSummary(),
                              heading: heading,
                              muted: muted,
                            ),
                            if (formattedExpiry != null) ...[
                              Divider(height: 16, color: border),
                              _ReceiptRow(
                                label: 'Valid Until',
                                value: formattedExpiry,
                                heading: heading,
                                muted: muted,
                              ),
                            ],
                          ],
                          if (widget.user != null) ...[
                            Divider(height: 16, color: border),
                            _ReceiptRow(
                              label: 'Account',
                              value: widget.user!.email,
                              heading: heading,
                              muted: muted,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.mark_email_read_outlined,
                          size: 16,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Saved in Recent Payments & Notifications. A receipt copy is also sent to your registered email.',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: muted,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _copyReference,
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 48),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 10),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24),
                              ),
                            ),
                            icon: Icon(
                              _copiedRef
                                  ? Icons.check_rounded
                                  : Icons.copy_rounded,
                              size: 17,
                            ),
                            label: Text(
                              _copiedRef ? 'Copied!' : 'Copy Ref',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: GradientButton(
                            height: 48,
                            label: 'Done',
                            icon: Icons.check_circle_outline_rounded,
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReceiptPill extends StatelessWidget {
  const _ReceiptPill({
    required this.icon,
    required this.label,
    required this.background,
    required this.foreground,
    this.borderColor,
  });

  final IconData icon;
  final String label;
  final Color background;
  final Color foreground;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
        border: borderColor != null ? Border.all(color: borderColor!) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: foreground),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReceiptRow extends StatelessWidget {
  const _ReceiptRow({
    required this.label,
    required this.value,
    required this.heading,
    required this.muted,
    this.monospace = false,
  });

  final String label;
  final String value;
  final Color heading;
  final Color muted;
  final bool monospace;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: muted,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: heading,
              fontFamily: monospace ? 'monospace' : null,
            ),
          ),
        ),
      ],
    );
  }
}
