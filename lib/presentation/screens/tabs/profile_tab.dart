import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../state/agri_library_controller.dart';
import '../../state/farm_nutrition_controller.dart';
import '../../widgets/mam_xanh_logo.dart';
import '../../widgets/tactile_3d/tactile_3d.dart';
import '../details/crop_detail_screen.dart';
import '../tools/dosage_sprayer_calculator_screen.dart';
import '../tools/farm_economics_calculator_screen.dart';
import '../tools/nutrition_calculator_screen.dart';
import '../tools/symptom_checker_screen.dart';

/// Tab 5: Cá nhân — Hồ sơ nông hộ, Dữ liệu đã lưu và Công cụ (Soft 3D Clay).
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
        final online = library.isBackendOnline;
        return Scaffold(
          backgroundColor: PlantixTheme.background,
          appBar: AppBar(
            title: const Text('Cá nhân'),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              // 1. Farmer Summary Clay3DCard
              StaggeredFadeSlide(
                index: 0,
                child: Clay3DCard(
                  elevated: true,
                  borderRadius: 24,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Clay3DIcon(
                            'farm_plot_3d.png',
                            size: 50,
                            circular: true,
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
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.25,
                                    color: PlantixTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: online
                                        ? PlantixTheme.emeraldTint
                                        : PlantixTheme.surfaceSubtle,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: online
                                          ? PlantixTheme.emeraldBorder
                                          : PlantixTheme.border,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        online
                                            ? Icons.cloud_done_rounded
                                            : Icons.cloud_off_rounded,
                                        size: 13,
                                        color: online
                                            ? PlantixTheme.emerald
                                            : PlantixTheme.textMuted,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        online ? 'Trực tuyến' : 'Ngoại tuyến',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: online
                                              ? PlantixTheme.emerald
                                              : PlantixTheme.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const Divider(height: 1),
                      const SizedBox(height: 12),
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
                            height: 28,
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
                            height: 28,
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
              ),

              const Padding(
                padding: EdgeInsets.fromLTRB(4, 20, 4, 8),
                child: Text(
                  'ĐÃ LƯU',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: PlantixTheme.textMuted,
                  ),
                ),
              ),

              // 2. Saved Data Clay3DCard group
              StaggeredFadeSlide(
                index: 1,
                child: Clay3DCard(
                  borderRadius: 22,
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      _TactileSettingsRow(
                        leading: _iconBadge(
                          icon: Icons.history_rounded,
                          iconColor: PlantixTheme.primary,
                          fill: PlantixTheme.primaryTint,
                          border: PlantixTheme.primaryBorder,
                        ),
                        title: 'Lịch sử chẩn đoán',
                        trailingBadge: '${library.diagnosisHistory.length}',
                        onTap: () => _showDiagnosisHistorySheet(context),
                      ),
                      const Divider(indent: 64, endIndent: 14),
                      _TactileSettingsRow(
                        leading: _iconBadge(
                          icon: Icons.science_outlined,
                          iconColor: PlantixTheme.emerald,
                          fill: PlantixTheme.emeraldTint,
                          border: PlantixTheme.emeraldBorder,
                        ),
                        title: 'Công thức pH & EC',
                        trailingBadge: '${library.savedRecipes.length}',
                        onTap: () => _showSavedRecipesSheet(context),
                      ),
                      const Divider(indent: 64, endIndent: 14),
                      _TactileSettingsRow(
                        leading: _iconBadge(
                          icon: Icons.receipt_long_outlined,
                          iconColor: PlantixTheme.soilOlive,
                          fill: PlantixTheme.soilOliveTint,
                          border: const Color(0xFFDDE0C5),
                        ),
                        title: 'Tính toán gần đây',
                        trailingBadge:
                            '${library.recentCalculations.length}/20',
                        onTap: () {
                          Navigator.of(context).push(
                            SmoothPageRoute<void>(
                              builder: (_) => FarmEconomicsCalculatorScreen(
                                library: library,
                              ),
                            ),
                          );
                        },
                      ),
                      const Divider(indent: 64, endIndent: 14),
                      _TactileSettingsRow(
                        leading: _iconBadge(
                          icon: Icons.bookmark_outline_rounded,
                          iconColor: PlantixTheme.amber,
                          fill: PlantixTheme.amberTint,
                          border: const Color(0xFFF6D8A8),
                        ),
                        title: 'Bệnh đã đánh dấu',
                        trailingBadge: '${library.bookmarkedDiseaseIds.length}',
                        onTap: () => _showBookmarksSheet(context),
                      ),
                    ],
                  ),
                ),
              ),

              const Padding(
                padding: EdgeInsets.fromLTRB(4, 20, 4, 8),
                child: Text(
                  'CÔNG CỤ',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: PlantixTheme.textMuted,
                  ),
                ),
              ),

              // 3. Tools Clay3DCard group
              StaggeredFadeSlide(
                index: 2,
                child: Clay3DCard(
                  borderRadius: 22,
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      _TactileSettingsRow(
                        leading: const Clay3DIcon(
                          'economics_3d.png',
                          size: 38,
                          borderRadius: 12,
                        ),
                        title: 'Kinh tế & lợi nhuận',
                        onTap: () {
                          Navigator.of(context).push(
                            SmoothPageRoute<void>(
                              builder: (_) => FarmEconomicsCalculatorScreen(
                                library: library,
                              ),
                            ),
                          );
                        },
                      ),
                      const Divider(indent: 64, endIndent: 14),
                      _TactileSettingsRow(
                        leading: const Clay3DIcon(
                          'sprayer_3d.png',
                          size: 38,
                          borderRadius: 12,
                        ),
                        title: 'Liều lượng & bình phun',
                        onTap: () {
                          Navigator.of(context).push(
                            SmoothPageRoute<void>(
                              builder: (_) => DosageSprayerCalculatorScreen(
                                library: library,
                              ),
                            ),
                          );
                        },
                      ),
                      const Divider(indent: 64, endIndent: 14),
                      _TactileSettingsRow(
                        leading: const Clay3DIcon(
                          'fertilizer_npk_3d.png',
                          size: 38,
                          borderRadius: 12,
                        ),
                        title: 'Phân bón NPK & pH/EC',
                        onTap: () {
                          Navigator.of(context).push(
                            SmoothPageRoute<void>(
                              builder: (_) => NutritionCalculatorScreen(
                                controller: nutritionController,
                                library: library,
                              ),
                            ),
                          );
                        },
                      ),
                      const Divider(indent: 64, endIndent: 14),
                      _TactileSettingsRow(
                        leading: const Clay3DIcon(
                          'leaf_scan_3d.png',
                          size: 38,
                          borderRadius: 12,
                        ),
                        title: 'Chẩn đoán triệu chứng',
                        onTap: () {
                          Navigator.of(context).push(
                            SmoothPageRoute<void>(
                              builder: (_) =>
                                  SymptomCheckerScreen(library: library),
                            ),
                          );
                        },
                      ),
                      const Divider(indent: 64, endIndent: 14),
                      _TactileSettingsRow(
                        leading: _iconBadge(
                          icon: Icons.info_outline_rounded,
                          iconColor: PlantixTheme.primary,
                          fill: PlantixTheme.primaryTint,
                          border: PlantixTheme.primaryBorder,
                        ),
                        title: 'Nguồn dữ liệu',
                        trailingText: 'FAO · EPPO · CABI',
                        onTap: () {
                          showAboutDialog(
                            context: context,
                            applicationName: 'Mầm Xanh',
                            applicationVersion: '1.0.0',
                            applicationIcon:
                                const MamXanhLogo(size: 48, borderRadius: 12),
                            children: const [
                              Text(
                                'Dữ liệu 25 cây trồng & 40 sâu bệnh từ FAO EcoCrop, EPPO, CABI PlantwisePlus và Open-Meteo.',
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _iconBadge({
    required IconData icon,
    required Color iconColor,
    required Color fill,
    required Color border,
  }) {
    return Container(
      width: 38,
      height: 38,
      decoration: PlantixTheme.iconBadgeDecoration(
        fill: fill,
        borderColor: border,
        radius: 12,
      ),
      child: Icon(icon, color: iconColor, size: 19),
    );
  }

  Widget _compactStat({
    required String value,
    required String label,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SmoothMetricText(
          value,
          textAlign: TextAlign.center,
          style: PlantixTheme.tabularValueStyle(
            fontSize: 18,
            color: PlantixTheme.primary,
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
                    'Chưa có lần chẩn đoán nào.',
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
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Clay3DCard(
                      borderRadius: 16,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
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
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: PlantixTheme.iconBadgeDecoration(
                              fill: dis?.tintColor ?? PlantixTheme.primaryTint,
                              borderColor: PlantixTheme.border,
                              radius: 12,
                            ),
                            child: Icon(
                              dis?.icon ?? Icons.fact_check_outlined,
                              color: dis?.accentColor ?? PlantixTheme.primary,
                              size: 19,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  top?.nameVi ?? 'Chưa xác định',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: PlantixTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${rec.cropName} · ${rec.affectedPart} · ${top?.confidence.toStringAsFixed(0) ?? 0}%',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: PlantixTheme.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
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
                        'Chưa lưu công thức nào.',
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
                                      fontWeight: FontWeight.w800,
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
                            const SizedBox(width: 8),
                            Tactile3DIconButton(
                              tooltip: 'Xóa công thức',
                              size: 34,
                              iconSize: 18,
                              lipHeight: 2.5,
                              icon: Icons.delete_outline_rounded,
                              customIconColor: PlantixTheme.coral,
                              onPressed: () =>
                                  library.deleteNutritionRecipe(r.id),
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
                'Bệnh đã đánh dấu',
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
                    'Chưa đánh dấu bệnh nào.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: PlantixTheme.textMuted),
                  ),
                )
              else
                ...saved.map((d) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Clay3DCard(
                      borderRadius: 16,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        showDiseaseDetailSheet(
                          context,
                          disease: d,
                          library: library,
                        );
                      },
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: PlantixTheme.iconBadgeDecoration(
                              fill: d.tintColor,
                              borderColor: PlantixTheme.border,
                              radius: 12,
                            ),
                            child: Icon(d.icon, color: d.accentColor, size: 19),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  d.nameVi,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: PlantixTheme.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  d.shortSymptom,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: PlantixTheme.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: PlantixTheme.textMuted,
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
        );
      },
    );
  }
}

class _TactileSettingsRow extends StatefulWidget {
  final Widget leading;
  final String title;
  final String? trailingBadge;
  final String? trailingText;
  final VoidCallback onTap;

  const _TactileSettingsRow({
    required this.leading,
    required this.title,
    this.trailingBadge,
    this.trailingText,
    required this.onTap,
  });

  @override
  State<_TactileSettingsRow> createState() => _TactileSettingsRowState();
}

class _TactileSettingsRowState extends State<_TactileSettingsRow> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) {
          HapticFeedback.selectionClick();
          setState(() => _pressed = true);
        },
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: PlantixTheme.pressDuration,
          curve: PlantixTheme.smoothCurve,
          color: _pressed
              ? PlantixTheme.surfaceSubtle.withValues(alpha: 0.75)
              : Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: AnimatedScale(
            scale: _pressed ? 0.985 : 1.0,
            duration: PlantixTheme.pressDuration,
            curve: PlantixTheme.smoothCurve,
            child: Row(
              children: [
                widget.leading,
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: PlantixTheme.textPrimary,
                    ),
                  ),
                ),
                if (widget.trailingBadge != null) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3.5,
                    ),
                    decoration: BoxDecoration(
                      color: PlantixTheme.surfaceSubtle,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: PlantixTheme.border),
                    ),
                    child: SmoothMetricText(
                      widget.trailingBadge!,
                      style: PlantixTheme.tabularValueStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: PlantixTheme.textSecondary,
                      ),
                    ),
                  ),
                ] else if (widget.trailingText != null) ...[
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 112),
                    child: Text(
                      widget.trailingText!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: PlantixTheme.textMuted,
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 4),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 19,
                  color: PlantixTheme.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
