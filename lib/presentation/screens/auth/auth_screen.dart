import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../data/models/auth_models.dart';
import '../../state/auth_controller.dart';
import '../../widgets/mam_xanh_logo.dart';
import '../../widgets/tactile_3d/tactile_3d.dart';

/// Màn hình Đăng nhập / Đăng ký AgriLib chuẩn Precision AgriTech:
/// - Hỗ trợ Đăng nhập Email + Mật khẩu, Đăng ký kèm OTP 6 chữ số,
///   Quên mật khẩu qua OTP, Tiếp tục với Google, và Chế độ Khách.
class AuthScreen extends StatefulWidget {
  final AuthController authController;
  final int initialTabIndex;
  final bool allowGuestContinue;

  const AuthScreen({
    super.key,
    required this.authController,
    this.initialTabIndex = 0,
    this.allowGuestContinue = true,
  });

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  static const Color _pandanGreen = Color(0xFF2EA854);

  late int _tabIndex;

  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _displayNameController = TextEditingController();
  final _locationController = TextEditingController(text: 'Đà Lạt, Lâm Đồng');
  final _otpController = TextEditingController();

  bool _obscurePassword = true;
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
    _emailController.dispose();
    _passwordController.dispose();
    _displayNameController.dispose();
    _locationController.dispose();
    _otpController.dispose();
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

  Future<void> _requestRegisterOtp() async {
    setState(() => _inlineError = null);
    final res = await widget.authController.requestEmailOtp(
      email: _emailController.text,
      purpose: 'register',
    );
    if (!mounted) return;
    if (res.sent) {
      setState(() {
        _registerOtpDispatch = res;
      });
      _startCooldown(res.cooldownSeconds);
    } else {
      setState(() => _inlineError = res.message);
      if (res.retryAfterSeconds != null && res.retryAfterSeconds! > 0) {
        _startCooldown(res.retryAfterSeconds!);
      }
    }
  }

  Future<void> _submitLogin() async {
    setState(() => _inlineError = null);
    final res = await widget.authController.loginWithEmailPassword(
      email: _emailController.text,
      password: _passwordController.text,
    );
    if (!mounted) return;
    if (res.success) {
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Chào mừng ${res.account?.displayName ?? 'bạn'} quay lại AgriLib.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      setState(() => _inlineError = res.message);
    }
  }

  Future<void> _submitRegister() async {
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
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã tạo và xác thực tài khoản AgriLib.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      setState(() => _inlineError = res.message);
    }
  }

  Future<void> _handleGoogleSignIn() async {
    setState(() => _inlineError = null);
    final res = await widget.authController.signInWithGoogle();
    if (!mounted) return;
    if (res.success) {
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Đã đăng nhập Google: ${res.account?.email ?? ''}',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    if (res.googleUnavailable) {
      await _showGoogleFallbackDialog();
      return;
    }
    setState(() => _inlineError = res.message);
  }

  Future<void> _showGoogleFallbackDialog() async {
    final emailCtrl = TextEditingController(
      text: _emailController.text.trim(),
    );
    final nameCtrl = TextEditingController(
      text: _displayNameController.text.trim(),
    );
    String? dialogError;

    final signedIn = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: PlantixTheme.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(PlantixTheme.radiusCard),
                side: const BorderSide(color: PlantixTheme.border),
              ),
              title: const Text(
                'Google OAuth (Chế độ thử nghiệm)',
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
                      'Thiết bị này chưa cấu hình Google Play Services hoặc GOOGLE_CLIENT_ID. Nhập Gmail để kiểm thử luồng đăng nhập Google cục bộ / dev:',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: PlantixTheme.textSecondary,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const ValueKey<String>('google_fallback_email_input'),
                      controller: emailCtrl,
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
                      controller: nameCtrl,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Tên hiển thị',
                        hintText: 'Nguyễn Văn A',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                      ),
                    ),
                    if (dialogError != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        dialogError!,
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
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Hủy'),
                ),
                FilledButton(
                  key: const ValueKey<String>('google_fallback_submit_btn'),
                  onPressed: () async {
                    final res = await widget.authController.signInWithGoogle(
                      fallbackEmail: emailCtrl.text,
                      fallbackDisplayName: nameCtrl.text,
                    );
                    if (!ctx.mounted) return;
                    if (res.success) {
                      Navigator.of(ctx).pop(true);
                    } else {
                      setDialogState(() => dialogError = res.message);
                    }
                  },
                  child: const Text('Tiếp tục'),
                ),
              ],
            );
          },
        );
      },
    );

    emailCtrl.dispose();
    nameCtrl.dispose();
    if (signedIn == true && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _openForgotPasswordSheet() async {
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
        initialEmail: _emailController.text.trim(),
      ),
    );
    if (completed == true && mounted) {
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã đặt lại mật khẩu và đăng nhập thành công.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isRegister = _tabIndex == 1;
    final passwordStrength =
        AuthController.evaluatePasswordStrength(_passwordController.text);

    return AnimatedBuilder(
      animation: widget.authController,
      builder: (context, _) {
        final busy = widget.authController.isBusy;
        return Scaffold(
          backgroundColor: PlantixTheme.background,
          appBar: AppBar(
            title: const Text('Tài khoản AgriLib'),
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                _buildBrandHeader(),
                const SizedBox(height: 14),
                _buildAuthModeSwitcher(),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: PlantixTheme.cardDecoration(
                    radius: PlantixTheme.radiusCard,
                    elevated: false,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (isRegister) ...[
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
                        const SizedBox(height: 12),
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
                        const SizedBox(height: 12),
                      ],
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
                          if (_inlineError != null) {
                            setState(() => _inlineError = null);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        key: const ValueKey<String>('auth_password_input'),
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        onChanged: (_) => setState(() {
                          if (_inlineError != null) _inlineError = null;
                        }),
                        decoration: InputDecoration(
                          labelText: isRegister
                              ? 'Mật khẩu mới (>= 8 ký tự)'
                              : 'Mật khẩu',
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          suffixIcon: IconButton(
                            tooltip:
                                _obscurePassword ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                            onPressed: () {
                              setState(
                                () => _obscurePassword = !_obscurePassword,
                              );
                            },
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                      ),
                      if (isRegister) ...[
                        const SizedBox(height: 10),
                        _PasswordStrengthChecklist(
                          strength: passwordStrength,
                          accentColor: _pandanGreen,
                        ),
                        const SizedBox(height: 14),
                        _buildOtpVerificationBox(busy),
                      ] else ...[
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            key: const ValueKey<String>(
                              'auth_forgot_password_button',
                            ),
                            onPressed: busy ? null : _openForgotPasswordSheet,
                            child: const Text(
                              'Quên mật khẩu?',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: PlantixTheme.primary,
                              ),
                            ),
                          ),
                        ),
                      ],
                      if (_inlineError != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          key: const ValueKey<String>('auth_error_banner'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: PlantixTheme.coralTint,
                            borderRadius: BorderRadius.circular(
                              PlantixTheme.radiusControl,
                            ),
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
                      const SizedBox(height: 14),
                      Tactile3DButton(
                        key: ValueKey<String>(
                          isRegister
                              ? 'auth_submit_register_button'
                              : 'auth_submit_login_button',
                        ),
                        label: isRegister
                            ? 'Đăng ký & Xác thực OTP'
                            : 'Đăng nhập AgriLib',
                        icon: isRegister
                            ? Icons.verified_user_outlined
                            : Icons.login_rounded,
                        fullWidth: true,
                        isLoading: busy,
                        onPressed: busy
                            ? null
                            : (isRegister ? _submitRegister : _submitLogin),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    const Expanded(child: Divider()),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        'HOẶC',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: PlantixTheme.textMuted.withValues(alpha: 0.85),
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    const Expanded(child: Divider()),
                  ],
                ),
                const SizedBox(height: 14),
                OutlinedButton(
                  key: const ValueKey<String>('auth_google_button'),
                  onPressed: busy ? null : _handleGoogleSignIn,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: PlantixTheme.surface,
                    foregroundColor: PlantixTheme.textPrimary,
                    side: const BorderSide(color: PlantixTheme.inputBorder),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 13,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        PlantixTheme.radiusControl,
                      ),
                    ),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _GoogleMonogramBadge(),
                      SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          'Tiếp tục với Google',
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
                if (widget.allowGuestContinue) ...[
                  const SizedBox(height: 12),
                  TextButton(
                    key: const ValueKey<String>('auth_guest_continue_button'),
                    onPressed: busy
                        ? null
                        : () async {
                            await widget.authController.continueAsGuest();
                            if (context.mounted) {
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
          ),
        );
      },
    );
  }

  Widget _buildBrandHeader() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: PlantixTheme.cardDecoration(
        radius: PlantixTheme.radiusCard,
        elevated: false,
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
              border: Border.all(color: PlantixTheme.border),
            ),
            child: const MamXanhLogo(
              size: 44,
              borderRadius: PlantixTheme.radiusBadge,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AgriLib · Tài khoản nhà vườn',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.25,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'Bảo mật bằng OTP Email & Google OAuth, hoạt động cả trực tuyến và ngoại tuyến.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.35,
                    color: PlantixTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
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
              label: 'Đăng ký',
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
            Container(
              key: const ValueKey<String>('auth_otp_preview_box'),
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
                          key: const ValueKey<String>('auth_otp_autofill_btn'),
                          onPressed: () {
                            _otpController.text = dispatch.devOtpCode!;
                            setState(() => _inlineError = null);
                          },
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
          padding: const EdgeInsets.symmetric(vertical: 10),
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
