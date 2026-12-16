import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/constants/ph_locations.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../models/billing_models.dart';
import '../../services/billing_service.dart';
import '../../widgets/error_retry_view.dart';
import '../../widgets/modal_resource_host.dart';
import '../../widgets/shimmer_skeleton.dart';
import '../../widgets/sponsor_ad_banner.dart';

class AdminBusinessScreen extends StatefulWidget {
  const AdminBusinessScreen({super.key});

  @override
  State<AdminBusinessScreen> createState() => _AdminBusinessScreenState();
}

class _AdminBusinessScreenState extends State<AdminBusinessScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController = TabController(length: 3, vsync: this);
  AdminBusinessOverviewModel? _overview;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  BillingService _billing() =>
      BillingService(apiClient: context.read<ApiClient>());

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await _billing().fetchAdminBusinessOverview();
      if (!mounted) return;
      setState(() {
        _overview = res;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Unable to load business overview.';
          _loading = false;
        });
      }
    }
  }

  Future<void> _openCreateSponsorDialog() async {
    bool submitting = false;
    String? err;

    await showDialog<void>(
      context: context,
      builder: (dlgCtx) {
        return ModalResourceHost<List<TextEditingController>>(
          create: () => [
            TextEditingController(),
            TextEditingController(),
            TextEditingController(),
            TextEditingController(text: 'Learn more'),
            TextEditingController(),
            TextEditingController(text: 'Community Sponsor'),
          ],
          dispose: (ctrls) {
            for (final c in ctrls) {
              c.dispose();
            }
          },
          builder: (_, ctrls) {
            final nameCtrl = ctrls[0];
            final headlineCtrl = ctrls[1];
            final descCtrl = ctrls[2];
            final ctaCtrl = ctrls[3];
            final urlCtrl = ctrls[4];
            final badgeCtrl = ctrls[5];
            return StatefulBuilder(
              builder: (ctx, setDlgState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: const Text(
                'Add Community Sponsor Ad',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Sponsor name',
                        hintText: 'e.g., Davao Express Delivery',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: headlineCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Headline',
                        hintText: 'e.g., 15% off heavy donation deliveries',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: descCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Short description',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: ctaCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Button label',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: urlCtrl,
                      keyboardType: TextInputType.url,
                      decoration: const InputDecoration(
                        labelText: 'Target URL (optional)',
                        hintText: 'https://example.com',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: badgeCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Badge text',
                      ),
                    ),
                    if (err != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        err!,
                        style: const TextStyle(
                          color: AppColors.danger,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: submitting ? null : () => Navigator.of(dlgCtx).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: submitting
                      ? null
                      : () async {
                          if (nameCtrl.text.trim().length < 2 ||
                              headlineCtrl.text.trim().length < 4 ||
                              descCtrl.text.trim().length < 6) {
                            setDlgState(() {
                              err = 'Please complete sponsor name, headline, and description.';
                            });
                            return;
                          }
                          setDlgState(() {
                            submitting = true;
                            err = null;
                          });
                          try {
                            await _billing().createSponsorAd(
                              sponsorName: nameCtrl.text,
                              headline: headlineCtrl.text,
                              description: descCtrl.text,
                              ctaLabel: ctaCtrl.text,
                              targetUrl: urlCtrl.text,
                              badgeText: badgeCtrl.text,
                            );
                            SponsorAdBanner.invalidateCache();
                            if (dlgCtx.mounted) Navigator.of(dlgCtx).pop();
                            if (mounted) {
                              HapticFeedback.lightImpact();
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Sponsor ad published!'),
                                ),
                              );
                              await _load();
                            }
                          } catch (e) {
                            setDlgState(() {
                              submitting = false;
                              err = e.toString();
                            });
                          }
                        },
                  child: submitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Publish ad'),
                ),
              ],
            );
              },
            );
          },
        );
      },
    );
  }

  Future<void> _openPublishEmergencyDialog() async {
    String selectedBarangay = 'All Davao City';
    final barangayOptions = <String>[
      'All Davao City',
      ...PhLocations.presets
          .map((p) => p.label.split(',').first.trim())
          .toSet(),
    ];
    bool submitting = false;
    String? err;

    await showDialog<void>(
      context: context,
      builder: (dlgCtx) {
        return ModalResourceHost<List<TextEditingController>>(
          create: () => [TextEditingController(), TextEditingController()],
          dispose: (ctrls) {
            for (final c in ctrls) {
              c.dispose();
            }
          },
          builder: (_, ctrls) {
            final titleCtrl = ctrls[0];
            final msgCtrl = ctrls[1];
            return StatefulBuilder(
              builder: (ctx, setDlgState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: const Row(
                children: [
                  Icon(Icons.campaign_rounded, color: AppColors.danger),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Publish Emergency Relief Alert',
                      style: TextStyle(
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
                    Text(
                      'This urgent banner appears across all Donor Explore maps in Davao City.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textMutedOf(ctx),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: titleCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Alert headline',
                        hintText: 'e.g., Flood Relief Drive — Urgent Water & Blankets',
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: selectedBarangay,
                      decoration: const InputDecoration(
                        labelText: 'Affected Davao area / barangay',
                      ),
                      items: barangayOptions
                          .map(
                            (b) => DropdownMenuItem<String>(
                              value: b,
                              child: Text(b),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setDlgState(() => selectedBarangay = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: msgCtrl,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Relief details & needed items',
                        hintText:
                            'e.g., Evacuees urgently need bottled water, dry clothes, ready-to-eat meals, and hygiene kits.',
                      ),
                    ),
                    if (err != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        err!,
                        style: const TextStyle(
                          color: AppColors.danger,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: submitting ? null : () => Navigator.of(dlgCtx).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.danger,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: submitting
                      ? null
                      : () async {
                          if (titleCtrl.text.trim().length < 3 ||
                              msgCtrl.text.trim().length < 6) {
                            setDlgState(() {
                              err = 'Please enter a headline and relief details.';
                            });
                            return;
                          }
                          setDlgState(() {
                            submitting = true;
                            err = null;
                          });
                          try {
                            await _billing().publishEmergencyAlert(
                              title: titleCtrl.text,
                              message: msgCtrl.text,
                              barangay: selectedBarangay,
                            );
                            if (dlgCtx.mounted) Navigator.of(dlgCtx).pop();
                            if (mounted) {
                              HapticFeedback.mediumImpact();
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Emergency relief banner is now LIVE on Donor maps.',
                                  ),
                                ),
                              );
                              await _load();
                            }
                          } catch (e) {
                            setDlgState(() {
                              submitting = false;
                              err = e.toString();
                            });
                          }
                        },
                  child: submitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Publish Alert'),
                ),
              ],
            );
              },
            );
          },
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

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: card,
        title: const Text('Revenue, Sponsors & Alerts'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Revenue'),
            Tab(text: 'Sponsors'),
            Tab(text: 'Relief Alert'),
          ],
        ),
      ),
      body: _loading
          ? const Padding(
              padding: EdgeInsets.all(20),
              child: CardListSkeleton(itemCount: 4),
            )
          : _error != null
              ? Padding(
                  padding: const EdgeInsets.all(20),
                  child: ErrorRetryView(
                    title: 'Unable to load business dashboard',
                    message: _error!,
                    onRetry: _load,
                  ),
                )
              : TabBarView(
                  controller: _tabController,
                  children: [
                    _buildRevenueTab(card, border, heading, muted),
                    _buildSponsorsTab(card, border, heading, muted),
                    _buildEmergencyTab(card, border, heading, muted),
                  ],
                ),
    );
  }

  Widget _buildRevenueTab(
    Color card,
    Color border,
    Color heading,
    Color muted,
  ) {
    final data = _overview!;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: AppColors.heroGradient,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'TOTAL SUSTAINABILITY REVENUE',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: Color(0xFFBDF5D3),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '₱${NumberFormat('#,##0').format(data.totalRevenuePhp)}',
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Subscriptions: ₱${NumberFormat('#,##0').format(data.subscriptionRevenuePhp)} · '
                  'Support Tips: ₱${NumberFormat('#,##0').format(data.tipRevenuePhp)} · '
                  '${data.paidSubscribersCount} paid ${data.paidSubscribersCount == 1 ? 'partner' : 'partners'}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFFD2EFE0),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Recent PayMongo & GCash Transactions',
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: heading,
            ),
          ),
          const SizedBox(height: 10),
          if (data.recentTransactions.isEmpty)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: border),
              ),
              child: Text(
                'No payment transactions recorded yet. Subscription upgrades and voluntary GCash tips will appear here in real time.',
                style: TextStyle(fontSize: 13, color: muted),
              ),
            )
          else
            ...data.recentTransactions.map((tx) {
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: tx.isPaid
                          ? AppColors.mintSurfaceOf(context)
                          : AppColors.warningSurfaceOf(context),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      tx.kind == 'tip'
                          ? Icons.favorite_rounded
                          : Icons.workspace_premium_rounded,
                      color: tx.isPaid ? AppColors.primary : AppColors.warning,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    '₱${NumberFormat('#,##0').format(tx.amountPhp)} · ${tx.userName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: heading,
                    ),
                  ),
                  subtitle: Text(
                    '${tx.kind == 'tip' ? 'Community Tip' : (tx.planCode ?? 'Subscription')} · '
                    '${tx.paymentMethod.toUpperCase()} · ${tx.referenceCode}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: muted),
                  ),
                  trailing: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: tx.isPaid
                          ? AppColors.primary.withValues(alpha: 0.14)
                          : AppColors.warningSurfaceOf(context),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      tx.status.toUpperCase(),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: tx.isPaid ? AppColors.primary : AppColors.warning,
                      ),
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildSponsorsTab(
    Color card,
    Color border,
    Color heading,
    Color muted,
  ) {
    final sponsors = _overview!.sponsors;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          FilledButton.icon(
            onPressed: _openCreateSponsorDialog,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add Community Sponsor Ad'),
          ),
          const SizedBox(height: 14),
          if (sponsors.isEmpty)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: border),
              ),
              child: Text(
                'No community sponsors yet. Add a local Davao sponsor banner shown only to Free-plan users.',
                style: TextStyle(fontSize: 13, color: muted),
              ),
            )
          else
            ...sponsors.map((ad) {
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              ad.sponsorName,
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: heading,
                              ),
                            ),
                          ),
                          Switch(
                            value: ad.isActive,
                            onChanged: (_) async {
                              await _billing().toggleSponsorAd(ad.id);
                              SponsorAdBanner.invalidateCache();
                              await _load();
                            },
                          ),
                        ],
                      ),
                      Text(
                        ad.headline,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        ad.description,
                        style: TextStyle(fontSize: 12.5, color: muted),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Chip(
                            label: Text(
                              ad.isActive ? 'Active' : 'Paused',
                              style: const TextStyle(fontSize: 11),
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                          const Spacer(),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: AppColors.danger,
                            ),
                            onPressed: () async {
                              await _billing().deleteSponsorAd(ad.id);
                              SponsorAdBanner.invalidateCache();
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Sponsor ad removed.'),
                                  ),
                                );
                                await _load();
                              }
                            },
                            icon: const Icon(Icons.delete_outline_rounded, size: 17),
                            label: const Text('Remove'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _buildEmergencyTab(
    Color card,
    Color border,
    Color heading,
    Color muted,
  ) {
    final active = _overview!.activeEmergencyAlert;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.campaign_rounded,
                      color: AppColors.danger,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Davao Calamity / Emergency Relief Banner',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: heading,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'During typhoons, floods, or barangay fires in Davao City, publish a live banner so donors can immediately jump to affected areas.',
                  style: TextStyle(fontSize: 13, color: muted, height: 1.4),
                ),
                const SizedBox(height: 14),
                if (active != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.dangerSurfaceOf(context),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.danger.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'LIVE NOW${active.barangay != null ? ' · ${active.barangay}' : ''}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                            color: AppColors.danger,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          active.title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: heading,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          active.message,
                          style: TextStyle(fontSize: 13, color: heading),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.danger,
                          ),
                          onPressed: () async {
                            await _billing().clearEmergencyAlert(active.id);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Emergency banner cleared.'),
                                ),
                              );
                              await _load();
                            }
                          },
                          icon: const Icon(Icons.close_rounded, size: 17),
                          label: const Text('Clear active banner'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.danger,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _openPublishEmergencyDialog,
                    icon: const Icon(Icons.campaign_outlined),
                    label: Text(
                      active != null
                          ? 'Replace Active Emergency Alert'
                          : 'Publish Emergency Relief Alert',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
