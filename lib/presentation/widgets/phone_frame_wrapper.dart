import 'package:flutter/material.dart';

import '../../core/theme/plantix_theme.dart';
import '../state/farm_nutrition_controller.dart';
import 'mam_xanh_logo.dart';

/// Khung xem trước màn hình điện thoại trên màn hình rộng (Soft 3D Botanical Studio).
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
          backgroundColor: const Color(0xFF0E1813),
          body: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0.0, -0.25),
                radius: 1.15,
                colors: [
                  Color(0xFF1A2D22),
                  Color(0xFF0E1813),
                  Color(0xFF09100C),
                ],
              ),
            ),
            child: Column(
              children: [
                // Thanh điều khiển gọn nhẹ trên màn hình rộng
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A110D).withValues(alpha: 0.88),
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
                      const Expanded(
                        child: Row(
                          children: [
                            AgriLibLogo(
                              size: 28,
                              borderRadius: PlantixTheme.radiusControl,
                            ),
                            SizedBox(width: 10),
                            Flexible(
                              child: Text(
                                'AgriLib · Xem trước di động',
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
                          backgroundColor: Colors.white.withValues(alpha: 0.09),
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
                                  borderRadius: BorderRadius.circular(46),
                                  border: Border.all(
                                    color: const Color(0xFF283C30),
                                    width: 8,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.52),
                                      blurRadius: 42,
                                      spreadRadius: -4,
                                      offset: const Offset(0, 20),
                                    ),
                                    BoxShadow(
                                      color: PlantixTheme.emeraldGlow
                                          .withValues(alpha: 0.14),
                                      blurRadius: 30,
                                      spreadRadius: -6,
                                    ),
                                  ],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(38),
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
                                              width: 84,
                                              height: 15,
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF101914),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                            ),
                                            const Row(
                                              children: [
                                                Icon(
                                                  Icons.wifi,
                                                  color:
                                                      PlantixTheme.textPrimary,
                                                  size: 13,
                                                ),
                                                SizedBox(width: 4),
                                                Icon(
                                                  Icons.battery_full,
                                                  color:
                                                      PlantixTheme.textPrimary,
                                                  size: 13,
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        child: LayoutBuilder(
                                          builder: (context, innerConstraints) {
                                            return MediaQuery(
                                              data: MediaQuery.of(context)
                                                  .copyWith(
                                                size: innerConstraints.biggest,
                                                padding: EdgeInsets.zero,
                                                viewPadding: EdgeInsets.zero,
                                              ),
                                              child: child,
                                            );
                                          },
                                        ),
                                      ),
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
          ),
        );
      },
    );
  }
}
