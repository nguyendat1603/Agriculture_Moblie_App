import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/datasources/remote/agro_api_client.dart';
import '../../data/models/auth_models.dart';
import 'agri_library_controller.dart';

/// Kết quả đánh giá độ mạnh mật khẩu theo chuẩn AgriLib (>= 8 ký tự, chữ cái, chữ số).
class PasswordStrengthResult {
  final bool hasMinLength;
  final bool hasLetter;
  final bool hasDigit;

  const PasswordStrengthResult({
    required this.hasMinLength,
    required this.hasLetter,
    required this.hasDigit,
  });

  bool get isStrong => hasMinLength && hasLetter && hasDigit;

  int get metCount =>
      (hasMinLength ? 1 : 0) + (hasLetter ? 1 : 0) + (hasDigit ? 1 : 0);

  double get progress => metCount / 3.0;
}

/// Thông tin xác thực trả về từ Google Sign-In SDK hoặc delegate test.
class GoogleSignInCredential {
  final String idToken;
  final String email;
  final String displayName;
  final String avatarUrl;

  const GoogleSignInCredential({
    required this.idToken,
    required this.email,
    required this.displayName,
    this.avatarUrl = '',
  });
}

enum GoogleSignInStatus {
  success,
  cancelled,
  unavailable,
  error,
}

class GoogleSignInDelegateResult {
  final GoogleSignInStatus status;
  final GoogleSignInCredential? credential;
  final String? errorMessage;

  const GoogleSignInDelegateResult({
    required this.status,
    this.credential,
    this.errorMessage,
  });
}

/// Giao diện trừu tượng cho Google Sign-In để dễ kiểm thử đơn vị và fallback đa nền tảng.
abstract class GoogleSignInDelegate {
  Future<GoogleSignInDelegateResult> signIn();
  Future<void> signOut();
}

/// Triển khai mặc định dùng `package:google_sign_in` + `GOOGLE_CLIENT_ID` qua `--dart-define`.
class PluginGoogleSignInDelegate implements GoogleSignInDelegate {
  static const String googleClientId =
      String.fromEnvironment('GOOGLE_CLIENT_ID');

  GoogleSignIn? _client;

  GoogleSignIn _getOrCreateClient() {
    if (_client != null) return _client!;
    final trimmedId = googleClientId.trim();
    _client = GoogleSignIn(
      scopes: const ['email', 'profile'],
      clientId: kIsWeb && trimmedId.isNotEmpty ? trimmedId : null,
      serverClientId: !kIsWeb && trimmedId.isNotEmpty ? trimmedId : null,
    );
    return _client!;
  }

  @override
  Future<GoogleSignInDelegateResult> signIn() async {
    try {
      final client = _getOrCreateClient();
      final account = await client.signIn();
      if (account == null) {
        return const GoogleSignInDelegateResult(
          status: GoogleSignInStatus.cancelled,
          errorMessage: 'Đã hủy đăng nhập Google.',
        );
      }
      final auth = await account.authentication;
      final idToken = (auth.idToken ?? '').trim();
      final email = account.email.trim();
      final displayName = (account.displayName ?? '').trim().isNotEmpty
          ? account.displayName!.trim()
          : email.split('@').first;
      final avatarUrl = (account.photoUrl ?? '').trim();

      if (idToken.isNotEmpty) {
        return GoogleSignInDelegateResult(
          status: GoogleSignInStatus.success,
          credential: GoogleSignInCredential(
            idToken: idToken,
            email: email,
            displayName: displayName,
            avatarUrl: avatarUrl,
          ),
        );
      }
      if (googleClientId.trim().isEmpty && email.isNotEmpty) {
        return GoogleSignInDelegateResult(
          status: GoogleSignInStatus.success,
          credential: GoogleSignInCredential(
            idToken: 'dev_google:$email:$displayName',
            email: email,
            displayName: displayName,
            avatarUrl: avatarUrl,
          ),
        );
      }
      return const GoogleSignInDelegateResult(
        status: GoogleSignInStatus.unavailable,
        errorMessage:
            'Không lấy được Google ID Token. Kiểm tra cấu hình GOOGLE_CLIENT_ID.',
      );
    } on PlatformException catch (e) {
      if (e.code == 'sign_in_canceled' || e.code == 'canceled') {
        return const GoogleSignInDelegateResult(
          status: GoogleSignInStatus.cancelled,
          errorMessage: 'Đã hủy đăng nhập Google.',
        );
      }
      return GoogleSignInDelegateResult(
        status: GoogleSignInStatus.unavailable,
        errorMessage: e.message ??
            'Google Play Services hoặc OAuth Client ID chưa sẵn sàng trên thiết bị.',
      );
    } on MissingPluginException {
      return const GoogleSignInDelegateResult(
        status: GoogleSignInStatus.unavailable,
        errorMessage:
            'Google Sign-In chưa được cấu hình native trên nền tảng này.',
      );
    } on UnimplementedError {
      return const GoogleSignInDelegateResult(
        status: GoogleSignInStatus.unavailable,
        errorMessage:
            'Google Sign-In chưa hỗ trợ trực tiếp trên nền tảng hiện tại.',
      );
    } catch (_) {
      return const GoogleSignInDelegateResult(
        status: GoogleSignInStatus.unavailable,
        errorMessage:
            'Google Sign-In hiện chưa khả dụng. Bạn có thể thử mô phỏng hoặc dùng Email + OTP.',
      );
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _client?.signOut();
    } catch (_) {
      // Bỏ qua lỗi khi plugin không sẵn sàng trên desktop/test.
    }
  }
}

/// Bộ điều khiển Tài khoản AgriLib (Dual-mode Online REST API + Offline salted SHA-256 & OTP).
class AuthController extends ChangeNotifier {
  static const String kSessionStorageKey = 'agrilib_auth_session_v1';
  static const String kOfflineAccountsKey = 'agrilib_offline_accounts_v1';
  static const String kOfflineOtpsKey = 'agrilib_offline_otps_v1';

  static const int defaultOtpCooldownSeconds = 45;
  static const int defaultOtpMaxAttempts = 5;
  static const Duration defaultOtpTtl = Duration(minutes: 10);

  static final RegExp _emailRegex = RegExp(
    r"^[a-zA-Z0-9.!#$%&'*+/=?^_`{|}~-]+@[a-zA-Z0-9-]+(?:\.[a-zA-Z0-9-]+)+$",
  );
  static final RegExp _usernameRegex = RegExp(r'^[a-z0-9._-]{3,32}$');
  static final RegExp _vnPhoneCleanRegex = RegExp(r'^0\d{9}$');
  static final RegExp _letterRegex = RegExp(r'[A-Za-zÀ-ỹ]');
  static final RegExp _digitRegex = RegExp(r'[0-9]');

  final AgroApiClient _apiClient;
  final GoogleSignInDelegate _googleSignIn;
  final AgriLibraryController? _library;
  final Future<void> Function(String displayName, String locationName)?
      _onProfileSynced;
  final DateTime Function() _nowUtc;
  final int otpCooldownSeconds;

  final Random _secureRandom = Random.secure();

  AuthUserAccount _currentAccount = AuthUserAccount.guest();
  bool _isReady = false;
  bool _isBusy = false;
  bool _isDisposed = false;
  bool _isServerReachable = false;
  String? _lastError;
  OtpDispatchResult? _lastOtpDispatch;

  AuthController({
    AgroApiClient apiClient = const AgroApiClient(),
    GoogleSignInDelegate? googleSignInDelegate,
    AgriLibraryController? library,
    Future<void> Function(String displayName, String locationName)?
        onProfileSynced,
    DateTime Function()? nowProvider,
    this.otpCooldownSeconds = defaultOtpCooldownSeconds,
    bool autoInitialize = true,
  })  : _apiClient = apiClient,
        _googleSignIn = googleSignInDelegate ?? PluginGoogleSignInDelegate(),
        _library = library,
        _onProfileSynced = onProfileSynced,
        _nowUtc = nowProvider ?? (() => DateTime.now().toUtc()) {
    if (autoInitialize) {
      _initialize();
    } else {
      _isReady = true;
    }
  }

  AuthUserAccount get currentAccount => _currentAccount;
  bool get isReady => _isReady;
  bool get isBusy => _isBusy;
  bool get isGuest => _currentAccount.isGuest;
  bool get isAuthenticated => _currentAccount.isAuthenticated;
  bool get hasBackend => _apiClient.hasBackend;
  bool get isOnlineMode => AgroApiClient.onlineModeEnabled;
  String get serverBaseUrl => _apiClient.resolvedBaseUrl.isNotEmpty
      ? _apiClient.resolvedBaseUrl
      : AgroApiClient.defaultSuggestedServerUrl;
  bool get isServerReachable => _isServerReachable;
  String? get lastError => _lastError;
  OtpDispatchResult? get lastOtpDispatch => _lastOtpDispatch;

  static bool isValidEmail(String email) {
    final norm = email.trim().toLowerCase();
    return norm.isNotEmpty && norm.length <= 254 && _emailRegex.hasMatch(norm);
  }

  static bool isValidUsername(String username) {
    final norm = username.trim().toLowerCase();
    return norm.isNotEmpty && _usernameRegex.hasMatch(norm);
  }

  static String? normalizeVnPhone(String raw) {
    var cleaned = raw.trim().replaceAll(RegExp(r'[\s.\-()]'), '');
    if (cleaned.startsWith('+84') && cleaned.length == 12) {
      final tail = cleaned.substring(3);
      if (RegExp(r'^\d{9}$').hasMatch(tail)) {
        cleaned = '0$tail';
      }
    }
    if (_vnPhoneCleanRegex.hasMatch(cleaned)) {
      return cleaned;
    }
    return null;
  }

  static PasswordStrengthResult evaluatePasswordStrength(String password) {
    return PasswordStrengthResult(
      hasMinLength: password.length >= 8,
      hasLetter: _letterRegex.hasMatch(password),
      hasDigit: _digitRegex.hasMatch(password),
    );
  }

  Future<bool> checkServerConnection() async {
    if (!AgroApiClient.onlineModeEnabled || !_apiClient.hasBackend) {
      _isServerReachable = false;
      _safeNotifyListeners();
      return false;
    }
    final ok = await _apiClient.checkHealth();
    _isServerReachable = ok;
    _safeNotifyListeners();
    return ok;
  }

  Future<bool> setOnlineServerUrl(String url) async {
    final trimmed = url.trim();
    if (trimmed.isEmpty) {
      _isServerReachable = false;
      _safeNotifyListeners();
      return false;
    }
    await AgroApiClient.configureOnlineServer(trimmed, online: true);
    return checkServerConnection();
  }

  Future<bool> enableOnlineMode() async {
    await AgroApiClient.setOnlineModeEnabled(true);
    if (_apiClient.resolvedBaseUrl.isEmpty) {
      await AgroApiClient.configureOnlineServer(
        AgroApiClient.defaultSuggestedServerUrl,
        online: true,
      );
    }
    return checkServerConnection();
  }

  Future<void> disableOnlineMode() async {
    await AgroApiClient.setOnlineModeEnabled(false);
    _isServerReachable = false;
    _safeNotifyListeners();
  }

  Future<void> ensureInitialized() async {
    if (_isReady) return;
    await _initialize();
  }

  /// Tải lại cấu hình phiên và trạng thái kết nối sau khi cập nhật cấu hình mạng lúc khởi động.
  Future<void> reloadSession() async {
    _isReady = false;
    _safeNotifyListeners();
    await _initialize();
  }

  Future<void> _initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(kSessionStorageKey);
      if (raw != null && raw.trim().isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          final loaded = AuthUserAccount.fromJson(decoded);
          if (loaded.isAuthenticated) {
            _currentAccount = loaded;
          }
        }
      }
      _isReady = true;
      _safeNotifyListeners();

      if (_apiClient.hasBackend) {
        _isServerReachable = await _apiClient.checkHealth();
        if (_isServerReachable &&
            _currentAccount.isAuthenticated &&
            _currentAccount.token.isNotEmpty) {
          final refreshed = await _apiClient.fetchCurrentAccount(
            token: _currentAccount.token,
          );
          if (refreshed != null && refreshed.isAuthenticated) {
            _currentAccount = refreshed;
            await _persistSession(_currentAccount);
          }
        }
        _safeNotifyListeners();
      }
    } catch (_) {
      _isReady = true;
      _safeNotifyListeners();
    }
  }

  void clearError() {
    if (_lastError == null) return;
    _lastError = null;
    _safeNotifyListeners();
  }

  void clearOtpPreview() {
    if (_lastOtpDispatch == null) return;
    _lastOtpDispatch = null;
    _safeNotifyListeners();
  }

  Future<OtpDispatchResult> requestEmailOtp({
    required String email,
    required String purpose,
  }) async {
    final normEmail = email.trim().toLowerCase();
    final normPurpose = purpose.trim();
    if (!isValidEmail(normEmail)) {
      final fail = OtpDispatchResult.failure(
        'Địa chỉ email không hợp lệ.',
        email: normEmail,
        purpose: normPurpose,
      );
      _lastError = fail.message;
      _safeNotifyListeners();
      return fail;
    }

    _setBusy(true);
    try {
      if (_apiClient.hasBackend) {
        final remote = await _apiClient.requestEmailOtp(
          email: normEmail,
          purpose: normPurpose,
          token: normPurpose == 'change_password' ? _currentAccount.token : null,
        );
        if (remote != null) {
          if (remote.sent) {
            _lastOtpDispatch = remote;
            _lastError = null;
          } else {
            _lastError = remote.message;
          }
          return remote;
        }
        if (await _apiClient.checkHealth()) {
          final fail = OtpDispatchResult.failure(
            'Không thể gửi mã OTP. Kiểm tra email hoặc đợi hết thời gian chờ 45 giây.',
            email: normEmail,
            purpose: normPurpose,
          );
          _lastError = fail.message;
          return fail;
        }
      }

      final local = await _requestOfflineOtp(
        email: normEmail,
        purpose: normPurpose,
      );
      if (local.sent) {
        _lastOtpDispatch = local;
        _lastError = null;
      } else {
        _lastError = local.message;
      }
      return local;
    } finally {
      _setBusy(false);
    }
  }

  Future<AuthOperationResult> verifyEmailOtp({
    required String email,
    required String purpose,
    required String otpCode,
  }) async {
    final normEmail = email.trim().toLowerCase();
    final normPurpose = purpose.trim();
    final cleanOtp = otpCode.trim();
    if (!isValidEmail(normEmail)) {
      return _fail('Địa chỉ email không hợp lệ.');
    }
    if (cleanOtp.isEmpty) {
      return _fail('Vui lòng nhập mã OTP 6 chữ số.');
    }

    _setBusy(true);
    try {
      if (_apiClient.hasBackend) {
        final remote = await _apiClient.verifyEmailOtp(
          email: normEmail,
          purpose: normPurpose,
          otpCode: cleanOtp,
        );
        if (remote != null) {
          _lastError = remote.success ? null : remote.message;
          return remote;
        }
        if (await _apiClient.checkHealth()) {
          return _fail('Mã OTP không đúng hoặc đã hết hạn.');
        }
      }
      final local = await _verifyOfflineOtp(
        email: normEmail,
        purpose: normPurpose,
        code: cleanOtp,
        consume: false,
      );
      _lastError = local.success ? null : local.message;
      return local;
    } finally {
      _setBusy(false);
    }
  }

  Future<AuthOperationResult> registerWithEmailOtp({
    required String email,
    required String password,
    required String displayName,
    String locationName = 'Đà Lạt, Lâm Đồng',
    required String otpCode,
  }) async {
    final normEmail = email.trim().toLowerCase();
    final cleanName = displayName.trim().isNotEmpty
        ? displayName.trim()
        : 'Người làm vườn';
    final cleanLocation = locationName.trim().isNotEmpty
        ? locationName.trim()
        : 'Đà Lạt, Lâm Đồng';
    final cleanOtp = otpCode.trim();

    if (!isValidEmail(normEmail)) {
      return _fail('Địa chỉ email không hợp lệ.');
    }
    if (!evaluatePasswordStrength(password).isStrong) {
      return _fail(
        'Mật khẩu phải có ít nhất 8 ký tự, gồm chữ cái và chữ số.',
      );
    }
    if (cleanOtp.length != 6 || int.tryParse(cleanOtp) == null) {
      return _fail('Mã OTP phải gồm đúng 6 chữ số.');
    }

    _setBusy(true);
    try {
      if (_apiClient.hasBackend) {
        final remote = await _apiClient.registerAccount(
          email: normEmail,
          password: password,
          displayName: cleanName,
          locationName: cleanLocation,
          otpCode: cleanOtp,
        );
        if (remote != null) {
          if (remote.success && remote.account != null) {
            await _applyAuthenticatedSession(remote.account!);
          } else {
            _lastError = remote.message;
          }
          return remote;
        }
        if (await _apiClient.checkHealth()) {
          return _fail(
            'Đăng ký không thành công. Kiểm tra lại mã OTP hoặc email đã tồn tại.',
          );
        }
      }

      return await _registerOfflineWithOtp(
        email: normEmail,
        password: password,
        displayName: cleanName,
        locationName: cleanLocation,
        otpCode: cleanOtp,
      );
    } finally {
      _setBusy(false);
    }
  }

  Future<AuthOperationResult> registerWithUsername({
    required String username,
    required String password,
    String? displayName,
    String locationName = 'Đà Lạt, Lâm Đồng',
  }) async {
    final normUsername = username.trim().toLowerCase();
    if (!isValidUsername(normUsername)) {
      return _fail(
        'Tên tài khoản phải dài 3–32 ký tự (a-z, 0-9, ., _, -).',
      );
    }
    if (password.length < 6 || password.length > 128) {
      return _fail('Mật khẩu phải có ít nhất 6 ký tự.');
    }
    final cleanName = (displayName ?? '').trim().isNotEmpty
        ? displayName!.trim()
        : normUsername;
    final cleanLocation = locationName.trim().isNotEmpty
        ? locationName.trim()
        : 'Đà Lạt, Lâm Đồng';

    _setBusy(true);
    try {
      if (_apiClient.hasBackend) {
        final remote = await _apiClient.registerWithUsername(
          username: normUsername,
          password: password,
          displayName: cleanName,
          locationName: cleanLocation,
        );
        if (remote != null) {
          _isServerReachable = true;
          if (remote.success && remote.account != null) {
            await _applyAuthenticatedSession(remote.account!);
          } else {
            _lastError = remote.message;
          }
          return remote;
        }
        if (await _apiClient.checkHealth()) {
          _isServerReachable = true;
          return _fail(
            'Tên tài khoản đã tồn tại hoặc thông tin đăng ký chưa hợp lệ.',
          );
        }
        _isServerReachable = false;
      }

      return await _registerOfflineUsername(
        username: normUsername,
        password: password,
        displayName: cleanName,
        locationName: cleanLocation,
      );
    } finally {
      _setBusy(false);
    }
  }

  Future<AuthOperationResult> loginWithEmailPassword({
    required String email,
    required String password,
    String? otpCode,
  }) async {
    final normEmail = email.trim().toLowerCase();
    if (!isValidEmail(normEmail)) {
      return _fail('Địa chỉ email không hợp lệ.');
    }
    return loginWithIdentifier(
      identifier: normEmail,
      password: password,
      otpCode: otpCode,
    );
  }

  Future<AuthOperationResult> loginWithIdentifier({
    required String identifier,
    required String password,
    String? otpCode,
  }) async {
    final rawId = identifier.trim().toLowerCase();
    if (rawId.isEmpty) {
      return _fail('Vui lòng nhập tên tài khoản hoặc email.');
    }
    if (password.isEmpty) {
      return _fail('Vui lòng nhập mật khẩu.');
    }

    _setBusy(true);
    try {
      if (_apiClient.hasBackend) {
        final remote = await _apiClient.loginAccount(
          identifier: rawId,
          password: password,
          otpCode: otpCode,
        );
        if (remote != null) {
          _isServerReachable = true;
          if (remote.success && remote.account != null) {
            await _applyAuthenticatedSession(remote.account!);
          } else {
            _lastError = remote.message;
          }
          return remote;
        }
        if (await _apiClient.checkHealth()) {
          _isServerReachable = true;
          return _fail('Sai tên tài khoản/email hoặc mật khẩu.');
        }
        _isServerReachable = false;
      }

      return await _loginOffline(
        identifier: rawId,
        password: password,
        otpCode: otpCode,
      );
    } finally {
      _setBusy(false);
    }
  }

  Future<AuthOperationResult> signInWithFacebook({
    String? displayName,
    String? email,
    String? facebookId,
  }) async {
    final cleanEmail = (email ?? '').trim().toLowerCase();
    if (cleanEmail.isNotEmpty && !isValidEmail(cleanEmail)) {
      return _fail('Địa chỉ email Facebook không hợp lệ.');
    }
    final cleanName = (displayName ?? '').trim().isNotEmpty
        ? displayName!.trim()
        : (cleanEmail.isNotEmpty
            ? cleanEmail.split('@').first
            : 'Nhà vườn Facebook');
    final fbId = (facebookId ?? '').trim().isNotEmpty
        ? facebookId!.trim()
        : 'fb_${sha256.convert(utf8.encode(cleanEmail.isNotEmpty ? cleanEmail : cleanName.toLowerCase())).toString().substring(0, 16)}';

    _setBusy(true);
    try {
      if (_apiClient.hasBackend) {
        final remote = await _apiClient.loginWithFacebook(
          facebookId: fbId,
          displayName: cleanName,
          email: cleanEmail,
        );
        if (remote != null) {
          _isServerReachable = true;
          if (remote.success && remote.account != null) {
            await _applyAuthenticatedSession(remote.account!);
          } else {
            _lastError = remote.message;
          }
          return remote;
        }
        if (await _apiClient.checkHealth()) {
          _isServerReachable = true;
          return _fail('Máy chủ từ chối xác thực tài khoản Facebook.');
        }
        _isServerReachable = false;
      }

      return await _loginOfflineWithFacebook(
        facebookId: fbId,
        displayName: cleanName,
        email: cleanEmail,
      );
    } finally {
      _setBusy(false);
    }
  }

  Future<GoogleSignInDelegateResult> prepareGoogleSignIn({
    String? fallbackEmail,
    String? fallbackDisplayName,
  }) async {
    if (fallbackEmail != null) {
      final normEmail = fallbackEmail.trim().toLowerCase();
      if (!isValidEmail(normEmail)) {
        const msg = 'Địa chỉ email Google không hợp lệ.';
        _lastError = msg;
        _safeNotifyListeners();
        return const GoogleSignInDelegateResult(
          status: GoogleSignInStatus.error,
          errorMessage: msg,
        );
      }
      final cleanName = (fallbackDisplayName ?? '').trim().isNotEmpty
          ? fallbackDisplayName!.trim()
          : normEmail.split('@').first;
      return GoogleSignInDelegateResult(
        status: GoogleSignInStatus.success,
        credential: GoogleSignInCredential(
          idToken: 'dev_google:$normEmail:$cleanName',
          email: normEmail,
          displayName: cleanName,
        ),
      );
    }

    final delegateRes = await _googleSignIn.signIn();
    if (delegateRes.status != GoogleSignInStatus.success &&
        delegateRes.errorMessage != null) {
      _lastError = delegateRes.errorMessage;
      _safeNotifyListeners();
    }
    return delegateRes;
  }

  Future<AuthOperationResult> completeGoogleSignInWithOtp({
    required GoogleSignInCredential credential,
    required String otpCode,
  }) async {
    final normEmail = credential.email.trim().toLowerCase();
    if (!isValidEmail(normEmail)) {
      return _fail('Tài khoản Google không có email hợp lệ.');
    }
    final cleanOtp = otpCode.trim();
    if (cleanOtp.length != 6 || int.tryParse(cleanOtp) == null) {
      return _fail('Vui lòng nhập đúng mã OTP 6 chữ số đã gửi về email.');
    }

    _setBusy(true);
    try {
      if (_apiClient.hasBackend) {
        final remote = await _apiClient.loginWithGoogle(
          idToken: credential.idToken,
          otpCode: cleanOtp,
          requireOtp: true,
        );
        if (remote != null) {
          _isServerReachable = true;
          if (remote.success && remote.account != null) {
            await _applyAuthenticatedSession(remote.account!);
          } else {
            _lastError = remote.message;
          }
          return remote;
        }
        if (await _apiClient.checkHealth()) {
          _isServerReachable = true;
          return _fail(
            'Mã Email OTP không đúng, đã hết hạn hoặc Google Token không hợp lệ.',
          );
        }
        _isServerReachable = false;
      }

      final otpRes = await _verifyOfflineOtp(
        email: normEmail,
        purpose: 'login_google',
        code: cleanOtp,
        consume: true,
      );
      if (!otpRes.success) {
        _lastError = otpRes.message;
        return otpRes;
      }

      return await _loginOfflineWithGoogle(credential);
    } finally {
      _setBusy(false);
    }
  }

  Future<OtpDispatchResult> requestPhoneEmailOtp({
    required String phone,
    required String email,
  }) async {
    final normPhone = normalizeVnPhone(phone);
    if (normPhone == null) {
      final fail = OtpDispatchResult.failure(
        'Số điện thoại Việt Nam không hợp lệ (10 chữ số, VD: 0912345678).',
        email: email.trim().toLowerCase(),
        purpose: 'login_phone',
      );
      _lastError = fail.message;
      _safeNotifyListeners();
      return fail;
    }
    return requestEmailOtp(email: email, purpose: 'login_phone');
  }

  Future<AuthOperationResult> signInWithPhoneOtp({
    required String phone,
    required String email,
    required String otpCode,
    String? displayName,
  }) async {
    final normPhone = normalizeVnPhone(phone);
    if (normPhone == null) {
      return _fail(
        'Số điện thoại Việt Nam không hợp lệ (10 chữ số, VD: 0912345678).',
      );
    }
    final normEmail = email.trim().toLowerCase();
    if (!isValidEmail(normEmail)) {
      return _fail('Địa chỉ email nhận OTP không hợp lệ.');
    }
    final cleanOtp = otpCode.trim();
    if (cleanOtp.length != 6 || int.tryParse(cleanOtp) == null) {
      return _fail('Mã OTP phải gồm đúng 6 chữ số.');
    }
    final cleanName = (displayName ?? '').trim().isNotEmpty
        ? displayName!.trim()
        : 'Nhà vườn ${normPhone.substring(normPhone.length - 4)}';

    _setBusy(true);
    try {
      if (_apiClient.hasBackend) {
        final remote = await _apiClient.loginWithPhoneOtp(
          phone: normPhone,
          email: normEmail,
          otpCode: cleanOtp,
          displayName: cleanName,
        );
        if (remote != null) {
          _isServerReachable = true;
          if (remote.success && remote.account != null) {
            await _applyAuthenticatedSession(remote.account!);
          } else {
            _lastError = remote.message;
          }
          return remote;
        }
        if (await _apiClient.checkHealth()) {
          _isServerReachable = true;
          return _fail(
            'Mã Email OTP không đúng hoặc đã hết hạn. Vui lòng thử lại.',
          );
        }
        _isServerReachable = false;
      }

      final otpRes = await _verifyOfflineOtp(
        email: normEmail,
        purpose: 'login_phone',
        code: cleanOtp,
        consume: true,
      );
      if (!otpRes.success) {
        _lastError = otpRes.message;
        return otpRes;
      }

      return await _loginOfflineWithPhone(
        phone: normPhone,
        email: normEmail,
        displayName: cleanName,
      );
    } finally {
      _setBusy(false);
    }
  }

  Future<AuthOperationResult> signInWithGoogle({
    String? fallbackEmail,
    String? fallbackDisplayName,
  }) async {
    _setBusy(true);
    try {
      GoogleSignInCredential? credential;
      if (fallbackEmail != null) {
        final normEmail = fallbackEmail.trim().toLowerCase();
        if (!isValidEmail(normEmail)) {
          return _fail('Địa chỉ email Google không hợp lệ.');
        }
        final cleanName = (fallbackDisplayName ?? '').trim().isNotEmpty
            ? fallbackDisplayName!.trim()
            : normEmail.split('@').first;
        credential = GoogleSignInCredential(
          idToken: 'dev_google:$normEmail:$cleanName',
          email: normEmail,
          displayName: cleanName,
        );
      } else {
        final delegateRes = await _googleSignIn.signIn();
        if (delegateRes.status == GoogleSignInStatus.cancelled) {
          return _fail(
            delegateRes.errorMessage ?? 'Đã hủy đăng nhập Google.',
          );
        }
        if (delegateRes.status == GoogleSignInStatus.unavailable) {
          final msg = delegateRes.errorMessage ??
              'Google Sign-In chưa được cấu hình trên thiết bị này.';
          _lastError = msg;
          return AuthOperationResult.failure(msg, googleUnavailable: true);
        }
        if (delegateRes.status != GoogleSignInStatus.success ||
            delegateRes.credential == null) {
          return _fail(
            delegateRes.errorMessage ?? 'Đăng nhập Google thất bại.',
          );
        }
        credential = delegateRes.credential!;
      }

      if (_apiClient.hasBackend) {
        final remote =
            await _apiClient.loginWithGoogle(idToken: credential.idToken);
        if (remote != null) {
          if (remote.success && remote.account != null) {
            await _applyAuthenticatedSession(remote.account!);
          } else {
            _lastError = remote.message;
          }
          return remote;
        }
        if (await _apiClient.checkHealth()) {
          return _fail('Máy chủ từ chối xác thực Google ID Token.');
        }
      }

      return await _loginOfflineWithGoogle(credential);
    } finally {
      _setBusy(false);
    }
  }

  Future<AuthOperationResult> changePassword({
    required String currentPassword,
    required String newPassword,
    required String otpCode,
  }) async {
    if (_currentAccount.isGuest) {
      return _fail('Vui lòng đăng nhập tài khoản để đổi mật khẩu.');
    }
    if (_currentAccount.email.trim().isEmpty) {
      return _fail('Tài khoản chưa liên kết email để xác thực OTP.');
    }
    if (_currentAccount.hasPassword && currentPassword.isEmpty) {
      return _fail('Vui lòng nhập mật khẩu hiện tại.');
    }
    if (!evaluatePasswordStrength(newPassword).isStrong) {
      return _fail(
        'Mật khẩu mới phải có ít nhất 8 ký tự, gồm chữ cái và chữ số.',
      );
    }
    final cleanOtp = otpCode.trim();
    if (cleanOtp.length != 6 || int.tryParse(cleanOtp) == null) {
      return _fail('Vui lòng nhập đúng mã OTP 6 chữ số.');
    }

    _setBusy(true);
    try {
      if (_apiClient.hasBackend && _currentAccount.token.isNotEmpty) {
        final remote = await _apiClient.changePassword(
          token: _currentAccount.token,
          currentPassword: currentPassword,
          newPassword: newPassword,
          otpCode: cleanOtp,
        );
        if (remote != null) {
          if (remote.success && remote.account != null) {
            await _applyAuthenticatedSession(remote.account!);
          } else {
            _lastError = remote.message;
          }
          return remote;
        }
        if (await _apiClient.checkHealth()) {
          return _fail(
            'Đổi mật khẩu thất bại. Kiểm tra lại mật khẩu hiện tại và mã OTP.',
          );
        }
      }

      return await _changeOfflinePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
        otpCode: cleanOtp,
      );
    } finally {
      _setBusy(false);
    }
  }

  Future<AuthOperationResult> resetPasswordWithOtp({
    required String email,
    required String otpCode,
    required String newPassword,
  }) async {
    final normEmail = email.trim().toLowerCase();
    final cleanOtp = otpCode.trim();
    if (!isValidEmail(normEmail)) {
      return _fail('Địa chỉ email không hợp lệ.');
    }
    if (!evaluatePasswordStrength(newPassword).isStrong) {
      return _fail(
        'Mật khẩu mới phải có ít nhất 8 ký tự, gồm chữ cái và chữ số.',
      );
    }
    if (cleanOtp.length != 6 || int.tryParse(cleanOtp) == null) {
      return _fail('Mã OTP phải gồm đúng 6 chữ số.');
    }

    _setBusy(true);
    try {
      if (_apiClient.hasBackend) {
        final remote = await _apiClient.resetPasswordWithOtp(
          email: normEmail,
          otpCode: cleanOtp,
          newPassword: newPassword,
        );
        if (remote != null) {
          if (remote.success && remote.account != null) {
            await _applyAuthenticatedSession(remote.account!);
          } else {
            _lastError = remote.message;
          }
          return remote;
        }
        if (await _apiClient.checkHealth()) {
          return _fail('Mã OTP không đúng hoặc đã hết hạn.');
        }
      }

      return await _resetOfflinePassword(
        email: normEmail,
        otpCode: cleanOtp,
        newPassword: newPassword,
      );
    } finally {
      _setBusy(false);
    }
  }

  Future<void> logout() async {
    _setBusy(true);
    try {
      final token = _currentAccount.token;
      final wasGoogle =
          _currentAccount.authProvider == AuthProviderType.google;
      if (_apiClient.hasBackend && token.isNotEmpty) {
        await _apiClient.logoutAccount(token: token);
      }
      if (wasGoogle) {
        await _googleSignIn.signOut();
      }
      final keptLocation = _currentAccount.locationName.isNotEmpty
          ? _currentAccount.locationName
          : 'Đà Lạt, Lâm Đồng';
      _currentAccount = AuthUserAccount.guest(locationName: keptLocation);
      _lastError = null;
      _lastOtpDispatch = null;
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(kSessionStorageKey);
      await _syncProfileToLibrary(
        displayName: 'Người làm vườn',
        locationName: keptLocation,
      );
    } finally {
      _setBusy(false);
    }
  }

  Future<void> continueAsGuest() async {
    _lastError = null;
    if (!_currentAccount.isGuest) {
      await logout();
      return;
    }
    _safeNotifyListeners();
  }

  // ---- Offline salted SHA-256 & OTP engine ----

  Future<OtpDispatchResult> _requestOfflineOtp({
    required String email,
    required String purpose,
  }) async {
    const validPurposes = {
      'register',
      'reset_password',
      'change_password',
      'login',
      'login_google',
      'login_phone',
    };
    if (!validPurposes.contains(purpose)) {
      return OtpDispatchResult.failure(
        'Mục đích OTP không hợp lệ.',
        email: email,
        purpose: purpose,
      );
    }

    final accounts = await _loadOfflineAccounts();
    final exists = accounts.containsKey(email);
    if (purpose == 'register' && exists) {
      return OtpDispatchResult.failure(
        'Email đã được đăng ký cục bộ.',
        email: email,
        purpose: purpose,
      );
    }
    if (purpose != 'register' &&
        purpose != 'login_google' &&
        purpose != 'login_phone' &&
        !exists) {
      return OtpDispatchResult.failure(
        'Không tìm thấy tài khoản với email này.',
        email: email,
        purpose: purpose,
      );
    }

    final otps = await _loadOfflineOtps();
    final otpKey = '$email::$purpose';
    final existing = otps[otpKey];
    final now = _nowUtc();
    if (existing is Map<String, dynamic> &&
        existing['used'] != true &&
        otpCooldownSeconds > 0) {
      final createdAt = DateTime.tryParse(
        (existing['createdAtIso'] as String?) ?? '',
      );
      if (createdAt != null) {
        final elapsed = now.difference(createdAt.toUtc()).inSeconds;
        if (elapsed < otpCooldownSeconds) {
          final retryAfter = otpCooldownSeconds - elapsed;
          return OtpDispatchResult.failure(
            'Vui lòng đợi $retryAfter giây trước khi gửi lại mã OTP.',
            email: email,
            purpose: purpose,
            retryAfterSeconds: retryAfter,
          );
        }
      }
    }

    final code = _secureRandom.nextInt(1000000).toString().padLeft(6, '0');
    final salt = _randomHex(16);
    final codeHash = _hashSaltedSecret('$email:$purpose:$code', salt);

    otps[otpKey] = {
      'salt': salt,
      'codeHash': codeHash,
      'createdAtIso': now.toIso8601String(),
      'expiresAtIso': now.add(defaultOtpTtl).toIso8601String(),
      'attempts': 0,
      'maxAttempts': defaultOtpMaxAttempts,
      'used': false,
    };
    await _saveOfflineOtps(otps);

    return OtpDispatchResult(
      sent: true,
      email: email,
      purpose: purpose,
      deliveryMode: 'offline_local',
      devOtpCode: code,
      expiresInSeconds: defaultOtpTtl.inSeconds,
      cooldownSeconds: otpCooldownSeconds,
      message: 'Đang ở chế độ ngoại tuyến — dùng mã OTP xem trước bên dưới.',
    );
  }

  Future<AuthOperationResult> _verifyOfflineOtp({
    required String email,
    required String purpose,
    required String code,
    required bool consume,
  }) async {
    final otps = await _loadOfflineOtps();
    final otpKey = '$email::$purpose';
    final entry = otps[otpKey];
    if (entry is! Map<String, dynamic> || entry['used'] == true) {
      return AuthOperationResult.failure(
        'Mã OTP không tồn tại hoặc đã được sử dụng. Vui lòng yêu cầu mã mới.',
      );
    }

    final attempts = (entry['attempts'] as num?)?.toInt() ?? 0;
    final maxAttempts =
        (entry['maxAttempts'] as num?)?.toInt() ?? defaultOtpMaxAttempts;
    if (attempts >= maxAttempts) {
      return AuthOperationResult.failure(
        'Bạn đã nhập sai mã OTP quá 5 lần. Vui lòng yêu cầu mã mới.',
        attemptsRemaining: 0,
      );
    }

    final expiresAt = DateTime.tryParse(
      (entry['expiresAtIso'] as String?) ?? '',
    );
    if (expiresAt == null || _nowUtc().isAfter(expiresAt.toUtc())) {
      return AuthOperationResult.failure(
        'Mã OTP đã hết hạn (quá 10 phút). Vui lòng yêu cầu mã mới.',
      );
    }

    final salt = (entry['salt'] as String?) ?? '';
    final expectedHash = (entry['codeHash'] as String?) ?? '';
    final isSixDigits = code.length == 6 && int.tryParse(code) != null;
    final actualHash = _hashSaltedSecret('$email:$purpose:$code', salt);

    if (!isSixDigits || !_constantTimeEquals(actualHash, expectedHash)) {
      final nextAttempts = attempts + 1;
      final remaining = max(0, maxAttempts - nextAttempts);
      entry['attempts'] = nextAttempts;
      otps[otpKey] = entry;
      await _saveOfflineOtps(otps);
      if (remaining == 0) {
        return AuthOperationResult.failure(
          'Mã OTP không đúng. Bạn đã nhập sai 5 lần — vui lòng yêu cầu mã mới.',
          attemptsRemaining: 0,
        );
      }
      return AuthOperationResult.failure(
        'Mã OTP không đúng (còn $remaining lần thử).',
        attemptsRemaining: remaining,
      );
    }

    if (consume) {
      entry['used'] = true;
      otps[otpKey] = entry;
      await _saveOfflineOtps(otps);
    }
    return AuthOperationResult.success(message: 'Đã xác thực mã OTP');
  }

  Future<AuthOperationResult> _registerOfflineWithOtp({
    required String email,
    required String password,
    required String displayName,
    required String locationName,
    required String otpCode,
  }) async {
    final accounts = await _loadOfflineAccounts();
    if (accounts.containsKey(email)) {
      return _fail('Email đã được đăng ký cục bộ.');
    }

    final otpResult = await _verifyOfflineOtp(
      email: email,
      purpose: 'register',
      code: otpCode,
      consume: true,
    );
    if (!otpResult.success) {
      _lastError = otpResult.message;
      return otpResult;
    }

    final salt = _randomHex(16);
    final passwordHash = _hashSaltedSecret(password, salt);
    final nowIso = _nowUtc().toIso8601String();
    final userId = 'local_${_randomHex(12)}';
    final token = 'tok_${_randomHex(24)}';

    accounts[email] = {
      'userId': userId,
      'email': email,
      'displayName': displayName,
      'locationName': locationName,
      'passwordSalt': salt,
      'passwordHash': passwordHash,
      'authProvider': 'local',
      'emailVerified': true,
      'avatarUrl': '',
      'role': 'farmer',
      'isVerifiedExpert': false,
      'createdAt': nowIso,
      'updatedAt': nowIso,
    };
    await _saveOfflineAccounts(accounts);

    final account = AuthUserAccount(
      userId: userId,
      email: email,
      displayName: displayName,
      locationName: locationName,
      authProvider: AuthProviderType.emailPassword,
      emailVerified: true,
      hasPassword: true,
      token: token,
    );
    await _applyAuthenticatedSession(account);
    return AuthOperationResult.success(
      message: 'Đăng ký tài khoản AgriLib thành công',
      account: account,
    );
  }

  Future<AuthOperationResult> _registerOfflineUsername({
    required String username,
    required String password,
    required String displayName,
    required String locationName,
  }) async {
    final accounts = await _loadOfflineAccounts();
    final key = 'user::$username';
    if (accounts.containsKey(key)) {
      return _fail('Tên tài khoản đã tồn tại.');
    }

    final salt = _randomHex(16);
    final passwordHash = _hashSaltedSecret(password, salt);
    final nowIso = _nowUtc().toIso8601String();
    final userId = 'user_${_randomHex(12)}';
    final token = 'tok_${_randomHex(24)}';

    accounts[key] = {
      'userId': userId,
      'email': '',
      'username': username,
      'phone': '',
      'displayName': displayName,
      'locationName': locationName,
      'passwordSalt': salt,
      'passwordHash': passwordHash,
      'authProvider': 'username',
      'emailVerified': false,
      'avatarUrl': '',
      'role': 'farmer',
      'isVerifiedExpert': false,
      'createdAt': nowIso,
      'updatedAt': nowIso,
    };
    await _saveOfflineAccounts(accounts);

    final account = AuthUserAccount(
      userId: userId,
      email: '',
      username: username,
      phone: '',
      displayName: displayName,
      locationName: locationName,
      authProvider: AuthProviderType.usernamePassword,
      emailVerified: false,
      hasPassword: true,
      token: token,
    );
    await _applyAuthenticatedSession(account);
    return AuthOperationResult.success(
      message: 'Tạo tài khoản AgriLib thành công',
      account: account,
    );
  }

  Future<AuthOperationResult> _loginOffline({
    required String identifier,
    required String password,
    String? otpCode,
  }) async {
    final accounts = await _loadOfflineAccounts();
    String? matchedKey;
    dynamic record = accounts[identifier];
    if (record is Map<String, dynamic>) {
      matchedKey = identifier;
    } else {
      final userKey = 'user::$identifier';
      record = accounts[userKey];
      if (record is Map<String, dynamic>) {
        matchedKey = userKey;
      }
    }
    if (record is! Map<String, dynamic> || matchedKey == null) {
      return _fail('Sai tên tài khoản/email hoặc mật khẩu.');
    }
    final salt = (record['passwordSalt'] as String?) ?? '';
    final storedHash = (record['passwordHash'] as String?) ?? '';
    if (salt.isEmpty || storedHash.isEmpty) {
      return _fail(
        'Tài khoản này đăng nhập bằng mạng xã hội hoặc chưa đặt mật khẩu.',
      );
    }
    final candidateHash = _hashSaltedSecret(password, salt);
    if (!_constantTimeEquals(candidateHash, storedHash)) {
      return _fail('Sai tên tài khoản/email hoặc mật khẩu.');
    }

    final recordEmail = ((record['email'] as String?) ?? '').trim().toLowerCase();
    final cleanOtp = otpCode?.trim() ?? '';
    if (cleanOtp.isNotEmpty) {
      if (recordEmail.isEmpty) {
        return _fail('Tài khoản chưa liên kết email để xác thực OTP.');
      }
      final otpRes = await _verifyOfflineOtp(
        email: recordEmail,
        purpose: 'login',
        code: cleanOtp,
        consume: true,
      );
      if (!otpRes.success) {
        _lastError = otpRes.message;
        return otpRes;
      }
      record['emailVerified'] = true;
      accounts[matchedKey] = record;
      await _saveOfflineAccounts(accounts);
    }

    final account = AuthUserAccount(
      userId: (record['userId'] as String?) ?? 'local_${_randomHex(8)}',
      email: recordEmail,
      username: ((record['username'] as String?) ?? '').trim(),
      phone: ((record['phone'] as String?) ?? '').trim(),
      displayName: (record['displayName'] as String?) ?? 'Người làm vườn',
      locationName: (record['locationName'] as String?) ?? 'Đà Lạt, Lâm Đồng',
      authProvider:
          AuthProviderType.fromApi(record['authProvider'] as String?),
      emailVerified: record['emailVerified'] == true,
      avatarUrl: (record['avatarUrl'] as String?) ?? '',
      role: (record['role'] as String?) ?? 'farmer',
      isVerifiedExpert: record['isVerifiedExpert'] == true,
      hasPassword: storedHash.isNotEmpty,
      token: 'tok_${_randomHex(24)}',
    );
    await _applyAuthenticatedSession(account);
    return AuthOperationResult.success(
      message: 'Đăng nhập thành công',
      account: account,
    );
  }

  Future<AuthOperationResult> _loginOfflineWithFacebook({
    required String facebookId,
    required String displayName,
    required String email,
  }) async {
    final accounts = await _loadOfflineAccounts();
    final fbKey = 'fb::$facebookId';
    final existing = (accounts[fbKey] is Map<String, dynamic>)
        ? accounts[fbKey]
        : (email.isNotEmpty ? accounts[email] : null);
    final nowIso = _nowUtc().toIso8601String();

    late final Map<String, dynamic> record;
    if (existing is Map<String, dynamic>) {
      record = Map<String, dynamic>.from(existing);
      record['facebookId'] = facebookId;
      record['authProvider'] = 'facebook';
      if (email.isNotEmpty && ((record['email'] as String?) ?? '').isEmpty) {
        record['email'] = email;
      }
      if (((record['displayName'] as String?) ?? '').trim().isEmpty) {
        record['displayName'] = displayName;
      }
      record['updatedAt'] = nowIso;
    } else {
      record = {
        'userId': 'fb_${_randomHex(12)}',
        'email': email,
        'username': '',
        'phone': '',
        'facebookId': facebookId,
        'displayName': displayName,
        'locationName': 'Đà Lạt, Lâm Đồng',
        'passwordSalt': '',
        'passwordHash': '',
        'authProvider': 'facebook',
        'emailVerified': false,
        'avatarUrl': '',
        'role': 'farmer',
        'isVerifiedExpert': false,
        'createdAt': nowIso,
        'updatedAt': nowIso,
      };
    }
    accounts[fbKey] = record;
    await _saveOfflineAccounts(accounts);

    final account = AuthUserAccount(
      userId: record['userId'] as String,
      email: ((record['email'] as String?) ?? '').trim(),
      username: ((record['username'] as String?) ?? '').trim(),
      phone: ((record['phone'] as String?) ?? '').trim(),
      displayName: (record['displayName'] as String?) ?? displayName,
      locationName: (record['locationName'] as String?) ?? 'Đà Lạt, Lâm Đồng',
      authProvider: AuthProviderType.facebook,
      emailVerified: record['emailVerified'] == true,
      avatarUrl: (record['avatarUrl'] as String?) ?? '',
      role: (record['role'] as String?) ?? 'farmer',
      isVerifiedExpert: record['isVerifiedExpert'] == true,
      hasPassword: ((record['passwordHash'] as String?) ?? '').trim().isNotEmpty,
      token: 'tok_${_randomHex(24)}',
    );
    await _applyAuthenticatedSession(account);
    return AuthOperationResult.success(
      message: 'Đăng nhập Facebook thành công',
      account: account,
    );
  }

  Future<AuthOperationResult> _loginOfflineWithPhone({
    required String phone,
    required String email,
    required String displayName,
  }) async {
    final accounts = await _loadOfflineAccounts();
    final phoneKey = 'phone::$phone';
    final existing = (accounts[phoneKey] is Map<String, dynamic>)
        ? accounts[phoneKey]
        : accounts[email];
    final nowIso = _nowUtc().toIso8601String();

    late final Map<String, dynamic> record;
    if (existing is Map<String, dynamic>) {
      record = Map<String, dynamic>.from(existing);
      record['phone'] = phone;
      record['email'] = email;
      record['authProvider'] = 'phone';
      record['emailVerified'] = true;
      if (((record['displayName'] as String?) ?? '').trim().isEmpty) {
        record['displayName'] = displayName;
      }
      record['updatedAt'] = nowIso;
    } else {
      record = {
        'userId': 'phone_${_randomHex(12)}',
        'email': email,
        'username': '',
        'phone': phone,
        'displayName': displayName,
        'locationName': 'Đà Lạt, Lâm Đồng',
        'passwordSalt': '',
        'passwordHash': '',
        'authProvider': 'phone',
        'emailVerified': true,
        'avatarUrl': '',
        'role': 'farmer',
        'isVerifiedExpert': false,
        'createdAt': nowIso,
        'updatedAt': nowIso,
      };
    }
    accounts[phoneKey] = record;
    await _saveOfflineAccounts(accounts);

    final account = AuthUserAccount(
      userId: record['userId'] as String,
      email: email,
      username: ((record['username'] as String?) ?? '').trim(),
      phone: phone,
      displayName: (record['displayName'] as String?) ?? displayName,
      locationName: (record['locationName'] as String?) ?? 'Đà Lạt, Lâm Đồng',
      authProvider: AuthProviderType.phone,
      emailVerified: true,
      avatarUrl: (record['avatarUrl'] as String?) ?? '',
      role: (record['role'] as String?) ?? 'farmer',
      isVerifiedExpert: record['isVerifiedExpert'] == true,
      hasPassword: ((record['passwordHash'] as String?) ?? '').trim().isNotEmpty,
      token: 'tok_${_randomHex(24)}',
    );
    await _applyAuthenticatedSession(account);
    return AuthOperationResult.success(
      message: 'Đăng nhập Số điện thoại thành công',
      account: account,
    );
  }

  Future<AuthOperationResult> _loginOfflineWithGoogle(
    GoogleSignInCredential credential,
  ) async {
    final normEmail = credential.email.trim().toLowerCase();
    if (!isValidEmail(normEmail)) {
      return _fail('Tài khoản Google không có email hợp lệ.');
    }
    final accounts = await _loadOfflineAccounts();
    final existing = accounts[normEmail];
    final nowIso = _nowUtc().toIso8601String();

    late final Map<String, dynamic> record;
    if (existing is Map<String, dynamic>) {
      record = Map<String, dynamic>.from(existing);
      record['authProvider'] = 'google';
      record['emailVerified'] = true;
      if (credential.avatarUrl.isNotEmpty) {
        record['avatarUrl'] = credential.avatarUrl;
      }
      if (((record['displayName'] as String?) ?? '').trim().isEmpty) {
        record['displayName'] = credential.displayName;
      }
      record['updatedAt'] = nowIso;
    } else {
      record = {
        'userId': 'google_${_randomHex(12)}',
        'email': normEmail,
        'displayName': credential.displayName,
        'locationName': 'Đà Lạt, Lâm Đồng',
        'passwordSalt': '',
        'passwordHash': '',
        'authProvider': 'google',
        'emailVerified': true,
        'avatarUrl': credential.avatarUrl,
        'role': 'farmer',
        'isVerifiedExpert': false,
        'createdAt': nowIso,
        'updatedAt': nowIso,
      };
    }
    accounts[normEmail] = record;
    await _saveOfflineAccounts(accounts);

    final hasPassword =
        ((record['passwordHash'] as String?) ?? '').trim().isNotEmpty;
    final account = AuthUserAccount(
      userId: record['userId'] as String,
      email: normEmail,
      displayName: (record['displayName'] as String?) ?? credential.displayName,
      locationName: (record['locationName'] as String?) ?? 'Đà Lạt, Lâm Đồng',
      authProvider: AuthProviderType.google,
      emailVerified: true,
      avatarUrl: (record['avatarUrl'] as String?) ?? '',
      role: (record['role'] as String?) ?? 'farmer',
      isVerifiedExpert: record['isVerifiedExpert'] == true,
      hasPassword: hasPassword,
      token: 'tok_${_randomHex(24)}',
    );
    await _applyAuthenticatedSession(account);
    return AuthOperationResult.success(
      message: 'Đăng nhập Google thành công',
      account: account,
    );
  }

  Future<AuthOperationResult> _changeOfflinePassword({
    required String currentPassword,
    required String newPassword,
    required String otpCode,
  }) async {
    final email = _currentAccount.email.trim().toLowerCase();
    final accounts = await _loadOfflineAccounts();
    final raw = accounts[email];
    final record = raw is Map<String, dynamic>
        ? Map<String, dynamic>.from(raw)
        : <String, dynamic>{
            'userId': _currentAccount.userId,
            'email': email,
            'displayName': _currentAccount.displayName,
            'locationName': _currentAccount.locationName,
            'passwordSalt': '',
            'passwordHash': '',
            'authProvider': _currentAccount.authProvider.apiValue,
            'emailVerified': _currentAccount.emailVerified,
            'avatarUrl': _currentAccount.avatarUrl,
            'role': _currentAccount.role,
            'isVerifiedExpert': _currentAccount.isVerifiedExpert,
            'createdAt': _nowUtc().toIso8601String(),
          };

    final oldSalt = (record['passwordSalt'] as String?) ?? '';
    final oldHash = (record['passwordHash'] as String?) ?? '';
    if (oldHash.isNotEmpty) {
      final candidate = _hashSaltedSecret(currentPassword, oldSalt);
      if (!_constantTimeEquals(candidate, oldHash)) {
        return _fail('Mật khẩu hiện tại không đúng.');
      }
    }

    final otpRes = await _verifyOfflineOtp(
      email: email,
      purpose: 'change_password',
      code: otpCode,
      consume: true,
    );
    if (!otpRes.success) {
      _lastError = otpRes.message;
      return otpRes;
    }

    final newSalt = _randomHex(16);
    record['passwordSalt'] = newSalt;
    record['passwordHash'] = _hashSaltedSecret(newPassword, newSalt);
    record['emailVerified'] = true;
    record['updatedAt'] = _nowUtc().toIso8601String();
    accounts[email] = record;
    await _saveOfflineAccounts(accounts);

    final updatedAccount = _currentAccount.copyWith(
      emailVerified: true,
      hasPassword: true,
      token: 'tok_${_randomHex(24)}',
    );
    await _applyAuthenticatedSession(updatedAccount);
    return AuthOperationResult.success(
      message: 'Đã đổi mật khẩu thành công',
      account: updatedAccount,
    );
  }

  Future<AuthOperationResult> _resetOfflinePassword({
    required String email,
    required String otpCode,
    required String newPassword,
  }) async {
    final accounts = await _loadOfflineAccounts();
    final raw = accounts[email];
    if (raw is! Map<String, dynamic>) {
      return _fail('Không tìm thấy tài khoản với email này.');
    }
    final record = Map<String, dynamic>.from(raw);

    final otpRes = await _verifyOfflineOtp(
      email: email,
      purpose: 'reset_password',
      code: otpCode,
      consume: true,
    );
    if (!otpRes.success) {
      _lastError = otpRes.message;
      return otpRes;
    }

    final newSalt = _randomHex(16);
    record['passwordSalt'] = newSalt;
    record['passwordHash'] = _hashSaltedSecret(newPassword, newSalt);
    record['emailVerified'] = true;
    record['updatedAt'] = _nowUtc().toIso8601String();
    accounts[email] = record;
    await _saveOfflineAccounts(accounts);

    final updatedAccount = AuthUserAccount(
      userId: (record['userId'] as String?) ?? 'local_${_randomHex(8)}',
      email: email,
      displayName: (record['displayName'] as String?) ?? 'Người làm vườn',
      locationName: (record['locationName'] as String?) ?? 'Đà Lạt, Lâm Đồng',
      authProvider:
          AuthProviderType.fromApi(record['authProvider'] as String?),
      emailVerified: true,
      avatarUrl: (record['avatarUrl'] as String?) ?? '',
      role: (record['role'] as String?) ?? 'farmer',
      isVerifiedExpert: record['isVerifiedExpert'] == true,
      hasPassword: true,
      token: 'tok_${_randomHex(24)}',
    );
    await _applyAuthenticatedSession(updatedAccount);
    return AuthOperationResult.success(
      message: 'Đã đặt lại mật khẩu thành công',
      account: updatedAccount,
    );
  }

  Future<void> _applyAuthenticatedSession(AuthUserAccount account) async {
    _currentAccount = account;
    _lastError = null;
    _lastOtpDispatch = null;
    await _persistSession(account);
    await _syncProfileToLibrary(
      displayName: account.displayName,
      locationName: account.locationName,
    );
    _safeNotifyListeners();
  }

  Future<void> _syncProfileToLibrary({
    required String displayName,
    required String locationName,
  }) async {
    final library = _library;
    if (library != null) {
      await library.updateUserProfile(
        displayName: displayName,
        locationName: locationName,
      );
    }
    final onProfileSynced = _onProfileSynced;
    if (onProfileSynced != null) {
      await onProfileSynced(displayName, locationName);
    }
  }

  Future<void> _persistSession(AuthUserAccount account) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kSessionStorageKey, jsonEncode(account.toJson()));
  }

  Future<Map<String, dynamic>> _loadOfflineAccounts() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(kOfflineAccountsKey);
    if (raw == null || raw.trim().isEmpty) return <String, dynamic>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {
      // ignore corrupted local cache
    }
    return <String, dynamic>{};
  }

  Future<void> _saveOfflineAccounts(Map<String, dynamic> accounts) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kOfflineAccountsKey, jsonEncode(accounts));
  }

  Future<Map<String, dynamic>> _loadOfflineOtps() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(kOfflineOtpsKey);
    if (raw == null || raw.trim().isEmpty) return <String, dynamic>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {
      // ignore corrupted local cache
    }
    return <String, dynamic>{};
  }

  Future<void> _saveOfflineOtps(Map<String, dynamic> otps) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kOfflineOtpsKey, jsonEncode(otps));
  }

  String _randomHex(int byteLength) {
    final bytes = List<int>.generate(
      byteLength,
      (_) => _secureRandom.nextInt(256),
    );
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  String _hashSaltedSecret(String secret, String salt) {
    var digest = sha256.convert(utf8.encode('agrilib_v1::$salt::$secret'));
    for (var i = 0; i < 64; i++) {
      digest = sha256.convert([...digest.bytes, ...utf8.encode(salt)]);
    }
    return digest.toString();
  }

  bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  AuthOperationResult _fail(String message) {
    _lastError = message;
    _safeNotifyListeners();
    return AuthOperationResult.failure(message);
  }

  void _setBusy(bool value) {
    _isBusy = value;
    _safeNotifyListeners();
  }

  void _safeNotifyListeners() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
