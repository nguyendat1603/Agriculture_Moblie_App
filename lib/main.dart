import 'dart:async';

import 'package:flutter/material.dart';

import 'core/theme/plantix_theme.dart';
import 'data/datasources/remote/agro_api_client.dart';
import 'presentation/screens/auth/auth_screen.dart';
import 'presentation/screens/main_shell_screen.dart';
import 'presentation/state/agri_library_controller.dart';
import 'presentation/state/auth_controller.dart';
import 'presentation/state/farm_nutrition_controller.dart';
import 'presentation/state/farm_plot_controller.dart';
import 'presentation/widgets/mam_xanh_logo.dart';
import 'presentation/widgets/phone_frame_wrapper.dart';
import 'presentation/widgets/realistic_botanical_login_backdrop.dart';

void main() {
  runApp(const AgroOtMobileApp());
}

class AgroOtMobileApp extends StatefulWidget {
  final AuthController? authController;

  const AgroOtMobileApp({
    super.key,
    this.authController,
  });

  @override
  State<AgroOtMobileApp> createState() => _AgroOtMobileAppState();
}

class _AgroOtMobileAppState extends State<AgroOtMobileApp> {
  final FarmNutritionController _nutritionController =
      FarmNutritionController();
  final AgriLibraryController _libraryController = AgriLibraryController();
  final FarmPlotController _farmPlotController = FarmPlotController();

  AuthController? _ownedAuthController;
  bool _startupConfigReady = false;

  AuthController get _effectiveAuth =>
      widget.authController ?? _ownedAuthController!;

  @override
  void initState() {
    super.initState();
    _libraryController.addListener(_onLibraryChanged);
    if (widget.authController != null) {
      _startupConfigReady = true;
    } else {
      _ownedAuthController = AuthController(
        library: _libraryController,
        autoInitialize: false,
      );
      unawaited(_bootstrapStartup());
    }
  }

  Future<void> _bootstrapStartup() async {
    try {
      await AgroApiClient.loadPersistedOnlineConfig(
        applySuggestedDefaultIfUnset: true,
      );
      await _ownedAuthController?.reloadSession();
    } catch (_) {
      // Giữ ứng dụng khởi chạy mượt mà kể cả khi bộ nhớ cục bộ gặp lỗi
    } finally {
      if (mounted) {
        setState(() => _startupConfigReady = true);
      }
    }
  }

  @override
  void didUpdateWidget(covariant AgroOtMobileApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.authController != widget.authController) {
      if (widget.authController != null) {
        _ownedAuthController?.dispose();
        _ownedAuthController = null;
        _startupConfigReady = true;
      } else if (_ownedAuthController == null) {
        _ownedAuthController = AuthController(
          library: _libraryController,
          autoInitialize: false,
        );
        _startupConfigReady = false;
        unawaited(_bootstrapStartup());
      }
    }
  }

  void _onLibraryChanged() {
    if (_libraryController.crops.isNotEmpty) {
      _nutritionController.syncFaoCropCatalog(_libraryController.crops);
    }
  }

  @override
  void dispose() {
    _libraryController.removeListener(_onLibraryChanged);
    _ownedAuthController?.dispose();
    _nutritionController.dispose();
    _libraryController.dispose();
    _farmPlotController.dispose();
    super.dispose();
  }

  Widget _buildHomeGate() {
    if (!_startupConfigReady || !_effectiveAuth.isReady) {
      return const _StartupLoadingGate(
        key: ValueKey<String>('startup_loading_gate'),
      );
    }
    if (!_effectiveAuth.isAuthenticated) {
      return AuthScreen(
        key: const ValueKey<String>('startup_auth_gate'),
        authController: _effectiveAuth,
        isStartupGate: true,
        allowGuestContinue: false,
      );
    }
    return MainShellScreen(
      key: const ValueKey<String>('main_shell_home'),
      controller: _nutritionController,
      library: _libraryController,
      farmController: _farmPlotController,
      authController: _effectiveAuth,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_nutritionController, _effectiveAuth]),
      builder: (context, _) {
        return MaterialApp(
          title: 'AgriLib - Thư viện Cây trồng & Dinh dưỡng',
          debugShowCheckedModeBanner: false,
          theme: PlantixTheme.lightTheme(),
          builder: (context, child) {
            return PhoneFrameWrapper(
              controller: _nutritionController,
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: _buildHomeGate(),
        );
      },
    );
  }
}

class _StartupLoadingGate extends StatelessWidget {
  const _StartupLoadingGate({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0D2E1C),
      body: RealisticBotanicalLoginBackdrop(
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.94),
              borderRadius: BorderRadius.circular(PlantixTheme.radiusSheet),
              border: Border.all(color: Colors.white.withValues(alpha: 0.7)),
            ),
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                MamXanhLogo(
                  size: 48,
                  borderRadius: PlantixTheme.radiusControl,
                ),
                SizedBox(height: 12),
                Text(
                  'AgriLib',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: PlantixTheme.primary,
                  ),
                ),
                SizedBox(height: 10),
                SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.4),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
