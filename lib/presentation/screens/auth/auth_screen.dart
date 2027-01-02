import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../data/models/auth_models.dart';
import '../../state/auth_controller.dart';
import '../../widgets/mam_xanh_logo.dart';
import '../../widgets/realistic_botanical_login_backdrop.dart';
import '../../widgets/tactile_3d/tactile_3d.dart';

/// Màn hình Đăng nhập / Tạo tài khoản AgriLib:
/// - Cổng khởi động (`isStartupGate: true`): Nền thực vật chuyển động + thẻ kính trắng sắc nét.
/// - Tab Đăng nhập: Tài khoản/Email + Mật khẩu, Facebook (trực tiếp không OTP),
///   Google (bắt buộc Email OTP 6 số), Số điện thoại (bắt buộc Email OTP 6 số).
/// - Tab Tạo tài khoản: Mặc định `Tài khoản chay` (không cần OTP), tùy chọn chuyển sang `Email (OTP)`.
class AuthScreen extends StatefulWidget {
  final AuthController authController;
  final int initialTabIndex;
  final bool allowGuestContinue;
  final bool isStartupGate;

  const AuthScreen({
    super.key,
    required this.authController,
    this.initialTabIndex = 0,
    this.allowGuestContinue = true,
    this.isStartupGate = false,
  });

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  static const Color _pandanGreen = Color(0xFF2EA854);
  static const Color _facebookBlue = Color(0xFF1877F2);

  late int _tabIndex;
  bool _registerEmailOtpMode = false;

  // Đăng nhập Tài khoản / Email
  final _loginIdentifierCtrl = TextEditingController();
  final _loginPasswordCtrl = TextEditingController();

  // Tạo tài khoản chay (không OTP)
  final _regUsernameCtrl = TextEditingController();
  final _regPlainDisplayNameCtrl = TextEditingController();
  final _regPlainPasswordCtrl = TextEditingController();
  final _regPlainConfirmCtrl = TextEditingController();

  // Tạo tài khoản Email + OTP
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _displayNameController = TextEditingController();
  final _locationController = TextEditingController(text: 'Đà Lạt, Lâm Đồng');
  final _otpController = TextEditingController();

  // Google + Email OTP state
  GoogleSignInCredential? _pendingGoogleCred;
  OtpDispatchResult? _googleOtpDispatch;
  final _googleOtpCtrl = TextEditingController();

  // Số điện thoại + Email OTP state
  bool _showPhonePanel = false;
  final _phoneCtrl = TextEditingController();
  final _phoneEmailCtrl = TextEditingController();
  final _phoneOtpCtrl = TextEditingController();
  OtpDispatchResult? _phoneOtpDispatch;

  bool _obscurePassword = true;
  bool _obscureRegPlainPassword = true;
  String? _inlineError;
  OtpDispatchResult? _registerOtpDispatch;
  int _cooldownSecondsLeft = 0;
  Timer? _cooldownTimer;

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.initialTabIndex.clamp(0, 1);
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _loginIdentifierCtrl.dispose();
    _loginPasswordCtrl.dispose();
    _regUsernameCtrl.dispose();
    _regPlainDisplayNameCtrl.dispose();
    _regPlainPasswordCtrl.dispose();
    _regPlainConfirmCtrl.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _displayNameController.dispose();
    _locationController.dispose();
    _otpController.dispose();
    _googleOtpCtrl.dispose();
    _phoneCtrl.dispose();
    _phoneEmailCtrl.dispose();
    _phoneOtpCtrl.dispose();
    super.dispose();
  }

  void _startCooldown(int seconds) {
    _cooldownTimer?.cancel();
    setState(() => _cooldownSecondsLeft = seconds.clamp(0, 300));
    if (_cooldownSecondsLeft <= 0) return;
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_cooldownSecondsLeft <= 1) {
        timer.cancel();
        setState(() => _cooldownSecondsLeft = 0);
      } else {
        setState(() => _cooldownSecondsLeft -= 1);
      }
    });
  }

  void _finishAuthSuccess(String message) {
    if (!mounted) return;
    if (widget.isStartupGate) {
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(true);
    }
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _submitIdentifierLogin() async {
    setState(() => _inlineError = null);
    final res = await widget.authController.loginWithIdentifier(
      identifier: _loginIdentifierCtrl.text,
      password: _loginPasswordCtrl.text,
    );
    if (!mounted) return;
    if (res.success) {
      _finishAuthSuccess(
        'Chào mừng ${res.account?.displayName ?? 'bạn'} quay lại AgriLib.',
      );
    } else {
      setState(() => _inlineError = res.message);
    }
  }

  Future<void> _submitPlainUsernameRegister() async {
    setState(() => _inlineError = null);
    final pw = _regPlainPasswordCtrl.text;
    final confirm = _regPlainConfirmCtrl.text;
    if (pw != confirm) {
      setState(() => _inlineError = 'Xác nhận mật khẩu chưa khớp.');
      return;
    }
    final res = await widget.authController.registerWithUsername(
      username: _regUsernameCtrl.text,
      password: pw,
      displayName: _regPlainDisplayNameCtrl.text,
    );
    if (!mounted) return;
    if (res.success) {
      _finishAuthSuccess('Đã tạo tài khoản AgriLib thành công.');
    } else {
      setState(() => _inlineError = res.message);
    }
  }

  Future<void> _requestRegisterOtp() async {
    setState(() => _inlineError = null);
    final res = await widget.authController.requestEmailOtp(
      email: _emailController.text,
      purpose: 'register',
    );
    if (!mounted) return;
    if (res.sent) {
      setState(() => _registerOtpDispatch = res);
      _startCooldown(res.cooldownSeconds);
    } else {
      setState(() => _inlineError = res.message);
      if (res.retryAfterSeconds != null && res.retryAfterSeconds! > 0) {
        _startCooldown(res.retryAfterSeconds!);
      }
    }
  }

  Future<void> _submitEmailOtpRegister() async {
    setState(() => _inlineError = null);
    final res = await widget.authController.registerWithEmailOtp(
      email: _emailController.text,
      password: _passwordController.text,
      displayName: _displayNameController.text,
      locationName: _locationController.text,
      otpCode: _otpController.text,
    );
    if (!mounted) return;
    if (res.success) {
      _finishAuthSuccess('Đã tạo và xác thực tài khoản AgriLib.');
    } else {
      setState(() => _inlineError = res.message);
    }
  }

  Future<void> _handleFacebookSignIn() async {
    setState(() => _inlineError = null);
    final typedName = _loginIdentifierCtrl.text.trim();
    final res = await widget.authController.signInWithFacebook(
      displayName: typedName.isNotEmpty && !typedName.contains('@')
          ? typedName
          : null,
      email: typedName.contains('@') ? typedName : null,
    );
    if (!mounted) return;
    if (res.success) {
      _finishAuthSuccess(
        'Đã đăng nhập Facebook: ${res.account?.displayName ?? ''}',
      );
    } else {
      setState(() => _inlineError = res.message);
    }
  }

  Future<void> _startGoogleEmailOtpFlow() async {
    setState(() {
      _inlineError = null;
      _showPhonePanel = false;
    });

    final prep = await widget.authController.prepareGoogleSignIn();
    if (!mounted) return;

    if (prep.status == GoogleSignInStatus.success && prep.credential != null) {
      await _dispatchGoogleEmailOtp(prep.credential!);
      return;
    }

    if (prep.status == GoogleSignInStatus.unavailable) {
      await _showGoogleIdentityFallbackDialog();
      return;
    }

    setState(() {
      _inlineError = prep.errorMessage ?? 'Không lấy được tài khoản Google.';
    });
  }

  Future<void> _dispatchGoogleEmailOtp(GoogleSignInCredential credential) async {
    final otpRes = await widget.authController.requestEmailOtp(
      email: credential.email,
      purpose: 'login_google',
    );
    if (!mounted) return;
    setState(() {
      _pendingGoogleCred = credential;
      _googleOtpCtrl.clear();
      if (otpRes.sent) {
        _googleOtpDispatch = otpRes;
      } else {
        _inlineError = otpRes.message;
      }
    });
    if (otpRes.sent) {
      _startCooldown(otpRes.cooldownSeconds);
    } else if (otpRes.retryAfterSeconds != null &&
        otpRes.retryAfterSeconds! > 0) {
      _startCooldown(otpRes.retryAfterSeconds!);
    }
  }

  Future<void> _showGoogleIdentityFallbackDialog() async {
    final initialEmail = _loginIdentifierCtrl.text.contains('@')
        ? _loginIdentifierCtrl.text.trim()
        : '';
    final cred = await showDialog<GoogleSignInCredential>(
      context: context,
      builder: (_) => _GoogleIdentityFallbackDialog(
        authController: widget.authController,
        initialEmail: initialEmail,
      ),
    );
    if (cred != null && mounted) {
      await _dispatchGoogleEmailOtp(cred);
    }
  }

  Future<void> _submitGoogleOtpVerify() async {
    final cred = _pendingGoogleCred;
    if (cred == null) return;
    setState(() => _inlineError = null);
    final res = await widget.authController.completeGoogleSignInWithOtp(
      credential: cred,
      otpCode: _googleOtpCtrl.text,
    );
    if (!mounted) return;
    if (res.success) {
      setState(() {
        _pendingGoogleCred = null;
        _googleOtpDispatch = null;
        _googleOtpCtrl.clear();
      });
      _finishAuthSuccess('Đã xác thực OTP & đăng nhập Google thành công.');
    } else {
      setState(() => _inlineError = res.message);
    }
  }

  Future<void> _requestPhoneEmailOtp() async {
    setState(() => _inlineError = null);
    final res = await widget.authController.requestPhoneEmailOtp(
      phone: _phoneCtrl.text,
      email: _phoneEmailCtrl.text,
    );
    if (!mounted) return;
    if (res.sent) {
      setState(() => _phoneOtpDispatch = res);
      _startCooldown(res.cooldownSeconds);
    } else {
      setState(() => _inlineError = res.message);
      if (res.retryAfterSeconds != null && res.retryAfterSeconds! > 0) {
        _startCooldown(res.retryAfterSeconds!);
      }
    }
  }

  Future<void> _submitPhoneOtpLogin() async {
    setState(() => _inlineError = null);
    final res = await widget.authController.signInWithPhoneOtp(
      phone: _phoneCtrl.text,
      email: _phoneEmailCtrl.text,
      otpCode: _phoneOtpCtrl.text,
    );
    if (!mounted) return;
    if (res.success) {
      setState(() {
        _showPhonePanel = false;
        _phoneOtpDispatch = null;
        _phoneOtpCtrl.clear();
      });
      _finishAuthSuccess('Đã xác thực OTP & đăng nhập số điện thoại.');
    } else {
      setState(() => _inlineError = res.message);
    }
  }

  Future<void> _openOnlineServerDialog() async {
    await showDialog<void>(
      context: context,
      builder: (_) => _OnlineServerDialog(
        authController: widget.authController,
      ),
    );
  }

  Future<void> _openForgotPasswordSheet() async {
    final initial = _loginIdentifierCtrl.text.contains('@')
        ? _loginIdentifierCtrl.text.trim()
        : '';
    final completed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: PlantixTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(PlantixTheme.radiusSheet),
        ),
      ),
      builder: (_) => _ForgotPasswordSheet(
        authController: widget.authController,
        initialEmail: initial,
      ),
    );
    if (completed == true && mounted) {
      _finishAuthSuccess('Đã đặt lại mật khẩu và đăng nhập thành công.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.authController,
      builder: (context, _) {
        final busy = widget.authController.isBusy;
        final cardContent = _buildMainAuthCard(context, busy);

        if (widget.isStartupGate) {
          return Scaffold(
            backgroundColor: const Color(0xFF0D2E1C),
            body: RealisticBotanicalLoginBackdrop(
              child: SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: cardContent,
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        return Scaffold(
          backgroundColor: PlantixTheme.background,
          appBar: AppBar(
            title: const Text('Tài khoản AgriLib'),
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: cardContent,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMainAuthCard(BuildContext context, bool busy) {
    final isRegister = _tabIndex == 1;
    final onlineMode = widget.authController.isOnlineMode;
    final serverUp = widget.authController.isServerReachable;

    return Container(
      key: const ValueKey<String>('auth_frosted_card'),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(PlantixTheme.radiusSheet),
        border: Border.all(
          color: widget.isStartupGate
              ? Colors.white.withValues(alpha: 0.65)
              : PlantixTheme.border,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF092214).withValues(alpha: 0.28),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Top row: Brand + Online Mode status badge (wraps cleanly on ultra-narrow widths)
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(3.5),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius:
                          BorderRadius.circular(PlantixTheme.radiusControl),
                      border: Border.all(color: PlantixTheme.border),
                    ),
                    child: const MamXanhLogo(
                      size: 36,
                      borderRadius: PlantixTheme.radiusBadge,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'AgriLib',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.35,
                            color: PlantixTheme.primary,
                          ),
                        ),
                        Text(
                          'Cổng nông hộ thông minh',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: PlantixTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              InkWell(
                key: const ValueKey<String>('auth_online_mode_badge'),
                onTap: busy ? null : _openOnlineServerDialog,
                borderRadius: BorderRadius.circular(PlantixTheme.radiusBadge),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8.5,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: onlineMode
                        ? (serverUp
                            ? PlantixTheme.healthyTint
                            : PlantixTheme.primaryTint)
                        : PlantixTheme.surfaceSubtle,
                    borderRadius:
                        BorderRadius.circular(PlantixTheme.radiusBadge),
                    border: Border.all(
                      color: onlineMode
                          ? PlantixTheme.primaryBorder
                          : PlantixTheme.border,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: !onlineMode
                              ? PlantixTheme.textMuted
                              : (serverUp
                                  ? _pandanGreen
                                  : PlantixTheme.amber),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          onlineMode ? 'Chế độ Trực tuyến' : 'Cục bộ',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: onlineMode
                                ? PlantixTheme.primary
                                : PlantixTheme.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 3),
                      Icon(
                        Icons.tune_rounded,
                        size: 13,
                        color: onlineMode
                            ? PlantixTheme.primary
                            : PlantixTheme.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),
          _buildAuthModeSwitcher(),
          const SizedBox(height: 14),

          if (!isRegister)
            _buildLoginTabBody(busy)
          else
            _buildRegisterTabBody(busy),

          if (_inlineError != null) ...[
            const SizedBox(height: 12),
            Container(
              key: const ValueKey<String>('auth_error_banner'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: PlantixTheme.coralTint,
                borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
                border: Border.all(
                  color: PlantixTheme.coral.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    size: 17,
                    color: PlantixTheme.coral,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _inlineError!,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: PlantixTheme.coralText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (!widget.isStartupGate && widget.allowGuestContinue) ...[
            const SizedBox(height: 10),
            TextButton(
              key: const ValueKey<String>('auth_guest_continue_button'),
              onPressed: busy
                  ? null
                  : () async {
                      await widget.authController.continueAsGuest();
                      if (context.mounted && Navigator.of(context).canPop()) {
                        Navigator.of(context).pop(false);
                      }
                    },
              child: const Text(
                'Tiếp tục chế độ Khách',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: PlantixTheme.textSecondary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLoginTabBody(bool busy) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const ValueKey<String>('login_identifier_field'),
          controller: _loginIdentifierCtrl,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          decoration: const InputDecoration(
            labelText: 'Tài khoản / Email',
            hintText: 'VD: nongdan01 hoặc nhavuon@gmail.com',
            prefixIcon: Icon(Icons.person_outline_rounded),
          ),
          onChanged: (_) {
            if (_inlineError != null) setState(() => _inlineError = null);
          },
        ),
        const SizedBox(height: 10),
        TextField(
          key: const ValueKey<String>('login_password_field'),
          controller: _loginPasswordCtrl,
          obscureText: _obscurePassword,
          decoration: InputDecoration(
            labelText: 'Mật khẩu',
            prefixIcon: const Icon(Icons.lock_outline_rounded),
            suffixIcon: IconButton(
              tooltip: _obscurePassword ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
              onPressed: () {
                setState(() => _obscurePassword = !_obscurePassword);
              },
              icon: Icon(
                _obscurePassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
          ),
          onChanged: (_) {
            if (_inlineError != null) setState(() => _inlineError = null);
          },
        ),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            key: const ValueKey<String>('auth_forgot_password_button'),
            onPressed: busy ? null : _openForgotPasswordSheet,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              minimumSize: const Size(0, 32),
            ),
            child: const Text(
              'Quên mật khẩu (OTP)',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: PlantixTheme.primary,
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Tactile3DButton(
          key: const ValueKey<String>('login_submit_btn'),
          label: 'Đăng nhập AgriLib',
          icon: Icons.login_rounded,
          fullWidth: true,
          isLoading: busy,
          onPressed: busy ? null : _submitIdentifierLogin,
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            const Expanded(child: Divider()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                'ĐĂNG NHẬP NHANH',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: PlantixTheme.textMuted.withValues(alpha: 0.9),
                  letterSpacing: 0.7,
                ),
              ),
            ),
            const Expanded(child: Divider()),
          ],
        ),
        const SizedBox(height: 12),

        // 1. Facebook — blue #1877F2, instant login, NO OTP
        SizedBox(
          height: 46,
          child: FilledButton(
            key: const ValueKey<String>('login_facebook_btn'),
            onPressed: busy ? null : _handleFacebookSignIn,
            style: FilledButton.styleFrom(
              backgroundColor: _facebookBlue,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
              ),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _FacebookMonogramBadge(),
                SizedBox(width: 10),
                Flexible(
                  child: Text(
                    'Tiếp tục với Facebook',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 9),

        // 2. Google (OTP Email)
        SizedBox(
          height: 46,
          child: OutlinedButton(
            key: const ValueKey<String>('login_google_btn'),
            onPressed: busy ? null : _startGoogleEmailOtpFlow,
            style: OutlinedButton.styleFrom(
              backgroundColor: PlantixTheme.surface,
              foregroundColor: PlantixTheme.textPrimary,
              side: const BorderSide(color: PlantixTheme.inputBorder),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
              ),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _GoogleMonogramBadge(),
                SizedBox(width: 10),
                Flexible(
                  child: Text(
                    'Google (OTP Email)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: PlantixTheme.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        if (_pendingGoogleCred != null) ...[
          const SizedBox(height: 10),
          _buildGoogleEmailOtpBox(busy),
        ],

        const SizedBox(height: 9),

        // 3. Số điện thoại (OTP Email)
        SizedBox(
          height: 46,
          child: OutlinedButton.icon(
            key: const ValueKey<String>('login_phone_btn'),
            onPressed: busy
                ? null
                : () => setState(() {
                      _showPhonePanel = !_showPhonePanel;
                      _inlineError = null;
                    }),
            style: OutlinedButton.styleFrom(
              backgroundColor:
                  _showPhonePanel ? PlantixTheme.primaryTint : PlantixTheme.surface,
              foregroundColor: PlantixTheme.primary,
              side: BorderSide(
                color: _showPhonePanel
                    ? PlantixTheme.primary
                    : PlantixTheme.inputBorder,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
              ),
            ),
            icon: const Icon(Icons.phone_android_rounded, size: 18),
            label: const Text(
              'Số điện thoại (OTP Email)',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),

        if (_showPhonePanel) ...[
          const SizedBox(height: 10),
          _buildPhoneOtpPanel(busy),
        ],
      ],
    );
  }

  Widget _buildGoogleEmailOtpBox(bool busy) {
    final cred = _pendingGoogleCred!;
    final dispatch = _googleOtpDispatch;
    final cooldownActive = _cooldownSecondsLeft > 0;
    return Container(
      key: const ValueKey<String>('google_otp_box'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: PlantixTheme.surfaceSubtle,
        borderRadius: BorderRadius.circular(PlantixTheme.radiusCard),
        border: Border.all(color: PlantixTheme.primaryBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.mark_email_read_outlined,
                size: 17,
                color: PlantixTheme.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Xác thực Email OTP cho ${cred.email}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Đóng',
                visualDensity: VisualDensity.compact,
                onPressed: busy
                    ? null
                    : () => setState(() {
                          _pendingGoogleCred = null;
                          _googleOtpDispatch = null;
                          _googleOtpCtrl.clear();
                        }),
                icon: const Icon(Icons.close_rounded, size: 17),
              ),
            ],
          ),
          if (dispatch != null && dispatch.sent) ...[
            const SizedBox(height: 6),
            _OtpPreviewBanner(
              key: const ValueKey<String>('google_otp_preview_box'),
              dispatch: dispatch,
              autofillKey: const ValueKey<String>('google_otp_autofill_btn'),
              onAutofill: () {
                _googleOtpCtrl.text = dispatch.devOtpCode!;
                setState(() => _inlineError = null);
              },
            ),
          ],
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey<String>('google_otp_input'),
            controller: _googleOtpCtrl,
            keyboardType: TextInputType.number,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: PlantixTheme.tabularValueStyle(
              fontSize: 16,
              color: PlantixTheme.textPrimary,
            ),
            decoration: const InputDecoration(
              labelText: 'Mã Email OTP 6 chữ số',
              hintText: '000000',
              counterText: '',
              prefixIcon: Icon(Icons.pin_outlined),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: OutlinedButton(
                  key: const ValueKey<String>('google_otp_resend_btn'),
                  onPressed: (busy || cooldownActive)
                      ? null
                      : () => _dispatchGoogleEmailOtp(cred),
                  child: Text(
                    cooldownActive ? 'Gửi lại (${_cooldownSecondsLeft}s)' : 'Gửi lại',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: FilledButton(
                  key: const ValueKey<String>('google_otp_verify_btn'),
                  onPressed: busy ? null : _submitGoogleOtpVerify,
                  child: const Text('Xác thực & Đăng nhập'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPhoneOtpPanel(bool busy) {
    final dispatch = _phoneOtpDispatch;
    final cooldownActive = _cooldownSecondsLeft > 0;
    return Container(
      key: const ValueKey<String>('phone_otp_panel'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: PlantixTheme.surfaceSubtle,
        borderRadius: BorderRadius.circular(PlantixTheme.radiusCard),
        border: Border.all(color: PlantixTheme.primaryBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Đăng nhập Số điện thoại qua Email OTP',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: PlantixTheme.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey<String>('phone_number_field'),
            controller: _phoneCtrl,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Số điện thoại Việt Nam',
              hintText: '0912345678 hoặc +84912345678',
              prefixIcon: Icon(Icons.phone_outlined),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey<String>('phone_email_field'),
            controller: _phoneEmailCtrl,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Email nhận mã OTP',
              hintText: 'nhavuon@gmail.com',
              prefixIcon: Icon(Icons.mail_outline_rounded),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              key: const ValueKey<String>('phone_send_otp_btn'),
              onPressed: (busy || cooldownActive) ? null : _requestPhoneEmailOtp,
              icon: const Icon(Icons.send_outlined, size: 15),
              label: Text(
                cooldownActive
                    ? 'Gửi lại (${_cooldownSecondsLeft}s)'
                    : 'Gửi OTP Email',
                style: const TextStyle(fontSize: 12.5),
              ),
            ),
          ),
          if (dispatch != null && dispatch.sent) ...[
            const SizedBox(height: 8),
            _OtpPreviewBanner(
              key: const ValueKey<String>('phone_otp_preview_box'),
              dispatch: dispatch,
              autofillKey: const ValueKey<String>('phone_otp_autofill_btn'),
              onAutofill: () {
                _phoneOtpCtrl.text = dispatch.devOtpCode!;
                setState(() => _inlineError = null);
              },
            ),
          ],
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey<String>('phone_otp_input'),
            controller: _phoneOtpCtrl,
            keyboardType: TextInputType.number,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: PlantixTheme.tabularValueStyle(
              fontSize: 16,
              color: PlantixTheme.textPrimary,
            ),
            decoration: const InputDecoration(
              labelText: 'Mã OTP 6 chữ số',
              hintText: '000000',
              counterText: '',
              prefixIcon: Icon(Icons.pin_outlined),
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            key: const ValueKey<String>('phone_verify_btn'),
            onPressed: busy ? null : _submitPhoneOtpLogin,
            icon: const Icon(Icons.verified_outlined, size: 18),
            label: const Text('Xác thực & Đăng nhập SĐT'),
          ),
        ],
      ),
    );
  }

  Widget _buildRegisterTabBody(bool busy) {
    final passwordStrength =
        AuthController.evaluatePasswordStrength(_passwordController.text);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Chọn chế độ tạo tài khoản: mặc định Tài khoản chay (không OTP) + Email (OTP)
        Container(
          padding: const EdgeInsets.all(3.5),
          decoration: BoxDecoration(
            color: PlantixTheme.surfaceSubtle,
            borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
            border: Border.all(color: PlantixTheme.border),
          ),
          child: Row(
            children: [
              Expanded(
                child: _SegmentTabButton(
                  key: const ValueKey<String>('register_mode_username_btn'),
                  label: 'Tài khoản chay',
                  selected: !_registerEmailOtpMode,
                  onTap: () => setState(() {
                    _registerEmailOtpMode = false;
                    _inlineError = null;
                  }),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: _SegmentTabButton(
                  key: const ValueKey<String>('register_mode_email_otp_btn'),
                  label: 'Email (OTP)',
                  selected: _registerEmailOtpMode,
                  onTap: () => setState(() {
                    _registerEmailOtpMode = true;
                    _inlineError = null;
                  }),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        if (!_registerEmailOtpMode) ...[
          TextField(
            key: const ValueKey<String>('register_username_field'),
            controller: _regUsernameCtrl,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Tên tài khoản',
              hintText: 'VD: nhavuon_dalat (>= 3 ký tự)',
              prefixIcon: Icon(Icons.alternate_email_rounded),
            ),
            onChanged: (_) {
              if (_inlineError != null) setState(() => _inlineError = null);
            },
          ),
          const SizedBox(height: 10),
          TextField(
            key: const ValueKey<String>('register_display_name_field'),
            controller: _regPlainDisplayNameCtrl,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Tên hiển thị (tùy chọn)',
              hintText: 'VD: Nguyễn Văn Hùng',
              prefixIcon: Icon(Icons.person_outline_rounded),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const ValueKey<String>('register_password_field'),
            controller: _regPlainPasswordCtrl,
            obscureText: _obscureRegPlainPassword,
            decoration: InputDecoration(
              labelText: 'Mật khẩu (>= 6 ký tự)',
              prefixIcon: const Icon(Icons.lock_outline_rounded),
              suffixIcon: IconButton(
                onPressed: () {
                  setState(
                    () => _obscureRegPlainPassword = !_obscureRegPlainPassword,
                  );
                },
                icon: Icon(
                  _obscureRegPlainPassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
            onChanged: (_) {
              if (_inlineError != null) setState(() => _inlineError = null);
            },
          ),
          const SizedBox(height: 10),
          TextField(
            key: const ValueKey<String>('register_confirm_password_field'),
            controller: _regPlainConfirmCtrl,
            obscureText: _obscureRegPlainPassword,
            decoration: const InputDecoration(
              labelText: 'Xác nhận mật khẩu',
              prefixIcon: Icon(Icons.check_circle_outline_rounded),
            ),
            onChanged: (_) {
              if (_inlineError != null) setState(() => _inlineError = null);
            },
          ),
          const SizedBox(height: 12),
          Tactile3DButton(
            key: const ValueKey<String>('register_username_submit_btn'),
            label: 'Tạo tài khoản ngay',
            icon: Icons.person_add_alt_1_rounded,
            fullWidth: true,
            isLoading: busy,
            onPressed: busy ? null : _submitPlainUsernameRegister,
          ),
        ] else ...[
          TextField(
            key: const ValueKey<String>('auth_display_name_input'),
            controller: _displayNameController,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Họ và tên / Tên nhà vườn',
              hintText: 'VD: Nguyễn Văn Hùng',
              prefixIcon: Icon(Icons.person_outline_rounded),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const ValueKey<String>('auth_location_input'),
            controller: _locationController,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              labelText: 'Địa phương / Vùng trồng',
              hintText: 'VD: Đà Lạt, Lâm Đồng',
              prefixIcon: Icon(Icons.location_on_outlined),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const ValueKey<String>('auth_email_input'),
            controller: _emailController,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Email tài khoản',
              hintText: 'nhavuon@example.com',
              prefixIcon: Icon(Icons.mail_outline_rounded),
            ),
            onChanged: (_) {
              if (_inlineError != null) setState(() => _inlineError = null);
            },
          ),
          const SizedBox(height: 10),
          TextField(
            key: const ValueKey<String>('auth_password_input'),
            controller: _passwordController,
            obscureText: _obscurePassword,
            onChanged: (_) => setState(() {
              if (_inlineError != null) _inlineError = null;
            }),
            decoration: InputDecoration(
              labelText: 'Mật khẩu mới (>= 8 ký tự)',
              prefixIcon: const Icon(Icons.lock_outline_rounded),
              suffixIcon: IconButton(
                tooltip: _obscurePassword ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                onPressed: () {
                  setState(() => _obscurePassword = !_obscurePassword);
                },
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          _PasswordStrengthChecklist(
            strength: passwordStrength,
            accentColor: _pandanGreen,
          ),
          const SizedBox(height: 12),
          _buildOtpVerificationBox(busy),
          const SizedBox(height: 14),
          Tactile3DButton(
            key: const ValueKey<String>('auth_submit_register_button'),
            label: 'Đăng ký & Xác thực OTP',
            icon: Icons.verified_user_outlined,
            fullWidth: true,
            isLoading: busy,
            onPressed: busy ? null : _submitEmailOtpRegister,
          ),
        ],
      ],
    );
  }

  Widget _buildAuthModeSwitcher() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: PlantixTheme.surfaceSubtle,
        borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
        border: Border.all(color: PlantixTheme.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SegmentTabButton(
              key: const ValueKey<String>('auth_tab_login'),
              label: 'Đăng nhập',
              selected: _tabIndex == 0,
              onTap: () => setState(() {
                _tabIndex = 0;
                _inlineError = null;
              }),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _SegmentTabButton(
              key: const ValueKey<String>('auth_tab_register'),
              label: 'Tạo tài khoản',
              selected: _tabIndex == 1,
              onTap: () => setState(() {
                _tabIndex = 1;
                _inlineError = null;
              }),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOtpVerificationBox(bool busy) {
    final dispatch = _registerOtpDispatch;
    final cooldownActive = _cooldownSecondsLeft > 0;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: PlantixTheme.surfaceSubtle,
        borderRadius: BorderRadius.circular(PlantixTheme.radiusCard),
        border: Border.all(color: PlantixTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.mark_email_read_outlined,
                size: 17,
                color: PlantixTheme.primary,
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Xác thực Email OTP',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                key: const ValueKey<String>('auth_otp_request_button'),
                onPressed: (busy || cooldownActive) ? null : _requestRegisterOtp,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  minimumSize: const Size(0, 34),
                ),
                icon: const Icon(Icons.send_outlined, size: 15),
                label: Text(
                  cooldownActive
                      ? 'Gửi lại (${_cooldownSecondsLeft}s)'
                      : 'Gửi mã OTP',
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
            ],
          ),
          if (dispatch != null && dispatch.sent) ...[
            const SizedBox(height: 8),
            _OtpPreviewBanner(
              key: const ValueKey<String>('auth_otp_preview_box'),
              dispatch: dispatch,
              autofillKey: const ValueKey<String>('auth_otp_autofill_btn'),
              onAutofill: () {
                _otpController.text = dispatch.devOtpCode!;
                setState(() => _inlineError = null);
              },
            ),
          ],
          const SizedBox(height: 10),
          TextField(
            key: const ValueKey<String>('auth_otp_input'),
            controller: _otpController,
            keyboardType: TextInputType.number,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: PlantixTheme.tabularValueStyle(
              fontSize: 16,
              color: PlantixTheme.textPrimary,
            ),
            decoration: const InputDecoration(
              labelText: 'Mã OTP 6 chữ số',
              hintText: '000000',
              counterText: '',
              prefixIcon: Icon(Icons.pin_outlined),
            ),
          ),
        ],
      ),
    );
  }
}

class _OtpPreviewBanner extends StatelessWidget {
  final OtpDispatchResult dispatch;
  final Key autofillKey;
  final VoidCallback onAutofill;

  const _OtpPreviewBanner({
    super.key,
    required this.dispatch,
    required this.autofillKey,
    required this.onAutofill,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: PlantixTheme.sageBg,
        borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
        border: Border.all(color: PlantixTheme.primaryBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            dispatch.message,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: PlantixTheme.primaryDark,
            ),
          ),
          if (dispatch.hasPreviewCode) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Mã OTP xem trước: ${dispatch.devOtpCode}',
                    style: PlantixTheme.tabularValueStyle(
                      fontSize: 13.5,
                      color: PlantixTheme.primary,
                    ),
                  ),
                ),
                TextButton(
                  key: autofillKey,
                  onPressed: onAutofill,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 28),
                  ),
                  child: const Text(
                    'Điền mã',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ForgotPasswordSheet extends StatefulWidget {
  final AuthController authController;
  final String initialEmail;

  const _ForgotPasswordSheet({
    required this.authController,
    required this.initialEmail,
  });

  @override
  State<_ForgotPasswordSheet> createState() => _ForgotPasswordSheetState();
}

class _ForgotPasswordSheetState extends State<_ForgotPasswordSheet> {
  static const Color _pandanGreen = Color(0xFF2EA854);

  late final TextEditingController _emailCtrl;
  final _otpCtrl = TextEditingController();
  final _newPwCtrl = TextEditingController();
  final _confirmPwCtrl = TextEditingController();

  bool _obscure = true;
  String? _errorText;
  OtpDispatchResult? _dispatch;
  int _cooldown = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _emailCtrl = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _emailCtrl.dispose();
    _otpCtrl.dispose();
    _newPwCtrl.dispose();
    _confirmPwCtrl.dispose();
    super.dispose();
  }

  void _startCooldown(int seconds) {
    _timer?.cancel();
    setState(() => _cooldown = seconds.clamp(0, 300));
    if (_cooldown <= 0) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_cooldown <= 1) {
        t.cancel();
        setState(() => _cooldown = 0);
      } else {
        setState(() => _cooldown -= 1);
      }
    });
  }

  Future<void> _sendOtp() async {
    setState(() => _errorText = null);
    final res = await widget.authController.requestEmailOtp(
      email: _emailCtrl.text,
      purpose: 'reset_password',
    );
    if (!mounted) return;
    if (res.sent) {
      setState(() => _dispatch = res);
      _startCooldown(res.cooldownSeconds);
    } else {
      setState(() => _errorText = res.message);
      if (res.retryAfterSeconds != null && res.retryAfterSeconds! > 0) {
        _startCooldown(res.retryAfterSeconds!);
      }
    }
  }

  Future<void> _submitReset() async {
    setState(() => _errorText = null);
    if (_newPwCtrl.text != _confirmPwCtrl.text) {
      setState(() => _errorText = 'Xác nhận mật khẩu mới chưa khớp.');
      return;
    }
    final res = await widget.authController.resetPasswordWithOtp(
      email: _emailCtrl.text,
      otpCode: _otpCtrl.text,
      newPassword: _newPwCtrl.text,
    );
    if (!mounted) return;
    if (res.success) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => _errorText = res.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strength = AuthController.evaluatePasswordStrength(_newPwCtrl.text);
    return AnimatedBuilder(
      animation: widget.authController,
      builder: (context, _) {
        final busy = widget.authController.isBusy;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            14,
            20,
            MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: PlantixTheme.inputBorder,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Khôi phục mật khẩu bằng OTP',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Nhập email tài khoản đã đăng ký để nhận mã xác thực 6 chữ số.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: PlantixTheme.textMuted,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  key: const ValueKey<String>('forgot_pw_email_input'),
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email tài khoản',
                    prefixIcon: Icon(Icons.mail_outline_rounded),
                  ),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    key: const ValueKey<String>('forgot_pw_request_otp_btn'),
                    onPressed: (busy || _cooldown > 0) ? null : _sendOtp,
                    icon: const Icon(Icons.send_outlined, size: 15),
                    label: Text(
                      _cooldown > 0
                          ? 'Gửi lại OTP (${_cooldown}s)'
                          : 'Gửi mã OTP',
                    ),
                  ),
                ),
                if (_dispatch != null && _dispatch!.sent) ...[
                  const SizedBox(height: 8),
                  Container(
                    key: const ValueKey<String>('forgot_pw_otp_preview'),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: PlantixTheme.sageBg,
                      borderRadius:
                          BorderRadius.circular(PlantixTheme.radiusControl),
                      border: Border.all(color: PlantixTheme.primaryBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _dispatch!.message,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: PlantixTheme.primaryDark,
                          ),
                        ),
                        if (_dispatch!.hasPreviewCode)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              'Mã OTP xem trước: ${_dispatch!.devOtpCode}',
                              style: PlantixTheme.tabularValueStyle(
                                fontSize: 13.5,
                                color: PlantixTheme.primary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  key: const ValueKey<String>('forgot_pw_otp_input'),
                  controller: _otpCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Mã OTP 6 chữ số',
                    counterText: '',
                    prefixIcon: Icon(Icons.pin_outlined),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const ValueKey<String>('forgot_pw_new_pw_input'),
                  controller: _newPwCtrl,
                  obscureText: _obscure,
                  onChanged: (_) => setState(() => _errorText = null),
                  decoration: InputDecoration(
                    labelText: 'Mật khẩu mới',
                    prefixIcon: const Icon(Icons.lock_reset_rounded),
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _obscure = !_obscure),
                      icon: Icon(
                        _obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const ValueKey<String>('forgot_pw_confirm_pw_input'),
                  controller: _confirmPwCtrl,
                  obscureText: _obscure,
                  decoration: const InputDecoration(
                    labelText: 'Xác nhận mật khẩu mới',
                    prefixIcon: Icon(Icons.lock_outline_rounded),
                  ),
                ),
                const SizedBox(height: 10),
                _PasswordStrengthChecklist(
                  strength: strength,
                  accentColor: _pandanGreen,
                ),
                if (_errorText != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _errorText!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: PlantixTheme.coral,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Tactile3DButton(
                  key: const ValueKey<String>('forgot_pw_submit_btn'),
                  label: 'Đặt lại mật khẩu',
                  icon: Icons.check_rounded,
                  fullWidth: true,
                  isLoading: busy,
                  onPressed: busy ? null : _submitReset,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SegmentTabButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SegmentTabButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? PlantixTheme.primary : Colors.transparent,
      borderRadius: BorderRadius.circular(PlantixTheme.radiusBadge),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(PlantixTheme.radiusBadge),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: selected ? Colors.white : PlantixTheme.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _PasswordStrengthChecklist extends StatelessWidget {
  final PasswordStrengthResult strength;
  final Color accentColor;

  const _PasswordStrengthChecklist({
    required this.strength,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: strength.progress,
            minHeight: 5,
            backgroundColor: PlantixTheme.surfaceMuted,
            valueColor: AlwaysStoppedAnimation<Color>(accentColor),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            _ChecklistItem(
              label: '>= 8 ký tự',
              met: strength.hasMinLength,
              accentColor: accentColor,
            ),
            _ChecklistItem(
              label: 'Có chữ cái',
              met: strength.hasLetter,
              accentColor: accentColor,
            ),
            _ChecklistItem(
              label: 'Có chữ số',
              met: strength.hasDigit,
              accentColor: accentColor,
            ),
          ],
        ),
      ],
    );
  }
}

class _ChecklistItem extends StatelessWidget {
  final String label;
  final bool met;
  final Color accentColor;

  const _ChecklistItem({
    required this.label,
    required this.met,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final color = met ? accentColor : PlantixTheme.textMuted;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          met ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
          size: 14,
          color: color,
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: met ? FontWeight.w700 : FontWeight.w500,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _FacebookMonogramBadge extends StatelessWidget {
  const _FacebookMonogramBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(PlantixTheme.radiusBadge),
      ),
      child: const Text(
        'f',
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w900,
          color: Color(0xFF1877F2),
          height: 1.0,
        ),
      ),
    );
  }
}

class _GoogleMonogramBadge extends StatelessWidget {
  const _GoogleMonogramBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(PlantixTheme.radiusBadge),
        border: Border.all(color: PlantixTheme.border),
      ),
      child: const Text(
        'G',
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w900,
          color: Color(0xFF1A73E8),
          height: 1.0,
        ),
      ),
    );
  }
}

class _GoogleIdentityFallbackDialog extends StatefulWidget {
  final AuthController authController;
  final String initialEmail;

  const _GoogleIdentityFallbackDialog({
    required this.authController,
    required this.initialEmail,
  });

  @override
  State<_GoogleIdentityFallbackDialog> createState() =>
      _GoogleIdentityFallbackDialogState();
}

class _GoogleIdentityFallbackDialogState
    extends State<_GoogleIdentityFallbackDialog> {
  late final TextEditingController _emailCtrl;
  final _nameCtrl = TextEditingController();
  String? _dialogError;

  @override
  void initState() {
    super.initState();
    _emailCtrl = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: PlantixTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PlantixTheme.radiusCard),
        side: const BorderSide(color: PlantixTheme.border),
      ),
      title: const Text(
        'Google + Xác thực Email OTP',
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w800,
          color: PlantixTheme.textPrimary,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Nhập Gmail Google của bạn để nhận mã OTP 6 chữ số qua email xác thực đăng nhập:',
              style: TextStyle(
                fontSize: 12.5,
                color: PlantixTheme.textSecondary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey<String>('google_fallback_email_input'),
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email Google',
                hintText: 'nongdan@gmail.com',
                prefixIcon: Icon(Icons.mail_outline_rounded),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const ValueKey<String>('google_fallback_name_input'),
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Tên hiển thị (tùy chọn)',
                hintText: 'Nguyễn Văn A',
                prefixIcon: Icon(Icons.person_outline_rounded),
              ),
            ),
            if (_dialogError != null) ...[
              const SizedBox(height: 10),
              Text(
                _dialogError!,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: PlantixTheme.coral,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Hủy'),
        ),
        FilledButton(
          key: const ValueKey<String>('google_fallback_submit_btn'),
          onPressed: () async {
            final prep = await widget.authController.prepareGoogleSignIn(
              fallbackEmail: _emailCtrl.text,
              fallbackDisplayName: _nameCtrl.text,
            );
            if (!context.mounted) return;
            if (prep.status == GoogleSignInStatus.success &&
                prep.credential != null) {
              Navigator.of(context).pop(prep.credential);
            } else {
              setState(
                () => _dialogError =
                    prep.errorMessage ?? 'Email Google không hợp lệ.',
              );
            }
          },
          child: const Text('Gửi mã OTP'),
        ),
      ],
    );
  }
}

class _OnlineServerDialog extends StatefulWidget {
  final AuthController authController;

  const _OnlineServerDialog({required this.authController});

  @override
  State<_OnlineServerDialog> createState() => _OnlineServerDialogState();
}

class _OnlineServerDialogState extends State<_OnlineServerDialog> {
  late final TextEditingController _urlCtrl;
  late bool _onlineEnabled;
  bool _testing = false;
  String? _statusNote;
  bool? _testOk;

  @override
  void initState() {
    super.initState();
    _urlCtrl = TextEditingController(text: widget.authController.serverBaseUrl);
    _onlineEnabled = widget.authController.isOnlineMode;
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const ValueKey<String>('online_server_dialog'),
      backgroundColor: PlantixTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(PlantixTheme.radiusCard),
        side: const BorderSide(color: PlantixTheme.border),
      ),
      title: const Text(
        'Cài đặt máy chủ trực tuyến',
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w800,
          color: PlantixTheme.textPrimary,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Bật Chế độ Trực tuyến',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: const Text(
                'Ưu tiên máy chủ Python /api/v1, tự dự phòng cục bộ nếu mất mạng.',
                style: TextStyle(fontSize: 12),
              ),
              value: _onlineEnabled,
              onChanged: (val) async {
                setState(() {
                  _onlineEnabled = val;
                  _statusNote = null;
                });
                if (val) {
                  await widget.authController.enableOnlineMode();
                } else {
                  await widget.authController.disableOnlineMode();
                }
              },
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey<String>('online_server_url_input'),
              controller: _urlCtrl,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'URL máy chủ backend',
                hintText: 'http://127.0.0.1:8080',
                prefixIcon: Icon(Icons.dns_outlined),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                ActionChip(
                  label: const Text('Localhost :8080'),
                  onPressed: () => _urlCtrl.text = 'http://127.0.0.1:8080',
                ),
                ActionChip(
                  label: const Text('Android 10.0.2.2:8080'),
                  onPressed: () => _urlCtrl.text = 'http://10.0.2.2:8080',
                ),
              ],
            ),
            if (_statusNote != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: _testOk == true
                      ? PlantixTheme.healthyTint
                      : PlantixTheme.amberTint,
                  borderRadius:
                      BorderRadius.circular(PlantixTheme.radiusControl),
                  border: Border.all(
                    color: _testOk == true
                        ? PlantixTheme.primaryBorder
                        : const Color(0xFFF6D8A8),
                  ),
                ),
                child: Text(
                  _statusNote!,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _testOk == true
                        ? PlantixTheme.healthyText
                        : PlantixTheme.amberText,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Đóng'),
        ),
        FilledButton.icon(
          key: const ValueKey<String>('online_server_test_btn'),
          onPressed: _testing
              ? null
              : () async {
                  setState(() {
                    _testing = true;
                    _statusNote = null;
                  });
                  final ok = await widget.authController
                      .setOnlineServerUrl(_urlCtrl.text);
                  if (!mounted) return;
                  setState(() {
                    _testing = false;
                    _testOk = ok;
                    _statusNote = ok
                        ? 'Kết nối thành công tới máy chủ AgriLib!'
                        : 'Đã lưu URL. Hiện chưa kết nối được máy chủ (sẽ tự dự phòng cục bộ).';
                  });
                },
          icon: const Icon(Icons.wifi_tethering_rounded, size: 17),
          label: Text(_testing ? 'Đang thử...' : 'Lưu & Kiểm tra'),
        ),
      ],
    );
  }
}
