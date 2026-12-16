import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../models/billing_models.dart';
import '../../services/billing_service.dart';
import '../../widgets/error_retry_view.dart';
import '../../widgets/shimmer_skeleton.dart';

class OrgAnalyticsScreen extends StatefulWidget {
  const OrgAnalyticsScreen({super.key});

  @override
  State<OrgAnalyticsScreen> createState() => _OrgAnalyticsScreenState();
}

class _OrgAnalyticsScreenState extends State<OrgAnalyticsScreen> {
  OrgAnalyticsModel? _data;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = context.read<ApiClient>();
      final res = await BillingService(apiClient: api).fetchOrgAnalytics();
      if (!mounted) return;
      setState(() {
        _data = res;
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
          _error = 'Unable to load organization analytics right now.';
          _loading = false;
        });
      }
    }
  }

  void _copyCsvReport(OrgAnalyticsModel data) {
    final buf = StringBuffer();
    buf.writeln('GivePoint Organization Transparency Report');
    buf.writeln(
      'Generated,${DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now())}',
    );
    buf.writeln('Total Centers,${data.totalCenters}');
    buf.writeln('Approved Active Centers,${data.activeCenters}');
    buf.writeln('Donor Conversations,${data.totalConversations}');
    buf.writeln('Total Offers,${data.totalOffers}');
    buf.writeln('Pending Offers,${data.pendingOffers}');
    buf.writeln('Confirmed Drop-Offs,${data.confirmedOffers}');
    buf.writeln('Verified Received Donations,${data.receivedOffers}');
    buf.writeln('Declined Offers,${data.declinedOffers}');
    buf.writeln('Completion Rate,${data.completionRate}%');
    buf.writeln(
      'Average Rating,${data.averageRating.toStringAsFixed(1)} (${data.reviewCount} reviews)',
    );
    buf.writeln('');
    buf.writeln('Verified Drop-Off Log');
    buf.writeln('Date,Center,Donor,Handover Code,Items');
    for (final row in data.recentCompleted) {
      final dt = DateFormat('yyyy-MM-dd').format(row.verifiedAt.toLocal());
      final items = row.items.join(' / ').replaceAll(',', ';');
      buf.writeln(
        '$dt,"${row.centerName}","${row.donorName}",${row.handoverCode ?? '-'},"$items"',
      );
    }
    Clipboard.setData(ClipboardData(text: buf.toString()));
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Transparency report CSV copied! Paste into Excel or Google Sheets.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bg = AppColors.backgroundOf(context);
    final card = AppColors.cardOf(context);
    final border = AppColors.borderOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);
    final mint = AppColors.mintSurfaceOf(context);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: card,
        title: const Text('Insights & Transparency'),
        actions: [
          if (_data != null)
            IconButton(
              tooltip: 'Copy CSV transparency report',
              icon: const Icon(Icons.download_rounded),
              onPressed: () => _copyCsvReport(_data!),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            if (_loading)
              const CardListSkeleton(itemCount: 4)
            else if (_error != null)
              ErrorRetryView(
                title: 'Analytics unavailable',
                message: _error!,
                onRetry: _load,
              )
            else if (_data != null) ...[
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
                      'DONATION IMPACT OVERVIEW',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                        color: Color(0xFFBDF5D3),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${_data!.receivedOffers} verified donations received',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_data!.completionRate}% offer completion rate · ${_data!.activeCenters}/${_data!.totalCenters} active centers',
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFFD2EFE0),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 1.75,
                children: [
                  _KpiCard(
                    icon: Icons.forum_outlined,
                    label: 'Donor Chats',
                    value: '${_data!.totalConversations}',
                    card: card,
                    border: border,
                    heading: heading,
                    muted: muted,
                  ),
                  _KpiCard(
                    icon: Icons.volunteer_activism_outlined,
                    label: 'Total Offers',
                    value: '${_data!.totalOffers}',
                    card: card,
                    border: border,
                    heading: heading,
                    muted: muted,
                  ),
                  _KpiCard(
                    icon: Icons.star_rounded,
                    label: 'Avg Rating',
                    value: _data!.reviewCount > 0
                        ? '${_data!.averageRating.toStringAsFixed(1)} ★ (${_data!.reviewCount})'
                        : 'No reviews',
                    card: card,
                    border: border,
                    heading: heading,
                    muted: muted,
                  ),
                  _KpiCard(
                    icon: Icons.verified_rounded,
                    label: 'Completion',
                    value: '${_data!.completionRate}%',
                    card: card,
                    border: border,
                    heading: heading,
                    muted: muted,
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                'Offer Pipeline',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: heading,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _FunnelChip(
                      label: 'Pending',
                      count: _data!.pendingOffers,
                      color: AppColors.warning,
                    ),
                    _FunnelChip(
                      label: 'Confirmed',
                      count: _data!.confirmedOffers,
                      color: AppColors.primaryTeal,
                    ),
                    _FunnelChip(
                      label: 'Received',
                      count: _data!.receivedOffers,
                      color: AppColors.primary,
                    ),
                    _FunnelChip(
                      label: 'Declined',
                      count: _data!.declinedOffers,
                      color: AppColors.danger,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Top Donated Categories',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: heading,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: border),
                ),
                child: _data!.topCategories.isEmpty
                    ? Text(
                        'Once donors complete drop-offs, your most donated item categories will appear here.',
                        style: TextStyle(fontSize: 13, color: muted),
                      )
                    : Column(
                        children: _data!.topCategories.map((cat) {
                          final maxCount = _data!.topCategories.first.count;
                          final ratio = maxCount > 0 ? cat.count / maxCount : 0.0;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      cat.name,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: heading,
                                      ),
                                    ),
                                    Text(
                                      '${cat.count} ${cat.count == 1 ? 'offer' : 'offers'}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(6),
                                  child: LinearProgressIndicator(
                                    value: ratio.clamp(0.08, 1.0),
                                    minHeight: 7,
                                    backgroundColor: mint,
                                    valueColor: const AlwaysStoppedAnimation(
                                      AppColors.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Recent Verified Handovers',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: heading,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => _copyCsvReport(_data!),
                    icon: const Icon(Icons.copy_rounded, size: 16),
                    label: const Text('Copy CSV'),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (_data!.recentCompleted.isEmpty)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: border),
                  ),
                  child: Text(
                    'No verified drop-offs logged yet. Confirm a donor offer in Messages and tap Verify handover when items arrive.',
                    style: TextStyle(fontSize: 13, color: muted),
                  ),
                )
              else
                ..._data!.recentCompleted.map((item) {
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: mint,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.verified_rounded,
                          color: AppColors.primary,
                          size: 20,
                        ),
                      ),
                      title: Text(
                        '${item.donorName} · ${item.centerName}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: heading,
                        ),
                      ),
                      subtitle: Text(
                        '${item.items.join(', ')}${item.handoverCode != null ? ' · ${item.handoverCode}' : ''}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                      trailing: Text(
                        DateFormat('d MMM').format(item.verifiedAt.toLocal()),
                        style: TextStyle(fontSize: 11.5, color: muted),
                      ),
                    ),
                  );
                }),
            ],
          ],
        ),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.card,
    required this.border,
    required this.heading,
    required this.muted,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color card;
  final Color border;
  final Color heading;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(icon, size: 17, color: AppColors.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: muted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: heading,
            ),
          ),
        ],
      ),
    );
  }
}

class _FunnelChip extends StatelessWidget {
  const _FunnelChip({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          '$count',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: AppColors.textMutedOf(context),
          ),
        ),
      ],
    );
  }
}
