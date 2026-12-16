import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_messages.dart';
import '../../core/constants/ph_locations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/map_tiles.dart';
import '../../core/utils/validators.dart';
import '../../models/center_model.dart';
import '../../models/item_category.dart';
import '../../providers/auth_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../providers/org_centers_provider.dart';
import '../../services/location_service.dart';
import '../../services/org_service.dart';
import '../../widgets/modal_resource_host.dart';

class CenterFormScreen extends StatefulWidget {
  const CenterFormScreen({
    super.key,
    this.existingCenter,
    this.tileLayerOverride,
    this.proofPickerOverride,
  });

  final CenterModel? existingCenter;
  final Widget? tileLayerOverride;
  final Future<ProofUploadFile?> Function()? proofPickerOverride;

  @override
  State<CenterFormScreen> createState() => _CenterFormScreenState();
}

class _CenterFormScreenState extends State<CenterFormScreen> {
  final _step1FormKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _orgNameController;
  late final TextEditingController _addressController;
  late final TextEditingController _barangayController;
  late final TextEditingController _cityController;
  late final TextEditingController _contactController;
  late final TextEditingController _needsNoteController;

  late LatLng _pinLocation;
  late bool _hasManuallyPinned;
  bool _isLocatingAddress = false;
  final LocationService _locationService = LocationService();
  late String _operatingDays;
  late TimeOfDay _opensAt;
  late TimeOfDay _closesAt;
  late Set<int> _selectedCategoryIds;
  late Set<int> _urgentCategoryIds;

  ProofUploadFile? _selectedProof;
  ProofUploadFile? _selectedCoverPhoto;
  bool _removeExistingCoverPhoto = false;
  String? _step2ValidationError;
  int _step = 0;

  bool get _isEditing => widget.existingCenter != null;

  static const List<String> _dayPresets = [
    'Monday-Saturday',
    'Monday-Friday',
    'Monday-Sunday',
    'Weekends',
  ];

  @override
  void initState() {
    super.initState();
    final existing = widget.existingCenter;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _orgNameController =
        TextEditingController(text: existing?.organizationName ?? '');
    _addressController = TextEditingController(text: existing?.address ?? '');
    _barangayController = TextEditingController(text: existing?.barangay ?? '');
    _cityController =
        TextEditingController(text: existing?.city ?? PhLocations.defaultAreaLabel);
    _contactController =
        TextEditingController(text: existing?.contactNumber ?? '');
    _needsNoteController =
        TextEditingController(text: existing?.needsNote ?? '');

    _pinLocation = existing != null
        ? LatLng(existing.latitude, existing.longitude)
        : PhLocations.defaultCenter;
    _hasManuallyPinned = existing != null;
    _operatingDays = existing?.operatingDays ?? 'Monday-Saturday';
    if (!_dayPresets.contains(_operatingDays)) {
      _operatingDays = 'Monday-Saturday';
    }
    _opensAt = _parseTime(existing?.opensAt ?? '09:00');
    _closesAt = _parseTime(existing?.closesAt ?? '17:00');
    _selectedCategoryIds =
        existing?.categories.map((c) => c.id).toSet() ?? <int>{};
    _urgentCategoryIds = existing?.categories
            .where((c) => c.isUrgent)
            .map((c) => c.id)
            .toSet() ??
        <int>{};

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = context.read<AuthProvider>();
      if (auth.categories.isEmpty) {
        auth.loadCategories();
      }
      context.read<OrgCentersProvider>().clearErrors();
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
    _needsNoteController.dispose();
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

  Future<void> _pickPinOnMap() async {
    final locationService = LocationService();
    final picked = await showModalBottomSheet<LatLng>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardOf(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        var tempPin = _pinLocation;
        var zoom = 14.5;
        var locating = false;
        MapLayerStyle? layerOverride;
        final heading = AppColors.headingOf(sheetContext);
        final muted = AppColors.textMutedOf(sheetContext);
        final card = AppColors.cardOf(sheetContext);
        final border = AppColors.borderOf(sheetContext);
        return ModalResourceHost<MapController>(
          create: MapController.new,
          dispose: (c) => c.dispose(),
          builder: (_, mapController) => StatefulBuilder(
            builder: (modalCtx, setModalState) {
            final effectiveLayer = layerOverride ??
                (AppColors.isDark(modalCtx)
                    ? MapLayerStyle.dark
                    : MapLayerStyle.street);

            Future<void> locateMe() async {
              setModalState(() => locating = true);
              try {
                final detected = await locationService.detectCurrentLocation();
                setModalState(() {
                  tempPin = detected.coordinates;
                  zoom = 16.0;
                  locating = false;
                });
                try {
                  mapController.move(tempPin, zoom);
                } catch (_) {}
              } catch (_) {
                setModalState(() => locating = false);
              }
            }

            return SizedBox(
              height: MediaQuery.of(modalCtx).size.height * 0.78,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Adjust center location',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: heading,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Tap on the map or use live GPS to set your exact drop-off pin.',
                                style: TextStyle(fontSize: 12.5, color: muted),
                              ),
                            ],
                          ),
                        ),
                        TextButton.icon(
                          onPressed: locating ? null : locateMe,
                          icon: locating
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.my_location_rounded, size: 17),
                          label: const Text('GPS'),
                        ),
                        IconButton(
                          tooltip: 'Close',
                          icon: Icon(Icons.close_rounded, color: muted),
                          onPressed: () => Navigator.of(sheetContext).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Stack(
                          children: [
                            FlutterMap(
                              mapController: mapController,
                              options: MapOptions(
                                initialCenter: tempPin,
                                initialZoom: zoom,
                                minZoom: 10.0,
                                maxZoom: 18.5,
                                onPositionChanged: (camera, _) {
                                  zoom = camera.zoom;
                                },
                                onTap: (_, point) {
                                  setModalState(() => tempPin = point);
                                },
                              ),
                              children: [
                                MapTiles.buildTileLayer(
                                  style: effectiveLayer,
                                  override: widget.tileLayerOverride,
                                ),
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
                            Positioned(
                              top: 10,
                              right: 10,
                              child: Column(
                                children: [
                                  Material(
                                    color: card,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      side: BorderSide(color: border),
                                    ),
                                    child: IconButton(
                                      tooltip: 'Switch map layer',
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(
                                        Icons.layers_outlined,
                                        size: 19,
                                      ),
                                      onPressed: () {
                                        setModalState(() {
                                          layerOverride = MapTiles.nextStyle(
                                            effectiveLayer,
                                          );
                                        });
                                      },
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Material(
                                    color: card,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      side: BorderSide(color: border),
                                    ),
                                    child: IconButton(
                                      tooltip: 'Zoom in',
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(Icons.add_rounded, size: 19),
                                      onPressed: () {
                                        zoom = (zoom + 1).clamp(10.0, 18.5);
                                        try {
                                          mapController.move(
                                            mapController.camera.center,
                                            zoom,
                                          );
                                        } catch (_) {}
                                      },
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Material(
                                    color: card,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      side: BorderSide(color: border),
                                    ),
                                    child: IconButton(
                                      tooltip: 'Zoom out',
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(
                                        Icons.remove_rounded,
                                        size: 19,
                                      ),
                                      onPressed: () {
                                        zoom = (zoom - 1).clamp(10.0, 18.5);
                                        try {
                                          mapController.move(
                                            mapController.camera.center,
                                            zoom,
                                          );
                                        } catch (_) {}
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${tempPin.latitude.toStringAsFixed(4)}° N, ${tempPin.longitude.toStringAsFixed(4)}° E · ${MapTiles.labelFor(effectiveLayer)}',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: muted,
                      ),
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
      setState(() {
        _pinLocation = picked;
        _hasManuallyPinned = true;
      });
    }
  }

  void _syncPinFromBarangayPreset() {
    if (_hasManuallyPinned) return;
    final barangay = _barangayController.text.trim();
    final address = _addressController.text.trim();
    final city = _cityController.text.trim();
    final match = PhLocations.matchPreset(
          '$barangay, $city',
          allowGenericCityFallback: false,
        ) ??
        PhLocations.matchPreset(
          '$address $barangay',
          allowGenericCityFallback: false,
        );
    if (match != null) {
      _pinLocation = match.coordinates;
    }
  }

  Future<void> _locatePinFromAddress({bool showFeedback = true}) async {
    final address = _addressController.text.trim();
    final barangay = _barangayController.text.trim();
    final city = _cityController.text.trim();
    if (address.isEmpty && barangay.isEmpty) return;

    setState(() => _isLocatingAddress = true);
    final coords = await _locationService.geocodeAddress(
      address: address,
      barangay: barangay,
      city: city,
    );
    if (!mounted) return;
    setState(() {
      _isLocatingAddress = false;
      if (coords != null) {
        _pinLocation = coords;
      }
    });
    if (showFeedback) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              coords != null
                  ? 'Map pin updated to match your address.'
                  : 'Could not pinpoint exact street — tap Adjust pin to place manually.',
            ),
          ),
        );
    }
  }

  Future<void> _pickProofFile() async {
    if (widget.proofPickerOverride != null) {
      final picked = await widget.proofPickerOverride!();
      if (picked != null && mounted) {
        setState(() {
          _selectedProof = picked;
          _step2ValidationError = null;
        });
      }
      return;
    }

    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
      );

      if (file == null) return;
      final ext = (file.extension ??
              (file.name.contains('.') ? file.name.split('.').last : ''))
          .toLowerCase();
      if (!['pdf', 'jpg', 'jpeg', 'png'].contains(ext)) {
        if (!mounted) return;
        setState(() {
          _step2ValidationError = 'Proof must be a PDF, JPG, or PNG file.';
        });
        return;
      }
      final bytes = await file.readAsBytes();
      final sizeBytes = bytes.length;
      if (sizeBytes > 5 * 1024 * 1024) {
        if (!mounted) return;
        setState(() {
          _step2ValidationError = 'Proof file must be 5 MB or smaller.';
        });
        return;
      }

      if (!mounted) return;
      setState(() {
        _selectedProof = ProofUploadFile(
          name: file.name,
          sizeBytes: sizeBytes,
          path: file.path,
          bytes: bytes,
        );
        _step2ValidationError = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _step2ValidationError =
            'Unable to read the selected file. Please choose a PDF, JPG, or PNG up to 5 MB.';
      });
    }
  }

  Future<void> _pickCoverPhoto() async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'],
      );
      if (file == null) return;
      final ext = (file.extension ??
              (file.name.contains('.') ? file.name.split('.').last : ''))
          .toLowerCase();
      if (!['jpg', 'jpeg', 'png', 'webp'].contains(ext)) {
        if (!mounted) return;
        setState(() {
          _step2ValidationError =
              'Center cover photo must be a JPG, PNG, or WEBP image.';
        });
        return;
      }
      final bytes = await file.readAsBytes();
      if (bytes.length > 5 * 1024 * 1024) {
        if (!mounted) return;
        setState(() {
          _step2ValidationError =
              'Center cover photo must be 5 MB or smaller.';
        });
        return;
      }
      if (!mounted) return;
      setState(() {
        _selectedCoverPhoto = ProofUploadFile(
          name: file.name,
          sizeBytes: bytes.length,
          path: file.path,
          bytes: bytes,
        );
        _removeExistingCoverPhoto = false;
        _step2ValidationError = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _step2ValidationError =
            'Unable to read the selected cover photo. Try another JPG or PNG.';
      });
    }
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
      _step2ValidationError = null;
    });
  }

  Future<void> _continueToStep2() async {
    if (!(_step1FormKey.currentState?.validate() ?? false)) {
      return;
    }
    if (!_hasManuallyPinned) {
      _syncPinFromBarangayPreset();
      await _locatePinFromAddress(showFeedback: false);
    }
    if (mounted) {
      setState(() => _step = 1);
    }
  }

  Future<void> _submit() async {
    if (_isEditing && !(_step1FormKey.currentState?.validate() ?? false)) {
      return;
    }

    final hoursError = Validators.operatingHoursRange(_opensAt, _closesAt);
    if (hoursError != null) {
      setState(() => _step2ValidationError = hoursError);
      return;
    }
    if (_selectedCategoryIds.isEmpty) {
      setState(() {
        _step2ValidationError = AppMessages.selectAtLeastOneItemType;
      });
      return;
    }
    if (!_isEditing && _selectedProof == null) {
      setState(() {
        _step2ValidationError =
            'Please upload a proof of legitimacy (PDF, JPG, or PNG).';
      });
      return;
    }

    setState(() => _step2ValidationError = null);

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
      urgentCategoryIds: _urgentCategoryIds
          .where(_selectedCategoryIds.contains)
          .toList(),
      needsNote: _needsNoteController.text.trim(),
      proofFile: _selectedProof,
      coverPhotoFile: _selectedCoverPhoto,
      removeCoverPhoto: _removeExistingCoverPhoto,
    );

    final provider = context.read<OrgCentersProvider>();
    final result = _isEditing
        ? await provider.updateCenter(widget.existingCenter!.id, payload)
        : await provider.submitCenter(payload);

    if (!mounted) return;
    if (result != null) {
      if (!_isEditing) {
        try {
          context.read<NotificationsProvider>().loadNotifications();
        } on ProviderNotFoundException {
          // NotificationsProvider may not be mounted in standalone widget tests.
        }
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEditing
                ? (widget.existingCenter!.registrationStatus == 'rejected'
                    ? 'Center updated and resubmitted for review.'
                    : 'Center information updated.')
                : 'Center submitted for review.',
          ),
        ),
      );
      Navigator.of(context).pop(result);
    } else if (!_isEditing) {
      const step1Fields = [
        'name',
        'organization_name',
        'address',
        'barangay',
        'city',
        'contact_number',
      ];
      if (step1Fields.any((f) => provider.fieldError(f) != null)) {
        setState(() => _step = 0);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<OrgCentersProvider>();
    final authCategories = context.watch<AuthProvider>().categories;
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

    final showStep1 = _isEditing || _step == 0;
    final showStep2 = _isEditing || _step == 1;
    final card = AppColors.cardOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);
    final mint = AppColors.mintSurfaceOf(context);

    return Scaffold(
      backgroundColor: card,
      appBar: AppBar(
        backgroundColor: card,
        leading: IconButton(
          icon: const Icon(Icons.chevron_left_rounded, size: 28),
          onPressed: () {
            if (!_isEditing && _step == 1) {
              setState(() => _step = 0);
            } else {
              Navigator.of(context).pop();
            }
          },
        ),
        title: Text(
          _isEditing
              ? 'Update center'
              : (_step == 0 ? 'Register a center' : 'Items & documents'),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!_isEditing) ...[
                Text(
                  _step == 0
                      ? 'Help donors find your organization.'
                      : _nameController.text.trim(),
                  style: TextStyle(
                    fontSize: 13.5,
                    color: muted,
                  ),
                ),
                const SizedBox(height: 14),
                _StepIndicator(step: _step),
                const SizedBox(height: 20),
              ] else ...[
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
                          "Keep your center's details accurate so donors know when and where to give.",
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
              ],
              if (showStep1) _buildStep1(provider),
              if (_isEditing) const SizedBox(height: 20),
              if (showStep2) _buildStep2(provider, availableCategories),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStep1(OrgCentersProvider provider) {
    return Form(
      key: _step1FormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _FieldLabel('Center name'),
          TextFormField(
            controller: _nameController,
            onChanged: (_) => provider.clearErrors(),
            decoration: InputDecoration(
              hintText: 'Barangay Talomo Drop-off Hub',
              errorText: provider.fieldError('name'),
            ),
            validator: (v) =>
                Validators.requiredField(v, label: 'Center name'),
          ),
          const SizedBox(height: 14),
          _FieldLabel('Organization name'),
          TextFormField(
            controller: _orgNameController,
            onChanged: (_) => provider.clearErrors(),
            decoration: InputDecoration(
              hintText: 'Davao Bayanihan Collective',
              errorText: provider.fieldError('organization_name'),
            ),
            validator: (v) =>
                Validators.requiredField(v, label: 'Organization name'),
          ),
          const SizedBox(height: 14),
          _FieldLabel('Street address'),
          TextFormField(
            controller: _addressController,
            onChanged: (_) {
              provider.clearErrors();
              setState(_syncPinFromBarangayPreset);
            },
            decoration: InputDecoration(
              hintText: 'McArthur Highway, Purok 4',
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
                    _FieldLabel('Barangay'),
                    TextFormField(
                      controller: _barangayController,
                      onChanged: (_) {
                        provider.clearErrors();
                        setState(_syncPinFromBarangayPreset);
                      },
                      decoration: InputDecoration(
                        hintText: 'Talomo',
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
                    _FieldLabel('City'),
                    TextFormField(
                      controller: _cityController,
                      onChanged: (_) {
                        provider.clearErrors();
                        setState(_syncPinFromBarangayPreset);
                      },
                      decoration: InputDecoration(
                        hintText: 'Davao City',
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
          _FieldLabel('Contact number'),
          TextFormField(
            controller: _contactController,
            keyboardType: TextInputType.phone,
            onChanged: (_) => provider.clearErrors(),
            decoration: InputDecoration(
              hintText: '0917 555 0186',
              errorText: provider.fieldError('contact_number'),
            ),
            validator: Validators.phPhone,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _FieldLabel('Center location')),
              TextButton.icon(
                onPressed: _isLocatingAddress
                    ? null
                    : () => _locatePinFromAddress(showFeedback: true),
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
                border: Border.all(color: AppColors.mintBorderOf(context)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.location_on_rounded,
                    color: AppColors.primary,
                    size: 26,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _barangayController.text.trim().isNotEmpty
                              ? '${_barangayController.text.trim()}, ${_cityController.text.trim()}'
                              : 'Drop-off coordinates',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.headingOf(context),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${_pinLocation.latitude.toStringAsFixed(4)}° N, ${_pinLocation.longitude.toStringAsFixed(4)}° E',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textMutedOf(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (!_isEditing) ...[
            const SizedBox(height: 22),
            ElevatedButton(
              onPressed: _continueToStep2,
              child: const Text('Continue to items & proof'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStep2(
    OrgCentersProvider provider,
    List<ItemCategory> availableCategories,
  ) {
    final proofDisplayName = _selectedProof?.name ??
        widget.existingCenter?.proofFileName;
    final proofSubtext = _selectedProof != null
        ? '${(_selectedProof!.sizeBytes / (1024 * 1024)).toStringAsFixed(2)} MB · Ready to upload'
        : 'Current proof on file';

    final heading = AppColors.headingOf(context);
    final textPrimary = AppColors.textPrimaryOf(context);
    final muted = AppColors.textMutedOf(context);
    final mint = AppColors.mintSurfaceOf(context);
    final border = AppColors.borderOf(context);
    final bg = AppColors.backgroundOf(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'When can donors visit?',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: heading,
          ),
        ),
        const SizedBox(height: 12),
        _FieldLabel('Operating days'),
        DropdownButtonFormField<String>(
          initialValue: _operatingDays,
          items: _dayPresets
              .map(
                (day) => DropdownMenuItem(value: day, child: Text(day)),
              )
              .toList(),
          onChanged: (value) {
            if (value != null) setState(() => _operatingDays = value);
          },
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _FieldLabel('Opens at'),
                  InkWell(
                    onTap: () => _pickTime(isOpen: true),
                    borderRadius: BorderRadius.circular(12),
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        suffixIcon: Icon(Icons.access_time_rounded, size: 18),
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
                  _FieldLabel('Closes at'),
                  InkWell(
                    onTap: () => _pickTime(isOpen: false),
                    borderRadius: BorderRadius.circular(12),
                    child: InputDecorator(
                      decoration: InputDecoration(
                        suffixIcon:
                            const Icon(Icons.access_time_rounded, size: 18),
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
        const SizedBox(height: 20),
        Text(
          'What do you accept?',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: heading,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: availableCategories.map((cat) {
            final selected = _selectedCategoryIds.contains(cat.id);
            return FilterChip(
              selected: selected,
              selectedColor: mint,
              checkmarkColor: AppColors.primary,
              side: BorderSide(
                color: selected ? AppColors.primary : border,
              ),
              label: Text(
                cat.name,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: selected ? AppColors.primary : textPrimary,
                ),
              ),
              onSelected: (isSelected) {
                setState(() {
                  _step2ValidationError = null;
                  if (isSelected) {
                    _selectedCategoryIds.add(cat.id);
                  } else {
                    _selectedCategoryIds.remove(cat.id);
                    _urgentCategoryIds.remove(cat.id);
                  }
                });
              },
            );
          }).toList(),
        ),
        if (_selectedCategoryIds.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            'Urgently needed right now (optional)',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: heading,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Highlight priority supplies so donors know what helps most.',
            style: TextStyle(fontSize: 12, color: muted),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: availableCategories
                .where((c) => _selectedCategoryIds.contains(c.id))
                .map((cat) {
              final isUrgent = _urgentCategoryIds.contains(cat.id);
              return FilterChip(
                selected: isUrgent,
                selectedColor: AppColors.warningSurfaceOf(context),
                checkmarkColor: AppColors.warning,
                side: BorderSide(
                  color: isUrgent ? AppColors.warning : border,
                ),
                avatar: !isUrgent
                    ? Icon(
                        Icons.local_fire_department_outlined,
                        size: 16,
                        color: muted,
                      )
                    : null,
                label: Text(
                  cat.name,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: isUrgent ? AppColors.warning : textPrimary,
                  ),
                ),
                onSelected: (checked) {
                  setState(() {
                    if (checked) {
                      _urgentCategoryIds.add(cat.id);
                    } else {
                      _urgentCategoryIds.remove(cat.id);
                    }
                  });
                },
              );
            }).toList(),
          ),
        ],
        const SizedBox(height: 16),
        _FieldLabel('Current donation needs note (optional)'),
        TextFormField(
          controller: _needsNoteController,
          maxLines: 2,
          maxLength: 300,
          decoration: const InputDecoration(
            hintText:
                'e.g., Urgently need sealed canned goods, clean blankets, or dry dog food.',
            counterText: '',
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Proof of legitimacy',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: heading,
          ),
        ),
        const SizedBox(height: 10),
        InkWell(
          onTap: _pickProofFile,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: border),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.description_outlined,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        proofDisplayName ?? 'Upload SEC, DTI, or Barangay permit',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        proofDisplayName != null
                            ? proofSubtext
                            : 'PDF, JPG or PNG · Up to 5 MB',
                        style: TextStyle(
                          fontSize: 12,
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (proofDisplayName != null)
                  TextButton(
                    onPressed: _pickProofFile,
                    child: const Text('Replace'),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Builder(
          builder: (context) {
            final existingUrl = _removeExistingCoverPhoto
                ? null
                : widget.existingCenter?.coverPhotoUrl;
            final hasNewBytes = _selectedCoverPhoto?.bytes != null;
            final hasAnyPhoto = hasNewBytes || existingUrl != null;

            return Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (hasAnyPhoto) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        height: 136,
                        width: double.infinity,
                        child: hasNewBytes
                            ? Image.memory(
                                _selectedCoverPhoto!.bytes!,
                                fit: BoxFit.cover,
                              )
                            : Image.network(
                                existingUrl!,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => Container(
                                  color: mint,
                                  alignment: Alignment.center,
                                  child: Icon(
                                    Icons.broken_image_outlined,
                                    color: muted,
                                  ),
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Row(
                    children: [
                      const Icon(
                        Icons.add_a_photo_outlined,
                        color: AppColors.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Center cover photo (optional)',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: textPrimary,
                              ),
                            ),
                            Text(
                              _selectedCoverPhoto != null
                                  ? _selectedCoverPhoto!.name
                                  : (existingUrl != null
                                      ? 'Storefront cover photo attached'
                                      : 'JPG, PNG or WEBP · Max 5 MB'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: muted),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: _pickCoverPhoto,
                        child: Text(hasAnyPhoto ? 'Change' : 'Add photo'),
                      ),
                      if (hasAnyPhoto)
                        IconButton(
                          tooltip: 'Remove photo',
                          visualDensity: VisualDensity.compact,
                          onPressed: () {
                            setState(() {
                              _selectedCoverPhoto = null;
                              _removeExistingCoverPhoto = true;
                            });
                          },
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 19,
                            color: AppColors.danger,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
        if (!_isEditing) ...[
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: mint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'Your center stays hidden until an administrator approves the registration.',
              style: TextStyle(fontSize: 13, color: heading),
            ),
          ),
        ],
        if (_step2ValidationError != null || provider.submitError != null) ...[
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.dangerSurfaceOf(context),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              _step2ValidationError ?? provider.submitError!,
              style: const TextStyle(
                color: AppColors.danger,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
        const SizedBox(height: 22),
        ElevatedButton.icon(
          onPressed: provider.isSubmitting ? null : _submit,
          icon: provider.isSubmitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.check_rounded),
          label: Text(
            _isEditing
                ? (widget.existingCenter!.registrationStatus == 'rejected'
                    ? 'Save & resubmit'
                    : 'Save changes')
                : 'Submit for review',
          ),
        ),
        if (_isEditing) ...[
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
        ],
      ],
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);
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

class _StepIndicator extends StatelessWidget {
  const _StepIndicator({required this.step});
  final int step;

  @override
  Widget build(BuildContext context) {
    final border = AppColors.borderOf(context);
    final muted = AppColors.textMutedOf(context);
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Container(
                height: 3,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                height: 3,
                decoration: BoxDecoration(
                  color: step >= 1 ? AppColors.primary : border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '01 Center information',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: step == 0 ? FontWeight.w700 : FontWeight.w500,
                color: step == 0 ? AppColors.primary : muted,
              ),
            ),
            Text(
              '02 Items & documents',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: step == 1 ? FontWeight.w700 : FontWeight.w500,
                color: step == 1 ? AppColors.primary : muted,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
