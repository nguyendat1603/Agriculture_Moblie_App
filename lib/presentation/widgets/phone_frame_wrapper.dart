import 'package:flutter/material.dart';

import '../../core/theme/plantix_theme.dart';
import '../state/farm_nutrition_controller.dart';

/// Khung xem trước màn hình điện thoại trên màn hình rộng.
class PhoneFrameWrapper extends StatelessWidget {
  final FarmNutritionController controller;
  final Widget child;

  const PhoneFrameWrapper({
    super.key,
    required this.controller,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWideLaptopScreen = constraints.maxWidth > 620;
        if (!isWideLaptopScreen) {
          return child;
        }

        return Scaffold(
          backgroundColor: const Color(0xFF141E18),
          body: Column(
            children: [
              // Thanh điều khiển gọn nhẹ trên màn hình rộng
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                color: const Color(0xFF0C130F),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Row(
                        children: [
                          Icon(
                            Icons.eco_rounded,
                            color: Color(0xFF4ADE80),
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'AgroLib · Xem trước di động',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white24),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                      onPressed: controller.toggleLaptopPhoneFrame,
                      icon: Icon(
                        controller.showLaptopPhoneFrame
                            ? Icons.fullscreen
                            : Icons.stay_current_portrait,
                        size: 16,
                      ),
                      label: Text(
                        controller.showLaptopPhoneFrame
                            ? 'Toàn màn hình'
                            : 'Khung điện thoại',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: controller.showLaptopPhoneFrame
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: 396,
                              maxHeight: 844,
                            ),
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.black,
                                borderRadius: BorderRadius.circular(44),
                                border: Border.all(
                                  color: const Color(0xFF2D3B32),
                                  width: 8,
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black54,
                                    blurRadius: 32,
                                    offset: Offset(0, 14),
                                  ),
                                ],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(36),
                                child: Column(
                                  children: [
                                    Container(
                                      height: 28,
                                      color: PlantixTheme.background,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 22,
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          const Text(
                                            '09:41',
                                            style: TextStyle(
                                              color: PlantixTheme.textPrimary,
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          Container(
                                            width: 82,
                                            height: 15,
                                            decoration: BoxDecoration(
                                              color: Colors.black,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                          ),
                                          const Row(
                                            children: [
                                              Icon(
                                                Icons.wifi,
                                                color: PlantixTheme.textPrimary,
                                                size: 13,
                                              ),
                                              SizedBox(width: 4),
                                              Icon(
                                                Icons.battery_full,
                                                color: PlantixTheme.textPrimary,
                                                size: 13,
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    Expanded(child: child),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      )
                    : child,
              ),
            ],
          ),
        );
      },
    );
  }
}
