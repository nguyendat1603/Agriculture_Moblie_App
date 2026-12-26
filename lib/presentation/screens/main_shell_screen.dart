import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/plantix_theme.dart';
import '../../core/utils/vietnamese_text.dart';
import '../state/agri_library_controller.dart';
import '../state/farm_nutrition_controller.dart';
import '../state/farm_plot_controller.dart';
import '../widgets/tactile_3d/smooth_route.dart';
import 'tabs/ai_agent_tab.dart';
import 'tabs/community_tab.dart';
import 'tabs/farm_management_tab.dart';
import 'tabs/library_tab.dart';
import 'tabs/profile_tab.dart';
import 'tools/adaptive_feeding_calendar_screen.dart';
import 'tools/cultivation_tips_screen.dart';
import 'tools/dosage_sprayer_calculator_screen.dart';
import 'tools/farm_economics_calculator_screen.dart';
import 'tools/fertilizer_substitution_screen.dart';
import 'tools/map_area_picker_screen.dart';
import 'tools/news_screen.dart';
import 'tools/nutrition_calculator_screen.dart';
import 'tools/symptom_checker_screen.dart';
import 'tools/tank_mix_checker_screen.dart';

/// Khung điều hướng 5 Tab chuẩn Mầm Xanh (Soft 3D Clay Floating Dock):
/// 0. Trang trại | 1. Trợ lý AI | 2. Thư viện | 3. Cộng đồng | 4. Cá nhân
class MainShellScreen extends StatefulWidget {
  final FarmNutritionController controller;
  final AgriLibraryController library;
  final FarmPlotController farmController;

  const MainShellScreen({
    super.key,
    required this.controller,
    required this.library,
    required this.farmController,
  });

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen>
    with SingleTickerProviderStateMixin {
  int _currentIndex = 0;
  late final AnimationController _tabFadeController;

  static const List<_ShellTabItem> _tabs = [
    _ShellTabItem(
      label: 'Trang trại',
      icon: Icons.agriculture_outlined,
      selectedIcon: Icons.agriculture_rounded,
    ),
    _ShellTabItem(
      label: 'Trợ lý AI',
      icon: Icons.auto_awesome_outlined,
      selectedIcon: Icons.auto_awesome_rounded,
    ),
    _ShellTabItem(
      label: 'Thư viện',
      icon: Icons.menu_book_outlined,
      selectedIcon: Icons.menu_book_rounded,
    ),
    _ShellTabItem(
      label: 'Cộng đồng',
      icon: Icons.forum_outlined,
      selectedIcon: Icons.forum_rounded,
    ),
    _ShellTabItem(
      label: 'Cá nhân',
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _tabFadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 210),
      value: 1.0,
    );
  }

  @override
  void dispose() {
    _tabFadeController.dispose();
    super.dispose();
  }

  void _selectTab(int idx) {
    if (idx == _currentIndex || idx < 0 || idx >= _tabs.length) return;
    HapticFeedback.selectionClick();
    setState(() => _currentIndex = idx);
    _tabFadeController.forward(from: 0.0);
  }

  String? _resolveCropIdFromQuery(String? query) {
    final raw = (query ?? '').trim();
    if (raw.isEmpty) return null;
    final norm = normalizeVietnamese(raw);
    for (final crop in widget.library.crops) {
      if (crop.id == raw || crop.id == norm) return crop.id;
      final nameNorm = normalizeVietnamese(crop.nameVi);
      if (nameNorm.isNotEmpty &&
          (norm.contains(nameNorm) || nameNorm.contains(norm))) {
        return crop.id;
      }
    }
    return null;
  }

  void _openTankMixScreen({List<String> initialItemIds = const []}) {
    if (!mounted) return;
    Navigator.of(context).push(
      SmoothPageRoute<void>(
        builder: (_) => TankMixCheckerScreen(
          library: widget.library,
          initialItemIds: initialItemIds,
        ),
      ),
    );
  }

  void _openFertilizerSubstitutionScreen({
    double? initialTargetN,
    double? initialTargetP,
    double? initialTargetK,
  }) {
    if (!mounted) return;
    Navigator.of(context).push(
      SmoothPageRoute<void>(
        builder: (_) => FertilizerSubstitutionScreen(
          library: widget.library,
          farmController: widget.farmController,
          initialTargetN: initialTargetN,
          initialTargetP: initialTargetP,
          initialTargetK: initialTargetK,
          onOpenTankMix: (ids) => _openTankMixScreen(initialItemIds: ids),
        ),
      ),
    );
  }

  void _openAdaptiveFeedingCalendarScreen() {
    if (!mounted) return;
    Navigator.of(context).push(
      SmoothPageRoute<void>(
        builder: (_) => AdaptiveFeedingCalendarScreen(
          farmController: widget.farmController,
          library: widget.library,
          onOpenSubstitution: () => _openFertilizerSubstitutionScreen(),
          onOpenAiTab: () {
            Navigator.of(context).popUntil((route) => route.isFirst);
            _selectTab(1);
          },
        ),
      ),
    );
  }

  void _handleAiNavigateScreen(String screenId, {String? query}) {
    if (!mounted) return;
    switch (screenId) {
      case 'farm_tab':
        _selectTab(0);
        return;
      case 'library':
        _selectTab(2);
        return;
      case 'community':
        _selectTab(3);
        return;
      case 'map_picker':
        final activePlot = widget.farmController.activePlot;
        Navigator.of(context).push(
          SmoothPageRoute<void>(
            builder: (_) => MapAreaPickerScreen(
              initialPolygon: activePlot?.polygon ?? const [],
              initialLat: activePlot?.centroidLat,
              initialLng: activePlot?.centroidLng,
              initialLocationLabel: activePlot?.locationLabel,
            ),
          ),
        );
        return;
      case 'nutrition_calc':
        Navigator.of(context).push(
          SmoothPageRoute<void>(
            builder: (_) => NutritionCalculatorScreen(
              controller: widget.controller,
              library: widget.library,
            ),
          ),
        );
        return;
      case 'fertilizer_sub':
        _openFertilizerSubstitutionScreen();
        return;
      case 'tank_mix':
        _openTankMixScreen();
        return;
      case 'feeding_calendar':
        _openAdaptiveFeedingCalendarScreen();
        return;
      case 'economics_calc':
        Navigator.of(context).push(
          SmoothPageRoute<void>(
            builder: (_) => FarmEconomicsCalculatorScreen(
              library: widget.library,
            ),
          ),
        );
        return;
      case 'dosage_calc':
        Navigator.of(context).push(
          SmoothPageRoute<void>(
            builder: (_) => DosageSprayerCalculatorScreen(
              library: widget.library,
            ),
          ),
        );
        return;
      case 'symptom_checker':
        Navigator.of(context).push(
          SmoothPageRoute<void>(
            builder: (_) => SymptomCheckerScreen(
              library: widget.library,
              initialCropId: _resolveCropIdFromQuery(query),
            ),
          ),
        );
        return;
      case 'cultivation_tips':
        Navigator.of(context).push(
          SmoothPageRoute<void>(
            builder: (_) => CultivationTipsScreen(
              library: widget.library,
              initialCropId: _resolveCropIdFromQuery(query),
            ),
          ),
        );
        return;
      case 'news':
        Navigator.of(context).push(
          SmoothPageRoute<void>(
            builder: (_) => NewsScreen(library: widget.library),
          ),
        );
        return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      FarmManagementTab(
        farmController: widget.farmController,
        library: widget.library,
        nutritionController: widget.controller,
        onOpenAiTab: () => _selectTab(1),
        onOpenLibraryTab: () => _selectTab(2),
      ),
      AiAgentTab(
        farmController: widget.farmController,
        library: widget.library,
        onNavigateScreen: _handleAiNavigateScreen,
      ),
      LibraryTab(library: widget.library),
      CommunityTab(library: widget.library),
      ProfileTab(
        nutritionController: widget.controller,
        library: widget.library,
        onOpenLibraryTab: () => _selectTab(2),
      ),
    ];

    return Scaffold(
      backgroundColor: PlantixTheme.background,
      body: AnimatedBuilder(
        animation: _tabFadeController,
        child: IndexedStack(
          index: _currentIndex,
          children: pages,
        ),
        builder: (context, child) {
          final t = PlantixTheme.smoothCurve.transform(_tabFadeController.value);
          return Opacity(
            opacity: 0.86 + (0.14 * t),
            child: Transform.translate(
              offset: Offset(0, 5.0 * (1.0 - t)),
              child: child,
            ),
          );
        },
      ),
      bottomNavigationBar: _FloatingClayNavDock(
        tabs: _tabs,
        selectedIndex: _currentIndex,
        onSelect: _selectTab,
      ),
    );
  }
}

class _ShellTabItem {
  final String label;
  final IconData icon;
  final IconData selectedIcon;

  const _ShellTabItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });
}

class _FloatingClayNavDock extends StatelessWidget {
  final List<_ShellTabItem> tabs;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  const _FloatingClayNavDock({
    required this.tabs,
    required this.selectedIndex,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: PlantixTheme.background,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: PlantixTheme.surfaceLip,
              borderRadius: BorderRadius.circular(24),
              boxShadow: PlantixTheme.clayElevatedShadows(),
            ),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 2.5),
              child: Container(
                height: 62,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFFFFFFF), Color(0xFFF8FBF8)],
                  ),
                  borderRadius: BorderRadius.circular(23),
                  border: Border.all(
                    color: const Color(0xFFDCE6DF),
                    width: 1,
                  ),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final slotWidth = constraints.maxWidth / tabs.length;
                    return Stack(
                      children: [
                        // Sliding 3D clay pill indicator
                        AnimatedPositioned(
                          duration: const Duration(milliseconds: 240),
                          curve: PlantixTheme.smoothCurve,
                          left: (selectedIndex * slotWidth) + 2,
                          top: 1,
                          bottom: 1,
                          width: (slotWidth - 4).clamp(24.0, double.infinity),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: PlantixTheme.tonalLip,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 2),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0xFFF1F9F4),
                                      Color(0xFFE3F2E9),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(17),
                                  border: Border.all(
                                    color: const Color(0xFFCDE3D5),
                                    width: 1,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Row(
                          children: List<Widget>.generate(tabs.length, (idx) {
                            final tab = tabs[idx];
                            final isSelected = idx == selectedIndex;
                            return Expanded(
                              child: _FloatingDockTabButton(
                                tab: tab,
                                isSelected: isSelected,
                                onTap: () => onSelect(idx),
                              ),
                            );
                          }),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FloatingDockTabButton extends StatefulWidget {
  final _ShellTabItem tab;
  final bool isSelected;
  final VoidCallback onTap;

  const _FloatingDockTabButton({
    required this.tab,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_FloatingDockTabButton> createState() => _FloatingDockTabButtonState();
}

class _FloatingDockTabButtonState extends State<_FloatingDockTabButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final activeColor =
        widget.isSelected ? PlantixTheme.primary : PlantixTheme.textMuted;

    return Semantics(
      button: true,
      selected: widget.isSelected,
      label: widget.tab.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _isPressed = true),
          onTapUp: (_) => setState(() => _isPressed = false),
          onTapCancel: () => setState(() => _isPressed = false),
          onTap: widget.onTap,
          child: AnimatedScale(
            scale: _isPressed ? 0.92 : 1.0,
            duration: PlantixTheme.pressDuration,
            curve: PlantixTheme.smoothCurve,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedScale(
                    scale: widget.isSelected ? 1.08 : 1.0,
                    duration: PlantixTheme.fastSpringDuration,
                    curve: PlantixTheme.springCurve,
                    child: Icon(
                      widget.isSelected
                          ? widget.tab.selectedIcon
                          : widget.tab.icon,
                      size: 21,
                      color: activeColor,
                    ),
                  ),
                  const SizedBox(height: 2.5),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      widget.tab.label,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: widget.isSelected
                            ? FontWeight.w800
                            : FontWeight.w600,
                        letterSpacing: -0.15,
                        color: activeColor,
                        height: 1.1,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
