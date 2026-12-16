import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../data/models/agri_models.dart';
import '../../state/agri_library_controller.dart';
import '../../state/farm_nutrition_controller.dart';
import '../details/crop_detail_screen.dart';
import '../tools/cultivation_tips_screen.dart';
import '../tools/dosage_sprayer_calculator_screen.dart';
import '../tools/farm_economics_calculator_screen.dart';
import '../tools/nutrition_calculator_screen.dart';
import '../tools/symptom_checker_screen.dart';

/// Tab 1: Cây trồng (Home) — Thời tiết nông vụ, Vườn cây theo dõi,
/// Chẩn đoán nhanh và bộ công cụ canh tác Material Design 3.
class YourCropsTab extends StatelessWidget {
  final FarmNutritionController nutritionController;
  final AgriLibraryController library;
  final VoidCallback onOpenLibraryTab;

  const YourCropsTab({
    super.key,
    required this.nutritionController,
    required this.library,
    required this.onOpenLibraryTab,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: nutritionController,
      builder: (context, _) => AnimatedBuilder(
        animation: library,
        builder: (context, _) {
          final myCrops = library.trackedCrops
              .map((t) => library.findCropById(t.cropId))
              .whereType<AgriCrop>()
              .toList();
          final weather = library.weather;

          return Scaffold(
            backgroundColor: PlantixTheme.background,
            appBar: AppBar(
              backgroundColor: PlantixTheme.background,
              title: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.eco_rounded,
                    color: PlantixTheme.primary,
                    size: 24,
                  ),
                  SizedBox(width: 8),
                  Text('AgroLib'),
                ],
              ),
              actions: [
                IconButton.filledTonal(
                  tooltip: 'Chọn cây trồng',
                  style: IconButton.styleFrom(
                    backgroundColor: PlantixTheme.primaryTint,
                    foregroundColor: PlantixTheme.primaryDark,
                  ),
                  onPressed: () => _showPickCropsSheet(context),
                  icon: const Icon(Icons.tune_rounded, size: 20),
                ),
                const SizedBox(width: 12),
              ],
            ),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
              children: [
                // 1. Hero Thời tiết & Khuyến nghị phun thuốc
                _buildWeatherHero(context, weather),

                const SizedBox(height: 20),

                // 2. Vườn cây của bạn
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'Vườn cây của bạn',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: PlantixTheme.textPrimary,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => _showPickCropsSheet(context),
                      child: const Text(
                        'Tùy chỉnh',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 92,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      ...myCrops.map((crop) => _cropAvatar(context, crop)),
                      _addCropAvatar(context),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // 3. Thẻ Chẩn đoán cây trồng M3 Elevated Surface
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: PlantixTheme.surface,
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: PlantixTheme.cardShadow,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Chẩn đoán cây trồng',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: PlantixTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 14),
                      const Row(
                        children: [
                          Expanded(
                            child: _StepIcon(
                              icon: Icons.troubleshoot_outlined,
                              label: 'Chọn dấu hiệu',
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: PlantixTheme.textMuted,
                          ),
                          Expanded(
                            child: _StepIcon(
                              icon: Icons.fact_check_outlined,
                              label: 'Chẩn đoán',
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: PlantixTheme.textMuted,
                          ),
                          Expanded(
                            child: _StepIcon(
                              icon: Icons.healing_outlined,
                              label: 'Xử lý bệnh',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    SymptomCheckerScreen(library: library),
                              ),
                            );
                          },
                          icon: const Icon(
                            Icons.medical_services_outlined,
                            size: 19,
                          ),
                          label: const Text('Kiểm tra bệnh ngay'),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 22),

                const Text(
                  'Công cụ nông nghiệp',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),

                // 4. Thẻ nổi bật M3 Tonal Container: Tính phân bón NPK & pH/EC
                Material(
                  color: PlantixTheme.primaryTint,
                  borderRadius: BorderRadius.circular(22),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => NutritionCalculatorScreen(
                            controller: nutritionController,
                            library: library,
                          ),
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          const CircleAvatar(
                            radius: 23,
                            backgroundColor: PlantixTheme.primary,
                            child: Icon(
                              Icons.science_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Tính phân bón NPK & pH/EC',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: PlantixTheme.onPrimaryContainer,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${nutritionController.beds.length} loại cây · ${nutritionController.totalPlantCount} cây',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: PlantixTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.chevron_right_rounded,
                            size: 22,
                            color: PlantixTheme.primaryDark,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                // 5. Lưới công cụ nhanh 2x2 chuẩn M3 Surface Cards
                Row(
                  children: [
                    Expanded(
                      child: _quickToolTile(
                        icon: Icons.payments_outlined,
                        iconColor: PlantixTheme.primary,
                        title: 'Tính kinh tế',
                        subtitle:
                            '4 công cụ · ${library.recentCalculations.length}/20 đã lưu',
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => FarmEconomicsCalculatorScreen(
                                library: library,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _quickToolTile(
                        icon: Icons.opacity_outlined,
                        iconColor: PlantixTheme.amber,
                        title: 'Tính liều lượng',
                        subtitle: 'Bình phun & diện tích',
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => DosageSprayerCalculatorScreen(
                                library: library,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                Row(
                  children: [
                    Expanded(
                      child: _quickToolTile(
                        icon: Icons.bug_report_outlined,
                        iconColor: PlantixTheme.coral,
                        title: 'Sâu bệnh hại',
                        subtitle: '${library.diseases.length} bệnh có ảnh',
                        onTap: onOpenLibraryTab,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _quickToolTile(
                        icon: Icons.menu_book_outlined,
                        iconColor: PlantixTheme.skyBlue,
                        title: 'Mẹo canh tác',
                        subtitle: '9 chủ đề & theo tuần',
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  CultivationTipsScreen(library: library),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildWeatherHero(BuildContext context, WeatherAdvisory weather) {
    Color sprayDot = const Color(0xFF4ADE80);
    if (weather.sprayLevel == 'caution') {
      sprayDot = const Color(0xFFFBBF24);
    } else if (weather.sprayLevel == 'bad') {
      sprayDot = const Color(0xFFF87171);
    }

    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: () => _showCityPickerSheet(context),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: PlantixTheme.heroGradient,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: PlantixTheme.primary.withValues(alpha: 0.22),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.location_on_rounded,
                          color: Colors.white,
                          size: 14,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            weather.locationName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: Colors.white70,
                          size: 16,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: sprayDot,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          weather.sprayStatus,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.white.withValues(alpha: 0.95),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${weather.temperatureC.toStringAsFixed(0)}°C',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 36,
                    fontWeight: FontWeight.w800,
                    height: 1.0,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        weather.conditionVi,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Độ ẩm ${weather.humidityPct}% · Gió ${weather.windSpeedKmh.toStringAsFixed(0)} km/h',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  weather.rainProbabilityPct >= 55
                      ? Icons.cloudy_snowing
                      : Icons.wb_sunny_rounded,
                  color: weather.rainProbabilityPct >= 55
                      ? const Color(0xFFBAE6FD)
                      : const Color(0xFFFDE68A),
                  size: 34,
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              height: 1,
              color: Colors.white.withValues(alpha: 0.16),
            ),
            const SizedBox(height: 10),
            Text(
              weather.sprayAdvice,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                color: Colors.white.withValues(alpha: 0.94),
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cropAvatar(BuildContext context, AgriCrop crop) {
    return Padding(
      padding: const EdgeInsets.only(right: 14),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => CropDetailScreen(crop: crop, library: library),
            ),
          );
        },
        child: SizedBox(
          width: 66,
          child: Column(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: PlantixTheme.surface,
                  shape: BoxShape.circle,
                  boxShadow: PlantixTheme.cardShadow,
                ),
                alignment: Alignment.center,
                child: Text(crop.emoji, style: const TextStyle(fontSize: 27)),
              ),
              const SizedBox(height: 6),
              Text(
                crop.nameVi,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: PlantixTheme.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _addCropAvatar(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => _showPickCropsSheet(context),
      child: SizedBox(
        width: 66,
        child: Column(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: PlantixTheme.primaryTint,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.add_rounded,
                color: PlantixTheme.primary,
                size: 26,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Thêm cây',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: PlantixTheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _quickToolTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: PlantixTheme.surface,
      borderRadius: BorderRadius.circular(22),
      child: Ink(
        decoration: BoxDecoration(
          color: PlantixTheme.surface,
          borderRadius: BorderRadius.circular(22),
          boxShadow: PlantixTheme.cardShadow,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Icon(icon, color: iconColor, size: 24),
                    const Icon(
                      Icons.arrow_forward_rounded,
                      size: 16,
                      color: PlantixTheme.textMuted,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: PlantixTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showPickCropsSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return SafeArea(
          top: false,
          child: AnimatedBuilder(
            animation: library,
            builder: (_, __) {
              return DraggableScrollableSheet(
                expand: false,
                initialChildSize: 0.65,
                maxChildSize: 0.88,
                builder: (_, sc) {
                  return ListView(
                    controller: sc,
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
                    children: [
                      Center(
                        child: Container(
                          width: 36,
                          height: 4,
                          decoration: BoxDecoration(
                            color: PlantixTheme.border,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Chọn cây trồng (${library.crops.length})',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: PlantixTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: library.crops.map((crop) {
                          final selected = library.isTrackingCrop(crop.id);
                          return FilterChip(
                            avatar: Text(crop.emoji),
                            label: Text(crop.nameVi),
                            selected: selected,
                            selectedColor: PlantixTheme.primaryTint,
                            checkmarkColor: PlantixTheme.primaryDark,
                            side: selected
                                ? BorderSide.none
                                : const BorderSide(color: PlantixTheme.border),
                            onSelected: (_) =>
                                library.toggleTrackCrop(crop.id),
                          );
                        }).toList(),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        );
      },
    );
  }

  void _showCityPickerSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) {
        return SafeArea(
          top: false,
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: PlantixTheme.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Chọn khu vực thời tiết',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: PlantixTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              ...WeatherCity.presets.map((city) {
                final active = library.selectedCity.key == city.key;
                return ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  selected: active,
                  selectedTileColor: PlantixTheme.primaryTint.withValues(
                    alpha: 0.45,
                  ),
                  leading: Icon(
                    Icons.location_on_outlined,
                    color: active
                        ? PlantixTheme.primaryDark
                        : PlantixTheme.textSecondary,
                  ),
                  title: Text(
                    city.name,
                    style: TextStyle(
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      color: active
                          ? PlantixTheme.primaryDark
                          : PlantixTheme.textPrimary,
                    ),
                  ),
                  trailing: active
                      ? const Icon(
                          Icons.check_rounded,
                          color: PlantixTheme.primary,
                        )
                      : null,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    library.selectCity(city);
                  },
                );
              }),
            ],
          ),
        );
      },
    );
  }
}

class _StepIcon extends StatelessWidget {
  final IconData icon;
  final String label;

  const _StepIcon({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: const BoxDecoration(
            color: PlantixTheme.surfaceSubtle,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: PlantixTheme.primary, size: 21),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: PlantixTheme.textSecondary,
          ),
        ),
      ],
    );
  }
}
