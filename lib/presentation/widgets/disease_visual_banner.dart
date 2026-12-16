import 'package:flutter/material.dart';

import '../../core/theme/plantix_theme.dart';
import '../../data/models/agri_models.dart';

/// Hiển thị ảnh chụp thực tế bệnh hại cây trồng (từ nguồn ảnh mở thực địa Wikimedia Commons / USDA / Extension)
/// được đóng gói cục bộ trong `assets/images/diseases/` để hiển thị sắc nét tức thì cả offline & online.
class DiseaseVisualCard extends StatelessWidget {
  final AgriDisease disease;
  final double width;
  final double height;
  final double borderRadius;

  /// Giữ tham số để tương thích ngược; ảnh thực tế luôn hiển thị sạch không che phủ.
  final bool showLabelOverlay;

  const DiseaseVisualCard({
    super.key,
    required this.disease,
    required this.width,
    required this.height,
    this.borderRadius = 14,
    this.showLabelOverlay = false,
  });

  @override
  Widget build(BuildContext context) {
    final Widget photoWidget = disease.localAsset.isNotEmpty
        ? Image.asset(
            disease.localAsset,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => _networkOrFallback(),
          )
        : _networkOrFallback();

    return Semantics(
      image: true,
      label: disease.nameVi,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Container(
          width: width,
          height: height,
          color: PlantixTheme.surfaceSubtle,
          child: photoWidget,
        ),
      ),
    );
  }

  Widget _networkOrFallback() {
    if (disease.imageUrl.isNotEmpty) {
      return Image.network(
        disease.imageUrl,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => _cleanPlaceholder(),
      );
    }
    return _cleanPlaceholder();
  }

  Widget _cleanPlaceholder() {
    return Container(
      color: disease.tintColor,
      alignment: Alignment.center,
      child: Icon(
        disease.icon,
        color: disease.accentColor,
        size: height > 90 ? 40 : 24,
      ),
    );
  }
}
