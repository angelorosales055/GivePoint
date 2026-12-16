import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.name,
    this.avatarUrl,
    this.localBytes,
    this.radius = 26,
    this.backgroundColor,
    this.onDarkSurface = false,
    this.showEditBadge = false,
    this.onTap,
  });

  final String name;
  final String? avatarUrl;
  final Uint8List? localBytes;
  final double radius;
  final Color? backgroundColor;
  final bool onDarkSurface;
  final bool showEditBadge;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : 'G';
    final bg = backgroundColor ??
        (onDarkSurface
            ? Colors.white.withValues(alpha: 0.22)
            : AppColors.mintSurfaceOf(context));
    final fg = onDarkSurface ? Colors.white : AppColors.primary;
    final borderColor = onDarkSurface
        ? Colors.white.withValues(alpha: 0.45)
        : AppColors.mintBorderOf(context);
    final size = radius * 2;

    Widget fallback() => Container(
          width: size,
          height: size,
          color: bg,
          alignment: Alignment.center,
          child: Text(
            initial,
            style: TextStyle(
              color: fg,
              fontSize: radius * 0.85,
              fontWeight: FontWeight.w800,
            ),
          ),
        );

    Widget avatarContent;
    if (localBytes != null) {
      avatarContent = Image.memory(
        localBytes!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback(),
      );
    } else if (avatarUrl != null && avatarUrl!.isNotEmpty) {
      avatarContent = Image.network(
        avatarUrl!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback(),
        loadingBuilder: (ctx, child, progress) {
          if (progress == null) return child;
          return fallback();
        },
      );
    } else {
      avatarContent = fallback();
    }

    final circle = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: borderColor,
          width: 2,
        ),
      ),
      child: ClipOval(child: avatarContent),
    );

    final widget = showEditBadge
        ? Stack(
            clipBehavior: Clip.none,
            children: [
              circle,
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  width: radius * 0.68,
                  height: radius * 0.68,
                  decoration: BoxDecoration(
                    gradient: AppColors.primaryGradient,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: Icon(
                    Icons.camera_alt_rounded,
                    color: Colors.white,
                    size: radius * 0.36,
                  ),
                ),
              ),
            ],
          )
        : circle;

    if (onTap == null) return widget;
    return GestureDetector(onTap: onTap, child: widget);
  }
}
