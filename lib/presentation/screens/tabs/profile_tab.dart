import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../state/farm_nutrition_controller.dart';
import '../tools/nutrition_calculator_screen.dart';

/// Tab 4: Cá nhân (You) — gọn gàng, sạch sẽ theo phong cách Plantix.
class ProfileTab extends StatelessWidget {
  final FarmNutritionController controller;
  final int savedCropCount;
  final VoidCallback onOpenLibraryTab;

  const ProfileTab({
    super.key,
    required this.controller,
    required this.savedCropCount,
    required this.onOpenLibraryTab,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PlantixTheme.background,
      appBar: AppBar(
        title: const Text('Cá nhân'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          // Thẻ hồ sơ gọn
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: PlantixTheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: PlantixTheme.border),
            ),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: const BoxDecoration(
                    color: PlantixTheme.primaryTint,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.person_rounded,
                      color: PlantixTheme.primary, size: 30),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Người làm vườn',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: PlantixTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Đang theo dõi $savedCropCount loại cây trong thư viện',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: PlantixTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Nhóm công cụ & tiện ích
          Container(
            decoration: BoxDecoration(
              color: PlantixTheme.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: PlantixTheme.border),
            ),
            child: Column(
              children: [
                _menuTile(
                  icon: Icons.science_outlined,
                  title: 'Công cụ tính pH & EC chung',
                  subtitle: 'Gợi ý pha dinh dưỡng cho nhiều loại cây',
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            NutritionCalculatorScreen(controller: controller),
                      ),
                    );
                  },
                ),
                const Divider(indent: 56),
                _menuTile(
                  icon: Icons.menu_book_outlined,
                  title: 'Thư viện cây trồng & sâu bệnh',
                  subtitle: 'Tra cứu ngoại tuyến nhanh chóng',
                  onTap: onOpenLibraryTab,
                ),
                const Divider(indent: 56),
                _menuTile(
                  icon: Icons.info_outline_rounded,
                  title: 'Về ứng dụng',
                  subtitle: 'Phiên bản thư viện Plantix + Vận tải tối ưu',
                  onTap: () {
                    showAboutDialog(
                      context: context,
                      applicationName: 'Plantix Library',
                      applicationVersion: '1.0.0',
                      children: const [
                        Text(
                          'Ứng dụng thư viện tra cứu cây trồng, sâu bệnh, mẹo chăm sóc và công cụ tính pH/EC chung tối ưu cho nhiều loại cây.',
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
    );
  }

  Widget _menuTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: PlantixTheme.primaryTint,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: PlantixTheme.primary, size: 20),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w700,
          color: PlantixTheme.textPrimary,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(
          fontSize: 12,
          color: PlantixTheme.textSecondary,
        ),
      ),
      trailing:
          const Icon(Icons.chevron_right_rounded, color: PlantixTheme.textMuted),
      onTap: onTap,
    );
  }
}
