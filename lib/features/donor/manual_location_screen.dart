import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_messages.dart';
import '../../core/constants/ph_locations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/map_tiles.dart';
import '../../providers/centers_provider.dart';
import '../../widgets/gradient_button.dart';

class ManualLocationScreen extends StatefulWidget {
  const ManualLocationScreen({
    super.key,
    this.showBackButton = false,
    this.onResolved,
    this.tileLayerOverride,
  });

  final bool showBackButton;
  final VoidCallback? onResolved;
  final Widget? tileLayerOverride;

  @override
  State<ManualLocationScreen> createState() => _ManualLocationScreenState();
}

class _ManualLocationScreenState extends State<ManualLocationScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _areaController;
  final FocusNode _areaFocusNode = FocusNode();
  bool _showSuggestions = false;

  @override
  void initState() {
    super.initState();
    final initialLabel = context.read<CentersProvider>().areaLabel;
    _areaController = TextEditingController(
      text: initialLabel.isNotEmpty ? initialLabel : 'Talomo, Davao City',
    );
    _areaFocusNode.addListener(() {
      if (mounted) {
        setState(() => _showSuggestions = _areaFocusNode.hasFocus);
      }
    });
  }

  @override
  void dispose() {
    _areaFocusNode.dispose();
    _areaController.dispose();
    super.dispose();
  }

  List<PhLocationPreset> _filteredPresets() {
    final q = _areaController.text.trim().toLowerCase();
    if (q.isEmpty) {
      return PhLocations.presets.take(8).toList();
    }
    return PhLocations.presets
        .where((p) => p.label.toLowerCase().contains(q))
        .take(8)
        .toList();
  }

  Future<void> _submitArea() async {
    _areaFocusNode.unfocus();
    setState(() => _showSuggestions = false);
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    final provider = context.read<CentersProvider>();
    await provider.setManualArea(_areaController.text.trim());
    if (mounted) {
      widget.onResolved?.call();
      if (widget.showBackButton && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    }
  }

  Future<void> _useMyLocation() async {
    final provider = context.read<CentersProvider>();
    final ok = await provider.detectGpsAndLoad();
    if (!mounted) return;
    if (ok) {
      widget.onResolved?.call();
      if (widget.showBackButton && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(AppMessages.locationUnavailable)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CentersProvider>();
    final bg = AppColors.cardOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);
    final border = AppColors.borderOf(context);
    final matches = _showSuggestions ? _filteredPresets() : const <PhLocationPreset>[];

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        automaticallyImplyLeading: widget.showBackButton,
        title: const Text('Choose your area'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: SizedBox(
                    height: 170,
                    width: double.infinity,
                    child: Stack(
                      children: [
                        FlutterMap(
                          options: MapOptions(
                            initialCenter: provider.currentLocation,
                            initialZoom: 13.5,
                            interactionOptions: const InteractionOptions(
                              flags: InteractiveFlag.none,
                            ),
                          ),
                          children: [
                            MapTiles.buildTileLayer(
                              style: AppColors.isDark(context)
                                  ? MapLayerStyle.dark
                                  : MapLayerStyle.street,
                              override: widget.tileLayerOverride,
                            ),
                            MarkerLayer(
                              markers: [
                                Marker(
                                  point: provider.currentLocation,
                                  width: 44,
                                  height: 44,
                                  child: const Icon(
                                    Icons.location_on_rounded,
                                    color: AppColors.primary,
                                    size: 38,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        Positioned(
                          right: 12,
                          bottom: 12,
                          child: FilledButton.tonalIcon(
                            style: FilledButton.styleFrom(
                              backgroundColor: bg,
                              foregroundColor: heading,
                            ),
                            onPressed: provider.isLoading ? null : _useMyLocation,
                            icon: const Icon(Icons.my_location_rounded, size: 16),
                            label: const Text('My location'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  "Let's find your community.",
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: heading,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  AppMessages.locationUnavailable,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.4,
                    color: muted,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'City or barangay (Davao City)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: heading,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _areaController,
                  focusNode: _areaFocusNode,
                  textInputAction: TextInputAction.search,
                  onChanged: (_) => setState(() => _showSuggestions = true),
                  onFieldSubmitted: (_) => _submitArea(),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(
                      Icons.location_on_outlined,
                      color: AppColors.primary,
                    ),
                    hintText: 'Type a Davao barangay (e.g. Ma-a, Matina, Buhangin)',
                    suffixIcon: _areaController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _areaController.clear();
                              setState(() => _showSuggestions = true);
                            },
                          )
                        : const Icon(Icons.arrow_drop_down_rounded),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return AppMessages.locationUnavailable;
                    }
                    return null;
                  },
                ),
                if (matches.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    constraints: const BoxConstraints(maxHeight: 220),
                    decoration: BoxDecoration(
                      color: AppColors.backgroundOf(context),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: border),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      itemCount: matches.length,
                      separatorBuilder: (_, _) =>
                          Divider(height: 1, color: border),
                      itemBuilder: (ctx, i) {
                        final preset = matches[i];
                        return ListTile(
                          dense: true,
                          leading: const Icon(
                            Icons.place_outlined,
                            size: 18,
                            color: AppColors.primary,
                          ),
                          title: Text(
                            preset.label,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: heading,
                            ),
                          ),
                          onTap: () {
                            _areaController.text = preset.label;
                            _areaFocusNode.unfocus();
                            setState(() => _showSuggestions = false);
                          },
                        );
                      },
                    ),
                  ),
                const SizedBox(height: 22),
                GradientButton(
                  label: 'Find centers',
                  icon: Icons.search_rounded,
                  isLoading: provider.isLoading,
                  onPressed: _submitArea,
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: provider.isLoading ? null : _useMyLocation,
                  icon: const Icon(Icons.my_location_rounded),
                  label: const Text('Use my location'),
                ),
                const SizedBox(height: 14),
                Text(
                  'Your location is only used to find nearby donation centers and calculate routes.',
                  style: TextStyle(fontSize: 12.5, color: muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
