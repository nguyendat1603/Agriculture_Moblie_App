import 'package:flutter/material.dart';

import '../../core/theme/plantix_theme.dart';
import '../../data/models/agri_models.dart';

/// Hiển thị Ảnh chụp thực tế bệnh hại cây trồng (từ nguồn ảnh mở thực địa Wikimedia Commons / USDA / Extension)
/// được đóng gói cục bộ trong `assets/images/diseases/` để hiển thị sắc nét tức thì cả offline & online.
class DiseaseVisualCard extends StatelessWidget {
  final AgriDisease disease;
  final double width;
  final double height;
  final double borderRadius;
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
    Widget photoWidget;
    if (disease.localAsset.isNotEmpty) {
      photoWidget = Image.asset(
        disease.localAsset,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _networkOrFallback(),
      );
    } else {
      photoWidget = _networkOrFallback();
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Container(
        width: width,
        height: height,
        color: PlantixTheme.surfaceSubtle,
        child: Stack(
          fit: StackFit.expand,
          children: [
            photoWidget,
            if (showLabelOverlay)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [Color(0xCC000000), Colors.transparent],
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          disease.affectedParts.isNotEmpty
                              ? 'Bộ phận bị hại: ${disease.affectedParts.join(', ')}'
                              : disease.scientificName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          disease.agentType,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _networkOrFallback() {
    if (disease.imageUrl.isNotEmpty) {
      return Image.network(
        disease.imageUrl,
        fit: BoxFit.cover,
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
        size: height > 90 ? 42 : 24,
      ),
    );
  }
}
