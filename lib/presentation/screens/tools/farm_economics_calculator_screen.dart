import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../data/models/agri_models.dart';
import '../../state/agri_library_controller.dart';
import '../../widgets/tactile_3d/tactile_3d.dart';

/// 5 đơn vị sản lượng chuẩn nông nghiệp: kg, dz (tá), q (tạ), bl (kiện), t (tấn).
enum YieldUnit {
  kg('kg', 'kg (Kilôgam)'),
  dz('dz', 'dz (Tá - 12)'),
  q('q', 'q (Tạ - 100 kg)'),
  bl('bl', 'bl (Kiện)'),
  t('t', 't (Tấn - 1.000 kg)');

  final String code;
  final String fullLabel;
  const YieldUnit(this.code, this.fullLabel);
}

/// 4 công cụ tính toán kinh tế mùa vụ:
/// - Sản lượng cần đạt
/// - Ngân sách tối đa
/// - Lợi nhuận ước tính
/// - Giá hòa vốn
/// Lưu tự động tối đa 20 kết quả gần nhất.
enum EconomicsToolType {
  breakEvenYield('Sản lượng cần đạt', 'break_even_yield'),
  maxInputBudget('Ngân sách tối đa', 'max_budget'),
  estimatedProfit('Lợi nhuận ước tính', 'profit'),
  breakEvenPrice('Giá hòa vốn', 'break_even_price');

  final String title;
  final String key;
  const EconomicsToolType(this.title, this.key);
}

class FarmEconomicsCalculatorScreen extends StatefulWidget {
  final AgriLibraryController library;
  final EconomicsToolType initialTool;

  const FarmEconomicsCalculatorScreen({
    super.key,
    required this.library,
    this.initialTool = EconomicsToolType.breakEvenYield,
  });

  @override
  State<FarmEconomicsCalculatorScreen> createState() =>
      _FarmEconomicsCalculatorScreenState();
}

class _FarmEconomicsCalculatorScreenState
    extends State<FarmEconomicsCalculatorScreen> {
  late EconomicsToolType _activeTool;
  YieldUnit _unit = YieldUnit.kg;

  final TextEditingController _costCtrl = TextEditingController();
  final TextEditingController _priceCtrl = TextEditingController();
  final TextEditingController _yieldCtrl = TextEditingController();

  String? _errorMessage;
  String? _resultHeadline;
  String? _resultSubline;
  bool _isNegativeProfit = false;

  @override
  void initState() {
    super.initState();
    _activeTool = widget.initialTool;
  }

  @override
  void dispose() {
    _costCtrl.dispose();
    _priceCtrl.dispose();
    _yieldCtrl.dispose();
    super.dispose();
  }

  double? _parseNumber(String raw) {
    final cleaned = raw.replaceAll(',', '').replaceAll(' ', '').trim();
    if (cleaned.isEmpty) return null;
    return double.tryParse(cleaned);
  }

  String _formatVnd(double amount) {
    final sign = amount < 0 ? '-' : '';
    final digits = amount.abs().round().toString();
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      final posFromRight = digits.length - i;
      buf.write(digits[i]);
      if (posFromRight > 1 && posFromRight % 3 == 1) {
        buf.write('.');
      }
    }
    return '$sign${buf.toString()} đ';
  }

  String _formatQty(double val) {
    if (val == val.roundToDouble()) {
      return val.toStringAsFixed(0);
    }
    return val.toStringAsFixed(2);
  }

  Future<void> _calculateAndSave() async {
    setState(() {
      _errorMessage = null;
      _isNegativeProfit = false;
    });

    final cost = _parseNumber(_costCtrl.text);
    final price = _parseNumber(_priceCtrl.text);
    final yieldQty = _parseNumber(_yieldCtrl.text);
    final u = _unit.code;

    String primary = '';
    String secondary = '';
    String inputSummary = '';

    switch (_activeTool) {
      case EconomicsToolType.breakEvenYield:
        if (cost == null || cost <= 0) {
          setState(() => _errorMessage = 'Nhập Chi phí đầu vào (> 0 đ).');
          return;
        }
        if (price == null || price <= 0) {
          setState(() => _errorMessage = 'Nhập Giá bán (> 0 đ/$u).');
          return;
        }
        final reqYield = cost / price;
        primary = '${_formatQty(reqYield)} $u';
        secondary = 'Hòa vốn ${_formatVnd(cost)} · Giá ${_formatVnd(price)}/$u';
        inputSummary =
            'Chi phí: ${_formatVnd(cost)} · Giá bán: ${_formatVnd(price)}/$u';
        break;

      case EconomicsToolType.maxInputBudget:
        if (yieldQty == null || yieldQty <= 0) {
          setState(() => _errorMessage = 'Nhập Sản lượng (> 0 $u).');
          return;
        }
        if (price == null || price <= 0) {
          setState(() => _errorMessage = 'Nhập Giá bán (> 0 đ/$u).');
          return;
        }
        final maxBudget = yieldQty * price;
        primary = _formatVnd(maxBudget);
        secondary = '${_formatQty(yieldQty)} $u × ${_formatVnd(price)}/$u';
        inputSummary =
            'Sản lượng: ${_formatQty(yieldQty)} $u · Giá bán: ${_formatVnd(price)}/$u';
        break;

      case EconomicsToolType.estimatedProfit:
        if (yieldQty == null || yieldQty <= 0) {
          setState(() => _errorMessage = 'Nhập Sản lượng (> 0 $u).');
          return;
        }
        if (price == null || price <= 0) {
          setState(() => _errorMessage = 'Nhập Giá bán (> 0 đ/$u).');
          return;
        }
        if (cost == null || cost < 0) {
          setState(() => _errorMessage = 'Nhập Chi phí (≥ 0 đ).');
          return;
        }
        final revenue = yieldQty * price;
        final profit = revenue - cost;
        final roiText = cost > 0
            ? ' · ROI ${((profit / cost) * 100).toStringAsFixed(1)}%'
            : '';
        _isNegativeProfit = profit < 0;
        primary = _formatVnd(profit);
        secondary =
            'Thu ${_formatVnd(revenue)} − Chi ${_formatVnd(cost)}$roiText';
        inputSummary =
            'Thu: ${_formatQty(yieldQty)} $u × ${_formatVnd(price)}/$u · Chi: ${_formatVnd(cost)}';
        break;

      case EconomicsToolType.breakEvenPrice:
        if (cost == null || cost <= 0) {
          setState(() => _errorMessage = 'Nhập Chi phí (> 0 đ).');
          return;
        }
        if (yieldQty == null || yieldQty <= 0) {
          setState(() => _errorMessage = 'Nhập Sản lượng (> 0 $u).');
          return;
        }
        final bePrice = cost / yieldQty;
        primary = '${_formatVnd(bePrice)} / $u';
        secondary = 'Chi ${_formatVnd(cost)} ÷ ${_formatQty(yieldQty)} $u';
        inputSummary =
            'Chi phí: ${_formatVnd(cost)} · Sản lượng: ${_formatQty(yieldQty)} $u';
        break;
    }

    setState(() {
      _resultHeadline = primary;
      _resultSubline = secondary;
    });

    await widget.library.addRecentCalculation(
      RecentCalculationRecord(
        id: 'calc_${DateTime.now().millisecondsSinceEpoch}',
        toolType: _activeTool.key,
        toolTitle: _activeTool.title,
        inputSummary: inputSummary,
        primaryResult: primary,
        secondaryDetail: secondary,
        createdAt: DateTime.now(),
      ),
    );
  }

  bool get _needsCost =>
      _activeTool == EconomicsToolType.breakEvenYield ||
      _activeTool == EconomicsToolType.estimatedProfit ||
      _activeTool == EconomicsToolType.breakEvenPrice;

  bool get _needsPrice =>
      _activeTool == EconomicsToolType.breakEvenYield ||
      _activeTool == EconomicsToolType.maxInputBudget ||
      _activeTool == EconomicsToolType.estimatedProfit;

  bool get _needsYield =>
      _activeTool == EconomicsToolType.maxInputBudget ||
      _activeTool == EconomicsToolType.estimatedProfit ||
      _activeTool == EconomicsToolType.breakEvenPrice;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.library,
      builder: (context, _) {
        final history = widget.library.recentCalculations;

        return Scaffold(
          backgroundColor: PlantixTheme.background,
          appBar: AppBar(
            title: const Text('Kinh tế mùa vụ'),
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
                  label: 'Tính toán',
                  icon: Icons.calculate_rounded,
                  fullWidth: true,
                  onPressed: _calculateAndSave,
                ),
              ),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
            children: [
              // 1. Header Soft 3D Clay với biểu tượng economics_3d.png + đơn vị
              StaggeredFadeSlide(
                index: 0,
                child: Clay3DCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      const Clay3DIcon(
                        'economics_3d.png',
                        size: 48,
                        fallbackIcon: Icons.payments_rounded,
                        fallbackColor: PlantixTheme.amber,
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Chi phí & Lợi nhuận',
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
                              'Hòa vốn · Ngân sách · ROI',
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
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: PlantixTheme.emeraldTint,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: PlantixTheme.emeraldBorder,
                            width: 1,
                          ),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<YieldUnit>(
                            value: _unit,
                            isDense: true,
                            iconEnabledColor: PlantixTheme.emerald,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: PlantixTheme.emerald,
                            ),
                            selectedItemBuilder: (_) => YieldUnit.values
                                .map(
                                  (u) => Center(
                                    child: Text(
                                      'ĐV: ${u.code}',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: PlantixTheme.emerald,
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                            items: YieldUnit.values
                                .map(
                                  (u) => DropdownMenuItem(
                                    value: u,
                                    child: Text(u.fullLabel),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setState(() => _unit = v);
                              }
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // 2. Bộ chọn 4 công cụ kinh tế bằng Tactile3DPillChip
              StaggeredFadeSlide(
                index: 1,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: EconomicsToolType.values.map((tool) {
                    final active = _activeTool == tool;
                    return Tactile3DPillChip(
                      label: tool.title,
                      selected: active,
                      compact: true,
                      onTap: () {
                        setState(() {
                          _activeTool = tool;
                          _errorMessage = null;
                          _resultHeadline = null;
                          _resultSubline = null;
                        });
                      },
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 14),

              // 3. Thẻ nhập liệu & công thức 1 dòng
              StaggeredFadeSlide(
                index: 2,
                child: Clay3DCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: PlantixTheme.sageCardDecoration(radius: 12),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.functions_rounded,
                              size: 16,
                              color: PlantixTheme.primary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                _formulaDescription(_activeTool),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: PlantixTheme.primaryDark,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // GIỮ ĐÚNG THỨ TỰ TextField (yield -> price -> cost) cho test!
                      if (_needsYield) ...[
                        _numberField(
                          controller: _yieldCtrl,
                          label: 'Sản lượng thu hoạch *',
                          hint: 'VD: 500',
                          suffix: _unit.code,
                        ),
                        const SizedBox(height: 12),
                      ],

                      if (_needsPrice) ...[
                        _numberField(
                          controller: _priceCtrl,
                          label: 'Giá bán đầu ra *',
                          hint: 'VD: 25000',
                          suffix: 'đ/${_unit.code}',
                        ),
                        if (_needsCost) const SizedBox(height: 12),
                      ],

                      if (_needsCost)
                        _numberField(
                          controller: _costCtrl,
                          label: 'Chi phí đầu vào *',
                          hint: 'VD: 4500000',
                          suffix: 'đ',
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

              // 4. Thẻ kết quả KPI nổi bật với SmoothMetricText
              if (_resultHeadline != null) ...[
                const SizedBox(height: 14),
                Clay3DCard(
                  elevated: true,
                  padding: const EdgeInsets.all(18),
                  color: _isNegativeProfit
                      ? PlantixTheme.coralTint
                      : PlantixTheme.surface,
                  gradient:
                      _isNegativeProfit ? null : PlantixTheme.heroGradient,
                  borderColor: _isNegativeProfit
                      ? PlantixTheme.coral.withValues(alpha: 0.35)
                      : Colors.white.withValues(alpha: 0.16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: _isNegativeProfit
                            ? BoxDecoration(
                                color: PlantixTheme.coral
                                    .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(999),
                              )
                            : PlantixTheme.glassPillDecoration(),
                        child: Text(
                          _activeTool.title.toUpperCase(),
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                            color: _isNegativeProfit
                                ? PlantixTheme.coralText
                                : Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: SmoothMetricText(
                          _resultHeadline!,
                          style: PlantixTheme.tabularValueStyle(
                            fontSize: 30,
                            color: _isNegativeProfit
                                ? PlantixTheme.coralText
                                : Colors.white,
                          ),
                        ),
                      ),
                      if (_resultSubline != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          _resultSubline!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            height: 1.38,
                            color: _isNegativeProfit
                                ? PlantixTheme.textPrimary
                                : Colors.white.withValues(alpha: 0.9),
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 14),

              // 5. Danh sách lịch sử 20 lần tính gần đây trong Clay3DCard
              StaggeredFadeSlide(
                index: 3,
                child: Clay3DCard(
                  padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Lịch sử tính (${history.length}/20)',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.2,
                                color: PlantixTheme.textPrimary,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                          if (history.isNotEmpty)
                            TextButton(
                              onPressed: widget.library.clearRecentCalculations,
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                foregroundColor: PlantixTheme.coral,
                              ),
                              child: const Text(
                                'Xóa hết',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (history.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(top: 4, bottom: 6, right: 6),
                          child: Text(
                            'Tự lưu tối đa 20 lần tính gần nhất.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: PlantixTheme.textMuted,
                            ),
                          ),
                        )
                      else
                        ...history.asMap().entries.map((entry) {
                          final idx = entry.key;
                          final rec = entry.value;
                          return Column(
                            children: [
                              if (idx > 0) const Divider(height: 1),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 3),
                                                decoration: BoxDecoration(
                                                  color: PlantixTheme
                                                      .emeraldSurface,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          999),
                                                  border: Border.all(
                                                    color: PlantixTheme
                                                        .emeraldBorder,
                                                    width: 1,
                                                  ),
                                                ),
                                                child: Text(
                                                  rec.toolTitle,
                                                  style: const TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w700,
                                                    color: PlantixTheme.emerald,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  rec.primaryResult,
                                                  style: PlantixTheme
                                                      .tabularValueStyle(
                                                    fontSize: 14.5,
                                                  ),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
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
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () => widget.library
                                          .deleteRecentCalculation(rec.id),
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 17,
                                        color: PlantixTheme.textMuted,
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
              ),
            ],
          ),
        );
      },
    );
  }

  String _formulaDescription(EconomicsToolType tool) {
    switch (tool) {
      case EconomicsToolType.breakEvenYield:
        return 'Chi phí đầu vào ÷ Giá bán đầu ra';
      case EconomicsToolType.maxInputBudget:
        return 'Sản lượng thu hoạch × Giá bán đầu ra';
      case EconomicsToolType.estimatedProfit:
        return '(Sản lượng × Giá bán) − Chi phí đầu vào';
      case EconomicsToolType.breakEvenPrice:
        return 'Chi phí đầu vào ÷ Sản lượng thu hoạch';
    }
  }

  Widget _numberField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required String suffix,
  }) {
    return TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
      ],
      style: const TextStyle(
        fontWeight: FontWeight.w700,
        fontFeatures: [FontFeature.tabularFigures()],
      ),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        suffixText: suffix,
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
      ),
    );
  }
}
