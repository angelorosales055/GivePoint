import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/center_model.dart';
import '../../providers/admin_provider.dart';
import '../../widgets/live_centers_map.dart';
import 'edit_listing_screen.dart';
import 'registration_detail_screen.dart';

class AdminMapScreen extends StatefulWidget {
  const AdminMapScreen({super.key, this.tileLayerOverride});

  final Widget? tileLayerOverride;

  @override
  State<AdminMapScreen> createState() => _AdminMapScreenState();
}

class _AdminMapScreenState extends State<AdminMapScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final admin = context.read<AdminProvider>();
      if (admin.listings.isEmpty) {
        admin.loadListings();
      }
    });
  }

  Future<void> _handlePrimaryAction(CenterModel center) async {
    final admin = context.read<AdminProvider>();
    if (center.registrationStatus == 'pending') {
      final detail = await admin.fetchRegistrationDetail(center.id);
      if (!mounted) return;
      if (detail == null) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Unable to load registration details right now.'),
            ),
          );
        return;
      }
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => RegistrationDetailScreen(
            initialRegistration: detail,
          ),
        ),
      );
      if (mounted) {
        await Future.wait([
          admin.loadListings(),
          admin.loadOverview(),
        ]);
      }
      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => EditListingScreen(center: center),
      ),
    );
    if (mounted) {
      await Future.wait([
        admin.loadListings(),
        admin.loadOverview(),
      ]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();

    return LiveCentersMap(
      title: 'Admin Live Map',
      subtitle: 'Monitor all Davao listings',
      centers: admin.listings,
      isLoading: admin.isLoadingListings,
      errorMessage: admin.listingsError,
      onRefresh: () => admin.loadListings(),
      initialFilterKey: 'all',
      filterOptions: [
        MapFilterOption(
          key: 'all',
          label: 'All',
          predicate: (_) => true,
        ),
        MapFilterOption(
          key: 'pending',
          label: 'Pending',
          predicate: (c) => c.registrationStatus == 'pending',
        ),
        MapFilterOption(
          key: 'approved',
          label: 'Approved',
          predicate: (c) =>
              c.registrationStatus == 'approved' && c.isActive,
        ),
        MapFilterOption(
          key: 'rejected',
          label: 'Rejected',
          predicate: (c) => c.registrationStatus == 'rejected',
        ),
        MapFilterOption(
          key: 'inactive',
          label: 'Inactive',
          predicate: (c) => !c.isActive,
        ),
      ],
      primaryActionLabel: (c) =>
          c.registrationStatus == 'pending' ? 'Review' : 'Edit listing',
      primaryActionIcon: (c) => c.registrationStatus == 'pending'
          ? Icons.verified_outlined
          : Icons.edit_outlined,
      onPrimaryAction: _handlePrimaryAction,
      tileLayerOverride: widget.tileLayerOverride,
    );
  }
}
