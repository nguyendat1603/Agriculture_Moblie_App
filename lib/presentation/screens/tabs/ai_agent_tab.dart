import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../core/utils/voice_assistant_helper.dart';
import '../../../data/models/farm_plot_models.dart';
import '../../../domain/entities/optimization_result.dart';
import '../../../domain/services/agri_ai_agent_service.dart';
import '../../state/agri_library_controller.dart';
import '../../state/farm_plot_controller.dart';

enum _ConfirmationStatus { pending, confirmed, cancelled }

class _AiChatMessage {
  final String id;
  final bool isUser;
  final String text;
  final DateTime timestamp;
  final List<AiExecutedAction> executedActions;
  final AiPendingConfirmation? pendingConfirmation;

  const _AiChatMessage({
    required this.id,
    required this.isUser,
    required this.text,
    required this.timestamp,
    this.executedActions = const [],
    this.pendingConfirmation,
  });
}

class _TimeBlockOption {
  final int index;
  final String label;
  final IconData icon;

  const _TimeBlockOption({
    required this.index,
    required this.label,
    required this.icon,
  });
}

/// Tab 2: Trợ lý AI Nông học (Enfarm-style Smart Agronomy AI Agent).
/// Kết nối trực tiếp với [AgriAiAgentService], [FarmPlotController] và [AgriLibraryController].
class AiAgentTab extends StatefulWidget {
  final FarmPlotController farmController;
  final AgriLibraryController library;

  const AiAgentTab({
    super.key,
    required this.farmController,
    required this.library,
  });

  @override
  State<AiAgentTab> createState() => _AiAgentTabState();
}

class _AiAgentTabState extends State<AiAgentTab>
    with SingleTickerProviderStateMixin {
  static const List<_TimeBlockOption> _timeBlocks = [
    _TimeBlockOption(
      index: 1,
      label: 'Khối 1 Sáng',
      icon: Icons.wb_twilight_rounded,
    ),
    _TimeBlockOption(
      index: 2,
      label: 'Khối 2 Trưa',
      icon: Icons.wb_sunny_rounded,
    ),
    _TimeBlockOption(
      index: 3,
      label: 'Khối 3 Chiều',
      icon: Icons.wb_cloudy_rounded,
    ),
    _TimeBlockOption(
      index: 4,
      label: 'Khối 4 Đêm',
      icon: Icons.nights_stay_rounded,
    ),
  ];

  static const List<String> _quickQuestions = [
    'Nay tưới rồi',
    'Mới bón phân xong',
    'Hôm nay cần làm gì?',
    'Bón phân gì hôm nay?',
    'Pha pH/EC chung?',
  ];

  final AgriAiAgentService _aiService = const AgriAiAgentService();
  final VoiceAssistantHelper _voiceHelper = VoiceAssistantHelper();
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  late final AnimationController _micPulseController;
  late int _selectedTimeBlock;
  bool _isSummaryExpanded = true;
  bool _isSending = false;
  final List<_AiChatMessage> _messages = [];
  final Set<String> _undoneActionIds = <String>{};
  final Map<String, _ConfirmationStatus> _confirmationStatuses =
      <String, _ConfirmationStatus>{};

  @override
  void initState() {
    super.initState();
    _selectedTimeBlock = AgriAiAgentService.detectCurrentTimeBlock();
    _micPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _voiceHelper.addListener(_onVoiceStateChanged);
    _messages.add(
      _AiChatMessage(
        id: 'welcome',
        isUser: false,
        text:
            'Chào nhà nông! Tôi là Trợ lý AI Nông học Mầm Xanh. '
            'Bạn có thể bấm micro để nói hoặc nhắn nhanh như "Nay tưới rồi", "Mới bón phân xong", "Thêm 20 cây cà chua" để tôi cập nhật vườn ngay lập tức.',
        timestamp: DateTime.now(),
      ),
    );
  }

  void _onVoiceStateChanged() {
    if (!mounted) return;
    if (_voiceHelper.isListening) {
      if (!_micPulseController.isAnimating) {
        _micPulseController.repeat(reverse: true);
      }
    } else {
      if (_micPulseController.isAnimating || _micPulseController.value != 0) {
        _micPulseController.stop();
        _micPulseController.reset();
      }
    }
  }

  @override
  void dispose() {
    _voiceHelper.removeListener(_onVoiceStateChanged);
    _voiceHelper.dispose();
    _micPulseController.dispose();
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage(String rawText, FarmPlot? activePlot) async {
    final text = rawText.trim();
    if (text.isEmpty || _isSending) return;

    if (_voiceHelper.isListening) {
      await _voiceHelper.stopListening();
    }

    _inputController.clear();

    final now = DateTime.now();
    final userMsg = _AiChatMessage(
      id: 'u_${now.microsecondsSinceEpoch}',
      isUser: true,
      text: text,
      timestamp: now,
    );

    setState(() {
      _isSending = true;
      _messages.add(userMsg);
    });
    _scrollToBottom();

    try {
      final AiAgentResponse response;
      if (activePlot == null) {
        response = const AiAgentResponse(
          replyText:
              'Hiện chưa có mảnh vườn nào được chọn. Hãy tạo hoặc chọn một mảnh vườn ở tab Trang trại để tôi phân tích và cập nhật giúp bạn nhé!',
        );
      } else {
        response = await _aiService.processUserMessage(
          message: text,
          plot: activePlot,
          farmController: widget.farmController,
          library: widget.library,
          weather: widget.farmController.activeWeather,
          timeBlockIndex: _selectedTimeBlock,
          onChangeTimeBlock: (blockIndex) {
            if (mounted && blockIndex >= 1 && blockIndex <= 4) {
              setState(() {
                _selectedTimeBlock = blockIndex;
              });
            }
          },
        );
      }

      if (!mounted) return;
      final aiMsgId = 'a_${DateTime.now().microsecondsSinceEpoch}';
      final aiMsg = _AiChatMessage(
        id: aiMsgId,
        isUser: false,
        text: response.replyText,
        timestamp: DateTime.now(),
        executedActions: response.executedActions,
        pendingConfirmation: response.pendingConfirmation,
      );

      setState(() {
        _messages.add(aiMsg);
        if (response.pendingConfirmation != null) {
          _confirmationStatuses[aiMsgId] = _ConfirmationStatus.pending;
        }
        _isSending = false;
      });
      _scrollToBottom();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _messages.add(
          _AiChatMessage(
            id: 'a_${DateTime.now().microsecondsSinceEpoch}',
            isUser: false,
            text:
                'Xin lỗi, đã có lỗi nhỏ khi xử lý yêu cầu. Bạn vui lòng thử lại nhé.',
            timestamp: DateTime.now(),
          ),
        );
        _isSending = false;
      });
      _scrollToBottom();
    }
  }

  Future<void> _toggleVoiceInput() async {
    if (_voiceHelper.isListening) {
      await _voiceHelper.stopListening();
      return;
    }

    final started = await _voiceHelper.startListening(
      onResult: (words) {
        if (!mounted) return;
        _inputController.value = TextEditingValue(
          text: words,
          selection: TextSelection.collapsed(offset: words.length),
        );
      },
      onDone: () {
        if (!mounted) return;
        setState(() {});
      },
    );

    if (!started && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Không thể bật micro. Hãy cấp quyền ghi âm hoặc nhập bằng bàn phím.',
          ),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _handleUndoAction(AiExecutedAction action) async {
    if (_undoneActionIds.contains(action.actionId)) return;
    await action.undo();
    if (!mounted) return;
    setState(() {
      _undoneActionIds.add(action.actionId);
    });
  }

  Future<void> _handleConfirmAction(
    String msgId,
    AiPendingConfirmation confirmation,
  ) async {
    if (_confirmationStatuses[msgId] != _ConfirmationStatus.pending) return;
    await confirmation.onConfirm();
    if (!mounted) return;
    setState(() {
      _confirmationStatuses[msgId] = _ConfirmationStatus.confirmed;
    });
  }

  void _handleCancelConfirmation(String msgId) {
    if (_confirmationStatuses[msgId] != _ConfirmationStatus.pending) return;
    setState(() {
      _confirmationStatuses[msgId] = _ConfirmationStatus.cancelled;
    });
  }

  String _formatMass(double grams) {
    if (grams >= 1000) {
      return '${(grams / 1000).toStringAsFixed(2)} kg';
    }
    return '${grams.toStringAsFixed(0)} g';
  }

  String _formatTime(DateTime dt) {
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        widget.farmController,
        widget.library,
        _voiceHelper,
      ]),
      builder: (context, _) {
        final plots = widget.farmController.plots;
        final activePlot = widget.farmController.activePlot;
        final weather = widget.farmController.activeWeather;

        final AiFarmReport? report = activePlot != null
            ? _aiService.analyzePlot(
                plot: activePlot,
                library: widget.library,
                weather: weather,
                timeBlockIndex: _selectedTimeBlock,
              )
            : null;

        return SafeArea(
          bottom: false,
          child: ColoredBox(
            color: PlantixTheme.background,
            child: Column(
              children: [
                _buildTopHeader(plots, activePlot),
                Expanded(
                  child: ListView(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
                    children: [
                      if (activePlot == null || report == null)
                        _buildEmptyPlotCard()
                      else
                        _buildPrescriptionSummaryCard(activePlot, report),
                      const SizedBox(height: 18),
                      _buildChatSectionHeader(),
                      const SizedBox(height: 10),
                      for (final msg in _messages) _buildChatBubble(msg),
                    ],
                  ),
                ),
                _buildQuickQuestionsStrip(activePlot),
                if (_voiceHelper.isListening) _buildListeningBanner(),
                _buildStickyInputBar(activePlot),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTopHeader(List<FarmPlot> plots, FarmPlot? activePlot) {
    return Container(
      decoration: const BoxDecoration(
        color: PlantixTheme.surface,
        border: Border(
          bottom: BorderSide(color: PlantixTheme.border, width: 1),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Trợ lý AI Nông học',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 19.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.35,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
              ),
              if (plots.isNotEmpty && activePlot != null) ...[
                const SizedBox(width: 10),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: PlantixTheme.surfaceSubtle,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: PlantixTheme.border),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: activePlot.id,
                        isDense: true,
                        isExpanded: true,
                        dropdownColor: PlantixTheme.surface,
                        icon: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: PlantixTheme.textSecondary,
                          size: 18,
                        ),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: PlantixTheme.textPrimary,
                        ),
                        items: plots
                            .map(
                              (p) => DropdownMenuItem<String>(
                                value: p.id,
                                child: Text(
                                  p.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (id) {
                          if (id != null) {
                            widget.farmController.selectPlot(id);
                          }
                        },
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _timeBlocks.map((tb) {
                final selected = tb.index == _selectedTimeBlock;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    selected: selected,
                    showCheckmark: false,
                    avatar: Icon(
                      tb.icon,
                      size: 14,
                      color: selected
                          ? Colors.white
                          : PlantixTheme.textMuted,
                    ),
                    label: Text(tb.label),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      color: selected
                          ? Colors.white
                          : PlantixTheme.textSecondary,
                    ),
                    selectedColor: PlantixTheme.primary,
                    backgroundColor: PlantixTheme.surface,
                    side: BorderSide(
                      color: selected
                          ? PlantixTheme.primary
                          : PlantixTheme.border,
                    ),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) {
                      setState(() {
                        _selectedTimeBlock = tb.index;
                      });
                    },
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyPlotCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: PlantixTheme.cardDecoration(radius: 18),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.agriculture_outlined,
            color: PlantixTheme.textMuted,
            size: 22,
          ),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Chưa có mảnh vườn nào. Hãy thêm mảnh vườn ở tab Trang trại để AI lập phác đồ dinh dưỡng tự động.',
              style: TextStyle(
                fontSize: 13.5,
                color: PlantixTheme.textSecondary,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrescriptionSummaryCard(FarmPlot plot, AiFarmReport report) {
    final opt = report.optimizationResult;
    final hasBurnDanger = opt.bedEvaluations.any(
      (b) =>
          b.safetyStatus == RootSafetyStatus.rootBurnDanger ||
          b.safetyStatus == RootSafetyStatus.nutrientLockoutDanger,
    );

    final Color statusDotColor;
    if (opt.isNightShutdown) {
      statusDotColor = PlantixTheme.skyBlue;
    } else if (hasBurnDanger) {
      statusDotColor = PlantixTheme.coral;
    } else {
      statusDotColor = PlantixTheme.primary;
    }

    final topFertilizers = report.fertilizerRecommendations.take(3).toList();

    return Container(
      decoration: PlantixTheme.cardDecoration(radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.vertical(
              top: const Radius.circular(18),
              bottom: Radius.circular(_isSummaryExpanded ? 0 : 18),
            ),
            onTap: () {
              setState(() {
                _isSummaryExpanded = !_isSummaryExpanded;
              });
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Phác đồ AI tự động',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                            color: PlantixTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${report.timeBlock.name} • ${plot.beds.length} luống • ${report.totalPlants} cây',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: PlantixTheme.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    _isSummaryExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 20,
                    color: PlantixTheme.textMuted,
                  ),
                ],
              ),
            ),
          ),
          if (_isSummaryExpanded) ...[
            const Divider(height: 1, color: PlantixTheme.border),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Optimal Transport (pH x*, EC y*) calm metric strip
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: PlantixTheme.surfaceSubtle,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: IntrinsicHeight(
                      child: Row(
                        children: [
                          Expanded(
                            child: _buildMetricCell(
                              label: 'pH tối ưu (x*)',
                              value: opt.isNightShutdown
                                  ? 'Ngắt van'
                                  : opt.singleBarycenter.ph.toStringAsFixed(2),
                              valueColor: opt.isNightShutdown
                                  ? PlantixTheme.textMuted
                                  : PlantixTheme.primary,
                            ),
                          ),
                          const VerticalDivider(
                            width: 24,
                            thickness: 1,
                            color: PlantixTheme.border,
                          ),
                          Expanded(
                            child: _buildMetricCell(
                              label: 'EC tối ưu (y*)',
                              value: opt.isNightShutdown
                                  ? '0.00 mS/cm'
                                  : '${opt.singleBarycenter.ec.toStringAsFixed(2)} mS/cm',
                              valueColor: opt.isNightShutdown
                                  ? PlantixTheme.textMuted
                                  : PlantixTheme.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        margin: const EdgeInsets.only(top: 5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: statusDotColor,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '${opt.activeModeBadge}: ',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: PlantixTheme.textPrimary,
                                ),
                              ),
                              TextSpan(
                                text: opt.plantixAdvisoryTitle,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w500,
                                  color: PlantixTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                          style: const TextStyle(
                            fontSize: 12.5,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),
                  const Divider(height: 1, color: PlantixTheme.border),
                  const SizedBox(height: 12),

                  // 2. Total N / P2O5 / K2O / Hữu cơ editorial strip
                  const Text(
                    'Tổng nhu cầu dinh dưỡng',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: PlantixTheme.textMuted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: PlantixTheme.surfaceSubtle,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: IntrinsicHeight(
                      child: Row(
                        children: [
                          Expanded(
                            child: _buildNpkCell(
                              'Đạm (N)',
                              _formatMass(report.totalNGrams),
                            ),
                          ),
                          const VerticalDivider(
                            width: 1,
                            thickness: 1,
                            color: PlantixTheme.border,
                          ),
                          Expanded(
                            child: _buildNpkCell(
                              'Lân (P₂O₅)',
                              _formatMass(report.totalPGrams),
                            ),
                          ),
                          const VerticalDivider(
                            width: 1,
                            thickness: 1,
                            color: PlantixTheme.border,
                          ),
                          Expanded(
                            child: _buildNpkCell(
                              'Kali (K₂O)',
                              _formatMass(report.totalKGrams),
                            ),
                          ),
                          const VerticalDivider(
                            width: 1,
                            thickness: 1,
                            color: PlantixTheme.border,
                          ),
                          Expanded(
                            child: _buildNpkCell(
                              'Hữu cơ',
                              _formatMass(report.totalOrganicGrams),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 3. Top VN market fertilizer doses (clean hairline rows)
                  if (topFertilizers.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    const Divider(height: 1, color: PlantixTheme.border),
                    const SizedBox(height: 12),
                    const Text(
                      'Gợi ý phân bón thị trường VN',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: PlantixTheme.textMuted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    for (int i = 0; i < topFertilizers.length; i++) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                topFertilizers[i].fertilizer.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: PlantixTheme.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text(
                              _formatMass(topFertilizers[i].recommendedGrams),
                              style: PlantixTheme.tabularValueStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: PlantixTheme.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (i < topFertilizers.length - 1)
                        const Divider(height: 1, color: PlantixTheme.border),
                    ],
                  ],

                  // 4. Clean conflict & weather lines
                  if (report.compatibilityAlerts.isNotEmpty ||
                      report.weatherAlerts.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    const Divider(height: 1, color: PlantixTheme.border),
                    const SizedBox(height: 10),
                    for (final alert in report.compatibilityAlerts.take(2))
                      _buildEditorialAlertLine(
                        icon: alert.severity == 'warning'
                            ? Icons.warning_amber_rounded
                            : Icons.check_circle_outline_rounded,
                        iconColor: alert.severity == 'warning'
                            ? PlantixTheme.amber
                            : PlantixTheme.primary,
                        text: '${alert.title}: ${alert.detail}',
                      ),
                    for (final wAlert in report.weatherAlerts.take(2))
                      _buildEditorialAlertLine(
                        icon: Icons.cloud_outlined,
                        iconColor: PlantixTheme.amber,
                        text: wAlert,
                      ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMetricCell({
    required String label,
    required String value,
    required Color valueColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: PlantixTheme.textMuted,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: PlantixTheme.tabularValueStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w800,
            color: valueColor,
          ),
        ),
      ],
    );
  }

  Widget _buildNpkCell(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: PlantixTheme.textMuted,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: PlantixTheme.tabularValueStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: PlantixTheme.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEditorialAlertLine({
    required IconData icon,
    required Color iconColor,
    required String text,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 15, color: iconColor),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: PlantixTheme.textSecondary,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChatSectionHeader() {
    return const Row(
      children: [
        Expanded(
          child: Text(
            'Hỏi đáp trực tiếp với Trợ lý AI',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: PlantixTheme.textMuted,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildChatBubble(_AiChatMessage msg) {
    if (msg.isUser) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12, left: 48),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: const BoxDecoration(
                color: PlantixTheme.primary,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(18),
                  topRight: Radius.circular(18),
                  bottomLeft: Radius.circular(18),
                  bottomRight: Radius.circular(4),
                ),
              ),
              child: Text(
                msg.text,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                  height: 1.45,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _formatTime(msg.timestamp),
              style: const TextStyle(
                fontSize: 10.5,
                color: PlantixTheme.textMuted,
              ),
            ),
          ],
        ),
      );
    }

    final isSpeakingThis =
        _voiceHelper.isSpeaking && _voiceHelper.speakingMessageId == msg.id;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14, right: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: PlantixTheme.surface,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(4),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(18),
              ),
              border: Border.all(color: PlantixTheme.border, width: 1),
            ),
            child: Text(
              msg.text,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w400,
                color: PlantixTheme.textPrimary,
                height: 1.48,
              ),
            ),
          ),
          if (msg.executedActions.isNotEmpty) ...[
            const SizedBox(height: 6),
            for (final action in msg.executedActions)
              _buildExecutedActionCard(action),
          ],
          if (msg.pendingConfirmation != null) ...[
            const SizedBox(height: 6),
            _buildConfirmationCard(msg.id, msg.pendingConfirmation!),
          ],
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Trợ lý AI • ${_formatTime(msg.timestamp)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: PlantixTheme.textMuted,
                  ),
                ),
              ),
              Tooltip(
                message: isSpeakingThis ? 'Dừng đọc' : 'Nghe câu trả lời',
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    if (isSpeakingThis) {
                      _voiceHelper.stopSpeaking();
                    } else {
                      _voiceHelper.speak(msg.id, msg.text);
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    child: Icon(
                      isSpeakingThis
                          ? Icons.stop_circle_outlined
                          : Icons.volume_up_outlined,
                      size: 17,
                      color: isSpeakingThis
                          ? PlantixTheme.coral
                          : PlantixTheme.textMuted,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildExecutedActionCard(AiExecutedAction action) {
    final isUndone = _undoneActionIds.contains(action.actionId);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: isUndone ? PlantixTheme.surfaceSubtle : PlantixTheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: PlantixTheme.border),
      ),
      child: Row(
        children: [
          Icon(
            isUndone
                ? Icons.undo_rounded
                : Icons.check_circle_outline_rounded,
            size: 16,
            color: isUndone ? PlantixTheme.textMuted : PlantixTheme.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isUndone ? 'Đã hoàn tác: ${action.label}' : action.label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: isUndone
                    ? PlantixTheme.textMuted
                    : PlantixTheme.textPrimary,
                decoration: isUndone ? TextDecoration.lineThrough : null,
              ),
            ),
          ),
          if (!isUndone) ...[
            const SizedBox(width: 8),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => _handleUndoAction(action),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: PlantixTheme.surfaceSubtle,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'Hoàn tác',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: PlantixTheme.primary,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildConfirmationCard(String msgId, AiPendingConfirmation conf) {
    final status = _confirmationStatuses[msgId] ?? _ConfirmationStatus.pending;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: PlantixTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: PlantixTheme.coral.withValues(alpha: 0.32),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                size: 16,
                color: PlantixTheme.coral,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  conf.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            conf.detail,
            style: const TextStyle(
              fontSize: 12.5,
              color: PlantixTheme.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 10),
          if (status == _ConfirmationStatus.pending)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: PlantixTheme.textPrimary,
                      backgroundColor: PlantixTheme.surface,
                      side: const BorderSide(color: PlantixTheme.border),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 8,
                      ),
                      minimumSize: const Size(0, 36),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () => _handleCancelConfirmation(msgId),
                    child: const Text(
                      'Hủy',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: PlantixTheme.coral,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 8,
                      ),
                      minimumSize: const Size(0, 36),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () => _handleConfirmAction(msgId, conf),
                    child: Text(
                      conf.confirmLabel.isNotEmpty
                          ? conf.confirmLabel
                          : 'Xác nhận xóa',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                Icon(
                  status == _ConfirmationStatus.confirmed
                      ? Icons.delete_outline_rounded
                      : Icons.cancel_outlined,
                  size: 15,
                  color: PlantixTheme.textMuted,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    status == _ConfirmationStatus.confirmed
                        ? 'Đã xác nhận xóa thành công.'
                        : 'Đã hủy thao tác xóa.',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: PlantixTheme.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildQuickQuestionsStrip(FarmPlot? activePlot) {
    return Container(
      width: double.infinity,
      color: PlantixTheme.background,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: _quickQuestions.map((q) {
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ActionChip(
                label: Text(q),
                labelStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: PlantixTheme.textSecondary,
                ),
                backgroundColor: PlantixTheme.surface,
                side: const BorderSide(color: PlantixTheme.border),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
                onPressed: () => _sendMessage(q, activePlot),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildListeningBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      decoration: const BoxDecoration(
        color: PlantixTheme.surface,
        border: Border(
          top: BorderSide(color: PlantixTheme.border, width: 1),
        ),
      ),
      child: Row(
        children: [
          AnimatedBuilder(
            animation: _micPulseController,
            builder: (context, _) {
              return Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: PlantixTheme.coral.withValues(
                    alpha: 0.4 + (_micPulseController.value * 0.6),
                  ),
                ),
              );
            },
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Đang nghe... Hãy nói lệnh bằng tiếng Việt',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: PlantixTheme.coralText,
              ),
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: _voiceHelper.stopListening,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Text(
                'Dừng',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: PlantixTheme.coral,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStickyInputBar(FarmPlot? activePlot) {
    final isListening = _voiceHelper.isListening;

    return Container(
      decoration: const BoxDecoration(
        color: PlantixTheme.surface,
        border: Border(
          top: BorderSide(color: PlantixTheme.border, width: 1),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      child: Row(
        children: [
          Tooltip(
            message: isListening ? 'Dừng ghi âm' : 'Nói bằng giọng nói',
            child: AnimatedBuilder(
              animation: _micPulseController,
              builder: (context, child) {
                final scale = isListening
                    ? 1.0 + (_micPulseController.value * 0.06)
                    : 1.0;
                return Transform.scale(scale: scale, child: child);
              },
              child: SizedBox(
                width: 40,
                height: 40,
                child: Material(
                  color: isListening
                      ? PlantixTheme.coral
                      : PlantixTheme.surfaceSubtle,
                  shape: CircleBorder(
                    side: BorderSide(
                      color: isListening
                          ? PlantixTheme.coral
                          : PlantixTheme.border,
                    ),
                  ),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _toggleVoiceInput,
                    child: Icon(
                      isListening
                          ? Icons.mic_rounded
                          : Icons.mic_none_rounded,
                      size: 20,
                      color: isListening
                          ? Colors.white
                          : PlantixTheme.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _inputController,
              textInputAction: TextInputAction.send,
              minLines: 1,
              maxLines: 3,
              style: const TextStyle(
                fontSize: 13.5,
                color: PlantixTheme.textPrimary,
              ),
              decoration: InputDecoration(
                hintText: isListening
                    ? 'Đang nghe...'
                    : 'Nói hoặc nhập lệnh (vd: Nay tưới rồi)...',
                hintStyle: const TextStyle(
                  fontSize: 13.5,
                  color: PlantixTheme.textMuted,
                ),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                filled: true,
                fillColor: PlantixTheme.surfaceSubtle,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: const BorderSide(color: PlantixTheme.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: const BorderSide(color: PlantixTheme.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: const BorderSide(
                    color: PlantixTheme.primary,
                    width: 1.4,
                  ),
                ),
              ),
              onSubmitted: (val) => _sendMessage(val, activePlot),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 40,
            height: 40,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: PlantixTheme.primary,
                disabledBackgroundColor: PlantixTheme.surfaceMuted,
                padding: EdgeInsets.zero,
                shape: const CircleBorder(),
              ),
              onPressed: _isSending
                  ? null
                  : () => _sendMessage(_inputController.text, activePlot),
              child: const Icon(
                Icons.send_rounded,
                size: 18,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
