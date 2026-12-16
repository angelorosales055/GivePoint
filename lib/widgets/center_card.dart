import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../models/center_model.dart';

class CenterCard extends StatelessWidget {
  const CenterCard({
    super.key,
    required this.center,
    required this.onTap,
    this.onToggleSave,
    this.onRoute,
    this.isSelected = false,
  });

  final CenterModel center;
  final VoidCallback onTap;
  final VoidCallback? onToggleSave;
  final VoidCallback? onRoute;
  final bool isSelected;

  String _distanceAndArea() {
    if (center.distanceKm != null) {
      final kmText = center.distanceKm! < 10
          ? center.distanceKm!.toStringAsFixed(1)
          : center.distanceKm!.toStringAsFixed(0);
      return '$kmText km away · ${center.barangay}, ${center.city}';
    }
    return center.areaLabel;
  }

  String _hoursLine() {
    if (center.isOpenNow) {
      return 'Open now · ${center.formattedHours}';
    }
    return 'Closed · ${center.formattedHours}';
  }

  @override
  Widget build(BuildContext context) {
    final card = AppColors.cardOf(context);
    final border = AppColors.borderOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);
    final mint = AppColors.mintSurfaceOf(context);

    return Material(
      color: card,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? AppColors.primary : border,
              width: isSelected ? 1.6 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (center.coverPhotoUrl != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.network(
                        center.coverPhotoUrl!,
                        width: 54,
                        height: 54,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          width: 54,
                          height: 54,
                          decoration: BoxDecoration(
                            color: mint,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.storefront_rounded,
                            color: AppColors.primary,
                            size: 24,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                center.name,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: heading,
                                ),
                              ),
                            ),
                            if (center.isVerifiedPartner) ...[
                              const SizedBox(width: 6),
                              const Icon(
                                Icons.verified_rounded,
                                size: 17,
                                color: AppColors.primary,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _distanceAndArea(),
                          style: TextStyle(
                            fontSize: 13,
                            color: muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (onRoute != null)
                    IconButton(
                      onPressed: onRoute,
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Route on map',
                      icon: const Icon(
                        Icons.directions_rounded,
                        color: AppColors.primaryTeal,
                      ),
                    ),
                  if (onToggleSave != null)
                    IconButton(
                      onPressed: onToggleSave,
                      visualDensity: VisualDensity.compact,
                      tooltip: center.isSaved
                          ? 'Remove saved center'
                          : 'Save center',
                      icon: Icon(
                        center.isSaved
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: center.isSaved ? AppColors.primary : muted,
                      ),
                    ),
                ],
              ),
              if (center.categories.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: center.categories.map((cat) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: mint,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        cat.name,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: heading,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _hoursLine(),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: center.isOpenNow ? AppColors.primary : muted,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: muted,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
