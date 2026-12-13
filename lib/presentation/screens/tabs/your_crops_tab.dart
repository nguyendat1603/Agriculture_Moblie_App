import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../data/models/agri_models.dart';
import '../../state/agri_library_controller.dart';
import '../../state/farm_nutrition_controller.dart';
import '../details/crop_detail_screen.dart';
import '../tools/dosage_sprayer_calculator_screen.dart';
import '../tools/farm_economics_calculator_screen.dart';
import '../tools/nutrition_calculator_screen.dart';
import '../tools/symptom_checker_screen.dart';

/// Tab 1: Cây trồng của bạn (Home) — thiết kế tối giản chuẩn nguyên mẫu Plantix,
/// tích hợp đủ Thời tiết Open-Meteo thật, Chẩn đoán triệu chứng, Thư viện mở 25 cây / 40 bệnh & Tính pH/EC.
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
            title: const Row(
              children: [
                Icon(Icons.eco_rounded, color: PlantixTheme.primary, size: 24),
                SizedBox(width: 8),
                Text('AgroLib'),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Chọn cây trồng của bạn',
                onPressed: () => _showPickCropsSheet(context),
                icon: const Icon(Icons.tune_rounded),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
            children: [
              // 1. Dải tròn chọn cây của bạn
              SizedBox(
                height: 100,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    ...myCrops.map((crop) => _cropAvatar(context, crop)),
                    _addCropAvatar(context),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // 2. Thẻ "Chẩn đoán cây trồng" chuẩn Plantix
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: PlantixTheme.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: PlantixTheme.border),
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
                    const SizedBox(height: 16),
                    const Row(
                      children: [
                        Expanded(
                          child: _StepIcon(
                            icon: Icons.troubleshoot_outlined,
                            label: 'Chọn dấu hiệu',
                          ),
                        ),
                        Icon(Icons.arrow_forward_ios_rounded,
                            size: 14, color: PlantixTheme.textMuted),
                        Expanded(
                          child: _StepIcon(
                            icon: Icons.fact_check_outlined,
                            label: 'Chẩn đoán',
                          ),
                        ),
                        Icon(Icons.arrow_forward_ios_rounded,
                            size: 14, color: PlantixTheme.textMuted),
                        Expanded(
                          child: _StepIcon(
                            icon: Icons.healing_outlined,
                            label: 'Cách xử lý',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: PlantixTheme.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(28),
                          ),
                        ),
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  SymptomCheckerScreen(library: library),
                            ),
                          );
                        },
                        icon: const Icon(Icons.medical_services_outlined,
                            size: 20),
                        label: const Text(
                          'Kiểm tra bệnh ngay',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // 3. Thẻ công cụ nổi bật: Tính pH & EC chung theo số lượng cây
              InkWell(
                borderRadius: BorderRadius.circular(18),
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
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: PlantixTheme.primaryTint,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: PlantixTheme.primary.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: PlantixTheme.primary,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.science_rounded,
                            color: Colors.white, size: 24),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Tính phân bón NPK & pH/EC',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: PlantixTheme.primaryDark,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${nutritionController.beds.length} loại · Tổng ${nutritionController.totalPlantCount} cây — Công thức NPK & gợi ý phân bón',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: PlantixTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded,
                          color: PlantixTheme.primaryDark),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // 4. Lưới công cụ nhanh 2x2: Kinh tế, Liều lượng phun, Sâu bệnh, Mẹo
              Row(
                children: [
                  Expanded(
                    child: _quickToolTile(
                      icon: Icons.payments_outlined,
                      iconColor: PlantixTheme.primary,
                      tint: PlantixTheme.primaryTint,
                      title: 'Tính kinh tế',
                      subtitle: '4 công cụ · Lưu ${library.recentCalculations.length}/20',
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                FarmEconomicsCalculatorScreen(library: library),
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
                      tint: PlantixTheme.amberTint,
                      title: 'Tính liều lượng',
                      subtitle: 'ml/ha · g/ac · Bình phun',
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                DosageSprayerCalculatorScreen(library: library),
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
                      tint: PlantixTheme.coralTint,
                      title: 'Sâu bệnh hại',
                      subtitle: '${library.diseases.length} bệnh ảnh thực tế',
                      onTap: onOpenLibraryTab,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _quickToolTile(
                      icon: Icons.menu_book_outlined,
                      iconColor: PlantixTheme.skyBlue,
                      tint: PlantixTheme.skyTint,
                      title: 'Mẹo canh tác',
                      subtitle: '${library.tips.length} hướng dẫn nhanh',
                      onTap: () => _showCareTipsSheet(context),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // 5. Thẻ Thời tiết Nông nghiệp Open-Meteo + Cửa sổ phun/tưới
              InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => _showCityPickerSheet(context),
                child: Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: PlantixTheme.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: PlantixTheme.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            weather.rainProbabilityPct >= 55
                                ? Icons.cloudy_snowing
                                : Icons.wb_sunny_rounded,
                            color: weather.rainProbabilityPct >= 55
                                ? PlantixTheme.skyBlue
                                : PlantixTheme.amber,
                            size: 26,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${weather.locationName} · ${weather.temperatureC.toStringAsFixed(0)}°C',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: PlantixTheme.textPrimary,
                                  ),
                                ),
                                Text(
                                  '${weather.conditionVi} · Ẩm ${weather.humidityPct}% · Gió ${weather.windSpeedKmh.toStringAsFixed(0)} km/h',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: PlantixTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          _sprayBadge(weather),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        weather.sprayAdvice,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: PlantixTheme.textSecondary,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
      ),
    );
  }

  Widget _sprayBadge(WeatherAdvisory weather) {
    Color bg = PlantixTheme.primaryTint;
    Color fg = PlantixTheme.primaryDark;
    if (weather.sprayLevel == 'caution') {
      bg = PlantixTheme.amberTint;
      fg = PlantixTheme.amber;
    } else if (weather.sprayLevel == 'bad') {
      bg = PlantixTheme.coralTint;
      fg = PlantixTheme.coral;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        weather.sprayStatus,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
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
          width: 68,
          child: Column(
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: PlantixTheme.surface,
                  shape: BoxShape.circle,
                  border: Border.all(color: PlantixTheme.border, width: 1.5),
                ),
                alignment: Alignment.center,
                child: Text(crop.emoji, style: const TextStyle(fontSize: 28)),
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
        width: 68,
        child: Column(
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: PlantixTheme.primaryTint,
                shape: BoxShape.circle,
                border: Border.all(
                  color: PlantixTheme.primary.withValues(alpha: 0.35),
                ),
              ),
              child: const Icon(Icons.add_rounded,
                  color: PlantixTheme.primary, size: 28),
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
    required Color tint,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: PlantixTheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: PlantixTheme.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: tint,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: PlantixTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 12,
                color: PlantixTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showPickCropsSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: PlantixTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return AnimatedBuilder(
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
                        width: 38,
                        height: 4,
                        decoration: BoxDecoration(
                          color: PlantixTheme.border,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Chọn cây trồng của bạn (${library.crops.length} giống)',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: PlantixTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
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
                          checkmarkColor: PlantixTheme.primary,
                          onSelected: (_) => library.toggleTrackCrop(crop.id),
                        );
                      }).toList(),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  void _showCityPickerSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: PlantixTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: PlantixTheme.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Chọn khu vực xem thời tiết (Open-Meteo)',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: PlantixTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            ...WeatherCity.presets.map((city) {
              final active = library.selectedCity.key == city.key;
              return ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                leading: Icon(
                  Icons.location_on_outlined,
                  color:
                      active ? PlantixTheme.primary : PlantixTheme.textSecondary,
                ),
                title: Text(
                  city.name,
                  style: TextStyle(
                    fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                    color: active
                        ? PlantixTheme.primaryDark
                        : PlantixTheme.textPrimary,
                  ),
                ),
                trailing: active
                    ? const Icon(Icons.check_rounded,
                        color: PlantixTheme.primary)
                    : null,
                onTap: () {
                  Navigator.of(ctx).pop();
                  library.selectCity(city);
                },
              );
            }),
          ],
        );
      },
    );
  }

  void _showCareTipsSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: PlantixTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.7,
          maxChildSize: 0.9,
          builder: (_, sc) {
            return ListView(
              controller: sc,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: PlantixTheme.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Mẹo canh tác nhanh (${library.tips.length})',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                ...library.tips.map(
                  (tip) => Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: PlantixTheme.background,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: tip.tint,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(tip.icon, color: tip.color, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tip.title,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: PlantixTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                tip.details.isNotEmpty
                                    ? tip.details.first
                                    : tip.subtitle,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: PlantixTheme.textSecondary,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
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
          width: 48,
          height: 48,
          decoration: const BoxDecoration(
            color: PlantixTheme.primaryTint,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: PlantixTheme.primary, size: 22),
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
