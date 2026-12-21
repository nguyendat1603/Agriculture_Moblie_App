import 'package:flutter/material.dart';

import '../../core/theme/plantix_theme.dart';
import '../state/agri_library_controller.dart';
import '../state/farm_nutrition_controller.dart';
import '../state/farm_plot_controller.dart';
import 'tabs/ai_agent_tab.dart';
import 'tabs/community_tab.dart';
import 'tabs/farm_management_tab.dart';
import 'tabs/library_tab.dart';
import 'tabs/profile_tab.dart';

/// Khung điều hướng 5 Tab chuẩn Mầm Xanh (Material Design 3):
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

class _MainShellScreenState extends State<MainShellScreen> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      FarmManagementTab(
        farmController: widget.farmController,
        library: widget.library,
        nutritionController: widget.controller,
        onOpenAiTab: () => setState(() => _currentIndex = 1),
        onOpenLibraryTab: () => setState(() => _currentIndex = 2),
      ),
      AiAgentTab(
        farmController: widget.farmController,
        library: widget.library,
      ),
      LibraryTab(library: widget.library),
      CommunityTab(library: widget.library),
      ProfileTab(
        nutritionController: widget.controller,
        library: widget.library,
        onOpenLibraryTab: () => setState(() => _currentIndex = 2),
      ),
    ];

    return Scaffold(
      backgroundColor: PlantixTheme.background,
      body: IndexedStack(
        index: _currentIndex,
        children: pages,
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          color: PlantixTheme.surface,
          border: Border(
            top: BorderSide(color: PlantixTheme.border, width: 1),
          ),
        ),
        child: NavigationBarTheme(
          data: NavigationBarThemeData(
            height: 64,
            backgroundColor: PlantixTheme.surface,
            surfaceTintColor: Colors.transparent,
            indicatorColor: PlantixTheme.primaryTint,
            indicatorShape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            labelTextStyle: WidgetStateProperty.resolveWith((states) {
              final selected = states.contains(WidgetState.selected);
              return TextStyle(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                letterSpacing: -0.1,
                color: selected ? PlantixTheme.primary : PlantixTheme.textMuted,
                overflow: TextOverflow.ellipsis,
              );
            }),
            iconTheme: WidgetStateProperty.resolveWith((states) {
              final selected = states.contains(WidgetState.selected);
              return IconThemeData(
                size: 22,
                color: selected ? PlantixTheme.primary : PlantixTheme.textMuted,
              );
            }),
          ),
          child: NavigationBar(
            selectedIndex: _currentIndex,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.agriculture_outlined),
                selectedIcon: Icon(Icons.agriculture_rounded),
                label: 'Trang trại',
              ),
              NavigationDestination(
                icon: Icon(Icons.auto_awesome_outlined),
                selectedIcon: Icon(Icons.auto_awesome_rounded),
                label: 'Trợ lý AI',
              ),
              NavigationDestination(
                icon: Icon(Icons.menu_book_outlined),
                selectedIcon: Icon(Icons.menu_book_rounded),
                label: 'Thư viện',
              ),
              NavigationDestination(
                icon: Icon(Icons.forum_outlined),
                selectedIcon: Icon(Icons.forum_rounded),
                label: 'Cộng đồng',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline_rounded),
                selectedIcon: Icon(Icons.person_rounded),
                label: 'Cá nhân',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
