import 'package:agro_ot_mobile/core/utils/voice_assistant_helper.dart';
import 'package:agro_ot_mobile/data/datasources/remote/agro_api_client.dart';
import 'package:agro_ot_mobile/data/models/agri_models.dart';
import 'package:agro_ot_mobile/data/models/farm_plot_models.dart';
import 'package:agro_ot_mobile/data/repositories/agri_library_repository.dart';
import 'package:agro_ot_mobile/data/repositories/farm_plot_repository.dart';
import 'package:agro_ot_mobile/presentation/state/agri_library_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_to_text.dart';

class _FakeSpeechToText extends Fake implements SpeechToText {
  void Function(String)? _statusListener;
  void Function(SpeechRecognitionError)? _errorListener;
  int initializeCalls = 0;
  int listenCalls = 0;
  int stopCalls = 0;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #initialize) {
      initializeCalls++;
      _statusListener =
          invocation.namedArguments[#onStatus] as void Function(String)?;
      _errorListener = invocation.namedArguments[#onError]
          as void Function(SpeechRecognitionError)?;
      return Future<bool>.value(true);
    }
    if (invocation.memberName == #listen) {
      listenCalls++;
      return Future<void>.value();
    }
    if (invocation.memberName == #stop) {
      stopCalls++;
      return Future<void>.value();
    }
    return super.noSuchMethod(invocation);
  }

  void emitStatus(String status) {
    _statusListener?.call(status);
  }

  void emitError(String errorMsg) {
    _errorListener?.call(SpeechRecognitionError(errorMsg, true));
  }
}

class _FakeFlutterTts extends Fake implements FlutterTts {
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #stop) {
      return Future<int>.value(1);
    }
    return super.noSuchMethod(invocation);
  }
}

class _SpyApiClient extends AgroApiClient {
  int checkHealthCalls = 0;
  int fetchCommunityCalls = 0;
  int weatherNetworkCalls = 0;

  _SpyApiClient() : super(baseUrl: '');

  @override
  Future<bool> checkHealth() async {
    checkHealthCalls++;
    return false;
  }

  @override
  Future<List<CommunityPostModel>?> fetchCommunityPosts() async {
    fetchCommunityCalls++;
    return const [];
  }

  @override
  Future<WeatherAdvisory> fetchWeatherByCoordinates({
    required double lat,
    required double lon,
    required String locationName,
    Duration timeout = const Duration(milliseconds: 4500),
    DateTime? nowUtc,
  }) async {
    weatherNetworkCalls++;
    throw StateError('Weather network endpoint must not be called');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('VoiceAssistantHelper (#13)', () {
    test('normalizeVietnameseSpeech repairs agricultural STT errors', () {
      expect(VoiceAssistantHelper.normalizeVietnameseSpeech('   '), '');
      expect(
        VoiceAssistantHelper.normalizeVietnameseSpeech(
          '  nay tươi rồi, bóng phân và xem canh cả chua với râu tây  ',
        ),
        'nay tưới rồi, bón phân và xen canh cà chua với dâu tây',
      );
      expect(
        VoiceAssistantHelper.normalizeVietnameseSpeech(
          'đã đó ph và đó ec, xả lách xịt thúc xong',
        ),
        'đã đo pH và đo EC, xà lách xịt thuốc xong',
      );
    });

    test('repeated startListening calls invoke latest onDone, not stale first',
        () async {
      final fakeSpeech = _FakeSpeechToText();
      final helper = VoiceAssistantHelper(
        speechToText: fakeSpeech,
        flutterTts: _FakeFlutterTts(),
      );

      int firstDoneCount = 0;
      int secondDoneCount = 0;
      int thirdDoneCount = 0;
      int fourthDoneCount = 0;

      // 1st listening session registers initialize(onStatus/onError) once.
      final started1 = await helper.startListening(
        onResult: (_) {},
        onDone: () => firstDoneCount++,
      );
      expect(started1, isTrue);
      expect(helper.isListening, isTrue);
      expect(fakeSpeech.initializeCalls, 1);
      expect(fakeSpeech.listenCalls, 1);

      fakeSpeech.emitStatus('done');
      expect(helper.isListening, isFalse);
      expect(firstDoneCount, 1);
      expect(secondDoneCount, 0);

      // 2nd listening session must fire secondDoneCount, not stale firstDoneCount.
      final started2 = await helper.startListening(
        onResult: (_) {},
        onDone: () => secondDoneCount++,
      );
      expect(started2, isTrue);
      expect(helper.isListening, isTrue);
      expect(fakeSpeech.initializeCalls, 1);
      expect(fakeSpeech.listenCalls, 2);

      fakeSpeech.emitStatus('done');
      expect(helper.isListening, isFalse);
      expect(firstDoneCount, 1);
      expect(secondDoneCount, 1);

      // 3rd session ending with error invokes only thirdDoneCount.
      final started3 = await helper.startListening(
        onResult: (_) {},
        onDone: () => thirdDoneCount++,
      );
      expect(started3, isTrue);
      fakeSpeech.emitError('error_speech_timeout');
      expect(helper.isListening, isFalse);
      expect(firstDoneCount, 1);
      expect(secondDoneCount, 1);
      expect(thirdDoneCount, 1);

      // 4th session cancelled via stopListening clears _activeOnDone.
      final started4 = await helper.startListening(
        onResult: (_) {},
        onDone: () => fourthDoneCount++,
      );
      expect(started4, isTrue);
      await helper.stopListening();
      fakeSpeech.emitStatus('notListening');
      expect(helper.isListening, isFalse);
      expect(fourthDoneCount, 0);

      helper.dispose();
    });
  });

  group('FarmPlotRepository (#17)', () {
    test('loadPlots returns sample plots safely and logs on corrupt JSON',
        () async {
      SharedPreferences.setMockInitialValues({
        FarmPlotRepository.storageKey: '{corrupt-json',
      });

      final logs = <String>[];
      final originalDebugPrint = debugPrint;
      debugPrint = (String? message, {int? wrapWidth}) {
        if (message != null) logs.add(message);
      };
      addTearDown(() => debugPrint = originalDebugPrint);

      const repo = FarmPlotRepository();
      final plots = await repo.loadPlots();

      expect(plots.length, FarmPlot.samplePlots().length);
      expect(
        logs.any((m) => m.contains('FarmPlotRepository.loadPlots failed')),
        isTrue,
      );
    });

    test('savePlots returns true on valid mock prefs and persists data',
        () async {
      SharedPreferences.setMockInitialValues({});
      const repo = FarmPlotRepository();
      final sample = FarmPlot.samplePlots();

      final saved = await repo.savePlots(sample);
      expect(saved, isTrue);

      final reloaded = await repo.loadPlots();
      expect(reloaded.length, sample.length);
      expect(reloaded.first.id, sample.first.id);
    });
  });

  group('AgriLibraryController (#10)', () {
    test('starts up without weather network calls and selectCity is in-memory',
        () async {
      SharedPreferences.setMockInitialValues({});
      final spyApi = _SpyApiClient();
      final controller = AgriLibraryController(
        repository: AgriLibraryRepository(apiClient: spyApi),
      );

      for (var i = 0; i < 40 && !controller.isReady; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      // Allow _syncBackground microtasks/futures to settle.
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(controller.isReady, isTrue);
      expect(spyApi.weatherNetworkCalls, 0);
      expect(controller.selectedCity.key, WeatherCity.presets.first.key);
      expect(controller.weather.isLiveOpenMeteo, isFalse);

      final prefs = await SharedPreferences.getInstance();
      final prefsKeysBefore = prefs.getKeys().toSet();
      final healthCallsBefore = spyApi.checkHealthCalls;
      final communityCallsBefore = spyApi.fetchCommunityCalls;

      int notifications = 0;
      controller.addListener(() => notifications++);

      final targetCity = WeatherCity.presets[1];
      await controller.selectCity(targetCity);

      expect(controller.selectedCity.key, targetCity.key);
      expect(controller.weather.locationName, targetCity.name);
      expect(controller.weather.isLiveOpenMeteo, isFalse);
      expect(notifications, 1);
      expect(spyApi.weatherNetworkCalls, 0);
      expect(spyApi.checkHealthCalls, healthCallsBefore);
      expect(spyApi.fetchCommunityCalls, communityCallsBefore);
      expect(prefs.getKeys().toSet(), prefsKeysBefore);
      expect(prefs.containsKey('agro_selected_city_v1'), isFalse);

      controller.dispose();
    });
  });
}
