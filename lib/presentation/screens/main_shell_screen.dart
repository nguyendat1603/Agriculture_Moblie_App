import 'package:flutter/material.dart';

import '../../core/theme/plantix_theme.dart';
import '../state/agri_library_controller.dart';
import '../state/farm_nutrition_controller.dart';
import 'tabs/community_tab.dart';
import 'tabs/library_tab.dart';
import 'tabs/profile_tab.dart';
import 'tabs/your_crops_tab.dart';

/// Khung điều hướng 4 Tab tối giản chuẩn nguyên mẫu Plantix:
/// 1. Cây trồng | 2. Thư viện | 3. Cộng đồng | 4. Cá nhân
class MainShellScreen extends StatefulWidget {
  final FarmNutritionController controller;
  final AgriLibraryController library;

  const MainShellScreen({
    super.key,
    required this.controller,
    required this.library,
  });

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      YourCropsTab(
        nutritionController: widget.controller,
        library: widget.library,
        onOpenLibraryTab: () => setState(() => _currentIndex = 1),
      ),
      LibraryTab(library: widget.library),
      CommunityTab(library: widget.library),
      ProfileTab(
        nutritionController: widget.controller,
        library: widget.library,
        onOpenLibraryTab: () => setState(() => _currentIndex = 1),
      ),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: pages,
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: PlantixTheme.surface,
          border: Border(
            top: BorderSide(color: PlantixTheme.border, width: 1),
          ),
        ),
        child: NavigationBar(
          height: 64,
          backgroundColor: PlantixTheme.surface,
          indicatorColor: PlantixTheme.primaryTint,
          selectedIndex: _currentIndex,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          onDestinationSelected: (idx) => setState(() => _currentIndex = idx),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.eco_outlined),
              selectedIcon: Icon(Icons.eco_rounded, color: PlantixTheme.primary),
              label: 'Cây trồng',
            ),
            NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon:
                  Icon(Icons.menu_book_rounded, color: PlantixTheme.primary),
              label: 'Thư viện',
            ),
            NavigationDestination(
              icon: Icon(Icons.forum_outlined),
              selectedIcon:
                  Icon(Icons.forum_rounded, color: PlantixTheme.primary),
              label: 'Cộng đồng',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon:
                  Icon(Icons.person_rounded, color: PlantixTheme.primary),
              label: 'Cá nhân',
            ),
          ],
        ),
      ),
    );
  }
}
