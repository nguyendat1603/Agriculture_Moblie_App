import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../data/models/agri_models.dart';
import '../../state/agri_library_controller.dart';
import '../../widgets/tactile_3d/tactile_3d.dart';

/// Đơn vị diện tích canh tác: ha, Mẫu Bắc Bộ, Mẫu Trung Bộ, Mẫu Nam Bộ, Acre (ac).
enum LandAreaUnit {
  ha('ha', 'Hecta (ha - 10.000 m²)', 1.0),
  mauBac('mẫu BB', 'Mẫu Bắc Bộ (3.600 m²)', 0.36),
  mauTrung('mẫu TB', 'Mẫu Trung Bộ (5.000 m²)', 0.50),
  mauNam('mẫu NB', 'Mẫu Nam Bộ (10.000 m²)', 1.0),
  acre('ac', 'Acre (ac - 4.047 m²)', 0.4046856);

  final String shortCode;
  final String label;
  final double hectaresPerUnit;
  const LandAreaUnit(this.shortCode, this.label, this.hectaresPerUnit);
}

/// 4 đơn vị liều lượng sản phẩm chuẩn: ml/ha, g/ha, ml/ac, g/ac.
enum ProductDoseUnit {
  mlPerHa('ml/ha', 'ml', true),
  gPerHa('g/ha', 'g', true),
  mlPerAc('ml/ac', 'ml', false),
  gPerAc('g/ac', 'g', false);

  final String label;
  final String productUnit;
  final bool perHectare; // false => per Acre
  const ProductDoseUnit(this.label, this.productUnit, this.perHectare);
}

/// Công cụ Tính Liều lượng & Pha Bình phun Soft 3D Clay.
class DosageSprayerCalculatorScreen extends StatefulWidget {
  final AgriLibraryController library;

  const DosageSprayerCalculatorScreen({
    super.key,
    required this.library,
  });

  @override
  State<DosageSprayerCalculatorScreen> createState() =>
      _DosageSprayerCalculatorScreenState();
}

class _DosageSprayerCalculatorScreenState
    extends State<DosageSprayerCalculatorScreen> {
  static const double _acresPerHectare = 2.4710538;

  final Set<String> _selectedCropIds = {'tomato'};
  bool _byPlantCount = false; // false: Theo Mẫu/ha | true: Theo Số lượng cây

  int _plantCount = 100;
  final TextEditingController _plantCountCtrl =
      TextEditingController(text: '100');
  final TextEditingController _m2PerPlantCtrl =
      TextEditingController(text: '0.5');

  LandAreaUnit _areaUnit = LandAreaUnit.ha;
  final TextEditingController _areaValueCtrl =
      TextEditingController(text: '1.0');

  ProductDoseUnit _doseUnit = ProductDoseUnit.mlPerHa;
  final TextEditingController _doseValueCtrl =
      TextEditingController(text: '500');

  bool _waterPerPlant = false;
  final TextEditingController _waterRateCtrl =
      TextEditingController(text: '400');

  final TextEditingController _tankLitersCtrl =
      TextEditingController(text: '16');

  String? _errorMessage;
  _DosageResult? _result;

  static const _quickTankSizes = [8, 16, 18, 20, 25, 200];

  @override
  void dispose() {
    _plantCountCtrl.dispose();
    _m2PerPlantCtrl.dispose();
    _areaValueCtrl.dispose();
    _doseValueCtrl.dispose();
    _waterRateCtrl.dispose();
    _tankLitersCtrl.dispose();
    super.dispose();
  }

  double _defaultM2PerPlantForSelected() {
    if (_selectedCropIds.isEmpty) return 0.5;
    double sum = 0;
    for (final id in _selectedCropIds) {
      final c = widget.library.findCropById(id);
      if (c == null) {
        sum += 0.5;
      } else if (c.id == 'passion_fruit') {
        sum += 4.0;
      } else if (c.category == 'Rau ăn lá') {
        sum += 0.15;
      } else if (c.category == 'Cây ăn quả') {
        sum += 0.5;
      } else {
        sum += 0.25;
      }
    }
    return double.parse((sum / _selectedCropIds.length).toStringAsFixed(2));
  }

  void _stepPlantCount(int delta) {
    setState(() {
      _plantCount = (_plantCount + delta).clamp(1, 1000000);
      _plantCountCtrl.text = _plantCount.toString();
    });
  }

  String _fmtAmount(double val, String unit) {
    if (unit == 'ml' && val >= 1000) {
      return '${val.toStringAsFixed(0)} ml (${(val / 1000).toStringAsFixed(2)} L)';
    }
    if (unit == 'g' && val >= 1000) {
      return '${val.toStringAsFixed(0)} g (${(val / 1000).toStringAsFixed(2)} kg)';
    }
    return val >= 100
        ? '${val.toStringAsFixed(1)} $unit'
        : '${val.toStringAsFixed(2)} $unit';
  }

  InputDecoration _tonalFieldDecoration({
    required String label,
    String? suffixText,
  }) {
    return InputDecoration(
      labelText: label,
      suffixText: suffixText,
      suffixStyle: const TextStyle(
        fontWeight: FontWeight.w700,
        color: PlantixTheme.emerald,
      ),
      filled: true,
      fillColor: PlantixTheme.surfaceSubtle,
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

  Future<void> _calculate() async {
    setState(() => _errorMessage = null);

    final dose = double.tryParse(_doseValueCtrl.text.trim());
    final waterRate = double.tryParse(_waterRateCtrl.text.trim());
    final tankLiters = double.tryParse(_tankLitersCtrl.text.trim());

    if (dose == null || dose <= 0) {
      setState(() => _errorMessage = 'Nhập Liều lượng sản phẩm (> 0).');
      return;
    }
    if (waterRate == null || waterRate <= 0) {
      setState(() => _errorMessage = 'Nhập Lượng nước phun (> 0).');
      return;
    }
    if (tankLiters == null || tankLiters <= 0) {
      setState(() => _errorMessage = 'Nhập Dung tích bình phun (> 0 L).');
      return;
    }

    double areaHa;
    double totalWaterLiters;
    String scaleDesc;

    if (_byPlantCount) {
      final count = int.tryParse(_plantCountCtrl.text.trim()) ?? _plantCount;
      final m2PerPlant = double.tryParse(_m2PerPlantCtrl.text.trim()) ?? 0.5;
      if (count < 1 || m2PerPlant <= 0) {
        setState(() => _errorMessage = 'Số cây & m²/cây phải > 0.');
        return;
      }
      _plantCount = count;
      areaHa = (count * m2PerPlant) / 10000.0;
      totalWaterLiters =
          _waterPerPlant ? (waterRate * count) : (waterRate * areaHa);
      scaleDesc = '$count cây (~${(count * m2PerPlant).toStringAsFixed(0)} m²)';
    } else {
      final areaVal = double.tryParse(_areaValueCtrl.text.trim());
      if (areaVal == null || areaVal <= 0) {
        setState(() => _errorMessage = 'Nhập Diện tích (> 0).');
        return;
      }
      areaHa = areaVal * _areaUnit.hectaresPerUnit;
      totalWaterLiters = waterRate * areaVal;
      scaleDesc = '$areaVal ${_areaUnit.shortCode}';
    }

    final areaAcres = areaHa * _acresPerHectare;
    final totalProduct =
        _doseUnit.perHectare ? (dose * areaHa) : (dose * areaAcres);

    final exactTanks = totalWaterLiters / tankLiters;
    final fullTanks = totalWaterLiters ~/ tankLiters;
    final remainderWater = totalWaterLiters - (fullTanks * tankLiters);
    final hasPartialLastTank = remainderWater > 0.05;
    final totalFillings =
        math.max(1, fullTanks + (hasPartialLastTank ? 1 : 0));

    final dosePerFullTank = totalWaterLiters <= tankLiters
        ? totalProduct
        : totalProduct * (tankLiters / totalWaterLiters);
    final doseLastPartialTank = hasPartialLastTank && fullTanks > 0
        ? totalProduct * (remainderWater / totalWaterLiters)
        : 0.0;

    final cropNames = _selectedCropIds
        .map((id) => widget.library.findCropById(id)?.nameVi)
        .whereType<String>()
        .toList();
    final cropsLabel =
        cropNames.isNotEmpty ? cropNames.join(', ') : 'Cây trồng';

    final res = _DosageResult(
      cropsLabel: cropsLabel,
      scaleDesc: scaleDesc,
      productUnit: _doseUnit.productUnit,
      totalProduct: totalProduct,
      totalWaterLiters: totalWaterLiters,
      tankCapacityLiters: tankLiters,
      dosePerFullTank: dosePerFullTank,
      exactTanks: exactTanks,
      fullTanks: fullTanks,
      totalFillings: totalFillings,
      remainderWaterLiters: remainderWater,
      doseLastPartialTank: doseLastPartialTank,
    );

    setState(() => _result = res);

    await widget.library.addRecentCalculation(
      RecentCalculationRecord(
        id: 'dose_${DateTime.now().millisecondsSinceEpoch}',
        toolType: 'dosage',
        toolTitle: 'Tính liều lượng phun',
        inputSummary:
            '$cropsLabel · $scaleDesc · $dose ${_doseUnit.label} · Bình ${tankLiters.toStringAsFixed(0)}L',
        primaryResult:
            'Tổng ${_fmtAmount(totalProduct, _doseUnit.productUnit)} · $totalFillings lần đổ bình',
        secondaryDetail:
            'Mỗi bình đầy: ${_fmtAmount(dosePerFullTank, _doseUnit.productUnit)}',
        createdAt: DateTime.now(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.library,
      builder: (context, _) {
        final crops = widget.library.crops;
        final history = widget.library.recentCalculations;
        final waterSuffix = _byPlantCount
            ? (_waterPerPlant ? 'L / cây' : 'L / ha')
            : 'L / ${_areaUnit.shortCode}';

        return Scaffold(
          backgroundColor: PlantixTheme.background,
          appBar: AppBar(
            title: const Text('Liều lượng & bình phun'),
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
                  label: 'Tính liều lượng & số bình',
                  icon: Icons.opacity_rounded,
                  fullWidth: true,
                  onPressed: _calculate,
                ),
              ),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
            children: [
              // 1. Header Soft 3D Clay với sprayer_3d.png
              const StaggeredFadeSlide(
                index: 0,
                child: Clay3DCard(
                  padding: EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Clay3DIcon(
                        'sprayer_3d.png',
                        size: 48,
                        fallbackIcon: Icons.opacity_rounded,
                        fallbackColor: Color(0xFF0E7490),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Pha thuốc & Bình phun',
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
                              'Liều mỗi bình · Tổng lượng · Số lần pha',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: PlantixTheme.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // 2. Chọn cây trồng bằng Tactile3DPillChip
              StaggeredFadeSlide(
                index: 1,
                child: Clay3DCard(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Cây trồng áp dụng',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: PlantixTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 44,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          clipBehavior: Clip.none,
                          children: crops.map((crop) {
                            final selected = _selectedCropIds.contains(crop.id);
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: Tactile3DPillChip(
                                emoji: crop.emoji,
                                label: crop.nameVi,
                                selected: selected,
                                compact: true,
                                onTap: () {
                                  setState(() {
                                    if (!selected) {
                                      _selectedCropIds.add(crop.id);
                                    } else if (_selectedCropIds.length > 1) {
                                      _selectedCropIds.remove(crop.id);
                                    }
                                    _m2PerPlantCtrl.text =
                                        _defaultM2PerPlantForSelected()
                                            .toString();
                                  });
                                },
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // 3. Quy mô canh tác (Diện tích hoặc Số lượng cây với Tactile3DIconButton ±1)
              StaggeredFadeSlide(
                index: 2,
                child: Clay3DCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Quy mô canh tác',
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
                            label: 'Theo Mẫu / ha / ac',
                            icon: Icons.grid_view_rounded,
                            selected: !_byPlantCount,
                            compact: true,
                            onTap: () => setState(() {
                              _byPlantCount = false;
                              _waterPerPlant = false;
                              _waterRateCtrl.text = '400';
                            }),
                          ),
                          Tactile3DPillChip(
                            label: 'Theo Số lượng cây',
                            icon: Icons.eco_rounded,
                            selected: _byPlantCount,
                            compact: true,
                            onTap: () => setState(() {
                              _byPlantCount = true;
                              _waterPerPlant = true;
                              _waterRateCtrl.text = '0.2';
                            }),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (_byPlantCount)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    'Số lượng cây',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: PlantixTheme.textPrimary,
                                    ),
                                  ),
                                ),
                                Tactile3DIconButton(
                                  icon: Icons.remove_rounded,
                                  size: 36,
                                  iconSize: 18,
                                  lipHeight: 2.5,
                                  variant: TactileButtonVariant.surface,
                                  tooltip: 'Giảm 1 cây',
                                  onPressed: () => _stepPlantCount(-1),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 6),
                                  decoration: BoxDecoration(
                                    color: PlantixTheme.surfaceSubtle,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: PlantixTheme.inputBorder,
                                      width: 1,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SizedBox(
                                        width: 54,
                                        child: TextField(
                                          controller: _plantCountCtrl,
                                          textAlign: TextAlign.center,
                                          keyboardType: TextInputType.number,
                                          inputFormatters: [
                                            FilteringTextInputFormatter
                                                .digitsOnly,
                                          ],
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14.5,
                                            fontFeatures: [
                                              FontFeature.tabularFigures()
                                            ],
                                          ),
                                          decoration: const InputDecoration(
                                            isDense: true,
                                            filled: false,
                                            border: InputBorder.none,
                                            enabledBorder: InputBorder.none,
                                            focusedBorder: InputBorder.none,
                                            contentPadding:
                                                EdgeInsets.symmetric(
                                                    vertical: 7),
                                          ),
                                          onChanged: (v) {
                                            final n = int.tryParse(v);
                                            if (n != null && n >= 1) {
                                              _plantCount = n;
                                            }
                                          },
                                        ),
                                      ),
                                      const Text(
                                        'cây',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: PlantixTheme.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Tactile3DIconButton(
                                  icon: Icons.add_rounded,
                                  size: 36,
                                  iconSize: 18,
                                  lipHeight: 2.5,
                                  variant: TactileButtonVariant.tonal,
                                  tooltip: 'Thêm 1 cây',
                                  onPressed: () => _stepPlantCount(1),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _m2PerPlantCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                              decoration: _tonalFieldDecoration(
                                label: 'Diện tích / cây',
                                suffixText: 'm²/cây',
                              ),
                            ),
                          ],
                        )
                      else
                        Row(
                          children: [
                            Expanded(
                              flex: 4,
                              child: TextField(
                                controller: _areaValueCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                        decimal: true),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                                decoration:
                                    _tonalFieldDecoration(label: 'Diện tích'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 6,
                              child: DropdownButtonFormField<LandAreaUnit>(
                                initialValue: _areaUnit,
                                isExpanded: true,
                                decoration:
                                    _tonalFieldDecoration(label: 'Đơn vị'),
                                items: LandAreaUnit.values
                                    .map(
                                      (u) => DropdownMenuItem(
                                        value: u,
                                        child: Text(
                                          u.label,
                                          style:
                                              const TextStyle(fontSize: 12.5),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) setState(() => _areaUnit = v);
                                },
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // 4. Thông số pha phun
              StaggeredFadeSlide(
                index: 3,
                child: Clay3DCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Thông số pha phun',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: PlantixTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            flex: 5,
                            child: TextField(
                              controller: _doseValueCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                              decoration: _tonalFieldDecoration(
                                  label: 'Liều lượng'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 4,
                            child: DropdownButtonFormField<ProductDoseUnit>(
                              initialValue: _doseUnit,
                              isExpanded: true,
                              decoration:
                                  _tonalFieldDecoration(label: 'Đơn vị'),
                              items: ProductDoseUnit.values
                                  .map(
                                    (u) => DropdownMenuItem(
                                      value: u,
                                      child: Text(
                                        u.label,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) setState(() => _doseUnit = v);
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _waterRateCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                              decoration: _tonalFieldDecoration(
                                label: 'Lượng nước phun',
                                suffixText: waterSuffix,
                              ),
                            ),
                          ),
                          if (_byPlantCount) ...[
                            const SizedBox(width: 8),
                            Tactile3DPillChip(
                              label: _waterPerPlant ? 'L/cây' : 'L/ha',
                              selected: true,
                              compact: true,
                              onTap: () {
                                setState(() {
                                  _waterPerPlant = !_waterPerPlant;
                                  _waterRateCtrl.text =
                                      _waterPerPlant ? '0.2' : '400';
                                });
                              },
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _tankLitersCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                        decoration: _tonalFieldDecoration(
                          label: 'Dung tích bình phun',
                          suffixText: 'Lít',
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _quickTankSizes.map((liters) {
                          final active =
                              _tankLitersCtrl.text.trim() == '$liters';
                          return Tactile3DPillChip(
                            label: '${liters}L',
                            selected: active,
                            compact: true,
                            onTap: () => setState(
                                () => _tankLitersCtrl.text = '$liters'),
                          );
                        }).toList(),
                      ),
                      if (_errorMessage != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 9),
                          decoration: BoxDecoration(
                            color: PlantixTheme.coralTint,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: PlantixTheme.coral.withValues(alpha: 0.25),
                              width: 1,
                            ),
                          ),
                          child: Text(
                            _errorMessage!,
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
                ),
              ),

              // 5. Thẻ kết quả 3 chỉ số nổi bật (Clay3DCard + SmoothMetricText)
              if (_result != null) ...[
                const SizedBox(height: 14),
                _buildResultCard(_result!),
              ],

              // 6. Lịch sử tính gần đây
              if (history.isNotEmpty) ...[
                const SizedBox(height: 14),
                Clay3DCard(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tính gần đây (${history.length}/20)',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                          color: PlantixTheme.textPrimary,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 4),
                      ...history.take(5).toList().asMap().entries.map((entry) {
                        final idx = entry.key;
                        final rec = entry.value;
                        return Column(
                          children: [
                            if (idx > 0) const Divider(height: 1),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${rec.toolTitle}: ${rec.primaryResult}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: PlantixTheme.textPrimary,
                                      fontFeatures: [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    rec.inputSummary,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: PlantixTheme.textMuted,
                                      fontFeatures: [
                                        FontFeature.tabularFigures()
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildResultCard(_DosageResult r) {
    final tankDoseLabel = r.totalWaterLiters <= r.tankCapacityLiters
        ? 'Liều pha 1 bình (${r.totalWaterLiters.toStringAsFixed(1)} L)'
        : 'Liều mỗi bình đầy (${r.tankCapacityLiters.toStringAsFixed(0)} L)';
    final fillSub = r.fullTanks > 0 && r.doseLastPartialTank > 0
        ? '${r.fullTanks} bình ${r.tankCapacityLiters.toStringAsFixed(0)}L + 1 bình cuối ${r.remainderWaterLiters.toStringAsFixed(1)}L (${_fmtAmount(r.doseLastPartialTank, r.productUnit)})'
        : '${r.totalFillings} bình đầy ${r.tankCapacityLiters.toStringAsFixed(0)} Lít';

    return Clay3DCard(
      padding: EdgeInsets.zero,
      elevated: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
            decoration: const BoxDecoration(
              gradient: PlantixTheme.emeraldHeroGradient,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${r.cropsLabel} · ${r.scaleDesc}',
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
                        _fmtAmount(r.dosePerFullTank, r.productUnit),
                        style: PlantixTheme.tabularValueStyle(
                          fontSize: 28,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: PlantixTheme.glassPillDecoration(),
                      child: SmoothMetricText(
                        '${r.totalFillings} lần',
                        style: PlantixTheme.tabularValueStyle(
                          fontSize: 13.5,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  tankDoseLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ),
              ],
            ),
          ),

          // 3 chỉ số chính với SmoothMetricText
          _metricRow(
            icon: Icons.inventory_2_outlined,
            accentColor: PlantixTheme.primary,
            label: 'Tổng sản phẩm',
            value: _fmtAmount(r.totalProduct, r.productUnit),
            sub: 'Tổng nước: ${r.totalWaterLiters.toStringAsFixed(1)} Lít',
          ),
          const Divider(height: 1, indent: 16, endIndent: 16),
          _metricRow(
            icon: Icons.science_outlined,
            accentColor: PlantixTheme.emeraldGlow,
            label: tankDoseLabel,
            value: _fmtAmount(r.dosePerFullTank, r.productUnit),
            sub: r.totalWaterLiters <= r.tankCapacityLiters
                ? 'Pha trong ${r.totalWaterLiters.toStringAsFixed(1)} L nước'
                : 'Cho mỗi bình ${r.tankCapacityLiters.toStringAsFixed(0)} L nước',
          ),
          const Divider(height: 1, indent: 16, endIndent: 16),
          _metricRow(
            icon: Icons.format_color_fill_rounded,
            accentColor: PlantixTheme.amberText,
            label: 'Số lần đổ bình',
            value:
                '${r.totalFillings} lần (${r.exactTanks.toStringAsFixed(2)} bình)',
            sub: fillSub,
          ),
        ],
      ),
    );
  }

  Widget _metricRow({
    required IconData icon,
    required Color accentColor,
    required String label,
    required String value,
    required String sub,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Icon(icon, color: accentColor, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: PlantixTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                SmoothMetricText(
                  value,
                  style: PlantixTheme.tabularValueStyle(
                    fontSize: 17.5,
                    color: accentColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: PlantixTheme.textMuted,
                    height: 1.35,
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
}

class _DosageResult {
  final String cropsLabel;
  final String scaleDesc;
  final String productUnit;
  final double totalProduct;
  final double totalWaterLiters;
  final double tankCapacityLiters;
  final double dosePerFullTank;
  final double exactTanks;
  final int fullTanks;
  final int totalFillings;
  final double remainderWaterLiters;
  final double doseLastPartialTank;

  const _DosageResult({
    required this.cropsLabel,
    required this.scaleDesc,
    required this.productUnit,
    required this.totalProduct,
    required this.totalWaterLiters,
    required this.tankCapacityLiters,
    required this.dosePerFullTank,
    required this.exactTanks,
    required this.fullTanks,
    required this.totalFillings,
    required this.remainderWaterLiters,
    required this.doseLastPartialTank,
  });
}
