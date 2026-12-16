import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../models/center_model.dart';
import '../../providers/org_centers_provider.dart';
import '../../services/device_launcher_service.dart';
import '../../widgets/live_centers_map.dart';
import '../../widgets/status_badge.dart';
import 'center_form_screen.dart';
import 'registration_status_screen.dart';

class OrgMapScreen extends StatefulWidget {
  const OrgMapScreen({super.key, this.tileLayerOverride});

  final Widget? tileLayerOverride;

  @override
  State<OrgMapScreen> createState() => _OrgMapScreenState();
}

class _OrgMapScreenState extends State<OrgMapScreen> {
  final DeviceLauncherService _launcher = DeviceLauncherService();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<OrgCentersProvider>().loadMapCenters();
    });
  }

  Future<void> _openRegister() async {
    final created = await Navigator.of(context).push<CenterModel>(
      MaterialPageRoute<CenterModel>(
        builder: (_) => CenterFormScreen(
          tileLayerOverride: widget.tileLayerOverride,
        ),
      ),
    );
    if (created != null && mounted) {
      await context.read<OrgCentersProvider>().loadMapCenters();
    }
  }

  Future<void> _openOwnCenter(CenterModel center) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => RegistrationStatusScreen(
          centerId: center.id,
          initialCenter: center,
          tileLayerOverride: widget.tileLayerOverride,
        ),
      ),
    );
    if (mounted) {
      await context.read<OrgCentersProvider>().loadMapCenters();
    }
  }

  void _openCommunityHubDetails(CenterModel center) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardOf(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        final heading = AppColors.headingOf(sheetCtx);
        final muted = AppColors.textMutedOf(sheetCtx);
        final border = AppColors.borderOf(sheetCtx);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                StatusBadge.fromStatus(center.displayStatus),
                const SizedBox(height: 10),
                Text(
                  center.name,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: heading,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  center.organizationName,
                  style: TextStyle(fontSize: 13.5, color: muted),
                ),
                const SizedBox(height: 12),
                Text(
                  center.fullAddress,
                  style: TextStyle(fontSize: 13.5, color: heading),
                ),
                const SizedBox(height: 6),
                Text(
                  '${center.formattedHours} · ${center.contactNumber}',
                  style: TextStyle(fontSize: 13, color: muted),
                ),
                if (center.categories.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: center.categories
                        .map(
                          (c) => Chip(
                            label: Text(c.name),
                            visualDensity: VisualDensity.compact,
                          ),
                        )
                        .toList(),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            _launcher.callPhone(center.contactNumber),
                        icon: const Icon(Icons.call_outlined, size: 18),
                        label: const Text('Call'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _launcher.openDirections(
                          latitude: center.latitude,
                          longitude: center.longitude,
                          label: center.name,
                        ),
                        icon: const Icon(Icons.directions_rounded, size: 18),
                        label: const Text('Directions'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OrgCentersProvider>();
    final ownIds = provider.centers.map((c) => c.id).toSet();

    // Merge organization's own centers with all approved Davao hubs (deduplicated).
    final mergedById = <int, CenterModel>{};
    for (final c in provider.davaoMapCenters) {
      mergedById[c.id] = c;
    }
    for (final c in provider.centers) {
      mergedById[c.id] = c;
    }
    final allCenters = mergedById.values.toList();

    return LiveCentersMap(
      title: 'Davao Live Map',
      subtitle: 'Your centers & Davao hubs',
      centers: allCenters,
      isLoading: provider.isLoadingMap || provider.isLoading,
      errorMessage: provider.mapError,
      onRefresh: provider.loadMapCenters,
      isOwnCenter: (c) => ownIds.contains(c.id),
      initialFilterKey: 'all',
      filterOptions: [
        MapFilterOption(
          key: 'all',
          label: 'All Davao',
          predicate: (_) => true,
        ),
        MapFilterOption(
          key: 'mine',
          label: 'My centers',
          predicate: (c) => ownIds.contains(c.id),
        ),
        MapFilterOption(
          key: 'approved',
          label: 'Approved',
          predicate: (c) =>
              c.registrationStatus == 'approved' && c.isActive,
        ),
        MapFilterOption(
          key: 'pending',
          label: 'Pending',
          predicate: (c) =>
              ownIds.contains(c.id) && c.registrationStatus == 'pending',
        ),
      ],
      primaryActionLabel: (c) =>
          ownIds.contains(c.id) ? 'Manage center' : 'Hub details',
      primaryActionIcon: (c) => ownIds.contains(c.id)
          ? Icons.tune_rounded
          : Icons.info_outline_rounded,
      onPrimaryAction: (c) {
        if (ownIds.contains(c.id)) {
          _openOwnCenter(c);
        } else {
          _openCommunityHubDetails(c);
        }
      },
      headerTrailing: FilledButton.tonalIcon(
        onPressed: _openRegister,
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          minimumSize: const Size(0, 34),
          backgroundColor: AppColors.mintSurfaceOf(context),
          foregroundColor: AppColors.primary,
        ),
        icon: const Icon(Icons.add_location_alt_outlined, size: 16),
        label: const Text(
          'Add pin',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ),
      tileLayerOverride: widget.tileLayerOverride,
    );
  }
}
