import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../core/utils/app_backup_service.dart';
import '../../../data/models/farm_plot_models.dart';
import '../../state/farm_plot_controller.dart';
import '../../widgets/expandable_text.dart';
import '../../widgets/tactile_3d/tactile_3d.dart';

/// Định dạng số tiền VNĐ kiểu Việt Nam (VD: 1.250.000 đ, -350.000 đ).
String formatSeasonVnd(double amount, {bool showPlusSign = false}) {
  final rounded = amount.round();
  final sign = rounded < 0 ? '-' : (showPlusSign && rounded > 0 ? '+' : '');
  final digits = rounded.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final posFromRight = digits.length - i;
    buf.write(digits[i]);
    if (posFromRight > 1 && posFromRight % 3 == 1) {
      buf.write('.');
    }
  }
  return '$sign${buf.toString()} đ';
}

/// Định dạng số kg gọn gàng (VD: 45 kg, 12.5 kg).
String formatSeasonKg(double kg) {
  if ((kg - kg.roundToDouble()).abs() < 0.005) {
    return '${kg.round()} kg';
  }
  return '${kg.toStringAsFixed(1)} kg';
}

String _formatDateVi(DateTime date) {
  final d = date.day.toString().padLeft(2, '0');
  final m = date.month.toString().padLeft(2, '0');
  return '$d/$m/${date.year}';
}

double? _parseFlexibleNumber(String raw) {
  final cleaned = raw
      .trim()
      .replaceAll(' ', '')
      .replaceAll('đ', '')
      .replaceAll('VNĐ', '')
      .replaceAll(',', '.');
  if (cleaned.isEmpty) return null;
  // Nếu người dùng nhập phân cách hàng nghìn bằng nhiều dấu chấm (VD: 1.200.000)
  final dotCount = '.'.allMatches(cleaned).length;
  if (dotCount > 1) {
    return double.tryParse(cleaned.replaceAll('.', ''));
  }
  return double.tryParse(cleaned);
}

/// Màn hình Nhật ký Mùa vụ, Thu hoạch & Lãi/Lỗ thực tế (P&L) gắn với mảnh vườn đang chọn,
/// tích hợp Sao lưu & Khôi phục JSON 100% ngoại tuyến.
class SeasonJournalScreen extends StatefulWidget {
  final FarmPlotController farmController;
  final AppBackupService backupService;
  final int initialTabIndex;

  const SeasonJournalScreen({
    super.key,
    required this.farmController,
    this.backupService = const AppBackupService(),
    this.initialTabIndex = 0,
  });

  @override
  State<SeasonJournalScreen> createState() => _SeasonJournalScreenState();
}

class _SeasonJournalScreenState extends State<SeasonJournalScreen> {
  late int _activeTab; // 0 = Thu hoạch, 1 = Chi phí

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTabIndex.clamp(0, 1);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.farmController,
      builder: (context, _) {
        final plots = widget.farmController.plots;
        final activePlot = widget.farmController.activePlot;

        return Scaffold(
          backgroundColor: PlantixTheme.background,
          appBar: AppBar(
            backgroundColor: PlantixTheme.background,
            surfaceTintColor: Colors.transparent,
            title: const PressToExpandText(
              'Nhật ký mùa vụ',
              maxLines: 1,
              expandOnTap: true,
              sheetTitle: 'Nhật ký mùa vụ',
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Center(
                  child: Tactile3DIconButton(
                    key: const ValueKey<String>('journal_backup_button'),
                    icon: Icons.backup_outlined,
                    variant: TactileButtonVariant.tonal,
                    size: 38,
                    iconSize: 20,
                    lipHeight: 2.5,
                    tooltip: 'Sao lưu / Khôi phục JSON',
                    onPressed: () => showJsonBackupRestoreSheet(
                      context,
                      farmController: widget.farmController,
                      backupService: widget.backupService,
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: activePlot == null
              ? _buildNoPlotState(context)
              : CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (plots.length > 1) ...[
                              SizedBox(
                                height: 42,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  clipBehavior: Clip.none,
                                  itemCount: plots.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(width: 8),
                                  itemBuilder: (context, idx) {
                                    final plot = plots[idx];
                                    final selected = plot.id == activePlot.id;
                                    return Center(
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          maxWidth: 210,
                                        ),
                                        child: GestureDetector(
                                          behavior: HitTestBehavior.translucent,
                                          onLongPress: () =>
                                              PressToExpandText.showFullTextSheet(
                                            context,
                                            text: plot.name,
                                            title: 'Tên mảnh vườn',
                                          ),
                                          child: Tactile3DPillChip(
                                            label: plot.name,
                                            selected: selected,
                                            compact: true,
                                            icon: selected
                                                ? Icons.eco_rounded
                                                : Icons.grass_rounded,
                                            onTap: () => widget.farmController
                                                .selectPlot(plot.id),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],

                            // 1. P&L Liquid Glass Hero Card
                            _buildPnlHeroCard(activePlot),

                            const SizedBox(height: 14),

                            // 2. Segment Toggle ("Thu hoạch" | "Chi phí")
                            _buildSegmentControl(activePlot),

                            const SizedBox(height: 12),

                            // 3. Primary Add Action Button
                            _activeTab == 0
                                ? Tactile3DButton(
                                    key: const ValueKey<String>(
                                      'journal_add_harvest_btn',
                                    ),
                                    label: 'Ghi đợt thu hoạch',
                                    icon: Icons.agriculture_rounded,
                                    fullWidth: true,
                                    onPressed: () => _openAddHarvestSheet(
                                      context,
                                      activePlot,
                                    ),
                                  )
                                : Tactile3DButton(
                                    key: const ValueKey<String>(
                                      'journal_add_expense_btn',
                                    ),
                                    label: 'Ghi khoản chi phí',
                                    icon: Icons.receipt_long_rounded,
                                    fullWidth: true,
                                    onPressed: () => _openAddExpenseSheet(
                                      context,
                                      activePlot,
                                    ),
                                  ),
                          ],
                        ),
                      ),
                    ),

                    // 4. Virtualized Entries List or Empty State
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                      sliver: _activeTab == 0
                          ? _buildHarvestSliver(context, activePlot)
                          : _buildExpenseSliver(context, activePlot),
                    ),
                  ],
                ),
        );
      },
    );
  }

  Widget _buildNoPlotState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Clay3DCard(
          elevated: true,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: PlantixTheme.iconBadgeDecoration(
                  fill: PlantixTheme.primaryTint,
                  borderColor: PlantixTheme.primaryBorder,
                  radius: PlantixTheme.radiusControl,
                ),
                child: const Icon(
                  Icons.menu_book_rounded,
                  size: 30,
                  color: PlantixTheme.primary,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Chưa có mảnh vườn nào',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: PlantixTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Tạo mảnh vườn ở tab Trang trại hoặc khôi phục từ bản sao lưu JSON để ghi nhận thu hoạch và chi phí.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: PlantixTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 18),
              Tactile3DButton(
                label: 'Khôi phục từ JSON',
                icon: Icons.restore_rounded,
                fullWidth: true,
                onPressed: () => showJsonBackupRestoreSheet(
                  context,
                  farmController: widget.farmController,
                  backupService: widget.backupService,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPnlHeroCard(FarmPlot plot) {
    final profit = plot.netProfitVnd;
    final isNegative = profit < 0;
    final isPositive = profit > 0;
    final hasExpenses = plot.totalExpensesVnd > 0;
    final roiText = hasExpenses
        ? 'ROI ${plot.roiPercent >= 0 ? '+' : ''}${plot.roiPercent.toStringAsFixed(1)}%'
        : 'ROI 0.0%';

    final profitAccentColor = isNegative
        ? const Color(0xFFFFB4B4)
        : (isPositive ? PlantixTheme.liquidFoam : Colors.white);
    final profitBadgeBg = isNegative
        ? PlantixTheme.coral.withValues(alpha: 0.42)
        : (isPositive
            ? PlantixTheme.liquidEmerald.withValues(alpha: 0.36)
            : Colors.white.withValues(alpha: 0.16));
    final profitBadgeLabel = isNegative
        ? 'Đang lỗ'
        : (isPositive ? 'Có lãi' : 'Hòa vốn');

    return LiquidGlassSurface(
      key: const ValueKey<String>('season_journal_pnl_hero'),
      tone: LiquidGlassTone.deep,
      elevated: true,
      enableBlur: false,
      animate: false,
      showWaves: false,
      borderRadius: PlantixTheme.radiusCard,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PressToExpandText(
                      plot.name,
                      maxLines: 1,
                      expandOnTap: true,
                      sheetTitle: 'Tên mảnh vườn',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.25,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    PressToExpandText(
                      plot.locationLabel,
                      maxLines: 1,
                      expandOnTap: true,
                      sheetTitle: 'Vị trí mảnh vườn',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withValues(alpha: 0.82),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                key: const ValueKey<String>('journal_roi_badge'),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
                decoration: BoxDecoration(
                  color: profitBadgeBg,
                  borderRadius: BorderRadius.circular(PlantixTheme.radiusBadge),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.34),
                  ),
                ),
                child: SmoothMetricText(
                  roiText,
                  style: PlantixTheme.tabularValueStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
              border: Border.all(
                color: isNegative
                    ? const Color(0xFFFFB4B4).withValues(alpha: 0.45)
                    : Colors.white.withValues(alpha: 0.24),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'LÃI / LỖ THỰC TẾ',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: profitBadgeBg,
                        borderRadius: BorderRadius.circular(
                          PlantixTheme.radiusBadge,
                        ),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isNegative
                                ? Icons.trending_down_rounded
                                : (isPositive
                                    ? Icons.trending_up_rounded
                                    : Icons.horizontal_rule_rounded),
                            size: 13,
                            color: profitAccentColor,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            profitBadgeLabel,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: profitAccentColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: SmoothMetricText(
                    formatSeasonVnd(profit, showPlusSign: true),
                    key: const ValueKey<String>('journal_net_profit_value'),
                    style: PlantixTheme.tabularValueStyle(
                      fontSize: 25,
                      fontWeight: FontWeight.w900,
                      color: profitAccentColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildHeroMetricCell(
                  key: const ValueKey<String>('journal_total_revenue_value'),
                  label: 'Tổng Thu',
                  value: formatSeasonVnd(plot.totalRevenueVnd),
                  icon: Icons.south_west_rounded,
                  accent: PlantixTheme.liquidFoam,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildHeroMetricCell(
                  key: const ValueKey<String>('journal_total_expense_value'),
                  label: 'Tổng Chi',
                  value: formatSeasonVnd(plot.totalExpensesVnd),
                  icon: Icons.north_east_rounded,
                  accent: const Color(0xFFFDE68A),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildHeroMetricCell(
                  key: const ValueKey<String>('journal_total_yield_value'),
                  label: 'Sản lượng',
                  value: formatSeasonKg(plot.totalHarvestKg),
                  icon: Icons.scale_rounded,
                  accent: PlantixTheme.liquidSkyCrest,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeroMetricCell({
    required Key key,
    required String label,
    required String value,
    required IconData icon,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.22),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(icon, size: 12, color: accent),
              const SizedBox(width: 3),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white.withValues(alpha: 0.82),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: SmoothMetricText(
              value,
              key: key,
              style: PlantixTheme.tabularValueStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentControl(FarmPlot plot) {
    return Clay3DCard(
      borderRadius: PlantixTheme.radiusCard,
      padding: const EdgeInsets.all(5),
      child: Row(
        children: [
          Expanded(
            child: _buildSegmentTabButton(
              key: const ValueKey<String>('journal_tab_harvests'),
              label: 'Thu hoạch (${plot.harvests.length})',
              icon: Icons.eco_rounded,
              selected: _activeTab == 0,
              onTap: () => setState(() => _activeTab = 0),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: _buildSegmentTabButton(
              key: const ValueKey<String>('journal_tab_expenses'),
              label: 'Chi phí (${plot.expenses.length})',
              icon: Icons.payments_outlined,
              selected: _activeTab == 1,
              onTap: () => setState(() => _activeTab = 1),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSegmentTabButton({
    required Key key,
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      key: key,
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: PlantixTheme.fastSpringDuration,
        curve: PlantixTheme.smoothCurve,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? PlantixTheme.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(PlantixTheme.radiusControl),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? Colors.white : PlantixTheme.textSecondary,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: PressToExpandText(
                label,
                maxLines: 1,
                sheetTitle: 'Mục nhật ký mùa vụ',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : PlantixTheme.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHarvestSliver(BuildContext context, FarmPlot plot) {
    if (plot.harvests.isEmpty) {
      return SliverToBoxAdapter(
        child: Clay3DCard(
          key: const ValueKey<String>('journal_empty_harvests'),
          borderRadius: PlantixTheme.radiusCard,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: PlantixTheme.iconBadgeDecoration(
                  fill: PlantixTheme.healthyTint,
                  borderColor: PlantixTheme.primaryBorder,
                  radius: PlantixTheme.radiusControl,
                ),
                child: const Icon(
                  Icons.agriculture_rounded,
                  size: 26,
                  color: PlantixTheme.primary,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Chưa có đợt thu hoạch nào',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: PlantixTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                'Ghi lại sản lượng (kg) và giá bán từng đợt để hệ thống tự động tính tổng thu và lãi thực tế.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: PlantixTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SliverList.builder(
      itemCount: plot.harvests.length,
      itemBuilder: (_, index) {
        final isLast = index == plot.harvests.length - 1;
        return Padding(
          padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
          child: _buildHarvestCard(plot, plot.harvests[index]),
        );
      },
    );
  }

  Widget _buildHarvestCard(FarmPlot plot, HarvestLogEntry entry) {
    final bedLabel = _bedLabelForId(plot, entry.bedId);
    final gradeColors = _gradeColors(entry.qualityGrade);

    return Clay3DCard(
      key: ValueKey<String>('harvest_card_${entry.id}'),
      borderRadius: PlantixTheme.radiusCard,
      padding: const EdgeInsets.fromLTRB(13, 12, 10, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: PlantixTheme.iconBadgeDecoration(
              fill: PlantixTheme.healthyTint,
              borderColor: PlantixTheme.primaryBorder,
              radius: PlantixTheme.radiusControl,
            ),
            child: const Icon(
              Icons.eco_rounded,
              color: PlantixTheme.healthy,
              size: 20,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: PressToExpandText(
                        entry.cropName,
                        maxLines: 1,
                        expandOnTap: true,
                        sheetTitle: 'Nông sản thu hoạch',
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: PlantixTheme.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7.5,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: gradeColors.$1,
                        borderRadius: BorderRadius.circular(
                          PlantixTheme.radiusBadge,
                        ),
                        border: Border.all(
                          color: gradeColors.$2.withValues(alpha: 0.35),
                        ),
                      ),
                      child: PressToExpandText(
                        entry.qualityGrade,
                        maxLines: 1,
                        expandOnTap: true,
                        sheetTitle: 'Phân loại chất lượng',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: gradeColors.$2,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                PressToExpandText(
                  '${formatSeasonKg(entry.quantityKg)} × ${formatSeasonVnd(entry.unitPriceVnd)}/kg',
                  maxLines: 1,
                  expandOnTap: true,
                  sheetTitle: 'Sản lượng & Đơn giá',
                  style: PlantixTheme.tabularValueStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: PlantixTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 3),
                PressToExpandText(
                  [
                    _formatDateVi(entry.date),
                    if (bedLabel != null) bedLabel,
                  ].join(' · '),
                  maxLines: 1,
                  expandOnTap: true,
                  sheetTitle: 'Ngày thu hoạch & Luống cây',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: PlantixTheme.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (entry.note.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  PressToExpandText(
                    entry.note.trim(),
                    maxLines: 2,
                    expandOnTap: true,
                    sheetTitle: 'Ghi chú thu hoạch',
                    style: const TextStyle(
                      fontSize: 12,
                      color: PlantixTheme.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  '+${formatSeasonVnd(entry.revenueVnd)}',
                  style: PlantixTheme.tabularValueStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: PlantixTheme.healthy,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Tactile3DIconButton(
            key: ValueKey<String>('delete_harvest_${entry.id}'),
            icon: Icons.delete_outline_rounded,
            size: 34,
            iconSize: 18,
            lipHeight: 2.5,
            tooltip: 'Xóa đợt thu hoạch',
            customIconColor: PlantixTheme.coral,
            onPressed: () =>
                widget.farmController.removeHarvestFromActivePlot(entry.id),
          ),
        ],
      ),
    );
  }

  Widget _buildExpenseSliver(BuildContext context, FarmPlot plot) {
    if (plot.expenses.isEmpty) {
      return SliverToBoxAdapter(
        child: Clay3DCard(
          key: const ValueKey<String>('journal_empty_expenses'),
          borderRadius: PlantixTheme.radiusCard,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 26),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: PlantixTheme.iconBadgeDecoration(
                  fill: PlantixTheme.amberTint,
                  borderColor: const Color(0xFFF6D8A8),
                  radius: PlantixTheme.radiusControl,
                ),
                child: const Icon(
                  Icons.receipt_long_rounded,
                  size: 26,
                  color: PlantixTheme.amberText,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Chưa có khoản chi phí nào',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: PlantixTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                'Ghi lại tiền phân bón, thuốc BVTV, giống cây hoặc nhân công để theo dõi sát chi phí vụ mùa.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: PlantixTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SliverList.builder(
      itemCount: plot.expenses.length,
      itemBuilder: (_, index) {
        final isLast = index == plot.expenses.length - 1;
        return Padding(
          padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
          child: _buildExpenseCard(plot, plot.expenses[index]),
        );
      },
    );
  }

  Widget _buildExpenseCard(FarmPlot plot, SeasonExpenseEntry entry) {
    final style = _expenseCategoryStyle(entry.category);
    final bedLabel = _bedLabelForId(plot, entry.bedId);

    return Clay3DCard(
      key: ValueKey<String>('expense_card_${entry.id}'),
      borderRadius: PlantixTheme.radiusCard,
      padding: const EdgeInsets.fromLTRB(13, 12, 10, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: PlantixTheme.iconBadgeDecoration(
              fill: style.bg,
              borderColor: style.color.withValues(alpha: 0.24),
              radius: PlantixTheme.radiusControl,
            ),
            child: Icon(style.icon, color: style.color, size: 20),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: PressToExpandText(
                        entry.title,
                        maxLines: 1,
                        expandOnTap: true,
                        sheetTitle: 'Khoản chi phí',
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: PlantixTheme.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7.5,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: style.bg,
                        borderRadius: BorderRadius.circular(
                          PlantixTheme.radiusBadge,
                        ),
                        border: Border.all(
                          color: style.color.withValues(alpha: 0.25),
                        ),
                      ),
                      child: PressToExpandText(
                        entry.categoryLabelVi,
                        maxLines: 1,
                        expandOnTap: true,
                        sheetTitle: 'Nhóm chi phí',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: style.color,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                PressToExpandText(
                  [
                    _formatDateVi(entry.date),
                    if (bedLabel != null) bedLabel,
                  ].join(' · '),
                  maxLines: 1,
                  expandOnTap: true,
                  sheetTitle: 'Ngày chi & Luống cây',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: PlantixTheme.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (entry.note.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  PressToExpandText(
                    entry.note.trim(),
                    maxLines: 2,
                    expandOnTap: true,
                    sheetTitle: 'Ghi chú chi phí',
                    style: const TextStyle(
                      fontSize: 12,
                      color: PlantixTheme.textSecondary,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  '-${formatSeasonVnd(entry.amountVnd)}',
                  style: PlantixTheme.tabularValueStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: PlantixTheme.coral,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Tactile3DIconButton(
            key: ValueKey<String>('delete_expense_${entry.id}'),
            icon: Icons.delete_outline_rounded,
            size: 34,
            iconSize: 18,
            lipHeight: 2.5,
            tooltip: 'Xóa khoản chi phí',
            customIconColor: PlantixTheme.coral,
            onPressed: () =>
                widget.farmController.removeExpenseFromActivePlot(entry.id),
          ),
        ],
      ),
    );
  }

  String? _bedLabelForId(FarmPlot plot, String? bedId) {
    if (bedId == null || bedId.isEmpty) return null;
    for (final b in plot.beds) {
      if (b.id == bedId) {
        return b.bedName.trim().isNotEmpty ? b.bedName : b.cropNameVi;
      }
    }
    return null;
  }

  (Color, Color) _gradeColors(String grade) {
    switch (grade) {
      case 'Loại 1':
        return (PlantixTheme.healthyTint, PlantixTheme.healthy);
      case 'Loại 2':
        return (PlantixTheme.amberTint, PlantixTheme.amberText);
      default:
        return (PlantixTheme.skyTint, PlantixTheme.skyBlue);
    }
  }

  ({IconData icon, Color color, Color bg}) _expenseCategoryStyle(
    String category,
  ) {
    switch (SeasonExpenseEntry.normalizeCategory(category)) {
      case 'fertilizer':
        return (
          icon: Icons.spa_outlined,
          color: PlantixTheme.primary,
          bg: PlantixTheme.primaryTint,
        );
      case 'pesticide':
        return (
          icon: Icons.bug_report_outlined,
          color: PlantixTheme.coral,
          bg: PlantixTheme.coralTint,
        );
      case 'seed':
        return (
          icon: Icons.grass_rounded,
          color: PlantixTheme.soilOlive,
          bg: PlantixTheme.soilOliveTint,
        );
      case 'labor':
        return (
          icon: Icons.groups_outlined,
          color: PlantixTheme.skyBlue,
          bg: PlantixTheme.skyTint,
        );
      case 'other':
      default:
        return (
          icon: Icons.receipt_outlined,
          color: PlantixTheme.amberText,
          bg: PlantixTheme.amberTint,
        );
    }
  }

  void _openAddHarvestSheet(BuildContext context, FarmPlot plot) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: PlantixTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(PlantixTheme.radiusSheet),
        ),
      ),
      builder: (_) => _AddHarvestSheet(
        plot: plot,
        onSave: (entry) => widget.farmController.addHarvestToActivePlot(entry),
      ),
    );
  }

  void _openAddExpenseSheet(BuildContext context, FarmPlot plot) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: PlantixTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(PlantixTheme.radiusSheet),
        ),
      ),
      builder: (_) => _AddExpenseSheet(
        plot: plot,
        onSave: (entry) => widget.farmController.addExpenseToActivePlot(entry),
      ),
    );
  }
}

class _AddHarvestSheet extends StatefulWidget {
  final FarmPlot plot;
  final Future<void> Function(HarvestLogEntry entry) onSave;

  const _AddHarvestSheet({
    required this.plot,
    required this.onSave,
  });

  @override
  State<_AddHarvestSheet> createState() => _AddHarvestSheetState();
}

class _AddHarvestSheetState extends State<_AddHarvestSheet> {
  final TextEditingController _cropNameCtrl = TextEditingController();
  final TextEditingController _qtyCtrl = TextEditingController();
  final TextEditingController _priceCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();

  late String _selectedCropId;
  String? _selectedBedId;
  String _qualityGrade = 'Loại 1';
  String? _errorText;
  bool _saving = false;

  late final List<({String cropId, String cropName, String? bedId})>
      _cropChoices;

  @override
  void initState() {
    super.initState();
    final seen = <String>{};
    final choices = <({String cropId, String cropName, String? bedId})>[];
    for (final bed in widget.plot.beds) {
      if (seen.add(bed.cropId)) {
        choices.add((
          cropId: bed.cropId,
          cropName: bed.cropNameVi,
          bedId: bed.id,
        ));
      }
      for (final comp in bed.companionCrops) {
        if (seen.add(comp.cropId)) {
          choices.add((
            cropId: comp.cropId,
            cropName: comp.cropNameVi,
            bedId: bed.id,
          ));
        }
      }
    }
    _cropChoices = choices;
    if (_cropChoices.isNotEmpty) {
      _selectedCropId = _cropChoices.first.cropId;
      _selectedBedId = _cropChoices.first.bedId;
      _cropNameCtrl.text = _cropChoices.first.cropName;
    } else {
      _selectedCropId = 'custom';
    }
  }

  @override
  void dispose() {
    _cropNameCtrl.dispose();
    _qtyCtrl.dispose();
    _priceCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  double get _previewRevenue {
    final qty = _parseFlexibleNumber(_qtyCtrl.text) ?? 0.0;
    final price = _parseFlexibleNumber(_priceCtrl.text) ?? 0.0;
    if (qty <= 0 || price <= 0) return 0.0;
    return qty * price;
  }

  Future<void> _submit() async {
    final cropName = _cropNameCtrl.text.trim();
    final qty = _parseFlexibleNumber(_qtyCtrl.text);
    final price = _parseFlexibleNumber(_priceCtrl.text);

    if (cropName.isEmpty) {
      setState(() => _errorText = 'Vui lòng nhập tên nông sản thu hoạch.');
      return;
    }
    if (qty == null || qty <= 0) {
      setState(() => _errorText = 'Sản lượng (kg) phải lớn hơn 0.');
      return;
    }
    if (price == null || price <= 0) {
      setState(() => _errorText = 'Đơn giá bán (đ/kg) phải lớn hơn 0.');
      return;
    }

    setState(() {
      _saving = true;
      _errorText = null;
    });

    final entry = HarvestLogEntry(
      id: 'harv_${DateTime.now().microsecondsSinceEpoch}',
      cropId: _selectedCropId,
      cropName: cropName,
      quantityKg: qty,
      unitPriceVnd: price,
      date: DateTime.now(),
      qualityGrade: _qualityGrade,
      bedId: _selectedBedId,
      note: _noteCtrl.text.trim(),
    );

    await widget.onSave(entry);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      child: Padding(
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
              const SizedBox(height: 14),
              const Text(
                'Ghi đợt thu hoạch',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.25,
                  color: PlantixTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Cập nhật sản lượng và đơn giá bán để tính doanh thu thực tế.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: PlantixTheme.textMuted,
                ),
              ),
              if (_cropChoices.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _cropChoices.map((choice) {
                    final selected = _selectedCropId == choice.cropId &&
                        _cropNameCtrl.text.trim() == choice.cropName;
                    return Tactile3DPillChip(
                      label: choice.cropName,
                      selected: selected,
                      compact: true,
                      onTap: () {
                        setState(() {
                          _selectedCropId = choice.cropId;
                          _selectedBedId = choice.bedId;
                          _cropNameCtrl.text = choice.cropName;
                          _errorText = null;
                        });
                      },
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey<String>('harvest_crop_input'),
                controller: _cropNameCtrl,
                decoration: InputDecoration(
                  labelText: 'Tên cây / nông sản',
                  hintText: 'VD: Cà chua, Xà lách...',
                  prefixIcon: const Icon(Icons.eco_outlined),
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
                onChanged: (_) => setState(() => _errorText = null),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const ValueKey<String>('harvest_qty_input'),
                      controller: _qtyCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Sản lượng (kg)',
                        hintText: 'VD: 45',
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
                      onChanged: (_) => setState(() => _errorText = null),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      key: const ValueKey<String>('harvest_price_input'),
                      controller: _priceCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Đơn giá (đ/kg)',
                        hintText: 'VD: 25000',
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
                      onChanged: (_) => setState(() => _errorText = null),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Phân loại chất lượng',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: PlantixTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: HarvestLogEntry.validQualityGrades.map((grade) {
                  return Tactile3DPillChip(
                    label: grade,
                    selected: _qualityGrade == grade,
                    compact: true,
                    onTap: () => setState(() => _qualityGrade = grade),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Container(
                key: const ValueKey<String>('harvest_revenue_preview'),
                decoration: PlantixTheme.sageCardDecoration(
                  radius: PlantixTheme.radiusControl,
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                child: Row(
                  children: [
                    const Icon(
                      Icons.calculate_outlined,
                      size: 18,
                      color: PlantixTheme.primary,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Doanh thu dự kiến',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: PlantixTheme.primaryDark,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SmoothMetricText(
                      formatSeasonVnd(_previewRevenue),
                      style: PlantixTheme.tabularValueStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: PlantixTheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey<String>('harvest_note_input'),
                controller: _noteCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Ghi chú (không bắt buộc)',
                  hintText: 'VD: Bán tại thương lái chợ đầu mối',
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
              if (_errorText != null) ...[
                const SizedBox(height: 8),
                Text(
                  _errorText!,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: PlantixTheme.coral,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Tactile3DButton(
                key: const ValueKey<String>('harvest_save_btn'),
                label: 'Lưu đợt thu hoạch',
                icon: Icons.check_rounded,
                fullWidth: true,
                onPressed: _saving ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddExpenseSheet extends StatefulWidget {
  final FarmPlot plot;
  final Future<void> Function(SeasonExpenseEntry entry) onSave;

  const _AddExpenseSheet({
    required this.plot,
    required this.onSave,
  });

  @override
  State<_AddExpenseSheet> createState() => _AddExpenseSheetState();
}

class _AddExpenseSheetState extends State<_AddExpenseSheet> {
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _amountCtrl = TextEditingController();
  final TextEditingController _noteCtrl = TextEditingController();

  String _category = 'fertilizer';
  String? _selectedBedId;
  String? _errorText;
  bool _saving = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  double get _previewAmount => _parseFlexibleNumber(_amountCtrl.text) ?? 0.0;

  Future<void> _submit() async {
    final title = _titleCtrl.text.trim();
    final amount = _parseFlexibleNumber(_amountCtrl.text);

    if (title.isEmpty) {
      setState(() => _errorText = 'Vui lòng nhập tên khoản chi phí.');
      return;
    }
    if (amount == null || amount <= 0) {
      setState(() => _errorText = 'Số tiền chi (VNĐ) phải lớn hơn 0.');
      return;
    }

    setState(() {
      _saving = true;
      _errorText = null;
    });

    final entry = SeasonExpenseEntry(
      id: 'exp_${DateTime.now().microsecondsSinceEpoch}',
      category: _category,
      title: title,
      amountVnd: amount,
      date: DateTime.now(),
      bedId: _selectedBedId,
      note: _noteCtrl.text.trim(),
    );

    await widget.onSave(entry);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      child: Padding(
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
              const SizedBox(height: 14),
              const Text(
                'Ghi khoản chi phí',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.25,
                  color: PlantixTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Chọn nhóm vật tư và nhập số tiền thực chi cho mảnh vườn.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: PlantixTheme.textMuted,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: SeasonExpenseEntry.validCategories.map((cat) {
                  return Tactile3DPillChip(
                    key: ValueKey<String>('expense_cat_$cat'),
                    label: SeasonExpenseEntry.labelForCategory(cat),
                    selected: _category == cat,
                    compact: true,
                    onTap: () => setState(() => _category = cat),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const ValueKey<String>('expense_title_input'),
                controller: _titleCtrl,
                decoration: InputDecoration(
                  labelText: 'Tên khoản chi',
                  hintText: 'VD: Phân NPK 20-20-15 (2 bao)',
                  prefixIcon: const Icon(Icons.edit_note_rounded),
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
                onChanged: (_) => setState(() => _errorText = null),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey<String>('expense_amount_input'),
                controller: _amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Số tiền (VNĐ)',
                  hintText: 'VD: 450000',
                  prefixIcon: const Icon(Icons.payments_outlined),
                  suffixText: 'đ',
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
                onChanged: (_) => setState(() => _errorText = null),
              ),
              if (_previewAmount > 0) ...[
                const SizedBox(height: 8),
                Text(
                  'Số tiền ghi nhận: ${formatSeasonVnd(_previewAmount)}',
                  style: PlantixTheme.tabularValueStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: PlantixTheme.amberText,
                  ),
                ),
              ],
              if (widget.plot.beds.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text(
                  'Áp dụng cho luống (tùy chọn)',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: PlantixTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Tactile3DPillChip(
                      label: 'Toàn vườn',
                      selected: _selectedBedId == null,
                      compact: true,
                      onTap: () => setState(() => _selectedBedId = null),
                    ),
                    ...widget.plot.beds.map((bed) {
                      return Tactile3DPillChip(
                        label: bed.cropNameVi,
                        selected: _selectedBedId == bed.id,
                        compact: true,
                        onTap: () => setState(() => _selectedBedId = bed.id),
                      );
                    }),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey<String>('expense_note_input'),
                controller: _noteCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: 'Ghi chú (không bắt buộc)',
                  hintText: 'VD: Mua tại đại lý vật tư nông nghiệp',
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
              if (_errorText != null) ...[
                const SizedBox(height: 8),
                Text(
                  _errorText!,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: PlantixTheme.coral,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Tactile3DButton(
                key: const ValueKey<String>('expense_save_btn'),
                label: 'Lưu khoản chi phí',
                icon: Icons.check_rounded,
                fullWidth: true,
                onPressed: _saving ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Mở hộp thoại Sao lưu / Khôi phục JSON 100% ngoại tuyến dùng chung cho
/// `SeasonJournalScreen` và `ProfileTab`.
Future<void> showJsonBackupRestoreSheet(
  BuildContext context, {
  required FarmPlotController farmController,
  AppBackupService backupService = const AppBackupService(),
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: PlantixTheme.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(PlantixTheme.radiusSheet),
      ),
    ),
    builder: (_) => _JsonBackupRestoreSheet(
      farmController: farmController,
      backupService: backupService,
      parentContext: context,
    ),
  );
}

class _JsonBackupRestoreSheet extends StatefulWidget {
  final FarmPlotController farmController;
  final AppBackupService backupService;
  final BuildContext parentContext;

  const _JsonBackupRestoreSheet({
    required this.farmController,
    required this.backupService,
    required this.parentContext,
  });

  @override
  State<_JsonBackupRestoreSheet> createState() =>
      _JsonBackupRestoreSheetState();
}

class _JsonBackupRestoreSheetState extends State<_JsonBackupRestoreSheet> {
  final TextEditingController _pasteCtrl = TextEditingController();
  String? _exportedJson;
  bool _loadingExport = true;
  bool _restoring = false;
  bool _copied = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _loadExport();
  }

  @override
  void dispose() {
    _pasteCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadExport() async {
    try {
      final jsonStr = await widget.backupService.exportBackupJson(
        farmController: widget.farmController,
      );
      if (!mounted) return;
      setState(() {
        _exportedJson = jsonStr;
        _loadingExport = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingExport = false;
        _errorText = 'Không thể tạo bản sao lưu JSON: $e';
      });
    }
  }

  Future<void> _copyExportJson() async {
    final jsonStr = _exportedJson;
    if (jsonStr == null || jsonStr.isEmpty) return;
    final messenger = ScaffoldMessenger.maybeOf(widget.parentContext);
    await Clipboard.setData(ClipboardData(text: jsonStr));
    if (!mounted) return;
    setState(() => _copied = true);
    messenger?.showSnackBar(
      const SnackBar(
        content: Text('Đã sao chép bản sao lưu JSON vào bộ nhớ tạm.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    if (!mounted) return;
    if (text.trim().isEmpty) {
      setState(() => _errorText = 'Bộ nhớ tạm đang trống.');
      return;
    }
    setState(() {
      _pasteCtrl.text = text;
      _errorText = null;
    });
  }

  Future<void> _confirmAndRestore() async {
    final raw = _pasteCtrl.text.trim();
    if (raw.isEmpty) {
      setState(() {
        _errorText = 'Vui lòng dán chuỗi JSON sao lưu trước khi khôi phục.';
      });
      return;
    }

    final messenger = ScaffoldMessenger.maybeOf(widget.parentContext);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(PlantixTheme.radiusCard),
          ),
          title: const Text(
            'Khôi phục dữ liệu từ JSON?',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
          ),
          content: const Text(
            'Danh sách mảnh vườn, nhật ký thu hoạch, chi phí và dữ liệu cá nhân hiện tại sẽ được thay thế bằng bản sao lưu này.',
            style: TextStyle(fontSize: 13.5, height: 1.4),
          ),
          actions: [
            Tactile3DButton(
              label: 'Hủy',
              variant: TactileButtonVariant.surface,
              compact: true,
              onPressed: () => Navigator.of(dialogCtx).pop(false),
            ),
            Tactile3DButton(
              key: const ValueKey<String>('backup_confirm_restore_btn'),
              label: 'Khôi phục ngay',
              compact: true,
              onPressed: () => Navigator.of(dialogCtx).pop(true),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _restoring = true;
      _errorText = null;
    });

    try {
      final summary = await widget.backupService.importBackupJson(
        rawJson: raw,
        farmController: widget.farmController,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      messenger?.showSnackBar(
        SnackBar(
          content: Text(summary.toSummaryVi()),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
        ),
      );
    } on FormatException catch (e) {
      if (!mounted) return;
      setState(() {
        _restoring = false;
        _errorText = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _restoring = false;
        _errorText = 'Khôi phục thất bại: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final plots = widget.farmController.plots;
    final totalHarvests =
        plots.fold<int>(0, (sum, p) => sum + p.harvests.length);
    final totalExpenses =
        plots.fold<int>(0, (sum, p) => sum + p.expenses.length);

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      child: Padding(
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
              const SizedBox(height: 14),
              const Text(
                'Sao lưu & Khôi phục JSON',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.25,
                  color: PlantixTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                '100% ngoại tuyến — sao chép dữ liệu mảnh vườn, nhật ký mùa vụ và sổ tay sang thiết bị khác.',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.35,
                  color: PlantixTheme.textMuted,
                ),
              ),
              const SizedBox(height: 14),

              // Export Section
              Container(
                decoration: PlantixTheme.sageCardDecoration(
                  radius: PlantixTheme.radiusControl,
                ),
                padding: const EdgeInsets.all(13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.file_upload_outlined,
                          size: 18,
                          color: PlantixTheme.primary,
                        ),
                        SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            'Bản sao lưu hiện tại (Schema v1)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: PlantixTheme.primaryDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${plots.length} mảnh vườn · $totalHarvests thu hoạch · $totalExpenses chi phí',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: PlantixTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (_loadingExport)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 8),
                        child: Center(
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      )
                    else
                      Tactile3DButton(
                        key: const ValueKey<String>('backup_copy_json_btn'),
                        label: _copied
                            ? 'Đã sao chép JSON'
                            : 'Sao chép JSON sao lưu',
                        icon: _copied
                            ? Icons.check_circle_outline_rounded
                            : Icons.copy_rounded,
                        variant: TactileButtonVariant.primary,
                        compact: true,
                        fullWidth: true,
                        onPressed: _copyExportJson,
                      ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Restore Section
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Khôi phục từ chuỗi JSON',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: PlantixTheme.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Tactile3DButton(
                    key: const ValueKey<String>('backup_paste_clipboard_btn'),
                    label: 'Dán',
                    icon: Icons.content_paste_rounded,
                    variant: TactileButtonVariant.tonal,
                    compact: true,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    onPressed: _pasteFromClipboard,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                key: const ValueKey<String>('backup_paste_input'),
                controller: _pasteCtrl,
                maxLines: 4,
                style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                decoration: InputDecoration(
                  hintText: 'Dán chuỗi JSON đã sao lưu tại đây...',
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
                  if (_errorText != null) setState(() => _errorText = null);
                },
              ),
              if (_errorText != null) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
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
                    _errorText!,
                    key: const ValueKey<String>('backup_error_text'),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: PlantixTheme.coralText,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Tactile3DButton(
                key: const ValueKey<String>('backup_restore_btn'),
                label: _restoring ? 'Đang khôi phục...' : 'Khôi phục dữ liệu',
                icon: Icons.restore_rounded,
                variant: TactileButtonVariant.surface,
                fullWidth: true,
                onPressed: _restoring ? null : _confirmAndRestore,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
