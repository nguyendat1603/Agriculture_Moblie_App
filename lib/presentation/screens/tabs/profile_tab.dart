import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../state/agri_library_controller.dart';
import '../../state/farm_nutrition_controller.dart';
import '../details/crop_detail_screen.dart';
import '../tools/dosage_sprayer_calculator_screen.dart';
import '../tools/farm_economics_calculator_screen.dart';
import '../tools/nutrition_calculator_screen.dart';
import '../tools/symptom_checker_screen.dart';

/// Tab 4: Cá nhân (You) — quản lý Lịch sử chẩn đoán, Công thức pH/EC đã lưu,
/// Bệnh đã đánh dấu và trạng thái kết nối REST API / Ngoại tuyến.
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
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              // Thẻ hồ sơ gọn
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: PlantixTheme.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: PlantixTheme.border),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: const BoxDecoration(
                        color: PlantixTheme.primaryTint,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.person_rounded,
                          color: PlantixTheme.primary, size: 30),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Người làm vườn',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: PlantixTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Theo dõi ${library.trackedCrops.length} loại · ${library.totalTrackedPlants} cây',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: PlantixTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: library.isBackendOnline
                                  ? PlantixTheme.primaryTint
                                  : PlantixTheme.background,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              library.isBackendOnline
                                  ? '● REST API đã đồng bộ'
                                  : '● Chế độ Ngoại tuyến (Offline-First)',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: library.isBackendOnline
                                    ? PlantixTheme.primaryDark
                                    : PlantixTheme.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Dữ liệu cá nhân đã lưu
              Material(
                color: PlantixTheme.surface,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: const BorderSide(color: PlantixTheme.border),
                ),
                child: Column(
                  children: [
                    _menuTile(
                      icon: Icons.history_rounded,
                      title: 'Lịch sử chẩn đoán',
                      subtitle: '${library.diagnosisHistory.length} lần kiểm tra bệnh',
                      onTap: () => _showDiagnosisHistorySheet(context),
                    ),
                    const Divider(indent: 56),
                    _menuTile(
                      icon: Icons.science_outlined,
                      title: 'Công thức pH & EC đã lưu',
                      subtitle: '${library.savedRecipes.length} công thức theo số lượng cây',
                      onTap: () => _showSavedRecipesSheet(context),
                    ),
                    const Divider(indent: 56),
                    _menuTile(
                      icon: Icons.receipt_long_outlined,
                      title: 'Tính toán gần đây',
                      subtitle:
                          '${library.recentCalculations.length}/20 kết quả kinh tế & liều lượng',
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                FarmEconomicsCalculatorScreen(library: library),
                          ),
                        );
                      },
                    ),
                    const Divider(indent: 56),
                    _menuTile(
                      icon: Icons.bookmark_outline_rounded,
                      title: 'Bệnh hại đã đánh dấu',
                      subtitle:
                          '${library.bookmarkedDiseaseIds.length} bài lưu ngoại tuyến',
                      onTap: () => _showBookmarksSheet(context),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // Công cụ nhanh & Thông tin nguồn dữ liệu mở
              Material(
                color: PlantixTheme.surface,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: const BorderSide(color: PlantixTheme.border),
                ),
                child: Column(
                  children: [
                    _menuTile(
                      icon: Icons.payments_outlined,
                      title: 'Tính kinh tế & lợi nhuận',
                      subtitle: 'Sản lượng cần đạt · Ngân sách · Giá hòa vốn',
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                FarmEconomicsCalculatorScreen(library: library),
                          ),
                        );
                      },
                    ),
                    const Divider(indent: 56),
                    _menuTile(
                      icon: Icons.opacity_outlined,
                      title: 'Tính liều lượng & bình phun',
                      subtitle: 'Tổng sản phẩm · Liều mỗi bình · Số lần đổ',
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                DosageSprayerCalculatorScreen(library: library),
                          ),
                        );
                      },
                    ),
                    const Divider(indent: 56),
                    _menuTile(
                      icon: Icons.calculate_outlined,
                      title: 'Mở công cụ tính pH & EC chung',
                      subtitle: 'Gợi ý pha theo số lượng cây',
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
                    const Divider(indent: 56),
                    _menuTile(
                      icon: Icons.medical_services_outlined,
                      title: 'Chẩn đoán theo triệu chứng',
                      subtitle: 'Kiểm tra bệnh không cần chụp ảnh',
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) =>
                                SymptomCheckerScreen(library: library),
                          ),
                        );
                      },
                    ),
                    const Divider(indent: 56),
                    _menuTile(
                      icon: Icons.info_outline_rounded,
                      title: 'Nguồn dữ liệu mở & REST API',
                      subtitle: 'FAO EcoCrop · EPPO · CABI · Open-Meteo',
                      onTap: () {
                        showAboutDialog(
                          context: context,
                          applicationName: 'AgroLib',
                          applicationVersion: '1.0.0',
                          children: const [
                            Text(
                              'Ứng dụng thư viện nông học (25 cây trồng, 40 sâu bệnh, 12 mẹo) sử dụng 100% nguồn dữ liệu mở hợp pháp (FAO EcoCrop, EPPO, CABI PlantwisePlus, Open-Meteo) kết hợp công cụ tính pH & EC chung theo số lượng cây.',
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _menuTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: PlantixTheme.primaryTint,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: PlantixTheme.primary, size: 20),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w700,
          color: PlantixTheme.textPrimary,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(
          fontSize: 12,
          color: PlantixTheme.textSecondary,
        ),
      ),
      trailing:
          const Icon(Icons.chevron_right_rounded, color: PlantixTheme.textMuted),
      onTap: onTap,
    );
  }

  void _showDiagnosisHistorySheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: PlantixTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final history = library.diagnosisHistory;
        return ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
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
              'Lịch sử chẩn đoán',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            if (history.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  'Bạn chưa thực hiện lần chẩn đoán nào.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: PlantixTheme.textSecondary),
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
                  leading: CircleAvatar(
                    backgroundColor:
                        dis?.tintColor ?? PlantixTheme.primaryTint,
                    child: Icon(
                      dis?.icon ?? Icons.fact_check_outlined,
                      color: dis?.accentColor ?? PlantixTheme.primary,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    top?.nameVi ?? 'Chưa xác định',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  subtitle: Text(
                    '${rec.cropName} · ${rec.affectedPart} · Độ tin cậy ${top?.confidence.toStringAsFixed(0) ?? 0}%',
                    style: const TextStyle(fontSize: 12),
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
        );
      },
    );
  }

  void _showSavedRecipesSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: PlantixTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return AnimatedBuilder(
          animation: library,
          builder: (_, __) {
            final recipes = library.savedRecipes;
            return ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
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
                  'Công thức pH & EC đã lưu',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                if (recipes.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'Chưa lưu công thức nào. Hãy bấm "Lưu công thức" trong màn hình Tính pH & EC chung.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: PlantixTheme.textSecondary),
                    ),
                  )
                else
                  ...recipes.map((r) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: PlantixTheme.background,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  r.title,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${r.totalPlants} cây · ${r.timeLabel} · pH ${r.ph.toStringAsFixed(2)} · EC ${r.ec.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: PlantixTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () =>
                                library.deleteNutritionRecipe(r.id),
                            icon: const Icon(Icons.delete_outline_rounded,
                                size: 20, color: PlantixTheme.textMuted),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            );
          },
        );
      },
    );
  }

  void _showBookmarksSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: PlantixTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final saved = library.diseases
            .where((d) => library.isDiseaseBookmarked(d.id))
            .toList();
        return ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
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
              'Bệnh hại đã đánh dấu',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            if (saved.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  'Chưa đánh dấu bệnh nào. Bấm biểu tượng dấu trang trong Thư viện để lưu ngoại tuyến.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: PlantixTheme.textSecondary),
                ),
              )
            else
              ...saved.map((d) {
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    backgroundColor: d.tintColor,
                    child: Icon(d.icon, color: d.accentColor, size: 20),
                  ),
                  title: Text(d.nameVi,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 14)),
                  subtitle: Text(d.shortSymptom,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12)),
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
        );
      },
    );
  }
}
