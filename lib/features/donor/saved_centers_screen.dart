import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../models/center_model.dart';
import '../../providers/centers_provider.dart';
import '../../providers/saved_centers_provider.dart';
import '../../widgets/center_card.dart';
import '../../widgets/error_retry_view.dart';
import '../../widgets/shimmer_skeleton.dart';
import 'center_details_screen.dart';

class SavedCentersScreen extends StatefulWidget {
  const SavedCentersScreen({
    super.key,
    this.tileLayerOverride,
    this.onRouteToCenter,
  });

  final Widget? tileLayerOverride;
  final void Function(CenterModel center)? onRouteToCenter;

  @override
  State<SavedCentersScreen> createState() => _SavedCentersScreenState();
}

class _SavedCentersScreenState extends State<SavedCentersScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refresh();
    });
  }

  Future<void> _refresh() async {
    final centers = context.read<CentersProvider>();
    await context.read<SavedCentersProvider>().loadSavedCenters(
          lat: centers.currentLocation.latitude,
          lng: centers.currentLocation.longitude,
        );
  }

  Future<void> _handleRemove(CenterModel center) async {
    HapticFeedback.lightImpact();
    final savedProvider = context.read<SavedCentersProvider>();
    final centersProvider = context.read<CentersProvider>();
    final result = await savedProvider.removeSavedCenter(center.id);
    if (result.success) {
      centersProvider.updateSavedFlag(center.id, false);
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final savedProvider = context.watch<SavedCentersProvider>();
    final list = savedProvider.savedCenters;
    final bg = AppColors.backgroundOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);
    final mint = AppColors.mintSurfaceOf(context);

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              Text(
                'Saved for later',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: heading,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Your favorite places to give.',
                style: TextStyle(fontSize: 14, color: muted),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${list.length} saved ${list.length == 1 ? 'center' : 'centers'}',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                  Text(
                    'By distance',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: muted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (savedProvider.isOfflineCache)
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.warningSurfaceOf(context),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.warning.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.cloud_off_rounded,
                        size: 18,
                        color: AppColors.warning,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Offline mode · Showing saved centers from your device.',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: heading,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (savedProvider.isLoading && list.isEmpty)
                const CenterListSkeleton(itemCount: 3)
              else if (savedProvider.errorMessage != null && list.isEmpty)
                ErrorRetryView(
                  title: 'Unable to load saved centers',
                  message: savedProvider.errorMessage!,
                  onRetry: _refresh,
                )
              else if (list.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: mint,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.favorite_border_rounded,
                        size: 36,
                        color: AppColors.primary,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'No saved centers yet',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: heading,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Tap the heart icon on any donation center to save it for later.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                )
              else ...[
                ...list.map((center) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: CenterCard(
                      center: center.copyWith(isSaved: true),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => CenterDetailsScreen(
                              initialCenter: center.copyWith(isSaved: true),
                              tileLayerOverride: widget.tileLayerOverride,
                              onNavigateOnMap: widget.onRouteToCenter,
                            ),
                          ),
                        );
                      },
                      onRoute: widget.onRouteToCenter != null
                          ? () => widget.onRouteToCenter!(center)
                          : null,
                      onToggleSave: () => _handleRemove(center),
                    ),
                  );
                }),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: mint,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.favorite_border_rounded,
                        color: AppColors.primary,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Keep your giving list up to date',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: heading,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Open a center to get directions, call, or remove it from your saved list.',
                        style: TextStyle(
                          fontSize: 13,
                          color: muted,
                        ),
                      ),
                    ],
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
