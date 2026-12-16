import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_messages.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/map_tiles.dart';
import '../../core/utils/validators.dart';
import '../../models/center_model.dart';
import '../../models/item_category.dart';
import '../../providers/admin_provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/location_service.dart';
import '../../services/org_service.dart';
import '../../widgets/modal_resource_host.dart';

class EditListingScreen extends StatefulWidget {
  const EditListingScreen({super.key, required this.center});

  final CenterModel center;

  @override
  State<EditListingScreen> createState() => _EditListingScreenState();
}

class _EditListingScreenState extends State<EditListingScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _orgNameController;
  late final TextEditingController _addressController;
  late final TextEditingController _barangayController;
  late final TextEditingController _cityController;
  late final TextEditingController _contactController;

  late String _operatingDays;
  late TimeOfDay _opensAt;
  late TimeOfDay _closesAt;
  late Set<int> _selectedCategoryIds;
  late LatLng _pinLocation;
  bool _isLocatingAddress = false;
  final LocationService _locationService = LocationService();
  String? _validationError;

  static const List<String> _dayPresets = [
    'Monday-Saturday',
    'Monday-Friday',
    'Monday-Sunday',
    'Weekends',
  ];

  @override
  void initState() {
    super.initState();
    final c = widget.center;
    _nameController = TextEditingController(text: c.name);
    _orgNameController = TextEditingController(text: c.organizationName);
    _addressController = TextEditingController(text: c.address);
    _barangayController = TextEditingController(text: c.barangay);
    _cityController = TextEditingController(text: c.city);
    _contactController = TextEditingController(text: c.contactNumber);
    _operatingDays =
        _dayPresets.contains(c.operatingDays) ? c.operatingDays : 'Monday-Saturday';
    _opensAt = _parseTime(c.opensAt);
    _closesAt = _parseTime(c.closesAt);
    _selectedCategoryIds = c.categories.map((e) => e.id).toSet();
    _pinLocation = LatLng(c.latitude, c.longitude);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AdminProvider>().clearActionErrors();
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _orgNameController.dispose();
    _addressController.dispose();
    _barangayController.dispose();
    _cityController.dispose();
    _contactController.dispose();
    super.dispose();
  }

  TimeOfDay _parseTime(String hhmm) {
    final parts = hhmm.split(':');
    final h = parts.isNotEmpty ? int.tryParse(parts[0]) ?? 9 : 9;
    final m = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    return TimeOfDay(hour: h.clamp(0, 23), minute: m.clamp(0, 59));
  }

  String _toHhMm(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

  String _formatDisplayTime(TimeOfDay time) {
    final suffix = time.hour >= 12 ? 'PM' : 'AM';
    final h = time.hour == 0 ? 12 : (time.hour > 12 ? time.hour - 12 : time.hour);
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m $suffix';
  }

  Future<void> _pickTime({required bool isOpen}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isOpen ? _opensAt : _closesAt,
    );
    if (picked == null) return;
    setState(() {
      if (isOpen) {
        _opensAt = picked;
      } else {
        _closesAt = picked;
      }
      _validationError = null;
    });
  }

  Future<void> _locatePinFromAddress() async {
    setState(() => _isLocatingAddress = true);
    final coords = await _locationService.geocodeAddress(
      address: _addressController.text.trim(),
      barangay: _barangayController.text.trim(),
      city: _cityController.text.trim(),
    );
    if (!mounted) return;
    setState(() {
      _isLocatingAddress = false;
      if (coords != null) _pinLocation = coords;
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            coords != null
                ? 'Map pin updated to match the address.'
                : 'Could not pinpoint address — tap Adjust pin to place manually.',
          ),
        ),
      );
  }

  Future<void> _pickPinOnMap() async {
    final picked = await showModalBottomSheet<LatLng>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardOf(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        var tempPin = _pinLocation;
        var zoom = 15.0;
        MapLayerStyle? layerOverride;
        final heading = AppColors.headingOf(sheetContext);
        final muted = AppColors.textMutedOf(sheetContext);
        return ModalResourceHost<MapController>(
          create: MapController.new,
          dispose: (c) => c.dispose(),
          builder: (_, mapController) => StatefulBuilder(
            builder: (modalCtx, setModalState) {
            final effectiveLayer = layerOverride ??
                (AppColors.isDark(modalCtx)
                    ? MapLayerStyle.dark
                    : MapLayerStyle.street);
            return SizedBox(
              height: MediaQuery.of(modalCtx).size.height * 0.74,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Adjust listing pin',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: heading,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Switch map layer',
                          icon: const Icon(Icons.layers_outlined),
                          onPressed: () => setModalState(() {
                            layerOverride = MapTiles.nextStyle(effectiveLayer);
                          }),
                        ),
                        IconButton(
                          tooltip: 'Close',
                          icon: Icon(Icons.close_rounded, color: muted),
                          onPressed: () => Navigator.of(sheetContext).pop(),
                        ),
                      ],
                    ),
                    Text(
                      'Tap anywhere on the map to relocate this center.',
                      style: TextStyle(fontSize: 12.5, color: muted),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: FlutterMap(
                          mapController: mapController,
                          options: MapOptions(
                            initialCenter: tempPin,
                            initialZoom: zoom,
                            onPositionChanged: (cam, _) => zoom = cam.zoom,
                            onTap: (_, point) =>
                                setModalState(() => tempPin = point),
                          ),
                          children: [
                            MapTiles.buildTileLayer(style: effectiveLayer),
                            MarkerLayer(
                              markers: [
                                Marker(
                                  point: tempPin,
                                  width: 44,
                                  height: 44,
                                  child: const Icon(
                                    Icons.location_on_rounded,
                                    size: 40,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${tempPin.latitude.toStringAsFixed(4)}° N, ${tempPin.longitude.toStringAsFixed(4)}° E',
                      style: TextStyle(fontSize: 12.5, color: muted),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: () => Navigator.of(sheetContext).pop(tempPin),
                      child: const Text('Use this pin'),
                    ),
                  ],
                ),
              ),
            );
            },
          ),
        );
      },
    );
    if (picked != null && mounted) {
      setState(() => _pinLocation = picked);
    }
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final hoursError = Validators.operatingHoursRange(_opensAt, _closesAt);
    if (hoursError != null) {
      setState(() => _validationError = hoursError);
      return;
    }
    if (_selectedCategoryIds.isEmpty) {
      setState(() => _validationError = AppMessages.selectAtLeastOneItemType);
      return;
    }

    setState(() => _validationError = null);

    final payload = CenterFormPayload(
      name: _nameController.text.trim(),
      organizationName: _orgNameController.text.trim(),
      address: _addressController.text.trim(),
      barangay: _barangayController.text.trim(),
      city: _cityController.text.trim(),
      latitude: _pinLocation.latitude,
      longitude: _pinLocation.longitude,
      contactNumber: _contactController.text.trim(),
      operatingDays: _operatingDays,
      opensAt: _toHhMm(_opensAt),
      closesAt: _toHhMm(_closesAt),
      categoryIds: _selectedCategoryIds.toList(),
    );

    final provider = context.read<AdminProvider>();
    final updated = await provider.updateListing(widget.center.id, payload);
    if (!mounted) return;
    if (updated != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Listing changes saved.')),
      );
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AdminProvider>();
    final authCategories = _tryCategories(context);
    final availableCategories = authCategories.isNotEmpty
        ? authCategories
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
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);
    final mint = AppColors.mintSurfaceOf(context);

    return Scaffold(
      backgroundColor: card,
      appBar: AppBar(
        backgroundColor: card,
        title: const Text('Edit listing'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.center.name,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: muted,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: mint,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.verified_outlined,
                        color: AppColors.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          widget.center.registrationStatus == 'approved' &&
                                  widget.center.isActive
                              ? 'Changes to this approved center appear on the donor map.'
                              : 'Changes to this listing will be saved immediately.',
                          style: TextStyle(
                            fontSize: 13,
                            color: heading,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                const _Label('Center name'),
                TextFormField(
                  controller: _nameController,
                  onChanged: (_) => provider.clearActionErrors(),
                  decoration: InputDecoration(
                    errorText: provider.fieldError('name'),
                  ),
                  validator: (v) =>
                      Validators.requiredField(v, label: 'Center name'),
                ),
                const SizedBox(height: 14),
                const _Label('Organization name'),
                TextFormField(
                  controller: _orgNameController,
                  onChanged: (_) => provider.clearActionErrors(),
                  decoration: InputDecoration(
                    errorText: provider.fieldError('organization_name'),
                  ),
                  validator: (v) =>
                      Validators.requiredField(v, label: 'Organization name'),
                ),
                const SizedBox(height: 14),
                const _Label('Street address'),
                TextFormField(
                  controller: _addressController,
                  onChanged: (_) => provider.clearActionErrors(),
                  decoration: InputDecoration(
                    errorText: provider.fieldError('address'),
                  ),
                  validator: (v) =>
                      Validators.requiredField(v, label: 'Street address'),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const _Label('Barangay'),
                          TextFormField(
                            controller: _barangayController,
                            onChanged: (_) => provider.clearActionErrors(),
                            decoration: InputDecoration(
                              errorText: provider.fieldError('barangay'),
                            ),
                            validator: (v) =>
                                Validators.requiredField(v, label: 'Barangay'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const _Label('City'),
                          TextFormField(
                            controller: _cityController,
                            onChanged: (_) => provider.clearActionErrors(),
                            decoration: InputDecoration(
                              errorText: provider.fieldError('city'),
                            ),
                            validator: (v) =>
                                Validators.requiredField(v, label: 'City'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const _Label('Contact number'),
                TextFormField(
                  controller: _contactController,
                  keyboardType: TextInputType.phone,
                  onChanged: (_) => provider.clearActionErrors(),
                  decoration: InputDecoration(
                    errorText: provider.fieldError('contact_number'),
                  ),
                  validator: Validators.phPhone,
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Expanded(child: _Label('Map pin coordinates')),
                    TextButton.icon(
                      onPressed:
                          _isLocatingAddress ? null : _locatePinFromAddress,
                      icon: _isLocatingAddress
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.my_location_rounded, size: 16),
                      label: const Text('Match address'),
                    ),
                    TextButton(
                      onPressed: _pickPinOnMap,
                      child: const Text('Adjust pin'),
                    ),
                  ],
                ),
                InkWell(
                  onTap: _pickPinOnMap,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.mintSurfaceOf(context),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.mintBorderOf(context),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.location_on_rounded,
                          color: AppColors.primary,
                          size: 24,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${_barangayController.text.trim()}, ${_cityController.text.trim()}',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: heading,
                                ),
                              ),
                              Text(
                                '${_pinLocation.latitude.toStringAsFixed(4)}° N, ${_pinLocation.longitude.toStringAsFixed(4)}° E',
                                style: TextStyle(fontSize: 12, color: muted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const _Label('Operating days'),
                DropdownButtonFormField<String>(
                  initialValue: _operatingDays,
                  items: _dayPresets
                      .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _operatingDays = v);
                  },
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const _Label('Opens at'),
                          InkWell(
                            onTap: () => _pickTime(isOpen: true),
                            child: InputDecorator(
                              decoration: const InputDecoration(
                                suffixIcon:
                                    Icon(Icons.access_time_rounded, size: 18),
                              ),
                              child: Text(_formatDisplayTime(_opensAt)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const _Label('Closes at'),
                          InkWell(
                            onTap: () => _pickTime(isOpen: false),
                            child: InputDecorator(
                              decoration: InputDecoration(
                                suffixIcon: const Icon(
                                  Icons.access_time_rounded,
                                  size: 18,
                                ),
                                errorText: provider.fieldError('closes_at'),
                              ),
                              child: Text(_formatDisplayTime(_closesAt)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const _Label('Accepted items'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: availableCategories.map((cat) {
                    final selected = _selectedCategoryIds.contains(cat.id);
                    return FilterChip(
                      selected: selected,
                      selectedColor: mint,
                      checkmarkColor: AppColors.primary,
                      label: Text(
                        cat.name,
                        style: TextStyle(
                          color: selected
                              ? AppColors.primary
                              : AppColors.textPrimaryOf(context),
                        ),
                      ),
                      onSelected: (isSelected) {
                        setState(() {
                          _validationError = null;
                          if (isSelected) {
                            _selectedCategoryIds.add(cat.id);
                          } else {
                            _selectedCategoryIds.remove(cat.id);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
                if (_validationError != null || provider.actionError != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.dangerSurfaceOf(context),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _validationError ?? provider.actionError!,
                      style: const TextStyle(
                        color: AppColors.danger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                ElevatedButton.icon(
                  onPressed: provider.isMutating ? null : _save,
                  icon: const Icon(Icons.check_rounded),
                  label: const Text('Save changes'),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<ItemCategory> _tryCategories(BuildContext context) {
    try {
      return context.watch<AuthProvider>().categories;
    } on ProviderNotFoundException {
      return const [];
    }
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.headingOf(context),
        ),
      ),
    );
  }
}
