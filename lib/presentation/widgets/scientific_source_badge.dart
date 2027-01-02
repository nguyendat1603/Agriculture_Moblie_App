import 'package:flutter/material.dart';

import '../../core/theme/plantix_theme.dart';

/// Huy hiệu nguồn khoa học sắc nét (bo góc 6px) hiển thị xuất xứ dữ liệu nông học
/// như `FAO EcoCrop · Optimal Transport` hoặc `Open-Meteo Live`.
class ScientificSourceBadge extends StatelessWidget {
  final String source;
  final IconData icon;
  final bool onDarkSurface;
  final Color? tintColor;
  final Color? borderColor;
  final Color? foregroundColor;
  final Color? iconColor;

  const ScientificSourceBadge({
    super.key,
    required this.source,
    this.icon = Icons.verified_outlined,
    this.onDarkSurface = false,
    this.tintColor,
    this.borderColor,
    this.foregroundColor,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final bg = tintColor ??
        (onDarkSurface
            ? Colors.white.withValues(alpha: 0.14)
            : PlantixTheme.canopyTint);
    final border = borderColor ??
        (onDarkSurface
            ? PlantixTheme.pandanLight.withValues(alpha: 0.42)
            : PlantixTheme.canopyBorder);
    final textCol = foregroundColor ??
        (onDarkSurface ? Colors.white : PlantixTheme.pandanInk);
    final resolvedIconColor = iconColor ??
        (onDarkSurface
            ? PlantixTheme.pandanLight
            : PlantixTheme.canopyGreen);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(PlantixTheme.radiusBadge),
        border: Border.all(color: border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.5, color: resolvedIconColor),
          const SizedBox(width: 4.5),
          Flexible(
            child: Text(
              source,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.1,
                height: 1.15,
                color: textCol,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
