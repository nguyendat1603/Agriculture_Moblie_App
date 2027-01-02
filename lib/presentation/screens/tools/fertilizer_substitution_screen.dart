import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../data/models/agri_models.dart';
import '../../../data/models/farm_plot_models.dart';
import '../../../domain/services/agri_ai_agent_service.dart';
import '../../../domain/services/fertilizer_substitution_service.dart';
import '../../state/agri_library_controller.dart';
import '../../state/farm_plot_controller.dart';
import '../../widgets/scientific_source_badge.dart';
import '../../widgets/tactile_3d/tactile_3d.dart';

/// Công cụ **Quy đổi & Thay thế phân bón sẵn có tại nhà** theo ngôn ngữ Soft 3D Clay AgriLib.
///
/// Cho phép nông dân tự động lấy nhu cầu tổng N-P-K từ mảnh vườn đang chọn
/// (thông qua `AgriAiAgentService.analyzePlot`) hoặc nhập N-P-K thủ công, chọn các loại phân
/// sẵn có trong kho nhà (kèm thêm công thức N-P-K% tự nhập), và giải bài toán NNLS nội bộ 0đ
/// để ra khối lượng phối trộn tối ưu, ước tính chi phí, cảnh báo an toàn và liên kết kiểm tra tương kỵ.
class FertilizerSubstitutionScreen extends StatefulWidget {
  final AgriLibraryController library;
  final FarmPlotController? farmController;
  final double? initialTargetN;
  final double? initialTargetP;
  final double? initialTargetK;
  final void Function(List<String> fertilizerIds)? onOpenTankMix;

  const FertilizerSubstitutionScreen({
    super.key,
    required this.library,
    this.farmController,
    this.initialTargetN,
    this.initialTargetP,
    this.initialTargetK,
    this.onOpenTankMix,
  });

  @override
  State<FertilizerSubstitutionScreen> createState() =>
      _FertilizerSubstitutionScreenState();
}

class _FertilizerSubstitutionScreenState
    extends State<FertilizerSubstitutionScreen> {
  static const FertilizerSubstitutionService _service =
      FertilizerSubstitutionService();
  static const AgriAiAgentService _aiService = AgriAiAgentService();

  late bool _useActivePlot;
  bool _showMarketCatalog = false;
  bool _showSafetyCapField = false;
  String? _validationError;

  final ScrollController _scrollController = ScrollController();
  final GlobalKey _resultCardKey = GlobalKey();

  late final TextEditingController _targetNCtrl;
  late final TextEditingController _targetPCtrl;
  late final TextEditingController _targetKCtrl;
  final TextEditingController _maxTotalGramsCtrl = TextEditingController();

  final Set<String> _selectedIds = {
    'ure_46_0_0',
    'super_lan_0_16_0',
    'kali_do_kcl',
  };
  final List<HomeFertilizerOption> _customFertilizers = [];
  int _customCounter = 0;

  // Cache nhẹ cho báo cáo phân tích mảnh vườn tránh chạy lại OT khi không đổi ruộng
  String? _cachedPlotCacheKey;
  AiFarmReport? _cachedPlotReport;

  static const _manualQuickTargets = [
    (label: 'Rau ăn lá (200-80-100g)', n: 200.0, p: 80.0, k: 100.0),
    (label: 'Ra hoa (80-160-200g)', n: 80.0, p: 160.0, k: 200.0),
    (label: 'Nuôi trái (120-100-240g)', n: 120.0, p: 100.0, k: 240.0),
  ];

  @override
  void initState() {
    super.initState();
    final hasExplicitInitialTargets = widget.initialTargetN != null ||
        widget.initialTargetP != null ||
        widget.initialTargetK != null;

    _useActivePlot =
        !hasExplicitInitialTargets && widget.farmController != null;

    _targetNCtrl = TextEditingController(
      text: _formatInputNum(widget.initialTargetN ?? 150.0),
    );
    _targetPCtrl = TextEditingController(
      text: _formatInputNum(widget.initialTargetP ?? 120.0),
    );
    _targetKCtrl = TextEditingController(
      text: _formatInputNum(widget.initialTargetK ?? 180.0),
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _targetNCtrl.dispose();
    _targetPCtrl.dispose();
    _targetKCtrl.dispose();
    _maxTotalGramsCtrl.dispose();
    super.dispose();
  }

  String _formatInputNum(double v) {
    if ((v - v.roundToDouble()).abs() < 0.05) {
      return v.round().toString();
    }
    return v.toStringAsFixed(1);
  }

  AiFarmReport? _getActivePlotReport(FarmPlot? plot) {
    if (plot == null) return null;
    final weather =
        widget.farmController?.activeWeather ?? widget.library.weather;
    final bedSig = plot.beds
        .map((b) =>
            '${b.id}:${b.cropId}:${b.stageCode}:${b.plantCount}:${b.companionCrops.length}')
        .join('|');
    final cacheKey =
        '${plot.id}|$bedSig|${weather.recommendedWeatherScenario}|${widget.library.crops.length}';
    if (_cachedPlotCacheKey == cacheKey && _cachedPlotReport != null) {
      return _cachedPlotReport;
    }
    final report = _aiService.analyzePlot(
      plot: plot,
      library: widget.library,
      weather: weather,
    );
    _cachedPlotCacheKey = cacheKey;
    _cachedPlotReport = report;
    return report;
  }

  List<HomeFertilizerOption> _allAvailableCatalog() {
    final base = _service.buildCatalog(widget.library.fertilizers);
    return [...base, ..._customFertilizers];
  }

  List<HomeFertilizerOption> _selectedFertilizerOptions(
    List<HomeFertilizerOption> catalog,
  ) {
    return catalog.where((f) => _selectedIds.contains(f.id)).toList();
  }

  List<String> _activePlotCropNamesAndIds(FarmPlot? plot) {
    if (plot == null) return const [];
    final out = <String>[];
    for (final bed in plot.beds) {
      for (final entry in bed.allCrops) {
        out.add(entry.cropId);
        out.add(entry.cropNameVi);
      }
    }
    return out;
  }

  double _parseNonNegative(String raw) {
    final cleaned = raw.trim().replaceAll(',', '.');
    final val = double.tryParse(cleaned);
    if (val == null || val.isNaN || val.isInfinite || val < 0) return 0.0;
    return val;
  }

  double? _parseOptionalSafetyCap() {
    if (!_showSafetyCapField) return null;
    final cleaned = _maxTotalGramsCtrl.text.trim().replaceAll(',', '.');
    if (cleaned.isEmpty) return null;
    final val = double.tryParse(cleaned);
    if (val == null || val.isNaN || val.isInfinite || val <= 0) return null;
    return val;
  }

  (double n, double p, double k) _resolveTargets(AiFarmReport? plotReport) {
    if (_useActivePlot && plotReport != null) {
      return (
        plotReport.totalNGrams,
        plotReport.totalPGrams,
        plotReport.totalKGrams,
      );
    }
    return (
      _parseNonNegative(_targetNCtrl.text),
      _parseNonNegative(_targetPCtrl.text),
      _parseNonNegative(_targetKCtrl.text),
    );
  }

  void _applyPreset(HomeFertilizerPreset preset) {
    setState(() {
      _validationError = null;
      _selectedIds
        ..clear()
        ..addAll(preset.fertilizerIds);
    });
  }

  bool _isPresetActive(HomeFertilizerPreset preset) {
    if (_selectedIds.length != preset.fertilizerIds.length) return false;
    return preset.fertilizerIds.every(_selectedIds.contains);
  }

  void _toggleFertilizer(String id) {
    setState(() {
      _validationError = null;
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
    });
  }

  Future<void> _calculateAndSave(
    FertilizerSubstitutionPlan plan,
    String sourceLabel,
  ) async {
    if (_selectedIds.isEmpty) {
      setState(() {
        _validationError =
            'Hãy chọn ít nhất 1 loại phân bón đang có sẵn tại nhà.';
      });
      return;
    }

    final totalTarget =
        plan.targetNGrams + plan.targetPGrams + plan.targetKGrams;
    if (totalTarget <= 0) {
      setState(() {
        _validationError =
            'Nhập ít nhất một chỉ số N, P₂O₅ hoặc K₂O lớn hơn 0 g.';
      });
      return;
    }

    setState(() => _validationError = null);

    if (plan.items.isNotEmpty) {
      final topSummary = plan.items
          .take(3)
          .map((e) =>
              '${e.fertilizer.shortLabel}: ${FertilizerSubstitutionService.formatGrams(e.grams)}')
          .join(' + ');
      await widget.library.addRecentCalculation(
        RecentCalculationRecord(
          id: 'sub_${DateTime.now().millisecondsSinceEpoch}',
          toolType: 'fertilizer_sub',
          toolTitle: 'Quy đổi phân bón tại nhà',
          inputSummary:
              '$sourceLabel · N:${plan.targetNGrams.round()}g P:${plan.targetPGrams.round()}g K:${plan.targetKGrams.round()}g',
          primaryResult:
              'Khớp ${plan.overallAccuracyPct.toStringAsFixed(0)}% · Tổng ${FertilizerSubstitutionService.formatGrams(plan.totalGrams)}',
          secondaryDetail:
              '$topSummary · ~${FertilizerSubstitutionService.formatVnd(plan.totalEstimatedCostVnd)}',
          createdAt: DateTime.now(),
        ),
      );
    }

    if (!mounted) return;
    final ctx = _resultCardKey.currentContext;
    if (ctx != null && ctx.mounted) {
      await Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 340),
        curve: PlantixTheme.smoothCurve,
        alignment: 0.08,
      );
    }
  }

  Future<void> _openAddCustomFertilizerSheet() async {
    final nameCtrl = TextEditingController();
    final nCtrl = TextEditingController(text: '15');
    final pCtrl = TextEditingController(text: '15');
    final kCtrl = TextEditingController(text: '15');
    final priceCtrl = TextEditingController(text: '20000');
    bool hasChloride = false;
    String? sheetError;

    final created = await showModalBottomSheet<HomeFertilizerOption>(
      context: context,
      isScrollControlled: true,
      backgroundColor: PlantixTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
            return Padding(
              padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottomInset),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: PlantixTheme.border,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Thêm công thức N-P-K% sẵn có',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: PlantixTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Nhập tỷ lệ % Đạm – Lân – Kali ghi trên bao phân nhà bạn.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: PlantixTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: nameCtrl,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: _tonalFieldDecoration(
                        label: 'Tên phân bón (tùy chọn)',
                        hintText: 'vd: NPK Việt Nhật 15-15-15',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: nCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            style: PlantixTheme.tabularValueStyle(fontSize: 15),
                            decoration: _tonalFieldDecoration(
                              label: '% Đạm (N)',
                              suffixText: '%',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: pCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            style: PlantixTheme.tabularValueStyle(fontSize: 15),
                            decoration: _tonalFieldDecoration(
                              label: '% Lân (P)',
                              suffixText: '%',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: kCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            style: PlantixTheme.tabularValueStyle(fontSize: 15),
                            decoration: _tonalFieldDecoration(
                              label: '% Kali (K)',
                              suffixText: '%',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: priceCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: PlantixTheme.tabularValueStyle(fontSize: 15),
                      decoration: _tonalFieldDecoration(
                        label: 'Giá tham khảo (đ/kg)',
                        suffixText: 'đ/kg',
                      ),
                    ),
                    const SizedBox(height: 10),
                    CheckboxListTile(
                      value: hasChloride,
                      onChanged: (v) =>
                          setSheetState(() => hasChloride = v ?? false),
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      activeColor: PlantixTheme.primary,
                      title: const Text(
                        'Phân có chứa gốc Clo (KCl)',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: PlantixTheme.textPrimary,
                        ),
                      ),
                      subtitle: const Text(
                        'Bật nếu bao phân dùng Kali đỏ (MOP) để nhận cảnh báo Clo',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: PlantixTheme.textMuted,
                        ),
                      ),
                    ),
                    if (sheetError != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        sheetError!,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: PlantixTheme.coralText,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Tactile3DButton(
                      label: 'Thêm vào kho phân tại nhà',
                      icon: Icons.add_circle_outline_rounded,
                      fullWidth: true,
                      onPressed: () {
                        final n = double.tryParse(
                                nCtrl.text.trim().replaceAll(',', '.')) ??
                            -1;
                        final p = double.tryParse(
                                pCtrl.text.trim().replaceAll(',', '.')) ??
                            -1;
                        final k = double.tryParse(
                                kCtrl.text.trim().replaceAll(',', '.')) ??
                            -1;
                        final price = double.tryParse(priceCtrl.text.trim()) ??
                            20000.0;

                        if (n < 0 || p < 0 || k < 0) {
                          setSheetState(
                            () => sheetError = 'Hàm lượng N, P, K phải >= 0.',
                          );
                          return;
                        }
                        if (n + p + k <= 0) {
                          setSheetState(
                            () => sheetError =
                                'Ít nhất một chỉ số N, P hoặc K phải > 0%.',
                          );
                          return;
                        }
                        if (n + p + k > 100.0) {
                          setSheetState(
                            () => sheetError =
                                'Tổng % N + P + K không thể vượt quá 100%.',
                          );
                          return;
                        }

                        _customCounter += 1;
                        final option = HomeFertilizerOption.custom(
                          id: 'custom_fert_$_customCounter',
                          name: nameCtrl.text.trim(),
                          nPct: n,
                          pPct: p,
                          kPct: k,
                          pricePerKgVnd: price,
                          containsChloride: hasChloride,
                        );
                        Navigator.of(ctx).pop(option);
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    nameCtrl.dispose();
    nCtrl.dispose();
    pCtrl.dispose();
    kCtrl.dispose();
    priceCtrl.dispose();

    if (created != null && mounted) {
      setState(() {
        _validationError = null;
        _customFertilizers.add(created);
        _selectedIds.add(created.id);
      });
    }
  }

  InputDecoration _tonalFieldDecoration({
    required String label,
    String? suffixText,
    String? hintText,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hintText,
      suffixText: suffixText,
      suffixStyle: const TextStyle(
        fontWeight: FontWeight.w700,
        color: PlantixTheme.emerald,
      ),
      filled: true,
      fillColor: PlantixTheme.surfaceSubtle,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: PlantixTheme.inputBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: PlantixTheme.inputBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide:
            const BorderSide(color: PlantixTheme.emeraldGlow, width: 1.6),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final listenable = widget.farmController != null
        ? Listenable.merge([widget.library, widget.farmController!])
        : widget.library;

    return AnimatedBuilder(
      animation: listenable,
      builder: (context, _) {
        final activePlot = widget.farmController?.activePlot;
        final plotReport =
            _useActivePlot ? _getActivePlotReport(activePlot) : null;
        final (targetN, targetP, targetK) = _resolveTargets(plotReport);

        final catalog = _allAvailableCatalog();
        final selectedOptions = _selectedFertilizerOptions(catalog);
        final marketOptions =
            _service.fromMarketFertilizers(widget.library.fertilizers);
        final cropHints =
            _useActivePlot ? _activePlotCropNamesAndIds(activePlot) : const <String>[];

        final plan = _service.solve(
          targetNGrams: targetN,
          targetPGrams: targetP,
          targetKGrams: targetK,
          availableFertilizers: selectedOptions,
          maxTotalGrams: _parseOptionalSafetyCap(),
          cropNamesOrIds: cropHints,
        );

        final sourceLabel = _useActivePlot && activePlot != null
            ? activePlot.name
            : 'Nhập N-P-K thủ công';

        return Scaffold(
          backgroundColor: PlantixTheme.background,
          appBar: AppBar(
            title: const Text('Quy đổi phân bón sẵn có'),
          ),
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              color: PlantixTheme.surface,
              border: const Border(
                top: BorderSide(color: PlantixTheme.border, width: 1),
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF12261A).withValues(alpha: 0.05),
                  blurRadius: 16,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                child: Tactile3DButton(
                  label: 'Tính công thức quy đổi',
                  icon: Icons.calculate_rounded,
                  fullWidth: true,
                  onPressed: () => _calculateAndSave(plan, sourceLabel),
                ),
              ),
            ),
          ),
          body: ListView(
            controller: _scrollController,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
            children: [
              // 1. Header Soft 3D Clay
              const StaggeredFadeSlide(
                index: 0,
                child: Clay3DCard(
                  padding: EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Clay3DIcon(
                        'fertilizer_npk_3d.png',
                        size: 48,
                        fallbackIcon: Icons.science_rounded,
                        fallbackColor: PlantixTheme.primary,
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Quy đổi phân có sẵn tại nhà',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.25,
                                color: PlantixTheme.textPrimary,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Tính khối lượng phối trộn chuẩn N-P-K · 0đ ngoại tuyến',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: PlantixTheme.textMuted,
                              ),
                            ),
                            SizedBox(height: 5),
                            ScientificSourceBadge(
                              source: 'FAO EcoCrop · NNLS Solver',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // 2. Nguồn mục tiêu N-P-K (Theo ruộng đang chọn / Nhập N-P-K thủ công)
              StaggeredFadeSlide(
                index: 1,
                child: _buildTargetSourceCard(
                  activePlot: activePlot,
                  plotReport: plotReport,
                  cropHints: cropHints,
                ),
              ),
              const SizedBox(height: 12),

              // 3. Chọn các loại phân bón có sẵn tại nhà + Presets + Tự nhập
              StaggeredFadeSlide(
                index: 2,
                child: _buildAvailableFertilizersCard(
                  marketOptions: marketOptions,
                ),
              ),
              const SizedBox(height: 14),

              // 4. Kết quả quy đổi & Thanh so sánh N-P-K + Cảnh báo + Tank-Mix
              StaggeredFadeSlide(
                index: 3,
                child: KeyedSubtree(
                  key: _resultCardKey,
                  child: _buildResultCard(plan, sourceLabel),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTargetSourceCard({
    required FarmPlot? activePlot,
    required AiFarmReport? plotReport,
    required List<String> cropHints,
  }) {
    final sensitiveCrops = _service.detectChlorideSensitiveCrops(cropHints);
    final plots = widget.farmController?.plots ?? const <FarmPlot>[];

    return Clay3DCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Nhu cầu N – P₂O₅ – K₂O mục tiêu',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: PlantixTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Tactile3DPillChip(
                label: 'Theo ruộng đang chọn',
                icon: Icons.landscape_rounded,
                selected: _useActivePlot,
                compact: true,
                onTap: () => setState(() {
                  _validationError = null;
                  _useActivePlot = true;
                }),
              ),
              Tactile3DPillChip(
                label: 'Nhập N-P-K thủ công',
                icon: Icons.tune_rounded,
                selected: !_useActivePlot,
                compact: true,
                onTap: () => setState(() {
                  _validationError = null;
                  if (_useActivePlot && plotReport != null) {
                    _targetNCtrl.text =
                        _formatInputNum(plotReport.totalNGrams);
                    _targetPCtrl.text =
                        _formatInputNum(plotReport.totalPGrams);
                    _targetKCtrl.text =
                        _formatInputNum(plotReport.totalKGrams);
                  }
                  _useActivePlot = false;
                }),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_useActivePlot) ...[
            if (activePlot != null && plotReport != null) ...[
              if (plots.length > 1) ...[
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    children: plots.map((plot) {
                      final isSelected = plot.id == activePlot.id;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Tactile3DPillChip(
                          label: plot.name,
                          selected: isSelected,
                          compact: true,
                          onTap: () =>
                              widget.farmController?.selectPlot(plot.id),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: PlantixTheme.sageCardDecoration(radius: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.eco_rounded,
                          size: 16,
                          color: PlantixTheme.primary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${activePlot.name} · ${plotReport.totalPlants} cây (${activePlot.areaM2.toStringAsFixed(0)} m²)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: PlantixTheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _targetMiniBadge(
                            label: 'Đạm (N)',
                            grams: plotReport.totalNGrams,
                            accent: PlantixTheme.primary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _targetMiniBadge(
                            label: 'Lân (P₂O₅)',
                            grams: plotReport.totalPGrams,
                            accent: PlantixTheme.amberText,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _targetMiniBadge(
                            label: 'Kali (K₂O)',
                            grams: plotReport.totalKGrams,
                            accent: PlantixTheme.skyBlue,
                          ),
                        ),
                      ],
                    ),
                    if (sensitiveCrops.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        '⚠️ Phát hiện cây nhạy cảm Clo: ${sensitiveCrops.join(', ')} — ưu tiên Kali trắng (SOP).',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: PlantixTheme.amberText,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ] else ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: PlantixTheme.surfaceSubtle,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: PlantixTheme.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Chưa có mảnh vườn đang chọn để tự động lấy nhu cầu N-P-K.',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: PlantixTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Tactile3DButton(
                      label: 'Chuyển sang nhập N-P-K thủ công',
                      icon: Icons.edit_outlined,
                      variant: TactileButtonVariant.tonal,
                      compact: true,
                      onPressed: () => setState(() => _useActivePlot = false),
                    ),
                  ],
                ),
              ),
            ],
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _targetNCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    style: PlantixTheme.tabularValueStyle(fontSize: 15),
                    decoration: _tonalFieldDecoration(
                      label: 'Đạm (N)',
                      suffixText: 'g',
                    ),
                    onChanged: (_) => setState(() => _validationError = null),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _targetPCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    style: PlantixTheme.tabularValueStyle(fontSize: 15),
                    decoration: _tonalFieldDecoration(
                      label: 'Lân (P₂O₅)',
                      suffixText: 'g',
                    ),
                    onChanged: (_) => setState(() => _validationError = null),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _targetKCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    style: PlantixTheme.tabularValueStyle(fontSize: 15),
                    decoration: _tonalFieldDecoration(
                      label: 'Kali (K₂O)',
                      suffixText: 'g',
                    ),
                    onChanged: (_) => setState(() => _validationError = null),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _manualQuickTargets.map((preset) {
                return Tactile3DPillChip(
                  label: preset.label,
                  compact: true,
                  selected: _parseNonNegative(_targetNCtrl.text) == preset.n &&
                      _parseNonNegative(_targetPCtrl.text) == preset.p &&
                      _parseNonNegative(_targetKCtrl.text) == preset.k,
                  onTap: () {
                    setState(() {
                      _validationError = null;
                      _targetNCtrl.text = _formatInputNum(preset.n);
                      _targetPCtrl.text = _formatInputNum(preset.p);
                      _targetKCtrl.text = _formatInputNum(preset.k);
                    });
                  },
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 10),
          // Tùy chọn ngưỡng an toàn tổng khối lượng phân (maxTotalGrams)
          Row(
            children: [
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => setState(
                    () => _showSafetyCapField = !_showSafetyCapField,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Icon(
                          _showSafetyCapField
                              ? Icons.shield_rounded
                              : Icons.shield_outlined,
                          size: 16,
                          color: _showSafetyCapField
                              ? PlantixTheme.primary
                              : PlantixTheme.textMuted,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _showSafetyCapField
                                ? 'Ẩn giới hạn tổng lượng phân an toàn'
                                : 'Đặt giới hạn tổng lượng phân an toàn (tùy chọn)',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: _showSafetyCapField
                                  ? PlantixTheme.primary
                                  : PlantixTheme.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (_showSafetyCapField) ...[
            const SizedBox(height: 8),
            TextField(
              controller: _maxTotalGramsCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              style: PlantixTheme.tabularValueStyle(fontSize: 14.5),
              decoration: _tonalFieldDecoration(
                label: 'Tổng khối lượng tối đa (để trống = không giới hạn)',
                suffixText: 'g',
                hintText: 'vd: 2000',
              ),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ],
      ),
    );
  }

  Widget _targetMiniBadge({
    required String label,
    required double grams,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: PlantixTheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: PlantixTheme.sageBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: PlantixTheme.textMuted,
            ),
          ),
          const SizedBox(height: 2),
          SmoothMetricText(
            '${grams.toStringAsFixed(0)} g',
            style: PlantixTheme.tabularValueStyle(
              fontSize: 15,
              color: accent,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAvailableFertilizersCard({
    required List<HomeFertilizerOption> marketOptions,
  }) {
    return Clay3DCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Phân bón đang có sẵn tại nhà',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: PlantixTheme.primaryTint,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: PlantixTheme.primaryBorder),
                ),
                child: SmoothMetricText(
                  'Đã chọn ${_selectedIds.length}',
                  style: PlantixTheme.tabularValueStyle(
                    fontSize: 11.5,
                    color: PlantixTheme.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Chọn nhanh theo kho phổ biến:',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: PlantixTheme.textMuted,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: FertilizerSubstitutionService.quickPresets.map((p) {
              final active = _isPresetActive(p);
              return Tactile3DPillChip(
                label: p.label,
                icon: Icons.bolt_rounded,
                selected: active,
                selectedColor: PlantixTheme.emeraldGlow,
                compact: true,
                onTap: () => _applyPreset(p),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          const Text(
            'Phân đơn & NPK thông dụng (chọn nhiều):',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: PlantixTheme.textMuted,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              ...FertilizerSubstitutionService.standardHomeFertilizers
                  .map((fert) {
                final selected = _selectedIds.contains(fert.id);
                return Tactile3DPillChip(
                  label: fert.shortLabel,
                  selected: selected,
                  compact: true,
                  onTap: () => _toggleFertilizer(fert.id),
                );
              }),
              ..._customFertilizers.map((fert) {
                final selected = _selectedIds.contains(fert.id);
                return Tactile3DPillChip(
                  label: fert.shortLabel,
                  icon: Icons.edit_note_rounded,
                  selected: selected,
                  selectedColor: PlantixTheme.soilOlive,
                  compact: true,
                  onTap: () => _toggleFertilizer(fert.id),
                );
              }),
            ],
          ),
          if (marketOptions.isNotEmpty) ...[
            const SizedBox(height: 10),
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () =>
                  setState(() => _showMarketCatalog = !_showMarketCatalog),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Icon(
                      _showMarketCatalog
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      size: 18,
                      color: PlantixTheme.primary,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        _showMarketCatalog
                            ? 'Thu gọn phân thị trường VN (${marketOptions.length})'
                            : 'Chọn thêm từ thư viện phân thị trường VN (${marketOptions.length})',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: PlantixTheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_showMarketCatalog) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: marketOptions.map((fert) {
                  final selected = _selectedIds.contains(fert.id);
                  return Tactile3DPillChip(
                    label: fert.shortLabel,
                    selected: selected,
                    compact: true,
                    onTap: () => _toggleFertilizer(fert.id),
                  );
                }).toList(),
              ),
            ],
          ],
          const SizedBox(height: 12),
          Tactile3DButton(
            label: 'Thêm công thức N-P-K% tự nhập',
            icon: Icons.add_rounded,
            variant: TactileButtonVariant.tonal,
            compact: true,
            fullWidth: true,
            onPressed: _openAddCustomFertilizerSheet,
          ),
          if (_validationError != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: PlantixTheme.coralTint,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: PlantixTheme.coral.withValues(alpha: 0.25),
                ),
              ),
              child: Text(
                _validationError!,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: PlantixTheme.coralText,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildResultCard(
    FertilizerSubstitutionPlan plan,
    String sourceLabel,
  ) {
    final accText = '${plan.overallAccuracyPct.toStringAsFixed(0)}%';
    final heroGradient = plan.overallAccuracyPct >= 80
        ? PlantixTheme.emeraldHeroGradient
        : const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF9A4D06),
              Color(0xFFC26408),
              Color(0xFFD97706),
            ],
          );

    return Clay3DCard(
      padding: EdgeInsets.zero,
      elevated: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Banner tổng quan độ khớp, tổng khối lượng và chi phí
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
            decoration: BoxDecoration(gradient: heroGradient),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sourceLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.88),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: SmoothMetricText(
                        FertilizerSubstitutionService.formatGrams(
                          plan.totalGrams,
                        ),
                        style: PlantixTheme.tabularValueStyle(
                          fontSize: 25,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: PlantixTheme.glassPillDecoration(),
                      child: SmoothMetricText(
                        'Độ khớp $accText',
                        style: PlantixTheme.tabularValueStyle(
                          fontSize: 13,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(
                      Icons.payments_outlined,
                      size: 14,
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: SmoothMetricText(
                        'Chi phí ước tính: ${FertilizerSubstitutionService.formatVnd(plan.totalEstimatedCostVnd)}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white.withValues(alpha: 0.94),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Danh sách liều lượng từng loại phân cần cân
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Text(
              'Khối lượng từng loại phân cần cân',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: PlantixTheme.textPrimary,
              ),
            ),
          ),
          if (plan.items.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: Text(
                'Chưa có liều lượng phối trộn. Hãy chọn ít nhất 1 loại phân phù hợp và nhập N-P-K mục tiêu > 0 g.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: PlantixTheme.textMuted,
                ),
              ),
            )
          else
            ...plan.items.asMap().entries.map((entry) {
              final idx = entry.key;
              final item = entry.value;
              return Column(
                children: [
                  if (idx > 0)
                    const Divider(height: 1, indent: 16, endIndent: 16),
                  _buildDoseItemRow(item),
                ],
              );
            }),

          const Divider(height: 1, indent: 16, endIndent: 16),

          // Thanh so sánh N - P2O5 - K2O (Mục tiêu vs Thực đạt)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'So sánh N – P₂O₅ – K₂O (Mục tiêu vs Thực đạt)',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                _buildNutrientMatchBar(
                  label: 'Đạm (N)',
                  targetGrams: plan.targetNGrams,
                  achievedGrams: plan.achievedNGrams,
                  matchPct: plan.nMatchPct,
                ),
                const SizedBox(height: 10),
                _buildNutrientMatchBar(
                  label: 'Lân (P₂O₅)',
                  targetGrams: plan.targetPGrams,
                  achievedGrams: plan.achievedPGrams,
                  matchPct: plan.pMatchPct,
                ),
                const SizedBox(height: 10),
                _buildNutrientMatchBar(
                  label: 'Kali (K₂O)',
                  targetGrams: plan.targetKGrams,
                  achievedGrams: plan.achievedKGrams,
                  matchPct: plan.kMatchPct,
                ),
              ],
            ),
          ),

          // Cảnh báo an toàn & dinh dưỡng
          if (plan.warnings.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: PlantixTheme.amberTint,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: PlantixTheme.amber.withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          size: 17,
                          color: PlantixTheme.amberText,
                        ),
                        SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Cảnh báo an toàn & cân đối dinh dưỡng',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: PlantixTheme.amberText,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ...plan.warnings.map(
                      (w) => Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          '• $w',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            height: 1.38,
                            color: PlantixTheme.amberText,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Ghi chú pha trộn & hướng dẫn bón
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: PlantixTheme.sageCardDecoration(radius: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.tips_and_updates_outlined,
                    size: 17,
                    color: PlantixTheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      plan.mixingNote,
                      style: const TextStyle(
                        fontSize: 12.2,
                        fontWeight: FontWeight.w600,
                        height: 1.4,
                        color: PlantixTheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Nút kiểm tra tương kỵ bồn pha (Tank-Mix Compatibility)
          if (widget.onOpenTankMix != null && plan.items.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Tactile3DButton(
                label:
                    'Kiểm tra tương kỵ pha chung (${plan.items.length} loại)',
                icon: Icons.science_outlined,
                trailingIcon: Icons.arrow_forward_rounded,
                variant: TactileButtonVariant.tonal,
                fullWidth: true,
                onPressed: () {
                  final ids = plan.items
                      .map((e) => e.fertilizer.effectiveTankMixId)
                      .toList();
                  widget.onOpenTankMix!(ids);
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDoseItemRow(FertilizerDoseItem item) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: PlantixTheme.iconBadgeDecoration(
              fill: item.fertilizer.containsChloride
                  ? PlantixTheme.amberTint
                  : PlantixTheme.emeraldTint,
              borderColor: item.fertilizer.containsChloride
                  ? PlantixTheme.amber.withValues(alpha: 0.35)
                  : PlantixTheme.emeraldBorder,
              radius: 11,
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.inventory_2_outlined,
              size: 18,
              color: item.fertilizer.containsChloride
                  ? PlantixTheme.amberText
                  : PlantixTheme.primary,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.fertilizer.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: PlantixTheme.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: PlantixTheme.surfaceSubtle,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: PlantixTheme.border),
                      ),
                      child: Text(
                        item.fertilizer.npkTag,
                        style: PlantixTheme.tabularValueStyle(
                          fontSize: 10.5,
                          color: PlantixTheme.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Expanded(
                      child: SmoothMetricText(
                        FertilizerSubstitutionService.formatGrams(item.grams),
                        style: PlantixTheme.tabularValueStyle(
                          fontSize: 16.5,
                          color: PlantixTheme.primary,
                        ),
                      ),
                    ),
                    Text(
                      '~${FertilizerSubstitutionService.formatVnd(item.estimatedCostVnd)}',
                      style: PlantixTheme.tabularValueStyle(
                        fontSize: 12,
                        color: PlantixTheme.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'Cấp: N ${item.suppliedNGrams.toStringAsFixed(1)}g · P ${item.suppliedPGrams.toStringAsFixed(1)}g · K ${item.suppliedKGrams.toStringAsFixed(1)}g',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: PlantixTheme.textMuted,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNutrientMatchBar({
    required String label,
    required double targetGrams,
    required double achievedGrams,
    required double matchPct,
  }) {
    final Color barColor;
    final String statusTag;
    if (targetGrams <= 0) {
      barColor = achievedGrams > 5.0 ? PlantixTheme.amber : PlantixTheme.healthy;
      statusTag = achievedGrams > 5.0 ? 'Phát sinh' : 'Đạt';
    } else if (matchPct > 120.0) {
      barColor = PlantixTheme.coral;
      statusTag = 'Dư +${(matchPct - 100).round()}%';
    } else if (matchPct < 75.0) {
      barColor = PlantixTheme.coral;
      statusTag = 'Thiếu ${(100 - matchPct).round()}%';
    } else if (matchPct < 90.0 || matchPct > 110.0) {
      barColor = PlantixTheme.amber;
      statusTag = '${matchPct.round()}%';
    } else {
      barColor = PlantixTheme.healthy;
      statusTag = '${matchPct.round()}%';
    }

    // Thang hiển thị 0%..150% với vạch mốc mục tiêu 100% ở vị trí 2/3 thanh
    final double normalizedFill = targetGrams <= 0
        ? (achievedGrams <= 0 ? 0.667 : 1.0)
        : (math.min(matchPct, 150.0) / 150.0).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: PlantixTheme.textPrimary,
                ),
              ),
            ),
            Text(
              '${achievedGrams.toStringAsFixed(1)} / ${targetGrams.toStringAsFixed(1)} g',
              style: PlantixTheme.tabularValueStyle(
                fontSize: 12,
                color: PlantixTheme.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: barColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                statusTag,
                style: PlantixTheme.tabularValueStyle(
                  fontSize: 11,
                  color: barColor,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final targetTickX = width * (100.0 / 150.0);
            return SizedBox(
              height: 10,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    height: 10,
                    width: width,
                    decoration: BoxDecoration(
                      color: PlantixTheme.surfaceMuted,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  AnimatedContainer(
                    duration: PlantixTheme.smoothDuration,
                    curve: PlantixTheme.smoothCurve,
                    height: 10,
                    width: width * normalizedFill,
                    decoration: BoxDecoration(
                      color: barColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  Positioned(
                    left: (targetTickX - 1).clamp(0.0, width - 2),
                    top: -1,
                    bottom: -1,
                    child: Container(
                      width: 2,
                      decoration: BoxDecoration(
                        color: PlantixTheme.textPrimary.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
