import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';

/// Hiệu ứng chuyển trang mượt 260ms: trượt ngang nhẹ + mờ dần + phóng nhẹ 0.97 -> 1.0.
class SmoothPageRoute<T> extends PageRouteBuilder<T> {
  SmoothPageRoute({
    required WidgetBuilder builder,
    super.settings,
    super.transitionDuration = const Duration(milliseconds: 260),
    super.reverseTransitionDuration = const Duration(milliseconds: 220),
  }) : super(
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: PlantixTheme.smoothCurve,
              reverseCurve: Curves.easeInCubic,
            );
            final slide = Tween<Offset>(
              begin: const Offset(0.06, 0.0),
              end: Offset.zero,
            ).animate(curved);
            final scale = Tween<double>(
              begin: 0.972,
              end: 1.0,
            ).animate(curved);

            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: slide,
                child: ScaleTransition(
                  scale: scale,
                  child: child,
                ),
              ),
            );
          },
        );
}
