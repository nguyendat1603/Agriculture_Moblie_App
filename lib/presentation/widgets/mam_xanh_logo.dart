import 'package:flutter/material.dart';

import '../../core/theme/plantix_theme.dart';

/// Bí danh thương hiệu AgriLib kế thừa trực tiếp biểu tượng mầm cây hai lá + giọt nước.
typedef AgriLibLogo = MamXanhLogo;

/// Biểu tượng thương hiệu "AgriLib" trên nền trắng tinh khiết, viền hairline sắc nét.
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
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: PlantixTheme.border, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        'assets/icons/mam_xanh_logo.png',
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => DecoratedBox(
          decoration: const BoxDecoration(color: Colors.white),
          child: Icon(
            Icons.eco_rounded,
            color: PlantixTheme.primary,
            size: size * 0.58,
          ),
        ),
      ),
    );
  }
}
