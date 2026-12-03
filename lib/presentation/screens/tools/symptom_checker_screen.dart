import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../data/models/agri_models.dart';
import '../../state/agri_library_controller.dart';
import '../../widgets/disease_visual_banner.dart';
import '../details/crop_detail_screen.dart';

/// Nghiệp vụ Chẩn đoán Sâu bệnh (Heal Your Crop):
/// Chẩn đoán 3 bước trực quan theo Triệu chứng (Cây -> Bộ phận -> Dấu hiệu)
/// + lưu tự động vào Lịch sử chẩn đoán.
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
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
        children: [
          // Bước 1: Chọn cây trồng
          const Text(
            '1. Chọn loại cây đang bị bệnh',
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
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text('Tất cả cây'),
                    selected: _selectedCropId == null,
                    selectedColor: PlantixTheme.primary,
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: _selectedCropId == null
                          ? Colors.white
                          : PlantixTheme.textPrimary,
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
                      avatar: Text(crop.emoji),
                      label: Text(crop.nameVi),
                      selected: active,
                      selectedColor: PlantixTheme.primary,
                      labelStyle: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: active ? Colors.white : PlantixTheme.textPrimary,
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

          const SizedBox(height: 18),

          // Bước 2: Chọn bộ phận bị hại
          const Text(
            '2. Bộ phận có dấu hiệu bất thường',
            style: TextStyle(
              fontSize: 15,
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
                selectedColor: PlantixTheme.primary,
                backgroundColor: PlantixTheme.surface,
                labelStyle: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: active ? Colors.white : PlantixTheme.textPrimary,
                ),
                side: BorderSide(
                  color: active ? PlantixTheme.primary : PlantixTheme.border,
                ),
                onSelected: (_) => setState(() {
                  _selectedPart = part;
                  _selectedTags.clear();
                }),
              );
            }).toList(),
          ),

          const SizedBox(height: 18),

          // Bước 3: Chọn triệu chứng quan sát
          const Text(
            '3. Chọn dấu hiệu bạn quan sát thấy',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: PlantixTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: availableTags.map((tag) {
              final selected = _selectedTags.contains(tag);
              return FilterChip(
                label: Text(tag),
                selected: selected,
                selectedColor: PlantixTheme.primaryTint,
                checkmarkColor: PlantixTheme.primary,
                backgroundColor: PlantixTheme.surface,
                labelStyle: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected
                      ? PlantixTheme.primaryDark
                      : PlantixTheme.textPrimary,
                ),
                side: BorderSide(
                  color: selected ? PlantixTheme.primary : PlantixTheme.border,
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
            decoration: InputDecoration(
              hintText: 'Mô tả thêm (tùy chọn, vd: có mùi hôi, mốc trắng...)',
              hintStyle: const TextStyle(
                  fontSize: 13, color: PlantixTheme.textMuted),
              filled: true,
              fillColor: PlantixTheme.surface,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: PlantixTheme.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: PlantixTheme.border),
              ),
            ),
          ),

          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: PlantixTheme.primary,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
              ),
              onPressed: _isRunning ? null : _runDiagnosis,
              icon: const Icon(Icons.fact_check_outlined, size: 20),
              label: Text(
                _isRunning ? 'Đang phân tích...' : 'Chẩn đoán ngay',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),

          // Kết quả chẩn đoán Top-3
          if (_latestResult != null) ...[
            const SizedBox(height: 22),
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Kết quả nghi ngờ cao nhất',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
                Text(
                  'Đã lưu lịch sử',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: PlantixTheme.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_latestResult!.predictions.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: PlantixTheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: PlantixTheme.border),
                ),
                child: const Text(
                  'Chưa khớp rõ bệnh nào. Hãy thử chọn thêm 1–2 dấu hiệu phía trên.',
                  style: TextStyle(color: PlantixTheme.textSecondary),
                ),
              )
            else
              ..._latestResult!.predictions.map((pred) {
                final disease = lib.findDiseaseById(pred.diseaseId);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: disease != null
                        ? () => showDiseaseDetailSheet(
                              context,
                              disease: disease,
                              library: lib,
                            )
                        : null,
                    child: Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(
                        color: PlantixTheme.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: pred == _latestResult!.predictions.first
                              ? PlantixTheme.primary
                              : PlantixTheme.border,
                          width: pred == _latestResult!.predictions.first
                              ? 1.5
                              : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          if (disease != null)
                            DiseaseVisualCard(
                              disease: disease,
                              width: 54,
                              height: 54,
                              borderRadius: 14,
                            )
                          else
                            Container(
                              width: 54,
                              height: 54,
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
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w800,
                                          color: PlantixTheme.textPrimary,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: PlantixTheme.primaryTint,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        '${pred.confidence.toStringAsFixed(0)}%',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: PlantixTheme.primaryDark,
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
                                    fontSize: 12,
                                    color: PlantixTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded,
                              color: PlantixTheme.textMuted),
                        ],
                      ),
                    ),
                  ),
                );
              }),
          ],
        ],
      ),
    );
  }
}
