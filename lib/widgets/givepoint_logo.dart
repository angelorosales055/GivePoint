import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';

class GivePointLogo extends StatelessWidget {
  const GivePointLogo({super.key, this.fontSize = 20});

  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.asset(
            'assets/images/givepoint_icon.png',
            width: 32,
            height: 32,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: AppColors.mintSurfaceOf(context),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.volunteer_activism_rounded,
                color: AppColors.primary,
                size: 18,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          'GivePoint',
          style: TextStyle(
            color: AppColors.headingOf(context),
            fontSize: fontSize,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
      ],
    );
  }
}
