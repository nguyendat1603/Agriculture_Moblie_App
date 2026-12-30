import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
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

/// Khung điều hướng 5 Tab chuẩn Mầm Xanh (Soft 3D Clay Floating Dock +
/// vuốt ngang mượt mà bằng PageView giữ nguyên trạng thái từng tab):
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
    with TickerProviderStateMixin {
  int _currentIndex = 0;
  int? _programmaticTargetIndex;

  late final PageController _pageController;
  late final AnimationController _dockJumpController;
  late final AnimationController _jumpTransitionController;
  late final Listenable _dockPageListenable;

  bool _isDockJumpActive = false;
  double _dockJumpFrom = 0.0;
  double _dockJumpTo = 0.0;
  int _jumpDirection = -1;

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
    _pageController = PageController(initialPage: _currentIndex);
    _dockJumpController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
      value: 1.0,
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && _isDockJumpActive) {
          _isDockJumpActive = false;
        }
      });
    _jumpTransitionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
      value: 1.0,
    );
    _dockPageListenable = Listenable.merge([
      _pageController,
      _dockJumpController,
    ]);
  }

  @override
  void dispose() {
    _pageController.dispose();
    _dockJumpController.dispose();
    _jumpTransitionController.dispose();
    super.dispose();
  }

  double get _rawPageValue {
    if (_pageController.positions.length == 1 &&
        _pageController.position.hasContentDimensions) {
      return _pageController.page ?? _currentIndex.toDouble();
    }
    return _currentIndex.toDouble();
  }

  double get _effectiveDockPage {
    if (_isDockJumpActive) {
      final double t =
          Curves.easeOutCubic.transform(_dockJumpController.value);
      return _dockJumpFrom + (_dockJumpTo - _dockJumpFrom) * t;
    }
    return _rawPageValue.clamp(0.0, (_tabs.length - 1).toDouble());
  }

  bool get _reduceMotion =>
      mounted && (MediaQuery.maybeDisableAnimationsOf(context) ?? false);

  void _selectTab(int idx) {
    if (idx < 0 || idx >= _tabs.length) return;
    if (idx == _currentIndex) {
      HapticFeedback.selectionClick();
      return;
    }

    final int previousIndex = _currentIndex;
    final int distance = (idx - previousIndex).abs();
    final int direction = idx > previousIndex ? -1 : 1;

    HapticFeedback.selectionClick();

    if (_reduceMotion) {
      _isDockJumpActive = false;
      _programmaticTargetIndex = null;
      setState(() => _currentIndex = idx);
      if (_pageController.hasClients) {
        _pageController.jumpToPage(idx);
      }
      return;
    }

    if (distance == 1) {
      // Tab liền kề: trượt mượt trực tiếp trên PageView + đồng bộ viên thuốc 3D.
      _isDockJumpActive = false;
      _programmaticTargetIndex = idx;
      setState(() => _currentIndex = idx);

      if (_pageController.hasClients) {
        _pageController
            .animateToPage(
          idx,
          duration: const Duration(milliseconds: 340),
          curve: Curves.easeOutCubic,
        )
            .whenComplete(() {
          if (mounted && _programmaticTargetIndex == idx) {
            _programmaticTargetIndex = null;
          }
        });
      } else {
        _programmaticTargetIndex = null;
      }
    } else {
      // Nhảy xa (>1 tab): chuyển thẳng không nháy tab trung gian, kèm trượt nhẹ
      // và viên thuốc dock trượt mượt liên tục.
      _dockJumpFrom = _effectiveDockPage;
      _dockJumpTo = idx.toDouble();
      _isDockJumpActive = true;
      _jumpDirection = direction;
      _programmaticTargetIndex = idx;

      setState(() => _currentIndex = idx);

      if (_pageController.hasClients) {
        _pageController.jumpToPage(idx);
      }
      _programmaticTargetIndex = null;

      _dockJumpController.forward(from: 0.0);
      _jumpTransitionController.forward(from: 0.0);
    }
  }

  void _handlePageChanged(int index) {
    if (index < 0 || index >= _tabs.length) return;
    if (_programmaticTargetIndex != null) {
      if (index == _programmaticTargetIndex) {
        _programmaticTargetIndex = null;
      }
      return;
    }
    if (index == _currentIndex) return;

    HapticFeedback.selectionClick();
    setState(() => _currentIndex = index);
  }

  bool _handlePageScrollNotification(ScrollNotification notification) {
    // Chỉ bắt vuốt ngang của PageView cấp gốc (depth == 0), không chặn list ngang bên trong tab.
    if (notification.depth != 0 || notification.metrics.axis != Axis.horizontal) {
      return false;
    }

    if (notification is ScrollStartNotification &&
        notification.dragDetails != null) {
      _isDockJumpActive = false;
      _programmaticTargetIndex = null;
    }

    return false;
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

  Widget _buildTabContent(int index) {
    switch (index) {
      case 0:
        return FarmManagementTab(
          farmController: widget.farmController,
          library: widget.library,
          nutritionController: widget.controller,
          onOpenAiTab: () => _selectTab(1),
          onOpenLibraryTab: () => _selectTab(2),
        );
      case 1:
        return AiAgentTab(
          farmController: widget.farmController,
          library: widget.library,
          onNavigateScreen: _handleAiNavigateScreen,
        );
      case 2:
        return LibraryTab(library: widget.library);
      case 3:
        return CommunityTab(library: widget.library);
      case 4:
      default:
        return ProfileTab(
          nutritionController: widget.controller,
          library: widget.library,
          onOpenLibraryTab: () => _selectTab(2),
          farmController: widget.farmController,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PlantixTheme.background,
      body: AnimatedBuilder(
        animation: _jumpTransitionController,
        child: NotificationListener<ScrollNotification>(
          onNotification: _handlePageScrollNotification,
          child: PageView.builder(
            controller: _pageController,
            itemCount: _tabs.length,
            physics: const _SpringTabPageScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            onPageChanged: _handlePageChanged,
            itemBuilder: (context, index) {
              return _ParallaxKeepAliveTabPage(
                key: ValueKey<String>('main_shell_tab_$index'),
                index: index,
                pageController: _pageController,
                fallbackIndex: _currentIndex,
                child: _buildTabContent(index),
              );
            },
          ),
        ),
        builder: (context, child) {
          final double raw = _jumpTransitionController.value;
          final double t =
              raw >= 0.999 ? 1.0 : Curves.easeOutCubic.transform(raw);
          final double slideX = -_jumpDirection * 22.0 * (1.0 - t);
          final double scale = 0.978 + (0.022 * t);
          final double opacity = (0.45 + (0.55 * t)).clamp(0.0, 1.0);
          return Opacity(
            opacity: opacity,
            child: Transform.translate(
              offset: Offset(slideX, 0),
              child: Transform.scale(
                scale: scale,
                child: child,
              ),
            ),
          );
        },
      ),
      bottomNavigationBar: _FloatingClayNavDock(
        tabs: _tabs,
        selectedIndex: _currentIndex,
        pageListenable: _dockPageListenable,
        readPagePosition: () => _effectiveDockPage,
        onSelect: _selectTab,
      ),
    );
  }
}

/// Vật lý vuốt trang dạng lò xo êm nhẹ cho trải nghiệm chuyển 5 tab mượt như nhung.
class _SpringTabPageScrollPhysics extends PageScrollPhysics {
  const _SpringTabPageScrollPhysics({super.parent});

  @override
  _SpringTabPageScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return _SpringTabPageScrollPhysics(
      parent: buildParent(ancestor) ?? const BouncingScrollPhysics(),
    );
  }

  @override
  SpringDescription get spring => const SpringDescription(
        mass: 0.72,
        stiffness: 240.0,
        damping: 25.0,
      );
}

/// Bọc từng tab bằng [AutomaticKeepAliveClientMixin] để giữ nguyên vị trí cuộn
/// & trạng thái nội bộ, đồng thời tạo hiệu ứng parallax + scale nhẹ khi vuốt ngang.
class _ParallaxKeepAliveTabPage extends StatefulWidget {
  final int index;
  final PageController pageController;
  final int fallbackIndex;
  final Widget child;

  const _ParallaxKeepAliveTabPage({
    super.key,
    required this.index,
    required this.pageController,
    required this.fallbackIndex,
    required this.child,
  });

  @override
  State<_ParallaxKeepAliveTabPage> createState() =>
      _ParallaxKeepAliveTabPageState();
}

class _ParallaxKeepAliveTabPageState extends State<_ParallaxKeepAliveTabPage>
    with AutomaticKeepAliveClientMixin<_ParallaxKeepAliveTabPage> {
  @override
  bool get wantKeepAlive => true;

  double _readCurrentPage() {
    final controller = widget.pageController;
    if (controller.positions.length == 1 &&
        controller.position.hasContentDimensions) {
      return controller.page ?? widget.fallbackIndex.toDouble();
    }
    return widget.fallbackIndex.toDouble();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final bool reduceMotion =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return AnimatedBuilder(
      animation: widget.pageController,
      child: widget.child,
      builder: (context, cachedChild) {
        final double currentPage = _readCurrentPage();
        final double delta = reduceMotion
            ? 0.0
            : (widget.index - currentPage).clamp(-1.0, 1.0);
        final double absDelta = delta.abs() < 0.001 ? 0.0 : delta.abs();

        final double scale = 1.0 - (0.032 * absDelta);
        final double parallaxX = absDelta == 0.0 ? 0.0 : -delta * 14.0;
        final double opacity = (1.0 - (0.14 * absDelta)).clamp(0.84, 1.0);

        return Opacity(
          opacity: opacity,
          child: Transform.translate(
            offset: Offset(parallaxX, 0),
            child: Transform.scale(
              scale: scale,
              alignment:
                  delta > 0 ? Alignment.centerLeft : Alignment.centerRight,
              child: cachedChild,
            ),
          ),
        );
      },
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
  final Listenable pageListenable;
  final double Function() readPagePosition;
  final ValueChanged<int> onSelect;

  const _FloatingClayNavDock({
    required this.tabs,
    required this.selectedIndex,
    required this.pageListenable,
    required this.readPagePosition,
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
                    final double slotWidth = constraints.maxWidth / tabs.length;
                    return AnimatedBuilder(
                      animation: pageListenable,
                      builder: (context, _) {
                        final double pagePos = readPagePosition()
                            .clamp(0.0, (tabs.length - 1).toDouble());
                        final double frac = (pagePos - pagePos.floor()).abs();
                        final double midGlide = math.sin(frac * math.pi);

                        final double baseWidth =
                            (slotWidth - 4.0).clamp(24.0, double.infinity);
                        final double stretch =
                            (midGlide * 8.0).clamp(0.0, slotWidth * 0.16);
                        final double pillWidth = (baseWidth + stretch)
                            .clamp(24.0, constraints.maxWidth - 4.0);
                        final double maxLeft =
                            (constraints.maxWidth - pillWidth - 2.0)
                                .clamp(2.0, double.infinity);
                        final double pillLeft =
                            ((pagePos * slotWidth) + 2.0 - (stretch * 0.5))
                                .clamp(2.0, maxLeft);

                        return Stack(
                          children: [
                            // Viên thuốc chỉ báo 3D trượt liên tục theo PageController.page
                            Positioned(
                              left: pillLeft,
                              top: 1,
                              bottom: 1,
                              width: pillWidth,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: PlantixTheme.tonalLip,
                                  borderRadius: BorderRadius.circular(18),
                                  boxShadow: [
                                    BoxShadow(
                                      color: PlantixTheme.emeraldGlow
                                          .withValues(
                                        alpha: 0.11 + (0.11 * midGlide),
                                      ),
                                      blurRadius: 10.0 + (4.0 * midGlide),
                                      spreadRadius: -2.0,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: 2),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(17),
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            Color.lerp(
                                              const Color(0xFFF2FAF5),
                                              const Color(0xFFE7F9EE),
                                              midGlide,
                                            )!,
                                            Color.lerp(
                                              const Color(0xFFE1F2E8),
                                              const Color(0xFFD2EEDF),
                                              midGlide,
                                            )!,
                                          ],
                                        ),
                                        borderRadius: BorderRadius.circular(17),
                                        border: Border.all(
                                          color: const Color(0xFFC8E2D2),
                                          width: 1,
                                        ),
                                      ),
                                      child: Align(
                                        alignment: Alignment.topCenter,
                                        child: Container(
                                          height: 2.0,
                                          margin: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 1.5,
                                          ),
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            gradient: LinearGradient(
                                              colors: [
                                                Colors.white
                                                    .withValues(alpha: 0.0),
                                                Colors.white.withValues(
                                                  alpha: 0.80 + 0.15 * midGlide,
                                                ),
                                                Colors.white
                                                    .withValues(alpha: 0.0),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Row(
                              children: List<Widget>.generate(tabs.length, (idx) {
                                final tab = tabs[idx];
                                final bool isSelected = idx == selectedIndex;
                                final double selectionWeight =
                                    (1.0 - (idx - pagePos).abs())
                                        .clamp(0.0, 1.0);
                                return Expanded(
                                  child: _FloatingDockTabButton(
                                    tab: tab,
                                    isSelected: isSelected,
                                    selectionWeight: selectionWeight,
                                    onTap: () => onSelect(idx),
                                  ),
                                );
                              }),
                            ),
                          ],
                        );
                      },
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
  final double selectionWeight;
  final VoidCallback onTap;

  const _FloatingDockTabButton({
    required this.tab,
    required this.isSelected,
    required this.selectionWeight,
    required this.onTap,
  });

  @override
  State<_FloatingDockTabButton> createState() => _FloatingDockTabButtonState();
}

class _FloatingDockTabButtonState extends State<_FloatingDockTabButton>
    with TickerProviderStateMixin {
  late final AnimationController _pressSpring;
  late final AnimationController _iconBounceSpring;
  late final Listenable _combinedAnimation;
  bool _isPressed = false;

  static const SpringDescription _pressDownSpring = SpringDescription(
    mass: 1.0,
    stiffness: 560.0,
    damping: 32.0,
  );

  static const SpringDescription _releaseSpring = SpringDescription(
    mass: 1.0,
    stiffness: 420.0,
    damping: 20.0,
  );

  static const SpringDescription _iconPopSpring = SpringDescription(
    mass: 1.0,
    stiffness: 380.0,
    damping: 17.0,
  );

  static const Tolerance _springTolerance = Tolerance(
    distance: 0.002,
    velocity: 0.01,
  );

  @override
  void initState() {
    super.initState();
    _pressSpring = AnimationController.unbounded(vsync: this, value: 0.0);
    _iconBounceSpring = AnimationController.unbounded(vsync: this, value: 0.0);
    _combinedAnimation = Listenable.merge([_pressSpring, _iconBounceSpring]);
  }

  @override
  void didUpdateWidget(covariant _FloatingDockTabButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isSelected && widget.isSelected) {
      _triggerIconBounce();
    }
  }

  @override
  void dispose() {
    _pressSpring.dispose();
    _iconBounceSpring.dispose();
    super.dispose();
  }

  bool get _reduceMotion =>
      mounted && (MediaQuery.maybeDisableAnimationsOf(context) ?? false);

  void _triggerIconBounce() {
    if (_reduceMotion) return;
    final simulation = SpringSimulation(
      _iconPopSpring,
      0.0,
      0.0,
      4.2,
      tolerance: _springTolerance,
    );
    _iconBounceSpring.animateWith(simulation);
  }

  void _pressDown() {
    if (_isPressed) return;
    _isPressed = true;
    if (_reduceMotion) {
      _pressSpring.value = 1.0;
      return;
    }
    final simulation = SpringSimulation(
      _pressDownSpring,
      _pressSpring.value,
      1.0,
      math.max(_pressSpring.velocity, 2.0),
      tolerance: _springTolerance,
    );
    _pressSpring.animateWith(simulation);
  }

  void _release({required bool fromTapUp}) {
    if (!_isPressed) return;
    _isPressed = false;
    if (_reduceMotion) {
      _pressSpring.value = 0.0;
      return;
    }
    final simulation = SpringSimulation(
      _releaseSpring,
      _pressSpring.value,
      0.0,
      fromTapUp ? math.min(_pressSpring.velocity, -1.8) : _pressSpring.velocity,
      tolerance: _springTolerance,
    );
    _pressSpring.animateWith(simulation);
  }

  @override
  Widget build(BuildContext context) {
    final double weight = widget.selectionWeight.clamp(0.0, 1.0);
    final Color activeColor = Color.lerp(
      PlantixTheme.textMuted,
      PlantixTheme.primary,
      weight,
    )!;
    final bool useSelectedGlyph = weight >= 0.5;

    return Semantics(
      button: true,
      selected: widget.isSelected,
      label: widget.tab.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => _pressDown(),
          onTapUp: (_) => _release(fromTapUp: true),
          onTapCancel: () => _release(fromTapUp: false),
          onTap: () {
            if (widget.isSelected) {
              _triggerIconBounce();
            }
            widget.onTap();
          },
          child: AnimatedBuilder(
            animation: _combinedAnimation,
            builder: (context, _) {
              final double rawPress = _pressSpring.value;
              final double pressT = rawPress.clamp(0.0, 1.15);
              final double rebound = (-rawPress).clamp(0.0, 0.25);

              final double buttonScale =
                  (1.0 - (0.095 * pressT) + (0.042 * rebound)).clamp(0.86, 1.06);
              final double buttonDy = (1.6 * pressT) - (1.4 * rebound);

              final double bounceDelta =
                  (_iconBounceSpring.value * 0.72).clamp(-0.08, 0.24);
              final double iconScale =
                  (1.0 + (0.10 * weight) + bounceDelta).clamp(0.92, 1.32);
              final double iconLiftY =
                  (-1.2 * weight) - (bounceDelta * 8.0);

              return Transform.translate(
                offset: Offset(0, buttonDy),
                child: Transform.scale(
                  scale: buttonScale,
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Transform.translate(
                          offset: Offset(0, iconLiftY),
                          child: Transform.scale(
                            scale: iconScale,
                            child: Icon(
                              useSelectedGlyph
                                  ? widget.tab.selectedIcon
                                  : widget.tab.icon,
                              size: 21,
                              color: activeColor,
                            ),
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
                              fontWeight: useSelectedGlyph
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
              );
            },
          ),
        ),
      ),
    );
  }
}
