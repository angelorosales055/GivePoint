import 'package:flutter/material.dart';
import '../core/constants/ph_locations.dart';
import '../core/theme/app_theme.dart';
import '../models/item_category.dart';

class FilterChipBar extends StatelessWidget {
  const FilterChipBar({
    super.key,
    required this.categories,
    required this.selectedIds,
    required this.onToggle,
    this.radiusKm,
  });

  final List<ItemCategory> categories;
  final List<int> selectedIds;
  final void Function(ItemCategory category) onToggle;
  final double? radiusKm;

  @override
  Widget build(BuildContext context) {
    final activeCategories =
        categories.where((c) => selectedIds.contains(c.id)).toList();

    if (activeCategories.isEmpty &&
        (radiusKm == null || radiusKm == PhLocations.defaultSearchRadiusKm)) {
      return const SizedBox.shrink();
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          ...activeCategories.map((cat) {
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: InputChip(
                selected: true,
                showCheckmark: false,
                selectedColor: AppColors.primary,
                deleteIconColor: Colors.white,
                label: Text(
                  cat.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onDeleted: () => onToggle(cat),
              ),
            );
          }),
          if (radiusKm != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: AppColors.primaryDark,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '${radiusKm!.round()} km',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
