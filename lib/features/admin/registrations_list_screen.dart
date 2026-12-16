import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/admin_provider.dart';
import '../../widgets/error_retry_view.dart';
import '../../widgets/status_badge.dart';
import 'registration_detail_screen.dart';

class RegistrationsListScreen extends StatefulWidget {
  const RegistrationsListScreen({super.key});

  @override
  State<RegistrationsListScreen> createState() =>
      _RegistrationsListScreenState();
}

class _RegistrationsListScreenState extends State<RegistrationsListScreen> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AdminProvider>().loadRegistrations();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AdminProvider>();
    final items = provider.registrations;
    final bg = AppColors.backgroundOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);
    final mint = AppColors.mintSurfaceOf(context);

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Registrations',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: heading,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${provider.overview.pendingRegistrations} centers waiting to join the map',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: muted,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (q) => provider.loadRegistrations(query: q),
                    onChanged: (q) {
                      setState(() {});
                      if (q.isEmpty && provider.registrationQuery.isNotEmpty) {
                        provider.loadRegistrations(query: '');
                      }
                    },
                    decoration: InputDecoration(
                      hintText: 'Search center or organization',
                      prefixIcon: IconButton(
                        tooltip: 'Search registrations',
                        onPressed: () => provider.loadRegistrations(
                          query: _searchController.text,
                        ),
                        icon: Icon(
                          Icons.search_rounded,
                          color: muted,
                        ),
                      ),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {});
                                provider.loadRegistrations(query: '');
                              },
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final entry in const [
                        ('pending', 'Pending'),
                        ('approved', 'Approved'),
                        ('rejected', 'Rejected'),
                      ])
                        ChoiceChip(
                          label: Text(entry.$2),
                          selected:
                              provider.registrationStatusFilter == entry.$1,
                          selectedColor: AppColors.primary,
                          backgroundColor: mint,
                          labelStyle: TextStyle(
                            color:
                                provider.registrationStatusFilter == entry.$1
                                    ? Colors.white
                                    : heading,
                            fontWeight: FontWeight.w600,
                          ),
                          onSelected: (_) =>
                              provider.loadRegistrations(status: entry.$1),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => provider.loadRegistrations(),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  children: [
                    if (provider.isLoadingRegistrations && items.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 48),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (provider.registrationsError != null && items.isEmpty)
                      ErrorRetryView(
                        title: 'Unable to load registrations',
                        message: provider.registrationsError!,
                        onRetry: () => provider.loadRegistrations(),
                      )
                    else if (items.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: mint,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          'No registrations match the current filter.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: muted),
                        ),
                      )
                    else
                      ...items.map((reg) {
                        final center = reg.center;
                        final dateStr = center.createdAt != null
                            ? DateFormat('d MMM')
                                .format(center.createdAt!.toLocal())
                            : '';
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Card(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => RegistrationDetailScreen(
                                      initialRegistration: reg,
                                    ),
                                  ),
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        StatusBadge.fromStatus(
                                          center.registrationStatus,
                                        ),
                                        if (dateStr.isNotEmpty) ...[
                                          const SizedBox(width: 8),
                                          Text(
                                            dateStr,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: muted,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      center.name,
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                        color: heading,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${center.organizationName}\n${center.barangay}, ${center.city}',
                                      style: TextStyle(
                                        fontSize: 13,
                                        height: 1.35,
                                        color: muted,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    const Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'Review registration',
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                        Icon(
                                          Icons.chevron_right_rounded,
                                          color: AppColors.primary,
                                          size: 20,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
