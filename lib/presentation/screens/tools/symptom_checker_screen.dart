import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../core/utils/ai_text_formatter.dart';
import '../../../data/models/agri_models.dart';
import '../../state/agri_library_controller.dart';
import '../../widgets/disease_visual_banner.dart';
import '../../widgets/formatted_ai_text.dart';
import '../../widgets/scientific_source_badge.dart';
import '../../widgets/tactile_3d/tactile_3d.dart';
import '../details/crop_detail_screen.dart';

/// Nghiệp vụ Chẩn đoán Sâu bệnh (Heal Your Crop) theo phong cách Soft 3D Clay:
/// Chọn Cây -> Bộ phận -> Triệu chứng thực tế -> Kết quả kèm ảnh bệnh thật & thanh độ tin cậy.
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
              label: _isRunning ? 'Đang phân tích...' : 'Chẩn đoán ngay',
              icon: Icons.fact_check_rounded,
              isLoading: _isRunning,
              enabled: !_isRunning,
              fullWidth: true,
              onPressed: _runDiagnosis,
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
        children: [
          // 1. Header Soft 3D Clay với leaf_scan_3d.png
          StaggeredFadeSlide(
            index: 0,
            child: Clay3DCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Clay3DIcon(
                    'leaf_scan_3d.png',
                    size: 48,
                    fallbackIcon: Icons.document_scanner_rounded,
                    fallbackColor: PlantixTheme.coral,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Kiểm tra triệu chứng',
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
                          '1. Cây  ·  2. Bộ phận  ·  3. Dấu hiệu',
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
                          source: 'EPPO Global Database · 40 dịch hại',
                        ),
                      ],
                    ),
                  ),
                  if (_selectedTags.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        color: PlantixTheme.emeraldTint,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: PlantixTheme.emeraldBorder,
                          width: 1,
                        ),
                      ),
                      child: SmoothMetricText(
                        '${_selectedTags.length} thẻ',
                        style: PlantixTheme.tabularValueStyle(
                          fontSize: 11.5,
                          color: PlantixTheme.emerald,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 2. Chọn cây trồng & bộ phận bị hại
          StaggeredFadeSlide(
            index: 1,
            child: Clay3DCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Loại cây trồng',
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
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Tactile3DPillChip(
                            label: 'Tất cả cây',
                            selected: _selectedCropId == null,
                            compact: true,
                            onTap: () => setState(() {
                              _selectedCropId = null;
                              _selectedTags.clear();
                            }),
                          ),
                        ),
                        ...lib.crops.map((crop) {
                          final active = _selectedCropId == crop.id;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: Tactile3DPillChip(
                              emoji: crop.emoji,
                              label: crop.nameVi,
                              selected: active,
                              compact: true,
                              onTap: () => setState(() {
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
                    padding: EdgeInsets.symmetric(vertical: 14),
                    child: Divider(height: 1),
                  ),
                  const Text(
                    'Bộ phận bị hại',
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
                    children: _parts.map((part) {
                      final active = _selectedPart == part;
                      return Tactile3DPillChip(
                        label: part,
                        selected: active,
                        compact: true,
                        onTap: () => setState(() {
                          _selectedPart = part;
                          _selectedTags.clear();
                        }),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 3. Dấu hiệu quan sát thấy
          StaggeredFadeSlide(
            index: 2,
            child: Clay3DCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Dấu hiệu quan sát',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: PlantixTheme.textPrimary,
                          ),
                        ),
                      ),
                      if (_selectedTags.isNotEmpty)
                        GestureDetector(
                          onTap: () => setState(_selectedTags.clear),
                          child: const Text(
                            'Bỏ chọn',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: PlantixTheme.coral,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (availableTags.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 10),
                      child: Text(
                        'Chưa có thẻ sẵn — nhập mô tả bên dưới.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: PlantixTheme.textMuted,
                        ),
                      ),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: availableTags.map((tag) {
                        final selected = _selectedTags.contains(tag);
                        return Tactile3DPillChip(
                          label: tag,
                          selected: selected,
                          compact: true,
                          selectedColor: PlantixTheme.emeraldGlow,
                          onTap: () {
                            setState(() {
                              if (selected) {
                                _selectedTags.remove(tag);
                              } else {
                                _selectedTags.add(tag);
                              }
                            });
                          },
                        );
                      }).toList(),
                    ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _noteCtrl,
                    decoration: InputDecoration(
                      hintText: 'Ghi chú thêm (vd: mùi hôi, mốc trắng...)',
                      filled: true,
                      fillColor: PlantixTheme.surfaceSubtle,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide:
                            const BorderSide(color: PlantixTheme.inputBorder),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide:
                            const BorderSide(color: PlantixTheme.inputBorder),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: const BorderSide(
                            color: PlantixTheme.emeraldGlow, width: 1.6),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 4. Kết quả chẩn đoán Top-3 bằng Clay3DCard với ảnh thật & thanh độ tin cậy
          if (_latestResult != null) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Kết quả nghi ngờ',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                      color: PlantixTheme.textPrimary,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: PlantixTheme.emeraldTint,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: PlantixTheme.emeraldBorder,
                      width: 1,
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_circle_rounded,
                        size: 13,
                        color: PlantixTheme.emerald,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Đã lưu',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: PlantixTheme.emerald,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_latestResult!.predictions.isEmpty)
              const Clay3DCard(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Chưa khớp rõ bệnh nào. Chọn thêm 1–2 dấu hiệu phía trên.',
                  style: TextStyle(
                    fontSize: 13,
                    color: PlantixTheme.textSecondary,
                  ),
                ),
              )
            else
              ..._latestResult!.predictions.asMap().entries.map((entry) {
                final idx = entry.key;
                final pred = entry.value;
                return Padding(
                  padding: EdgeInsets.only(bottom: idx == 0 ? 12 : 10),
                  child: StaggeredFadeSlide(
                    index: idx,
                    child: _buildPredictionCard(
                      context: context,
                      lib: lib,
                      pred: pred,
                      isTopMatch: idx == 0,
                    ),
                  ),
                );
              }),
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
    final disease = lib.findDiseaseById(pred.diseaseId);
    final Color barColor;
    final Color pillBg;
    final Color pillFg;
    final Color pillBorder;

    if (pred.confidence >= 65) {
      barColor = PlantixTheme.emeraldGlow;
      pillBg = isTopMatch ? PlantixTheme.primary : PlantixTheme.emeraldTint;
      pillFg = isTopMatch ? Colors.white : PlantixTheme.emerald;
      pillBorder =
          isTopMatch ? PlantixTheme.primary : PlantixTheme.emeraldBorder;
    } else if (pred.confidence >= 45) {
      barColor = PlantixTheme.amber;
      pillBg = PlantixTheme.amberTint;
      pillFg = PlantixTheme.amberText;
      pillBorder = PlantixTheme.amber.withValues(alpha: 0.3);
    } else {
      barColor = PlantixTheme.coral;
      pillBg = PlantixTheme.coralTint;
      pillFg = PlantixTheme.coralText;
      pillBorder = PlantixTheme.coral.withValues(alpha: 0.25);
    }

    final confidenceRatio = (pred.confidence / 100.0).clamp(0.06, 1.0);

    return Clay3DCard(
      elevated: isTopMatch,
      borderRadius: 20,
      borderColor: isTopMatch ? PlantixTheme.emeraldGlow : PlantixTheme.border,
      padding: const EdgeInsets.all(14),
      onTap: disease != null
          ? () => showDiseaseDetailSheet(
                context,
                disease: disease,
                library: lib,
              )
          : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (disease != null)
            DiseaseVisualCard(
              disease: disease,
              width: isTopMatch ? 64 : 56,
              height: isTopMatch ? 64 : 56,
              borderRadius: 15,
            )
          else
            Container(
              width: isTopMatch ? 64 : 56,
              height: isTopMatch ? 64 : 56,
              decoration: BoxDecoration(
                color: PlantixTheme.coralTint,
                borderRadius: BorderRadius.circular(15),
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
                        AiTextFormatter.sanitizePlainText(pred.nameVi),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: isTopMatch ? 15.5 : 14.5,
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
                      child: SmoothMetricText(
                        '${pred.confidence.toStringAsFixed(0)}%',
                        style: PlantixTheme.tabularValueStyle(
                          fontSize: 12,
                          color: pillFg,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                // Thanh tiến độ độ tin cậy mượt mà
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    height: 6,
                    width: double.infinity,
                    color: PlantixTheme.surfaceMuted,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0.0, end: confidenceRatio),
                      duration: PlantixTheme.smoothDuration,
                      curve: PlantixTheme.smoothCurve,
                      builder: (context, frac, _) {
                        return FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: frac,
                          child: Container(
                            decoration: BoxDecoration(
                              color: barColor,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                FormattedAiText(
                  text: pred.matchedReasons.isNotEmpty
                      ? pred.matchedReasons.join(' · ')
                      : pred.agentType,
                  compact: true,
                  maxLines: 2,
                  baseStyle: const TextStyle(
                    fontSize: 12,
                    color: PlantixTheme.textMuted,
                    height: 1.32,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          const Icon(
            Icons.chevron_right_rounded,
            color: PlantixTheme.textMuted,
            size: 20,
          ),
        ],
      ),
    );
  }
}
