import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_messages.dart';
import '../../core/constants/item_guidelines.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/map_tiles.dart';
import '../../models/billing_models.dart';
import '../../models/center_model.dart';
import '../../providers/centers_provider.dart';
import '../../providers/chat_provider.dart';
import '../../providers/saved_centers_provider.dart';
import '../../services/billing_service.dart';
import '../../services/centers_service.dart';
import '../../services/device_launcher_service.dart';
import '../../widgets/courier_delivery_card.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/modal_resource_host.dart';
import '../../widgets/status_badge.dart';
import '../../widgets/user_avatar.dart';
import '../shared/chat_screen.dart';

class CenterDetailsScreen extends StatefulWidget {
  const CenterDetailsScreen({
    super.key,
    required this.initialCenter,
    this.centersServiceOverride,
    this.launcherServiceOverride,
    this.onToggleSave,
    this.onNavigateOnMap,
    this.tileLayerOverride,
  });

  final CenterModel initialCenter;
  final CentersService? centersServiceOverride;
  final DeviceLauncherService? launcherServiceOverride;
  final Future<void> Function(CenterModel center)? onToggleSave;
  final void Function(CenterModel center)? onNavigateOnMap;
  final Widget? tileLayerOverride;

  @override
  State<CenterDetailsScreen> createState() => _CenterDetailsScreenState();
}

class _CenterDetailsScreenState extends State<CenterDetailsScreen> {
  late CenterModel _center;
  bool _isRefreshing = false;
  bool _isOpeningChat = false;
  bool _showPhotoHero = true;
  final Set<String> _selectedBringItems = <String>{};
  List<CenterReviewModel> _reviews = const [];
  double _avgRating = 0.0;
  int _reviewCount = 0;
  bool _isLoadingReviews = false;

  DeviceLauncherService get _launcher =>
      widget.launcherServiceOverride ?? DeviceLauncherService();

  @override
  void initState() {
    super.initState();
    _center = widget.initialCenter;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshDetail();
      _loadReviews();
    });
  }

  BillingService? _tryReadBillingService(BuildContext context) {
    try {
      return BillingService(apiClient: context.read<ApiClient>());
    } on ProviderNotFoundException {
      return null;
    }
  }

  Future<void> _loadReviews() async {
    final billing = _tryReadBillingService(context);
    if (billing == null) return;
    setState(() => _isLoadingReviews = true);
    try {
      final res = await billing.fetchCenterReviews(_center.id);
      if (!mounted) return;
      setState(() {
        _reviews = res.items;
        _avgRating = res.averageRating;
        _reviewCount = res.reviewCount;
        _isLoadingReviews = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoadingReviews = false);
    }
  }

  Future<void> _openFeedbackDialog({required String kind}) async {
    final billing = _tryReadBillingService(context);
    if (billing == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to submit feedback.')),
      );
      return;
    }
    final isComplaint = kind == 'complaint';
    int rating = 5;
    bool submitting = false;
    String? errorMsg;

    await showDialog<void>(
      context: context,
      builder: (dlgCtx) {
        return ModalResourceHost<TextEditingController>(
          create: TextEditingController.new,
          dispose: (c) => c.dispose(),
          builder: (_, commentController) => StatefulBuilder(
            builder: (ctx, setDlgState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Text(
                isComplaint ? 'Report or submit complaint' : 'Write a review',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isComplaint
                          ? 'Report inaccurate info, closed hours, or issues with ${_center.name}. Admins will review your report.'
                          : 'Share your drop-off experience at ${_center.name}.',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textMutedOf(ctx),
                      ),
                    ),
                    if (!isComplaint) ...[
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(5, (i) {
                          final star = i + 1;
                          return IconButton(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            constraints: const BoxConstraints(),
                            icon: Icon(
                              star <= rating
                                  ? Icons.star_rounded
                                  : Icons.star_outline_rounded,
                              color: const Color(0xFFF59E0B),
                              size: 32,
                            ),
                            onPressed: () => setDlgState(() => rating = star),
                          );
                        }),
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextField(
                      controller: commentController,
                      maxLines: 3,
                      onChanged: (_) {
                        if (errorMsg != null) setDlgState(() => errorMsg = null);
                      },
                      decoration: InputDecoration(
                        hintText: isComplaint
                            ? 'Describe the issue or complaint...'
                            : 'e.g., Friendly volunteers and smooth drop-off!',
                        errorText: errorMsg,
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: submitting ? null : () => Navigator.of(dlgCtx).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  style: isComplaint
                      ? FilledButton.styleFrom(
                          backgroundColor: AppColors.danger,
                          foregroundColor: Colors.white,
                        )
                      : null,
                  onPressed: submitting
                      ? null
                      : () async {
                          final text = commentController.text.trim();
                          if (text.length < 4) {
                            setDlgState(() {
                              errorMsg = 'Please enter at least 4 characters.';
                            });
                            return;
                          }
                          setDlgState(() => submitting = true);
                          try {
                            await billing.submitCenterFeedback(
                              centerId: _center.id,
                              kind: kind,
                              rating: isComplaint ? null : rating,
                              comment: text,
                            );
                            if (dlgCtx.mounted) Navigator.of(dlgCtx).pop();
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isComplaint
                                        ? 'Complaint submitted to GivePoint Admin.'
                                        : 'Thank you for your review!',
                                  ),
                                ),
                              );
                              await _loadReviews();
                            }
                          } catch (e) {
                            setDlgState(() {
                              submitting = false;
                              errorMsg = e.toString();
                            });
                          }
                        },
                  child: submitting
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(isComplaint ? 'Submit report' : 'Post review'),
                ),
              ],
            );
            },
          ),
        );
      },
    );
  }

  Future<void> _refreshDetail() async {
    final service =
        widget.centersServiceOverride ?? _tryReadCentersService(context);
    if (service == null) return;

    setState(() => _isRefreshing = true);
    try {
      final centersProvider = _tryReadCentersProvider(context);
      final latest = await service.fetchCenterDetail(
        _center.id,
        lat: centersProvider?.currentLocation.latitude,
        lng: centersProvider?.currentLocation.longitude,
      );
      if (mounted) {
        setState(() => _center = latest);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 404 || e.statusCode == 410) {
        _tryReadCentersProvider(context)?.removeCenterLocally(_center.id);
        _tryReadSavedProvider(context)?.removeLocal(_center.id);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(AppMessages.centerNoLongerAvailable)),
        );
        Navigator.of(context).pop();
      }
    } catch (_) {
      // Keep showing cached detail if refresh fails transiently.
    } finally {
      if (mounted) {
        setState(() => _isRefreshing = false);
      }
    }
  }

  CentersService? _tryReadCentersService(BuildContext context) {
    try {
      return CentersService(apiClient: context.read<ApiClient>());
    } on ProviderNotFoundException {
      return null;
    }
  }

  CentersProvider? _tryReadCentersProvider(BuildContext context) {
    try {
      return context.read<CentersProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  SavedCentersProvider? _tryReadSavedProvider(BuildContext context) {
    try {
      return context.read<SavedCentersProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  Future<void> _handleSaveToggle(CenterModel current) async {
    HapticFeedback.lightImpact();
    if (widget.onToggleSave != null) {
      await widget.onToggleSave!(current);
      if (mounted) {
        setState(() {
          _center = current.copyWith(isSaved: !current.isSaved);
        });
      }
      return;
    }

    final savedProvider = _tryReadSavedProvider(context);
    if (savedProvider == null) return;
    final centersProvider = _tryReadCentersProvider(context);
    final result = await savedProvider.toggleSave(current);
    centersProvider?.updateSavedFlag(current.id, result.isSaved);
    if (mounted) {
      setState(() {
        _center = current.copyWith(isSaved: result.isSaved);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.message)),
      );
    }
  }

  Future<void> _handleDirections() async {
    final launched = await _launcher.openDirections(
      latitude: _center.latitude,
      longitude: _center.longitude,
      label: _center.name,
    );
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open maps application on this device.'),
        ),
      );
    }
  }

  Future<void> _handleCall() async {
    final launched = await _launcher.callPhone(_center.contactNumber);
    if (!launched && mounted) {
      await Clipboard.setData(ClipboardData(text: _center.contactNumber));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Phone number copied to clipboard.'),
        ),
      );
    }
  }

  Future<void> _handleCopyEmail(String email) async {
    await Clipboard.setData(ClipboardData(text: email));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text('Copied $email to clipboard.')),
      );
  }

  Future<void> _handleOpenChat(CenterModel displayCenter) async {
    ChatProvider? chatProvider;
    try {
      chatProvider = context.read<ChatProvider>();
    } on ProviderNotFoundException {
      chatProvider = null;
    }
    if (chatProvider == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Messaging is available when signed in.'),
        ),
      );
      return;
    }

    setState(() => _isOpeningChat = true);
    final conv = await chatProvider.startOrOpenConversation(
      centerId: displayCenter.id,
    );
    if (!mounted) return;
    setState(() => _isOpeningChat = false);

    if (conv == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            chatProvider.errorMessage ?? 'Unable to open chat right now.',
          ),
        ),
      );
      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ChatScreen(
          conversation: conv,
          initialSelectedItems: _selectedBringItems.toList(),
          availableCenterItems:
              displayCenter.categories.map((c) => c.name).toList(),
        ),
      ),
    );
    if (mounted) {
      chatProvider.loadConversations(silent: true);
    }
  }

  void _openItemGuidelinesSheet(CenterModel displayCenter) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardOf(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        final heading = AppColors.headingOf(sheetCtx);
        final muted = AppColors.textMutedOf(sheetCtx);
        final border = AppColors.borderOf(sheetCtx);
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(sheetCtx).size.height * 0.78,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: border,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Donation guidelines & needs',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: heading,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    displayCenter.name,
                    style: TextStyle(fontSize: 13, color: muted),
                  ),
                  const SizedBox(height: 14),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        if ((displayCenter.needsNote ?? '').isNotEmpty) ...[
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.warningSurfaceOf(sheetCtx),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.campaign_rounded,
                                  color: AppColors.warning,
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Center note',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                          color: heading,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        displayCenter.needsNote!,
                                        style: TextStyle(
                                          fontSize: 13,
                                          height: 1.4,
                                          color: heading,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                        ...displayCenter.categories.map((cat) {
                          final guide = ItemGuidelines.forName(cat.name);
                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.backgroundOf(sheetCtx),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        cat.name,
                                        style: TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w800,
                                          color: heading,
                                        ),
                                      ),
                                    ),
                                    if (cat.isUrgent)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.warningSurfaceOf(
                                            sheetCtx,
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(20),
                                        ),
                                        child: const Text(
                                          'Urgent need',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.warning,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  guide.acceptedExamples,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: heading,
                                    height: 1.35,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Tip: ${guide.tip}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: muted,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final centersProvider = _tryReadCentersProvider(context);
    final updatedFromProvider = centersProvider?.centers
        .where((c) => c.id == _center.id)
        .firstOrNull;
    final displayCenter = updatedFromProvider != null
        ? _center.copyWith(isSaved: updatedFromProvider.isSaved)
        : _center;

    final bg = AppColors.cardOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        title: const Text('Center details'),
        actions: [
          if (_isRefreshing)
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: SizedBox(
                  height: 190,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (displayCenter.coverPhotoUrl != null && _showPhotoHero)
                        Image.network(
                          displayCenter.coverPhotoUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            color: AppColors.mintSurfaceOf(context),
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.storefront_rounded,
                              size: 46,
                              color: AppColors.primary,
                            ),
                          ),
                        )
                      else
                        FlutterMap(
                          options: MapOptions(
                            initialCenter: LatLng(
                              displayCenter.latitude,
                              displayCenter.longitude,
                            ),
                            initialZoom: 15.5,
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
                                if (centersProvider != null)
                                  Marker(
                                    point: centersProvider.currentLocation,
                                    width: 18,
                                    height: 18,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF1A73E8),
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: Colors.white,
                                          width: 2.5,
                                        ),
                                      ),
                                    ),
                                  ),
                                Marker(
                                  point: LatLng(
                                    displayCenter.latitude,
                                    displayCenter.longitude,
                                  ),
                                  width: 44,
                                  height: 44,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      gradient: AppColors.primaryGradient,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 2.5,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.volunteer_activism_rounded,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      if (displayCenter.coverPhotoUrl != null)
                        Positioned(
                          top: 10,
                          right: 10,
                          child: Material(
                            color: Colors.black.withValues(alpha: 0.65),
                            borderRadius: BorderRadius.circular(20),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(
                                  () => _showPhotoHero = !_showPhotoHero,
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 6,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      _showPhotoHero
                                          ? Icons.map_outlined
                                          : Icons.photo_camera_outlined,
                                      size: 14,
                                      color: Colors.white,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      _showPhotoHero ? 'View map' : 'View photo',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  StatusBadge.fromStatus(
                    displayCenter.isOpenNow ? 'open_now' : 'closed',
                  ),
                  if (displayCenter.isVerifiedPartner)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.mintSurfaceOf(context),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.4),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.workspace_premium_rounded,
                            size: 13,
                            color: AppColors.primary,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Verified Partner',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (displayCenter.distanceKm != null)
                    Text(
                      '${displayCenter.distanceKm!.toStringAsFixed(1)} km away',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: muted,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                displayCenter.name,
                style: TextStyle(
                  fontSize: 26,
                  height: 1.15,
                  fontWeight: FontWeight.w800,
                  color: heading,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Operated by ${displayCenter.organizationName}',
                style: TextStyle(fontSize: 14, color: muted),
              ),
              const SizedBox(height: 18),
              _InfoRow(
                icon: Icons.location_on_outlined,
                primary: displayCenter.address,
                secondary:
                    'Brgy. ${displayCenter.barangay}, ${displayCenter.city}',
              ),
              const SizedBox(height: 12),
              _InfoRow(
                icon: Icons.access_time_rounded,
                primary: displayCenter.formattedHours,
                secondary: displayCenter.isOpenNow
                    ? 'Open right now for drop-offs'
                    : 'Currently closed',
              ),
              const SizedBox(height: 12),
              _InfoRow(
                icon: Icons.phone_outlined,
                primary: displayCenter.contactNumber,
                secondary: 'Tap to call or copy number',
                onTap: _handleCall,
              ),
              if ((displayCenter.contactEmail ?? displayCenter.owner?.email) !=
                  null) ...[
                const SizedBox(height: 12),
                _InfoRow(
                  icon: Icons.email_outlined,
                  primary: displayCenter.contactEmail ??
                      displayCenter.owner!.email,
                  secondary: 'Organization email · Tap to copy',
                  onTap: () => _handleCopyEmail(
                    displayCenter.contactEmail ?? displayCenter.owner!.email,
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'What you can bring',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: heading,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () => _openItemGuidelinesSheet(displayCenter),
                    icon: const Icon(Icons.info_outline_rounded, size: 16),
                    label: const Text(
                      'Guidelines',
                      style: TextStyle(fontSize: 12.5),
                    ),
                  ),
                ],
              ),
              if ((displayCenter.needsNote ?? '').isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.warningSurfaceOf(context),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.campaign_rounded,
                        size: 18,
                        color: AppColors.warning,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          displayCenter.needsNote!,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.35,
                            fontWeight: FontWeight.w600,
                            color: heading,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: displayCenter.categories.map((cat) {
                  final isSelected = _selectedBringItems.contains(cat.name);
                  return FilterChip(
                    selected: isSelected,
                    selectedColor: AppColors.primary.withValues(alpha: 0.18),
                    backgroundColor: cat.isUrgent
                        ? AppColors.warningSurfaceOf(context)
                        : AppColors.mintSurfaceOf(context),
                    checkmarkColor: AppColors.primary,
                    side: BorderSide(
                      color: isSelected
                          ? AppColors.primary
                          : (cat.isUrgent
                              ? AppColors.warning.withValues(alpha: 0.55)
                              : AppColors.mintBorderOf(context)),
                      width: isSelected ? 1.5 : 1,
                    ),
                    avatar: !isSelected && cat.isUrgent
                        ? const Icon(
                            Icons.local_fire_department_rounded,
                            size: 15,
                            color: AppColors.warning,
                          )
                        : null,
                    label: Text(
                      cat.isUrgent ? '${cat.name} · Urgent' : cat.name,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: isSelected ? AppColors.primary : heading,
                      ),
                    ),
                    onSelected: (checked) {
                      setState(() {
                        if (checked) {
                          _selectedBringItems.add(cat.name);
                        } else {
                          _selectedBringItems.remove(cat.name);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
              Text(
                _selectedBringItems.isEmpty
                    ? 'Tap items you plan to bring to include them in your message.'
                    : '${_selectedBringItems.length} ${_selectedBringItems.length == 1 ? 'item' : 'items'} selected for your donation message.',
                style: TextStyle(
                  fontSize: 12,
                  color: _selectedBringItems.isEmpty
                      ? muted
                      : AppColors.primary,
                  fontWeight: _selectedBringItems.isEmpty
                      ? FontWeight.w500
                      : FontWeight.w700,
                ),
              ),
              const SizedBox(height: 22),
              if (widget.onNavigateOnMap != null) ...[
                GradientButton(
                  onPressed: () {
                    widget.onNavigateOnMap!(displayCenter);
                    Navigator.of(context).pop();
                  },
                  icon: Icons.navigation_rounded,
                  label: 'Show live route on map',
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _handleDirections,
                  icon: const Icon(Icons.near_me_outlined),
                  label: const Text('Get directions'),
                ),
              ] else
                GradientButton(
                  onPressed: _handleDirections,
                  icon: Icons.near_me_outlined,
                  label: 'Get directions',
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _isOpeningChat
                          ? null
                          : () => _handleOpenChat(displayCenter),
                      icon: _isOpeningChat
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 18,
                            ),
                      label: Text(
                        _selectedBringItems.isEmpty
                            ? 'Message center'
                            : 'Message (${_selectedBringItems.length})',
                      ),
                    ),
                  ),
                  if (widget.onToggleSave != null ||
                      _tryReadSavedProvider(context) != null) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _handleSaveToggle(displayCenter),
                        icon: Icon(
                          displayCenter.isSaved
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 18,
                          color: AppColors.primary,
                        ),
                        label: Text(
                          displayCenter.isSaved
                              ? 'Remove saved'
                              : 'Save center',
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 18),
              CourierDeliveryCard(
                centerName: displayCenter.name,
                dropOffAddress: displayCenter.fullAddress,
              ),
              if (_tryReadBillingService(context) != null) ...[
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Reviews & feedback',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: heading,
                            ),
                          ),
                          Text(
                            _reviewCount > 0
                                ? '${_avgRating.toStringAsFixed(1)} ★ · $_reviewCount ${_reviewCount == 1 ? 'review' : 'reviews'}'
                                : 'No donor reviews yet',
                            style: TextStyle(fontSize: 12.5, color: muted),
                          ),
                        ],
                      ),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 32),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () => _openFeedbackDialog(kind: 'review'),
                      icon: const Icon(Icons.rate_review_outlined, size: 16),
                      label: const Text('Review', style: TextStyle(fontSize: 12.5)),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.danger,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(0, 32),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () => _openFeedbackDialog(kind: 'complaint'),
                      icon: const Icon(Icons.flag_outlined, size: 16),
                      label: const Text('Report', style: TextStyle(fontSize: 12.5)),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_isLoadingReviews)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                else if (_reviews.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.backgroundOf(context),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.borderOf(context)),
                    ),
                    child: Text(
                      'Be the first to leave a review or report an issue with this donation center.',
                      style: TextStyle(fontSize: 13, color: muted),
                    ),
                  )
                else
                  ..._reviews.take(6).map((rev) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.backgroundOf(context),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: rev.isComplaint
                              ? AppColors.danger.withValues(alpha: 0.35)
                              : AppColors.borderOf(context),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              UserAvatar(
                                name: rev.authorName,
                                avatarUrl: rev.authorAvatarUrl,
                                radius: 14,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  rev.authorName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: heading,
                                  ),
                                ),
                              ),
                              if (rev.isComplaint)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.dangerSurfaceOf(context),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    rev.status == 'resolved'
                                        ? 'Complaint · Resolved'
                                        : 'Your complaint',
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.danger,
                                    ),
                                  ),
                                )
                              else if (rev.rating != null)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: List.generate(
                                    rev.rating!,
                                    (_) => const Icon(
                                      Icons.star_rounded,
                                      size: 14,
                                      color: Color(0xFFF59E0B),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            rev.comment,
                            style: TextStyle(
                              fontSize: 13,
                              color: heading,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.primary,
    required this.secondary,
    this.onTap,
  });

  final IconData icon;
  final String primary;
  final String secondary;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 20, color: AppColors.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                primary,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimaryOf(context),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                secondary,
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.textMutedOf(context),
                ),
              ),
            ],
          ),
        ),
        if (onTap != null)
          Icon(
            Icons.chevron_right_rounded,
            size: 18,
            color: AppColors.textMutedOf(context),
          ),
      ],
    );
    if (onTap == null) return row;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: row,
      ),
    );
  }
}
