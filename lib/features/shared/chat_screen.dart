import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/theme/app_theme.dart';
import '../../models/chat_models.dart';
import '../../models/user.dart';
import '../../providers/auth_provider.dart';
import '../../providers/chat_provider.dart';
import '../../services/local_notification_service.dart';
import '../../widgets/courier_delivery_card.dart';
import '../../widgets/donor_impact_card.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/modal_resource_host.dart';
import '../../widgets/qr_handover_badge.dart';
import '../../widgets/support_givepoint_sheet.dart';
import '../../widgets/user_avatar.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.conversation,
    this.initialSelectedItems = const [],
    this.availableCenterItems = const [],
  });

  final ChatConversation conversation;
  final List<String> initialSelectedItems;
  final List<String> availableCenterItems;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  late ChatConversation _conversation;
  List<ChatMessage> _messages = const [];
  List<String> _stagedItems = const [];
  Uint8List? _stagedAttachmentBytes;
  String? _stagedAttachmentName;
  bool _stagedAttachmentIsImage = false;
  bool _isLoading = true;
  bool _isSending = false;
  int? _updatingOfferId;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _conversation = widget.conversation;
    _stagedItems = List<String>.from(widget.initialSelectedItems);
    LocalNotificationService().clearConversation(_conversation.id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadMessages(initial: true);
      _pollTimer = Timer.periodic(
        const Duration(seconds: 5),
        (_) => _loadMessages(initial: false),
      );
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadMessages({required bool initial}) async {
    if (!mounted) return;
    if (initial) {
      setState(() => _isLoading = true);
    }
    final chat = context.read<ChatProvider>();
    final result = await chat.fetchMessages(_conversation.id);
    if (!mounted) return;
    if (result != null) {
      final hadMore = result.messages.length > _messages.length;
      setState(() {
        _conversation = result.conversation;
        _messages = result.messages;
        _isLoading = false;
      });
      if (initial || hadMore) {
        _scrollToBottom();
      }
    } else if (initial) {
      setState(() => _isLoading = false);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 80,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _pickAttachment() async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.length > 5 * 1024 * 1024) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Attachment must be 5 MB or smaller.')),
        );
        return;
      }
      final ext = (file.extension ??
              (file.name.contains('.') ? file.name.split('.').last : ''))
          .toLowerCase();
      if (!mounted) return;
      setState(() {
        _stagedAttachmentBytes = bytes;
        _stagedAttachmentName = file.name;
        _stagedAttachmentIsImage =
            const ['jpg', 'jpeg', 'png', 'webp'].contains(ext);
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to attach file. Choose a JPG, PNG, WEBP, or PDF.'),
        ),
      );
    }
  }

  Future<void> _sendTextMessage() async {
    final text = _inputController.text.trim();
    final attBytes = _stagedAttachmentBytes;
    final attName = _stagedAttachmentName;
    if ((text.isEmpty && attBytes == null) || _isSending) return;

    setState(() {
      _isSending = true;
      _stagedAttachmentBytes = null;
      _stagedAttachmentName = null;
      _stagedAttachmentIsImage = false;
    });
    _inputController.clear();

    final msg = await context.read<ChatProvider>().sendMessage(
          conversationId: _conversation.id,
          body: text,
          attachmentBytes: attBytes,
          attachmentFileName: attName,
          conversationFallback: _conversation,
        );
    if (!mounted) return;
    setState(() {
      _isSending = false;
      if (msg != null) {
        _messages = [..._messages, msg];
      }
    });
    if (msg != null) {
      HapticFeedback.lightImpact();
      _scrollToBottom();
    } else {
      _inputController.text = text;
      if (attBytes != null) {
        setState(() {
          _stagedAttachmentBytes = attBytes;
          _stagedAttachmentName = attName;
        });
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not send message. Please try again.')),
      );
    }
  }

  Future<void> _openDonationOfferSheet({List<String>? preselected}) async {
    final allOptions = <String>{
      ...widget.availableCenterItems,
      ...?preselected,
      ..._stagedItems,
    };
    if (allOptions.isEmpty) {
      allOptions.addAll(const [
        'Clothes',
        'Food',
        'Books',
        'School supplies',
        'Household items',
        'Medical supplies',
        'Pet food & supplies',
        'Other',
      ]);
    }

    final selected = <String>{...(preselected ?? _stagedItems)};
    if (selected.isEmpty && allOptions.isNotEmpty) {
      selected.add(allOptions.first);
    }

    const quickSchedules = [
      'Today afternoon',
      'Tomorrow morning',
      'Tomorrow afternoon',
      'This weekend',
    ];

    final payload = await showModalBottomSheet<Map<String, dynamic>>(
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
        return ModalResourceHost<List<TextEditingController>>(
          create: () => [TextEditingController(), TextEditingController()],
          dispose: (ctrls) {
            for (final c in ctrls) {
              c.dispose();
            }
          },
          builder: (_, ctrls) {
            final scheduleController = ctrls[0];
            final noteController = ctrls[1];
            return StatefulBuilder(
              builder: (modalCtx, setModalState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                MediaQuery.of(modalCtx).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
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
                      'Send donation offer',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: heading,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Let ${_conversation.centerName} know what you plan to drop off so they can confirm.',
                      style: TextStyle(fontSize: 13, color: muted),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Items to donate',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: heading,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: allOptions.map((item) {
                        final isChosen = selected.contains(item);
                        return FilterChip(
                          selected: isChosen,
                          selectedColor: AppColors.mintSurfaceOf(modalCtx),
                          checkmarkColor: AppColors.primary,
                          label: Text(
                            item,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: isChosen ? AppColors.primary : heading,
                            ),
                          ),
                          onSelected: (v) {
                            setModalState(() {
                              if (v) {
                                selected.add(item);
                              } else {
                                selected.remove(item);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Preferred drop-off time (optional)',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: heading,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: quickSchedules.map((preset) {
                        return ActionChip(
                          label: Text(preset, style: const TextStyle(fontSize: 12)),
                          onPressed: () {
                            setModalState(() => scheduleController.text = preset);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: scheduleController,
                      decoration: const InputDecoration(
                        hintText: 'e.g., Saturday around 2:00 PM',
                        prefixIcon: Icon(Icons.event_outlined, size: 18),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Note / quantity (optional)',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: heading,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: noteController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        hintText: 'e.g., 2 boxes of folded clothes and 10 canned goods',
                      ),
                    ),
                    const SizedBox(height: 18),
                    GradientButton(
                      label: 'Send donation offer',
                      icon: Icons.volunteer_activism_rounded,
                      onPressed: selected.isEmpty
                          ? null
                          : () {
                              Navigator.of(sheetCtx).pop({
                                'items': selected.toList(),
                                'schedule': scheduleController.text.trim(),
                                'note': noteController.text.trim(),
                              });
                            },
                    ),
                  ],
                ),
              ),
            );
              },
            );
          },
        );
      },
    );

    if (payload == null || !mounted) return;

    final items = (payload['items'] as List<dynamic>).cast<String>();
    final schedule = payload['schedule'] as String;
    final note = payload['note'] as String;
    final body = note.isNotEmpty
        ? note
        : 'Hi! I would like to donate ${items.join(', ')}.';

    setState(() => _isSending = true);
    final msg = await context.read<ChatProvider>().sendMessage(
          conversationId: _conversation.id,
          messageType: 'donation_offer',
          body: body,
          offeredItems: items,
          dropoffSchedule: schedule.isNotEmpty ? schedule : null,
          conversationFallback: _conversation,
        );
    if (!mounted) return;
    setState(() {
      _isSending = false;
      if (msg != null) {
        _messages = [..._messages, msg];
        _stagedItems = const [];
      }
    });
    if (msg != null) {
      HapticFeedback.lightImpact();
      _scrollToBottom();
    }
  }

  Future<String?> _promptDeclineReason() async {
    const presets = [
      'Storage currently full',
      'Center closed on selected schedule',
      'Items not currently needed',
      'Please clarify item condition or quantity',
    ];
    String? errorMsg;

    final reason = await showDialog<String>(
      context: context,
      builder: (dlgCtx) {
        return ModalResourceHost<TextEditingController>(
          create: TextEditingController.new,
          dispose: (c) => c.dispose(),
          builder: (_, controller) => StatefulBuilder(
            builder: (ctx, setDlgState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: const Text(
                'Decline donation offer',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Let the donor know why this offer cannot be accepted right now:',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textMutedOf(ctx),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: presets.map((p) {
                        return ActionChip(
                          label: Text(p, style: const TextStyle(fontSize: 11.5)),
                          onPressed: () {
                            setDlgState(() {
                              controller.text = p;
                              errorMsg = null;
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: controller,
                      maxLines: 3,
                      onChanged: (_) {
                        if (errorMsg != null) setDlgState(() => errorMsg = null);
                      },
                      decoration: InputDecoration(
                        hintText: 'Enter reason for declining...',
                        errorText: errorMsg,
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dlgCtx).pop(),
                  child: const Text('Keep offer'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.danger,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    final text = controller.text.trim();
                    if (text.length < 3) {
                      setDlgState(() {
                        errorMsg = 'Please enter a short reason for the donor.';
                      });
                      return;
                    }
                    Navigator.of(dlgCtx).pop(text);
                  },
                  child: const Text('Decline offer'),
                ),
              ],
            );
            },
          ),
        );
      },
    );
    return reason;
  }

  Future<void> _updateOfferStatus(
    ChatMessage msg,
    String status, {
    required bool isOrgViewer,
  }) async {
    String? declineReason;
    if (status == 'declined' && isOrgViewer) {
      declineReason = await _promptDeclineReason();
      if (declineReason == null || !mounted) return;
    }

    setState(() => _updatingOfferId = msg.id);
    final updated = await context.read<ChatProvider>().updateOfferStatus(
          conversationId: _conversation.id,
          messageId: msg.id,
          status: status,
          declineReason: declineReason,
        );
    if (!mounted) return;
    setState(() {
      _updatingOfferId = null;
      if (updated != null) {
        HapticFeedback.lightImpact();
        if (updated.offerStatus == 'received') {
          DonorImpactCard.notifyChanged();
        }
        _messages = _messages
            .map((m) => m.id == updated.id ? updated : m)
            .toList();
      }
    });
  }

  Future<void> _openVerifyHandoverDialog(ChatMessage msg) async {
    String? errorMsg;
    bool verifying = false;

    await showDialog<void>(
      context: context,
      builder: (dlgCtx) {
        return ModalResourceHost<TextEditingController>(
          create: TextEditingController.new,
          dispose: (c) => c.dispose(),
          builder: (_, codeController) => StatefulBuilder(
            builder: (ctx, setDlgState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: const Row(
                children: [
                  Icon(Icons.qr_code_scanner_rounded, color: AppColors.primary),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Verify drop-off handover',
                      style: TextStyle(
                        fontSize: 17.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ask the donor to show their Drop-Off QR Pass and enter the GP code below (or leave blank to confirm manually).',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textMutedOf(ctx),
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: codeController,
                    textCapitalization: TextCapitalization.characters,
                    onChanged: (_) {
                      if (errorMsg != null) setDlgState(() => errorMsg = null);
                    },
                    decoration: InputDecoration(
                      labelText: 'Handover code (optional)',
                      hintText: 'e.g., GP-4K9M2X',
                      prefixIcon: const Icon(Icons.key_rounded, size: 18),
                      errorText: errorMsg,
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: verifying ? null : () => Navigator.of(dlgCtx).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton.icon(
                  onPressed: verifying
                      ? null
                      : () async {
                          setDlgState(() {
                            verifying = true;
                            errorMsg = null;
                          });
                          final res =
                              await context.read<ChatProvider>().verifyHandover(
                                    conversationId: _conversation.id,
                                    messageId: msg.id,
                                    code: codeController.text.trim(),
                                  );
                          if (!ctx.mounted) return;
                          if (res.message != null) {
                            HapticFeedback.mediumImpact();
                            DonorImpactCard.notifyChanged();
                            Navigator.of(dlgCtx).pop();
                            if (mounted) {
                              setState(() {
                                _messages = _messages
                                    .map(
                                      (m) => m.id == res.message!.id
                                          ? res.message!
                                          : m,
                                    )
                                    .toList();
                              });
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Drop-off verified and marked as received!',
                                  ),
                                ),
                              );
                            }
                          } else {
                            setDlgState(() {
                              verifying = false;
                              errorMsg = res.error ??
                                  'Handover code did not match. Please check again.';
                            });
                          }
                        },
                  icon: verifying
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.verified_rounded, size: 16),
                  label: const Text('Verify & Receive'),
                ),
              ],
            );
            },
          ),
        );
      },
    );
  }

  void _openOfferDetailsSheet(ChatMessage msg) {
    final status = msg.offerStatus ?? 'pending';
    final created =
        DateFormat('d MMM y · h:mm a').format(msg.createdAt.toLocal());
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
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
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
                  'Donation offer details',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: heading,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${_conversation.centerName} · $created',
                  style: TextStyle(fontSize: 12.5, color: muted),
                ),
                const SizedBox(height: 14),
                Text(
                  'STATUS: ${status.toUpperCase()}',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: status == 'declined'
                        ? AppColors.danger
                        : AppColors.primary,
                  ),
                ),
                if (status == 'declined' &&
                    (msg.declineReason ?? '').isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.dangerSurfaceOf(sheetCtx),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Reason for declining',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: AppColors.danger,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          msg.declineReason!,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: heading,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (msg.offeredItems.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Offered items',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: muted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: msg.offeredItems
                        .map(
                          (item) => Chip(
                            label: Text(item, style: const TextStyle(fontSize: 12)),
                            backgroundColor: AppColors.mintSurfaceOf(sheetCtx),
                          ),
                        )
                        .toList(),
                  ),
                ],
                if ((msg.dropoffSchedule ?? '').isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Preferred drop-off: ${msg.dropoffSchedule}',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: heading,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Text(
                  msg.body,
                  style: TextStyle(fontSize: 13.5, color: heading, height: 1.4),
                ),
                if (status == 'confirmed') ...[
                  if ((msg.handoverCode ?? '').isNotEmpty) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(sheetCtx).pop();
                          showQrHandoverPassDialog(
                            context,
                            code: msg.handoverCode!,
                            centerName: _conversation.centerName,
                            items: msg.offeredItems,
                          );
                        },
                        icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                        label: Text('Show Drop-off Pass (${msg.handoverCode})'),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  CourierDeliveryCard(
                    centerName: _conversation.centerName,
                    dropOffAddress: _conversation.centerArea.isNotEmpty
                        ? _conversation.centerArea
                        : 'Davao City',
                    compact: true,
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = context.watch<AuthProvider>().user;
    final isDonor = currentUser?.role == UserRole.donor;
    final bg = AppColors.backgroundOf(context);
    final card = AppColors.cardOf(context);
    final border = AppColors.borderOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: card,
        titleSpacing: 0,
        title: Row(
          children: [
            UserAvatar(
              name: _conversation.counterpartName,
              avatarUrl: _conversation.counterpartAvatarUrl,
              radius: 18,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _conversation.centerName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: heading,
                    ),
                  ),
                  Text(
                    _conversation.counterpartEmail.isNotEmpty
                        ? '${_conversation.counterpartName} · ${_conversation.counterpartEmail}'
                        : _conversation.counterpartName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: muted),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (isDonor)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: TextButton.icon(
                onPressed: _isSending ? null : () => _openDonationOfferSheet(),
                icon: const Icon(Icons.volunteer_activism_outlined, size: 17),
                label: const Text('Offer'),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          if (isDonor && _stagedItems.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
              decoration: BoxDecoration(
                color: AppColors.mintSurfaceOf(context),
                border: Border(bottom: BorderSide(color: border)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.volunteer_activism_rounded,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Selected: ${_stagedItems.join(', ')}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: heading,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  FilledButton(
                    onPressed: _isSending
                        ? null
                        : () => _openDonationOfferSheet(
                              preselected: _stagedItems,
                            ),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      minimumSize: const Size(0, 32),
                    ),
                    child: const Text(
                      'Send offer',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.close_rounded, size: 17, color: muted),
                    onPressed: () => setState(() => _stagedItems = const []),
                  ),
                ],
              ),
            ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _messages.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.forum_outlined,
                                size: 46,
                                color: AppColors.primary.withValues(alpha: 0.7),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Start coordinating your donation',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: heading,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                isDonor
                                    ? 'Send a message, attach item photos/files, or send a Donation Offer card so ${_conversation.centerName} can confirm your drop-off.'
                                    : 'Messages from ${_conversation.counterpartName} will appear here.',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 13, color: muted),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
                        itemCount: _messages.length,
                        itemBuilder: (context, index) {
                          final msg = _messages[index];
                          final isMine = currentUser != null &&
                              msg.senderId == currentUser.id;
                          if (msg.isDonationOffer) {
                            return _DonationOfferBubble(
                              message: msg,
                              centerName: _conversation.centerName,
                              isMine: isMine,
                              isOrgViewer: !isDonor,
                              isUpdating: _updatingOfferId == msg.id,
                              onViewDetails: () => _openOfferDetailsSheet(msg),
                              onVerifyHandover: () =>
                                  _openVerifyHandoverDialog(msg),
                              onUpdateStatus: (status) => _updateOfferStatus(
                                msg,
                                status,
                                isOrgViewer: !isDonor,
                              ),
                            );
                          }
                          return _TextMessageBubble(
                            message: msg,
                            isMine: isMine,
                          );
                        },
                      ),
          ),
          if (_stagedAttachmentBytes != null && _stagedAttachmentName != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
              decoration: BoxDecoration(
                color: card,
                border: Border(top: BorderSide(color: border)),
              ),
              child: Row(
                children: [
                  if (_stagedAttachmentIsImage)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.memory(
                        _stagedAttachmentBytes!,
                        width: 44,
                        height: 44,
                        fit: BoxFit.cover,
                      ),
                    )
                  else
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.mintSurfaceOf(context),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.picture_as_pdf_rounded,
                        color: AppColors.primary,
                      ),
                    ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _stagedAttachmentName!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: heading,
                          ),
                        ),
                        Text(
                          '${(_stagedAttachmentBytes!.length / 1024).toStringAsFixed(0)} KB · Ready to send',
                          style: TextStyle(fontSize: 11.5, color: muted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close_rounded, size: 18, color: muted),
                    onPressed: () {
                      setState(() {
                        _stagedAttachmentBytes = null;
                        _stagedAttachmentName = null;
                        _stagedAttachmentIsImage = false;
                      });
                    },
                  ),
                ],
              ),
            ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(8, 8, 12, 10),
              decoration: BoxDecoration(
                color: card,
                border: Border(top: BorderSide(color: border)),
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Attach image or PDF',
                    visualDensity: VisualDensity.compact,
                    onPressed: _isSending ? null : _pickAttachment,
                    icon: const Icon(
                      Icons.attach_file_rounded,
                      color: AppColors.primary,
                    ),
                  ),
                  if (isDonor)
                    IconButton(
                      tooltip: 'Send donation offer card',
                      visualDensity: VisualDensity.compact,
                      onPressed:
                          _isSending ? null : () => _openDonationOfferSheet(),
                      icon: const Icon(
                        Icons.add_circle_outline_rounded,
                        color: AppColors.primary,
                      ),
                    ),
                  Expanded(
                    child: TextField(
                      controller: _inputController,
                      textInputAction: TextInputAction.send,
                      minLines: 1,
                      maxLines: 4,
                      onSubmitted: (_) => _sendTextMessage(),
                      decoration: InputDecoration(
                        hintText: _stagedAttachmentBytes != null
                            ? 'Add a caption (optional)...'
                            : 'Write a message...',
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: AppColors.primaryGradient,
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      tooltip: 'Send message',
                      onPressed: _isSending ? null : _sendTextMessage,
                      icon: _isSending
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(
                              Icons.send_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TextMessageBubble extends StatelessWidget {
  const _TextMessageBubble({
    required this.message,
    required this.isMine,
  });

  final ChatMessage message;
  final bool isMine;

  void _openFullImage(BuildContext context, String url) {
    showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          children: [
            InteractiveViewer(
              child: Center(
                child: Image.network(url, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton(
                style: IconButton.styleFrom(backgroundColor: Colors.black54),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final timeStr = DateFormat('h:mm a').format(message.createdAt.toLocal());
    final card = AppColors.cardOf(context);
    final border = AppColors.borderOf(context);
    final textPrimary = AppColors.textPrimaryOf(context);
    final muted = AppColors.textMutedOf(context);

    final hideAutoCaption = message.hasAttachment &&
        (message.body.startsWith('Sent a photo:') ||
            message.body.startsWith('Sent a file:'));

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        decoration: BoxDecoration(
          gradient: isMine ? AppColors.primaryGradient : null,
          color: isMine ? null : card,
          border: isMine ? null : Border.all(color: border),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(isMine ? 18 : 4),
            bottomRight: Radius.circular(isMine ? 4 : 18),
          ),
        ),
        child: Column(
          crossAxisAlignment:
              isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            if (message.hasImageAttachment) ...[
              GestureDetector(
                onTap: () => _openFullImage(context, message.attachmentUrl!),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 220),
                    child: Image.network(
                      message.attachmentUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => Container(
                        padding: const EdgeInsets.all(12),
                        color: Colors.black12,
                        child: const Icon(Icons.broken_image_outlined),
                      ),
                    ),
                  ),
                ),
              ),
              if (!hideAutoCaption) const SizedBox(height: 8),
            ] else if (message.hasAttachment) ...[
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () async {
                  final uri = Uri.tryParse(message.attachmentUrl!);
                  if (uri != null) {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isMine
                        ? Colors.white.withValues(alpha: 0.18)
                        : AppColors.mintSurfaceOf(context),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.insert_drive_file_outlined,
                        size: 18,
                        color: isMine ? Colors.white : AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          message.attachmentName ?? 'Attachment',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: isMine ? Colors.white : textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        Icons.open_in_new_rounded,
                        size: 15,
                        color: isMine ? Colors.white70 : muted,
                      ),
                    ],
                  ),
                ),
              ),
              if (!hideAutoCaption) const SizedBox(height: 8),
            ],
            if (!hideAutoCaption)
              Text(
                message.body,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.35,
                  color: isMine ? Colors.white : textPrimary,
                ),
              ),
            const SizedBox(height: 4),
            Text(
              timeStr,
              style: TextStyle(
                fontSize: 10.5,
                color: isMine ? Colors.white70 : muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DonationOfferBubble extends StatelessWidget {
  const _DonationOfferBubble({
    required this.message,
    required this.centerName,
    required this.isMine,
    required this.isOrgViewer,
    required this.isUpdating,
    required this.onViewDetails,
    required this.onVerifyHandover,
    required this.onUpdateStatus,
  });

  final ChatMessage message;
  final String centerName;
  final bool isMine;
  final bool isOrgViewer;
  final bool isUpdating;
  final VoidCallback onViewDetails;
  final VoidCallback onVerifyHandover;
  final void Function(String status) onUpdateStatus;

  @override
  Widget build(BuildContext context) {
    final status = message.offerStatus ?? 'pending';
    final timeStr =
        DateFormat('d MMM · h:mm a').format(message.createdAt.toLocal());
    final card = AppColors.cardOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);

    final (statusLabel, statusBg, statusFg) = switch (status) {
      'confirmed' => (
          'Confirmed',
          AppColors.mintSurfaceOf(context),
          AppColors.primary,
        ),
      'received' => (
          'Received',
          AppColors.primary.withValues(alpha: 0.18),
          AppColors.primary,
        ),
      'declined' => (
          'Declined',
          AppColors.dangerSurfaceOf(context),
          AppColors.danger,
        ),
      _ => (
          'Pending',
          AppColors.warningSurfaceOf(context),
          AppColors.warning,
        ),
    };

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.86,
        ),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: status == 'declined'
                ? AppColors.danger.withValues(alpha: 0.35)
                : AppColors.mintBorderOf(context),
            width: 1.4,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.volunteer_activism_rounded,
                  size: 16,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'DONATION OFFER',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: statusBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    statusLabel,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: statusFg,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (message.offeredItems.isNotEmpty) ...[
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: message.offeredItems.map((item) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.mintSurfaceOf(context),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      item,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: heading,
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
            ],
            if ((message.dropoffSchedule ?? '').isNotEmpty) ...[
              Row(
                children: [
                  Icon(Icons.event_outlined, size: 15, color: muted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Drop-off: ${message.dropoffSchedule}',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: heading,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
            ],
            Text(
              message.body,
              style: TextStyle(fontSize: 13.5, color: heading, height: 1.35),
            ),
            if (status == 'declined' &&
                (message.declineReason ?? '').isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.dangerSurfaceOf(context),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Reason declined',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.danger,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      message.declineReason!,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: heading,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 8),
            if (isOrgViewer && status == 'pending') ...[
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: isUpdating
                          ? null
                          : () => onUpdateStatus('confirmed'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 38),
                      ),
                      icon: const Icon(Icons.check_rounded, size: 16),
                      label: const Text('Confirm'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed:
                        isUpdating ? null : () => onUpdateStatus('declined'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      side: BorderSide(
                        color: AppColors.danger.withValues(alpha: 0.45),
                      ),
                      minimumSize: const Size(0, 38),
                    ),
                    child: const Text('Decline'),
                  ),
                ],
              ),
            ] else if (isOrgViewer && status == 'confirmed') ...[
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: isUpdating ? null : onVerifyHandover,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 38),
                  ),
                  icon: const Icon(Icons.qr_code_scanner_rounded, size: 16),
                  label: const Text('Verify handover & receive'),
                ),
              ),
            ] else if (!isOrgViewer && status == 'confirmed') ...[
              if ((message.handoverCode ?? '').isNotEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.mintSurfaceOf(context),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.mintBorderOf(context),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.qr_code_2_rounded,
                        size: 20,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Drop-off Pass Ready',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: muted,
                              ),
                            ),
                            Text(
                              message.handoverCode!,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1.5,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      FilledButton.tonal(
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          minimumSize: const Size(0, 32),
                        ),
                        onPressed: () => showQrHandoverPassDialog(
                          context,
                          code: message.handoverCode!,
                          centerName: centerName,
                          items: message.offeredItems,
                        ),
                        child: const Text(
                          'Show QR',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ] else if (!isOrgViewer && isMine && status == 'pending') ...[
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed:
                      isUpdating ? null : () => onUpdateStatus('declined'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('Cancel offer'),
                ),
              ),
            ] else if (status == 'received') ...[
              Row(
                children: [
                  const Icon(
                    Icons.verified_rounded,
                    size: 15,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      (message.handoverCode ?? '').isNotEmpty
                          ? 'Handover verified (${message.handoverCode}) · Thank you!'
                          : 'Donation completed · Thank you!',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
              if (!isOrgViewer) ...[
                const SizedBox(height: 6),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => showSupportGivePointSheet(context),
                  icon: const Icon(Icons.favorite_outline_rounded, size: 15),
                  label: const Text(
                    'Optional: Support GivePoint servers (₱20+)',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ],
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(timeStr, style: TextStyle(fontSize: 10.5, color: muted)),
                TextButton(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: const Size(0, 26),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: onViewDetails,
                  child: const Text(
                    'View details',
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
