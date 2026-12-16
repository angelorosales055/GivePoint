import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/theme/app_theme.dart';

class QrHandoverMatrix extends StatelessWidget {
  const QrHandoverMatrix({
    super.key,
    required this.code,
    this.size = 160,
  });

  final String code;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD6E4DC), width: 1.5),
      ),
      child: CustomPaint(
        size: Size.square(size),
        painter: _QrHandoverPainter(code: code),
      ),
    );
  }
}

class _QrHandoverPainter extends CustomPainter {
  _QrHandoverPainter({required this.code});

  final String code;

  @override
  void paint(Canvas canvas, Size size) {
    const grid = 21;
    final cell = size.width / grid;
    final paint = Paint()..color = const Color(0xFF0E3F2C);

    bool isFinder(int r, int c) {
      final topLeft = r < 7 && c < 7;
      final topRight = r < 7 && c >= grid - 7;
      final bottomLeft = r >= grid - 7 && c < 7;
      return topLeft || topRight || bottomLeft;
    }

    void drawFinder(int startR, int startC) {
      for (int r = 0; r < 7; r++) {
        for (int c = 0; c < 7; c++) {
          final isOuter = r == 0 || r == 6 || c == 0 || c == 6;
          final isInner = r >= 2 && r <= 4 && c >= 2 && c <= 4;
          if (isOuter || isInner) {
            canvas.drawRect(
              Rect.fromLTWH(
                (startC + c) * cell,
                (startR + r) * cell,
                cell + 0.3,
                cell + 0.3,
              ),
              paint,
            );
          }
        }
      }
    }

    drawFinder(0, 0);
    drawFinder(0, grid - 7);
    drawFinder(grid - 7, 0);

    // Deterministic visual code pattern from handoverCode
    int hash = 2166136261;
    for (final unit in code.codeUnits) {
      hash ^= unit;
      hash = (hash * 16777619) & 0x7FFFFFFF;
    }

    for (int r = 0; r < grid; r++) {
      for (int c = 0; c < grid; c++) {
        if (isFinder(r, c)) continue;
        // Timing strips
        if (r == 6 && c >= 8 && c <= grid - 9) {
          if (c.isEven) {
            canvas.drawRect(
              Rect.fromLTWH(c * cell, r * cell, cell + 0.25, cell + 0.25),
              paint,
            );
          }
          continue;
        }
        if (c == 6 && r >= 8 && r <= grid - 9) {
          if (r.isEven) {
            canvas.drawRect(
              Rect.fromLTWH(c * cell, r * cell, cell + 0.25, cell + 0.25),
              paint,
            );
          }
          continue;
        }
        final mix = ((hash ^ (r * 73856093) ^ (c * 19349663)) & 0xFFFF) % 7;
        if (mix < 3) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTWH(
                c * cell + 0.4,
                r * cell + 0.4,
                cell - 0.5,
                cell - 0.5,
              ),
              const Radius.circular(1.5),
            ),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrHandoverPainter oldDelegate) =>
      oldDelegate.code != code;
}

Future<void> showQrHandoverPassDialog(
  BuildContext context, {
  required String code,
  required String centerName,
  required List<String> items,
}) async {
  await showDialog<void>(
    context: context,
    builder: (dlgCtx) {
      final heading = AppColors.headingOf(dlgCtx);
      final muted = AppColors.textMutedOf(dlgCtx);
      return AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Row(
          children: [
            const Icon(Icons.qr_code_2_rounded, color: AppColors.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Drop-off Handover Pass',
                style: TextStyle(
                  fontSize: 17.5,
                  fontWeight: FontWeight.w800,
                  color: heading,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Show this pass at $centerName so staff can verify your drop-off and credit your Donor Impact.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: muted, height: 1.35),
            ),
            const SizedBox(height: 16),
            QrHandoverMatrix(code: code, size: 158),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.mintSurfaceOf(dlgCtx),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.mintBorderOf(dlgCtx)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    code,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2.2,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Copy handover code',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(
                      Icons.copy_rounded,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: code));
                      HapticFeedback.lightImpact();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Copied handover code $code')),
                      );
                    },
                  ),
                ],
              ),
            ),
            if (items.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Items: ${items.join(', ')}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: muted,
                ),
              ),
            ],
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dlgCtx).pop(),
            child: const Text('Done'),
          ),
        ],
      );
    },
  );
}
