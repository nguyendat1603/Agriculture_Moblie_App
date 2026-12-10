import 'package:flutter_test/flutter_test.dart';

import 'package:agro_ot_mobile/main.dart';

void main() {
  testWidgets('AgroOtMobileApp renders 4 Plantix navigation tabs',
      (WidgetTester tester) async {
    await tester.pumpWidget(const AgroOtMobileApp());
    await tester.pump();

    expect(find.text('Cây trồng'), findsWidgets);
    expect(find.text('Thư viện'), findsWidgets);
    expect(find.text('Cộng đồng'), findsWidgets);
    expect(find.text('Cá nhân'), findsWidgets);
  });
}
