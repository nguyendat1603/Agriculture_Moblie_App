import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../state/agri_library_controller.dart';
import '../../state/farm_nutrition_controller.dart';
import '../details/crop_detail_screen.dart';
import '../../widgets/mam_xanh_logo.dart';
import '../tools/dosage_sprayer_calculator_screen.dart';
import '../tools/farm_economics_calculator_screen.dart';
import '../tools/nutrition_calculator_screen.dart';
import '../tools/symptom_checker_screen.dart';

/// Tab 4: Cá nhân — Lịch sử chẩn đoán, Công thức đã lưu,
/// Tính toán gần đây, Bệnh đã đánh dấu và công cụ canh tác.
class ProfileTab extends StatelessWidget {
  final FarmNutritionController nutritionController;
  final AgriLibraryController library;
  final VoidCallback onOpenLibraryTab;

  const ProfileTab({
    super.key,
    required this.nutritionController,
    required this.library,
    required this.onOpenLibraryTab,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: library,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: PlantixTheme.background,
          appBar: AppBar(
            title: const Text('Cá nhân'),
          ),
          body: ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              // Compact edge-to-edge farmer header (Flat Settings style)
              Container(
                color: PlantixTheme.surface,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: PlantixTheme.iconBadgeDecoration(
                            fill: PlantixTheme.primaryTint,
                            borderColor: PlantixTheme.primaryBorder,
                            radius: 999,
                          ),
                          child: const Icon(
                            Icons.person_rounded,
                            color: PlantixTheme.primary,
                            size: 25,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Người làm vườn',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.2,
                                  color: PlantixTheme.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  Icon(
                                    library.isBackendOnline
                                        ? Icons.cloud_done_outlined
                                        : Icons.cloud_off_outlined,
                                    size: 13.5,
                                    color: library.isBackendOnline
                                        ? PlantixTheme.emerald
                                        : PlantixTheme.textMuted,
                                  ),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      library.isBackendOnline
                                          ? 'Đã đồng bộ trực tuyến'
                                          : 'Đang dùng ngoại tuyến',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: library.isBackendOnline
                                            ? PlantixTheme.emerald
                                            : PlantixTheme.textMuted,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Divider(height: 1),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _compactStat(
                            value: '${library.trackedCrops.length}',
                            label: 'Loại cây',
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 26,
                          color: PlantixTheme.border,
                        ),
                        Expanded(
                          child: _compactStat(
                            value: '${library.savedRecipes.length}',
                            label: 'Công thức',
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 26,
                          color: PlantixTheme.border,
                        ),
                        Expanded(
                          child: _compactStat(
                            value: '${library.recentCalculations.length}',
                            label: 'Tính toán',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),

              const Padding(
                padding: EdgeInsets.fromLTRB(16, 20, 16, 8),
                child: Text(
                  'DỮ LIỆU ĐÃ LƯU',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                    color: PlantixTheme.textMuted,
                  ),
                ),
              ),

              // Flat edge-to-edge grouped settings section
              const Divider(height: 1),
              Material(
                color: PlantixTheme.surface,
                child: Column(
                  children: [
                    _menuTile(
                      icon: Icons.history_rounded,
                      iconColor: PlantixTheme.primary,
                      badgeFill: PlantixTheme.primaryTint,
                      badgeBorder: PlantixTheme.primaryBorder,
                      title: 'Lịch sử chẩn đoán',
                      subtitle:
                          '${library.diagnosisHistory.length} lần kiểm tra bệnh',
                      onTap: () => _showDiagnosisHistorySheet(context),
                    ),
                    const Divider(indent: 68),
                    _menuTile(
                      icon: Icons.science_outlined,
                      iconColor: PlantixTheme.emerald,
                      badgeFill: PlantixTheme.emeraldTint,
                      badgeBorder: PlantixTheme.emeraldBorder,
                      title: 'Công thức pH & EC đã lưu',
                      subtitle: '${library.savedRecipes.length} công thức',
                      onTap: () => _showSavedRecipesSheet(context),
                    ),
                    const Divider(indent: 68),
                    _menuTile(
                      icon: Icons.receipt_long_outlined,
                      iconColor: PlantixTheme.soilOlive,
                      badgeFill: PlantixTheme.soilOliveTint,
                      badgeBorder: const Color(0xFFDDE0C5),
                      title: 'Tính toán gần đây',
                      subtitle:
                          '${library.recentCalculations.length}/20 kết quả',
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
                    const Divider(indent: 68),
                    _menuTile(
                      icon: Icons.bookmark_outline_rounded,
                      iconColor: PlantixTheme.amber,
                      badgeFill: PlantixTheme.amberTint,
                      badgeBorder: const Color(0xFFF6D8A8),
                      title: 'Bệnh hại đã đánh dấu',
                      subtitle:
                          '${library.bookmarkedDiseaseIds.length} bài đã lưu',
                      onTap: () => _showBookmarksSheet(context),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),

              const Padding(
                padding: EdgeInsets.fromLTRB(16, 20, 16, 8),
                child: Text(
                  'CÔNG CỤ & THÔNG TIN',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                    color: PlantixTheme.textMuted,
                  ),
                ),
              ),

              // Flat edge-to-edge grouped settings section
              const Divider(height: 1),
              Material(
                color: PlantixTheme.surface,
                child: Column(
                  children: [
                    _menuTile(
                      icon: Icons.payments_outlined,
                      iconColor: PlantixTheme.soilOlive,
                      badgeFill: PlantixTheme.soilOliveTint,
                      badgeBorder: const Color(0xFFDDE0C5),
                      title: 'Tính kinh tế & lợi nhuận',
                      subtitle: 'Sản lượng, ngân sách, giá hòa vốn',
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
                    const Divider(indent: 68),
                    _menuTile(
                      icon: Icons.opacity_outlined,
                      iconColor: PlantixTheme.amber,
                      badgeFill: PlantixTheme.amberTint,
                      badgeBorder: const Color(0xFFF6D8A8),
                      title: 'Tính liều lượng & bình phun',
                      subtitle: 'Tổng thuốc, liều mỗi bình, số lần đổ',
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
                    const Divider(indent: 68),
                    _menuTile(
                      icon: Icons.calculate_outlined,
                      iconColor: PlantixTheme.emerald,
                      badgeFill: PlantixTheme.emeraldTint,
                      badgeBorder: PlantixTheme.emeraldBorder,
                      title: 'Tính phân bón NPK & pH/EC',
                      subtitle: 'Pha dinh dưỡng cho nhiều loại cây',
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
                    ),
                    const Divider(indent: 68),
                    _menuTile(
                      icon: Icons.medical_services_outlined,
                      iconColor: PlantixTheme.coral,
                      badgeFill: PlantixTheme.coralTint,
                      badgeBorder: const Color(0xFFF5C6C6),
                      title: 'Chẩn đoán theo triệu chứng',
                      subtitle: 'Tra nhanh dấu hiệu trên cây',
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                SymptomCheckerScreen(library: library),
                          ),
                        );
                      },
                    ),
                    const Divider(indent: 68),
                    _menuTile(
                      icon: Icons.info_outline_rounded,
                      iconColor: PlantixTheme.primary,
                      badgeFill: PlantixTheme.primaryTint,
                      badgeBorder: PlantixTheme.primaryBorder,
                      title: 'Nguồn dữ liệu nông học',
                      subtitle: 'FAO EcoCrop · EPPO · CABI · Open-Meteo',
                      onTap: () {
                        showAboutDialog(
                          context: context,
                          applicationName: 'Mầm Xanh',
                          applicationVersion: '1.0.0',
                          applicationIcon:
                              const MamXanhLogo(size: 48, borderRadius: 12),
                          children: const [
                            Text(
                              'Mầm Xanh tổng hợp dữ liệu 25 cây trồng và 40 sâu bệnh hại từ các nguồn mở FAO EcoCrop, EPPO, CABI PlantwisePlus và Open-Meteo, kèm công cụ tính phân bón NPK, pH/EC, liều lượng phun và kinh tế nông hộ.',
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
            ],
          ),
        );
      },
    );
  }

  Widget _compactStat({
    required String value,
    required String label,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: PlantixTheme.tabularValueStyle(
            fontSize: 16,
            color: PlantixTheme.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: PlantixTheme.textMuted,
          ),
        ),
      ],
    );
  }

  Widget _menuTile({
    required IconData icon,
    required Color iconColor,
    required Color badgeFill,
    required Color badgeBorder,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      leading: Container(
        width: 40,
        height: 40,
        decoration: PlantixTheme.iconBadgeDecoration(
          fill: badgeFill,
          borderColor: badgeBorder,
          radius: 12,
        ),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w700,
          color: PlantixTheme.textPrimary,
        ),
      ),
      subtitle: Text(
        subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: PlantixTheme.textMuted,
        ),
      ),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: PlantixTheme.textMuted,
      ),
      onTap: onTap,
    );
  }

  void _showDiagnosisHistorySheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) {
        final history = library.diagnosisHistory;
        return SafeArea(
          top: false,
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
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
                'Lịch sử chẩn đoán',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                  color: PlantixTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              if (history.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'Bạn chưa thực hiện lần chẩn đoán nào.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: PlantixTheme.textMuted),
                  ),
                )
              else
                ...history.map((rec) {
                  final top = rec.topPrediction;
                  final dis = top != null
                      ? library.findDiseaseById(top.diseaseId)
                      : null;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: PlantixTheme.iconBadgeDecoration(
                        fill: dis?.tintColor ?? PlantixTheme.primaryTint,
                        borderColor: PlantixTheme.border,
                        radius: 12,
                      ),
                      child: Icon(
                        dis?.icon ?? Icons.fact_check_outlined,
                        color: dis?.accentColor ?? PlantixTheme.primary,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      top?.nameVi ?? 'Chưa xác định',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                        color: PlantixTheme.textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      '${rec.cropName} · ${rec.affectedPart} · Độ tin cậy ${top?.confidence.toStringAsFixed(0) ?? 0}%',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: PlantixTheme.textMuted,
                      ),
                    ),
                    onTap: dis != null
                        ? () {
                            Navigator.of(ctx).pop();
                            showDiseaseDetailSheet(
                              context,
                              disease: dis,
                              library: library,
                            );
                          }
                        : null,
                  );
                }),
            ],
          ),
        );
      },
    );
  }

  void _showSavedRecipesSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) {
        return SafeArea(
          top: false,
          child: AnimatedBuilder(
            animation: library,
            builder: (_, __) {
              final recipes = library.savedRecipes;
              return ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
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
                    'Công thức pH & EC đã lưu',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                      color: PlantixTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (recipes.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Text(
                        'Chưa lưu công thức nào. Hãy bấm "Lưu công thức" trong màn hình Tính pH & EC.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: PlantixTheme.textMuted),
                      ),
                    )
                  else
                    ...recipes.map((r) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(13),
                        decoration: PlantixTheme.sageCardDecoration(radius: 16),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    r.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                      color: PlantixTheme.primaryDark,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${r.totalPlants} cây · ${r.timeLabel} · pH ${r.ph.toStringAsFixed(2)} · EC ${r.ec.toStringAsFixed(2)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: PlantixTheme.tabularValueStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: PlantixTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Xóa công thức',
                              onPressed: () =>
                                  library.deleteNutritionRecipe(r.id),
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 20,
                                color: PlantixTheme.textMuted,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              );
            },
          ),
        );
      },
    );
  }

  void _showBookmarksSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) {
        final saved = library.diseases
            .where((d) => library.isDiseaseBookmarked(d.id))
            .toList();
        return SafeArea(
          top: false,
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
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
                'Bệnh hại đã đánh dấu',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                  color: PlantixTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              if (saved.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'Chưa đánh dấu bệnh nào. Bấm biểu tượng dấu trang trong Thư viện để lưu.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: PlantixTheme.textMuted),
                  ),
                )
              else
                ...saved.map((d) {
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      width: 40,
                      height: 40,
                      decoration: PlantixTheme.iconBadgeDecoration(
                        fill: d.tintColor,
                        borderColor: PlantixTheme.border,
                        radius: 12,
                      ),
                      child: Icon(d.icon, color: d.accentColor, size: 20),
                    ),
                    title: Text(
                      d.nameVi,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                        color: PlantixTheme.textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      d.shortSymptom,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: PlantixTheme.textMuted,
                      ),
                    ),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      showDiseaseDetailSheet(
                        context,
                        disease: d,
                        library: library,
                      );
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
