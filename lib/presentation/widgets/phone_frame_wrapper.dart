import 'package:flutter/material.dart';

import '../../core/theme/plantix_theme.dart';
import '../state/farm_nutrition_controller.dart';

/// Khung xem trước màn hình điện thoại trên màn hình rộng (Enfarm × AgroLib Fusion).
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
          backgroundColor: const Color(0xFF101914),
          body: Column(
            children: [
              // Thanh điều khiển gọn nhẹ trên màn hình rộng
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF0A110D),
                  border: Border(
                    bottom: BorderSide(
                      color: Colors.white.withValues(alpha: 0.08),
                      width: 1,
                    ),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              gradient: PlantixTheme.emeraldHeroGradient,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: const Icon(
                              Icons.eco_rounded,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Flexible(
                            child: Text(
                              'AgroLib · Xem trước di động',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                                letterSpacing: -0.2,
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
                        backgroundColor: Colors.white.withValues(alpha: 0.08),
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.22),
                          width: 1,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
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
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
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
                                color: const Color(0xFF0A0F0C),
                                borderRadius: BorderRadius.circular(44),
                                border: Border.all(
                                  color: const Color(0xFF233329),
                                  width: 8,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.48),
                                    blurRadius: 36,
                                    offset: const Offset(0, 16),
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
                                              color: const Color(0xFF0F172A),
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
