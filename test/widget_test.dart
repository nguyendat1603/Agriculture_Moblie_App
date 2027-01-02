import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agro_ot_mobile/data/datasources/remote/agro_api_client.dart';
import 'package:agro_ot_mobile/main.dart';
import 'package:agro_ot_mobile/presentation/screens/auth/auth_screen.dart';
import 'package:agro_ot_mobile/presentation/screens/main_shell_screen.dart';
import 'package:agro_ot_mobile/presentation/widgets/realistic_botanical_login_backdrop.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    AgroApiClient.resetRuntimeConfig();
  });

  tearDown(() {
    AgroApiClient.resetRuntimeConfig();
  });

  testWidgets(
      'Cold launch shows botanical AuthScreen startup gate, creates plain account and enters 5-tab MainShellScreen',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const AgroOtMobileApp());
    await tester.pumpAndSettle();

    // 1. Cold launch lands on Startup Gate (no Guest bypass) with botanical backdrop
    expect(find.byType(AuthScreen), findsOneWidget);
    expect(find.byType(RealisticBotanicalLoginBackdrop), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('auth_guest_continue_button')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('auth_online_mode_badge')),
      findsOneWidget,
    );

    // Quick login buttons & Tạo tài khoản tab visible
    expect(
      find.byKey(const ValueKey<String>('login_facebook_btn')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('login_google_btn')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('login_phone_btn')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('auth_tab_register')),
      findsOneWidget,
    );

    // 2. Switch to Tạo tài khoản -> default Tài khoản chay (no OTP) -> create account
    await tester.tap(find.byKey(const ValueKey<String>('auth_tab_register')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey<String>('register_username_field')),
      'nhavuon_moi',
    );
    await tester.enterText(
      find.byKey(const ValueKey<String>('register_password_field')),
      'matkhau123',
    );
    await tester.enterText(
      find.byKey(const ValueKey<String>('register_confirm_password_field')),
      'matkhau123',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey<String>('register_username_submit_btn')),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('register_username_submit_btn')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    // 3. Entered 5-tab MainShellScreen without overflow
    expect(find.byType(MainShellScreen), findsOneWidget);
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
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.takeException(), isNull);
  });
}
