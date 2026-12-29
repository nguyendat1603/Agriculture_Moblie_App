import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agro_ot_mobile/core/utils/ai_text_formatter.dart';
import 'package:agro_ot_mobile/data/datasources/remote/agro_api_client.dart';
import 'package:agro_ot_mobile/data/models/agri_models.dart';
import 'package:agro_ot_mobile/data/repositories/agri_library_repository.dart';
import 'package:agro_ot_mobile/domain/services/agri_ai_agent_service.dart';
import 'package:agro_ot_mobile/presentation/screens/tabs/ai_agent_tab.dart';
import 'package:agro_ot_mobile/presentation/screens/tabs/community_tab.dart';
import 'package:agro_ot_mobile/presentation/state/agri_library_controller.dart';
import 'package:agro_ot_mobile/presentation/state/community_reaction_controller.dart';
import 'package:agro_ot_mobile/presentation/state/farm_plot_controller.dart';
import 'package:agro_ot_mobile/presentation/widgets/formatted_ai_text.dart';

void _assertZeroRawMarkdown(String text, {String? reason}) {
  expect(text, isNot(contains('***')), reason: reason);
  expect(text, isNot(contains('**')), reason: reason);
  expect(text, isNot(contains('*')), reason: reason);
  expect(text, isNot(contains('###')), reason: reason);
  expect(text, isNot(contains('##')), reason: reason);
  expect(text, isNot(contains('---')), reason: reason);
  expect(text, isNot(contains('___')), reason: reason);
  expect(text, isNot(contains('`')), reason: reason);
}

class _OfflineCommunityApiClient extends AgroApiClient {
  const _OfflineCommunityApiClient() : super(baseUrl: '');

  @override
  Future<bool> checkHealth() async => false;

  @override
  Future<List<CommunityPostModel>?> fetchCommunityPosts() async => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AiTextFormatter — Zero Raw Markdown & Vietnamese Typography', () {
    test('parses ***bold italic***, **bold**, *italic*, and `code` cleanly', () {
      const raw =
          '***Cảnh báo khẩn***: Cần tưới **2.5 lít** vào *buổi sáng* với mức `EC 1.2 mS/cm`.';
      final blocks = AiTextFormatter.parse(raw);

      expect(blocks, hasLength(1));
      final block = blocks.first;
      expect(block.type, AiBlockType.keyValue);
      expect(block.labelSegments.first.text, 'Cảnh báo khẩn');
      expect(block.labelSegments.first.isBold, isTrue);

      final allValues = block.valueSegments;
      expect(
        allValues.any((s) => s.text == '2.5 lít' && s.style == AiInlineStyle.bold),
        isTrue,
      );
      expect(
        allValues.any(
          (s) => s.text == 'buổi sáng' && s.style == AiInlineStyle.italic,
        ),
        isTrue,
      );
      expect(
        allValues.any(
          (s) => s.text == 'EC 1.2 mS/cm' && s.style == AiInlineStyle.code,
        ),
        isTrue,
      );

      _assertZeroRawMarkdown(block.plainText);
    });

    test('converts ***, ---, ___ lines to native dividers without literal symbols',
        () {
      const raw = '''
### Phác đồ buổi sáng
***
- Tưới nước sạch 15 phút
---
1. Kiểm tra lại độ pH đất
___
* * *
''';
      final blocks = AiTextFormatter.parse(raw);

      expect(blocks.first.type, AiBlockType.heading);
      expect(blocks.first.level, 3);
      expect(blocks.first.plainText, 'Phác đồ buổi sáng');
      expect(
        blocks.where((b) => b.type == AiBlockType.divider).length,
        2,
      );
      // Không để divider thừa ở cuối cùng
      expect(blocks.last.type, isNot(AiBlockType.divider));

      for (final b in blocks) {
        _assertZeroRawMarkdown(b.plainText);
      }

      final plain = AiTextFormatter.sanitizePlainText(raw);
      _assertZeroRawMarkdown(plain);
      expect(plain, contains('Phác đồ buổi sáng'));
      expect(plain, contains('Tưới nước sạch 15 phút'));
      expect(plain, contains('1. Kiểm tra lại độ pH đất'));
    });

    test('strips unclosed **, ***, *, ` and stray ### cleanly without crashing',
        () {
      const raw = '''
**Cảnh báo chưa đóng ngoặc sao
***Khẩn cấp chưa đóng
Tưới cây * lúc sáng sớm với `EC chưa đóng
Nội dung ### xen giữa và *** lẻ loi
''';
      final blocks = AiTextFormatter.parse(raw);
      expect(blocks, isNotEmpty);
      for (final b in blocks) {
        _assertZeroRawMarkdown(b.plainText);
      }

      final plain = AiTextFormatter.sanitizePlainText(raw);
      _assertZeroRawMarkdown(plain);
      expect(plain, contains('Cảnh báo chưa đóng ngoặc sao'));
      expect(plain, contains('Khẩn cấp chưa đóng'));
      expect(plain, contains('EC chưa đóng'));
    });

    test('handles nested markdown, bullet lists, numbered lists, and tables', () {
      const raw = '''
## Kế hoạch bón phân tuần này
* **Bón *ngay lập tức* sáng sớm** cho luống cà chua
- ***Ưu tiên** tưới xả loãng* trước khi đo lại
  - Sub-item: theo dõi mặt dưới lá non
1. Kiểm tra `w_high = 15.0` và `w_low = 1.0`
2) Ghi chú lại vào nhật ký chăm sóc

| Chỉ tiêu | Giá trị chuẩn |
| --- | :---: |
| **pH mục tiêu** | 6.10 |
| **EC tối ưu** | `1.25 mS/cm` |
''';
      final blocks = AiTextFormatter.parse(raw);
      expect(blocks.any((b) => b.type == AiBlockType.heading), isTrue);
      expect(
        blocks.where((b) => b.type == AiBlockType.bulletItem).length,
        3,
      );
      expect(
        blocks.where((b) => b.type == AiBlockType.numberedItem).length,
        2,
      );
      expect(
        blocks.where((b) => b.type == AiBlockType.keyValue).length,
        greaterThanOrEqualTo(2),
      );

      // Kiểm tra nested boldItalic
      final firstBullet =
          blocks.firstWhere((b) => b.type == AiBlockType.bulletItem);
      expect(
        firstBullet.segments.any(
          (s) =>
              s.text == 'ngay lập tức' && s.style == AiInlineStyle.boldItalic,
        ),
        isTrue,
      );

      for (final b in blocks) {
        _assertZeroRawMarkdown(b.plainText);
        expect(b.plainText, isNot(contains('|')));
      }

      final plain = AiTextFormatter.sanitizePlainText(raw);
      _assertZeroRawMarkdown(plain);
      expect(plain, contains('w_high = 15.0'));
      expect(plain, contains('w_low = 1.0'));
      expect(plain, contains('pH mục tiêu: 6.10'));
      expect(plain, contains('1.25 mS/cm'));
    });

    test('preserves Vietnamese diacritics, #1 counters, and pH*/EC* safely', () {
      const raw =
          '• **Ngưỡng mục tiêu vườn:** pH* **6.10**, EC* **1.25 mS/cm** (lần gọi #1 — Đắk Lắk, Mộc Châu, Đà Lạt, ưỡn ngực, nghiền nát, đốm lá).';
      final blocks = AiTextFormatter.parse(raw);
      expect(blocks, hasLength(1));
      final text = blocks.first.plainText;

      _assertZeroRawMarkdown(text);
      expect(text, contains('pH 6.10'));
      expect(text, contains('EC 1.25 mS/cm'));
      expect(text, contains('#1'));
      expect(text, contains('Đắk Lắk'));
      expect(text, contains('Mộc Châu'));
      expect(text, contains('Đà Lạt'));
      expect(text, contains('đốm lá'));

      final speech = AiTextFormatter.sanitizeForSpeech(raw);
      _assertZeroRawMarkdown(speech);
      expect(speech, isNot(contains('•')));
      expect(speech, contains('Đắk Lắk'));
    });

    test('sanitizes AgriAiAgentService outputs across local, Gemini & offline paths',
        () async {
      SharedPreferences.setMockInitialValues({});
      final farmCtrl = FarmPlotController(autoFetchWeather: false);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final library = AgriLibraryController(
        repository: const AgriLibraryRepository(
          apiClient: _OfflineCommunityApiClient(),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 80));
      final weather = WeatherAdvisory.fallback('Đà Lạt, Lâm Đồng');
      final plot = farmCtrl.activePlot!;

      // 1. Local Q&A paths
      const localService = AgriAiAgentService();
      final report = localService.analyzePlot(
        plot: plot,
        library: library,
        weather: weather,
        timeBlockIndex: 2,
      );
      for (final q in const [
        'Bón phân NPK liều lượng bao nhiêu?',
        'Pha pH và EC tưới thế nào?',
        'Thời tiết hôm nay có phun được không?',
        'Xen canh luân canh có xung đột không?',
        'Phòng trừ sâu bệnh ra sao?',
        'Tóm tắt mảnh vườn giúp tôi',
      ]) {
        final ans = localService.answerQuestion(
          question: q,
          plot: plot,
          report: report,
          library: library,
          weather: weather,
        );
        _assertZeroRawMarkdown(ans, reason: 'Local Q&A failed for "$q"');
      }

      // 2. Remote Gemini response returning noisy *** markdown
      final noisyGeminiService = AgriAiAgentService(
        aiChatInvoker: ({
          required String message,
          required List<Map<String, String>> history,
          required Map<String, dynamic> appContext,
        }) async {
          return {
            'provider': 'gemini',
            'model': 'gemini-4-hydrogen',
            'requiresLocalFallback': false,
            'replyText':
                '### Xử lý sốc phân\n***Cảnh báo***: **Tưới xả loãng** ngay!\n***\n- Dùng `EC 1.1`\n**Chưa đóng',
            'actions': const [],
          };
        },
      );
      final remoteResp = await noisyGeminiService.processUserMessage(
        message: 'Tư vấn xử lý bón dư phân cho cà chua',
        plot: plot,
        farmController: farmCtrl,
        library: library,
        weather: weather,
      );
      _assertZeroRawMarkdown(remoteResp.replyText);
      expect(remoteResp.replyText, contains('Xử lý sốc phân'));
      expect(remoteResp.replyText, contains('Tưới xả loãng'));

      // 3. Offline NutritionDeviationEngine fallback (uses ** and pH* internally)
      final offlineResp = await localService.processUserMessage(
        message: 'Nay lỡ bón quá 5 kg NPK 20-20-15 mất rồi, phải làm sao?',
        plot: plot,
        farmController: farmCtrl,
        library: library,
        weather: weather,
        useRemoteAi: false,
      );
      _assertZeroRawMarkdown(offlineResp.replyText);
      expect(offlineResp.replyText, contains('Bón quá liều'));

      library.dispose();
    });
  });

  group('FormattedAiText Widget', () {
    testWidgets(
        'renders rich AI markdown with ZERO literal *, **, ***, ###, ---, or ` on screen',
        (WidgetTester tester) async {
      const messyAiReply = '''
### Phác đồ chăm sóc cà chua
***Lưu ý khẩn cấp***: **Không bón gấp đôi** khi quên lịch.
***
* **Bước 1:** Tưới xả loãng với `EC 1.2 mS/cm`
- *Bước 2:* Theo dõi pH* **6.10** và giữ ẩm đều
1. Kiểm tra lại bộ rễ sau 24 giờ
---
> Mẹo: Nên tưới vào sáng sớm 06:00–08:00.
**Cảnh báo chưa đóng
''';

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: FormattedAiText(text: messyAiReply),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Kiểm tra toàn bộ RichText hiển thị trên cây widget
      final richTexts = tester.widgetList<RichText>(find.byType(RichText));
      expect(richTexts, isNotEmpty);

      final combinedBuffer = StringBuffer();
      for (final rt in richTexts) {
        final plain = rt.text.toPlainText(includePlaceholders: false);
        _assertZeroRawMarkdown(
          plain,
          reason: 'Rendered RichText leaked markdown: "$plain"',
        );
        combinedBuffer.writeln(plain);
      }

      final renderedAll = combinedBuffer.toString();
      expect(renderedAll, contains('Phác đồ chăm sóc cà chua'));
      expect(renderedAll, contains('Lưu ý khẩn cấp'));
      expect(renderedAll, contains('Không bón gấp đôi'));
      expect(renderedAll, contains('EC 1.2 mS/cm'));
      expect(renderedAll, contains('pH 6.10'));
      expect(renderedAll, contains('Cảnh báo chưa đóng'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('supports compact maxLines rendering without overflow or raw markdown',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 240,
              child: FormattedAiText(
                text: '***Đốm lá vi khuẩn*** · **Khớp dấu hiệu:** `viền vàng`',
                compact: true,
                maxLines: 2,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (final rt in tester.widgetList<RichText>(find.byType(RichText))) {
        _assertZeroRawMarkdown(rt.text.toPlainText(includePlaceholders: false));
      }
      expect(tester.takeException(), isNull);
    });
  });

  group('CommunityReactionController & CommunityTab Reactions', () {
    test(
        'reacts to other people posts and comments across all 5 reactions and persists via SharedPreferences',
        () async {
      SharedPreferences.setMockInitialValues({});
      final controller = CommunityReactionController();
      await controller.ready;

      final sharedPostByOther = CommunityPostModel(
        id: 'seed_post_1',
        author: 'Nguyễn Văn Nam',
        location: 'Đà Lạt',
        cropId: 'tomato',
        cropTag: 'Cà chua',
        cropEmoji: '🍅',
        content: 'Lá cà chua bị đốm nâu viền vàng',
        likesCount: 24,
        likedByMe: false,
        hasExpertReply: true,
        comments: [
          CommunityCommentModel(
            id: 'seed_c1',
            author: 'KS. Mai Hoàng',
            content: 'Phun chế phẩm gốc Đồng sinh học nhé.',
            isExpertAnswer: true,
            createdAt: DateTime(2026, 12, 20),
          ),
        ],
        createdAt: DateTime(2026, 12, 20),
      );

      // 1. Kiểm tra đủ 5 loại cảm xúc nông nghiệp
      expect(CommunityReactionType.values.map((e) => e.id).toList(), [
        'useful',
        'love',
        'fresh',
        'insight',
        'care',
      ]);

      // 2. Ban đầu chưa react -> tổng = 24
      final before = controller.summarizePost(sharedPostByOther);
      expect(before.myReaction, isNull);
      expect(before.totalCount, 24);

      // 3. Thả ❤️ Yêu thích trên bài chia sẻ của Nguyễn Văn Nam -> tổng = 25
      await controller.selectPostReaction(
        sharedPostByOther.id,
        CommunityReactionType.love,
      );
      final afterLove = controller.summarizePost(sharedPostByOther);
      expect(afterLove.myReaction, CommunityReactionType.love);
      expect(afterLove.totalCount, 25);

      // 4. Đổi sang 🌿 Tuyệt vời -> tổng vẫn là 25 (không cộng dồn trùng)
      await controller.selectPostReaction(
        sharedPostByOther.id,
        CommunityReactionType.fresh,
      );
      final afterFresh = controller.summarizePost(sharedPostByOther);
      expect(afterFresh.myReaction, CommunityReactionType.fresh);
      expect(afterFresh.totalCount, 25);

      // 5. Thả 💡 Học hỏi trên câu trả lời chuyên gia của KS. Mai Hoàng
      final commentBefore =
          controller.summarizeComment(sharedPostByOther.comments.first);
      await controller.selectCommentReaction(
        'seed_c1',
        CommunityReactionType.insight,
      );
      final commentAfter =
          controller.summarizeComment(sharedPostByOther.comments.first);
      expect(commentAfter.myReaction, CommunityReactionType.insight);
      expect(commentAfter.totalCount, commentBefore.totalCount + 1);

      // 6. Giả lập khởi động lại app -> dữ liệu cảm xúc vẫn bền vững từ SharedPreferences
      final reloaded = CommunityReactionController();
      await reloaded.ready;
      expect(
        reloaded.reactionForPost('seed_post_1'),
        CommunityReactionType.fresh,
      );
      expect(
        reloaded.reactionForComment('seed_c1'),
        CommunityReactionType.insight,
      );

      // 7. Chạm lại đúng cảm xúc đang chọn -> gỡ cảm xúc
      await reloaded.selectPostReaction(
        'seed_post_1',
        CommunityReactionType.fresh,
      );
      expect(reloaded.reactionForPost('seed_post_1'), isNull);

      controller.dispose();
      reloaded.dispose();
    });

    testWidgets(
        'CommunityTab allows reacting to other users shared posts & comments via floating Reaction Bar',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      late AgriLibraryController library;
      late CommunityReactionController reactions;

      await tester.runAsync(() async {
        library = AgriLibraryController(
          repository: const AgriLibraryRepository(
            apiClient: _OfflineCommunityApiClient(),
          ),
        );
        reactions = CommunityReactionController();
        await reactions.ready;
        for (int i = 0; i < 40 && library.communityPosts.isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }
      });

      await tester.pumpWidget(
        MaterialApp(
          home: CommunityTab(
            library: library,
            reactionController: reactions,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(library.communityPosts, isNotEmpty);
      expect(find.text('Nguyễn Văn Nam'), findsOneWidget);

      // 1. Mở thanh chọn 5 cảm xúc trên bài chia sẻ của Nguyễn Văn Nam (seed_post_1)
      final postPickerFinder =
          find.byKey(const ValueKey<String>('post_picker_btn_seed_post_1'));
      expect(postPickerFinder, findsOneWidget);
      await tester.tap(postPickerFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      // Xác nhận thanh 5 cảm xúc nổi hiển thị đầy đủ
      expect(find.byKey(const ValueKey<String>('reaction_option_useful')),
          findsOneWidget);
      expect(find.byKey(const ValueKey<String>('reaction_option_love')),
          findsOneWidget);
      expect(find.byKey(const ValueKey<String>('reaction_option_fresh')),
          findsOneWidget);
      expect(find.byKey(const ValueKey<String>('reaction_option_insight')),
          findsOneWidget);
      expect(find.byKey(const ValueKey<String>('reaction_option_care')),
          findsOneWidget);

      // Chọn 🌿 Tuyệt vời cho bài chia sẻ của người khác
      await tester.tap(
        find.byKey(const ValueKey<String>('reaction_option_fresh')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(
        reactions.reactionForPost('seed_post_1'),
        CommunityReactionType.fresh,
      );

      // Chờ particle burst kết thúc
      await tester.pump(const Duration(milliseconds: 700));

      // 2. Mở modal chi tiết bài viết để thả cảm xúc cho bình luận của chuyên gia KS. Mai Hoàng
      await tester.tap(find.text('Nguyễn Văn Nam'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      expect(find.text('KS. Mai Hoàng'), findsOneWidget);

      final commentPickerFinder =
          find.byKey(const ValueKey<String>('comment_picker_seed_c1'));
      await tester.ensureVisible(commentPickerFinder);
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(commentPickerFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      // Chọn 💡 Học hỏi trên bình luận của KS. Mai Hoàng
      await tester.tap(
        find.byKey(const ValueKey<String>('reaction_option_insight')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(
        reactions.reactionForComment('seed_c1'),
        CommunityReactionType.insight,
      );

      await tester.pump(const Duration(milliseconds: 700));
      expect(tester.takeException(), isNull);

      reactions.dispose();
      library.dispose();
    });

    testWidgets(
        'AiAgentTab renders AI replies via FormattedAiText with zero *** leakage',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      late FarmPlotController farmCtrl;
      late AgriLibraryController library;

      await tester.runAsync(() async {
        farmCtrl = FarmPlotController(autoFetchWeather: false);
        library = AgriLibraryController(
          repository: const AgriLibraryRepository(
            apiClient: _OfflineCommunityApiClient(),
          ),
        );
        for (int i = 0; i < 40 && (!farmCtrl.isReady || !library.isReady); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AiAgentTab(
              farmController: farmCtrl,
              library: library,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 350));

      // Gửi nhanh câu hỏi "Nay tưới rồi" để AI phản hồi bằng FormattedAiText
      await tester.tap(find.text('Nay tưới rồi'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      expect(find.byType(FormattedAiText), findsWidgets);
      for (final formatted in tester.widgetList<FormattedAiText>(
        find.byType(FormattedAiText),
      )) {
        _assertZeroRawMarkdown(formatted.text);
      }
      expect(tester.takeException(), isNull);

      library.dispose();
      farmCtrl.dispose();
    });
  });
}
