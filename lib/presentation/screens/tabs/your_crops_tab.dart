import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../data/models/agri_models.dart';
import '../../state/agri_library_controller.dart';
import '../../state/farm_nutrition_controller.dart';
import '../details/crop_detail_screen.dart';
import '../../widgets/mam_xanh_logo.dart';
import '../../widgets/tactile_3d/clay_3d_card.dart';
import '../../widgets/tactile_3d/liquid_glass_progress_bar.dart';
import '../../widgets/tactile_3d/liquid_glass_surface.dart';
import '../tools/cultivation_tips_screen.dart';
import '../tools/dosage_sprayer_calculator_screen.dart';
import '../tools/farm_economics_calculator_screen.dart';
import '../tools/news_screen.dart';
import '../tools/nutrition_calculator_screen.dart';
import '../tools/symptom_checker_screen.dart';

/// Tab 1: Cây trồng (Home) — Thời tiết nông vụ, Vườn cây theo dõi,
/// Chẩn đoán nhanh và bộ công cụ canh tác theo ngôn ngữ Enfarm × AgroLib Fusion.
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
                  MamXanhLogo(size: 32, borderRadius: 9),
                  SizedBox(width: 9),
                  Text('Mầm Xanh'),
                ],
              ),
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: IconButton(
                    tooltip: 'Chọn cây trồng',
                    style: IconButton.styleFrom(
                      backgroundColor: PlantixTheme.surface,
                      foregroundColor: PlantixTheme.primary,
                      side: const BorderSide(color: PlantixTheme.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () => _showPickCropsSheet(context),
                    icon: const Icon(Icons.tune_rounded, size: 20),
                  ),
                ),
              ],
            ),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 32),
              children: [
                // 1. Compact Weather & Spray Banner
                _buildWeatherHero(context, weather),

                const SizedBox(height: 18),

                // 2. Borderless Quick Action Bar (4 squircle icon buttons)
                _buildQuickActionBar(context),

                const SizedBox(height: 22),

                // 3. Vườn cây của bạn (Horizontal Carousel)
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Vườn cây của bạn',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                          color: PlantixTheme.textPrimary,
                        ),
                      ),
                    ),
                    TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: PlantixTheme.emerald,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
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
                const SizedBox(height: 10),
                SizedBox(
                  height: 88,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      ...myCrops.map((crop) => _cropAvatar(context, crop)),
                      _addCropAvatar(context),
                    ],
                  ),
                ),

                // 3.5. Tiến trình sinh trưởng theo tuần (ống nước thủy tinh sóng sánh)
                if (library.trackedCrops.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  _buildTrackedWeeklyProgressCard(context),
                ],

                const SizedBox(height: 18),

                // 4. Focused Liquid-Green Highlight Card: Tính phân bón NPK & pH/EC
                Clay3DCard(
                  isLiquidGreen: true,
                  liquidTone: LiquidGlassTone.light,
                  enableLiquidBlur: false,
                  borderRadius: 20,
                  padding: const EdgeInsets.all(16),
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
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: PlantixTheme.iconBadgeDecoration(
                          fill: Colors.white.withValues(alpha: 0.78),
                          borderColor: PlantixTheme.liquidGreenBorder,
                          radius: 14,
                        ),
                        child: const Icon(
                          Icons.science_rounded,
                          color: PlantixTheme.emerald,
                          size: 23,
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
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: PlantixTheme.primaryDark,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${nutritionController.beds.length} loại cây · ${nutritionController.totalPlantCount} cây · Tối ưu dinh dưỡng',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: PlantixTheme.tabularValueStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: PlantixTheme.textPrimary,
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

                if (library.newsArticles.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  _buildNewsSection(context),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildNewsSection(BuildContext context) {
    final previewArticles = library.newsArticles.take(3).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Tin tức nông vụ',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                  color: PlantixTheme.textPrimary,
                ),
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: PlantixTheme.emerald,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => NewsScreen(library: library),
                  ),
                );
              },
              child: const Text(
                'Xem tất cả',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ...List.generate(previewArticles.length, (index) {
          final article = previewArticles[index];
          return Column(
            children: [
              _buildCompactNewsRow(context, article),
              if (index < previewArticles.length - 1)
                const Divider(height: 1, color: PlantixTheme.border),
            ],
          );
        }),
      ],
    );
  }

  Widget _buildCompactNewsRow(BuildContext context, AgriNewsArticle article) {
    Color categoryColor = PlantixTheme.primary;
    if (article.category == 'Giá nông sản') {
      categoryColor = PlantixTheme.emerald;
    } else if (article.category == 'Cảnh báo dịch hại') {
      categoryColor = PlantixTheme.coral;
    } else if (article.category == 'Thời tiết mùa vụ') {
      categoryColor = PlantixTheme.skyBlue;
    }

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => NewsDetailScreen(
              article: article,
              library: library,
            ),
          ),
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    article.category.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.3,
                      color: categoryColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    article.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      height: 1.3,
                      letterSpacing: -0.15,
                      color: PlantixTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${article.source} · ${article.readMinutes} phút đọc',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: PlantixTheme.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 76,
                height: 76,
                child: Image.asset(
                  article.localImageAsset,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    color: PlantixTheme.sageBg,
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.article_outlined,
                      color: PlantixTheme.primary,
                      size: 24,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTrackedWeeklyProgressCard(BuildContext context) {
    final rows = <(UserTrackedCrop, AgriCrop)>[];
    for (final tracked in library.trackedCrops) {
      final crop = library.findCropById(tracked.cropId);
      if (crop != null) {
        rows.add((tracked, crop));
      }
      if (rows.length >= 3) break;
    }
    if (rows.isEmpty) return const SizedBox.shrink();

    return Clay3DCard(
      borderRadius: 20,
      padding: const EdgeInsets.fromLTRB(15, 13, 15, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Flexible(
                child: LiquidGlassSurface.badge(
                  tone: LiquidGlassTone.light,
                  padding: EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.water_drop_rounded,
                        size: 13,
                        color: PlantixTheme.primary,
                      ),
                      SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          'Tiến trình các tuần',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: PlantixTheme.primaryDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${library.trackedCrops.length} cây đang trồng',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: PlantixTheme.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            _buildTrackedCropProgressRow(context, rows[i].$1, rows[i].$2),
          ],
        ],
      ),
    );
  }

  Widget _buildTrackedCropProgressRow(
    BuildContext context,
    UserTrackedCrop tracked,
    AgriCrop crop,
  ) {
    final maxDays = math.max(1, crop.cycleDaysMax);
    final totalWeeks = math.max(1, (maxDays / 7).ceil());
    final currentWeek =
        (((tracked.ageDays - 1) ~/ 7) + 1).clamp(1, totalWeeks);
    final progress = (tracked.ageDays / maxDays).clamp(0.06, 1.0);
    final stage = crop.stageForAgeDays(tracked.ageDays);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => CropDetailScreen(crop: crop, library: library),
          ),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LiquidGlassProgressBar(
            progress: progress,
            height: 17,
            leadingLabel: '${crop.emoji} ${crop.nameVi} · ${stage.title}',
            trailingLabel: 'Tuần $currentWeek/$totalWeeks',
            showPercentage: true,
          ),
        ],
      ),
    );
  }

  Widget _buildWeatherHero(BuildContext context, WeatherAdvisory weather) {
    Color sprayDot = PlantixTheme.liquidJade;
    if (weather.sprayLevel == 'caution') {
      sprayDot = PlantixTheme.amberAccent;
    } else if (weather.sprayLevel == 'bad') {
      sprayDot = const Color(0xFFFF6B6B);
    }

    return LiquidGlassSurface(
      borderRadius: 22,
      padding: const EdgeInsets.all(16),
      tone: LiquidGlassTone.deep,
      elevated: true,
      waveIntensity: weather.rainProbabilityPct >= 55 ? 1.4 : 1.0,
      onTap: () => _showCityPickerSheet(context),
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
                  decoration: PlantixTheme.glassPillDecoration(),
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
                          style: PlantixTheme.pillTextStyle(
                            color: Colors.white,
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
              const SizedBox(width: 8),
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: PlantixTheme.glassPillDecoration(),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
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
                          style: PlantixTheme.pillTextStyle(
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                '${weather.temperatureC.toStringAsFixed(0)}°C',
                style: PlantixTheme.tabularValueStyle(
                  fontSize: 38,
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ).copyWith(height: 1.0, letterSpacing: -1),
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
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Độ ẩm ${weather.humidityPct}% · Gió ${weather.windSpeedKmh.toStringAsFixed(0)} km/h',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.90),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                weather.rainProbabilityPct >= 55
                    ? Icons.cloudy_snowing
                    : Icons.wb_sunny_rounded,
                color: weather.rainProbabilityPct >= 55
                    ? const Color(0xFFBAE6FD)
                    : PlantixTheme.amberAccent,
                size: 34,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            height: 1,
            color: Colors.white.withValues(alpha: 0.22),
          ),
          const SizedBox(height: 10),
          Text(
            weather.sprayAdvice,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: Colors.white.withValues(alpha: 0.95),
              height: 1.38,
            ),
          ),
        ],
      ),
    );
  }

  Widget _cropAvatar(BuildContext context, AgriCrop crop) {
    return Padding(
      padding: const EdgeInsets.only(right: 12),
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
                  border: Border.all(color: PlantixTheme.border, width: 1),
                  boxShadow: PlantixTheme.cardShadow,
                ),
                alignment: Alignment.center,
                child: Text(crop.emoji, style: const TextStyle(fontSize: 26)),
              ),
              const SizedBox(height: 6),
              Text(
                crop.nameVi,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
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
              decoration: BoxDecoration(
                gradient: PlantixTheme.liquidGreenGlassGradient,
                shape: BoxShape.circle,
                border: Border.all(
                  color: PlantixTheme.liquidGreenBorder,
                  width: 1.15,
                ),
                boxShadow: PlantixTheme.liquidGreenShadows(),
              ),
              child: const Icon(
                Icons.add_rounded,
                color: PlantixTheme.primaryDark,
                size: 25,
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
                fontWeight: FontWeight.w700,
                color: PlantixTheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActionBar(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _quickActionItem(
            icon: Icons.medical_services_outlined,
            iconColor: PlantixTheme.coral,
            fillColor: PlantixTheme.coralTint,
            label: 'Kiểm tra\nbệnh',
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SymptomCheckerScreen(library: library),
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _quickActionItem(
            icon: Icons.payments_outlined,
            iconColor: PlantixTheme.soilOlive,
            fillColor: PlantixTheme.soilOliveTint,
            label: 'Tính\nkinh tế',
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
        const SizedBox(width: 8),
        Expanded(
          child: _quickActionItem(
            icon: Icons.opacity_outlined,
            iconColor: PlantixTheme.amber,
            fillColor: PlantixTheme.amberTint,
            label: 'Tính liều\nlượng',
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
        const SizedBox(width: 8),
        Expanded(
          child: _quickActionItem(
            icon: Icons.menu_book_outlined,
            iconColor: PlantixTheme.emerald,
            fillColor: PlantixTheme.emeraldTint,
            label: 'Mẹo\ncanh tác',
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => CultivationTipsScreen(library: library),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _quickActionItem({
    required IconData icon,
    required Color iconColor,
    required Color fillColor,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: fillColor,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(icon, color: iconColor, size: 24),
            ),
            const SizedBox(height: 7),
            Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                height: 1.22,
                color: PlantixTheme.textPrimary,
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
                            color: PlantixTheme.inputBorder,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Chọn cây trồng (${library.crops.length})',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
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
                            selectedColor: PlantixTheme.emeraldTint,
                            backgroundColor: PlantixTheme.surfaceSubtle,
                            checkmarkColor: PlantixTheme.primaryDark,
                            labelStyle: TextStyle(
                              fontSize: 13,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w600,
                              color: selected
                                  ? PlantixTheme.primaryDark
                                  : PlantixTheme.textSecondary,
                            ),
                            side: BorderSide(
                              color: selected
                                  ? PlantixTheme.emeraldBorder
                                  : PlantixTheme.inputBorder,
                            ),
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
                    color: PlantixTheme.inputBorder,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Chọn khu vực thời tiết',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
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
                  selectedTileColor: PlantixTheme.sageBg,
                  leading: Icon(
                    Icons.location_on_outlined,
                    color: active
                        ? PlantixTheme.primary
                        : PlantixTheme.textMuted,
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
                          color: PlantixTheme.emerald,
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
