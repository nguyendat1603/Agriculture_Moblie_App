import 'package:flutter/material.dart';

import 'core/theme/plantix_theme.dart';
import 'presentation/screens/main_shell_screen.dart';
import 'presentation/state/farm_nutrition_controller.dart';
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
  final FarmNutritionController _controller = FarmNutritionController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return MaterialApp(
          title: 'Plantix - Thư viện Cây trồng',
          debugShowCheckedModeBanner: false,
          theme: PlantixTheme.lightTheme(),
          home: PhoneFrameWrapper(
            controller: _controller,
            child: MainShellScreen(controller: _controller),
          ),
        );
      },
    );
  }
}
