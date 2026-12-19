import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../data/models/agri_models.dart';
import '../../state/agri_library_controller.dart';
import '../../widgets/disease_visual_banner.dart';
import '../details/crop_detail_screen.dart';

/// Nghiệp vụ Chẩn đoán Sâu bệnh (Heal Your Crop):
/// Chẩn đoán trực quan theo Triệu chứng (Cây -> Bộ phận -> Dấu hiệu)
/// và tự động lưu vào Lịch sử chẩn đoán.
class SymptomCheckerScreen extends StatefulWidget {
  final AgriLibraryController library;
  final String? initialCropId;

  const SymptomCheckerScreen({
    super.key,
    required this.library,
    this.initialCropId,
  });

  @override
  State<SymptomCheckerScreen> createState() => _SymptomCheckerScreenState();
}

class _SymptomCheckerScreenState extends State<SymptomCheckerScreen> {
  String? _selectedCropId;
  String _selectedPart = 'Lá';
  final Set<String> _selectedTags = {};
  final TextEditingController _noteCtrl = TextEditingController();
  DiagnosisHistoryRecord? _latestResult;
  bool _isRunning = false;

  static const _parts = ['Lá', 'Thân', 'Quả', 'Rễ', 'Hoa'];

  @override
  void initState() {
    super.initState();
    _selectedCropId = widget.initialCropId;
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _runDiagnosis() async {
    setState(() => _isRunning = true);
    final res = await widget.library.runSymptomDiagnosis(
      cropId: _selectedCropId,
      affectedPart: _selectedPart,
      selectedSymptoms: _selectedTags.toList(),
      freeText: _noteCtrl.text,
    );
    if (!mounted) return;
    setState(() {
      _latestResult = res;
      _isRunning = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final lib = widget.library;
    final availableTags = lib.symptomTagsForPart(
      _selectedPart,
      cropId: _selectedCropId,
    );

    return Scaffold(
      backgroundColor: PlantixTheme.background,
      appBar: AppBar(
        title: const Text('Chẩn đoán sâu bệnh'),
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
                onPressed: _isRunning ? null : _runDiagnosis,
                icon: _isRunning
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.fact_check_outlined, size: 20),
                label: Text(
                  _isRunning ? 'Đang phân tích...' : 'Chẩn đoán ngay',
                ),
              ),
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          // Dải hướng dẫn 3 bước gọn gàng nền sage
          Container(
            width: double.infinity,
            color: PlantixTheme.sageBg,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: const Row(
              children: [
                Icon(
                  Icons.biotech_rounded,
                  size: 18,
                  color: PlantixTheme.emerald,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '1. Chọn cây  ·  2. Bộ phận bị hại  ·  3. Dấu hiệu thực tế',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: PlantixTheme.primaryDark,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Dải 1: Chọn cây trồng & Bộ phận bị hại
          Container(
            width: double.infinity,
            color: PlantixTheme.surface,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Loại cây trồng',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: const Text('Tất cả cây'),
                          selected: _selectedCropId == null,
                          showCheckmark: false,
                          selectedColor: PlantixTheme.primary,
                          backgroundColor: PlantixTheme.surfaceSubtle,
                          side: _selectedCropId == null
                              ? BorderSide.none
                              : const BorderSide(
                                  color: PlantixTheme.inputBorder,
                                ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                          labelStyle: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: _selectedCropId == null
                                ? Colors.white
                                : PlantixTheme.textSecondary,
                          ),
                          onSelected: (_) => setState(() {
                            _selectedCropId = null;
                            _selectedTags.clear();
                          }),
                        ),
                      ),
                      ...lib.crops.map((crop) {
                        final active = _selectedCropId == crop.id;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            avatar: Text(
                              crop.emoji,
                              style: const TextStyle(fontSize: 14),
                            ),
                            label: Text(crop.nameVi),
                            selected: active,
                            showCheckmark: false,
                            selectedColor: PlantixTheme.primary,
                            backgroundColor: PlantixTheme.surfaceSubtle,
                            side: active
                                ? BorderSide.none
                                : const BorderSide(
                                    color: PlantixTheme.inputBorder,
                                  ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                            labelStyle: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: active
                                  ? Colors.white
                                  : PlantixTheme.textSecondary,
                            ),
                            onSelected: (_) => setState(() {
                              _selectedCropId = crop.id;
                              _selectedTags.clear();
                            }),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Divider(height: 1),
                ),
                const Text(
                  'Bộ phận có dấu hiệu bất thường',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _parts.map((part) {
                    final active = _selectedPart == part;
                    return ChoiceChip(
                      label: Text(part),
                      selected: active,
                      showCheckmark: false,
                      selectedColor: PlantixTheme.primary,
                      backgroundColor: PlantixTheme.surfaceSubtle,
                      side: active
                          ? BorderSide.none
                          : const BorderSide(color: PlantixTheme.inputBorder),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      labelStyle: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color:
                            active ? Colors.white : PlantixTheme.textSecondary,
                      ),
                      onSelected: (_) => setState(() {
                        _selectedPart = part;
                        _selectedTags.clear();
                      }),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // Dải 2: Triệu chứng & mô tả bổ sung
          Container(
            width: double.infinity,
            color: PlantixTheme.surface,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Dấu hiệu quan sát thấy',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                if (availableTags.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: Text(
                      'Chưa có thẻ triệu chứng riêng cho bộ phận này, bạn có thể nhập mô tả bên dưới.',
                      style: TextStyle(
                        fontSize: 13,
                        color: PlantixTheme.textSecondary,
                      ),
                    ),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: availableTags.map((tag) {
                      final selected = _selectedTags.contains(tag);
                      return FilterChip(
                        label: Text(tag),
                        selected: selected,
                        selectedColor: PlantixTheme.emeraldTint,
                        checkmarkColor: PlantixTheme.emerald,
                        backgroundColor: PlantixTheme.surfaceSubtle,
                        side: BorderSide(
                          color: selected
                              ? PlantixTheme.emeraldBorder
                              : PlantixTheme.inputBorder,
                          width: 1,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        labelStyle: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: selected
                              ? PlantixTheme.emerald
                              : PlantixTheme.textSecondary,
                        ),
                        onSelected: (v) {
                          setState(() {
                            if (v) {
                              _selectedTags.add(tag);
                            } else {
                              _selectedTags.remove(tag);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                const SizedBox(height: 14),
                TextField(
                  controller: _noteCtrl,
                  decoration: const InputDecoration(
                    hintText:
                        'Mô tả thêm (tùy chọn, vd: có mùi hôi, mốc trắng...)',
                  ),
                ),
              ],
            ),
          ),

          // Dải 3: Kết quả chẩn đoán Top-3
          if (_latestResult != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              color: PlantixTheme.surface,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Kết quả nghi ngờ cao nhất',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                            color: PlantixTheme.textPrimary,
                          ),
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.check_circle_outline_rounded,
                            size: 14,
                            color: PlantixTheme.emerald,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Đã lưu lịch sử',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: PlantixTheme.emerald,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_latestResult!.predictions.isEmpty)
                    const Text(
                      'Chưa khớp rõ bệnh nào. Hãy thử chọn thêm 1–2 dấu hiệu phía trên.',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: PlantixTheme.textSecondary,
                      ),
                    )
                  else ...[
                    // Kết quả khả năng cao nhất (#1)
                    _buildPredictionCard(
                      context: context,
                      lib: lib,
                      pred: _latestResult!.predictions.first,
                      isTopMatch: true,
                    ),
                    // Các kết quả tham khảo tiếp theo (#2, #3) phẳng
                    if (_latestResult!.predictions.length > 1) ...[
                      const SizedBox(height: 8),
                      for (var i = 1;
                          i < _latestResult!.predictions.length;
                          i++) ...[
                        if (i > 1)
                          const Divider(
                            height: 1,
                            indent: 68,
                          ),
                        _buildPredictionRow(
                          context: context,
                          lib: lib,
                          pred: _latestResult!.predictions[i],
                          isTopMatch: false,
                        ),
                      ],
                    ],
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPredictionCard({
    required BuildContext context,
    required AgriLibraryController lib,
    required DiagnosisPrediction pred,
    required bool isTopMatch,
  }) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: PlantixTheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: PlantixTheme.emerald, width: 1.5),
        boxShadow: PlantixTheme.cardShadow,
      ),
      child: _buildPredictionRow(
        context: context,
        lib: lib,
        pred: pred,
        isTopMatch: isTopMatch,
      ),
    );
  }

  Widget _buildPredictionRow({
    required BuildContext context,
    required AgriLibraryController lib,
    required DiagnosisPrediction pred,
    required bool isTopMatch,
  }) {
    final disease = lib.findDiseaseById(pred.diseaseId);
    final Color pillBg;
    final Color pillFg;
    final Color pillBorder;
    if (isTopMatch && pred.confidence >= 65) {
      pillBg = PlantixTheme.emerald;
      pillFg = Colors.white;
      pillBorder = PlantixTheme.emerald;
    } else if (pred.confidence >= 65) {
      pillBg = PlantixTheme.emeraldTint;
      pillFg = PlantixTheme.emerald;
      pillBorder = PlantixTheme.emeraldBorder;
    } else if (pred.confidence >= 45) {
      pillBg = PlantixTheme.amberTint;
      pillFg = PlantixTheme.amberText;
      pillBorder = PlantixTheme.amber.withValues(alpha: 0.3);
    } else {
      pillBg = PlantixTheme.coralTint;
      pillFg = PlantixTheme.coralText;
      pillBorder = PlantixTheme.coral.withValues(alpha: 0.25);
    }

    return InkWell(
      onTap: disease != null
          ? () => showDiseaseDetailSheet(
                context,
                disease: disease,
                library: lib,
              )
          : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            if (disease != null)
              DiseaseVisualCard(
                disease: disease,
                width: 56,
                height: 56,
                borderRadius: 14,
              )
            else
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: PlantixTheme.coralTint,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.healing_outlined,
                  color: PlantixTheme.coral,
                ),
              ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          pred.nameVi,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: PlantixTheme.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 9, vertical: 3),
                        decoration: BoxDecoration(
                          color: pillBg,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: pillBorder, width: 1),
                        ),
                        child: Text(
                          '${pred.confidence.toStringAsFixed(0)}%',
                          style: PlantixTheme.tabularValueStyle(
                            fontSize: 12,
                            color: pillFg,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    pred.matchedReasons.isNotEmpty
                        ? pred.matchedReasons.join(' · ')
                        : pred.agentType,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: PlantixTheme.textMuted,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            const Icon(
              Icons.chevron_right_rounded,
              color: PlantixTheme.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}
