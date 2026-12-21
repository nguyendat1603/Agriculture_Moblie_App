import 'package:flutter/foundation.dart';

import '../../data/datasources/remote/http_transport.dart';
import '../../data/models/agri_models.dart';
import '../../data/models/farm_plot_models.dart';
import '../../data/repositories/farm_plot_repository.dart';

/// Bộ điều khiển quản lý danh sách mảnh vườn, chế độ canh tác (Đơn canh / Xen canh / Luân canh)
/// và tự động tải thời tiết thực địa Open-Meteo theo đúng tọa độ tâm (centroid) của mảnh vườn đang chọn.
class FarmPlotController extends ChangeNotifier {
  final FarmPlotRepository _repo;
  final bool _autoFetchWeather;

  bool _isReady = false;
  bool _isLoadingWeather = false;
  List<FarmPlot> _plots = const [];
  String? _activePlotId;
  WeatherAdvisory _activeWeather =
      WeatherAdvisory.fallback('Phường 8, Đà Lạt, Lâm Đồng');

  FarmPlotController({
    FarmPlotRepository repository = const FarmPlotRepository(),
    bool autoFetchWeather = true,
  })  : _repo = repository,
        _autoFetchWeather = autoFetchWeather {
    _initialize();
  }

  bool get isReady => _isReady;
  bool get isLoadingWeather => _isLoadingWeather;
  List<FarmPlot> get plots => List.unmodifiable(_plots);
  WeatherAdvisory get activeWeather => _activeWeather;

  FarmPlot? get activePlot {
    if (_plots.isEmpty) return null;
    if (_activePlotId != null) {
      for (final p in _plots) {
        if (p.id == _activePlotId) return p;
      }
    }
    return _plots.first;
  }

  Future<void> _initialize() async {
    _plots = await _repo.loadPlots();
    if (_plots.isNotEmpty) {
      _activePlotId = _plots.first.id;
      _activeWeather = WeatherAdvisory.fallback(_plots.first.locationLabel);
    }
    _isReady = true;
    notifyListeners();

    if (_autoFetchWeather && activePlot != null) {
      await refreshActivePlotWeather();
    }
  }

  Future<void> selectPlot(String id) async {
    if (_activePlotId == id) return;
    if (!_plots.any((p) => p.id == id)) return;
    _activePlotId = id;
    final current = activePlot;
    if (current != null) {
      _activeWeather = WeatherAdvisory.fallback(current.locationLabel);
    }
    notifyListeners();
    if (_autoFetchWeather) {
      await refreshActivePlotWeather();
    }
  }

  Future<void> addPlot(FarmPlot plot) async {
    _plots = [plot, ..._plots];
    _activePlotId = plot.id;
    _activeWeather = WeatherAdvisory.fallback(plot.locationLabel);
    notifyListeners();
    await _repo.savePlots(_plots);
    if (_autoFetchWeather) {
      await refreshActivePlotWeather();
    }
  }

  Future<void> updatePlot(FarmPlot plot) async {
    FarmPlot? previous;
    for (final p in _plots) {
      if (p.id == plot.id) {
        previous = p;
        break;
      }
    }
    _plots = _plots.map((p) => p.id == plot.id ? plot : p).toList();
    notifyListeners();
    await _repo.savePlots(_plots);
    final locationChanged = previous == null ||
        previous.centroidLat != plot.centroidLat ||
        previous.centroidLng != plot.centroidLng ||
        previous.locationLabel != plot.locationLabel;
    if (_autoFetchWeather && _activePlotId == plot.id && locationChanged) {
      await refreshActivePlotWeather();
    }
  }

  Future<void> deletePlot(String id) async {
    _plots = _plots.where((p) => p.id != id).toList();
    if (_activePlotId == id || !_plots.any((p) => p.id == _activePlotId)) {
      _activePlotId = _plots.isNotEmpty ? _plots.first.id : null;
    }
    final nextActive = activePlot;
    if (nextActive != null) {
      _activeWeather = WeatherAdvisory.fallback(nextActive.locationLabel);
    } else {
      _activeWeather = WeatherAdvisory.fallback('Chưa chọn mảnh vườn');
    }
    notifyListeners();
    await _repo.savePlots(_plots);
    if (_autoFetchWeather && nextActive != null) {
      await refreshActivePlotWeather();
    }
  }

  DailyCareLog get todayCareLog {
    final dateKey = FarmPlot.todayDateKey();
    final current = activePlot;
    if (current == null) {
      return DailyCareLog(dateKey: dateKey);
    }
    return current.careLogForDate(dateKey);
  }

  bool isCareTaskDoneToday(CareTaskType task) => todayCareLog.isDone(task);

  Future<void> setCareTaskDone(
    CareTaskType task,
    bool done, {
    String? note,
  }) async {
    final current = activePlot;
    if (current == null) return;
    final dateKey = FarmPlot.todayDateKey();
    final existing = current.careLogForDate(dateKey);
    final updatedLog = existing.withTask(task, done, notes: note);
    final nextLogs = Map<String, DailyCareLog>.from(current.careLogs)
      ..[dateKey] = updatedLog;
    await updatePlot(current.copyWith(careLogs: nextLogs));
  }

  Future<void> toggleCareTask(CareTaskType task) async {
    final nextDone = !isCareTaskDoneToday(task);
    await setCareTaskDone(task, nextDone);
  }

  Future<void> addIntercropToBed(String bedId, IntercropEntry entry) async {
    final current = activePlot;
    if (current == null) return;
    final updatedBeds = current.beds.map((b) {
      if (b.id != bedId) return b;
      final existingIdx =
          b.companionCrops.indexWhere((c) => c.cropId == entry.cropId);
      final nextCompanions = List<IntercropEntry>.from(b.companionCrops);
      if (existingIdx >= 0) {
        final prev = nextCompanions[existingIdx];
        nextCompanions[existingIdx] = prev.copyWith(
          plantCount: prev.plantCount + entry.plantCount,
          stageCode: entry.stageCode,
        );
      } else {
        nextCompanions.add(entry);
      }
      return b.copyWith(companionCrops: nextCompanions);
    }).toList();
    await updatePlot(current.copyWith(beds: updatedBeds));
  }

  Future<void> removeIntercropFromBed(String bedId, String cropId) async {
    final current = activePlot;
    if (current == null) return;
    final updatedBeds = current.beds.map((b) {
      if (b.id != bedId) return b;
      return b.copyWith(
        companionCrops:
            b.companionCrops.where((c) => c.cropId != cropId).toList(),
      );
    }).toList();
    await updatePlot(current.copyWith(beds: updatedBeds));
  }

  Future<void> addBedToActivePlot(FarmPlotBed bed) async {
    final current = activePlot;
    if (current == null) return;
    final updated = current.copyWith(beds: [...current.beds, bed]);
    await updatePlot(updated);
  }

  Future<void> removeBedFromActivePlot(String bedId) async {
    final current = activePlot;
    if (current == null) return;
    final updated = current.copyWith(
      beds: current.beds.where((b) => b.id != bedId).toList(),
    );
    await updatePlot(updated);
  }

  Future<void> updateBedInActivePlot(FarmPlotBed bed) async {
    final current = activePlot;
    if (current == null) return;
    final updated = current.copyWith(
      beds: current.beds.map((b) => b.id == bed.id ? bed : b).toList(),
    );
    await updatePlot(updated);
  }

  Future<void> setCultivationMode(CultivationMode mode) async {
    final current = activePlot;
    if (current == null) return;
    final updated = current.copyWith(cultivationMode: mode);
    await updatePlot(updated);
  }

  Future<void> setRotationPlan(List<RotationSeasonStep> plan) async {
    final current = activePlot;
    if (current == null) return;
    final updated = current.copyWith(rotationPlan: plan);
    await updatePlot(updated);
  }

  /// Gọi trực tiếp Open-Meteo theo tọa độ tâm mảnh vườn đang chọn, có fallback ngoại tuyến an toàn.
  Future<void> refreshActivePlotWeather() async {
    final plot = activePlot;
    if (plot == null) return;

    _isLoadingWeather = true;
    notifyListeners();

    try {
      final lat = plot.centroidLat.toStringAsFixed(5);
      final lng = plot.centroidLng.toStringAsFixed(5);
      final url =
          'https://api.open-meteo.com/v1/forecast?latitude=$lat&longitude=$lng'
          '&current=temperature_2m,relative_humidity_2m,wind_speed_10m,weather_code'
          '&hourly=precipitation_probability&forecast_days=1';

      final data = await httpRequestJson(
        method: 'GET',
        url: url,
        timeout: const Duration(milliseconds: 4500),
      );

      if (data != null && data['current'] is Map<String, dynamic>) {
        _activeWeather = _parseOpenMeteo(data, plot.locationLabel);
      } else {
        _activeWeather = WeatherAdvisory.fallback(plot.locationLabel);
      }
    } catch (_) {
      _activeWeather = WeatherAdvisory.fallback(plot.locationLabel);
    } finally {
      _isLoadingWeather = false;
      notifyListeners();
    }
  }

  WeatherAdvisory _parseOpenMeteo(
    Map<String, dynamic> data,
    String locationName,
  ) {
    final current = data['current'] as Map<String, dynamic>;
    final temp = (current['temperature_2m'] as num?)?.toDouble() ?? 26.0;
    final humidity = (current['relative_humidity_2m'] as num?)?.toInt() ?? 70;
    final wind = (current['wind_speed_10m'] as num?)?.toDouble() ?? 8.0;
    final code = (current['weather_code'] as num?)?.toInt() ?? 1;

    int rainProb = 20;
    final hourly = data['hourly'];
    if (hourly is Map<String, dynamic> &&
        hourly['precipitation_probability'] is List) {
      final list = (hourly['precipitation_probability'] as List)
          .whereType<num>()
          .toList();
      if (list.isNotEmpty) {
        final hour = DateTime.now().hour.clamp(0, list.length - 1);
        rainProb = list[hour].toInt();
      }
    }

    final conditionVi = _describeWmoCode(code);
    final bool isHeavyRain = rainProb >= 65 || (code >= 61 && code <= 99);
    final bool isExtremeSunny = temp >= 33.0 && rainProb < 30;

    final String sprayStatus;
    final String sprayLevel;
    final String sprayAdvice;
    if (isHeavyRain || wind >= 20.0) {
      sprayStatus = 'Không nên phun';
      sprayLevel = 'bad';
      sprayAdvice =
          'Mưa cao ($rainProb%) hoặc gió mạnh (${wind.toStringAsFixed(1)} km/h) dễ rửa trôi phân thuốc.';
    } else if (temp >= 33.0 || wind >= 14.0 || rainProb >= 45) {
      sprayStatus = 'Cân nhắc';
      sprayLevel = 'caution';
      sprayAdvice =
          'Nhiệt độ/gió hơi cao — nên phun tưới vào sáng sớm (06:00–08:00) hoặc chiều mát (15:00–17:00).';
    } else {
      sprayStatus = 'Thuận lợi';
      sprayLevel = 'good';
      sprayAdvice =
          'Thời tiết êm dịu, gió nhẹ (${wind.toStringAsFixed(1)} km/h) — rất thích hợp để tưới phân & phun sinh học.';
    }

    final String fungalRiskLevel;
    final String fungalAlert;
    if (humidity >= 85 || (humidity >= 78 && rainProb >= 50)) {
      fungalRiskLevel = 'Cao';
      fungalAlert =
          'Ẩm độ $humidity% thuận lợi cho nấm sương mai, thán thư; cần tỉa lá gốc thoáng gió và ngắt tưới ban đêm.';
    } else if (humidity >= 72) {
      fungalRiskLevel = 'Trung bình';
      fungalAlert =
          'Ẩm độ $humidity% — kiểm tra mặt dưới lá vào sáng sớm để phát hiện sớm đốm lá.';
    } else {
      fungalRiskLevel = 'Thấp';
      fungalAlert = 'Ẩm độ $humidity% khô thoáng, nguy cơ nấm bệnh thấp.';
    }

    final scenario = isHeavyRain
        ? 'heavyRain'
        : (isExtremeSunny ? 'extremeSunny' : 'mild');

    return WeatherAdvisory(
      locationName: locationName,
      temperatureC: double.parse(temp.toStringAsFixed(1)),
      humidityPct: humidity,
      windSpeedKmh: double.parse(wind.toStringAsFixed(1)),
      rainProbabilityPct: rainProb,
      conditionVi: conditionVi,
      sprayStatus: sprayStatus,
      sprayLevel: sprayLevel,
      sprayAdvice: sprayAdvice,
      fungalRiskLevel: fungalRiskLevel,
      fungalAlert: fungalAlert,
      recommendedWeatherScenario: scenario,
      isLiveOpenMeteo: true,
    );
  }

  String _describeWmoCode(int code) {
    if (code == 0) return 'Trời quang, nắng đẹp';
    if (code <= 3) return 'Ít mây, nắng nhẹ';
    if (code <= 48) return 'Sương mù nhẹ';
    if (code <= 57) return 'Mưa phùn rải rác';
    if (code <= 67) return 'Có mưa rào';
    if (code <= 82) return 'Mưa rào cục bộ';
    return 'Dông lốc, mưa lớn';
  }
}
