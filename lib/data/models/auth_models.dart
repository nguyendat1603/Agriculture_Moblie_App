/// Loại nhà cung cấp xác thực cho tài khoản AgriLib.
enum AuthProviderType {
  guest,
  emailPassword,
  google;

  String get apiValue {
    switch (this) {
      case AuthProviderType.guest:
        return 'guest';
      case AuthProviderType.emailPassword:
        return 'local';
      case AuthProviderType.google:
        return 'google';
    }
  }

  String get labelVi {
    switch (this) {
      case AuthProviderType.guest:
        return 'Chế độ Khách';
      case AuthProviderType.emailPassword:
        return 'Email & OTP';
      case AuthProviderType.google:
        return 'Google OAuth';
    }
  }

  static AuthProviderType fromApi(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    if (normalized == 'google') return AuthProviderType.google;
    if (normalized == 'local' ||
        normalized == 'email' ||
        normalized == 'emailpassword' ||
        normalized == 'email_password') {
      return AuthProviderType.emailPassword;
    }
    return AuthProviderType.guest;
  }
}

/// Thông tin phiên tài khoản người dùng AgriLib (Khách / Email+OTP / Google OAuth).
class AuthUserAccount {
  final String userId;
  final String email;
  final String displayName;
  final String locationName;
  final AuthProviderType authProvider;
  final bool emailVerified;
  final String avatarUrl;
  final String role;
  final bool isVerifiedExpert;
  final bool hasPassword;
  final String token;

  const AuthUserAccount({
    required this.userId,
    required this.email,
    required this.displayName,
    required this.locationName,
    required this.authProvider,
    required this.emailVerified,
    this.avatarUrl = '',
    this.role = 'farmer',
    this.isVerifiedExpert = false,
    this.hasPassword = false,
    this.token = '',
  });

  factory AuthUserAccount.guest({
    String displayName = 'Người làm vườn',
    String locationName = 'Đà Lạt, Lâm Đồng',
  }) {
    return AuthUserAccount(
      userId: 'guest',
      email: '',
      displayName: displayName,
      locationName: locationName,
      authProvider: AuthProviderType.guest,
      emailVerified: false,
      avatarUrl: '',
      role: 'farmer',
      isVerifiedExpert: false,
      hasPassword: false,
      token: '',
    );
  }

  bool get isGuest =>
      authProvider == AuthProviderType.guest ||
      userId.isEmpty ||
      userId == 'guest' ||
      email.trim().isEmpty;

  bool get isAuthenticated => !isGuest;

  AuthUserAccount copyWith({
    String? userId,
    String? email,
    String? displayName,
    String? locationName,
    AuthProviderType? authProvider,
    bool? emailVerified,
    String? avatarUrl,
    String? role,
    bool? isVerifiedExpert,
    bool? hasPassword,
    String? token,
  }) {
    return AuthUserAccount(
      userId: userId ?? this.userId,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      locationName: locationName ?? this.locationName,
      authProvider: authProvider ?? this.authProvider,
      emailVerified: emailVerified ?? this.emailVerified,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      role: role ?? this.role,
      isVerifiedExpert: isVerifiedExpert ?? this.isVerifiedExpert,
      hasPassword: hasPassword ?? this.hasPassword,
      token: token ?? this.token,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'userId': userId,
      'email': email,
      'displayName': displayName,
      'locationName': locationName,
      'authProvider': authProvider.apiValue,
      'emailVerified': emailVerified,
      'avatarUrl': avatarUrl,
      'role': role,
      'isVerifiedExpert': isVerifiedExpert,
      'hasPassword': hasPassword,
      'token': token,
    };
  }

  factory AuthUserAccount.fromJson(
    Map<String, dynamic> json, {
    String? fallbackToken,
  }) {
    final rawEmail = (json['email'] as String?)?.trim() ?? '';
    final rawProvider = json['authProvider'] as String?;
    var provider = AuthProviderType.fromApi(rawProvider);
    if (provider == AuthProviderType.guest && rawEmail.isNotEmpty) {
      provider = AuthProviderType.emailPassword;
    }
    final rawToken = (json['token'] as String?)?.trim() ?? '';
    return AuthUserAccount(
      userId: (json['userId'] as String?)?.trim() ??
          (json['id'] as String?)?.trim() ??
          'guest',
      email: rawEmail,
      displayName: (json['displayName'] as String?)?.trim().isNotEmpty == true
          ? (json['displayName'] as String).trim()
          : 'Người làm vườn',
      locationName:
          (json['locationName'] as String?)?.trim().isNotEmpty == true
              ? (json['locationName'] as String).trim()
              : 'Đà Lạt, Lâm Đồng',
      authProvider: provider,
      emailVerified: json['emailVerified'] == true,
      avatarUrl: (json['avatarUrl'] as String?)?.trim() ?? '',
      role: (json['role'] as String?)?.trim().isNotEmpty == true
          ? (json['role'] as String).trim()
          : 'farmer',
      isVerifiedExpert: json['isVerifiedExpert'] == true,
      hasPassword: json['hasPassword'] == true,
      token: rawToken.isNotEmpty ? rawToken : (fallbackToken ?? ''),
    );
  }
}

/// Kết quả gửi mã OTP 6 chữ số qua Email (SMTP hoặc chế độ xem trước cục bộ/dev).
class OtpDispatchResult {
  final bool sent;
  final String email;
  final String purpose;
  final String deliveryMode;
  final String? devOtpCode;
  final int expiresInSeconds;
  final int cooldownSeconds;
  final String message;
  final int? retryAfterSeconds;

  const OtpDispatchResult({
    required this.sent,
    required this.email,
    required this.purpose,
    required this.deliveryMode,
    this.devOtpCode,
    this.expiresInSeconds = 600,
    this.cooldownSeconds = 45,
    this.message = '',
    this.retryAfterSeconds,
  });

  bool get hasPreviewCode => devOtpCode != null && devOtpCode!.trim().isNotEmpty;

  factory OtpDispatchResult.failure(
    String message, {
    String email = '',
    String purpose = '',
    int? retryAfterSeconds,
  }) {
    return OtpDispatchResult(
      sent: false,
      email: email,
      purpose: purpose,
      deliveryMode: 'error',
      message: message,
      retryAfterSeconds: retryAfterSeconds,
    );
  }

  factory OtpDispatchResult.fromJson(Map<String, dynamic> json) {
    final rawError = (json['error'] as String?)?.trim();
    if (rawError != null && rawError.isNotEmpty) {
      return OtpDispatchResult.failure(
        rawError,
        email: (json['email'] as String?)?.trim() ?? '',
        purpose: (json['purpose'] as String?)?.trim() ?? '',
        retryAfterSeconds: (json['retryAfterSeconds'] as num?)?.toInt(),
      );
    }
    final devCode = (json['devOtpCode'] as String?)?.trim();
    final mode = (json['deliveryMode'] as String?)?.trim() ?? 'smtp';
    return OtpDispatchResult(
      sent: json['sent'] == true,
      email: (json['email'] as String?)?.trim() ?? '',
      purpose: (json['purpose'] as String?)?.trim() ?? '',
      deliveryMode: mode,
      devOtpCode: (devCode != null && devCode.isNotEmpty) ? devCode : null,
      expiresInSeconds: (json['expiresInSeconds'] as num?)?.toInt() ?? 600,
      cooldownSeconds: (json['cooldownSeconds'] as num?)?.toInt() ?? 45,
      message: mode == 'smtp'
          ? 'Đã gửi mã OTP 6 chữ số tới email của bạn.'
          : 'Đã tạo mã OTP 6 chữ số (chế độ xem trước).',
      retryAfterSeconds: (json['retryAfterSeconds'] as num?)?.toInt(),
    );
  }
}

/// Kết quả chuẩn hóa cho các thao tác xác thực (đăng ký, đăng nhập, đổi/đặt lại mật khẩu).
class AuthOperationResult {
  final bool success;
  final String message;
  final AuthUserAccount? account;
  final int? attemptsRemaining;
  final int? retryAfterSeconds;
  final bool googleUnavailable;

  const AuthOperationResult({
    required this.success,
    required this.message,
    this.account,
    this.attemptsRemaining,
    this.retryAfterSeconds,
    this.googleUnavailable = false,
  });

  factory AuthOperationResult.success({
    required String message,
    AuthUserAccount? account,
  }) {
    return AuthOperationResult(
      success: true,
      message: message,
      account: account,
    );
  }

  factory AuthOperationResult.failure(
    String message, {
    int? attemptsRemaining,
    int? retryAfterSeconds,
    bool googleUnavailable = false,
  }) {
    return AuthOperationResult(
      success: false,
      message: message,
      attemptsRemaining: attemptsRemaining,
      retryAfterSeconds: retryAfterSeconds,
      googleUnavailable: googleUnavailable,
    );
  }
}
