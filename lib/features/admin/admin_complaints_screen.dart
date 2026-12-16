import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../models/billing_models.dart';
import '../../services/billing_service.dart';
import '../../widgets/modal_resource_host.dart';

class AdminComplaintsScreen extends StatefulWidget {
  const AdminComplaintsScreen({super.key});

  @override
  State<AdminComplaintsScreen> createState() => _AdminComplaintsScreenState();
}

class _AdminComplaintsScreenState extends State<AdminComplaintsScreen> {
  List<AdminComplaintModel> _items = const [];
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  BillingService? _tryService() {
    try {
      return BillingService(apiClient: context.read<ApiClient>());
    } on ProviderNotFoundException {
      return null;
    }
  }

  Future<void> _load() async {
    final service = _tryService();
    if (service == null) {
      setState(() => _isLoading = false);
      return;
    }
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final list = await service.fetchAdminComplaints();
      if (!mounted) return;
      setState(() {
        _items = list;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _resolve(AdminComplaintModel item) async {
    final service = _tryService();
    if (service == null) return;

    final note = await showDialog<String>(
      context: context,
      builder: (dlgCtx) => ModalResourceHost<TextEditingController>(
        create: TextEditingController.new,
        dispose: (c) => c.dispose(),
        builder: (_, noteController) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text('Resolve complaint'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Mark this complaint about ${item.centerName} as resolved?',
                style: const TextStyle(fontSize: 13.5),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: noteController,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: 'Optional resolution note (e.g., contacted organization)...',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dlgCtx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(dlgCtx).pop(noteController.text.trim()),
              child: const Text('Mark resolved'),
            ),
          ],
        ),
      ),
    );

    if (note == null || !mounted) return;

    try {
      await service.resolveComplaint(item.id, adminNote: note);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Complaint marked as resolved.')),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to resolve complaint: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bg = AppColors.backgroundOf(context);
    final card = AppColors.cardOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: card,
        title: const Text('Complaints & reports'),
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _load,
                child: _error != null
                    ? ListView(
                        padding: const EdgeInsets.all(24),
                        children: [
                          Text(_error!, style: const TextStyle(color: AppColors.danger)),
                        ],
                      )
                    : _items.isEmpty
                        ? ListView(
                            padding: const EdgeInsets.all(28),
                            children: [
                              const SizedBox(height: 40),
                              const Icon(
                                Icons.verified_user_outlined,
                                size: 44,
                                color: AppColors.primary,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'No donor complaints reported',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: heading,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'When a donor submits a complaint about a center, it will appear here for review.',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 13.5, color: muted),
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                            itemCount: _items.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 10),
                            itemBuilder: (ctx, i) {
                              final c = _items[i];
                              final dateStr = DateFormat('d MMM y · h:mm a')
                                  .format(c.createdAt.toLocal());
                              return Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              c.centerName,
                                              style: TextStyle(
                                                fontSize: 15.5,
                                                fontWeight: FontWeight.w800,
                                                color: heading,
                                              ),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 9,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: c.isResolved
                                                  ? AppColors.mintSurfaceOf(ctx)
                                                  : AppColors.dangerSurfaceOf(ctx),
                                              borderRadius: BorderRadius.circular(14),
                                            ),
                                            child: Text(
                                              c.isResolved ? 'Resolved' : 'Open',
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w800,
                                                color: c.isResolved
                                                    ? AppColors.primary
                                                    : AppColors.danger,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Reported by ${c.authorName} (${c.authorEmail}) · $dateStr',
                                        style: TextStyle(fontSize: 12, color: muted),
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        c.comment,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          color: heading,
                                          height: 1.4,
                                        ),
                                      ),
                                      if ((c.adminNote ?? '').isNotEmpty) ...[
                                        const SizedBox(height: 10),
                                        Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: AppColors.mintSurfaceOf(ctx),
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: Text(
                                            'Admin note: ${c.adminNote}',
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                              color: heading,
                                            ),
                                          ),
                                        ),
                                      ],
                                      if (!c.isResolved) ...[
                                        const SizedBox(height: 10),
                                        Align(
                                          alignment: Alignment.centerRight,
                                          child: FilledButton.icon(
                                            onPressed: () => _resolve(c),
                                            icon: const Icon(Icons.check_rounded, size: 16),
                                            label: const Text('Mark resolved'),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
              ),
      ),
    );
  }
}
