import 'package:flutter/material.dart';

import '../../core/theme/plantix_theme.dart';
import '../../core/utils/ai_text_formatter.dart';

/// Widget hiển thị nội dung phản hồi AI chuẩn Plantix Soft 3D Clay:
/// - Tự phân tích tiêu đề, in đậm, in nghiêng, kết hợp đậm-nghiêng, nhãn giá trị,
///   danh sách chấm tròn màu xanh lá, danh sách đánh số dạng huy hiệu, chip nổi bật
///   và đường kẻ phân cách tinh tế.
/// - Cam kết KHÔNG BAO GIỜ hiển thị ký tự markdown thô (`***`, `**`, `*`, `###`,
///   `---`, `` ` ``) lên màn hình.
class FormattedAiText extends StatelessWidget {
  final String text;
  final TextStyle? baseStyle;
  final Color? accentColor;
  final bool compact;
  final int? maxLines;

  const FormattedAiText({
    super.key,
    required this.text,
    this.baseStyle,
    this.accentColor,
    this.compact = false,
    this.maxLines,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedBase = baseStyle ??
        TextStyle(
          fontSize: compact ? 12.2 : 13.5,
          fontWeight: FontWeight.w400,
          color: PlantixTheme.textPrimary,
          height: compact ? 1.38 : 1.48,
        );
    final resolvedAccent = accentColor ?? PlantixTheme.primary;

    // Chế độ cắt dòng ngắn (vd: dòng tóm tắt chẩn đoán sâu bệnh)
    if (maxLines != null) {
      final blocks = AiTextFormatter.parse(text);
      if (blocks.isEmpty) {
        return const SizedBox.shrink();
      }
      final flatSpans = <InlineSpan>[];
      for (int i = 0; i < blocks.length; i++) {
        final block = blocks[i];
        if (block.type == AiBlockType.divider) continue;
        if (flatSpans.isNotEmpty) {
          flatSpans.add(const TextSpan(text: ' · '));
        }
        if (block.type == AiBlockType.keyValue) {
          flatSpans.addAll(
            _buildInlineSpans(
              block.labelSegments,
              resolvedBase,
              resolvedAccent,
              forceBold: true,
            ),
          );
          flatSpans.add(
            TextSpan(
              text: ': ',
              style: resolvedBase.copyWith(
                fontWeight: FontWeight.w700,
                color: PlantixTheme.textPrimary,
              ),
            ),
          );
          flatSpans.addAll(
            _buildInlineSpans(
              block.valueSegments,
              resolvedBase,
              resolvedAccent,
            ),
          );
        } else {
          flatSpans.addAll(
            _buildInlineSpans(
              block.segments,
              resolvedBase,
              resolvedAccent,
            ),
          );
        }
      }
      if (flatSpans.isEmpty) {
        return const SizedBox.shrink();
      }
      return Text.rich(
        TextSpan(style: resolvedBase, children: flatSpans),
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
      );
    }

    final blocks = AiTextFormatter.parse(text);
    if (blocks.isEmpty) {
      return const SizedBox.shrink();
    }

    final children = <Widget>[];
    for (int i = 0; i < blocks.length; i++) {
      final block = blocks[i];
      final prev = i > 0 ? blocks[i - 1] : null;
      final spacing = _spacingBefore(block, prev);
      if (spacing > 0) {
        children.add(SizedBox(height: spacing));
      }
      children.add(_buildBlock(block, resolvedBase, resolvedAccent));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }

  double _spacingBefore(AiTextBlock block, AiTextBlock? prev) {
    if (prev == null) return 0;
    if (block.type == AiBlockType.divider) return compact ? 5 : 8;
    if (prev.type == AiBlockType.divider) return compact ? 5 : 8;
    if (block.type == AiBlockType.heading) return compact ? 7 : 11;
    if (prev.type == AiBlockType.heading) return compact ? 3 : 5;
    if (block.type == AiBlockType.bulletItem &&
        prev.type == AiBlockType.bulletItem) {
      return compact ? 3 : 4.5;
    }
    if (block.type == AiBlockType.numberedItem &&
        prev.type == AiBlockType.numberedItem) {
      return compact ? 4 : 6;
    }
    if (block.type == AiBlockType.keyValue &&
        prev.type == AiBlockType.keyValue) {
      return compact ? 3 : 4;
    }
    return compact ? 5 : 7;
  }

  Widget _buildBlock(
    AiTextBlock block,
    TextStyle base,
    Color accent,
  ) {
    final baseSize = base.fontSize ?? 13.5;

    switch (block.type) {
      case AiBlockType.divider:
        return Container(
          height: 1,
          width: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                PlantixTheme.border.withValues(alpha: 0.25),
                PlantixTheme.primaryBorder,
                PlantixTheme.border.withValues(alpha: 0.25),
              ],
            ),
          ),
        );

      case AiBlockType.heading:
        final headingSize = switch (block.level) {
          1 => baseSize + 2.0,
          2 => baseSize + 1.1,
          _ => baseSize + 0.4,
        };
        final headingStyle = base.copyWith(
          fontSize: headingSize,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.22,
          color: block.level <= 2
              ? PlantixTheme.primaryDark
              : PlantixTheme.textPrimary,
          height: 1.32,
        );
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (block.level <= 2) ...[
              Container(
                width: 3,
                height: headingSize + 2,
                decoration: BoxDecoration(
                  color: PlantixTheme.emeraldGlow,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(width: 7),
            ],
            Expanded(
              child: Text.rich(
                TextSpan(
                  style: headingStyle,
                  children: _buildInlineSpans(
                    block.segments,
                    headingStyle,
                    accent,
                    forceBold: true,
                  ),
                ),
              ),
            ),
          ],
        );

      case AiBlockType.bulletItem:
        final isNested = block.level > 0;
        return Padding(
          padding: EdgeInsets.only(left: isNested ? 14 : 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: isNested ? 5.5 : 6.0,
                height: isNested ? 5.5 : 6.0,
                margin: EdgeInsets.only(top: baseSize * 0.50),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isNested ? Colors.transparent : PlantixTheme.emeraldGlow,
                  border: isNested
                      ? Border.all(color: PlantixTheme.emeraldGlow, width: 1.4)
                      : null,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    style: base,
                    children: _buildInlineSpans(block.segments, base, accent),
                  ),
                ),
              ),
            ],
          ),
        );

      case AiBlockType.numberedItem:
        final badgeSize = compact ? 18.0 : 20.0;
        return Padding(
          padding: EdgeInsets.only(left: block.level > 0 ? 12 : 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                constraints: BoxConstraints(
                  minWidth: badgeSize,
                  minHeight: badgeSize,
                ),
                margin: const EdgeInsets.only(top: 1.5),
                padding: const EdgeInsets.symmetric(horizontal: 5),
                decoration: BoxDecoration(
                  color: PlantixTheme.emeraldTint,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: PlantixTheme.emeraldBorder,
                    width: 1,
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  block.marker ?? '1',
                  style: PlantixTheme.tabularValueStyle(
                    fontSize: compact ? 10.5 : 11.2,
                    fontWeight: FontWeight.w800,
                    color: accent,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    style: base,
                    children: _buildInlineSpans(block.segments, base, accent),
                  ),
                ),
              ),
            ],
          ),
        );

      case AiBlockType.keyValue:
        final labelStyle = base.copyWith(
          fontWeight: FontWeight.w700,
          color: PlantixTheme.textPrimary,
        );
        return Text.rich(
          TextSpan(
            style: base,
            children: [
              ..._buildInlineSpans(
                block.labelSegments,
                labelStyle,
                accent,
                forceBold: true,
              ),
              TextSpan(text: ': ', style: labelStyle),
              ..._buildInlineSpans(block.valueSegments, base, accent),
            ],
          ),
        );

      case AiBlockType.callout:
        return ClipRRect(
          borderRadius: BorderRadius.circular(11),
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 10 : 12,
              vertical: compact ? 6 : 8,
            ),
            decoration: const BoxDecoration(
              color: PlantixTheme.emeraldSurface,
              border: Border(
                left: BorderSide(color: PlantixTheme.emeraldGlow, width: 3.5),
              ),
            ),
            child: Text.rich(
              TextSpan(
                style: base.copyWith(color: PlantixTheme.textPrimary),
                children: _buildInlineSpans(block.segments, base, accent),
              ),
            ),
          ),
        );

      case AiBlockType.paragraph:
        return Text.rich(
          TextSpan(
            style: base,
            children: _buildInlineSpans(block.segments, base, accent),
          ),
        );
    }
  }

  List<InlineSpan> _buildInlineSpans(
    List<AiTextSegment> segments,
    TextStyle base,
    Color accent, {
    bool forceBold = false,
  }) {
    final baseSize = base.fontSize ?? 13.5;
    final spans = <InlineSpan>[];

    for (final seg in segments) {
      if (seg.text.isEmpty) continue;

      if (seg.style == AiInlineStyle.code) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 1.5),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: PlantixTheme.emeraldTint,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: PlantixTheme.emeraldBorder,
                  width: 0.9,
                ),
              ),
              child: Text(
                seg.text,
                style: PlantixTheme.tabularValueStyle(
                  fontSize: (baseSize - 1.2).clamp(10.5, 16.0),
                  fontWeight: FontWeight.w700,
                  color: accent,
                ).copyWith(height: 1.2),
              ),
            ),
          ),
        );
        continue;
      }

      TextStyle style = base;
      if (forceBold || seg.style == AiInlineStyle.bold) {
        style = style.copyWith(
          fontWeight: FontWeight.w700,
          color: base.color == Colors.white
              ? Colors.white
              : PlantixTheme.textPrimary,
        );
      } else if (seg.style == AiInlineStyle.italic) {
        style = style.copyWith(
          fontStyle: FontStyle.italic,
          color: base.color == Colors.white
              ? Colors.white.withValues(alpha: 0.92)
              : PlantixTheme.textSecondary,
        );
      } else if (seg.style == AiInlineStyle.boldItalic) {
        style = style.copyWith(
          fontWeight: FontWeight.w700,
          fontStyle: FontStyle.italic,
          color: base.color == Colors.white
              ? Colors.white
              : PlantixTheme.primaryDark,
        );
      }

      spans.add(TextSpan(text: seg.text, style: style));
    }

    return spans;
  }
}
