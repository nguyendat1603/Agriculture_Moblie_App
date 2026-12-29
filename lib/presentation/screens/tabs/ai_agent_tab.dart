import 'package:flutter/material.dart';

import '../../../core/theme/plantix_theme.dart';
import '../../../core/utils/ai_text_formatter.dart';
import '../../../core/utils/voice_assistant_helper.dart';
import '../../../data/models/farm_plot_models.dart';
import '../../../domain/entities/optimization_result.dart';
import '../../../domain/services/agri_ai_agent_service.dart';
import '../../state/agri_library_controller.dart';
import '../../state/farm_plot_controller.dart';
import '../../widgets/formatted_ai_text.dart';
import '../../widgets/tactile_3d/tactile_3d.dart';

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

/// Tab 1: Trợ lý AI — Giao diện Soft 3D Clay kết hợp kính nước xanh lá (Liquid Glass)
/// chọn lọc: phác đồ thu gọn, khối giờ K1–K4, bong bóng hội thoại, TTS & giọng nói.
class AiAgentTab extends StatefulWidget {
  final FarmPlotController farmController;
  final AgriLibraryController library;
  final void Function(String screenId, {String? query})? onNavigateScreen;

  const AiAgentTab({
    super.key,
    required this.farmController,
    required this.library,
    this.onNavigateScreen,
  });

  @override
  State<AiAgentTab> createState() => _AiAgentTabState();
}

class _AiAgentTabState extends State<AiAgentTab>
    with SingleTickerProviderStateMixin {
  static const List<_TimeBlockOption> _timeBlocks = [
    _TimeBlockOption(
      index: 1,
      label: 'K1 Sáng',
      icon: Icons.wb_twilight_rounded,
    ),
    _TimeBlockOption(
      index: 2,
      label: 'K2 Trưa',
      icon: Icons.wb_sunny_rounded,
    ),
    _TimeBlockOption(
      index: 3,
      label: 'K3 Chiều',
      icon: Icons.wb_cloudy_rounded,
    ),
    _TimeBlockOption(
      index: 4,
      label: 'K4 Đêm',
      icon: Icons.nights_stay_rounded,
    ),
  ];

  static const List<String> _quickQuestions = [
    'Nay tưới rồi',
    'Mới bón phân xong',
    'Lịch bón phân',
    'Quy đổi phân ở nhà',
    'Kiểm tra tương kỵ',
    'Lỡ bón quá 2kg NPK',
    'Quên bón phân 3 ngày',
    'Mở bản đồ đo ruộng',
    'Tính liều lượng bình phun',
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
  bool _isSummaryExpanded = false;
  bool _isSending = false;
  bool _isGeminiLive = false;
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
            'Chào nhà nông! Nói hoặc nhắn lệnh nhanh như "Nay tưới rồi", "Bón phân gì hôm nay?" hay "Thêm 20 cây cà chua" để cập nhật vườn ngay.',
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
          duration: PlantixTheme.smoothDuration,
          curve: PlantixTheme.smoothCurve,
        );
      }
    });
  }

  List<Map<String, String>> _buildChatHistory() {
    final relevant = _messages.where((m) => m.id != 'welcome').toList();
    final recent = relevant.length > 6
        ? relevant.sublist(relevant.length - 6)
        : relevant;
    return recent
        .map(
          (m) => {
            'role': m.isUser ? 'user' : 'model',
            'text': m.text,
          },
        )
        .toList();
  }

  Future<void> _sendMessage(String rawText, FarmPlot? activePlot) async {
    final text = VoiceAssistantHelper.normalizeVietnameseSpeech(rawText);
    if (text.isEmpty || _isSending) return;

    if (_voiceHelper.isListening) {
      await _voiceHelper.stopListening();
    }

    _inputController.clear();

    final historySnapshot = _buildChatHistory();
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
              'Chưa có thửa ruộng nào. Tạo hoặc chọn ruộng ở tab Trang trại để AI phân tích nhé!',
        );
      } else {
        response = await _aiService.processUserMessage(
          message: text,
          plot: activePlot,
          farmController: widget.farmController,
          library: widget.library,
          weather: widget.farmController.activeWeather,
          timeBlockIndex: _selectedTimeBlock,
          history: historySnapshot,
          onChangeTimeBlock: (blockIndex) {
            if (mounted && blockIndex >= 1 && blockIndex <= 4) {
              setState(() {
                _selectedTimeBlock = blockIndex;
              });
            }
          },
          onNavigateScreen: widget.onNavigateScreen,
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
        _isGeminiLive = response.providerLabel.startsWith('Gemini AI');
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
            text: 'Có lỗi nhỏ khi xử lý. Vui lòng thử lại.',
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
        final normalized = VoiceAssistantHelper.normalizeVietnameseSpeech(words);
        _inputController.value = TextEditingValue(
          text: normalized,
          selection: TextSelection.collapsed(offset: normalized.length),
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
          content: Text('Không thể bật micro. Cấp quyền hoặc nhập phím.'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _handleUndoAction(AiExecutedAction action) async {
    if (action.isNavigation) {
      await action.undo();
      return;
    }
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

  String _formatCompactMass(double grams) {
    if (grams >= 1000) {
      return '${(grams / 1000).toStringAsFixed(1)}kg';
    }
    return '${grams.toStringAsFixed(0)}g';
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
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    children: [
                      if (activePlot == null || report == null)
                        _buildEmptyPlotCard()
                      else
                        _buildCompactPrescriptionCard(activePlot, report),
                      const SizedBox(height: 14),
                      for (final msg in _messages) _buildChatBubble(msg),
                      if (_isSending) _buildTypingIndicator(),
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
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFFFFFFFF),
            Color(0xFFF5FBF7),
          ],
        ),
        border: Border(
          bottom: BorderSide(
            color: PlantixTheme.primaryBorder.withValues(alpha: 0.78),
            width: 1,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: PlantixTheme.liquidDeep.withValues(alpha: 0.045),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Clay3DIcon(
                'ai_sprout_3d.png',
                size: 42,
                circular: true,
                float: true,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Trợ lý AI',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.35,
                        color: PlantixTheme.textPrimary,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    _buildAiStatusBadge(),
                  ],
                ),
              ),
              if (plots.isNotEmpty && activePlot != null) ...[
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 142),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: PlantixTheme.emeraldSurface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: PlantixTheme.primaryBorder.withValues(alpha: 0.9),
                      ),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: activePlot.id,
                        isDense: true,
                        isExpanded: true,
                        dropdownColor: PlantixTheme.surface,
                        icon: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          color: PlantixTheme.primary,
                          size: 18,
                        ),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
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
            clipBehavior: Clip.none,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: _timeBlocks.map((tb) {
                final selected = tb.index == _selectedTimeBlock;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _buildTimeBlockPill(tb, selected),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAiStatusBadge() {
    return LiquidGlassSurface.badge(
      key: const ValueKey<String>('ai_agent_status_badge'),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      tone: LiquidGlassTone.light,
      tintColor: _isGeminiLive ? PlantixTheme.liquidEmerald : null,
      secondaryTintColor:
          _isGeminiLive ? PlantixTheme.liquidAqua : PlantixTheme.liquidJade,
      gradient: _isGeminiLive
          ? null
          : const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xECF4FBF6),
                Color(0xE0E6F4EC),
              ],
            ),
      borderColor: _isGeminiLive
          ? PlantixTheme.liquidGreenBorder
          : PlantixTheme.primaryBorder,
      waveIntensity: _isGeminiLive ? 0.85 : 0.45,
      enableBlur: false,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6.5,
            height: 6.5,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _isGeminiLive
                  ? PlantixTheme.liquidEmerald
                  : PlantixTheme.textMuted,
              boxShadow: _isGeminiLive
                  ? [
                      BoxShadow(
                        color:
                            PlantixTheme.liquidEmerald.withValues(alpha: 0.55),
                        blurRadius: 5,
                        spreadRadius: 0.5,
                      ),
                    ]
                  : null,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            _isGeminiLive ? 'Gemini AI' : 'Offline',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: _isGeminiLive
                  ? PlantixTheme.primaryDark
                  : PlantixTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeBlockPill(_TimeBlockOption tb, bool selected) {
    if (selected) {
      return Semantics(
        button: true,
        selected: true,
        label: tb.label,
        child: LiquidGlassSurface.badge(
          key: ValueKey<String>('time_block_pill_active_${tb.index}'),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7.5),
          tone: LiquidGlassTone.deep,
          secondaryTintColor: PlantixTheme.liquidAqua,
          borderColor: PlantixTheme.liquidJade.withValues(alpha: 0.55),
          waveIntensity: 0.85,
          enableBlur: false,
          onTap: () {
            setState(() {
              _selectedTimeBlock = tb.index;
            });
          },
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                tb.icon,
                size: 14,
                color: PlantixTheme.liquidFoam,
              ),
              const SizedBox(width: 5),
              Text(
                tb.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.1,
                  color: Colors.white,
                  height: 1.15,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Tactile3DPillChip(
      label: tb.label,
      icon: tb.icon,
      selected: false,
      compact: true,
      onTap: () {
        setState(() {
          _selectedTimeBlock = tb.index;
        });
      },
    );
  }

  Widget _buildEmptyPlotCard() {
    return const LiquidGlassSurface(
      borderRadius: 20,
      padding: EdgeInsets.all(14),
      tone: LiquidGlassTone.light,
      enableBlur: false,
      animate: false,
      showWaves: false,
      showBubbles: false,
      waveIntensity: 0.55,
      child: Row(
        children: [
          Clay3DIcon('farm_plot_3d.png', size: 42, borderRadius: 12),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Tạo thửa ruộng ở tab Trang trại để nhận phác đồ AI.',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: PlantixTheme.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactPrescriptionCard(FarmPlot plot, AiFarmReport report) {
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
      statusDotColor = PlantixTheme.emeraldGlow;
    }

    final topFertilizers = report.fertilizerRecommendations.take(3).toList();
    final topFert = topFertilizers.isNotEmpty ? topFertilizers.first : null;

    return LiquidGlassSurface(
      key: const ValueKey<String>('ai_protocol_summary_glass'),
      padding: EdgeInsets.zero,
      borderRadius: 22,
      tone: LiquidGlassTone.light,
      elevated: true,
      enableBlur: false,
      showWaves: true,
      showBubbles: false,
      waveIntensity: opt.isNightShutdown ? 0.55 : 0.85,
      tintColor: opt.isNightShutdown ? const Color(0xFF0E7490) : null,
      borderColor: opt.isNightShutdown
          ? const Color(0xFF93C5FD).withValues(alpha: 0.78)
          : PlantixTheme.liquidGreenBorder.withValues(alpha: 0.92),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Always-scannable compact header + KPI strip (tap to expand/collapse)
          Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.vertical(
                top: const Radius.circular(22),
                bottom: Radius.circular(_isSummaryExpanded ? 0 : 22),
              ),
              onTap: () {
                setState(() {
                  _isSummaryExpanded = !_isSummaryExpanded;
                });
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 8.5,
                          height: 8.5,
                          decoration: BoxDecoration(
                            color: statusDotColor,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: statusDotColor.withValues(alpha: 0.48),
                                blurRadius: 6,
                                spreadRadius: 0.5,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 7),
                        const Text(
                          'Phác đồ AI',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                            color: PlantixTheme.primaryDark,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${report.timeBlock.name} · ${plot.beds.length} luống · ${report.totalPlants} cây',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: PlantixTheme.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.68),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: PlantixTheme.liquidGreenBorder
                                  .withValues(alpha: 0.78),
                            ),
                          ),
                          child: AnimatedRotation(
                            turns: _isSummaryExpanded ? 0.5 : 0.0,
                            duration: PlantixTheme.fastSpringDuration,
                            curve: PlantixTheme.smoothCurve,
                            child: const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 18,
                              color: PlantixTheme.primaryDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // Ultra-scannable 3-KPI strip: pH* | EC* | N/P/K
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.78),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: PlantixTheme.liquidGreenBorder
                              .withValues(alpha: 0.78),
                        ),
                      ),
                      child: IntrinsicHeight(
                        child: Row(
                          children: [
                            Expanded(
                              flex: 10,
                              child: _buildCompactKpi(
                                label: 'pH*',
                                value: opt.isNightShutdown
                                    ? 'Ngắt'
                                    : opt.singleBarycenter.ph.toStringAsFixed(2),
                                highlight: !opt.isNightShutdown,
                              ),
                            ),
                            const VerticalDivider(
                              width: 14,
                              thickness: 1,
                              color: PlantixTheme.primaryBorder,
                            ),
                            Expanded(
                              flex: 10,
                              child: _buildCompactKpi(
                                label: 'EC*',
                                value: opt.isNightShutdown
                                    ? '0.00'
                                    : '${opt.singleBarycenter.ec.toStringAsFixed(2)} mS',
                              ),
                            ),
                            const VerticalDivider(
                              width: 14,
                              thickness: 1,
                              color: PlantixTheme.primaryBorder,
                            ),
                            Expanded(
                              flex: 15,
                              child: _buildCompactKpi(
                                label: 'N / P / K',
                                value:
                                    '${_formatCompactMass(report.totalNGrams)}/${_formatCompactMass(report.totalPGrams)}/${_formatCompactMass(report.totalKGrams)}',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (topFert != null) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Clay3DIcon(
                            'fertilizer_npk_3d.png',
                            size: 22,
                            showFrame: false,
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              topFert.fertilizer.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: PlantixTheme.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SmoothMetricText(
                            _formatMass(topFert.recommendedGrams),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: PlantixTheme.primaryDark,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),

          // Expandable full agronomy detail section
          AnimatedCrossFade(
            firstChild: const SizedBox.shrink(),
            secondChild: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Divider(
                  height: 1,
                  color: PlantixTheme.liquidGreenBorder.withValues(alpha: 0.7),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Safety / mode advisory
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
                                    text:
                                        '${AiTextFormatter.sanitizePlainText(opt.activeModeBadge)}: ',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: PlantixTheme.textPrimary,
                                    ),
                                  ),
                                  TextSpan(
                                    text: AiTextFormatter.sanitizePlainText(
                                      opt.plantixAdvisoryTitle,
                                    ),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w500,
                                      color: PlantixTheme.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              style: const TextStyle(
                                fontSize: 12,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Full 4-column N / P2O5 / K2O / Hữu cơ
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.78),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: PlantixTheme.liquidGreenBorder
                                .withValues(alpha: 0.65),
                          ),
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
                                color: PlantixTheme.primaryBorder,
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
                                color: PlantixTheme.primaryBorder,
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
                                color: PlantixTheme.primaryBorder,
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

                      if (topFertilizers.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        const Text(
                          'Phân bón VN',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: PlantixTheme.textMuted,
                          ),
                        ),
                        const SizedBox(height: 4),
                        for (int i = 0; i < topFertilizers.length; i++) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    topFertilizers[i].fertilizer.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: PlantixTheme.textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                SmoothMetricText(
                                  _formatMass(
                                    topFertilizers[i].recommendedGrams,
                                  ),
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: PlantixTheme.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (i < topFertilizers.length - 1)
                            const Divider(
                              height: 1,
                              color: PlantixTheme.border,
                            ),
                        ],
                      ],

                      if (report.compatibilityAlerts.isNotEmpty ||
                          report.weatherAlerts.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        const Divider(height: 1, color: PlantixTheme.border),
                        const SizedBox(height: 8),
                        for (final alert in report.compatibilityAlerts.take(2))
                          _buildAlertLine(
                            icon: alert.severity == 'warning'
                                ? Icons.warning_amber_rounded
                                : Icons.check_circle_outline_rounded,
                            iconColor: alert.severity == 'warning'
                                ? PlantixTheme.amber
                                : PlantixTheme.primary,
                            text: '${alert.title}: ${alert.detail}',
                          ),
                        for (final wAlert in report.weatherAlerts.take(2))
                          _buildAlertLine(
                            icon: Icons.cloud_outlined,
                            iconColor: PlantixTheme.amber,
                            text: wAlert,
                          ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            crossFadeState: _isSummaryExpanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: PlantixTheme.smoothDuration,
            sizeCurve: PlantixTheme.smoothCurve,
          ),
        ],
      ),
    );
  }

  Widget _buildCompactKpi({
    required String label,
    required String value,
    bool highlight = false,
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
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: PlantixTheme.textMuted,
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: SmoothMetricText(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color:
                  highlight ? PlantixTheme.primary : PlantixTheme.textPrimary,
            ),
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
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: PlantixTheme.textMuted,
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: SmoothMetricText(
              value,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: PlantixTheme.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAlertLine({
    required IconData icon,
    required Color iconColor,
    required String text,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 14, color: iconColor),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: FormattedAiText(
              text: text,
              compact: true,
              baseStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: PlantixTheme.textSecondary,
                height: 1.38,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypingIndicator() {
    return StaggeredFadeSlide(
      index: 0,
      offsetY: 8,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 12, right: 64),
        child: LiquidGlassSurface(
          borderRadius: 18,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          tone: LiquidGlassTone.light,
          enableBlur: false,
          showWaves: true,
          showBubbles: false,
          waveIntensity: 0.55,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xF5F8FDFA),
              Color(0xEEECF9F1),
              Color(0xF2F3FBF6),
            ],
            stops: [0.0, 0.55, 1.0],
          ),
          borderColor: PlantixTheme.liquidGreenBorder.withValues(alpha: 0.90),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: PlantixTheme.primary,
                ),
              ),
              SizedBox(width: 9),
              Text(
                'AI đang xử lý...',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: PlantixTheme.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChatBubble(_AiChatMessage msg) {
    if (msg.isUser) {
      return StaggeredFadeSlide(
        key: ValueKey<String>(msg.id),
        index: 0,
        offsetY: 10,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12, left: 48),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFF267247), PlantixTheme.primary],
                  ),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(18),
                    topRight: Radius.circular(18),
                    bottomLeft: Radius.circular(18),
                    bottomRight: Radius.circular(5),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: PlantixTheme.primaryLip.withValues(alpha: 0.22),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Text(
                  msg.text,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                    height: 1.44,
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
        ),
      );
    }

    final isSpeakingThis =
        _voiceHelper.isSpeaking && _voiceHelper.speakingMessageId == msg.id;

    return StaggeredFadeSlide(
      key: ValueKey<String>(msg.id),
      index: 0,
      offsetY: 10,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14, right: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LiquidGlassSurface(
              key: ValueKey<String>('ai_bubble_glass_${msg.id}'),
              borderRadius: 18,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              tone: LiquidGlassTone.light,
              enableBlur: false,
              animate: false,
              showWaves: false,
              showBubbles: false,
              waveIntensity: 0.45,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xF6F9FDFA),
                  Color(0xF0EDF9F2),
                  Color(0xF3F4FBF7),
                ],
                stops: [0.0, 0.55, 1.0],
              ),
              borderColor:
                  PlantixTheme.liquidGreenBorder.withValues(alpha: 0.90),
              child: FormattedAiText(
                text: msg.text,
                baseStyle: const TextStyle(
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
            const SizedBox(height: 5),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'AI · ${_formatTime(msg.timestamp)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: PlantixTheme.textMuted,
                    ),
                  ),
                ),
                Tactile3DIconButton(
                  icon: isSpeakingThis
                      ? Icons.stop_rounded
                      : Icons.volume_up_rounded,
                  size: 32,
                  iconSize: 16,
                  circular: true,
                  lipHeight: 2.5,
                  variant: isSpeakingThis
                      ? TactileButtonVariant.danger
                      : TactileButtonVariant.surface,
                  customIconColor:
                      isSpeakingThis ? Colors.white : PlantixTheme.primary,
                  tooltip: isSpeakingThis ? 'Dừng đọc' : 'Nghe câu trả lời',
                  onPressed: () {
                    if (isSpeakingThis) {
                      _voiceHelper.stopSpeaking();
                    } else {
                      _voiceHelper.speak(
                        msg.id,
                        AiTextFormatter.sanitizeForSpeech(msg.text),
                      );
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExecutedActionCard(AiExecutedAction action) {
    final isUndone =
        !action.isNavigation && _undoneActionIds.contains(action.actionId);

    return Clay3DCard(
      borderRadius: 14,
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: isUndone ? PlantixTheme.surfaceSubtle : PlantixTheme.surface,
      showTopBevel: false,
      child: Row(
        children: [
          Icon(
            action.isNavigation
                ? Icons.open_in_new_rounded
                : isUndone
                    ? Icons.undo_rounded
                    : Icons.check_circle_rounded,
            size: 16,
            color: isUndone ? PlantixTheme.textMuted : PlantixTheme.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isUndone
                  ? 'Đã hoàn tác: ${AiTextFormatter.sanitizePlainText(action.label)}'
                  : AiTextFormatter.sanitizePlainText(action.label),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isUndone
                    ? PlantixTheme.textMuted
                    : PlantixTheme.textPrimary,
                decoration: isUndone ? TextDecoration.lineThrough : null,
              ),
            ),
          ),
          if (!isUndone) ...[
            const SizedBox(width: 8),
            Tactile3DButton(
              label: action.actionButtonLabel,
              variant: TactileButtonVariant.tonal,
              compact: true,
              borderRadius: 10,
              lipHeight: 2.5,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              onPressed: () => _handleUndoAction(action),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildConfirmationCard(String msgId, AiPendingConfirmation conf) {
    final status = _confirmationStatuses[msgId] ?? _ConfirmationStatus.pending;

    return Clay3DCard(
      borderRadius: 16,
      borderColor: PlantixTheme.coral.withValues(alpha: 0.38),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                size: 17,
                color: PlantixTheme.coral,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  AiTextFormatter.sanitizePlainText(conf.title),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: PlantixTheme.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FormattedAiText(
            text: conf.detail,
            compact: true,
            baseStyle: const TextStyle(
              fontSize: 12,
              color: PlantixTheme.textSecondary,
              height: 1.38,
            ),
          ),
          const SizedBox(height: 10),
          if (status == _ConfirmationStatus.pending)
            Row(
              children: [
                Expanded(
                  child: Tactile3DButton(
                    label: 'Hủy',
                    variant: TactileButtonVariant.surface,
                    compact: true,
                    fullWidth: true,
                    borderRadius: 12,
                    onPressed: () => _handleCancelConfirmation(msgId),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Tactile3DButton(
                    label: conf.confirmLabel.isNotEmpty
                        ? conf.confirmLabel
                        : 'Xác nhận xóa',
                    variant: TactileButtonVariant.danger,
                    compact: true,
                    fullWidth: true,
                    borderRadius: 12,
                    onPressed: () => _handleConfirmAction(msgId, conf),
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
                        ? 'Đã xác nhận xóa.'
                        : 'Đã hủy thao tác.',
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
        clipBehavior: Clip.none,
        child: Row(
          children: _quickQuestions.map((q) {
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Tactile3DPillChip(
                label: q,
                compact: true,
                onTap: () => _sendMessage(q, activePlot),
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
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: const BoxDecoration(
        color: PlantixTheme.coralTint,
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
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: PlantixTheme.coral.withValues(
                    alpha: 0.45 + (_micPulseController.value * 0.55),
                  ),
                ),
              );
            },
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'Đang nghe tiếng Việt...',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: PlantixTheme.coralText,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Tactile3DButton(
            label: 'Dừng',
            variant: TactileButtonVariant.danger,
            compact: true,
            borderRadius: 999,
            lipHeight: 2.5,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            onPressed: _voiceHelper.stopListening,
          ),
        ],
      ),
    );
  }

  Widget _buildStickyInputBar(FarmPlot? activePlot) {
    final isListening = _voiceHelper.isListening;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
      child: LiquidGlassSurface(
        key: const ValueKey<String>('ai_composer_glass_dock'),
        borderRadius: 28,
        padding: const EdgeInsets.fromLTRB(8, 7, 8, 7),
        tone: LiquidGlassTone.light,
        elevated: true,
        enableBlur: false,
        animate: false,
        showWaves: false,
        showBubbles: false,
        waveIntensity: isListening ? 1.10 : 0.55,
        tintColor: isListening ? PlantixTheme.coral : null,
        gradient: isListening
            ? const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xF5FFF8F8),
                  Color(0xEDFEF2F2),
                ],
              )
            : const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xF2FFFFFF),
                  Color(0xEBF2FBF6),
                ],
              ),
        borderColor: isListening
            ? PlantixTheme.coral.withValues(alpha: 0.42)
            : PlantixTheme.liquidGreenBorder.withValues(alpha: 0.92),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Prominent pulsing 3D Mic button with spring physics
            AnimatedBuilder(
              animation: _micPulseController,
              builder: (context, child) {
                final scale = isListening
                    ? 1.0 + (_micPulseController.value * 0.08)
                    : 1.0;
                return Container(
                  decoration: isListening
                      ? BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: PlantixTheme.coral.withValues(
                                alpha:
                                    0.20 + (_micPulseController.value * 0.25),
                              ),
                              blurRadius: 14,
                              spreadRadius: 2,
                            ),
                          ],
                        )
                      : null,
                  child: Transform.scale(scale: scale, child: child),
                );
              },
              child: Tactile3DIconButton(
                icon: isListening ? Icons.mic_rounded : Icons.mic_none_rounded,
                size: 42,
                iconSize: 20,
                circular: true,
                enableSheen: true,
                variant: isListening
                    ? TactileButtonVariant.danger
                    : TactileButtonVariant.tonal,
                tooltip: isListening ? 'Dừng ghi âm' : 'Nói bằng giọng nói',
                onPressed: _toggleVoiceInput,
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
                  hintText:
                      isListening ? 'Đang nghe...' : 'Nói hoặc nhập lệnh...',
                  hintStyle: const TextStyle(
                    fontSize: 13,
                    color: PlantixTheme.textMuted,
                  ),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.88),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22),
                    borderSide: BorderSide(
                      color: PlantixTheme.liquidGreenBorder
                          .withValues(alpha: 0.72),
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22),
                    borderSide: BorderSide(
                      color: PlantixTheme.liquidGreenBorder
                          .withValues(alpha: 0.72),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22),
                    borderSide: const BorderSide(
                      color: PlantixTheme.liquidEmerald,
                      width: 1.6,
                    ),
                  ),
                ),
                onSubmitted: (val) => _sendMessage(val, activePlot),
              ),
            ),
            const SizedBox(width: 8),
            Tactile3DIconButton(
              icon: Icons.send_rounded,
              size: 42,
              iconSize: 19,
              circular: true,
              enableSheen: true,
              variant: TactileButtonVariant.primary,
              enabled: !_isSending,
              tooltip: 'Gửi',
              onPressed: () => _sendMessage(_inputController.text, activePlot),
            ),
          ],
        ),
      ),
    );
  }
}
