import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../models/billing_models.dart';
import '../../providers/auth_provider.dart';
import '../../services/billing_service.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/modal_resource_host.dart';
import '../../widgets/payment_confirmation_dialog.dart';
import '../../widgets/sponsor_ad_banner.dart';

class UpgradePlanScreen extends StatefulWidget {
  const UpgradePlanScreen({super.key, this.limitBannerMessage});

  final String? limitBannerMessage;

  @override
  State<UpgradePlanScreen> createState() => _UpgradePlanScreenState();
}

class _UpgradePlanScreenState extends State<UpgradePlanScreen> {
  BillingOverview? _overview;
  bool _isLoading = true;
  bool _isAnnual = false;
  bool _isCheckingOut = false;
  String _selectedMethod = 'gcash';
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  BillingService? _tryBillingService() {
    try {
      return BillingService(apiClient: context.read<ApiClient>());
    } on ProviderNotFoundException {
      return null;
    }
  }

  Future<void> _load({bool silent = false}) async {
    final service = _tryBillingService();
    if (service == null) {
      setState(() => _isLoading = false);
      return;
    }
    if (!silent) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }
    try {
      final data = await service.fetchBillingOverview();
      if (!mounted) return;
      setState(() {
        _overview = data;
        _isLoading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (!silent) _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _completePaidSubscription(
    CheckoutConfirmResult res, {
    required String planName,
  }) async {
    if (!mounted) return;
    if (res.user != null) {
      context.read<AuthProvider>().applyUpdatedUser(res.user!);
    }
    SponsorAdBanner.invalidateCache();
    HapticFeedback.mediumImpact();
    // Refresh billing overview silently so the background plan & Recent Payments
    // update cleanly without flashing a full-screen spinner behind the receipt.
    await _load(silent: true);
    if (!mounted) return;
    final activeUser = res.user ?? context.read<AuthProvider>().user;
    await showPaymentConfirmationDialog(
      context,
      transaction: res.transaction,
      user: activeUser,
      planName: planName,
      expiresAt:
          activeUser?.subscriptionExpiresAt ?? _overview?.subscriptionExpiresAt,
    );
  }

  Future<void> _startSubscriptionCheckout(SubscriptionPlanInfo plan) async {
    final service = _tryBillingService();
    if (service == null) return;

    final chosenMethod = await _pickPaymentMethodSheet(plan);
    if (chosenMethod == null || !mounted) return;

    setState(() {
      _selectedMethod = chosenMethod;
      _isCheckingOut = true;
    });

    try {
      final init = await service.startCheckout(
        kind: 'subscription',
        planCode: plan.code,
        billingCycle: _isAnnual ? 'annual' : 'monthly',
        paymentMethod: chosenMethod,
        returnUrl: kIsWeb ? '${Uri.base.origin}/' : 'givepoint://payment-return',
      );
      if (!mounted) return;
      setState(() => _isCheckingOut = false);

      CheckoutConfirmResult? paidResult;
      if (init.mode == 'paymongo' &&
          init.checkoutUrl != null &&
          init.checkoutUrl!.isNotEmpty) {
        final uri = Uri.parse(init.checkoutUrl!);
        await launchUrl(
          uri,
          mode: kIsWeb
              ? LaunchMode.platformDefault
              : LaunchMode.externalApplication,
        );
        if (!mounted) return;
        paidResult = await _showPayMongoVerifyDialog(init.transaction);
      } else {
        paidResult = await _showSandboxGcashCheckoutDialog(
          transaction: init.transaction,
          title: 'GivePoint ${plan.name}',
          subtitle:
              '${_isAnnual ? 'Annual' : 'Monthly'} subscription · Completely ad-free',
        );
      }

      if (paidResult != null && paidResult.paid && mounted) {
        await _completePaidSubscription(paidResult, planName: plan.name);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isCheckingOut = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Checkout failed: $e')),
      );
    }
  }

  Future<String?> _pickPaymentMethodSheet(SubscriptionPlanInfo plan) {
    final amount = _isAnnual ? plan.annualPricePhp : plan.monthlyPricePhp;
    final cycleLabel = _isAnnual ? '/ year' : '/ month';
    String localMethod = _selectedMethod;

    return showModalBottomSheet<String>(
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
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            Widget methodTile(
              String id,
              String title,
              String subtitle,
              IconData icon,
              Color accent,
            ) {
              final selected = localMethod == id;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => setModalState(() => localMethod = id),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.mintSurfaceOf(ctx)
                          : AppColors.backgroundOf(ctx),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: selected ? AppColors.primary : border,
                        width: selected ? 1.8 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(icon, color: accent, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: heading,
                                ),
                              ),
                              Text(
                                subtitle,
                                style: TextStyle(fontSize: 12, color: muted),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          selected
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_off_rounded,
                          color: selected ? AppColors.primary : muted,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }

            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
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
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'PayMongo Checkout',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: heading,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.mintSurfaceOf(ctx),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '₱$amount $cycleLabel',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${plan.name} · Ad-free · Instant activation upon payment',
                      style: TextStyle(fontSize: 12.5, color: muted),
                    ),
                    const SizedBox(height: 16),
                    methodTile(
                      'gcash',
                      'GCash',
                      'Instant e-wallet checkout via PayMongo',
                      Icons.account_balance_wallet_rounded,
                      const Color(0xFF007DFE),
                    ),
                    methodTile(
                      'paymaya',
                      'Maya',
                      'Pay securely with Maya wallet',
                      Icons.payments_rounded,
                      const Color(0xFF00B14F),
                    ),
                    methodTile(
                      'grab_pay',
                      'GrabPay',
                      'Fast mobile wallet payment',
                      Icons.local_taxi_rounded,
                      const Color(0xFF00B14F),
                    ),
                    methodTile(
                      'card',
                      'Debit / Credit Card',
                      'Visa or Mastercard via PayMongo',
                      Icons.credit_card_rounded,
                      AppColors.primary,
                    ),
                    const SizedBox(height: 8),
                    GradientButton(
                      label: 'Continue to PayMongo (₱$amount)',
                      icon: Icons.lock_outline_rounded,
                      onPressed: () => Navigator.of(sheetCtx).pop(localMethod),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<CheckoutConfirmResult?> _showPayMongoVerifyDialog(
    PaymentTransactionModel tx,
  ) async {
    final service = _tryBillingService();
    if (service == null) return null;
    bool checking = false;
    String? inlineError;

    return showDialog<CheckoutConfirmResult>(
      context: context,
      barrierDismissible: false,
      builder: (dlgCtx) {
        return StatefulBuilder(
          builder: (ctx, setDlgState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: const Text('Complete PayMongo Payment'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Finish your ₱${tx.amountPhp} ${tx.paymentMethod.toUpperCase()} payment in the PayMongo checkout page, then tap Verify Payment below.',
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Reference: ${tx.referenceCode}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (inlineError != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      inlineError!,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: checking ? null : () => Navigator.of(dlgCtx).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: checking
                      ? null
                      : () async {
                          setDlgState(() {
                            checking = true;
                            inlineError = null;
                          });
                          try {
                            final res =
                                await service.verifyPayMongoPayment(tx.id);
                            if (!dlgCtx.mounted) return;
                            if (res.paid) {
                              Navigator.of(dlgCtx).pop(res);
                            } else {
                              setDlgState(() {
                                checking = false;
                                inlineError =
                                    'Payment is still pending. Complete PayMongo checkout and tap Verify again.';
                              });
                            }
                          } catch (e) {
                            if (!dlgCtx.mounted) return;
                            setDlgState(() {
                              checking = false;
                              inlineError = 'Verification failed: $e';
                            });
                          }
                        },
                  child: checking
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Verify Payment'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<CheckoutConfirmResult?> _showSandboxGcashCheckoutDialog({
    required PaymentTransactionModel transaction,
    required String title,
    required String subtitle,
  }) async {
    final service = _tryBillingService();
    if (service == null) return null;
    bool confirming = false;
    String? accountError;

    return showDialog<CheckoutConfirmResult>(
      context: context,
      barrierDismissible: false,
      builder: (dlgCtx) {
        return ModalResourceHost<TextEditingController>(
          create: () => TextEditingController(text: '0917 000 0000'),
          dispose: (c) => c.dispose(),
          builder: (_, mobileController) => StatefulBuilder(
            builder: (ctx, setDlgState) {
              final methodName = transaction.paymentMethod == 'gcash'
                  ? 'GCash'
                  : transaction.paymentMethod == 'paymaya'
                      ? 'Maya'
                      : transaction.paymentMethod == 'grab_pay'
                          ? 'GrabPay'
                          : 'Card';
              return AlertDialog(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                title: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF007DFE).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.account_balance_wallet_rounded,
                        color: Color(0xFF007DFE),
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'PayMongo · $methodName',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.mintSurfaceOf(ctx),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(subtitle, style: const TextStyle(fontSize: 12)),
                            const Divider(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Total due',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  '₱${transaction.amountPhp}.00',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Ref: ${transaction.referenceCode}',
                              style: const TextStyle(fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: mobileController,
                        keyboardType: TextInputType.phone,
                        onChanged: (_) {
                          if (accountError != null) {
                            setDlgState(() => accountError = null);
                          }
                        },
                        decoration: InputDecoration(
                          labelText: '$methodName Mobile / Account',
                          prefixIcon:
                              const Icon(Icons.phone_android_rounded, size: 18),
                          errorText: accountError,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'PayMongo Test Sandbox: Add PAYMONGO_SECRET_KEY in Supabase Secrets anytime to switch to live PayMongo redirect checkout.',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textMutedOf(ctx),
                        ),
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed:
                        confirming ? null : () => Navigator.of(dlgCtx).pop(),
                    child: const Text('Cancel'),
                  ),
                  FilledButton.icon(
                    onPressed: confirming
                        ? null
                        : () async {
                            final account = mobileController.text.trim();
                            if (account.length < 7) {
                              setDlgState(() {
                                accountError =
                                    'Enter a valid $methodName mobile or account number.';
                              });
                              return;
                            }
                            setDlgState(() {
                              confirming = true;
                              accountError = null;
                            });
                            try {
                              final res = await service
                                  .confirmSandboxPayment(transaction.id);
                              if (!dlgCtx.mounted) return;
                              if (res.paid) {
                                Navigator.of(dlgCtx).pop(res);
                              } else {
                                setDlgState(() {
                                  confirming = false;
                                  accountError =
                                      'Payment could not be confirmed. Please retry.';
                                });
                              }
                            } catch (e) {
                              if (!dlgCtx.mounted) return;
                              setDlgState(() {
                                confirming = false;
                                accountError = 'Payment error: $e';
                              });
                            }
                          },
                    icon: confirming
                        ? const SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(
                            Icons.check_circle_outline_rounded,
                            size: 18,
                          ),
                    label: Text('Pay ₱${transaction.amountPhp}'),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bg = AppColors.backgroundOf(context);
    final card = AppColors.cardOf(context);
    final border = AppColors.borderOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);
    final currentUser = context.watch<AuthProvider>().user;

    final overview = _overview;
    final activePlan =
        overview?.currentPlan ?? currentUser?.subscriptionPlan ?? 'free';

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: card,
        title: const Text('Upgrade your plan'),
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                  children: [
                    if (widget.limitBannerMessage != null) ...[
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppColors.warningSurfaceOf(context),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.workspace_premium_rounded,
                              color: AppColors.warning,
                              size: 20,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                widget.limitBannerMessage!,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: heading,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    Center(
                      child: Column(
                        children: [
                          Text(
                            'Scale your Davao impact',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                              color: heading,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Unlock multiple donation centers, remove all ads, and get verified partner priority.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13.5, color: muted),
                          ),
                          const SizedBox(height: 16),
                          SegmentedButton<bool>(
                            segments: const [
                              ButtonSegment<bool>(
                                value: false,
                                label: Text('Monthly'),
                              ),
                              ButtonSegment<bool>(
                                value: true,
                                label: Text('Annual · Save 17%'),
                              ),
                            ],
                            selected: {_isAnnual},
                            onSelectionChanged: (s) {
                              if (s.isNotEmpty) {
                                setState(() => _isAnnual = s.first);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                    if (overview != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: card,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: border),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Center slots used',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: muted,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              overview.maxCenters >= 999
                                  ? '${overview.usedCenters} / Unlimited'
                                  : '${overview.usedCenters} / ${overview.maxCenters}',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      Text(_error!, style: const TextStyle(color: AppColors.danger)),
                    ],
                    const SizedBox(height: 18),
                    ...(overview?.plans ?? _fallbackPlans()).map((plan) {
                      final isCurrent = activePlan == plan.code;
                      final isHighlighted = plan.code == 'partner_plus';
                      final price = _isAnnual
                          ? plan.annualPricePhp
                          : plan.monthlyPricePhp;
                      final unit = _isAnnual ? '/ year' : '/ month';

                      return Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: card,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: isHighlighted
                                ? AppColors.primary
                                : (isCurrent
                                    ? AppColors.primary.withValues(alpha: 0.5)
                                    : border),
                            width: isHighlighted ? 2 : 1,
                          ),
                          boxShadow: isHighlighted
                              ? [
                                  BoxShadow(
                                    color:
                                        AppColors.primary.withValues(alpha: 0.14),
                                    blurRadius: 18,
                                    offset: const Offset(0, 6),
                                  ),
                                ]
                              : null,
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (plan.badge != null)
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  gradient: isHighlighted
                                      ? AppColors.primaryGradient
                                      : AppColors.heroGradient,
                                ),
                                child: Text(
                                  plan.badge!.toUpperCase(),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.9,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            Padding(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          plan.name,
                                          style: TextStyle(
                                            fontSize: 21,
                                            fontWeight: FontWeight.w800,
                                            color: heading,
                                          ),
                                        ),
                                      ),
                                      if (plan.adFree)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 9,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color:
                                                AppColors.mintSurfaceOf(context),
                                            borderRadius:
                                                BorderRadius.circular(20),
                                          ),
                                          child: const Text(
                                            'Ad-Free',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    plan.tagline,
                                    style: TextStyle(fontSize: 13, color: muted),
                                  ),
                                  const SizedBox(height: 16),
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        '₱$price',
                                        style: TextStyle(
                                          fontSize: 32,
                                          fontWeight: FontWeight.w800,
                                          color: heading,
                                          height: 1,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 4),
                                        child: Text(
                                          unit,
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            color: muted,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),
                                  if (isCurrent)
                                    OutlinedButton.icon(
                                      onPressed: null,
                                      icon: const Icon(
                                        Icons.check_circle_rounded,
                                        size: 18,
                                      ),
                                      label: const Text('Your current plan'),
                                    )
                                  else if (plan.code == 'free')
                                    OutlinedButton(
                                      onPressed: null,
                                      child: const Text('Included by default'),
                                    )
                                  else
                                    GradientButton(
                                      label: 'Upgrade to ${plan.name}',
                                      icon: Icons.bolt_rounded,
                                      isLoading: _isCheckingOut,
                                      onPressed: () =>
                                          _startSubscriptionCheckout(plan),
                                    ),
                                  const SizedBox(height: 16),
                                  ...plan.features.map(
                                    (feat) => Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Icon(
                                            feat.toLowerCase().contains('ad-supported')
                                                ? Icons.campaign_outlined
                                                : Icons.check_circle_outline_rounded,
                                            size: 17,
                                            color: feat
                                                    .toLowerCase()
                                                    .contains('ad-supported')
                                                ? muted
                                                : AppColors.primary,
                                          ),
                                          const SizedBox(width: 9),
                                          Expanded(
                                            child: Text(
                                              feat,
                                              style: TextStyle(
                                                fontSize: 13.5,
                                                color: heading,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                    if (overview != null && overview.transactions.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        'RECENT PAYMENTS',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.7,
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 10),
                      ...overview.transactions.take(6).map((tx) {
                        final dateStr = DateFormat('d MMM y · h:mm a')
                            .format(tx.createdAt.toLocal());
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            onTap: tx.isPaid
                                ? () => showPaymentConfirmationDialog(
                                      context,
                                      transaction: tx,
                                      user: currentUser,
                                      expiresAt:
                                          overview.subscriptionExpiresAt,
                                    )
                                : null,
                            leading: Icon(
                              tx.isPaid
                                  ? Icons.verified_rounded
                                  : Icons.schedule_rounded,
                              color: tx.isPaid
                                  ? AppColors.primary
                                  : AppColors.warning,
                            ),
                            title: Text(
                              tx.kind == 'tip'
                                  ? 'GivePoint Support Tip · ₱${tx.amountPhp}'
                                  : '${tx.planCode == 'org_pro' ? 'Organization Pro' : 'Partner Plus'} · ₱${tx.amountPhp}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            subtitle: Text(
                              '${tx.paymentMethod.toUpperCase()} · ${tx.referenceCode}\n$dateStr${tx.isPaid ? ' · Tap for receipt' : ''}',
                              style: TextStyle(fontSize: 12, color: muted),
                            ),
                            isThreeLine: true,
                            trailing: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: tx.isPaid
                                    ? AppColors.mintSurfaceOf(context)
                                    : AppColors.warningSurfaceOf(context),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                tx.isPaid ? 'Paid' : 'Pending',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: tx.isPaid
                                      ? AppColors.primary
                                      : AppColors.warning,
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ],
                  ],
                ),
              ),
      ),
    );
  }

  List<SubscriptionPlanInfo> _fallbackPlans() => const [
        SubscriptionPlanInfo(
          code: 'free',
          name: 'Free',
          tagline: 'For grassroots & community drop-off drives',
          monthlyPricePhp: 0,
          annualPricePhp: 0,
          maxCenters: 1,
          adFree: false,
          features: [
            '1 verified donation center',
            'Direct donor messaging & offer cards',
            'Ad-supported experience',
          ],
        ),
        SubscriptionPlanInfo(
          code: 'partner_plus',
          name: 'Partner Plus',
          tagline: 'For growing charities & multi-barangay hubs',
          monthlyPricePhp: 499,
          annualPricePhp: 4990,
          maxCenters: 5,
          adFree: true,
          badge: 'Most popular',
          features: [
            'Up to 5 verified donation centers',
            'Completely ad-free experience',
            'Verified Partner badge on map & details',
            'Priority Urgent Needs visibility',
          ],
        ),
        SubscriptionPlanInfo(
          code: 'org_pro',
          name: 'Organization Pro',
          tagline: 'For established NGOs, churches & relief networks',
          monthlyPricePhp: 999,
          annualPricePhp: 9990,
          maxCenters: 999,
          adFree: true,
          badge: 'Unlimited centers',
          features: [
            'Unlimited donation center branches',
            'Completely ad-free experience',
            'Davao-wide featured urgent spotlight',
            'Dedicated priority partner support',
          ],
        ),
      ];
}
