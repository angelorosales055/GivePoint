import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/theme/app_theme.dart';

class CourierDeliveryCard extends StatelessWidget {
  const CourierDeliveryCard({
    super.key,
    required this.centerName,
    required this.dropOffAddress,
    this.compact = false,
  });

  final String centerName;
  final String dropOffAddress;
  final bool compact;

  Future<void> _openCourier(
    BuildContext context, {
    required String partnerName,
    required String url,
  }) async {
    await Clipboard.setData(ClipboardData(text: '$centerName — $dropOffAddress'));
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Drop-off address copied! Opening $partnerName so you can paste it as your destination.',
            ),
          ),
        );
    }
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final card = AppColors.cardOf(context);
    final border = AppColors.borderOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 12 : 14),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.mintSurfaceOf(context),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.local_shipping_outlined,
                  color: AppColors.primary,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Heavy donation boxes? Book a Davao rider',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: heading,
                      ),
                    ),
                    Text(
                      'Copies this center\'s address & opens a local delivery partner.',
                      style: TextStyle(fontSize: 11.5, color: muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _CourierChip(
                label: 'Maxim Davao',
                color: const Color(0xFFD97706),
                onTap: () => _openCourier(
                  context,
                  partnerName: 'Maxim',
                  url: 'https://taximaxim.com/ph/en/delivery/',
                ),
              ),
              _CourierChip(
                label: 'Lalamove',
                color: const Color(0xFFEA580C),
                onTap: () => _openCourier(
                  context,
                  partnerName: 'Lalamove',
                  url: 'https://www.lalamove.com/en-ph/',
                ),
              ),
              _CourierChip(
                label: 'GrabExpress',
                color: AppColors.primary,
                onTap: () => _openCourier(
                  context,
                  partnerName: 'GrabExpress',
                  url: 'https://www.grab.com/ph/express/',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CourierChip extends StatelessWidget {
  const _CourierChip({
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.delivery_dining_rounded, size: 15, color: color),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
