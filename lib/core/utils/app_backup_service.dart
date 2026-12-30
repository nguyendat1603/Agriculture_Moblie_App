import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../data/models/farm_plot_models.dart';
import '../../presentation/state/farm_plot_controller.dart';

/// Kết quả tóm tắt sau khi khôi phục dữ liệu từ bản sao lưu JSON.
class BackupRestoreSummary {
  final int plotsCount;
  final int expensesCount;
  final int harvestsCount;
  final int recipesCount;
  final int historyCount;
  final int trackedCropsCount;
  final int bookmarkedDiseasesCount;
  final int bookmarkedNewsCount;
  final int recentCalculationsCount;

  const BackupRestoreSummary({
    required this.plotsCount,
    required this.expensesCount,
    required this.harvestsCount,
    required this.recipesCount,
    required this.historyCount,
    this.trackedCropsCount = 0,
    this.bookmarkedDiseasesCount = 0,
    this.bookmarkedNewsCount = 0,
    this.recentCalculationsCount = 0,
  });

  String toSummaryVi() {
    return 'Đã khôi phục $plotsCount mảnh vườn, $harvestsCount đợt thu hoạch, '
        '$expensesCount khoản chi phí, $recipesCount công thức & $historyCount lịch sử chẩn đoán.';
  }
}

/// Dịch vụ sao lưu & khôi phục dữ liệu Mầm Xanh 100% ngoại tuyến bằng JSON chuẩn hóa.
class AppBackupService {
  static const int currentSchemaVersion = 1;
  static const String appId = 'mam_xanh';

  // Khóa SharedPreferences khớp 100% với AgriLibraryRepository.
  static const String kTrackedCropsKey = 'agro_tracked_crops_v1';
  static const String kBookmarksKey = 'agro_bookmarked_diseases_v1';
  static const String kBookmarkedNewsKey = 'agro_bookmarked_news_v1';
  static const String kDiagnosisHistoryKey = 'agro_diagnosis_history_v1';
  static const String kSavedRecipesKey = 'agro_saved_recipes_v1';
  static const String kRecentCalcsKey = 'agro_recent_calculations_v1';
  static const String kUserDisplayNameKey = 'agro_user_display_name_v1';
  static const String kUserLocationNameKey = 'agro_user_location_name_v1';

  const AppBackupService();

  List<dynamic> _readJsonList(SharedPreferences prefs, String key) {
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return const <dynamic>[];
    try {
      final decoded = jsonDecode(raw);
      return decoded is List<dynamic> ? decoded : const <dynamic>[];
    } catch (_) {
      return const <dynamic>[];
    }
  }

  /// Xuất toàn bộ dữ liệu mảnh vườn (kèm nhật ký thu hoạch & chi phí)
  /// và dữ liệu cá nhân trong SharedPreferences thành chuỗi JSON định dạng đẹp.
  Future<String> exportBackupJson({
    required FarmPlotController farmController,
    DateTime? exportedAt,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final timestamp = (exportedAt ?? DateTime.now()).toUtc().toIso8601String();

    final displayName = prefs.getString(kUserDisplayNameKey);
    final locationName = prefs.getString(kUserLocationNameKey);
    final trackedCrops = _readJsonList(prefs, kTrackedCropsKey);
    final bookmarkedDiseases = prefs.getStringList(kBookmarksKey) ?? const [];
    final bookmarkedNews = prefs.getStringList(kBookmarkedNewsKey) ?? const [];
    final diagnosisHistory = _readJsonList(prefs, kDiagnosisHistoryKey);
    final savedRecipes = _readJsonList(prefs, kSavedRecipesKey);
    final recentCalculations = _readJsonList(prefs, kRecentCalcsKey);

    final payload = <String, dynamic>{
      'schemaVersion': currentSchemaVersion,
      'app': appId,
      'exportedAt': timestamp,
      'activePlotId': farmController.activePlot?.id,
      'plots': farmController.plots.map((p) => p.toJson()).toList(),
      'userData': <String, dynamic>{
        'profile': <String, dynamic>{
          if (displayName != null && displayName.trim().isNotEmpty)
            'displayName': displayName.trim(),
          if (locationName != null && locationName.trim().isNotEmpty)
            'locationName': locationName.trim(),
        },
        'trackedCrops': trackedCrops,
        'bookmarkedDiseaseIds': bookmarkedDiseases,
        'bookmarkedNewsIds': bookmarkedNews,
        'diagnosisHistory': diagnosisHistory,
        'savedRecipes': savedRecipes,
        'recentCalculations': recentCalculations,
      },
    };

    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Xác thực và khôi phục toàn bộ dữ liệu từ chuỗi JSON sao lưu.
  /// Ném [FormatException] có thông điệp rõ ràng nếu JSON lỗi hoặc thiếu trường bắt buộc.
  Future<BackupRestoreSummary> importBackupJson({
    required String rawJson,
    required FarmPlotController farmController,
  }) async {
    final trimmed = rawJson.trim();
    if (trimmed.isEmpty) {
      throw const FormatException(
        'Dữ liệu JSON sao lưu đang trống. Vui lòng dán chuỗi JSON hợp lệ.',
      );
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(trimmed);
    } on FormatException catch (e) {
      throw FormatException('Chuỗi JSON không hợp lệ: ${e.message}');
    } catch (_) {
      throw const FormatException('Không thể giải mã dữ liệu JSON sao lưu.');
    }

    if (decoded is! Map) {
      throw const FormatException(
        'Dữ liệu sao lưu phải là một đối tượng JSON ({...}).',
      );
    }
    final root = Map<String, dynamic>.from(decoded);

    final appValue = root['app']?.toString().trim();
    if (appValue != appId) {
      throw const FormatException(
        'Tệp sao lưu không khớp ứng dụng Mầm Xanh (cần app="$appId").',
      );
    }

    final rawSchema = root['schemaVersion'];
    final schemaVersion = rawSchema is num ? rawSchema.toInt() : null;
    if (schemaVersion == null) {
      throw const FormatException(
        'Thiếu trường "schemaVersion" trong tệp sao lưu.',
      );
    }
    if (schemaVersion != currentSchemaVersion) {
      throw FormatException(
        'Phiên bản sao lưu schemaVersion=$schemaVersion chưa được hỗ trợ (hỗ trợ v$currentSchemaVersion).',
      );
    }

    final rawPlots = root['plots'];
    if (rawPlots is! List) {
      throw const FormatException(
        'Thiếu hoặc sai định dạng danh sách mảnh vườn ("plots").',
      );
    }

    final parsedPlots = <FarmPlot>[];
    for (var i = 0; i < rawPlots.length; i++) {
      final item = rawPlots[i];
      if (item is! Map) {
        throw FormatException(
          'Mảnh vườn tại vị trí #$i trong "plots" không đúng định dạng.',
        );
      }
      final plotMap = Map<String, dynamic>.from(item);
      if ((plotMap['id'] ?? '').toString().trim().isEmpty) {
        throw FormatException(
          'Mảnh vườn tại vị trí #$i thiếu trường định danh "id".',
        );
      }
      parsedPlots.add(FarmPlot.fromJson(plotMap));
    }

    final rawUserData = root['userData'];
    if (rawUserData != null && rawUserData is! Map) {
      throw const FormatException(
        'Trường "userData" trong bản sao lưu không đúng định dạng.',
      );
    }
    final userData = rawUserData is Map
        ? Map<String, dynamic>.from(rawUserData)
        : const <String, dynamic>{};

    final prefs = await SharedPreferences.getInstance();

    final rawProfile = userData['profile'];
    if (rawProfile is Map) {
      final profile = Map<String, dynamic>.from(rawProfile);
      final name = profile['displayName']?.toString().trim();
      final location = profile['locationName']?.toString().trim();
      if (name != null && name.isNotEmpty) {
        await prefs.setString(kUserDisplayNameKey, name);
      }
      if (location != null && location.isNotEmpty) {
        await prefs.setString(kUserLocationNameKey, location);
      }
    }

    int trackedCropsCount = 0;
    final rawTracked = userData['trackedCrops'];
    if (rawTracked is List) {
      trackedCropsCount = rawTracked.length;
      await prefs.setString(kTrackedCropsKey, jsonEncode(rawTracked));
    }

    int bookmarkedDiseasesCount = 0;
    final rawBookmarkedDiseases = userData['bookmarkedDiseaseIds'];
    if (rawBookmarkedDiseases is List) {
      final ids = rawBookmarkedDiseases
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toSet()
          .toList();
      bookmarkedDiseasesCount = ids.length;
      await prefs.setStringList(kBookmarksKey, ids);
    }

    int bookmarkedNewsCount = 0;
    final rawBookmarkedNews = userData['bookmarkedNewsIds'];
    if (rawBookmarkedNews is List) {
      final ids = rawBookmarkedNews
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toSet()
          .toList();
      bookmarkedNewsCount = ids.length;
      await prefs.setStringList(kBookmarkedNewsKey, ids);
    }

    int historyCount = 0;
    final rawHistory = userData['diagnosisHistory'];
    if (rawHistory is List) {
      historyCount = rawHistory.length;
      await prefs.setString(kDiagnosisHistoryKey, jsonEncode(rawHistory));
    }

    int recipesCount = 0;
    final rawRecipes = userData['savedRecipes'];
    if (rawRecipes is List) {
      recipesCount = rawRecipes.length;
      await prefs.setString(kSavedRecipesKey, jsonEncode(rawRecipes));
    }

    int recentCalcsCount = 0;
    final rawRecentCalcs = userData['recentCalculations'];
    if (rawRecentCalcs is List) {
      recentCalcsCount = rawRecentCalcs.length;
      await prefs.setString(kRecentCalcsKey, jsonEncode(rawRecentCalcs));
    }

    final activePlotId = root['activePlotId']?.toString().trim();
    await farmController.replacePlotsFromBackup(
      parsedPlots,
      activePlotId:
          (activePlotId == null || activePlotId.isEmpty) ? null : activePlotId,
    );

    final expensesCount =
        parsedPlots.fold<int>(0, (sum, p) => sum + p.expenses.length);
    final harvestsCount =
        parsedPlots.fold<int>(0, (sum, p) => sum + p.harvests.length);

    return BackupRestoreSummary(
      plotsCount: parsedPlots.length,
      expensesCount: expensesCount,
      harvestsCount: harvestsCount,
      recipesCount: recipesCount,
      historyCount: historyCount,
      trackedCropsCount: trackedCropsCount,
      bookmarkedDiseasesCount: bookmarkedDiseasesCount,
      bookmarkedNewsCount: bookmarkedNewsCount,
      recentCalculationsCount: recentCalcsCount,
    );
  }
}
