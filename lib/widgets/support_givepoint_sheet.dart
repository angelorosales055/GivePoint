import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/network/api_client.dart';
import '../core/theme/app_theme.dart';
import '../models/billing_models.dart';
import '../providers/auth_provider.dart';
import '../services/billing_service.dart';
import 'donor_impact_card.dart';
import 'gradient_button.dart';
import 'modal_resource_host.dart';
import 'payment_confirmation_dialog.dart';

Future<void> showSupportGivePointSheet(BuildContext context) async {
  ApiClient? api;
  try {
    api = context.read<ApiClient>();
  } on ProviderNotFoundException {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Sign in to send a GivePoint support tip.')),
    );
    return;
  }

  final service = BillingService(apiClient: api);
  const presets = [20, 50, 100, 250];
  int selectedAmount = 50;
  String paymentMethod = 'gcash';
  bool isSubmitting = false;
  String? amountError;

  final paidTip = await showModalBottomSheet<PaymentTransactionModel>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.cardOf(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) {
      final heading = AppColors.headingOf(sheetCtx);
      final muted = AppColors.textMutedOf(sheetCtx);
      final border = AppColors.borderOf(sheetCtx);

      return ModalResourceHost<TextEditingController>(
        create: TextEditingController.new,
        dispose: (c) => c.dispose(),
        builder: (_, customController) => StatefulBuilder(
          builder: (ctx, setModalState) {
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: border,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.mintSurfaceOf(ctx),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.volunteer_activism_rounded,
                            color: AppColors.primary,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Support GivePoint',
                                style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  color: heading,
                                ),
                              ),
                              Text(
                                '100% optional · Helps keep GivePoint servers running free for Davao donors',
                                style: TextStyle(fontSize: 12, color: muted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Choose a tip amount',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: heading,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: presets.map((amt) {
                        final chosen =
                            selectedAmount == amt && customController.text.isEmpty;
                        return ChoiceChip(
                          selected: chosen,
                          selectedColor: AppColors.mintSurfaceOf(ctx),
                          label: Text(
                            '₱$amt',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: chosen ? AppColors.primary : heading,
                            ),
                          ),
                          onSelected: (_) {
                            setModalState(() {
                              customController.clear();
                              selectedAmount = amt;
                              amountError = null;
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: customController,
                      keyboardType: TextInputType.number,
                      onChanged: (v) {
                        final trimmed = v.trim();
                        setModalState(() {
                          if (trimmed.isEmpty) {
                            amountError = null;
                            return;
                          }
                          final parsed = int.tryParse(trimmed);
                          if (parsed == null) {
                            amountError = 'Enter a whole peso amount.';
                          } else if (parsed < 20) {
                            selectedAmount = parsed;
                            amountError = 'Minimum tip amount is ₱20.';
                          } else if (parsed > 50000) {
                            selectedAmount = parsed;
                            amountError = 'Maximum tip amount is ₱50,000.';
                          } else {
                            selectedAmount = parsed;
                            amountError = null;
                          }
                        });
                      },
                      decoration: InputDecoration(
                        hintText: 'Or enter custom amount (₱20 – ₱50,000)',
                        prefixText: '₱ ',
                        errorText: amountError,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: ChoiceChip(
                            selected: paymentMethod == 'gcash',
                            selectedColor: const Color(0xFF007DFE).withValues(alpha: 0.16),
                            label: const Center(
                              child: Text(
                                'GCash',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                            onSelected: (_) =>
                                setModalState(() => paymentMethod = 'gcash'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ChoiceChip(
                            selected: paymentMethod == 'paymaya',
                            selectedColor: AppColors.mintSurfaceOf(ctx),
                            label: const Center(
                              child: Text(
                                'Maya',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                            onSelected: (_) =>
                                setModalState(() => paymentMethod = 'paymaya'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    GradientButton(
                      label: 'Send ₱$selectedAmount via ${paymentMethod == 'gcash' ? 'GCash' : 'Maya'}',
                      icon: Icons.favorite_rounded,
                      isLoading: isSubmitting,
                      onPressed: () async {
                        final rawText = customController.text.trim();
                        final amount = rawText.isNotEmpty
                            ? int.tryParse(rawText)
                            : selectedAmount;
                        if (amount == null || amount < 20 || amount > 50000) {
                          setModalState(() {
                            amountError =
                                'Tip amount must be between ₱20 and ₱50,000.';
                          });
                          return;
                        }
                        setModalState(() {
                          amountError = null;
                          isSubmitting = true;
                        });
                        try {
                          final init = await service.startCheckout(
                            kind: 'tip',
                            amountPhp: amount,
                            paymentMethod: paymentMethod,
                            returnUrl: kIsWeb
                                ? '${Uri.base.origin}/'
                                : 'givepoint://payment-return',
                          );
                          if (init.mode == 'paymongo' &&
                              init.checkoutUrl != null) {
                            await launchUrl(
                              Uri.parse(init.checkoutUrl!),
                              mode: kIsWeb
                                  ? LaunchMode.platformDefault
                                  : LaunchMode.externalApplication,
                            );
                            if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'PayMongo checkout opened (Ref ${init.transaction.referenceCode}). Thank you!',
                                  ),
                                ),
                              );
                            }
                          } else {
                            final confirmed = await service
                                .confirmSandboxPayment(init.transaction.id);
                            DonorImpactCard.notifyChanged();
                            if (sheetCtx.mounted) {
                              Navigator.of(sheetCtx).pop(confirmed.transaction);
                            }
                          }
                        } catch (e) {
                          if (!sheetCtx.mounted) return;
                          setModalState(() {
                            isSubmitting = false;
                            amountError = 'Could not process tip: $e';
                          });
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
          );
          },
        ),
      );
    },
  );

  if (paidTip != null && context.mounted) {
    HapticFeedback.mediumImpact();
    AuthProvider? auth;
    try {
      auth = context.read<AuthProvider>();
    } on ProviderNotFoundException {
      auth = null;
    }
    await showPaymentConfirmationDialog(
      context,
      transaction: paidTip,
      user: auth?.user,
    );
  }
}
