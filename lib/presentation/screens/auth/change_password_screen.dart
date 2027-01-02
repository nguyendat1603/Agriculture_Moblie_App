import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../data/models/auth_models.dart';
import '../../state/auth_controller.dart';
import '../../widgets/tactile_3d/tactile_3d.dart';

/// Màn hình Đổi mật khẩu AgriLib có xác thực OTP 6 chữ số qua Email.
class ChangePasswordScreen extends StatefulWidget {
  final AuthController authController;

  const ChangePasswordScreen({
    super.key,
    required this.authController,
  });

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  static const Color _pandanGreen = Color(0xFF2EA854);

  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _otpController = TextEditingController();

  bool _obscureCurrent = true;
  bool _obscureNew = true;
  String? _inlineError;
  OtpDispatchResult? _otpDispatch;
  int _cooldownSecondsLeft = 0;
  Timer? _cooldownTimer;

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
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

  Future<void> _requestChangePasswordOtp() async {
    final email = widget.authController.currentAccount.email;
    setState(() => _inlineError = null);
    final res = await widget.authController.requestEmailOtp(
      email: email,
      purpose: 'change_password',
    );
    if (!mounted) return;
    if (res.sent) {
      setState(() => _otpDispatch = res);
      _startCooldown(res.cooldownSeconds);
    } else {
      setState(() => _inlineError = res.message);
      if (res.retryAfterSeconds != null && res.retryAfterSeconds! > 0) {
        _startCooldown(res.retryAfterSeconds!);
      }
    }
  }

  Future<void> _submitChangePassword() async {
    setState(() => _inlineError = null);
    final newPassword = _newPasswordController.text;
    final confirmPassword = _confirmPasswordController.text;
    if (newPassword != confirmPassword) {
      setState(() => _inlineError = 'Xác nhận mật khẩu mới chưa khớp.');
      return;
    }

    final res = await widget.authController.changePassword(
      currentPassword: _currentPasswordController.text,
      newPassword: newPassword,
      otpCode: _otpController.text,
    );
    if (!mounted) return;
    if (res.success) {
      Navigator.of(context).pop(true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã cập nhật mật khẩu AgriLib và làm mới phiên đăng nhập.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      setState(() => _inlineError = res.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.authController,
      builder: (context, _) {
        final account = widget.authController.currentAccount;
        final busy = widget.authController.isBusy;
        final requiresCurrentPassword = account.hasPassword;
        final strength = AuthController.evaluatePasswordStrength(
          _newPasswordController.text,
        );
        final passwordsMatch = _newPasswordController.text.isNotEmpty &&
            _newPasswordController.text == _confirmPasswordController.text;

        return Scaffold(
          backgroundColor: PlantixTheme.background,
          appBar: AppBar(
            title: const Text('Đổi mật khẩu (OTP)'),
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: PlantixTheme.cardDecoration(
                    radius: PlantixTheme.radiusCard,
                    elevated: false,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: PlantixTheme.iconBadgeDecoration(
                          fill: PlantixTheme.primaryTint,
                          borderColor: PlantixTheme.primaryBorder,
                        ),
                        child: const Icon(
                          Icons.shield_outlined,
                          color: PlantixTheme.primary,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              account.email.isNotEmpty
                                  ? account.email
                                  : account.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: PlantixTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Cập nhật mật khẩu yêu cầu xác thực OTP 6 chữ số và tự động xoay vòng phiên bảo mật.',
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.35,
                                color: PlantixTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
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
                      if (!requiresCurrentPassword) ...[
                        Container(
                          key: const ValueKey<String>(
                            'change_pw_google_optional_badge',
                          ),
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: PlantixTheme.skyTint,
                            borderRadius: BorderRadius.circular(
                              PlantixTheme.radiusBadge,
                            ),
                            border: Border.all(color: const Color(0xFFBFDBFE)),
                          ),
                          child: const Row(
                            children: [
                              Icon(
                                Icons.info_outline_rounded,
                                size: 15,
                                color: PlantixTheme.skyBlue,
                              ),
                              SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  'Tài khoản Google chưa đặt mật khẩu cục bộ (tùy chọn để trống mật khẩu hiện tại).',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: PlantixTheme.skyBlue,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      TextField(
                        key: const ValueKey<String>('change_pw_current_input'),
                        controller: _currentPasswordController,
                        obscureText: _obscureCurrent,
                        onChanged: (_) => setState(() => _inlineError = null),
                        decoration: InputDecoration(
                          labelText: requiresCurrentPassword
                              ? 'Mật khẩu hiện tại'
                              : 'Mật khẩu hiện tại (tùy chọn)',
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          suffixIcon: IconButton(
                            onPressed: () {
                              setState(
                                () => _obscureCurrent = !_obscureCurrent,
                              );
                            },
                            icon: Icon(
                              _obscureCurrent
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        key: const ValueKey<String>('change_pw_new_input'),
                        controller: _newPasswordController,
                        obscureText: _obscureNew,
                        onChanged: (_) => setState(() => _inlineError = null),
                        decoration: InputDecoration(
                          labelText: 'Mật khẩu mới',
                          prefixIcon: const Icon(Icons.lock_reset_rounded),
                          suffixIcon: IconButton(
                            onPressed: () {
                              setState(() => _obscureNew = !_obscureNew);
                            },
                            icon: Icon(
                              _obscureNew
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        key: const ValueKey<String>('change_pw_confirm_input'),
                        controller: _confirmPasswordController,
                        obscureText: _obscureNew,
                        onChanged: (_) => setState(() => _inlineError = null),
                        decoration: InputDecoration(
                          labelText: 'Xác nhận mật khẩu mới',
                          prefixIcon: const Icon(Icons.check_circle_outline),
                          errorText: _confirmPasswordController.text.isNotEmpty &&
                                  !passwordsMatch
                              ? 'Mật khẩu xác nhận chưa khớp'
                              : null,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          key: const ValueKey<String>('change_pw_strength_bar'),
                          value: strength.progress,
                          minHeight: 6,
                          backgroundColor: PlantixTheme.surfaceMuted,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            _pandanGreen,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        children: [
                          _buildCheckItem('>= 8 ký tự', strength.hasMinLength),
                          _buildCheckItem('Có chữ cái', strength.hasLetter),
                          _buildCheckItem('Có chữ số', strength.hasDigit),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: PlantixTheme.surfaceSubtle,
                          borderRadius:
                              BorderRadius.circular(PlantixTheme.radiusCard),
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
                                    'Xác nhận OTP (bắt buộc)',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: PlantixTheme.textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton.icon(
                                  key: const ValueKey<String>(
                                    'change_pw_otp_request_btn',
                                  ),
                                  onPressed: (busy || _cooldownSecondsLeft > 0)
                                      ? null
                                      : _requestChangePasswordOtp,
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 7,
                                    ),
                                    minimumSize: const Size(0, 34),
                                  ),
                                  icon:
                                      const Icon(Icons.send_outlined, size: 15),
                                  label: Text(
                                    _cooldownSecondsLeft > 0
                                        ? 'Gửi lại (${_cooldownSecondsLeft}s)'
                                        : 'Gửi mã OTP',
                                    style: const TextStyle(fontSize: 12.5),
                                  ),
                                ),
                              ],
                            ),
                            if (_otpDispatch != null && _otpDispatch!.sent) ...[
                              const SizedBox(height: 8),
                              Container(
                                key: const ValueKey<String>(
                                  'change_pw_otp_preview_box',
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: PlantixTheme.sageBg,
                                  borderRadius: BorderRadius.circular(
                                    PlantixTheme.radiusControl,
                                  ),
                                  border: Border.all(
                                    color: PlantixTheme.primaryBorder,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _otpDispatch!.message,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: PlantixTheme.primaryDark,
                                      ),
                                    ),
                                    if (_otpDispatch!.hasPreviewCode)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Text(
                                          'Mã OTP xem trước: ${_otpDispatch!.devOtpCode}',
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
                              key: const ValueKey<String>('change_pw_otp_input'),
                              controller: _otpController,
                              keyboardType: TextInputType.number,
                              maxLength: 6,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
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
                      ),
                      if (_inlineError != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          key: const ValueKey<String>('change_pw_error_banner'),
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
                      const SizedBox(height: 16),
                      Tactile3DButton(
                        key: const ValueKey<String>('change_pw_submit_btn'),
                        label: 'Cập nhật mật khẩu',
                        icon: Icons.verified_user_outlined,
                        fullWidth: true,
                        isLoading: busy,
                        onPressed: busy ? null : _submitChangePassword,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCheckItem(String label, bool met) {
    final color = met ? _pandanGreen : PlantixTheme.textMuted;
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
