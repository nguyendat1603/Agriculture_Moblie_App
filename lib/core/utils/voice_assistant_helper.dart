import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// Tiện ích giọng nói tiếng Việt cho Trợ lý AI Nông học:
/// - Nhận diện giọng nói (Speech-to-Text, `vi_VN`)
/// - Đọc phản hồi thành tiếng (Text-to-Speech, `vi-VN`, tốc độ 0.48)
/// Bọc toàn bộ lời gọi plugin trong try/catch để không bao giờ gây crash trên Web/Desktop/Test.
class VoiceAssistantHelper extends ChangeNotifier {
  final SpeechToText _speechToText = SpeechToText();
  final FlutterTts _flutterTts = FlutterTts();

  bool _speechInitialized = false;
  bool _ttsInitialized = false;
  bool _isListening = false;
  bool _isSpeaking = false;
  String? _speakingMessageId;
  bool _disposed = false;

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

  /// Bắt đầu lắng nghe giọng nói tiếng Việt (`vi_VN`). Trả về `true` nếu mở micro thành công.
  Future<bool> startListening({
    required ValueChanged<String> onResult,
    VoidCallback? onDone,
  }) async {
    try {
      if (_isSpeaking) {
        await stopSpeaking();
      }
      if (!_speechInitialized) {
        _speechInitialized = await _speechToText.initialize(
          onStatus: (status) {
            if (status == 'done' || status == 'notListening') {
              if (_isListening) {
                _isListening = false;
                _safeNotify();
                onDone?.call();
              }
            }
          },
          onError: (_) {
            if (_isListening) {
              _isListening = false;
              _safeNotify();
              onDone?.call();
            }
          },
        );
      }

      if (!_speechInitialized) {
        _isListening = false;
        _safeNotify();
        onDone?.call();
        return false;
      }

      _isListening = true;
      _safeNotify();

      await _speechToText.listen(
        localeId: 'vi_VN',
        listenOptions: SpeechListenOptions(
          listenMode: ListenMode.confirmation,
          partialResults: true,
        ),
        onResult: (result) {
          final text = result.recognizedWords.trim();
          if (text.isNotEmpty) {
            onResult(text);
          }
          if (result.finalResult) {
            _isListening = false;
            _safeNotify();
            onDone?.call();
          }
        },
      );
      return true;
    } catch (_) {
      _isListening = false;
      _safeNotify();
      onDone?.call();
      return false;
    }
  }

  /// Dừng lắng nghe micro hiện tại.
  Future<void> stopListening() async {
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
