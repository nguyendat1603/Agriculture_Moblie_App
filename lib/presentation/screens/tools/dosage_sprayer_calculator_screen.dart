import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../data/models/agri_models.dart';
import '../../state/agri_library_controller.dart';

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

/// Công cụ Tính Liều lượng & Pha Bình phun:
/// - Chọn 1 cây hoặc Nhiều cây
/// - Chọn Quy mô theo Số lượng cây (±1 hoặc nhập số) HOẶC Diện tích (Mẫu / ha / ac)
/// - Nhập Liều lượng sản phẩm: ml/ha, g/ha, ml/ac, g/ac
/// - Nhập Lượng nước: L/(đv diện tích) hoặc L/cây
/// - Nhập Dung tích bình phun (Lít)
/// => Trả ra: Tổng sản phẩm, Liều lượng mỗi lần đổ đầy bình, Số lần đổ đầy bình phun.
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

  Future<void> _calculate() async {
    setState(() => _errorMessage = null);

    final dose = double.tryParse(_doseValueCtrl.text.trim());
    final waterRate = double.tryParse(_waterRateCtrl.text.trim());
    final tankLiters = double.tryParse(_tankLitersCtrl.text.trim());

    if (dose == null || dose <= 0) {
      setState(() => _errorMessage = 'Vui lòng nhập Liều lượng sản phẩm (> 0).');
      return;
    }
    if (waterRate == null || waterRate <= 0) {
      setState(() => _errorMessage = 'Vui lòng nhập Lượng nước phun (> 0).');
      return;
    }
    if (tankLiters == null || tankLiters <= 0) {
      setState(
          () => _errorMessage = 'Vui lòng nhập Dung tích bình phun (> 0 Lít).');
      return;
    }

    double areaHa;
    double totalWaterLiters;
    String scaleDesc;

    if (_byPlantCount) {
      final count = int.tryParse(_plantCountCtrl.text.trim()) ?? _plantCount;
      final m2PerPlant =
          double.tryParse(_m2PerPlantCtrl.text.trim()) ?? 0.5;
      if (count < 1 || m2PerPlant <= 0) {
        setState(() =>
            _errorMessage = 'Số lượng cây và diện tích mỗi cây phải > 0.');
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
        setState(() => _errorMessage = 'Vui lòng nhập Diện tích (> 0).');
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

    // Liều lượng sản phẩm cho mỗi lần đổ đầy bình phun (tankLiters)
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
        title: const Text('Tính liều lượng & bình phun'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
        children: [
          // 1. Chọn Cây / Nhiều cây
          const Text(
            '1. Chọn cây trồng (1 hoặc nhiều cây)',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: PlantixTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: crops.map((crop) {
                final selected = _selectedCropIds.contains(crop.id);
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    avatar:
                        Text(crop.emoji, style: const TextStyle(fontSize: 15)),
                    label: Text(crop.nameVi),
                    selected: selected,
                    showCheckmark: false,
                    selectedColor: PlantixTheme.primaryTint,
                    backgroundColor: PlantixTheme.surface,
                    side: BorderSide(
                      color:
                          selected ? PlantixTheme.primary : PlantixTheme.border,
                      width: selected ? 1.5 : 1,
                    ),
                    labelStyle: TextStyle(
                      fontSize: 13,
                      fontWeight:
                          selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected
                          ? PlantixTheme.primaryDark
                          : PlantixTheme.textPrimary,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                    onSelected: (v) {
                      setState(() {
                        if (v) {
                          _selectedCropIds.add(crop.id);
                        } else if (_selectedCropIds.length > 1) {
                          _selectedCropIds.remove(crop.id);
                        }
                        _m2PerPlantCtrl.text =
                            _defaultM2PerPlantForSelected().toString();
                      });
                    },
                  ),
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: 18),

          // 2. Chọn Quy mô: Mẫu / ha HOẶC Số lượng cây
          const Text(
            '2. Quy mô canh tác',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: PlantixTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: PlantixTheme.surface,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: PlantixTheme.border),
            ),
            child: Row(
              children: [
                _modeTab(
                  active: !_byPlantCount,
                  label: 'Theo Mẫu / ha / ac',
                  onTap: () => setState(() {
                    _byPlantCount = false;
                    _waterPerPlant = false;
                    _waterRateCtrl.text = '400';
                  }),
                ),
                _modeTab(
                  active: _byPlantCount,
                  label: 'Theo Số lượng cây',
                  onTap: () => setState(() {
                    _byPlantCount = true;
                    _waterPerPlant = true;
                    _waterRateCtrl.text = '0.2';
                  }),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: PlantixTheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: PlantixTheme.border),
            ),
            child: _byPlantCount
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Số lượng cây trồng',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Container(
                            decoration: BoxDecoration(
                              color: PlantixTheme.background,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: PlantixTheme.border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => _stepPlantCount(-1),
                                  icon: const Icon(Icons.remove_rounded,
                                      size: 18),
                                ),
                                SizedBox(
                                  width: 68,
                                  child: TextField(
                                    controller: _plantCountCtrl,
                                    textAlign: TextAlign.center,
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [
                                      FilteringTextInputFormatter.digitsOnly,
                                    ],
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14.5,
                                    ),
                                    decoration: const InputDecoration(
                                      isDense: true,
                                      border: InputBorder.none,
                                    ),
                                    onChanged: (v) {
                                      final n = int.tryParse(v);
                                      if (n != null && n >= 1) {
                                        _plantCount = n;
                                      }
                                    },
                                  ),
                                ),
                                const Text('cây ',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: PlantixTheme.textSecondary)),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => _stepPlantCount(1),
                                  icon:
                                      const Icon(Icons.add_rounded, size: 18),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _m2PerPlantCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: InputDecoration(
                          labelText: 'Diện tích trung bình mỗi cây (quy đổi ha)',
                          suffixText: 'm² / cây',
                          filled: true,
                          fillColor: PlantixTheme.background,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      Expanded(
                        flex: 4,
                        child: TextField(
                          controller: _areaValueCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: InputDecoration(
                            labelText: 'Diện tích',
                            filled: true,
                            fillColor: PlantixTheme.background,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 6,
                        child: DropdownButtonFormField<LandAreaUnit>(
                          initialValue: _areaUnit,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: 'Đơn vị diện tích',
                            filled: true,
                            fillColor: PlantixTheme.background,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                          ),
                          items: LandAreaUnit.values
                              .map(
                                (u) => DropdownMenuItem(
                                  value: u,
                                  child: Text(
                                    u.label,
                                    style: const TextStyle(fontSize: 12.5),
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
          ),

          const SizedBox(height: 16),

          // 3. Liều lượng sản phẩm & Lượng nước & Dung tích bình phun
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: PlantixTheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: PlantixTheme.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '3. Thông số pha phun',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),

                // Liều lượng sản phẩm: ml/ha, g/ha, ml/ac, g/ac
                Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: TextField(
                        controller: _doseValueCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: InputDecoration(
                          labelText: 'Liều lượng sản phẩm',
                          filled: true,
                          fillColor: PlantixTheme.background,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 4,
                      child: DropdownButtonFormField<ProductDoseUnit>(
                        initialValue: _doseUnit,
                        decoration: InputDecoration(
                          labelText: 'Đơn vị liều',
                          filled: true,
                          fillColor: PlantixTheme.background,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        items: ProductDoseUnit.values
                            .map(
                              (u) => DropdownMenuItem(
                                value: u,
                                child: Text(
                                  u.label,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700),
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

                // Lượng nước: L / (đv diện tích hoặc mỗi cây)
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _waterRateCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: InputDecoration(
                          labelText: 'Lượng nước phun',
                          suffixText: waterSuffix,
                          suffixStyle: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: PlantixTheme.primaryDark,
                          ),
                          filled: true,
                          fillColor: PlantixTheme.background,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    if (_byPlantCount) ...[
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: Text(_waterPerPlant ? 'L/cây' : 'L/ha'),
                        selected: true,
                        selectedColor: PlantixTheme.primaryTint,
                        labelStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: PlantixTheme.primaryDark,
                        ),
                        onSelected: (_) {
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

                const SizedBox(height: 14),

                // Dung tích bình phun (Lít)
                TextField(
                  controller: _tankLitersCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Dung tích bình phun',
                    suffixText: 'Lít (L)',
                    suffixStyle: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: PlantixTheme.primaryDark,
                    ),
                    filled: true,
                    fillColor: PlantixTheme.background,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: _quickTankSizes.map((liters) {
                    final active = _tankLitersCtrl.text.trim() == '$liters';
                    return ActionChip(
                      label: Text('${liters}L'),
                      backgroundColor: active
                          ? PlantixTheme.primaryTint
                          : PlantixTheme.background,
                      side: BorderSide(
                        color: active
                            ? PlantixTheme.primary
                            : PlantixTheme.border,
                      ),
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: active
                            ? PlantixTheme.primaryDark
                            : PlantixTheme.textSecondary,
                      ),
                      onPressed: () =>
                          setState(() => _tankLitersCtrl.text = '$liters'),
                    );
                  }).toList(),
                ),

                if (_errorMessage != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: PlantixTheme.coralTint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _errorMessage!,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: PlantixTheme.coral,
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: PlantixTheme.primary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _calculate,
                    icon: const Icon(Icons.opacity_outlined, size: 19),
                    label: const Text(
                      'Tính liều lượng & số bình',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 4. Kết quả trả ra: Tổng sản phẩm, Liều mỗi bình đầy, Số lần đổ đầy bình
          if (_result != null) ...[
            const SizedBox(height: 18),
            _buildResultCard(_result!),
          ],

          if (history.isNotEmpty) ...[
            const SizedBox(height: 22),
            Text(
              'Tính toán gần đây (${history.length}/20)',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: PlantixTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            ...history.take(5).map(
                  (rec) => Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: PlantixTheme.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: PlantixTheme.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${rec.toolTitle}: ${rec.primaryResult}',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: PlantixTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          rec.inputSummary,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: PlantixTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          ],
        ],
      ),
    );
      },
    );
  }

  Widget _modeTab({
    required bool active,
    required String label,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: active ? PlantixTheme.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: active ? Colors.white : PlantixTheme.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResultCard(_DosageResult r) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: PlantixTheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: PlantixTheme.primary, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Kết quả pha phun (${r.cropsLabel} · ${r.scaleDesc})',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: PlantixTheme.primaryDark,
            ),
          ),
          const SizedBox(height: 14),

          _resultRowTile(
            icon: Icons.inventory_2_outlined,
            color: PlantixTheme.primary,
            tint: PlantixTheme.primaryTint,
            label: '1. Tổng sản phẩm cần dùng',
            value: _fmtAmount(r.totalProduct, r.productUnit),
            sub: 'Tổng lượng nước phun: ${r.totalWaterLiters.toStringAsFixed(1)} Lít',
          ),
          const SizedBox(height: 10),

          _resultRowTile(
            icon: Icons.science_outlined,
            color: PlantixTheme.skyBlue,
            tint: PlantixTheme.skyTint,
            label: r.totalWaterLiters <= r.tankCapacityLiters
                ? '2. Liều lượng pha trong 1 bình (${r.totalWaterLiters.toStringAsFixed(1)} L nước)'
                : '2. Liều lượng mỗi lần đổ đầy bình (${r.tankCapacityLiters.toStringAsFixed(0)} L)',
            value: _fmtAmount(r.dosePerFullTank, r.productUnit),
            sub: r.totalWaterLiters <= r.tankCapacityLiters
                ? 'Đổ ${r.totalWaterLiters.toStringAsFixed(1)} L nước vào bình rồi pha lượng trên'
                : 'Pha cho mỗi bình đầy ${r.tankCapacityLiters.toStringAsFixed(0)} Lít nước',
          ),
          const SizedBox(height: 10),

          _resultRowTile(
            icon: Icons.format_color_fill_rounded,
            color: PlantixTheme.amber,
            tint: PlantixTheme.amberTint,
            label: '3. Số lần đổ bình phun',
            value:
                '${r.totalFillings} lần (${r.exactTanks.toStringAsFixed(2)} bình)',
            sub: r.fullTanks > 0 && r.doseLastPartialTank > 0
                ? '${r.fullTanks} bình đầy (${r.tankCapacityLiters.toStringAsFixed(0)}L) + 1 bình lẻ cuối (${r.remainderWaterLiters.toStringAsFixed(1)}L nước pha ${_fmtAmount(r.doseLastPartialTank, r.productUnit)})'
                : 'Đổ đầy bình ${r.tankCapacityLiters.toStringAsFixed(0)}L đúng ${r.totalFillings} lần',
          ),
        ],
      ),
    );
  }

  Widget _resultRowTile({
    required IconData icon,
    required Color color,
    required Color tint,
    required String label,
    required String value,
    required String sub,
  }) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: PlantixTheme.background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: color, size: 21),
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
                const SizedBox(height: 3),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: PlantixTheme.textSecondary,
                    height: 1.35,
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
