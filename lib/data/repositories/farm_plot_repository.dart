import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/farm_plot_models.dart';

/// Kho lưu trữ cục bộ danh sách mảnh vườn của người dùng qua SharedPreferences.
class FarmPlotRepository {
  static const String storageKey = 'mam_xanh_farm_plots_v1';

  const FarmPlotRepository();

  Future<List<FarmPlot>> loadPlots() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(storageKey);
      if (raw == null || raw.isEmpty) {
        return FarmPlot.samplePlots();
      }
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        return FarmPlot.samplePlots();
      }
      final parsed = decoded
          .whereType<Map<String, dynamic>>()
          .map(FarmPlot.fromJson)
          .toList();
      return parsed.isNotEmpty ? parsed : FarmPlot.samplePlots();
    } catch (e) {
      debugPrint('FarmPlotRepository.loadPlots failed: $e');
      return FarmPlot.samplePlots();
    }
  }

  Future<bool> savePlots(List<FarmPlot> plots) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(plots.map((p) => p.toJson()).toList());
      return await prefs.setString(storageKey, encoded);
    } catch (e) {
      debugPrint('FarmPlotRepository.savePlots failed: $e');
      return false;
    }
  }
}
