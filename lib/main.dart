import 'package:flutter/material.dart';

import 'core/theme/plantix_theme.dart';
import 'presentation/screens/main_shell_screen.dart';
import 'presentation/state/agri_library_controller.dart';
import 'presentation/state/farm_nutrition_controller.dart';
import 'presentation/state/farm_plot_controller.dart';
import 'presentation/widgets/phone_frame_wrapper.dart';

void main() {
  runApp(const AgroOtMobileApp());
}

class AgroOtMobileApp extends StatefulWidget {
  const AgroOtMobileApp({super.key});

  @override
  State<AgroOtMobileApp> createState() => _AgroOtMobileAppState();
}

class _AgroOtMobileAppState extends State<AgroOtMobileApp> {
  final FarmNutritionController _nutritionController =
      FarmNutritionController();
  final AgriLibraryController _libraryController = AgriLibraryController();
  final FarmPlotController _farmPlotController = FarmPlotController();

  @override
  void dispose() {
    _nutritionController.dispose();
    _libraryController.dispose();
    _farmPlotController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _nutritionController,
      builder: (context, _) {
        return MaterialApp(
          title: 'Mầm Xanh - Thư viện Cây trồng & Dinh dưỡng',
          debugShowCheckedModeBanner: false,
          theme: PlantixTheme.lightTheme(),
          builder: (context, child) {
            return PhoneFrameWrapper(
              controller: _nutritionController,
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: MainShellScreen(
            controller: _nutritionController,
            library: _libraryController,
            farmController: _farmPlotController,
          ),
        );
      },
    );
  }
}
