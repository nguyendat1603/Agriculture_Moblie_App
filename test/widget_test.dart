import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:agro_ot_mobile/main.dart';

void main() {
  testWidgets('AgroOtMobileApp renders 5 navigation tabs without overflow',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const AgroOtMobileApp());
    await tester.pump();

    const tabLabels = [
      'Trang trại',
      'Trợ lý AI',
      'Thư viện',
      'Cộng đồng',
      'Cá nhân',
    ];

    for (final label in tabLabels) {
      expect(find.text(label), findsWidgets);
    }

    for (final label in tabLabels) {
      await tester.tap(find.text(label).last);
      await tester.pump();
    }
  });
}
