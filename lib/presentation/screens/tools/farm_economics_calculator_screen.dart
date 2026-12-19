import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../data/models/agri_models.dart';
import '../../state/agri_library_controller.dart';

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
/// - Sản lượng cần đạt (để bù đắp chi phí)
/// - Ngân sách đầu vào tối đa (= sản lượng thu hoạch × giá bán)
/// - Lợi nhuận ước tính (= sản lượng × giá bán − chi phí)
/// - Giá hòa vốn (= chi phí / sản lượng thu hoạch)
/// Tất cả đều lưu vào "Tính toán gần đây" (tối đa 20 kết quả gần nhất).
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
          setState(
              () => _errorMessage = 'Vui lòng nhập Chi phí đầu vào (> 0 đ).');
          return;
        }
        if (price == null || price <= 0) {
          setState(
              () => _errorMessage = 'Vui lòng nhập Giá bán đầu ra (> 0 đ/$u).');
          return;
        }
        final reqYield = cost / price;
        primary = '${_formatQty(reqYield)} $u';
        secondary =
            'Mức tối thiểu cần thu để bù ${_formatVnd(cost)} chi phí với giá ${_formatVnd(price)}/$u.';
        inputSummary =
            'Chi phí: ${_formatVnd(cost)} · Giá bán: ${_formatVnd(price)}/$u';
        break;

      case EconomicsToolType.maxInputBudget:
        if (yieldQty == null || yieldQty <= 0) {
          setState(() =>
              _errorMessage = 'Vui lòng nhập Sản lượng thu hoạch (> 0 $u).');
          return;
        }
        if (price == null || price <= 0) {
          setState(
              () => _errorMessage = 'Vui lòng nhập Giá bán đầu ra (> 0 đ/$u).');
          return;
        }
        final maxBudget = yieldQty * price;
        primary = _formatVnd(maxBudget);
        secondary =
            'Ngân sách tối đa (${_formatQty(yieldQty)} $u × ${_formatVnd(price)}/$u) để đạt điểm hòa vốn.';
        inputSummary =
            'Sản lượng: ${_formatQty(yieldQty)} $u · Giá bán: ${_formatVnd(price)}/$u';
        break;

      case EconomicsToolType.estimatedProfit:
        if (yieldQty == null || yieldQty <= 0) {
          setState(() =>
              _errorMessage = 'Vui lòng nhập Sản lượng thu hoạch (> 0 $u).');
          return;
        }
        if (price == null || price <= 0) {
          setState(
              () => _errorMessage = 'Vui lòng nhập Giá bán đầu ra (> 0 đ/$u).');
          return;
        }
        if (cost == null || cost < 0) {
          setState(
              () => _errorMessage = 'Vui lòng nhập Chi phí đầu vào (≥ 0 đ).');
          return;
        }
        final revenue = yieldQty * price;
        final profit = revenue - cost;
        final roiText = cost > 0
            ? ' · Tỷ suất: ${((profit / cost) * 100).toStringAsFixed(1)}%'
            : '';
        _isNegativeProfit = profit < 0;
        primary = _formatVnd(profit);
        secondary =
            'Doanh thu: ${_formatVnd(revenue)} − Chi phí: ${_formatVnd(cost)}$roiText';
        inputSummary =
            'Thu: ${_formatQty(yieldQty)} $u × ${_formatVnd(price)}/$u · Chi: ${_formatVnd(cost)}';
        break;

      case EconomicsToolType.breakEvenPrice:
        if (cost == null || cost <= 0) {
          setState(
              () => _errorMessage = 'Vui lòng nhập Chi phí đầu vào (> 0 đ).');
          return;
        }
        if (yieldQty == null || yieldQty <= 0) {
          setState(() =>
              _errorMessage = 'Vui lòng nhập Sản lượng thu hoạch (> 0 $u).');
          return;
        }
        final bePrice = cost / yieldQty;
        primary = '${_formatVnd(bePrice)} / $u';
        secondary =
            'Giá bán tối thiểu mỗi $u để thu hồi đủ ${_formatVnd(cost)} chi phí.';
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
            title: const Text('Tính kinh tế & lợi nhuận'),
          ),
          bottomNavigationBar: Container(
            decoration: const BoxDecoration(
              color: PlantixTheme.surface,
              border: Border(
                top: BorderSide(color: PlantixTheme.border, width: 1),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _calculateAndSave,
                    icon: const Icon(Icons.calculate_outlined, size: 20),
                    label: const Text('Tính toán'),
                  ),
                ),
              ),
            ),
          ),
          body: ListView(
            padding: const EdgeInsets.only(bottom: 28),
            children: [
              // Bộ chọn 4 chỉ số kinh tế trên nền trắng phẳng edge-to-edge
              Container(
                color: PlantixTheme.surface,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: EconomicsToolType.values.map((tool) {
                    final active = _activeTool == tool;
                    return ChoiceChip(
                      label: Text(tool.title),
                      selected: active,
                      showCheckmark: false,
                      selectedColor: PlantixTheme.primary,
                      backgroundColor: PlantixTheme.surfaceSubtle,
                      side: active
                          ? BorderSide.none
                          : const BorderSide(color: PlantixTheme.inputBorder),
                      labelStyle: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color:
                            active ? Colors.white : PlantixTheme.textSecondary,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                      onSelected: (_) {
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
              const Divider(height: 1),

              // Khu vực nhập liệu phẳng edge-to-edge
              Container(
                color: PlantixTheme.surface,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _activeTool.title,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: PlantixTheme.textPrimary,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 2),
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
                                fontWeight: FontWeight.w700,
                                color: PlantixTheme.emerald,
                              ),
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
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: PlantixTheme.sageCardDecoration(radius: 12),
                      child: Text(
                        _formulaDescription(_activeTool),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: PlantixTheme.primaryDark,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    if (_needsYield) ...[
                      _numberField(
                        controller: _yieldCtrl,
                        label: 'Sản lượng thu hoạch *',
                        hint: 'Ví dụ: 500',
                        suffix: _unit.code,
                      ),
                      const SizedBox(height: 12),
                    ],

                    if (_needsPrice) ...[
                      _numberField(
                        controller: _priceCtrl,
                        label: 'Giá bán đầu ra *',
                        hint: 'Ví dụ: 25000',
                        suffix: 'đ/${_unit.code}',
                      ),
                      const SizedBox(height: 12),
                    ],

                    if (_needsCost) ...[
                      _numberField(
                        controller: _costCtrl,
                        label: 'Chi phí đầu vào (giống, phân, công...) *',
                        hint: 'Ví dụ: 4500000',
                        suffix: 'đ',
                      ),
                    ],

                    if (_errorMessage != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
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
              const Divider(height: 1),

              // Kết quả tính toán nổi bật
              if (_resultHeadline != null) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: _isNegativeProfit ? PlantixTheme.coralTint : null,
                      gradient:
                          _isNegativeProfit ? null : PlantixTheme.heroGradient,
                      borderRadius: BorderRadius.circular(18),
                      border: _isNegativeProfit
                          ? Border.all(
                              color: PlantixTheme.coral.withValues(alpha: 0.35),
                              width: 1,
                            )
                          : null,
                    ),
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
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                              color: _isNegativeProfit
                                  ? PlantixTheme.coralText
                                  : Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _resultHeadline!,
                          style: PlantixTheme.tabularValueStyle(
                            fontSize: 30,
                            color: _isNegativeProfit
                                ? PlantixTheme.coralText
                                : Colors.white,
                          ),
                        ),
                        if (_resultSubline != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _resultSubline!,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.42,
                              color: _isNegativeProfit
                                  ? PlantixTheme.textPrimary
                                  : Colors.white.withValues(alpha: 0.9),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 12),

              // Lịch sử tính toán gần đây (tối đa 20 mục) dạng danh sách phẳng edge-to-edge
              Container(
                color: PlantixTheme.surface,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              'Tính toán gần đây (${history.length}/20)',
                              style: const TextStyle(
                                fontSize: 16,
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
                              child: const Text('Xóa hết'),
                            ),
                        ],
                      ),
                    ),
                    if (history.isEmpty)
                      const Padding(
                        padding: EdgeInsets.fromLTRB(16, 8, 16, 20),
                        child: Text(
                          'Chưa có lịch sử. Hệ thống tự động lưu 20 lần tính gần nhất.',
                          style: TextStyle(
                            fontSize: 13,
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
                            if (idx > 0)
                              const Divider(
                                  height: 1, indent: 16, endIndent: 16),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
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
                                                color:
                                                    PlantixTheme.emeraldSurface,
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                                border: Border.all(
                                                  color: PlantixTheme
                                                      .emeraldBorder,
                                                  width: 1,
                                                ),
                                              ),
                                              child: Text(
                                                rec.toolTitle,
                                                style: const TextStyle(
                                                  fontSize: 11,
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
                                                  fontSize: 15,
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          rec.inputSummary,
                                          style: const TextStyle(
                                            fontSize: 12,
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
                                    icon: const Icon(Icons.close_rounded,
                                        size: 18,
                                        color: PlantixTheme.textMuted),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        );
                      }),
                    const Divider(height: 1),
                  ],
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
        return 'Công thức: Chi phí đầu vào ÷ Giá bán đầu ra';
      case EconomicsToolType.maxInputBudget:
        return 'Công thức: Sản lượng thu hoạch × Giá bán đầu ra';
      case EconomicsToolType.estimatedProfit:
        return 'Công thức: (Sản lượng × Giá bán) − Chi phí đầu vào';
      case EconomicsToolType.breakEvenPrice:
        return 'Công thức: Chi phí đầu vào ÷ Sản lượng thu hoạch';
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
          borderSide: const BorderSide(color: PlantixTheme.emerald, width: 1.5),
        ),
      ),
    );
  }
}
