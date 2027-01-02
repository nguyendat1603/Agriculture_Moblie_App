import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agro_ot_mobile/core/theme/plantix_theme.dart';
import 'package:agro_ot_mobile/data/datasources/remote/agro_api_client.dart';
import 'package:agro_ot_mobile/data/models/auth_models.dart';
import 'package:agro_ot_mobile/presentation/screens/auth/auth_screen.dart';
import 'package:agro_ot_mobile/presentation/screens/auth/change_password_screen.dart';
import 'package:agro_ot_mobile/presentation/screens/tabs/profile_tab.dart';
import 'package:agro_ot_mobile/presentation/state/agri_library_controller.dart';
import 'package:agro_ot_mobile/presentation/state/auth_controller.dart';
import 'package:agro_ot_mobile/presentation/state/farm_nutrition_controller.dart';
import 'package:agro_ot_mobile/presentation/widgets/tactile_3d/tactile_3d.dart';

class _MockGoogleDelegate implements GoogleSignInDelegate {
  GoogleSignInDelegateResult nextResult = const GoogleSignInDelegateResult(
    status: GoogleSignInStatus.success,
    credential: GoogleSignInCredential(
      idToken: 'dev_google:hoa.google@gmail.com:Nguyễn Thị Hoa',
      email: 'hoa.google@gmail.com',
      displayName: 'Nguyễn Thị Hoa',
    ),
  );
  int signInCalls = 0;
  int signOutCalls = 0;

  _MockGoogleDelegate();

  @override
  Future<GoogleSignInDelegateResult> signIn() async {
    signInCalls++;
    return nextResult;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
  }
}

class _FakeHeaders implements HttpHeaders {
  final Map<String, String> values = <String, String>{};

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    values[name.toLowerCase()] = value.toString();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeResponse extends Stream<List<int>> implements HttpClientResponse {
  @override
  final int statusCode;
  final List<int> _bytes;

  _FakeResponse({required this.statusCode, required String body})
      : _bytes = utf8.encode(body);

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    final c = StreamController<List<int>>();
    if (_bytes.isNotEmpty) c.add(_bytes);
    c.close();
    return c.stream.listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeRequest implements HttpClientRequest {
  final _FakeHeaders _headers = _FakeHeaders();
  final _FakeResponse _resp;
  final void Function(Map<String, String> headers)? _onClose;
  final StringBuffer bodyBuffer = StringBuffer();

  _FakeRequest(this._resp, {void Function(Map<String, String> headers)? onClose})
      : _onClose = onClose;

  @override
  HttpHeaders get headers => _headers;

  @override
  void write(Object? object) {
    if (object != null) bodyBuffer.write(object);
  }

  @override
  Future<HttpClientResponse> close() async {
    _onClose?.call(_headers.values);
    return _resp;
  }

  @override
  Future<HttpClientResponse> get done async => _resp;

  @override
  void abort([Object? exception, StackTrace? stackTrace]) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeClient implements HttpClient {
  final Future<HttpClientRequest> Function(String method, Uri uri) handler;

  @override
  Duration idleTimeout = Duration.zero;
  @override
  int? maxConnectionsPerHost;
  @override
  Duration? connectionTimeout;

  _FakeClient(this.handler);

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) =>
      handler(method, url);

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void _setViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('AgroApiClient Auth Endpoints & Bearer Header', () {
    test('default AgroApiClient gates all auth calls without network', () async {
      const client = AgroApiClient();
      expect(client.hasBackend, isFalse);

      await HttpOverrides.runZoned(
        () async {
          expect(
            await client.requestEmailOtp(email: 'a@b.com', purpose: 'register'),
            isNull,
          );
          expect(
            await client.verifyEmailOtp(
              email: 'a@b.com',
              purpose: 'register',
              otpCode: '123456',
            ),
            isNull,
          );
          expect(
            await client.registerAccount(
              email: 'a@b.com',
              password: 'Password1',
              displayName: 'Farmer',
              otpCode: '123456',
            ),
            isNull,
          );
          expect(
            await client.loginAccount(email: 'a@b.com', password: 'Password1'),
            isNull,
          );
          expect(await client.loginWithGoogle(idToken: 'tok'), isNull);
          expect(
            await client.changePassword(
              token: 'tok',
              currentPassword: 'Password1',
              newPassword: 'Password2',
              otpCode: '123456',
            ),
            isNull,
          );
          expect(
            await client.resetPasswordWithOtp(
              email: 'a@b.com',
              otpCode: '123456',
              newPassword: 'Password2',
            ),
            isNull,
          );
          expect(await client.fetchCurrentAccount(token: 'tok'), isNull);
          expect(await client.logoutAccount(token: 'tok'), isNull);
        },
        createHttpClient: (_) =>
            fail('Must not open HTTP connections when hasBackend == false'),
      );
    });

    test('online AgroApiClient attaches Bearer token on protected auth routes',
        () async {
      const client = AgroApiClient(baseUrl: 'http://127.0.0.1:8080');
      final capturedAuthHeaders = <String, String?>{};
      final capturedPaths = <String>[];

      await HttpOverrides.runZoned(
        () async {
          final otp = await client.requestEmailOtp(
            email: 'farmer@agrilib.vn',
            purpose: 'register',
          );
          expect(otp?.sent, isTrue);
          expect(otp?.devOtpCode, '654321');

          final me = await client.fetchCurrentAccount(token: 'bearer_secret_1');
          expect(me?.email, 'farmer@agrilib.vn');
          expect(me?.authProvider, AuthProviderType.emailPassword);
          expect(me?.emailVerified, isTrue);

          final cp = await client.changePassword(
            token: 'bearer_secret_1',
            currentPassword: 'OldPass123',
            newPassword: 'NewPass456',
            otpCode: '654321',
          );
          expect(cp?.success, isTrue);
          expect(cp?.account?.token, 'bearer_secret_2');

          final out = await client.logoutAccount(token: 'bearer_secret_2');
          expect(out?.success, isTrue);
        },
        createHttpClient: (_) => _FakeClient((method, uri) async {
          capturedPaths.add('$method ${uri.path}');
          late _FakeResponse resp;
          if (uri.path == '/api/v1/auth/otp/request') {
            resp = _FakeResponse(
              statusCode: 200,
              body: jsonEncode({
                'sent': true,
                'email': 'farmer@agrilib.vn',
                'purpose': 'register',
                'deliveryMode': 'dev_preview',
                'devOtpCode': '654321',
                'expiresInSeconds': 600,
                'cooldownSeconds': 45,
              }),
            );
          } else if (uri.path == '/api/v1/auth/me') {
            resp = _FakeResponse(
              statusCode: 200,
              body: jsonEncode({
                'userId': 'u_1',
                'email': 'farmer@agrilib.vn',
                'displayName': 'Minh Hoàng',
                'locationName': 'Đà Lạt, Lâm Đồng',
                'authProvider': 'local',
                'emailVerified': true,
                'hasPassword': true,
              }),
            );
          } else if (uri.path == '/api/v1/auth/change-password') {
            resp = _FakeResponse(
              statusCode: 200,
              body: jsonEncode({
                'status': 'password_changed',
                'userId': 'u_1',
                'token': 'bearer_secret_2',
                'email': 'farmer@agrilib.vn',
                'displayName': 'Minh Hoàng',
                'locationName': 'Đà Lạt, Lâm Đồng',
                'authProvider': 'local',
                'emailVerified': true,
                'hasPassword': true,
              }),
            );
          } else {
            resp = _FakeResponse(
              statusCode: 200,
              body: jsonEncode({'status': 'logged_out'}),
            );
          }
          return _FakeRequest(
            resp,
            onClose: (hdrs) {
              capturedAuthHeaders[uri.path] = hdrs['authorization'];
            },
          );
        }),
      );

      expect(capturedPaths, [
        'POST /api/v1/auth/otp/request',
        'GET /api/v1/auth/me',
        'POST /api/v1/auth/change-password',
        'POST /api/v1/auth/logout',
      ]);
      expect(capturedAuthHeaders['/api/v1/auth/me'], 'Bearer bearer_secret_1');
      expect(
        capturedAuthHeaders['/api/v1/auth/change-password'],
        'Bearer bearer_secret_1',
      );
      expect(
        capturedAuthHeaders['/api/v1/auth/logout'],
        'Bearer bearer_secret_2',
      );
    });
  });

  group('AuthController Dual-Mode Engine (Guest, OTP Lockout, Google, Passwords)',
      () {
    test(
        'guest flow, register + OTP (valid, cooldown, invalid & 5-attempt lockout), login, and salted storage',
        () async {
      var now = DateTime.utc(2027, 1, 2, 8, 0, 0);
      final controller = AuthController(
        nowProvider: () => now,
        autoInitialize: false,
      );
      addTearDown(controller.dispose);

      expect(controller.isGuest, isTrue);
      await controller.continueAsGuest();
      expect(controller.isGuest, isTrue);

      // 1. Request OTP -> returns 6-digit preview code + enforces 45s cooldown
      final otp1 = await controller.requestEmailOtp(
        email: 'nongdan@agrilib.vn',
        purpose: 'register',
      );
      expect(otp1.sent, isTrue);
      expect(otp1.deliveryMode, 'offline_local');
      expect(otp1.devOtpCode, matches(RegExp(r'^\d{6}$')));

      final cooldownFail = await controller.requestEmailOtp(
        email: 'nongdan@agrilib.vn',
        purpose: 'register',
      );
      expect(cooldownFail.sent, isFalse);
      expect(cooldownFail.retryAfterSeconds, 45);

      // 2. 5 wrong OTP attempts lock out even the valid OTP code
      final validCode = otp1.devOtpCode!;
      final wrongCode = validCode == '000000' ? '999999' : '000000';
      for (var i = 1; i <= 4; i++) {
        final bad = await controller.verifyEmailOtp(
          email: 'nongdan@agrilib.vn',
          purpose: 'register',
          otpCode: wrongCode,
        );
        expect(bad.success, isFalse);
        expect(bad.attemptsRemaining, 5 - i);
      }
      final fifthFail = await controller.verifyEmailOtp(
        email: 'nongdan@agrilib.vn',
        purpose: 'register',
        otpCode: wrongCode,
      );
      expect(fifthFail.success, isFalse);
      expect(fifthFail.attemptsRemaining, 0);

      final lockedEvenValid = await controller.registerWithEmailOtp(
        email: 'nongdan@agrilib.vn',
        password: 'Password2027',
        displayName: 'Trần Văn Nam',
        otpCode: validCode,
      );
      expect(lockedEvenValid.success, isFalse);

      // 3. Advance clock past 45s cooldown -> request fresh OTP -> check 10-min expiry & valid register
      now = now.add(const Duration(seconds: 46));
      final otp2 = await controller.requestEmailOtp(
        email: 'nongdan@agrilib.vn',
        purpose: 'register',
      );
      expect(otp2.sent, isTrue);
      final freshCode = otp2.devOtpCode!;

      // Test 10-min TTL expiry using clock jump, then re-request after cooldown
      now = now.add(const Duration(minutes: 11));
      final expiredRes = await controller.registerWithEmailOtp(
        email: 'nongdan@agrilib.vn',
        password: 'Password2027',
        displayName: 'Trần Văn Nam',
        otpCode: freshCode,
      );
      expect(expiredRes.success, isFalse);

      final otp3 = await controller.requestEmailOtp(
        email: 'nongdan@agrilib.vn',
        purpose: 'register',
      );
      expect(otp3.sent, isTrue);

      final regOk = await controller.registerWithEmailOtp(
        email: 'nongdan@agrilib.vn',
        password: 'Password2027',
        displayName: 'Trần Văn Nam',
        locationName: 'Mộc Châu, Sơn La',
        otpCode: otp3.devOtpCode!,
      );
      expect(regOk.success, isTrue);
      expect(controller.isAuthenticated, isTrue);
      expect(controller.currentAccount.email, 'nongdan@agrilib.vn');
      expect(controller.currentAccount.emailVerified, isTrue);
      expect(controller.currentAccount.hasPassword, isTrue);

      // Ensure zero plaintext password or OTP stored in SharedPreferences
      final prefs = await SharedPreferences.getInstance();
      final rawAccounts =
          prefs.getString(AuthController.kOfflineAccountsKey) ?? '';
      expect(rawAccounts, isNot(contains('Password2027')));
      expect(rawAccounts, contains('passwordHash'));
      expect(rawAccounts, contains('passwordSalt'));

      // 4. Logout & Login with wrong then right password
      await controller.logout();
      expect(controller.isGuest, isTrue);

      final badLogin = await controller.loginWithEmailPassword(
        email: 'nongdan@agrilib.vn',
        password: 'WrongPassword1',
      );
      expect(badLogin.success, isFalse);

      final okLogin = await controller.loginWithEmailPassword(
        email: 'nongdan@agrilib.vn',
        password: 'Password2027',
      );
      expect(okLogin.success, isTrue);
      expect(controller.currentAccount.displayName, 'Trần Văn Nam');
    });

    test(
        'change password with OTP (wrong current password vs valid) & forgot/reset password via OTP',
        () async {
      final now = DateTime.utc(2027, 1, 2, 10, 0, 0);
      final controller = AuthController(
        nowProvider: () => now,
        otpCooldownSeconds: 0,
        autoInitialize: false,
      );
      addTearDown(controller.dispose);

      final regOtp = await controller.requestEmailOtp(
        email: 'bao.tran@agrilib.vn',
        purpose: 'register',
      );
      await controller.registerWithEmailOtp(
        email: 'bao.tran@agrilib.vn',
        password: 'InitialPass1',
        displayName: 'Trần Gia Bảo',
        otpCode: regOtp.devOtpCode!,
      );

      final cpOtp = await controller.requestEmailOtp(
        email: 'bao.tran@agrilib.vn',
        purpose: 'change_password',
      );
      expect(cpOtp.sent, isTrue);

      // Wrong current password rejected without consuming OTP
      final wrongCurrent = await controller.changePassword(
        currentPassword: 'NotCurrent1',
        newPassword: 'UpdatedPass2',
        otpCode: cpOtp.devOtpCode!,
      );
      expect(wrongCurrent.success, isFalse);

      // Valid current password + OTP succeeds and updates credentials
      final cpOk = await controller.changePassword(
        currentPassword: 'InitialPass1',
        newPassword: 'UpdatedPass2',
        otpCode: cpOtp.devOtpCode!,
      );
      expect(cpOk.success, isTrue);

      await controller.logout();
      expect(
        (await controller.loginWithEmailPassword(
          email: 'bao.tran@agrilib.vn',
          password: 'InitialPass1',
        ))
            .success,
        isFalse,
      );
      expect(
        (await controller.loginWithEmailPassword(
          email: 'bao.tran@agrilib.vn',
          password: 'UpdatedPass2',
        ))
            .success,
        isTrue,
      );

      // Forgot / Reset password via OTP
      await controller.logout();
      final rpOtp = await controller.requestEmailOtp(
        email: 'bao.tran@agrilib.vn',
        purpose: 'reset_password',
      );
      expect(rpOtp.sent, isTrue);
      final rpOk = await controller.resetPasswordWithOtp(
        email: 'bao.tran@agrilib.vn',
        otpCode: rpOtp.devOtpCode!,
        newPassword: 'RecoveredPass9',
      );
      expect(rpOk.success, isTrue);
      expect(controller.isAuthenticated, isTrue);

      await controller.logout();
      expect(
        (await controller.loginWithEmailPassword(
          email: 'bao.tran@agrilib.vn',
          password: 'RecoveredPass9',
        ))
            .success,
        isTrue,
      );
    });

    test('Google Sign-In via injected mock delegate & fallback handling',
        () async {
      final mockGoogle = _MockGoogleDelegate();
      final controller = AuthController(
        googleSignInDelegate: mockGoogle,
        autoInitialize: false,
      );
      addTearDown(controller.dispose);

      final res = await controller.signInWithGoogle();
      expect(res.success, isTrue);
      expect(mockGoogle.signInCalls, 1);
      expect(controller.currentAccount.authProvider, AuthProviderType.google);
      expect(controller.currentAccount.email, 'hoa.google@gmail.com');
      expect(controller.currentAccount.emailVerified, isTrue);
      expect(controller.currentAccount.hasPassword, isFalse);

      await controller.logout();
      expect(mockGoogle.signOutCalls, 1);
      expect(controller.isGuest, isTrue);

      // Unavailable Google Play Services signals fallback dialog cleanly
      mockGoogle.nextResult = const GoogleSignInDelegateResult(
        status: GoogleSignInStatus.unavailable,
        errorMessage: 'Not configured',
      );
      final unavailableRes = await controller.signInWithGoogle();
      expect(unavailableRes.success, isFalse);
      expect(unavailableRes.googleUnavailable, isTrue);

      // User completes fallback Google dialog
      final fallbackOk = await controller.signInWithGoogle(
        fallbackEmail: 'fallback.farmer@gmail.com',
        fallbackDisplayName: 'Nông Dân Thử Nghiệm',
      );
      expect(fallbackOk.success, isTrue);
      expect(controller.currentAccount.authProvider, AuthProviderType.google);
      expect(controller.currentAccount.email, 'fallback.farmer@gmail.com');
    });
  });

  group('AuthScreen, ChangePasswordScreen & ProfileTab Account Card UI', () {
    for (final viewport in const [Size(360, 780), Size(390, 844)]) {
      testWidgets(
        'ProfileTab renders Tài khoản AgriLib flat card, keeps Clay3DCard == 2 & supports Auth + ChangePassword flows at ${viewport.width.toInt()}x${viewport.height.toInt()}',
        (WidgetTester tester) async {
          _setViewport(tester, viewport);

          final mockGoogle = _MockGoogleDelegate();
          final library = AgriLibraryController();
          final nutrition = FarmNutritionController();
          final auth = AuthController(
            googleSignInDelegate: mockGoogle,
            library: library,
            otpCooldownSeconds: 0,
            autoInitialize: false,
          );
          await tester.runAsync(() async {
            for (var i = 0; i < 40 && !library.isReady; i++) {
              await Future<void>.delayed(const Duration(milliseconds: 20));
            }
          });
          addTearDown(library.dispose);
          addTearDown(nutrition.dispose);
          addTearDown(auth.dispose);

          await tester.pumpWidget(
            MaterialApp(
              theme: PlantixTheme.lightTheme(),
              home: ProfileTab(
                nutritionController: nutrition,
                library: library,
                onOpenLibraryTab: () {},
                authController: auth,
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Strict test guard: ProfileTab Clay3DCard count MUST remain == 2
          expect(find.byType(Clay3DCard), findsNWidgets(2));
          expect(
            find.byKey(const ValueKey<String>('profile_account_card')),
            findsOneWidget,
          );
          expect(find.text('Tài khoản AgriLib'), findsOneWidget);
          expect(
            find.text('Chế độ Khách · Dữ liệu lưu cục bộ'),
            findsOneWidget,
          );
          expect(find.text('Người làm vườn'), findsOneWidget);

          // 1. Open AuthScreen -> switch to Register -> request OTP -> autofill -> register
          await tester.tap(
            find.byKey(const ValueKey<String>('profile_open_auth_btn')),
          );
          await tester.pumpAndSettle();
          expect(find.byType(AuthScreen), findsOneWidget);

          await tester.tap(
            find.byKey(const ValueKey<String>('auth_tab_register')),
          );
          await tester.pumpAndSettle();

          await tester.enterText(
            find.byKey(const ValueKey<String>('auth_display_name_input')),
            'Lê Văn An',
          );
          await tester.enterText(
            find.byKey(const ValueKey<String>('auth_email_input')),
            'an.le@agrilib.vn',
          );
          await tester.enterText(
            find.byKey(const ValueKey<String>('auth_password_input')),
            'AgriStrong2027',
          );
          await tester.pump();

          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('auth_otp_request_button')),
          );
          await tester.tap(
            find.byKey(const ValueKey<String>('auth_otp_request_button')),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const ValueKey<String>('auth_otp_preview_box')),
            findsOneWidget,
          );
          await tester.tap(
            find.byKey(const ValueKey<String>('auth_otp_autofill_btn')),
          );
          await tester.pump();

          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('auth_submit_register_button')),
          );
          await tester.tap(
            find.byKey(const ValueKey<String>('auth_submit_register_button')),
          );
          await tester.pumpAndSettle();

          // Back on ProfileTab: signed-in badge, email, and synced display name
          expect(find.byType(ProfileTab), findsOneWidget);
          expect(find.byType(Clay3DCard), findsNWidgets(2));
          expect(find.text('Đã xác thực OTP'), findsOneWidget);
          expect(find.text('an.le@agrilib.vn'), findsOneWidget);
          expect(find.text('Lê Văn An'), findsOneWidget);

          // 2. Open ChangePasswordScreen -> test wrong current password -> valid OTP change
          await tester.tap(
            find.byKey(const ValueKey<String>('profile_change_password_btn')),
          );
          await tester.pumpAndSettle();
          expect(find.byType(ChangePasswordScreen), findsOneWidget);
          expect(
            find.byKey(const ValueKey<String>('change_pw_strength_bar')),
            findsOneWidget,
          );

          await tester.tap(
            find.byKey(const ValueKey<String>('change_pw_otp_request_btn')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(const ValueKey<String>('change_pw_otp_preview_box')),
            findsOneWidget,
          );
          final cpCode = auth.lastOtpDispatch!.devOtpCode!;

          await tester.enterText(
            find.byKey(const ValueKey<String>('change_pw_current_input')),
            'WrongPass1',
          );
          await tester.enterText(
            find.byKey(const ValueKey<String>('change_pw_new_input')),
            'AgriNew2028',
          );
          await tester.enterText(
            find.byKey(const ValueKey<String>('change_pw_confirm_input')),
            'AgriNew2028',
          );
          await tester.enterText(
            find.byKey(const ValueKey<String>('change_pw_otp_input')),
            cpCode,
          );
          await tester.pump();
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey<String>('change_pw_submit_btn')),
            160,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('change_pw_submit_btn')),
          );
          await tester.pumpAndSettle();

          // Error banner shown for wrong current password
          expect(
            find.byKey(const ValueKey<String>('change_pw_error_banner')),
            findsOneWidget,
          );

          // Fix current password and submit
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey<String>('change_pw_current_input')),
            -160,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          await tester.enterText(
            find.byKey(const ValueKey<String>('change_pw_current_input')),
            'AgriStrong2027',
          );
          await tester.pump();
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey<String>('change_pw_submit_btn')),
            160,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('change_pw_submit_btn')),
          );
          await tester.pumpAndSettle();

          // Returned to ProfileTab cleanly; now logout and test Google quick login
          expect(find.byType(ProfileTab), findsOneWidget);
          await tester.ensureVisible(
            find.byKey(const ValueKey<String>('profile_logout_btn')),
          );
          await tester.pumpAndSettle();
          await tester.tap(
            find.byKey(const ValueKey<String>('profile_logout_btn')),
          );
          await tester.pumpAndSettle();
          expect(
            find.text('Chế độ Khách · Dữ liệu lưu cục bộ'),
            findsOneWidget,
          );

          await tester.tap(
            find.byKey(const ValueKey<String>('profile_google_quick_btn')),
          );
          await tester.pumpAndSettle();
          expect(find.text('Google OAuth'), findsOneWidget);
          expect(find.text('hoa.google@gmail.com'), findsOneWidget);

          // Google user opening ChangePasswordScreen sees optional current password badge
          await tester.tap(
            find.byKey(const ValueKey<String>('profile_change_password_btn')),
          );
          await tester.pumpAndSettle();
          expect(
            find.byKey(
              const ValueKey<String>('change_pw_google_optional_badge'),
            ),
            findsOneWidget,
          );

          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'AuthScreen supports non-blocking Guest continue and Forgot Password OTP flow',
      (WidgetTester tester) async {
        _setViewport(tester, const Size(390, 844));
        final auth = AuthController(
          otpCooldownSeconds: 0,
          autoInitialize: false,
        );
        addTearDown(auth.dispose);

        // Seed an offline account to test Forgot Password UI flow
        final regOtp = await auth.requestEmailOtp(
          email: 'forgot@agrilib.vn',
          purpose: 'register',
        );
        await auth.registerWithEmailOtp(
          email: 'forgot@agrilib.vn',
          password: 'FirstPass1',
          displayName: 'Phạm Thị Lan',
          otpCode: regOtp.devOtpCode!,
        );
        await auth.logout();

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => AuthScreen(authController: auth),
                        ),
                      );
                    },
                    child: const Text('Open Auth'),
                  ),
                ),
              ),
            ),
          ),
        );

        // 1. Open AuthScreen -> continue as guest pops cleanly
        await tester.tap(find.text('Open Auth'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('auth_guest_continue_button')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('auth_guest_continue_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Open Auth'), findsOneWidget);
        expect(auth.isGuest, isTrue);

        // 2. Open AuthScreen -> open Forgot Password sheet -> reset via OTP
        await tester.tap(find.text('Open Auth'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey<String>('auth_forgot_password_button')),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey<String>('forgot_pw_email_input')),
          'forgot@agrilib.vn',
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('forgot_pw_request_otp_btn')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey<String>('forgot_pw_otp_preview')),
          findsOneWidget,
        );
        final resetCode = auth.lastOtpDispatch!.devOtpCode!;

        await tester.enterText(
          find.byKey(const ValueKey<String>('forgot_pw_otp_input')),
          resetCode,
        );
        await tester.enterText(
          find.byKey(const ValueKey<String>('forgot_pw_new_pw_input')),
          'ResetStrong2',
        );
        await tester.enterText(
          find.byKey(const ValueKey<String>('forgot_pw_confirm_pw_input')),
          'ResetStrong2',
        );
        await tester.ensureVisible(
          find.byKey(const ValueKey<String>('forgot_pw_submit_btn')),
        );
        await tester.tap(
          find.byKey(const ValueKey<String>('forgot_pw_submit_btn')),
        );
        await tester.pumpAndSettle();

        expect(auth.isAuthenticated, isTrue);
        expect(auth.currentAccount.email, 'forgot@agrilib.vn');
        expect(tester.takeException(), isNull);
      },
    );
  });
}
