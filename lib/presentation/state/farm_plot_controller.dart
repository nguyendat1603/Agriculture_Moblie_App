import 'package:flutter/foundation.dart';

import '../../data/datasources/remote/agro_api_client.dart';
import '../../data/models/agri_models.dart';
import '../../data/models/farm_plot_models.dart';
import '../../data/repositories/farm_plot_repository.dart';

/// Bộ điều khiển quản lý danh sách mảnh vườn, chế độ canh tác (Đơn canh / Xen canh / Luân canh)
/// và tự động tải thời tiết thực địa Open-Meteo theo đúng tọa độ tâm (centroid) của mảnh vườn đang chọn.
class FarmPlotController extends ChangeNotifier {
  /// Số luống / loại cây tối đa hiển thị đồng thời trên 1 ruộng 3D (lưới 3×3).
  static const int maxBedsPerPlot = 9;

  final FarmPlotRepository _repo;
  final AgroApiClient _apiClient;
  final bool _autoFetchWeather;

  bool _isReady = false;
  bool _isLoadingWeather = false;
  bool _replacedFromBackup = false;
  List<FarmPlot> _plots = const [];
  String? _activePlotId;
  WeatherAdvisory _activeWeather =
      WeatherAdvisory.fallback('Phường 8, Đà Lạt, Lâm Đồng');

  FarmPlotController({
    FarmPlotRepository repository = const FarmPlotRepository(),
    AgroApiClient apiClient = const AgroApiClient(),
    bool autoFetchWeather = true,
  })  : _repo = repository,
        _apiClient = apiClient,
        _autoFetchWeather = autoFetchWeather {
    _initialize();
  }

  bool get isReady => _isReady;
  bool get isLoadingWeather => _isLoadingWeather;
  List<FarmPlot> get plots => List.unmodifiable(_plots);
  WeatherAdvisory get activeWeather => _activeWeather;

  bool get canAddBedToActivePlot {
    final current = activePlot;
    return current != null && current.beds.length < maxBedsPerPlot;
  }

  int get remainingBedSlots {
    final current = activePlot;
    if (current == null) return 0;
    return (maxBedsPerPlot - current.beds.length).clamp(0, maxBedsPerPlot);
  }

  FarmPlot _clampBedsToLimit(FarmPlot plot) {
    if (plot.beds.length <= maxBedsPerPlot) return plot;
    return plot.copyWith(
      beds: plot.beds.take(maxBedsPerPlot).toList(growable: false),
    );
  }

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
    final loaded = await _repo.loadPlots();
    if (_replacedFromBackup) return;
    _plots = loaded.map(_clampBedsToLimit).toList();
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
    final safePlot = _clampBedsToLimit(plot);
    _plots = [safePlot, ..._plots];
    _activePlotId = safePlot.id;
    _activeWeather = WeatherAdvisory.fallback(safePlot.locationLabel);
    notifyListeners();
    await _repo.savePlots(_plots);
    if (_autoFetchWeather) {
      await refreshActivePlotWeather();
    }
  }

  Future<void> updatePlot(FarmPlot plot) async {
    final safePlot = _clampBedsToLimit(plot);
    FarmPlot? previous;
    for (final p in _plots) {
      if (p.id == safePlot.id) {
        previous = p;
        break;
      }
    }
    _plots = _plots.map((p) => p.id == safePlot.id ? safePlot : p).toList();
    notifyListeners();
    await _repo.savePlots(_plots);
    final locationChanged = previous == null ||
        previous.centroidLat != safePlot.centroidLat ||
        previous.centroidLng != safePlot.centroidLng ||
        previous.locationLabel != safePlot.locationLabel;
    if (_autoFetchWeather && _activePlotId == safePlot.id && locationChanged) {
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

  /// Thêm một luống cây mới vào thửa ruộng đang chọn.
  /// Trả về `false` nếu thửa ruộng đã đạt giới hạn tối đa [maxBedsPerPlot] (9 loại cây).
  Future<bool> addBedToActivePlot(FarmPlotBed bed) async {
    final current = activePlot;
    if (current == null || current.beds.length >= maxBedsPerPlot) {
      return false;
    }
    final updated = current.copyWith(beds: [...current.beds, bed]);
    await updatePlot(updated);
    return true;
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

  /// Thêm khoản chi phí mùa vụ vào mảnh vườn đang chọn và lưu cục bộ.
  Future<void> addExpenseToActivePlot(SeasonExpenseEntry entry) async {
    final current = activePlot;
    if (current == null) return;
    final updated = current.copyWith(
      expenses: [entry, ...current.expenses],
    );
    await updatePlot(updated);
  }

  /// Xóa một khoản chi phí mùa vụ khỏi mảnh vườn đang chọn và lưu cục bộ.
  Future<void> removeExpenseFromActivePlot(String expenseId) async {
    final current = activePlot;
    if (current == null) return;
    final updated = current.copyWith(
      expenses: current.expenses.where((e) => e.id != expenseId).toList(),
    );
    await updatePlot(updated);
  }

  /// Thêm đợt thu hoạch nông sản vào mảnh vườn đang chọn và lưu cục bộ.
  Future<void> addHarvestToActivePlot(HarvestLogEntry entry) async {
    final current = activePlot;
    if (current == null) return;
    final updated = current.copyWith(
      harvests: [entry, ...current.harvests],
    );
    await updatePlot(updated);
  }

  /// Xóa một đợt thu hoạch khỏi mảnh vườn đang chọn và lưu cục bộ.
  Future<void> removeHarvestFromActivePlot(String harvestId) async {
    final current = activePlot;
    if (current == null) return;
    final updated = current.copyWith(
      harvests: current.harvests.where((h) => h.id != harvestId).toList(),
    );
    await updatePlot(updated);
  }

  /// Thay thế toàn bộ danh sách mảnh vườn khi khôi phục từ bản sao lưu JSON và lưu cục bộ.
  Future<void> replacePlotsFromBackup(
    List<FarmPlot> plots, {
    String? activePlotId,
  }) async {
    _replacedFromBackup = true;
    _plots = plots.map(_clampBedsToLimit).toList();
    if (_plots.isEmpty) {
      _activePlotId = null;
      _activeWeather = WeatherAdvisory.fallback('Chưa chọn mảnh vườn');
    } else if (activePlotId != null &&
        _plots.any((p) => p.id == activePlotId)) {
      _activePlotId = activePlotId;
      _activeWeather = WeatherAdvisory.fallback(activePlot!.locationLabel);
    } else {
      _activePlotId = _plots.first.id;
      _activeWeather = WeatherAdvisory.fallback(_plots.first.locationLabel);
    }
    _isReady = true;
    notifyListeners();
    await _repo.savePlots(_plots);
    if (_autoFetchWeather && activePlot != null) {
      await refreshActivePlotWeather();
    }
  }

  /// Gọi trực tiếp Open-Meteo theo tọa độ tâm mảnh vườn đang chọn, có fallback ngoại tuyến an toàn.
  Future<void> refreshActivePlotWeather() async {
    final plot = activePlot;
    if (plot == null) return;

    _isLoadingWeather = true;
    notifyListeners();

    try {
      _activeWeather = await _apiClient.fetchWeatherByCoordinates(
        lat: plot.centroidLat,
        lon: plot.centroidLng,
        locationName: plot.locationLabel,
      );
    } catch (_) {
      _activeWeather = WeatherAdvisory.fallback(plot.locationLabel);
    } finally {
      _isLoadingWeather = false;
      notifyListeners();
    }
  }
}
