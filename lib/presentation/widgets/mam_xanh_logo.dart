import 'package:flutter/material.dart';

import '../../core/theme/plantix_theme.dart';

/// Biểu tượng thương hiệu "Mầm Xanh" bo góc squircle chuẩn app di động.
class MamXanhLogo extends StatelessWidget {
  final double size;
  final double borderRadius;

  const MamXanhLogo({
    super.key,
    this.size = 32,
    this.borderRadius = 9,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Image.asset(
        'assets/icons/mam_xanh_logo.png',
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            gradient: PlantixTheme.heroGradient,
            borderRadius: BorderRadius.circular(borderRadius),
          ),
          child: Icon(
            Icons.eco_rounded,
            color: Colors.white,
            size: size * 0.58,
          ),
        ),
      ),
    );
  }
}
