import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:agro_ot_mobile/core/theme/plantix_theme.dart';
import 'package:agro_ot_mobile/data/datasources/remote/agro_api_client.dart';
import 'package:agro_ot_mobile/data/models/agri_models.dart';
import 'package:agro_ot_mobile/data/repositories/agri_library_repository.dart';
import 'package:agro_ot_mobile/presentation/screens/tabs/community_tab.dart';
import 'package:agro_ot_mobile/presentation/screens/tools/adaptive_feeding_calendar_screen.dart';
import 'package:agro_ot_mobile/presentation/state/agri_library_controller.dart';
import 'package:agro_ot_mobile/presentation/state/community_reaction_controller.dart';
import 'package:agro_ot_mobile/presentation/state/farm_plot_controller.dart';
import 'package:agro_ot_mobile/presentation/widgets/tactile_3d/tactile_3d.dart';

class _OfflineCommunityApiClient extends AgroApiClient {
  const _OfflineCommunityApiClient();

  @override
  Future<List<CommunityPostModel>?> fetchCommunityPosts() async => null;
}

/// Kiểm tra widget `Text` hiển thị đầy đủ, không bị cắt đuôi `...` (didExceedMaxLines == false).
void _expectNotTruncated(WidgetTester tester, Finder textFinder, String label) {
  expect(textFinder, findsWidgets, reason: 'Expected to find "$label"');
  final element = tester.element(textFinder.first);
  RenderParagraph? paragraph;
  void visit(RenderObject obj) {
    if (paragraph != null) return;
    if (obj is RenderParagraph) {
      paragraph = obj;
      return;
    }
    obj.visitChildren(visit);
  }

  final ro = element.renderObject;
  if (ro != null) {
    visit(ro);
  }
  expect(paragraph, isNotNull, reason: 'No RenderParagraph found for "$label"');
  expect(
    paragraph!.didExceedMaxLines,
    isFalse,
    reason: 'Text "$label" was truncated with ellipsis/clip!',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AdaptiveFeedingCalendarScreen — Narrow Screen Layout & Zero Truncation',
      () {
    for (final viewport in const [Size(360, 780), Size(390, 844)]) {
      testWidgets(
        'renders full un-truncated labels across all 4 modes at ${viewport.width.toInt()}x${viewport.height.toInt()} with zero overflow',
        (WidgetTester tester) async {
          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          SharedPreferences.setMockInitialValues({});
          late FarmPlotController farmController;
          late AgriLibraryController library;

          await tester.runAsync(() async {
            farmController = FarmPlotController(autoFetchWeather: false);
            library = AgriLibraryController(
              repository: const AgriLibraryRepository(
                apiClient: _OfflineCommunityApiClient(),
              ),
            );
            for (int i = 0;
                i < 40 && (!farmController.isReady || !library.isReady);
                i++) {
              await Future<void>.delayed(const Duration(milliseconds: 25));
            }
          });

          await tester.pumpWidget(
            MaterialApp(
              theme: PlantixTheme.lightTheme(),
              home: AdaptiveFeedingCalendarScreen(
                farmController: farmController,
                library: library,
                onOpenSubstitution: () {},
                onOpenAiTab: () {},
              ),
            ),
          );
          await tester.pumpAndSettle();

          final verticalScrollable = find.byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          );
          Future<void> scrollToTop() async {
            final state = tester.state<ScrollableState>(verticalScrollable);
            state.position.jumpTo(0);
            await tester.pumpAndSettle();
          }

          // 1. Normal mode: verify all 5 previously-truncated areas & 4 simulation chips
          final plotName = farmController.activePlot!.name;
          _expectNotTruncated(
            tester,
            find.descendant(
              of: find.byType(Clay3DCard).first,
              matching: find.text(plotName),
            ),
            'Hero plot title ($plotName)',
          );
          _expectNotTruncated(
            tester,
            find.textContaining('thuận lợi bón phân đúng chu kỳ.'),
            'Hero weather advisory (normal)',
          );
          _expectNotTruncated(
            tester,
            find.text('Chu kỳ co giãn'),
            'Hero water-tube header',
          );
          _expectNotTruncated(
            tester,
            find.text('Ổn định · 2 tuần'),
            'Hero water-tube status caption',
          );

          // Main fertilizer footer: must NOT duplicate NPK ratio in parentheses
          final fertFinder = find.textContaining('Phân chủ lực:');
          _expectNotTruncated(tester, fertFinder, 'Main fertilizer footer');
          final fertText = tester.widget<Text>(fertFinder.first).data ?? '';
          expect(
            RegExp(r'(\d+-\d+-\d+).*\(\1').hasMatch(fertText),
            isFalse,
            reason: 'Fertilizer footer duplicated NPK ratio: $fertText',
          );

          // All 4 simulation chips render cleanly inside viewport bounds
          for (final chipLabel in const [
            'Thực tế hiện tại',
            'Giả lập mưa to >80%',
            'Giả lập nắng 37°C',
            '+3 ngày tạm ngưng quá liều',
          ]) {
            final chipFinder = find.text(chipLabel);
            expect(chipFinder, findsOneWidget);
            final rect = tester.getRect(chipFinder);
            expect(rect.left, greaterThanOrEqualTo(0));
            expect(rect.right, lessThanOrEqualTo(viewport.width));
          }

          // Scroll down slightly to verify timeline milestones water-tube strip
          final stripHeaderFinder = find.text('Mốc co giãn 14 ngày');
          await tester.scrollUntilVisible(
            stripHeaderFinder,
            180,
            scrollable: verticalScrollable,
          );
          await tester.pumpAndSettle();
          _expectNotTruncated(
            tester,
            stripHeaderFinder,
            'Timeline water-tube strip header',
          );
          expect(tester.takeException(), isNull);

          // 2. Heavy rain mode
          await scrollToTop();
          final rainChip = find.text('Giả lập mưa to >80%');
          await tester.scrollUntilVisible(
            rainChip,
            160,
            scrollable: verticalScrollable,
          );
          await tester.pumpAndSettle();
          await tester.tap(rainChip);
          await tester.pumpAndSettle();
          await scrollToTop();
          expect(find.text('Mưa lớn'), findsOneWidget);
          _expectNotTruncated(
            tester,
            find.textContaining('tránh rửa trôi phân.'),
            'Hero weather advisory (heavy rain)',
          );
          _expectNotTruncated(
            tester,
            find.textContaining('Co giãn +'),
            'Hero water-tube status (heavy rain)',
          );
          expect(tester.takeException(), isNull);

          // 3. Extreme heat 37°C mode
          final heatChip = find.text('Giả lập nắng 37°C');
          await tester.scrollUntilVisible(
            heatChip,
            160,
            scrollable: verticalScrollable,
          );
          await tester.pumpAndSettle();
          await tester.tap(heatChip);
          await tester.pumpAndSettle();
          await scrollToTop();
          expect(find.text('Nắng gắt'), findsOneWidget);
          _expectNotTruncated(
            tester,
            find.textContaining('pha loãng EC 10–15%.'),
            'Hero weather advisory (extreme heat)',
          );
          _expectNotTruncated(
            tester,
            find.text('Hạ EC 12% · Khối 1/3'),
            'Hero water-tube status (extreme heat)',
          );
          _expectNotTruncated(
            tester,
            find.textContaining('pha loãng EC giảm 12%'),
            'Extreme heat EC adjustment note',
          );
          expect(tester.takeException(), isNull);

          // 4. Overdose +3 days pause mode
          final pauseChip = find.text('+3 ngày tạm ngưng quá liều');
          await tester.scrollUntilVisible(
            pauseChip,
            160,
            scrollable: verticalScrollable,
          );
          await tester.pumpAndSettle();
          await tester.tap(pauseChip);
          await tester.pumpAndSettle();
          await scrollToTop();
          await tester.scrollUntilVisible(
            find.text('Mô phỏng tạm ngưng quá liều'),
            160,
            scrollable: verticalScrollable,
          );
          await tester.pumpAndSettle();
          expect(find.text('Mô phỏng tạm ngưng quá liều'), findsOneWidget);
          await scrollToTop();
          _expectNotTruncated(
            tester,
            find.text('Tưới xả · Bón lại +3N'),
            'Hero water-tube status (overdose pause)',
          );
          expect(tester.takeException(), isNull);

          library.dispose();
          farmController.dispose();
        },
      );
    }
  });

  group('CommunityTab — Reaction Bar Anchor, Collapsing FAB & Liquid Glass', () {
    testWidgets(
      'renders cleanly at 390x844, opens floating Reaction Bar without overlap on posts & comments, applies selective Liquid Glass, and collapses/expands FAB on scroll',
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

        // Thêm bài chia sẻ mẫu để danh sách đủ dài kiểm thử cuộn mượt & thu gọn FAB
        await tester.runAsync(() async {
          for (int i = 0; i < 3; i++) {
            await library.createCommunityPost(
              content:
                  'Chia sẻ kinh nghiệm tưới nhỏ giọt luống rau ăn lá đợt ${i + 1}, EC giữ ổn định 1.5 mS/cm và pH 6.1 giúp lá xanh mượt.',
              cropId: 'tomato',
            );
          }
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: CommunityTab(
              library: library,
              reactionController: reactions,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        // 1. Selective Liquid Glass verification:
        // - Active filter pill uses LiquidGlassSurface
        final activeFilterFinder =
            find.byKey(const ValueKey<String>('community_filter_active_Tất cả'));
        expect(activeFilterFinder, findsOneWidget);
        expect(
          tester.widget(activeFilterFinder),
          isA<LiquidGlassSurface>(),
        );

        // - Post cards stay clean white (isLiquidGreen == false)
        final postCards = tester.widgetList<Clay3DCard>(find.byType(Clay3DCard));
        expect(postCards, isNotEmpty);
        for (final card in postCards) {
          expect(card.isLiquidGreen, isFalse);
        }

        // - Feed ListView has generous bottom scroll padding (>= 120)
        final feedListFinder = find.byWidgetPredicate(
          (w) => w is ListView && w.scrollDirection == Axis.vertical,
        );
        expect(feedListFinder, findsOneWidget);
        final feedList = tester.widget<ListView>(feedListFinder);
        final resolvedPadding =
            feedList.padding?.resolve(TextDirection.ltr) ?? EdgeInsets.zero;
        expect(resolvedPadding.bottom, greaterThanOrEqualTo(120.0));

        // 2. FAB initially expanded ("Đăng bài"), collapses smoothly on scroll down, expands back at top
        final expandedFabFinder =
            find.byKey(const ValueKey<String>('community_fab_expanded'));
        final compactFabFinder =
            find.byKey(const ValueKey<String>('community_fab_compact'));
        expect(expandedFabFinder, findsOneWidget);
        expect(compactFabFinder, findsNothing);
        final expandedFabWidth = tester.getSize(expandedFabFinder).width;

        // Scroll down past 48px threshold
        await tester.drag(feedListFinder, const Offset(0, -320));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(compactFabFinder, findsOneWidget);
        expect(expandedFabFinder, findsNothing);
        final compactFabWidth = tester.getSize(compactFabFinder).width;
        expect(compactFabWidth, lessThan(expandedFabWidth));

        // Scroll back to top -> FAB expands back to "Đăng bài"
        final feedScrollable = find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        );
        tester.state<ScrollableState>(feedScrollable).position.jumpTo(0);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(expandedFabFinder, findsOneWidget);
        expect(compactFabFinder, findsNothing);

        // 3. Filter to "Chuyên gia trả lời" so seed_post_1 (Nguyễn Văn Nam) is at the top
        await tester.tap(find.text('Chuyên gia trả lời'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        expect(
          find.byKey(
            const ValueKey<String>('community_filter_active_Chuyên gia trả lời'),
          ),
          findsOneWidget,
        );
        expect(find.text('Nguyễn Văn Nam'), findsOneWidget);

        // "✓ Chuyên gia trả lời" badge is rendered inside LiquidGlassSurface
        final expertBadgeGlass = find.ancestor(
          of: find.text('✓ Chuyên gia trả lời'),
          matching: find.byType(LiquidGlassSurface),
        );
        expect(expertBadgeGlass, findsWidgets);

        // 4. Open Floating Reaction Bar on Nguyễn Văn Nam's post (seed_post_1)
        final postPickerFinder =
            find.byKey(const ValueKey<String>('post_picker_btn_seed_post_1'));
        expect(postPickerFinder, findsOneWidget);
        final triggerRect = tester.getRect(postPickerFinder);
        final commentCountRect =
            tester.getRect(find.textContaining('bình luận').first);

        await tester.tap(postPickerFinder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));

        final backdropFinder =
            find.byKey(const ValueKey<String>('reaction_picker_backdrop'));
        final barFinder =
            find.byKey(const ValueKey<String>('floating_reaction_bar'));
        expect(backdropFinder, findsOneWidget);
        expect(barFinder, findsOneWidget);

        // Floating bar uses frosted LiquidGlassSurface pill (borderRadius == 999)
        final barGlass = tester.widget<LiquidGlassSurface>(
          find.descendant(
            of: barFinder,
            matching: find.byType(LiquidGlassSurface),
          ),
        );
        expect(barGlass.borderRadius, 999.0);

        // Clamped cleanly within 16px horizontal screen margins, positioned cleanly above trigger,
        // and spans cleanly over the full card width so no text peeks behind its right edge
        final barRect = tester.getRect(barFinder);
        expect(barRect.left, greaterThanOrEqualTo(15.5));
        expect(barRect.right, lessThanOrEqualTo(390.0 - 15.5));
        expect(barRect.bottom, lessThanOrEqualTo(triggerRect.top + 1.0));
        expect(barRect.right, greaterThanOrEqualTo(commentCountRect.right));

        // Select 🌿 Tuyệt vời on the shared post
        await tester.tap(
          find.byKey(const ValueKey<String>('reaction_option_fresh')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          reactions.reactionForPost('seed_post_1'),
          CommunityReactionType.fresh,
        );
        expect(barFinder, findsNothing);

        // Active reaction count pill & summary pill upgrade to LiquidGlassSurface
        final activeReactionPillGlass = find.ancestor(
          of: find.text('🌿').first,
          matching: find.byType(LiquidGlassSurface),
        );
        expect(activeReactionPillGlass, findsWidgets);

        // Wait for particle burst completion
        await tester.pump(const Duration(milliseconds: 700));

        // 5. Open post detail sheet and react on KS. Mai Hoàng's comment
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

        expect(barFinder, findsOneWidget);
        final commentBarRect = tester.getRect(barFinder);
        expect(commentBarRect.left, greaterThanOrEqualTo(15.5));
        expect(commentBarRect.right, lessThanOrEqualTo(390.0 - 15.5));

        await tester.tap(
          find.byKey(const ValueKey<String>('reaction_option_insight')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          reactions.reactionForComment('seed_c1'),
          CommunityReactionType.insight,
        );

        await tester.pump(const Duration(milliseconds: 700));
        expect(tester.takeException(), isNull);

        reactions.dispose();
        library.dispose();
      },
    );
  });
}
