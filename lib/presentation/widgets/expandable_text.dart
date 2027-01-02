import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/plantix_theme.dart';

/// Văn bản hỗ trợ **nhấn giữ (long-press)** — hoặc chạm nhanh khi [expandOnTap]
/// là `true` — để mở hộp thoại đọc toàn bộ nội dung có thể chọn và sao chép.
///
/// Mặc định [expandOnTap] là `false` để bảo toàn hành vi nhấn nhanh (`onTap`)
/// trên thẻ danh sách, chip hoặc nút bấm cha.
class PressToExpandText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow overflow;
  final TextAlign? textAlign;
  final bool? softWrap;
  final String? sheetTitle;
  final bool expandOnTap;
  final bool onlyWhenOverflowing;

  const PressToExpandText(
    this.text, {
    super.key,
    this.style,
    this.maxLines = 1,
    this.overflow = TextOverflow.ellipsis,
    this.textAlign,
    this.softWrap,
    this.sheetTitle,
    this.expandOnTap = false,
    this.onlyWhenOverflowing = false,
  });

  /// Mở hộp thoại xem trước toàn văn kèm nút sao chép vào bộ nhớ tạm.
  static Future<void> showFullTextSheet(
    BuildContext context, {
    required String text,
    String? title,
  }) {
    HapticFeedback.selectionClick();
    final messenger = ScaffoldMessenger.maybeOf(context);
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: PlantixTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(PlantixTheme.radiusSheet),
        ),
      ),
      builder: (sheetCtx) => _FullTextPreviewSheet(
        text: text,
        title: title,
        messenger: messenger ?? ScaffoldMessenger.maybeOf(sheetCtx),
      ),
    );
  }

  Future<void> _openSheet(BuildContext context) {
    return showFullTextSheet(
      context,
      text: text,
      title: sheetTitle,
    );
  }

  Widget _buildText() {
    return Text(
      text,
      maxLines: maxLines,
      overflow: overflow,
      style: style,
      textAlign: textAlign,
      softWrap: softWrap,
    );
  }

  Widget _wrapGesture(BuildContext context, Widget child) {
    if (text.trim().isEmpty) return child;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onLongPress: () => _openSheet(context),
      onTap: expandOnTap ? () => _openSheet(context) : null,
      child: child,
    );
  }

  bool _isTextOverflowing(BuildContext context, double maxWidth) {
    if (!maxWidth.isFinite || maxWidth <= 0 || maxLines == null) {
      return false;
    }
    final effectiveStyle = DefaultTextStyle.of(context).style.merge(style);
    final painter = TextPainter(
      text: TextSpan(text: text, style: effectiveStyle),
      maxLines: maxLines,
      textDirection: Directionality.of(context),
      textAlign: textAlign ?? TextAlign.start,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: maxWidth);
    final exceeded = painter.didExceedMaxLines;
    painter.dispose();
    return exceeded;
  }

  @override
  Widget build(BuildContext context) {
    final textWidget = _buildText();
    if (!onlyWhenOverflowing) {
      return _wrapGesture(context, textWidget);
    }

    return LayoutBuilder(
      builder: (ctx, constraints) {
        if (!_isTextOverflowing(ctx, constraints.maxWidth)) {
          return textWidget;
        }
        return _wrapGesture(ctx, textWidget);
      },
    );
  }
}

class _FullTextPreviewSheet extends StatelessWidget {
  final String text;
  final String? title;
  final ScaffoldMessengerState? messenger;

  const _FullTextPreviewSheet({
    required this.text,
    required this.title,
    required this.messenger,
  });

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.78;
    final resolvedTitle =
        (title != null && title!.trim().isNotEmpty) ? title!.trim() : 'Nội dung đầy đủ';

    return ConstrainedBox(
      key: const Key('full_text_preview_sheet'),
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          10,
          16,
          MediaQuery.viewPaddingOf(context).bottom + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: PlantixTheme.inputBorder,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: PlantixTheme.iconBadgeDecoration(
                    fill: PlantixTheme.pandanTint,
                    borderColor: PlantixTheme.pandanBorder,
                    radius: PlantixTheme.radiusControl,
                  ),
                  child: const Icon(
                    Icons.article_outlined,
                    size: 18,
                    color: PlantixTheme.pandanDeep,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    resolvedTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                      color: PlantixTheme.textPrimary,
                    ),
                  ),
                ),
                IconButton(
                  key: const Key('full_text_close_btn'),
                  tooltip: 'Đóng',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(
                    Icons.close_rounded,
                    color: PlantixTheme.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Divider(height: 1, color: PlantixTheme.border),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: PlantixTheme.surfaceSubtle,
                    borderRadius: BorderRadius.circular(
                      PlantixTheme.radiusControl,
                    ),
                    border: Border.all(color: PlantixTheme.border),
                  ),
                  child: SelectableText(
                    text,
                    style: const TextStyle(
                      fontSize: 14.5,
                      height: 1.5,
                      fontWeight: FontWeight.w500,
                      color: PlantixTheme.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: PlantixTheme.primary,
                      backgroundColor: PlantixTheme.surface,
                      side: const BorderSide(
                        color: PlantixTheme.inputBorder,
                        width: 1.2,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          PlantixTheme.radiusControl,
                        ),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: text));
                      if (!context.mounted) return;
                      messenger?.hideCurrentSnackBar();
                      messenger?.showSnackBar(
                        const SnackBar(
                          content: Text('Đã sao chép vào bộ nhớ tạm'),
                          behavior: SnackBarBehavior.floating,
                          duration: Duration(seconds: 2),
                        ),
                      );
                    },
                    icon: const Icon(Icons.copy_rounded, size: 17),
                    label: const Text('Sao chép'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: PlantixTheme.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          PlantixTheme.radiusControl,
                        ),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Đóng'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
