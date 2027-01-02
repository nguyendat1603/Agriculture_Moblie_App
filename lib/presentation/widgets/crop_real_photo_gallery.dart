import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/plantix_theme.dart';
import '../../data/models/agri_models.dart';
import 'tactile_3d/tactile_3d.dart';

/// Bộ sưu tập ảnh thực tế theo 4 giai đoạn sinh trưởng kèm nút chuyển sang Mô hình 3D 360°.
/// Mặc định hiển thị **Ảnh thực tế** (`_show3DModel = false`) với dải 4 ảnh thu nhỏ chọn giai đoạn
/// và hộp thoại phóng to `InteractiveViewer` kèm hướng dẫn kỹ thuật + nguồn ảnh mở.
class CropRealPhotoGallery extends StatefulWidget {
  final AgriCrop crop;
  final int stageIndex;
  final List<String>? stageLabels;
  final ValueChanged<int>? onStageChanged;
  final double height;
  final double borderRadius;

  const CropRealPhotoGallery({
    super.key,
    required this.crop,
    this.stageIndex = 3,
    this.stageLabels,
    this.onStageChanged,
    this.height = 176.0,
    this.borderRadius = PlantixTheme.radiusControl,
  });

  @override
  State<CropRealPhotoGallery> createState() => _CropRealPhotoGalleryState();
}

class _CropRealPhotoGalleryState extends State<CropRealPhotoGallery> {
  static const List<String> _defaultStageCodes = <String>[
    'seedling',
    'vegetative',
    'flowering',
    'fruiting',
  ];

  static const List<String> _defaultStageLabels = <String>[
    'Cây con',
    'Sinh trưởng',
    'Ra hoa',
    'Thu hoạch',
  ];

  bool _show3DModel = false;
  late int _activeStageIndex;

  @override
  void initState() {
    super.initState();
    _activeStageIndex = widget.stageIndex.clamp(0, 3);
  }

  @override
  void didUpdateWidget(covariant CropRealPhotoGallery oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.stageIndex != oldWidget.stageIndex) {
      _activeStageIndex = widget.stageIndex.clamp(0, 3);
    }
  }

  List<String> get _resolvedLabels {
    final custom = widget.stageLabels;
    if (custom != null && custom.length == 4) {
      return custom;
    }
    return _defaultStageLabels;
  }

  String _stageCodeAt(int index) {
    if (index >= 0 && index < widget.crop.stages.length) {
      return widget.crop.stages[index].stageCode;
    }
    return _defaultStageCodes[index.clamp(0, _defaultStageCodes.length - 1)];
  }

  AgriCropStage? _stageAt(int index) {
    if (index >= 0 && index < widget.crop.stages.length) {
      return widget.crop.stages[index];
    }
    return null;
  }

  void _handleStageTap(int index) {
    final next = index.clamp(0, 3);
    HapticFeedback.selectionClick();
    if (_activeStageIndex != next) {
      setState(() => _activeStageIndex = next);
    }
    widget.onStageChanged?.call(next);
  }

  void _setMode(bool show3D) {
    if (_show3DModel == show3D) return;
    HapticFeedback.selectionClick();
    setState(() => _show3DModel = show3D);
  }

  @override
  Widget build(BuildContext context) {
    final crop = widget.crop;
    final labels = _resolvedLabels;
    final clampedIndex = _activeStageIndex.clamp(0, 3);
    final activeCode = _stageCodeAt(clampedIndex);
    final activeStage = _stageAt(clampedIndex);
    final stageTitle = activeStage?.title ?? labels[clampedIndex];
    final photoAsset = crop.resolvedPhotoAssetForStage(activeCode);
    final rawAttr = crop.resolvedPhotoAttributionForStage(activeCode);
    final attribution =
        rawAttr.isNotEmpty ? rawAttr : 'Wikimedia Commons · ${crop.sourceRef}';

    return LayoutBuilder(
      builder: (context, constraints) {
        // Trong suốt chuyến bay Hero chuyển cảnh từ LibraryTab, chỉ hiển thị khung ảnh gọn tránh tràn kích thước.
        final targetFrameHeight =
            _show3DModel ? math.max(widget.height, 212.0) : widget.height;
        final extraChromeHeight = _show3DModel ? 46.0 : 114.0;
        final isCompactFlight = constraints.hasBoundedHeight &&
            constraints.maxHeight < targetFrameHeight + extraChromeHeight;
        if (isCompactFlight) {
          return ClipRRect(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            child: _show3DModel
                ? Crop3DTurntable(
                    cropId: crop.id,
                    stageIndex: clampedIndex,
                    stageLabels: labels,
                    height: constraints.maxHeight,
                    borderRadius: widget.borderRadius,
                    showStagePills: false,
                    showTopControls: false,
                    onStageChanged: _handleStageTap,
                  )
                : Image.asset(
                    photoAsset,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: double.infinity,
                    cacheWidth: 720,
                    gaplessPlayback: true,
                    errorBuilder: (_, __, ___) => Crop3DTurntable(
                      cropId: crop.id,
                      stageIndex: clampedIndex,
                      stageLabels: labels,
                      height: constraints.maxHeight,
                      borderRadius: widget.borderRadius,
                      showStagePills: false,
                      showTopControls: false,
                      onStageChanged: _handleStageTap,
                    ),
                  ),
          );
        }

        final frameHeight = constraints.hasBoundedHeight
            ? math.min(
                targetFrameHeight,
                math.max(120.0, constraints.maxHeight - extraChromeHeight),
              )
            : targetFrameHeight;

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Bộ chuyển chế độ Ảnh thực tế | Mô hình 3D
            Container(
              height: 34,
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                color: PlantixTheme.surfaceSubtle,
                borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
                border: Border.all(color: PlantixTheme.border, width: 1),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _GalleryModeSegmentButton(
                      key: const Key('crop_view_photo_btn'),
                      label: 'Ảnh thực tế',
                      icon: Icons.photo_camera_outlined,
                      selected: !_show3DModel,
                      onTap: () => _setMode(false),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _GalleryModeSegmentButton(
                      key: const Key('crop_view_3d_btn'),
                      label: 'Mô hình 3D',
                      icon: Icons.view_in_ar_rounded,
                      selected: _show3DModel,
                      onTap: () => _setMode(true),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // 2. Khung hiển thị chính: Ảnh thực tế theo giai đoạn hoặc Bàn xoay 3D 360°
            if (_show3DModel)
              Crop3DTurntable(
                cropId: crop.id,
                stageIndex: clampedIndex,
                stageLabels: labels,
                height: frameHeight,
                borderRadius: widget.borderRadius,
                onStageChanged: _handleStageTap,
              )
            else ...[
              Semantics(
                button: true,
                label: 'Phóng to ảnh ${crop.nameVi} - $stageTitle',
                child: GestureDetector(
                  key: const Key('crop_photo_main_frame'),
                  onTap: () => _openFullscreenModal(
                    context,
                    crop: crop,
                    stageIndex: clampedIndex,
                    stageTitle: stageTitle,
                    stage: activeStage,
                    photoAsset: photoAsset,
                    attribution: attribution,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(widget.borderRadius),
                    child: SizedBox(
                      height: frameHeight,
                      width: double.infinity,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset(
                            photoAsset,
                            fit: BoxFit.cover,
                            width: double.infinity,
                            height: double.infinity,
                            cacheWidth: 720,
                            gaplessPlayback: true,
                            errorBuilder: (_, __, ___) => Crop3DTurntable(
                              cropId: crop.id,
                              stageIndex: clampedIndex,
                              stageLabels: labels,
                              height: frameHeight,
                              borderRadius: widget.borderRadius,
                              onStageChanged: _handleStageTap,
                            ),
                          ),
                          // Nút gợi ý phóng to góc trên phải
                          Positioned(
                            top: 8,
                            right: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.56),
                                borderRadius: BorderRadius.circular(
                                  PlantixTheme.radiusBadge,
                                ),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.24),
                                  width: 0.8,
                                ),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.zoom_in_rounded,
                                    size: 13.5,
                                    color: Colors.white,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Phóng to',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          // Dải chú thích giai đoạn & nguồn ảnh sắc nét ở mép dưới
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Colors.black.withValues(alpha: 0.0),
                                    Colors.black.withValues(alpha: 0.74),
                                  ],
                                ),
                              ),
                              child: Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(10, 22, 10, 8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Giai đoạn ${clampedIndex + 1}/4 · $stageTitle',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                        letterSpacing: -0.1,
                                      ),
                                    ),
                                    const SizedBox(height: 1.5),
                                    Text(
                                      'Nguồn ảnh: $attribution',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w500,
                                        color:
                                            Colors.white.withValues(alpha: 0.86),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // 3. Dải 4 ảnh thu nhỏ chuyển nhanh 4 giai đoạn thực tế
              Row(
                children: [
                  for (var i = 0; i < 4; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(
                      child: _StagePhotoThumbTile(
                        key: Key('crop_stage_thumb_$i'),
                        cropId: crop.id,
                        stageCode: _stageCodeAt(i),
                        photoAsset:
                            crop.resolvedPhotoAssetForStage(_stageCodeAt(i)),
                        label: labels[i],
                        selected: i == clampedIndex,
                        onTap: () => _handleStageTap(i),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        );
      },
    );
  }

  void _openFullscreenModal(
    BuildContext context, {
    required AgriCrop crop,
    required int stageIndex,
    required String stageTitle,
    required AgriCropStage? stage,
    required String photoAsset,
    required String attribution,
  }) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.88),
      builder: (dialogCtx) {
        return Dialog(
          backgroundColor: const Color(0xFF0E1A13),
          insetPadding: EdgeInsets.zero,
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 8, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${crop.nameVi} · Giai đoạn ${stageIndex + 1}/4',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$stageTitle (${crop.scientificName})',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontStyle: FontStyle.italic,
                                color: Colors.white.withValues(alpha: 0.74),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        key: const Key('crop_photo_modal_close'),
                        tooltip: 'Đóng',
                        onPressed: () => Navigator.of(dialogCtx).pop(),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),

                // Zoomable Photo Stage
                Expanded(
                  child: InteractiveViewer(
                    minScale: 1.0,
                    maxScale: 4.5,
                    child: Center(
                      child: Image.asset(
                        photoAsset,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => Crop3DTurntable(
                          cropId: crop.id,
                          stageIndex: stageIndex,
                          height: 260,
                        ),
                      ),
                    ),
                  ),
                ),

                // Scientific Guide + Attribution Footer
                Container(
                  constraints: const BoxConstraints(maxHeight: 210),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.56),
                    border: Border(
                      top: BorderSide(
                        color: Colors.white.withValues(alpha: 0.14),
                      ),
                    ),
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (stage != null) ...[
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              _modalInfoChip(
                                'pH ${stage.idealPh.toStringAsFixed(1)}',
                              ),
                              _modalInfoChip(
                                'EC ${stage.idealEc.toStringAsFixed(1)}',
                              ),
                              _modalInfoChip('NPK ${stage.npkRatio}'),
                              if (stage.duration.isNotEmpty)
                                _modalInfoChip(stage.duration),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (stage.tips.isNotEmpty)
                            Text(
                              stage.tips.join(' • '),
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.4,
                                color: Colors.white.withValues(alpha: 0.92),
                              ),
                            )
                          else
                            Text(
                              crop.shortSummary,
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.4,
                                color: Colors.white.withValues(alpha: 0.92),
                              ),
                            ),
                        ] else
                          Text(
                            crop.shortSummary,
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.4,
                              color: Colors.white.withValues(alpha: 0.92),
                            ),
                          ),
                        const SizedBox(height: 8),
                        Text(
                          'Nguồn ảnh: $attribution',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.white.withValues(alpha: 0.72),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Tham chiếu khoa học: ${crop.sourceRef}',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.white.withValues(alpha: 0.72),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _modalInfoChip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: PlantixTheme.primary.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(PlantixTheme.radiusBadge),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _GalleryModeSegmentButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _GalleryModeSegmentButton({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: PlantixTheme.fastSpringDuration,
          curve: PlantixTheme.smoothCurve,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: selected ? PlantixTheme.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(PlantixTheme.radiusBadge),
          ),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 14.5,
                    color: selected ? Colors.white : PlantixTheme.textSecondary,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.1,
                      color:
                          selected ? Colors.white : PlantixTheme.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StagePhotoThumbTile extends StatelessWidget {
  final String cropId;
  final String stageCode;
  final String photoAsset;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _StagePhotoThumbTile({
    super.key,
    required this.cropId,
    required this.stageCode,
    required this.photoAsset,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: PlantixTheme.fastSpringDuration,
          curve: PlantixTheme.smoothCurve,
          padding: const EdgeInsets.all(2.5),
          decoration: BoxDecoration(
            color: selected
                ? PlantixTheme.primaryTint
                : PlantixTheme.surfaceSubtle,
            borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
            border: Border.all(
              color: selected ? PlantixTheme.primary : PlantixTheme.border,
              width: selected ? 1.8 : 1.0,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: SizedBox(
                  height: 34,
                  width: double.infinity,
                  child: Image.asset(
                    photoAsset,
                    fit: BoxFit.cover,
                    cacheWidth: 180,
                    gaplessPlayback: true,
                    errorBuilder: (_, __, ___) => Center(
                      child: Crop3DThumbnailBadge(
                        cropId: cropId,
                        stageCode: stageCode,
                        size: 30,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    letterSpacing: -0.15,
                    color: selected
                        ? PlantixTheme.primaryDark
                        : PlantixTheme.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
