import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Tiện ích giọng nói tiếng Việt cho Trợ lý AI Nông học:
/// - Nhận diện giọng nói (Speech-to-Text, `vi_VN`)
/// - Đọc phản hồi thành tiếng (Text-to-Speech, `vi-VN`, tốc độ 0.48)
/// Bọc toàn bộ lời gọi plugin trong try/catch để không bao giờ gây crash trên Web/Desktop/Test.
class VoiceAssistantHelper extends ChangeNotifier {
  final SpeechToText _speechToText;
  final FlutterTts _flutterTts;

  VoiceAssistantHelper({
    SpeechToText? speechToText,
    FlutterTts? flutterTts,
  })  : _speechToText = speechToText ?? SpeechToText(),
        _flutterTts = flutterTts ?? FlutterTts();

  bool _speechInitialized = false;
  bool _ttsInitialized = false;
  bool _isListening = false;
  bool _isSpeaking = false;
  String? _speakingMessageId;
  bool _disposed = false;
  VoidCallback? _activeOnDone;

  bool get isListening => _isListening;
  bool get isSpeaking => _isSpeaking;
  String? get speakingMessageId => _speakingMessageId;

  Future<void> _ensureTtsInitialized() async {
    if (_ttsInitialized) return;
    try {
      await _flutterTts.setLanguage('vi-VN');
      await _flutterTts.setSpeechRate(0.48);
      await _flutterTts.setPitch(1.0);
      _flutterTts.setCompletionHandler(() {
        _isSpeaking = false;
        _speakingMessageId = null;
        _safeNotify();
      });
      _flutterTts.setCancelHandler(() {
        _isSpeaking = false;
        _speakingMessageId = null;
        _safeNotify();
      });
      _flutterTts.setErrorHandler((_) {
        _isSpeaking = false;
        _speakingMessageId = null;
        _safeNotify();
      });
      _ttsInitialized = true;
    } catch (_) {
      _ttsInitialized = false;
    }
  }

  /// Chuẩn hóa và sửa các lỗi nhận diện giọng nói tiếng Việt phổ biến trong nông nghiệp
  /// (ví dụ: "tươi rồi" -> "tưới rồi", "bóng phân" -> "bón phân", "xem canh" -> "xen canh").
  static String normalizeVietnameseSpeech(String raw) {
    var text = raw.trim();
    if (text.isEmpty) return '';

    const replacements = <List<String>>[
      [r'(?:tươi|cưới|cười|tới)\s+rồi', 'tưới rồi'],
      [r'(?:tươi|cưới|cười)\s+xong', 'tưới xong'],
      [r'đã\s+(?:tươi|cưới)', 'đã tưới'],
      [r'vừa\s+(?:tươi|cưới)', 'vừa tưới'],
      [r'mới\s+(?:tươi|cưới)', 'mới tưới'],
      [r'(?:tươi|cưới)\s+nước', 'tưới nước'],
      [
        r'(?:bóng\s+phân|bón\s+phần|bóng\s+phần|bốn\s+phân|bồn\s+phân|bọn\s+phân)',
        'bón phân',
      ],
      [r'(?:xem|sen|xanh)\s+canh', 'xen canh'],
      [r'(?:luận|lăn)\s+canh', 'luân canh'],
      [r'(?:đơn\s+cảnh|đồn\s+canh)', 'đơn canh'],
      [r'(?:đó|đỏ|độ)\s*ph', 'đo pH'],
      [r'đo\s+(?:phê\s*hát|p\s+h)', 'đo pH'],
      [r'(?:đó|đỏ)\s*ec', 'đo EC'],
      [r'đo\s+(?:e\s+c|e\s+xe)', 'đo EC'],
      [r'(?:xịt\s+thúc|xịch\s+thuốc|sịt\s+thuốc)', 'xịt thuốc'],
      [r'(?:phun\s+thúc|phun\s+thước)', 'phun thuốc'],
      [r'(?:cả|cá)\s+chua', 'cà chua'],
      [r'(?:xả|sà)\s+lách', 'xà lách'],
      [r'râu\s+tây', 'dâu tây'],
    ];

    for (final pair in replacements) {
      final regex = RegExp(
        '(^|[\\s,.;:!?()"\'-])(${pair[0]})(?=\$|[\\s,.;:!?()"\'-])',
        caseSensitive: false,
        unicode: true,
      );
      text = text.replaceAllMapped(regex, (m) => '${m.group(1) ?? ''}${pair[1]}');
    }

    return text.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  void _finishListening() {
    _isListening = false;
    _safeNotify();
    final cb = _activeOnDone;
    _activeOnDone = null;
    cb?.call();
  }

  /// Bắt đầu lắng nghe giọng nói tiếng Việt (`vi_VN`). Trả về `true` nếu mở micro thành công.
  Future<bool> startListening({
    required ValueChanged<String> onResult,
    VoidCallback? onDone,
  }) async {
    _activeOnDone = onDone;
    try {
      if (_isSpeaking) {
        await stopSpeaking();
      }
      if (!_speechInitialized) {
        _speechInitialized = await _speechToText.initialize(
          onStatus: (status) {
            if (status == 'done' || status == 'notListening') {
              if (_isListening) {
                _finishListening();
              }
            }
          },
          onError: (_) {
            if (_isListening) {
              _finishListening();
            }
          },
        );
      }

      if (!_speechInitialized) {
        _finishListening();
        return false;
      }

      _isListening = true;
      _safeNotify();

      await _speechToText.listen(
        localeId: 'vi_VN',
        pauseFor: const Duration(seconds: 4),
        listenFor: const Duration(seconds: 30),
        listenOptions: SpeechListenOptions(
          listenMode: ListenMode.dictation,
          partialResults: true,
          cancelOnError: false,
        ),
        onResult: (result) {
          final text = normalizeVietnameseSpeech(result.recognizedWords);
          if (text.isNotEmpty) {
            onResult(text);
          }
          if (result.finalResult) {
            _finishListening();
          }
        },
      );
      return true;
    } catch (_) {
      _finishListening();
      return false;
    }
  }

  /// Dừng lắng nghe micro hiện tại.
  Future<void> stopListening() async {
    _activeOnDone = null;
    try {
      if (_speechInitialized) {
        await _speechToText.stop();
      }
    } catch (_) {
      // Bỏ qua lỗi platform trên môi trường không hỗ trợ micro
    } finally {
      if (_isListening) {
        _isListening = false;
        _safeNotify();
      }
    }
  }

  /// Đọc nội dung tin nhắn bằng giọng tiếng Việt (`vi-VN`). Nếu đang đọc đúng tin nhắn đó thì dừng lại.
  Future<void> speak(String messageId, String text) async {
    if (_isSpeaking && _speakingMessageId == messageId) {
      await stopSpeaking();
      return;
    }

    final cleanText = _stripMarkdownForSpeech(text);
    if (cleanText.isEmpty) return;

    try {
      await stopSpeaking();
      await _ensureTtsInitialized();
      _isSpeaking = true;
      _speakingMessageId = messageId;
      _safeNotify();
      await _flutterTts.speak(cleanText);
    } catch (_) {
      _isSpeaking = false;
      _speakingMessageId = null;
      _safeNotify();
    }
  }

  /// Dừng đọc TTS ngay lập tức.
  Future<void> stopSpeaking() async {
    try {
      await _flutterTts.stop();
    } catch (_) {
      // Bỏ qua lỗi platform trên môi trường test/desktop chưa có TTS
    } finally {
      if (_isSpeaking || _speakingMessageId != null) {
        _isSpeaking = false;
        _speakingMessageId = null;
        _safeNotify();
      }
    }
  }

  String _stripMarkdownForSpeech(String raw) {
    return raw
        .replaceAll(RegExp(r'\*\*|__|`|\*|#'), '')
        .replaceAll('•', ',')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _activeOnDone = null;
    if (_speechInitialized) {
      try {
        _speechToText.stop().then<void>((_) {}, onError: (_) {});
      } catch (_) {}
    }
    if (_ttsInitialized) {
      try {
        _flutterTts.stop().then<void>((_) {}, onError: (_) {});
      } catch (_) {}
    }
    super.dispose();
  }
}
