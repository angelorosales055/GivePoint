import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_messages.dart';
import '../../core/constants/ph_locations.dart';
import '../../core/theme/app_theme.dart';
import '../../models/item_category.dart';
import '../../providers/auth_provider.dart';
import '../../providers/centers_provider.dart';
import '../../widgets/gradient_button.dart';

class FilterCentersScreen extends StatefulWidget {
  const FilterCentersScreen({super.key});

  @override
  State<FilterCentersScreen> createState() => _FilterCentersScreenState();
}

class _FilterCentersScreenState extends State<FilterCentersScreen> {
  late Set<int> _selectedCategoryIds;
  late double _radiusKm;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    final centersProvider = context.read<CentersProvider>();
    _selectedCategoryIds = Set<int>.from(centersProvider.selectedCategoryIds);
    _radiusKm = centersProvider.radiusKm.clamp(1.0, 25.0);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = context.read<AuthProvider>();
      if (auth.categories.isEmpty) {
        auth.loadCategories();
      }
    });
  }

  Future<void> _applyFilters() async {
    if (_selectedCategoryIds.isEmpty) {
      setState(() => _validationError = AppMessages.selectAtLeastOneItemType);
      return;
    }

    final centersProvider = context.read<CentersProvider>();
    await centersProvider.applyFilters(
      categoryIds: _selectedCategoryIds.toList(),
      radiusKm: _radiusKm,
    );

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _resetFilters() async {
    setState(() {
      _selectedCategoryIds.clear();
      _radiusKm = PhLocations.defaultSearchRadiusKm;
      _validationError = null;
    });
    await context.read<CentersProvider>().clearFilters();
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = context.watch<AuthProvider>().categories;
    final availableCategories = categories.isNotEmpty
        ? categories
        : const [
            ItemCategory(id: 1, name: 'Clothes'),
            ItemCategory(id: 2, name: 'Food'),
            ItemCategory(id: 3, name: 'Books'),
            ItemCategory(id: 4, name: 'School supplies'),
            ItemCategory(id: 5, name: 'Household items'),
            ItemCategory(id: 6, name: 'Other'),
            ItemCategory(id: 7, name: 'Medical supplies'),
            ItemCategory(id: 8, name: 'Pet food & supplies'),
          ];
    final card = AppColors.cardOf(context);
    final bg = AppColors.backgroundOf(context);
    final border = AppColors.borderOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);
    final mint = AppColors.mintSurfaceOf(context);

    return Scaffold(
      backgroundColor: card,
      appBar: AppBar(
        backgroundColor: card,
        title: const Text('Find the right fit'),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Choose what you'd like to donate.",
                style: TextStyle(fontSize: 14, color: muted),
              ),
              const SizedBox(height: 20),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Accepted items',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: heading,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: availableCategories.map((category) {
                          final selected =
                              _selectedCategoryIds.contains(category.id);
                          return FilterChip(
                            selected: selected,
                            showCheckmark: true,
                            checkmarkColor: Colors.white,
                            selectedColor: AppColors.primary,
                            backgroundColor: mint,
                            side: BorderSide(
                              color: selected
                                  ? AppColors.primary
                                  : border,
                            ),
                            label: Text(
                              category.name,
                              style: TextStyle(
                                color: selected ? Colors.white : heading,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            onSelected: (isSelected) {
                              setState(() {
                                _validationError = null;
                                if (isSelected) {
                                  _selectedCategoryIds.add(category.id);
                                } else {
                                  _selectedCategoryIds.remove(category.id);
                                }
                              });
                            },
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 22),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: bg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: border),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Distance',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: heading,
                                  ),
                                ),
                                Text(
                                  '${_radiusKm.round()} km',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                            Slider(
                              value: _radiusKm,
                              min: 1,
                              max: 25,
                              divisions: 24,
                              activeColor: AppColors.primary,
                              onChanged: (value) {
                                setState(() => _radiusKm = value.roundToDouble());
                              },
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '1 km',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: muted,
                                  ),
                                ),
                                Text(
                                  '25 km',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: muted,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Show centers accepting any selected item type.',
                        style: TextStyle(
                          fontSize: 13,
                          color: muted,
                        ),
                      ),
                      if (_validationError != null) ...[
                        const SizedBox(height: 14),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.dangerSurface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.danger.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Text(
                            _validationError!,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.danger,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              GradientButton(
                onPressed: _applyFilters,
                label: 'Apply filters',
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: _resetFilters,
                child: const Text('Reset filters'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
