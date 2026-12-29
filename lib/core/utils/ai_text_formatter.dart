/// Bộ phân tích và làm sạch phản hồi văn bản AI cho ứng dụng Mầm Xanh.
///
/// Đảm bảo TUYỆT ĐỐI không còn ký tự markdown thô (`***`, `**`, `*`, `###`,
/// `---`, `___`, `` ` ``) xuất hiện trên giao diện, giọng đọc TTS hay thẻ tóm tắt,
/// đồng thời chuyển hóa cấu trúc câu trả lời AI thành các khối typography gốc mượt mà.
enum AiInlineStyle {
  normal,
  bold,
  italic,
  boldItalic,
  code,
}

/// Một đoạn văn bản nội dòng đã gắn kiểu hiển thị sạch (không chứa ký tự markdown thô).
class AiTextSegment {
  final String text;
  final AiInlineStyle style;

  const AiTextSegment(
    this.text, {
    this.style = AiInlineStyle.normal,
  });

  bool get isBold =>
      style == AiInlineStyle.bold || style == AiInlineStyle.boldItalic;

  bool get isItalic =>
      style == AiInlineStyle.italic || style == AiInlineStyle.boldItalic;

  bool get isCode => style == AiInlineStyle.code;

  @override
  bool operator ==(Object other) {
    return other is AiTextSegment &&
        other.text == text &&
        other.style == style;
  }

  @override
  int get hashCode => Object.hash(text, style);

  @override
  String toString() => 'AiTextSegment($style, "$text")';
}

/// Loại khối cấu trúc của một đoạn phản hồi AI.
enum AiBlockType {
  heading,
  paragraph,
  bulletItem,
  numberedItem,
  keyValue,
  divider,
  callout,
}

/// Một khối hiển thị đã được phân tích sạch sẽ để [FormattedAiText] dựng giao diện.
class AiTextBlock {
  final AiBlockType type;
  final int level;
  final String? marker;
  final List<AiTextSegment> segments;
  final List<AiTextSegment> labelSegments;
  final List<AiTextSegment> valueSegments;

  const AiTextBlock({
    required this.type,
    this.level = 0,
    this.marker,
    this.segments = const [],
    this.labelSegments = const [],
    this.valueSegments = const [],
  });

  /// Toàn bộ văn bản thuần của khối (dùng cho kiểm thử & tìm kiếm).
  String get plainText {
    if (type == AiBlockType.divider) return '';
    if (type == AiBlockType.keyValue) {
      final label = labelSegments.map((s) => s.text).join();
      final value = valueSegments.map((s) => s.text).join();
      if (label.isEmpty) return value;
      if (value.isEmpty) return label;
      return '$label: $value';
    }
    return segments.map((s) => s.text).join();
  }
}

/// Tiện ích phân tích cấu trúc markdown AI và lọc sạch văn bản thuần tiếng Việt.
class AiTextFormatter {
  AiTextFormatter._();

  static final RegExp _dividerLineRegex = RegExp(
    r'^\s*(?:[-*_]\s*){3,}$',
  );

  static final RegExp _headingLineRegex = RegExp(
    r'^\s*(#{1,6})\s*(.+?)\s*#*$',
  );

  static final RegExp _bulletLineRegex = RegExp(
    r'^(\s*)(?:[-+•▪▸►➤→–—]|\*(?!\*))\s+(.+)$',
  );

  static final RegExp _numberedLineRegex = RegExp(
    r'^(\s*)(\d{1,2})[.)]\s+(.+)$',
  );

  static final RegExp _blockquoteLineRegex = RegExp(
    r'^\s*>\s*(.*)$',
  );

  static final RegExp _tableSeparatorRegex = RegExp(
    r'^\s*\|?(?:\s*:?-{2,}:?\s*\|)+\s*:?-{2,}:?\s*\|?\s*$',
  );

  static final RegExp _markdownLinkRegex = RegExp(
    r'\[([^\]]+)\]\(([^)\s]+)\)',
  );

  static final RegExp _imageMarkdownRegex = RegExp(
    r'!\[([^\]]*)\]\(([^)\s]+)\)',
  );

  static final RegExp _codeFenceRegex = RegExp(
    r'^\s*```[a-zA-Z0-9_-]*\s*$',
  );

  static final RegExp _metricStarRegex = RegExp(
    r'\b(pH|EC)\*(?![\p{L}\p{N}])',
    unicode: true,
  );

  static final RegExp _digitMultiplyRegex = RegExp(
    r'(\d)\s*\*\s*(\d)',
  );

  static final RegExp _inlineRuleRegex = RegExp(
    r'(?:^|\s)(?:-{3,}|_{3,}|\*{3,})(?=\s|$)',
  );

  static final RegExp _strayHashesRegex = RegExp(
    r'(^|\s)#{2,6}(?=\s|$|[^\d\s])',
  );

  static final RegExp _wordCharRegex = RegExp(
    r'[\p{L}\p{N}]',
    unicode: true,
  );

  /// Phân tích phản hồi AI thành danh sách [AiTextBlock] sạch hoàn toàn,
  /// đảm bảo KHÔNG còn ký tự `*`, `**`, `***`, `###`, `---` hay `` ` `` hiển thị thô.
  static List<AiTextBlock> parse(String raw) {
    final normalized = _normalizeLineEndings(raw).trim();
    if (normalized.isEmpty) return const [];

    final rawLines = normalized.split('\n');
    final blocks = <AiTextBlock>[];
    bool inCodeFence = false;

    for (int i = 0; i < rawLines.length; i++) {
      final rawLine = rawLines[i];

      // Bỏ dòng mở/đóng khối code ```...```
      if (_codeFenceRegex.hasMatch(rawLine)) {
        inCodeFence = !inCodeFence;
        continue;
      }

      final trimmed = rawLine.trim();
      if (trimmed.isEmpty) {
        continue;
      }

      if (inCodeFence) {
        final cleaned = _scrubLiteralMarkdown(trimmed);
        if (cleaned.isNotEmpty) {
          blocks.add(
            AiTextBlock(
              type: AiBlockType.callout,
              segments: [AiTextSegment(cleaned, style: AiInlineStyle.code)],
            ),
          );
        }
        continue;
      }

      // 1. Dòng phân cách ngang (*** / --- / ___ / * * *)
      if (_dividerLineRegex.hasMatch(trimmed)) {
        // Tránh 2 divider liên tiếp hoặc divider ngay đầu văn bản
        if (blocks.isNotEmpty && blocks.last.type != AiBlockType.divider) {
          blocks.add(const AiTextBlock(type: AiBlockType.divider));
        }
        continue;
      }

      // 2. Dòng kẻ bảng markdown (| --- | :---: |)
      if (_tableSeparatorRegex.hasMatch(trimmed)) {
        continue;
      }

      // 3. Hàng bảng markdown (| Cột 1 | Cột 2 |)
      if (_looksLikeTableRow(trimmed)) {
        final tableBlock = _parseTableRow(trimmed);
        if (tableBlock != null) {
          blocks.add(tableBlock);
        }
        continue;
      }

      // 4. Tiêu đề Markdown (# / ## / ### ...) — bỏ qua `#1`, `#2` nội dòng
      final headingMatch = _matchHeading(trimmed);
      if (headingMatch != null) {
        final level = headingMatch.$1;
        final headingText = headingMatch.$2;
        final segs = _parseInlineSegments(headingText, defaultStyle: AiInlineStyle.bold);
        if (segs.isNotEmpty) {
          blocks.add(
            AiTextBlock(
              type: AiBlockType.heading,
              level: level,
              segments: segs,
            ),
          );
        }
        continue;
      }

      // 5. Trích dẫn / ghi chú nhấn mạnh (> ...)
      final quoteMatch = _blockquoteLineRegex.firstMatch(trimmed);
      if (quoteMatch != null) {
        final content = (quoteMatch.group(1) ?? '').trim();
        if (content.isNotEmpty) {
          final segs = _parseInlineSegments(content);
          if (segs.isNotEmpty) {
            blocks.add(
              AiTextBlock(
                type: AiBlockType.callout,
                segments: segs,
              ),
            );
          }
        }
        continue;
      }

      // 6. Danh sách đánh số (1. / 2) ...)
      final numMatch = _numberedLineRegex.firstMatch(rawLine);
      if (numMatch != null) {
        final indent = (numMatch.group(1) ?? '').length >= 2 ? 1 : 0;
        final marker = numMatch.group(2) ?? '1';
        final body = (numMatch.group(3) ?? '').trim();
        final segs = _parseInlineSegments(body, autoBoldLeadingKey: true);
        if (segs.isNotEmpty) {
          blocks.add(
            AiTextBlock(
              type: AiBlockType.numberedItem,
              level: indent,
              marker: marker,
              segments: segs,
            ),
          );
        }
        continue;
      }

      // 7. Danh sách gạch đầu dòng (* / - / • / – ...)
      final bulletMatch = _bulletLineRegex.firstMatch(rawLine);
      if (bulletMatch != null) {
        final indent = (bulletMatch.group(1) ?? '').length >= 2 ? 1 : 0;
        final body = (bulletMatch.group(2) ?? '').trim();
        final segs = _parseInlineSegments(body, autoBoldLeadingKey: true);
        if (segs.isNotEmpty) {
          blocks.add(
            AiTextBlock(
              type: AiBlockType.bulletItem,
              level: indent,
              segments: segs,
            ),
          );
        }
        continue;
      }

      // 8. Dòng tiêu đề mục đứng riêng (vd: "📊 Nhu cầu dinh dưỡng:" hoặc "**Lưu ý:**")
      final standaloneHeading = _tryParseStandaloneHeaderLine(trimmed);
      if (standaloneHeading != null) {
        blocks.add(standaloneHeading);
        continue;
      }

      // 9. Dòng dạng Nhãn: Giá trị (key-value) rõ ràng
      final kvBlock = _tryParseKeyValueLine(trimmed);
      if (kvBlock != null) {
        blocks.add(kvBlock);
        continue;
      }

      // 10. Đoạn văn bản bình thường
      final segs = _parseInlineSegments(trimmed);
      if (segs.isNotEmpty) {
        blocks.add(
          AiTextBlock(
            type: AiBlockType.paragraph,
            segments: segs,
          ),
        );
      }
    }

    // Xóa divider thừa ở cuối cùng nếu có
    while (blocks.isNotEmpty && blocks.last.type == AiBlockType.divider) {
      blocks.removeLast();
    }

    return blocks;
  }

  /// Làm sạch triệt để mọi ký tự markdown thô (`***`, `**`, `*`, `###`, `---`,
  /// `___`, `` ` ``) thành văn bản thuần tiếng Việt gọn đẹp cho TTS, thẻ tóm tắt,
  /// nhật ký vườn, và dữ liệu trả về từ AI service/backend.
  static String sanitizePlainText(String raw) {
    final normalized = _normalizeLineEndings(raw).trim();
    if (normalized.isEmpty) return '';

    final rawLines = normalized.split('\n');
    final outLines = <String>[];
    bool lastWasEmpty = false;

    for (final rawLine in rawLines) {
      if (_codeFenceRegex.hasMatch(rawLine)) {
        continue;
      }

      final trimmed = rawLine.trim();
      if (trimmed.isEmpty) {
        if (outLines.isNotEmpty && !lastWasEmpty) {
          outLines.add('');
          lastWasEmpty = true;
        }
        continue;
      }

      if (_dividerLineRegex.hasMatch(trimmed) ||
          _tableSeparatorRegex.hasMatch(trimmed)) {
        if (outLines.isNotEmpty && !lastWasEmpty) {
          outLines.add('');
          lastWasEmpty = true;
        }
        continue;
      }

      String? formattedLine;

      if (_looksLikeTableRow(trimmed)) {
        final cells = _extractTableCells(trimmed)
            .map(_flattenInlineToPlain)
            .where((c) => c.isNotEmpty)
            .toList();
        if (cells.length == 2) {
          formattedLine = '• ${cells[0]}: ${cells[1]}';
        } else if (cells.isNotEmpty) {
          formattedLine = '• ${cells.join(' · ')}';
        }
      } else {
        final headingMatch = _matchHeading(trimmed);
        if (headingMatch != null) {
          formattedLine = _flattenInlineToPlain(headingMatch.$2);
        } else {
          final quoteMatch = _blockquoteLineRegex.firstMatch(trimmed);
          if (quoteMatch != null) {
            formattedLine = _flattenInlineToPlain(quoteMatch.group(1) ?? '');
          } else {
            final numMatch = _numberedLineRegex.firstMatch(rawLine);
            if (numMatch != null) {
              final marker = numMatch.group(2) ?? '1';
              final body = _flattenInlineToPlain(numMatch.group(3) ?? '');
              if (body.isNotEmpty) {
                formattedLine = '$marker. $body';
              }
            } else {
              final bulletMatch = _bulletLineRegex.firstMatch(rawLine);
              if (bulletMatch != null) {
                final body = _flattenInlineToPlain(bulletMatch.group(2) ?? '');
                if (body.isNotEmpty) {
                  formattedLine = '• $body';
                }
              } else {
                formattedLine = _flattenInlineToPlain(trimmed);
              }
            }
          }
        }
      }

      if (formattedLine != null && formattedLine.isNotEmpty) {
        outLines.add(formattedLine);
        lastWasEmpty = false;
      }
    }

    while (outLines.isNotEmpty && outLines.last.isEmpty) {
      outLines.removeLast();
    }
    return outLines.join('\n').trim();
  }

  /// Phiên bản rút gọn tối ưu cho đọc giọng nói (TTS): loại bỏ emoji dư/ký hiệu
  /// đọc khó nghe và dọn sạch markdown hoàn toàn.
  static String sanitizeForSpeech(String raw) {
    final plain = sanitizePlainText(raw);
    if (plain.isEmpty) return '';
    return plain
        .replaceAll('•', ',')
        .replaceAll('·', ',')
        .replaceAll('|', ',')
        .replaceAll(RegExp(r'\n+'), '. ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  // ---------------------------------------------------------------------------
  // Internal parsing helpers
  // ---------------------------------------------------------------------------

  static String _normalizeLineEndings(String text) {
    return text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  }

  static (int, String)? _matchHeading(String trimmed) {
    if (!trimmed.startsWith('#')) return null;
    // Bỏ qua số thứ tự dạng `#1`, `#2` ở đầu dòng
    if (RegExp(r'^#\d+\b').hasMatch(trimmed)) return null;
    final match = _headingLineRegex.firstMatch(trimmed);
    if (match == null) return null;
    final hashes = match.group(1) ?? '#';
    final text = (match.group(2) ?? '').trim();
    if (text.isEmpty) return null;
    // Chỉ coi 1 dấu `#` là tiêu đề khi có khoảng trắng sau `#`
    if (hashes.length == 1 && !trimmed.startsWith('# ')) {
      return null;
    }
    return (hashes.length.clamp(1, 3), text);
  }

  static bool _looksLikeTableRow(String trimmed) {
    if (!trimmed.contains('|')) return false;
    final pipeCount = '|'.allMatches(trimmed).length;
    if (trimmed.startsWith('|') && trimmed.endsWith('|') && pipeCount >= 2) {
      return true;
    }
    // Tránh nhầm dòng chỉ số `Đạm (N): 10g | Lân: 5g` với bảng markdown
    return false;
  }

  static List<String> _extractTableCells(String trimmed) {
    var inner = trimmed;
    if (inner.startsWith('|')) inner = inner.substring(1);
    if (inner.endsWith('|')) inner = inner.substring(0, inner.length - 1);
    return inner.split('|').map((c) => c.trim()).toList();
  }

  static AiTextBlock? _parseTableRow(String trimmed) {
    final cells = _extractTableCells(trimmed)
        .where((c) => c.isNotEmpty)
        .toList();
    if (cells.isEmpty) return null;
    if (cells.length == 2) {
      final keySegs = _parseInlineSegments(
        cells[0],
        defaultStyle: AiInlineStyle.bold,
      );
      final valSegs = _parseInlineSegments(cells[1]);
      if (keySegs.isEmpty && valSegs.isEmpty) return null;
      return AiTextBlock(
        type: AiBlockType.keyValue,
        labelSegments: keySegs,
        valueSegments: valSegs,
      );
    }
    final combined = <AiTextSegment>[];
    for (int i = 0; i < cells.length; i++) {
      if (i > 0) {
        combined.add(const AiTextSegment(' · '));
      }
      combined.addAll(
        _parseInlineSegments(
          cells[i],
          defaultStyle: i == 0 ? AiInlineStyle.bold : AiInlineStyle.normal,
        ),
      );
    }
    if (combined.isEmpty) return null;
    return AiTextBlock(
      type: AiBlockType.bulletItem,
      segments: combined,
    );
  }

  static AiTextBlock? _tryParseStandaloneHeaderLine(String trimmed) {
    // Dòng có cấu trúc hoàn toàn đậm và ngắn (vd: "**Phác đồ phục hồi:**")
    // hoặc dòng mở đầu bằng emoji + kết thúc bằng `:` mà không có nội dung sau `:`
    final plain = _flattenInlineToPlain(trimmed);
    if (plain.isEmpty || plain.length > 96) return null;

    final endsWithColon = plain.endsWith(':');
    final isWrappedEntirelyBold = (trimmed.startsWith('**') &&
            trimmed.endsWith('**') &&
            trimmed.length > 4 &&
            !trimmed.substring(2, trimmed.length - 2).contains('**')) ||
        (trimmed.startsWith('***') &&
            trimmed.endsWith('***') &&
            trimmed.length > 6 &&
            !trimmed.substring(3, trimmed.length - 3).contains('***'));

    final startsWithNonAsciiSymbol =
        plain.isNotEmpty && plain.runes.first > 0x2000;

    if (endsWithColon && (startsWithNonAsciiSymbol || isWrappedEntirelyBold)) {
      final segs = _parseInlineSegments(
        trimmed,
        defaultStyle: AiInlineStyle.bold,
      );
      if (segs.isNotEmpty) {
        return AiTextBlock(
          type: AiBlockType.heading,
          level: 3,
          segments: segs,
        );
      }
    }
    return null;
  }

  static AiTextBlock? _tryParseKeyValueLine(String trimmed) {
    // Không chuyển dòng chứa URL thành keyValue
    if (trimmed.contains('http://') || trimmed.contains('https://')) {
      return null;
    }
    // Không cắt dòng có nhiều phân mục `|` (giữ dạng đoạn có nhãn đậm tự động)
    if (trimmed.contains(' | ')) {
      return null;
    }
    final colonIdx = trimmed.indexOf(':');
    if (colonIdx <= 0 || colonIdx >= trimmed.length - 1) return null;

    // Nếu sau dấu `:` là ký tự đóng markdown (`:**` hoặc `:***`), kéo vào phần key để giữ cặp cân bằng
    var splitAfter = colonIdx + 1;
    while (splitAfter < trimmed.length &&
        (trimmed[splitAfter] == '*' || trimmed[splitAfter] == '_')) {
      splitAfter++;
    }
    if (splitAfter >= trimmed.length) return null;

    var rawKey = trimmed.substring(0, colonIdx).trim();
    if (splitAfter > colonIdx + 1) {
      rawKey = '$rawKey${trimmed.substring(colonIdx + 1, splitAfter)}';
    }
    final rawVal = trimmed.substring(splitAfter).trim();
    if (rawKey.isEmpty || rawVal.isEmpty) return null;

    // Bỏ qua giờ dạng 06:00 hoặc tỷ lệ số
    if (RegExp(r'\d$').hasMatch(rawKey) && RegExp(r'^\d').hasMatch(rawVal)) {
      return null;
    }

    final cleanKey = _flattenInlineToPlain(rawKey);
    if (cleanKey.isEmpty || cleanKey.length > 44) return null;
    // Key quá dài nhiều mệnh đề không nên coi là nhãn
    if (cleanKey.contains('.') || cleanKey.contains('?') || cleanKey.contains('!')) {
      return null;
    }

    final keySegs = _parseInlineSegments(
      rawKey,
      defaultStyle: AiInlineStyle.bold,
    );
    final valSegs = _parseInlineSegments(rawVal);
    if (keySegs.isEmpty || valSegs.isEmpty) return null;

    return AiTextBlock(
      type: AiBlockType.keyValue,
      labelSegments: keySegs,
      valueSegments: valSegs,
    );
  }

  static String _preprocessInline(String input) {
    var text = input;
    // Chuyển ảnh / liên kết markdown thành nhãn thuần
    text = text.replaceAllMapped(
      _imageMarkdownRegex,
      (m) => (m.group(1) ?? '').trim(),
    );
    text = text.replaceAllMapped(
      _markdownLinkRegex,
      (m) => (m.group(1) ?? '').trim(),
    );
    // Chuẩn hóa pH* / EC* trước khi tách italic để không tạo cặp `*...*` giả
    text = text.replaceAllMapped(_metricStarRegex, (m) => m.group(1) ?? '');
    // Thay `5 * 10` thành `5 × 10` để không để lọt dấu `*`
    text = text.replaceAllMapped(
      _digitMultiplyRegex,
      (m) => '${m.group(1)} × ${m.group(2)}',
    );
    // Gạch ngang thừa `~~text~~` -> `text`
    text = text.replaceAll('~~', '');
    return text;
  }

  static List<AiTextSegment> _parseInlineSegments(
    String raw, {
    AiInlineStyle defaultStyle = AiInlineStyle.normal,
    bool autoBoldLeadingKey = false,
  }) {
    final prepared = _preprocessInline(raw);
    final rawSegments = <AiTextSegment>[];
    _tokenizeInline(prepared, defaultStyle, rawSegments);

    final cleaned = <AiTextSegment>[];
    for (final seg in rawSegments) {
      final safeText = _scrubLiteralMarkdown(seg.text);
      if (safeText.isEmpty) continue;
      if (cleaned.isNotEmpty && cleaned.last.style == seg.style) {
        final prev = cleaned.removeLast();
        cleaned.add(AiTextSegment('${prev.text}$safeText', style: prev.style));
      } else {
        cleaned.add(AiTextSegment(safeText, style: seg.style));
      }
    }

    // Dọn khoảng trắng thừa ở đầu và cuối danh sách segment
    if (cleaned.isNotEmpty) {
      final first = cleaned.first;
      final trimmedStart = first.text.trimLeft();
      if (trimmedStart.isEmpty) {
        cleaned.removeAt(0);
      } else if (trimmedStart != first.text) {
        cleaned[0] = AiTextSegment(trimmedStart, style: first.style);
      }
    }
    if (cleaned.isNotEmpty) {
      final last = cleaned.last;
      final trimmedEnd = last.text.trimRight();
      if (trimmedEnd.isEmpty) {
        cleaned.removeLast();
      } else if (trimmedEnd != last.text) {
        cleaned[cleaned.length - 1] =
            AiTextSegment(trimmedEnd, style: last.style);
      }
    }

    // Nếu câu là bullet/numbered chưa có bold sẵn nhưng có dạng `Nhãn: nội dung`, tự làm đậm phần nhãn
    if (autoBoldLeadingKey &&
        cleaned.isNotEmpty &&
        !cleaned.any((s) => s.isBold)) {
      return _applyAutoBoldLeadingKey(cleaned);
    }

    return cleaned;
  }

  static List<AiTextSegment> _applyAutoBoldLeadingKey(
    List<AiTextSegment> segments,
  ) {
    final first = segments.first;
    if (first.style != AiInlineStyle.normal) return segments;
    final text = first.text;
    if (text.contains('http://') || text.contains('https://')) return segments;

    final colonIdx = text.indexOf(':');
    if (colonIdx <= 0 || colonIdx > 44 || colonIdx >= text.length - 1) {
      return segments;
    }

    final prefix = text.substring(0, colonIdx + 1);
    final rest = text.substring(colonIdx + 1);
    if (RegExp(r'\d:$').hasMatch(prefix) &&
        RegExp(r'^\d').hasMatch(rest.trimLeft())) {
      return segments;
    }
    if (prefix.contains('.') || prefix.contains('?')) return segments;

    return [
      AiTextSegment(prefix, style: AiInlineStyle.bold),
      if (rest.isNotEmpty) AiTextSegment(rest, style: AiInlineStyle.normal),
      ...segments.skip(1),
    ];
  }

  static AiInlineStyle _combineStyle(AiInlineStyle base, AiInlineStyle added) {
    if (added == AiInlineStyle.code) return AiInlineStyle.code;
    if (base == AiInlineStyle.boldItalic || added == AiInlineStyle.boldItalic) {
      return AiInlineStyle.boldItalic;
    }
    if ((base == AiInlineStyle.bold && added == AiInlineStyle.italic) ||
        (base == AiInlineStyle.italic && added == AiInlineStyle.bold)) {
      return AiInlineStyle.boldItalic;
    }
    if (added != AiInlineStyle.normal) return added;
    return base;
  }

  static bool _isWordCharAt(String text, int index) {
    if (index < 0 || index >= text.length) return false;
    return _wordCharRegex.hasMatch(text[index]);
  }

  static void _tokenizeInline(
    String text,
    AiInlineStyle currentStyle,
    List<AiTextSegment> out,
  ) {
    final buf = StringBuffer();

    void flush() {
      if (buf.isNotEmpty) {
        out.add(AiTextSegment(buf.toString(), style: currentStyle));
        buf.clear();
      }
    }

    int i = 0;
    while (i < text.length) {
      final ch = text[i];

      // 1. Inline code `...`
      if (ch == '`') {
        final close = text.indexOf('`', i + 1);
        if (close > i + 1) {
          flush();
          final inner = text.substring(i + 1, close);
          if (inner.trim().isNotEmpty) {
            out.add(AiTextSegment(inner, style: AiInlineStyle.code));
          }
          i = close + 1;
          continue;
        }
        // Unclosed backtick -> bỏ qua ký tự `
        i++;
        continue;
      }

      // 2. Dấu sao: ***...***, **...**, *...*
      if (ch == '*') {
        // 2a. ***bold italic*** (hoặc trường hợp lồng ***bold** và italic*)
        if (i + 2 < text.length && text[i + 1] == '*' && text[i + 2] == '*') {
          final close = _findClosingDelimiter(text, '***', i + 3);
          if (close != -1) {
            final inner = text.substring(i + 3, close);
            if (inner.trim().isNotEmpty) {
              flush();
              _tokenizeInline(
                inner,
                _combineStyle(currentStyle, AiInlineStyle.boldItalic),
                out,
              );
              i = close + 3;
              continue;
            }
          }
          final nestedItalicClose =
              _findClosingSingleDelimiter(text, '*', i + 3);
          if (nestedItalicClose != -1) {
            final inner = text.substring(i + 1, nestedItalicClose);
            if (inner.trim().isNotEmpty) {
              flush();
              _tokenizeInline(
                inner,
                _combineStyle(currentStyle, AiInlineStyle.italic),
                out,
              );
              i = nestedItalicClose + 1;
              continue;
            }
          }
          // Stray/unclosed `***` -> bỏ qua hoàn toàn
          i += 3;
          continue;
        }

        // 2b. **bold**
        if (i + 1 < text.length && text[i + 1] == '*') {
          final close = _findClosingDelimiter(text, '**', i + 2);
          if (close != -1) {
            final inner = text.substring(i + 2, close);
            if (inner.trim().isNotEmpty) {
              flush();
              _tokenizeInline(
                inner,
                _combineStyle(currentStyle, AiInlineStyle.bold),
                out,
              );
              i = close + 2;
              continue;
            }
          }
          // Stray/unclosed `**` -> bỏ qua hoàn toàn
          i += 2;
          continue;
        }

        // 2c. *italic*
        final close = _findClosingSingleDelimiter(text, '*', i + 1);
        if (close != -1) {
          final inner = text.substring(i + 1, close);
          if (inner.trim().isNotEmpty && !inner.startsWith(' ')) {
            flush();
            _tokenizeInline(
              inner,
              _combineStyle(currentStyle, AiInlineStyle.italic),
              out,
            );
            i = close + 1;
            continue;
          }
        }
        // Stray/unclosed `*` -> bỏ qua hoàn toàn
        i++;
        continue;
      }

      // 3. Dấu gạch dưới: ___...___, __...__, _..._ (tôn trọng ranh giới từ để giữ nguyên w_high, w_low)
      if (ch == '_') {
        final prevIsWord = _isWordCharAt(text, i - 1);
        if (!prevIsWord) {
          if (i + 2 < text.length && text[i + 1] == '_' && text[i + 2] == '_') {
            final close = _findClosingDelimiter(text, '___', i + 3);
            if (close != -1 && !_isWordCharAt(text, close + 3)) {
              final inner = text.substring(i + 3, close);
              if (inner.trim().isNotEmpty) {
                flush();
                _tokenizeInline(
                  inner,
                  _combineStyle(currentStyle, AiInlineStyle.boldItalic),
                  out,
                );
                i = close + 3;
                continue;
              }
            }
            // Stray `___` -> bỏ qua
            i += 3;
            continue;
          }
          if (i + 1 < text.length && text[i + 1] == '_') {
            final close = _findClosingDelimiter(text, '__', i + 2);
            if (close != -1 && !_isWordCharAt(text, close + 2)) {
              final inner = text.substring(i + 2, close);
              if (inner.trim().isNotEmpty) {
                flush();
                _tokenizeInline(
                  inner,
                  _combineStyle(currentStyle, AiInlineStyle.bold),
                  out,
                );
                i = close + 2;
                continue;
              }
            }
            // Stray `__` -> bỏ qua
            i += 2;
            continue;
          }
          final close = _findClosingSingleDelimiter(text, '_', i + 1);
          if (close != -1 && !_isWordCharAt(text, close + 1)) {
            final inner = text.substring(i + 1, close);
            if (inner.trim().isNotEmpty && !inner.startsWith(' ')) {
              flush();
              _tokenizeInline(
                inner,
                _combineStyle(currentStyle, AiInlineStyle.italic),
                out,
              );
              i = close + 1;
              continue;
            }
          }
        }
      }

      buf.write(ch);
      i++;
    }

    flush();
  }

  static int _findClosingDelimiter(String text, String delim, int start) {
    int idx = start;
    while (idx < text.length) {
      final found = text.indexOf(delim, idx);
      if (found == -1) return -1;
      // Nếu delim là `**` và ngay vị trí tìm được là `***`, ưu tiên bỏ qua cho trường hợp lồng `***`
      // chỉ khi nó nằm sát nội dung kết thúc hợp lệ.
      if (found > start) {
        return found;
      }
      idx = found + delim.length;
    }
    return -1;
  }

  static int _findClosingSingleDelimiter(String text, String char, int start) {
    for (int j = start; j < text.length; j++) {
      if (text[j] == char) {
        final prevSame = j > start && text[j - 1] == char;
        final nextSame = j + 1 < text.length && text[j + 1] == char;
        if (prevSame || nextSame) {
          continue;
        }
        // Không đóng sau khoảng trắng (tránh nhận nhầm `* a * b`)
        if (j > start && text[j - 1] == ' ') {
          continue;
        }
        return j;
      }
    }
    return -1;
  }

  /// Lớp bảo vệ cuối cùng: đảm bảo không bao giờ để lọt `*`, `**`, `***`,
  /// `###`, `---`, `___`, hay `` ` `` ra khỏi bất kỳ segment nào.
  static String _scrubLiteralMarkdown(String text) {
    var out = text;
    out = out.replaceAll(_inlineRuleRegex, ' ');
    out = out.replaceAllMapped(_strayHashesRegex, (m) => m.group(1) ?? '');
    out = out.replaceAllMapped(
      RegExp(r'(^|\s)#(?=\s|$)'),
      (m) => m.group(1) ?? '',
    );
    out = out.replaceAll('```', '');
    out = out.replaceAll('`', '');
    out = out.replaceAll('*', '');
    out = out.replaceAll(RegExp(r'_{2,}'), '');
    out = out.replaceAll(RegExp(r'-{3,}'), '—');
    out = out.replaceAll(RegExp(r'[ \t]{2,}'), ' ');
    return out;
  }

  static String _flattenInlineToPlain(String raw) {
    final segs = _parseInlineSegments(raw);
    return segs
        .map((s) => s.text)
        .join()
        .replaceAll(RegExp(r'[ \t]{2,}'), ' ')
        .trim();
  }
}
