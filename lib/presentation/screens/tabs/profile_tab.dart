import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../data/models/agri_models.dart';
import '../../../data/models/auth_models.dart';
import '../../state/agri_library_controller.dart';
import '../../state/auth_controller.dart';
import '../../state/farm_nutrition_controller.dart';
import '../../state/farm_plot_controller.dart';
import '../../widgets/expandable_text.dart';
import '../../widgets/mam_xanh_logo.dart';
import '../../widgets/tactile_3d/tactile_3d.dart';
import '../auth/auth_screen.dart';
import '../auth/change_password_screen.dart';
import '../details/crop_detail_screen.dart';
import '../tools/adaptive_feeding_calendar_screen.dart';
import '../tools/dosage_sprayer_calculator_screen.dart';
import '../tools/farm_economics_calculator_screen.dart';
import '../tools/fertilizer_substitution_screen.dart';
import '../tools/nutrition_calculator_screen.dart';
import '../tools/season_journal_screen.dart';
import '../tools/symptom_checker_screen.dart';
import '../tools/tank_mix_checker_screen.dart';

/// Tab 5: Cá nhân — Hồ sơ nông hộ (Liquid Glass + thanh tiến trình ống nước),
/// Tài khoản AgriLib (OTP / Google OAuth), Dữ liệu đã lưu và Công cụ.
class ProfileTab extends StatefulWidget {
  final FarmNutritionController nutritionController;
  final AgriLibraryController library;
  final VoidCallback onOpenLibraryTab;
  final FarmPlotController? farmController;
  final AuthController? authController;

  const ProfileTab({
    super.key,
    required this.nutritionController,
    required this.library,
    required this.onOpenLibraryTab,
    this.farmController,
    this.authController,
  });

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  AuthController? _ownedAuthController;

  AuthController get _effectiveAuth =>
      widget.authController ?? _ownedAuthController!;

  @override
  void initState() {
    super.initState();
    if (widget.authController == null) {
      _ownedAuthController = AuthController(library: widget.library);
    }
  }

  @override
  void didUpdateWidget(covariant ProfileTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.authController != widget.authController) {
      if (widget.authController != null) {
        _ownedAuthController?.dispose();
        _ownedAuthController = null;
      } else {
        _ownedAuthController ??= AuthController(library: widget.library);
      }
    }
  }

  @override
  void dispose() {
    _ownedAuthController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        widget.library,
        widget.nutritionController,
        _effectiveAuth,
        if (widget.farmController != null) widget.farmController!,
      ]),
      builder: (context, _) {
        final online =
            widget.library.isBackendOnline || _effectiveAuth.isServerReachable;
        return Scaffold(
          backgroundColor: PlantixTheme.background,
          appBar: AppBar(
            title: const Text('Cá nhân'),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. Farmer Summary Liquid Glass Hero + Water-Tube Profile Progress
                _buildFarmerSummaryCard(context, online),

                const SizedBox(height: 14),

                // 1b. Tài khoản AgriLib (Crisp flat Container — keeps Clay3DCard == 2)
                _buildAccountCard(context),

                const Padding(
                  padding: EdgeInsets.fromLTRB(4, 20, 4, 8),
                  child: Text(
                    'ĐÃ LƯU',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      color: PlantixTheme.textMuted,
                    ),
                  ),
                ),

                // 2. Saved Data Clay3DCard group
                Clay3DCard(
                  borderRadius: PlantixTheme.radiusCard,
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      _TactileSettingsRow(
                        leading: _iconBadge(
                          icon: Icons.history_rounded,
                          iconColor: PlantixTheme.primary,
                          fill: PlantixTheme.primaryTint,
                          border: PlantixTheme.primaryBorder,
                        ),
                        title: 'Lịch sử chẩn đoán',
                        trailingBadge:
                            '${widget.library.diagnosisHistory.length}',
                        onTap: () => _showDiagnosisHistorySheet(context),
                      ),
                      const Divider(indent: 64, endIndent: 14),
                      _TactileSettingsRow(
                        leading: _iconBadge(
                          icon: Icons.science_outlined,
                          iconColor: PlantixTheme.emerald,
                          fill: PlantixTheme.emeraldTint,
                          border: PlantixTheme.emeraldBorder,
                        ),
                        title: 'Công thức pH & EC',
                        trailingBadge: '${widget.library.savedRecipes.length}',
                        onTap: () => _showSavedRecipesSheet(context),
                      ),
                      const Divider(indent: 64, endIndent: 14),
                      _TactileSettingsRow(
                        leading: _iconBadge(
                          icon: Icons.receipt_long_outlined,
                          iconColor: PlantixTheme.soilOlive,
                          fill: PlantixTheme.soilOliveTint,
                          border: const Color(0xFFDDE0C5),
                        ),
                        title: 'Tính toán gần đây',
                        trailingBadge:
                            '${widget.library.recentCalculations.length}/20',
                        onTap: () {
                          Navigator.of(context).push(
                            SmoothPageRoute<void>(
                              builder: (_) => FarmEconomicsCalculatorScreen(
                                library: widget.library,
                              ),
                            ),
                          );
                        },
                      ),
                      const Divider(indent: 64, endIndent: 14),
                      _TactileSettingsRow(
                        leading: _iconBadge(
                          icon: Icons.bookmark_outline_rounded,
                          iconColor: PlantixTheme.amber,
                          fill: PlantixTheme.amberTint,
                          border: const Color(0xFFF6D8A8),
                        ),
                        title: 'Bệnh đã đánh dấu',
                        trailingBadge:
                            '${widget.library.bookmarkedDiseaseIds.length}',
                        onTap: () => _showBookmarksSheet(context),
                      ),
                    ],
                  ),
                ),

                const Padding(
                  padding: EdgeInsets.fromLTRB(4, 20, 4, 8),
                  child: Text(
                    'CÔNG CỤ',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      color: PlantixTheme.textMuted,
                    ),
                  ),
                ),

                // 3. Tools Clay3DCard group
                Clay3DCard(
                  borderRadius: PlantixTheme.radiusCard,
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      _TactileSettingsRow(
                        key: const ValueKey<String>(
                          'profile_season_journal_row',
                        ),
                        leading: _iconBadge(
                          icon: Icons.menu_book_rounded,
                          iconColor: PlantixTheme.healthy,
                          fill: PlantixTheme.healthyTint,
                          border: PlantixTheme.primaryBorder,
                        ),
                        title: 'Nhật ký mùa vụ & Thu hoạch',
                        onTap: () => _openSeasonJournal(context),
                      ),
                      const Divider(indent: 64, endIndent: 14),
                      _TactileSettingsRow(
                        key: const ValueKey<String>(
                          'profile_fertilizer_sub_row',
                        ),
                        leading: _iconBadge(
                          icon: Icons.swap_horiz_rounded,
                          iconColor: PlantixTheme.canopyGreen,
                          fill: PlantixTheme.canopyTint,
                          border: PlantixTheme.canopyBorder,
                        ),
                        title: 'Quy đổi phân bón',
                        trailingText: 'NNLS 0đ',
                        onTap: () => _openFertilizerSubstitution(context),
                      ),
                      const Divider(indent: 64, endIndent: 14),
                      _TactileSettingsRow(
                        key: const ValueKey<String>('profile_tank_mix_row'),
                        leading: _iconBadge(
                          icon: Icons.science_rounded,
                          iconColor: PlantixTheme.mossGreen,
                          fill: PlantixTheme.mossTint,
                          border: PlantixTheme.sageBorder,
                        ),
                        title: 'Kiểm tra tương kỵ',
                        trailingText: 'Bồn A / B',
                        onTap: () => _openTankMixChecker(context),
                      ),
                      const Divider(indent: 64, endIndent: 14),
                      _TactileSettingsRow(
                        key: const ValueKey<String>(
                          'profile_feeding_calendar_row',
                        ),
                        leading: _iconBadge(
                          icon: Icons.event_repeat_rounded,
                          iconColor: PlantixTheme.pandanDeep,
                          fill: PlantixTheme.pandanTint,
                          border: PlantixTheme.pandanBorder,
                        ),
                        title: 'Lịch bón co giãn',
                        trailingText: '14 ngày',
                        onTap: () => _openAdaptiveFeedingCalendar(context),
                      ),
                      const Divider(indent: 64, endIndent: 14),
                      _TactileSettingsRow(
                        key: const ValueKey<String>('profile_json_backup_row'),
                        leading: _iconBadge(
                          icon: Icons.backup_outlined,
                          iconColor: PlantixTheme.skyBlue,
                          fill: PlantixTheme.skyTint,
                          border: const Color(0xFFBFDBFE),
                        ),
                        title: 'Sao lưu / Khôi phục JSON',
                        trailingText: 'Offline',
                        onTap: () => _openJsonBackupSheet(context),
                      ),
                      const Divider(indent: 64, endIndent: 14),
                      _TactileSettingsRow(
                        leading: const Clay3DIcon(
                          'economics_3d.png',
                          size: 38,
                          borderRadius: PlantixTheme.radiusControl,
                        ),
                        title: 'Kinh tế & lợi nhuận',
                        onTap: () {
                          Navigator.of(context).push(
                            SmoothPageRoute<void>(
                              builder: (_) => FarmEconomicsCalculatorScreen(
                                library: widget.library,
                              ),
                            ),
                          );
                        },
                      ),
                      const Divider(indent: 64, endIndent: 14),
                      _TactileSettingsRow(
                        leading: const Clay3DIcon(
                          'sprayer_3d.png',
                          size: 38,
                          borderRadius: PlantixTheme.radiusControl,
                        ),
                        title: 'Liều lượng & bình phun',
                        onTap: () {
                          Navigator.of(context).push(
                            SmoothPageRoute<void>(
                              builder: (_) => DosageSprayerCalculatorScreen(
                                library: widget.library,
                              ),
                            ),
                          );
                        },
                      ),
                      const Divider(indent: 64, endIndent: 14),
                      _TactileSettingsRow(
                        leading: const Clay3DIcon(
                          'fertilizer_npk_3d.png',
                          size: 38,
                          borderRadius: PlantixTheme.radiusControl,
                        ),
                        title: 'Phân bón NPK & pH/EC',
                        onTap: () {
                          Navigator.of(context).push(
                            SmoothPageRoute<void>(
                              builder: (_) => NutritionCalculatorScreen(
                                controller: widget.nutritionController,
                                library: widget.library,
                              ),
                            ),
                          );
                        },
                      ),
                      const Divider(indent: 64, endIndent: 14),
                      _TactileSettingsRow(
                        leading: const Clay3DIcon(
                          'leaf_scan_3d.png',
                          size: 38,
                          borderRadius: PlantixTheme.radiusControl,
                        ),
                        title: 'Chẩn đoán triệu chứng',
                        onTap: () {
                          Navigator.of(context).push(
                            SmoothPageRoute<void>(
                              builder: (_) =>
                                  SymptomCheckerScreen(library: widget.library),
                            ),
                          );
                        },
                      ),
                      const Divider(indent: 64, endIndent: 14),
                      _TactileSettingsRow(
                        leading: _iconBadge(
                          icon: Icons.info_outline_rounded,
                          iconColor: PlantixTheme.primary,
                          fill: PlantixTheme.primaryTint,
                          border: PlantixTheme.primaryBorder,
                        ),
                        title: 'Nguồn dữ liệu',
                        trailingText: 'FAO · EPPO · CABI',
                        onTap: () {
                          showAboutDialog(
                            context: context,
                            applicationName: 'AgriLib',
                            applicationVersion: '1.0.0',
                            applicationIcon: const MamXanhLogo(
                              size: 48,
                              borderRadius: PlantixTheme.radiusCard,
                            ),
                            children: const [
                              Text(
                                'Dữ liệu 25 cây trồng & 40 sâu bệnh từ FAO EcoCrop, EPPO, CABI PlantwisePlus và Open-Meteo.',
                              ),
                            ],
                          );
                        },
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

  Widget _buildAccountCard(BuildContext context) {
    final auth = _effectiveAuth;
    final account = auth.currentAccount;
    final isSignedIn = auth.isAuthenticated;

    final String verifiedLabel;
    final Color badgeFill;
    final Color badgeBorder;
    final Color badgeInk;
    switch (account.authProvider) {
      case AuthProviderType.google:
        verifiedLabel = 'Google OAuth';
        badgeFill = PlantixTheme.skyTint;
        badgeBorder = const Color(0xFFBFDBFE);
        badgeInk = PlantixTheme.skyBlue;
      case AuthProviderType.facebook:
        verifiedLabel = 'Facebook';
        badgeFill = const Color(0xFFE7F0FD);
        badgeBorder = const Color(0xFFBFD7FB);
        badgeInk = const Color(0xFF1877F2);
      case AuthProviderType.phone:
        verifiedLabel = 'SĐT · Email OTP';
        badgeFill = PlantixTheme.healthyTint;
        badgeBorder = PlantixTheme.primaryBorder;
        badgeInk = PlantixTheme.healthyText;
      case AuthProviderType.usernamePassword:
        verifiedLabel = 'Tài khoản chay';
        badgeFill = PlantixTheme.canopyTint;
        badgeBorder = PlantixTheme.canopyBorder;
        badgeInk = PlantixTheme.canopyGreen;
      case AuthProviderType.emailPassword:
        verifiedLabel =
            account.emailVerified ? 'Đã xác thực OTP' : 'Email & Mật khẩu';
        badgeFill = PlantixTheme.healthyTint;
        badgeBorder = PlantixTheme.primaryBorder;
        badgeInk = PlantixTheme.healthyText;
      case AuthProviderType.guest:
        verifiedLabel = 'Chế độ Khách';
        badgeFill = PlantixTheme.surfaceSubtle;
        badgeBorder = PlantixTheme.border;
        badgeInk = PlantixTheme.textSecondary;
    }

    final String accountSubtitle;
    if (!isSignedIn) {
      accountSubtitle = 'Chế độ Khách · Dữ liệu lưu cục bộ';
    } else if (account.authProvider == AuthProviderType.phone &&
        account.phone.isNotEmpty) {
      accountSubtitle = account.email.isNotEmpty
          ? '${account.phone} · ${account.email}'
          : account.phone;
    } else if (account.authProvider == AuthProviderType.usernamePassword &&
        account.username.isNotEmpty) {
      accountSubtitle = '@${account.username}';
    } else {
      accountSubtitle = account.primaryIdentifierLabel;
    }

    return Container(
      key: const ValueKey<String>('profile_account_card'),
      padding: const EdgeInsets.all(14),
      decoration: PlantixTheme.cardDecoration(
        radius: PlantixTheme.radiusCard,
        elevated: false,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _iconBadge(
                icon: isSignedIn
                    ? Icons.verified_user_outlined
                    : Icons.account_circle_outlined,
                iconColor: PlantixTheme.primary,
                fill: PlantixTheme.primaryTint,
                border: PlantixTheme.primaryBorder,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Flexible(
                          child: Text(
                            'Tài khoản AgriLib',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: PlantixTheme.textPrimary,
                            ),
                          ),
                        ),
                        if (isSignedIn) ...[
                          const SizedBox(width: 8),
                          Container(
                            key: const ValueKey<String>(
                              'profile_account_verified_badge',
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: badgeFill,
                              borderRadius: BorderRadius.circular(
                                PlantixTheme.radiusBadge,
                              ),
                              border: Border.all(color: badgeBorder),
                            ),
                            child: Text(
                              verifiedLabel,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: badgeInk,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    PressToExpandText(
                      accountSubtitle,
                      key: const ValueKey<String>('profile_account_subtitle'),
                      maxLines: 1,
                      expandOnTap: true,
                      sheetTitle: 'Thông tin tài khoản',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: PlantixTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Container(
                      key: const ValueKey<String>('profile_online_mode_pill'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: auth.isOnlineMode
                            ? PlantixTheme.pandanTint
                            : PlantixTheme.surfaceSubtle,
                        borderRadius: BorderRadius.circular(
                          PlantixTheme.radiusBadge,
                        ),
                        border: Border.all(
                          color: auth.isOnlineMode
                              ? PlantixTheme.pandanBorder
                              : PlantixTheme.border,
                        ),
                      ),
                      child: PressToExpandText(
                        auth.isOnlineMode
                            ? (auth.isServerReachable
                                ? 'Chế độ Trực tuyến · Đã kết nối'
                                : 'Chế độ Trực tuyến · ${auth.serverBaseUrl}')
                            : 'Chế độ Cục bộ',
                        maxLines: 1,
                        expandOnTap: true,
                        sheetTitle: 'Trạng thái kết nối máy chủ',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: auth.isOnlineMode
                              ? PlantixTheme.pandanInk
                              : PlantixTheme.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (!isSignedIn)
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: FilledButton.icon(
                    key: const ValueKey<String>('profile_open_auth_btn'),
                    onPressed: auth.isBusy
                        ? null
                        : () {
                            ScaffoldMessenger.of(context).clearSnackBars();
                            Navigator.of(context).push(
                              SmoothPageRoute<void>(
                                builder: (_) => AuthScreen(
                                  authController: auth,
                                ),
                              ),
                            );
                          },
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    icon: const Icon(Icons.login_rounded, size: 17),
                    label: const Text(
                      'Đăng nhập / Đăng ký',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: OutlinedButton(
                    key: const ValueKey<String>('profile_google_quick_btn'),
                    onPressed: auth.isBusy
                        ? null
                        : () => _handleGoogleQuickLogin(context),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'G',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF1A73E8),
                          ),
                        ),
                        SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Google',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: PlantixTheme.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: OutlinedButton.icon(
                    key: const ValueKey<String>(
                      'profile_change_password_btn',
                    ),
                    onPressed: auth.isBusy
                        ? null
                        : () {
                            ScaffoldMessenger.of(context).clearSnackBars();
                            if (account.email.trim().isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Tài khoản này chưa liên kết Email để nhận mã OTP đổi mật khẩu.',
                                  ),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                              return;
                            }
                            Navigator.of(context).push(
                              SmoothPageRoute<void>(
                                builder: (_) => ChangePasswordScreen(
                                  authController: auth,
                                ),
                              ),
                            );
                          },
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                    ),
                    icon: const Icon(Icons.password_rounded, size: 16),
                    label: const Text(
                      'Đổi mật khẩu (OTP)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: OutlinedButton.icon(
                    key: const ValueKey<String>('profile_logout_btn'),
                    onPressed: auth.isBusy
                        ? null
                        : () async {
                            await auth.logout();
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Đã đăng xuất tài khoản AgriLib.'),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: PlantixTheme.coral,
                      side: BorderSide(
                        color: PlantixTheme.coral.withValues(alpha: 0.35),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                    ),
                    icon: const Icon(Icons.logout_rounded, size: 16),
                    label: const Text(
                      'Đăng xuất',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Future<void> _handleGoogleQuickLogin(BuildContext context) async {
    final auth = _effectiveAuth;
    final res = await auth.signInWithGoogle();
    if (!context.mounted) return;
    if (res.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Đã đăng nhập Google: ${res.account?.email ?? ''}'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    if (res.googleUnavailable) {
      final emailCtrl = TextEditingController();
      final nameCtrl = TextEditingController();
      String? dialogError;
      final signedIn = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            backgroundColor: PlantixTheme.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(PlantixTheme.radiusCard),
              side: const BorderSide(color: PlantixTheme.border),
            ),
            title: const Text(
              'Google OAuth (Chế độ thử nghiệm)',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Thiết bị chưa cấu hình Google Play Services hoặc GOOGLE_CLIENT_ID. Nhập Gmail để kiểm thử đăng nhập Google:',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: PlantixTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email Google',
                      hintText: 'nongdan@gmail.com',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Tên hiển thị',
                      hintText: 'Nguyễn Văn A',
                    ),
                  ),
                  if (dialogError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      dialogError!,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: PlantixTheme.coral,
                        fontWeight: FontWeight.w600,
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
                onPressed: () async {
                  final fallbackRes = await auth.signInWithGoogle(
                    fallbackEmail: emailCtrl.text,
                    fallbackDisplayName: nameCtrl.text,
                  );
                  if (!ctx.mounted) return;
                  if (fallbackRes.success) {
                    Navigator.of(ctx).pop(true);
                  } else {
                    setDialogState(() => dialogError = fallbackRes.message);
                  }
                },
                child: const Text('Tiếp tục'),
              ),
            ],
          ),
        ),
      );
      emailCtrl.dispose();
      nameCtrl.dispose();
      if (signedIn == true && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Đã đăng nhập Google thành công.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res.message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Widget _buildFarmerSummaryCard(BuildContext context, bool online) {
    final hasTrackedCrops = widget.library.trackedCrops.isNotEmpty;
    final hasNutritionPlan = widget.nutritionController.beds.isNotEmpty &&
        widget.nutritionController.totalPlantCount > 0;
    final savedItemsCount = widget.library.bookmarkedDiseaseIds.length +
        widget.library.savedRecipes.length +
        widget.library.diagnosisHistory.length +
        widget.library.recentCalculations.length;
    final hasSavedKnowledge = savedItemsCount > 0;

    final completedMilestones = (hasTrackedCrops ? 1 : 0) +
        (hasNutritionPlan ? 1 : 0) +
        (hasSavedKnowledge ? 1 : 0) +
        (online ? 1 : 0);
    final profileProgress = (completedMilestones / 4.0).clamp(0.0, 1.0);
    final activeStep =
        completedMilestones <= 0 ? 0 : (completedMilestones - 1).clamp(0, 3);

    final opt = widget.nutritionController.result;
    final phBadge = opt.isNightShutdown
        ? 'Nghỉ đêm'
        : 'pH ${opt.singleBarycenter.ph.toStringAsFixed(1)}';

    return LiquidGlassSurface(
      key: const ValueKey<String>('profile_farmer_summary_glass'),
      tone: LiquidGlassTone.deep,
      elevated: true,
      enableBlur: false,
      animate: false,
      showWaves: false,
      borderRadius: PlantixTheme.radiusCard,
      padding: const EdgeInsets.all(16),
      waveIntensity: online ? 1.05 : 0.72,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Clay3DIcon(
                'farm_plot_3d.png',
                size: 52,
                borderRadius: PlantixTheme.radiusControl,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PressToExpandText(
                      'HỒ SƠ · ${widget.library.userLocationName}',
                      key: const ValueKey<String>('profile_location_name_text'),
                      maxLines: 1,
                      expandOnTap: true,
                      sheetTitle: 'Khu vực canh tác',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                        color: PlantixTheme.liquidFoam.withValues(alpha: 0.9),
                      ),
                    ),
                    const SizedBox(height: 2),
                    PressToExpandText(
                      widget.library.userDisplayName,
                      key: const ValueKey<String>('profile_display_name_text'),
                      maxLines: 1,
                      expandOnTap: true,
                      sheetTitle: 'Tên nông hộ',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _buildConnectionStatusBadge(online),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Material(
                color: Colors.white.withValues(alpha: 0.16),
                shape: const CircleBorder(),
                child: SizedBox(
                  width: 36,
                  height: 36,
                  child: IconButton(
                    key: const ValueKey<String>('profile_edit_button'),
                    padding: EdgeInsets.zero,
                    tooltip: 'Chỉnh sửa hồ sơ nông hộ',
                    icon: const Icon(
                      Icons.edit_outlined,
                      size: 18,
                      color: Colors.white,
                    ),
                    onPressed: () => _showEditProfileSheet(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _glassMetricChip(
                  icon: Icons.eco_rounded,
                  value: '${widget.library.trackedCrops.length}',
                  label: 'Loại cây',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _glassMetricChip(
                  icon: Icons.science_rounded,
                  value: '${widget.library.savedRecipes.length}',
                  label: 'Công thức',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _glassMetricChip(
                  icon: Icons.calculate_rounded,
                  value: '${widget.library.recentCalculations.length}',
                  label: 'Tính toán',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            key: const ValueKey<String>('profile_progress_section'),
            padding: const EdgeInsets.fromLTRB(11, 11, 11, 11),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.24),
                width: 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 5,
                    children: [
                      const Text(
                        'Tiến độ hồ sơ nhà vườn',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.15,
                          color: Colors.white,
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$completedMilestones/4 mốc',
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white.withValues(alpha: 0.88),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8.5,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(
                                PlantixTheme.radiusBadge,
                              ),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.34),
                                width: 1,
                              ),
                            ),
                            child: SmoothMetricText(
                              '${(profileProgress * 100).round()}%',
                              style: PlantixTheme.tabularValueStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 7),
                LiquidGlassProgressBar(
                  key: const ValueKey<String>('profile_water_tube_progress'),
                  progress: profileProgress,
                  height: 18,
                  onDarkSurface: true,
                  showPercentage: false,
                  labels: const ['Cây vườn', 'Phác đồ', 'Sổ tay', 'Đồng bộ'],
                  currentStep: activeStep,
                  waveIntensity: online ? 1.15 : 0.85,
                  semanticsLabel: 'Tiến độ hồ sơ nhà vườn',
                  onStepTap: (stepIndex) =>
                      _handleProgressMilestoneTap(context, stepIndex, online),
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1.5),
                      child: Icon(
                        Icons.water_drop_rounded,
                        size: 13,
                        color: PlantixTheme.liquidFoam.withValues(alpha: 0.92),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${widget.library.trackedCrops.length} cây theo dõi · ${widget.nutritionController.beds.length} luống ($phBadge) · ${widget.library.bookmarkedDiseaseIds.length} bệnh đã lưu',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          height: 1.32,
                          color: Colors.white.withValues(alpha: 0.90),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConnectionStatusBadge(bool online) {
    return LiquidGlassSurface.badge(
      key: const ValueKey<String>('profile_status_glass_badge'),
      tone: LiquidGlassTone.deep,
      borderRadius: PlantixTheme.radiusBadge,
      tintColor: online ? PlantixTheme.liquidEmerald : const Color(0xFF2C5A41),
      borderColor: online
          ? PlantixTheme.liquidFoam.withValues(alpha: 0.48)
          : Colors.white.withValues(alpha: 0.28),
      waveIntensity: online ? 0.90 : 0.45,
      enableBlur: false,
      animate: false,
      showWaves: false,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            online ? Icons.cloud_done_rounded : Icons.cloud_off_rounded,
            size: 13,
            color: online
                ? PlantixTheme.liquidFoam
                : Colors.white.withValues(alpha: 0.86),
          ),
          const SizedBox(width: 5),
          Text(
            online ? 'Trực tuyến' : 'Ngoại tuyến',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: online
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.92),
            ),
          ),
        ],
      ),
    );
  }

  Widget _glassMetricChip({
    required IconData icon,
    required String value,
    required String label,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.22),
          width: 1,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 13.5,
                color: PlantixTheme.liquidFoam.withValues(alpha: 0.92),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: SmoothMetricText(
                  value,
                  textAlign: TextAlign.center,
                  style: PlantixTheme.tabularValueStyle(
                    fontSize: 16.5,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.white.withValues(alpha: 0.88),
            ),
          ),
        ],
      ),
    );
  }

  void _handleProgressMilestoneTap(
    BuildContext context,
    int stepIndex,
    bool online,
  ) {
    switch (stepIndex) {
      case 0:
        widget.onOpenLibraryTab();
        break;
      case 1:
        Navigator.of(context).push(
          SmoothPageRoute<void>(
            builder: (_) => NutritionCalculatorScreen(
              controller: widget.nutritionController,
              library: widget.library,
            ),
          ),
        );
        break;
      case 2:
        if (widget.library.bookmarkedDiseaseIds.isEmpty &&
            widget.library.savedRecipes.isNotEmpty) {
          _showSavedRecipesSheet(context);
        } else {
          _showBookmarksSheet(context);
        }
        break;
      case 3:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              online
                  ? 'Hồ sơ đang đồng bộ trực tuyến với máy chủ AgriLib.'
                  : 'Đang dùng chế độ ngoại tuyến — dữ liệu lưu an toàn trên thiết bị.',
            ),
            duration: const Duration(seconds: 2),
          ),
        );
        break;
    }
  }

  Widget _iconBadge({
    required IconData icon,
    required Color iconColor,
    required Color fill,
    required Color border,
  }) {
    return Container(
      width: 38,
      height: 38,
      decoration: PlantixTheme.iconBadgeDecoration(
        fill: fill,
        borderColor: border,
        radius: PlantixTheme.radiusControl,
      ),
      child: Icon(icon, color: iconColor, size: 19),
    );
  }

  void _showDiagnosisHistorySheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) {
        final history = widget.library.diagnosisHistory;
        return SafeArea(
          top: false,
          child: ListView.builder(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
            itemCount: history.isEmpty ? 2 : history.length + 1,
            itemBuilder: (_, index) {
              if (index == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: PlantixTheme.inputBorder,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Lịch sử chẩn đoán',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                        color: PlantixTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                );
              }
              if (history.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'Chưa có lần chẩn đoán nào.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: PlantixTheme.textMuted),
                  ),
                );
              }
              final rec = history[index - 1];
              final top = rec.topPrediction;
              final dis = top != null
                  ? widget.library.findDiseaseById(top.diseaseId)
                  : null;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Clay3DCard(
                  borderRadius: PlantixTheme.radiusCard,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  onTap: dis != null
                      ? () {
                          Navigator.of(ctx).pop();
                          showDiseaseDetailSheet(
                            context,
                            disease: dis,
                            library: widget.library,
                          );
                        }
                      : null,
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: PlantixTheme.iconBadgeDecoration(
                          fill: dis?.tintColor ?? PlantixTheme.primaryTint,
                          borderColor: PlantixTheme.border,
                          radius: PlantixTheme.radiusControl,
                        ),
                        child: Icon(
                          dis?.icon ?? Icons.fact_check_outlined,
                          color: dis?.accentColor ?? PlantixTheme.primary,
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            PressToExpandText(
                              top?.nameVi ?? 'Chưa xác định',
                              maxLines: 1,
                              expandOnTap: true,
                              sheetTitle: 'Kết quả chẩn đoán',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                color: PlantixTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            PressToExpandText(
                              '${rec.cropName} · ${rec.affectedPart} · ${top?.confidence.toStringAsFixed(0) ?? 0}%',
                              maxLines: 1,
                              expandOnTap: true,
                              sheetTitle: 'Chi tiết chẩn đoán',
                              style: const TextStyle(
                                fontSize: 12,
                                color: PlantixTheme.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  void _showSavedRecipesSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) {
        return SafeArea(
          top: false,
          child: AnimatedBuilder(
            animation: widget.library,
            builder: (_, __) {
              final recipes = widget.library.savedRecipes;
              return ListView.builder(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
                itemCount: recipes.isEmpty ? 2 : recipes.length + 1,
                itemBuilder: (_, index) {
                  if (index == 0) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Center(
                          child: Container(
                            width: 36,
                            height: 4,
                            decoration: BoxDecoration(
                              color: PlantixTheme.inputBorder,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Công thức pH & EC đã lưu',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                            color: PlantixTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                    );
                  }
                  if (recipes.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 24),
                      child: Text(
                        'Chưa lưu công thức nào.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: PlantixTheme.textMuted),
                      ),
                    );
                  }
                  final r = recipes[index - 1];
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(13),
                    decoration: PlantixTheme.sageCardDecoration(
                      radius: PlantixTheme.radiusCard,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              PressToExpandText(
                                r.title,
                                maxLines: 1,
                                expandOnTap: true,
                                sheetTitle: 'Tên công thức pH & EC',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                  color: PlantixTheme.primaryDark,
                                ),
                              ),
                              const SizedBox(height: 3),
                              PressToExpandText(
                                '${r.totalPlants} cây · ${r.timeLabel} · pH ${r.ph.toStringAsFixed(2)} · EC ${r.ec.toStringAsFixed(2)}',
                                maxLines: 1,
                                expandOnTap: true,
                                sheetTitle: 'Thông số công thức',
                                style: PlantixTheme.tabularValueStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: PlantixTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Tactile3DIconButton(
                          tooltip: 'Xóa công thức',
                          size: 34,
                          iconSize: 18,
                          lipHeight: 2.5,
                          icon: Icons.delete_outline_rounded,
                          customIconColor: PlantixTheme.coral,
                          onPressed: () =>
                              widget.library.deleteNutritionRecipe(r.id),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        );
      },
    );
  }

  void _showBookmarksSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) {
        final saved = widget.library.diseases
            .where((d) => widget.library.isDiseaseBookmarked(d.id))
            .toList();
        return SafeArea(
          top: false,
          child: ListView.builder(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
            itemCount: saved.isEmpty ? 2 : saved.length + 1,
            itemBuilder: (_, index) {
              if (index == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: PlantixTheme.inputBorder,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Bệnh đã đánh dấu',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.2,
                        color: PlantixTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                );
              }
              if (saved.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'Chưa đánh dấu bệnh nào.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: PlantixTheme.textMuted),
                  ),
                );
              }
              final d = saved[index - 1];
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Clay3DCard(
                  borderRadius: PlantixTheme.radiusCard,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    showDiseaseDetailSheet(
                      context,
                      disease: d,
                      library: widget.library,
                    );
                  },
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: PlantixTheme.iconBadgeDecoration(
                          fill: d.tintColor,
                          borderColor: PlantixTheme.border,
                          radius: PlantixTheme.radiusControl,
                        ),
                        child: Icon(d.icon, color: d.accentColor, size: 19),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            PressToExpandText(
                              d.nameVi,
                              maxLines: 1,
                              sheetTitle: 'Tên bệnh cây',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                color: PlantixTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            PressToExpandText(
                              d.shortSymptom,
                              maxLines: 1,
                              sheetTitle: 'Triệu chứng tóm tắt',
                              style: const TextStyle(
                                fontSize: 12,
                                color: PlantixTheme.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: PlantixTheme.textMuted,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Future<void> _openTankMixChecker(
    BuildContext context, {
    List<String> initialItemIds = const [],
  }) async {
    await Navigator.of(context).push(
      SmoothPageRoute<void>(
        builder: (_) => TankMixCheckerScreen(
          library: widget.library,
          initialItemIds: initialItemIds,
        ),
      ),
    );
  }

  Future<void> _openFertilizerSubstitution(BuildContext context) async {
    await Navigator.of(context).push(
      SmoothPageRoute<void>(
        builder: (routeCtx) => FertilizerSubstitutionScreen(
          library: widget.library,
          farmController: widget.farmController,
          onOpenTankMix: (ids) =>
              _openTankMixChecker(routeCtx, initialItemIds: ids),
        ),
      ),
    );
  }

  Future<void> _openAdaptiveFeedingCalendar(BuildContext context) async {
    final existing = widget.farmController;
    if (existing != null) {
      await Navigator.of(context).push(
        SmoothPageRoute<void>(
          builder: (routeCtx) => AdaptiveFeedingCalendarScreen(
            farmController: existing,
            library: widget.library,
            onOpenSubstitution: () => _openFertilizerSubstitution(routeCtx),
          ),
        ),
      );
      return;
    }

    final tempCtrl = FarmPlotController(autoFetchWeather: false);
    for (var i = 0; i < 30 && !tempCtrl.isReady; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 15));
    }
    if (!context.mounted) {
      tempCtrl.dispose();
      return;
    }
    await Navigator.of(context).push(
      SmoothPageRoute<void>(
        builder: (routeCtx) => AdaptiveFeedingCalendarScreen(
          farmController: tempCtrl,
          library: widget.library,
          onOpenSubstitution: () => _openFertilizerSubstitution(routeCtx),
        ),
      ),
    );
    tempCtrl.dispose();
  }

  Future<void> _openSeasonJournal(BuildContext context) async {
    final existing = widget.farmController;
    if (existing != null) {
      await Navigator.of(context).push(
        SmoothPageRoute<void>(
          builder: (_) => SeasonJournalScreen(farmController: existing),
        ),
      );
      return;
    }

    final tempCtrl = FarmPlotController(autoFetchWeather: false);
    for (var i = 0; i < 30 && !tempCtrl.isReady; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 15));
    }
    if (!context.mounted) {
      tempCtrl.dispose();
      return;
    }
    await Navigator.of(context).push(
      SmoothPageRoute<void>(
        builder: (_) => SeasonJournalScreen(farmController: tempCtrl),
      ),
    );
    tempCtrl.dispose();
  }

  Future<void> _openJsonBackupSheet(BuildContext context) async {
    final existing = widget.farmController;
    if (existing != null) {
      await showJsonBackupRestoreSheet(
        context,
        farmController: existing,
      );
      return;
    }

    final tempCtrl = FarmPlotController(autoFetchWeather: false);
    for (var i = 0; i < 30 && !tempCtrl.isReady; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 15));
    }
    if (!context.mounted) {
      tempCtrl.dispose();
      return;
    }
    await showJsonBackupRestoreSheet(
      context,
      farmController: tempCtrl,
    );
    tempCtrl.dispose();
  }

  void _showEditProfileSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: PlantixTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(PlantixTheme.radiusSheet),
        ),
      ),
      builder: (_) => _EditProfileSheet(library: widget.library),
    );
  }
}

class _EditProfileSheet extends StatefulWidget {
  final AgriLibraryController library;

  const _EditProfileSheet({required this.library});

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _locationController;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _nameController =
        TextEditingController(text: widget.library.userDisplayName);
    _locationController =
        TextEditingController(text: widget.library.userLocationName);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    final location = _locationController.text.trim();
    if (name.isEmpty) {
      setState(() => _errorText = 'Vui lòng nhập tên nhà vườn');
      return;
    }
    await widget.library.updateUserProfile(
      displayName: name,
      locationName: location.isNotEmpty
          ? location
          : widget.library.userLocationName,
    );
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Đã cập nhật hồ sơ nông hộ'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
          crossAxisAlignment: CrossAxisAlignment.start,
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
            const SizedBox(height: 16),
            const Text(
              'Chỉnh sửa hồ sơ nông hộ',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.25,
                color: PlantixTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Tên và vùng trồng sẽ hiển thị khi bạn đăng câu hỏi hoặc bình luận trong Cộng đồng.',
              style: TextStyle(
                fontSize: 12.5,
                color: PlantixTheme.textMuted,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const ValueKey<String>('profile_name_input'),
              controller: _nameController,
              maxLength: 50,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: 'Tên hiển thị',
                hintText: 'VD: Nguyễn Văn Hùng',
                errorText: _errorText,
                prefixIcon: const Icon(Icons.person_outline_rounded),
                filled: true,
                fillColor: PlantixTheme.surfaceSubtle,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(
                    PlantixTheme.radiusControl,
                  ),
                  borderSide:
                      const BorderSide(color: PlantixTheme.inputBorder),
                ),
              ),
              onChanged: (_) {
                if (_errorText != null) {
                  setState(() => _errorText = null);
                }
              },
            ),
            const SizedBox(height: 10),
            TextField(
              key: const ValueKey<String>('profile_location_input'),
              controller: _locationController,
              maxLength: 60,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: 'Địa phương / Vùng trồng',
                hintText: 'VD: Đà Lạt, Lâm Đồng',
                prefixIcon: const Icon(Icons.location_on_outlined),
                filled: true,
                fillColor: PlantixTheme.surfaceSubtle,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(
                    PlantixTheme.radiusControl,
                  ),
                  borderSide:
                      const BorderSide(color: PlantixTheme.inputBorder),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: WeatherCity.presets.map((city) {
                final selected =
                    _locationController.text.trim() == city.name;
                return Tactile3DPillChip(
                  label: city.name,
                  selected: selected,
                  compact: true,
                  onTap: () {
                    setState(() {
                      _locationController.text = city.name;
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
            Tactile3DButton(
              key: const ValueKey<String>('profile_save_button'),
              label: 'Lưu hồ sơ',
              icon: Icons.check_rounded,
              fullWidth: true,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}

class _TactileSettingsRow extends StatefulWidget {
  final Widget leading;
  final String title;
  final String? trailingBadge;
  final String? trailingText;
  final VoidCallback onTap;

  const _TactileSettingsRow({
    super.key,
    required this.leading,
    required this.title,
    this.trailingBadge,
    this.trailingText,
    required this.onTap,
  });

  @override
  State<_TactileSettingsRow> createState() => _TactileSettingsRowState();
}

class _TactileSettingsRowState extends State<_TactileSettingsRow> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) {
          HapticFeedback.selectionClick();
          setState(() => _pressed = true);
        },
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: PlantixTheme.pressDuration,
          curve: PlantixTheme.smoothCurve,
          color: _pressed
              ? PlantixTheme.surfaceSubtle.withValues(alpha: 0.75)
              : Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: AnimatedScale(
            scale: _pressed ? 0.985 : 1.0,
            duration: PlantixTheme.pressDuration,
            curve: PlantixTheme.smoothCurve,
            child: Row(
              children: [
                widget.leading,
                const SizedBox(width: 12),
                Expanded(
                  child: PressToExpandText(
                    widget.title,
                    maxLines: 1,
                    sheetTitle: 'Mục cài đặt & công cụ',
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      color: PlantixTheme.textPrimary,
                    ),
                  ),
                ),
                if (widget.trailingBadge != null) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3.5,
                    ),
                    decoration: BoxDecoration(
                      color: PlantixTheme.surfaceSubtle,
                      borderRadius: BorderRadius.circular(
                        PlantixTheme.radiusBadge,
                      ),
                      border: Border.all(color: PlantixTheme.border),
                    ),
                    child: SmoothMetricText(
                      widget.trailingBadge!,
                      style: PlantixTheme.tabularValueStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: PlantixTheme.textSecondary,
                      ),
                    ),
                  ),
                ] else if (widget.trailingText != null) ...[
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 112),
                    child: PressToExpandText(
                      widget.trailingText!,
                      maxLines: 1,
                      sheetTitle: 'Thông tin tóm tắt',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: PlantixTheme.textMuted,
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 4),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 19,
                  color: PlantixTheme.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
