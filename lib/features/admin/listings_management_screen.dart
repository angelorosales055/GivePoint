import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_messages.dart';
import '../../core/theme/app_theme.dart';
import '../../models/center_model.dart';
import '../../providers/admin_provider.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/error_retry_view.dart';
import '../../widgets/status_badge.dart';
import 'edit_listing_screen.dart';

class ListingsManagementScreen extends StatefulWidget {
  const ListingsManagementScreen({super.key});

  @override
  State<ListingsManagementScreen> createState() =>
      _ListingsManagementScreenState();
}

class _ListingsManagementScreenState extends State<ListingsManagementScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AdminProvider>().loadListings();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(AdminProvider provider, String q) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) {
        provider.loadListings(query: q.trim());
      }
    });
  }

  Future<void> _confirmRemove(CenterModel center) async {
    final confirmed = await showGivePointConfirmDialog(
      context: context,
      icon: Icons.delete_outline_rounded,
      title: 'Remove this listing?',
      message:
          '${center.name} will be removed from the map and from donor search results.',
      confirmLabel: 'Remove listing',
      cancelLabel: 'Cancel',
    );

    if (!mounted) return;
    if (!confirmed) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text(AppMessages.actionCancelled)),
        );
      return;
    }

    final provider = context.read<AdminProvider>();
    final ok = await provider.removeListing(center.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? '${center.name} removed.'
                : (provider.actionError ?? 'Unable to remove listing.'),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AdminProvider>();
    final items = provider.listings;
    final bg = AppColors.backgroundOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);
    final mint = AppColors.mintSurfaceOf(context);
    final border = AppColors.borderOf(context);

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
                    'Manage listings',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: heading,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${items.length} ${items.length == 1 ? 'center' : 'centers'} · Keep the map up to date.',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: muted,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (q) {
                      _debounce?.cancel();
                      provider.loadListings(query: q.trim());
                    },
                    onChanged: (q) => _onSearchChanged(provider, q),
                    decoration: InputDecoration(
                      hintText: 'Search name or location',
                      prefixIcon: IconButton(
                        tooltip: 'Search listings',
                        onPressed: () => provider.loadListings(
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
                                provider.loadListings(query: '');
                              },
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final entry in const [
                          ('all', 'All'),
                          ('approved', 'Approved'),
                          ('pending', 'Pending'),
                          ('rejected', 'Rejected'),
                          ('inactive', 'Inactive'),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(entry.$2),
                              selected:
                                  provider.listingStatusFilter == entry.$1,
                              selectedColor: AppColors.primary,
                              backgroundColor: mint,
                              labelStyle: TextStyle(
                                color:
                                    provider.listingStatusFilter == entry.$1
                                        ? Colors.white
                                        : heading,
                                fontWeight: FontWeight.w600,
                              ),
                              onSelected: (_) =>
                                  provider.loadListings(status: entry.$1),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => provider.loadListings(),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  children: [
                    if (provider.isLoadingListings && items.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 48),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (provider.listingsError != null && items.isEmpty)
                      ErrorRetryView(
                        title: 'Unable to load listings',
                        message: provider.listingsError!,
                        onRetry: () => provider.loadListings(),
                      )
                    else if (items.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: mint,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Text(
                          'No listings match the current filter.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: muted),
                        ),
                      )
                    else
                      ...items.map((center) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  StatusBadge.fromStatus(center.displayStatus),
                                  const SizedBox(height: 10),
                                  Text(
                                    center.name,
                                    style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                      color: heading,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    center.areaLabel,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: muted,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Divider(color: border),
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      TextButton.icon(
                                        onPressed: () {
                                          Navigator.of(context).push(
                                            MaterialPageRoute<void>(
                                              builder: (_) => EditListingScreen(
                                                center: center,
                                              ),
                                            ),
                                          );
                                        },
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          size: 16,
                                        ),
                                        label: const Text('Edit listing'),
                                      ),
                                      TextButton.icon(
                                        style: TextButton.styleFrom(
                                          foregroundColor: AppColors.danger,
                                        ),
                                        onPressed: () =>
                                            _confirmRemove(center),
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          size: 16,
                                        ),
                                        label: const Text('Remove'),
                                      ),
                                    ],
                                  ),
                                ],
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
