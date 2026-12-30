import 'dart:convert';

import 'package:agro_ot_mobile/core/theme/plantix_theme.dart';
import 'package:agro_ot_mobile/core/utils/local_image_store.dart';
import 'package:agro_ot_mobile/data/datasources/remote/agro_api_client.dart';
import 'package:agro_ot_mobile/data/models/agri_models.dart';
import 'package:agro_ot_mobile/data/repositories/agri_library_repository.dart';
import 'package:agro_ot_mobile/domain/entities/crop_bed.dart';
import 'package:agro_ot_mobile/presentation/screens/tabs/profile_tab.dart';
import 'package:agro_ot_mobile/presentation/state/agri_library_controller.dart';
import 'package:agro_ot_mobile/presentation/state/farm_nutrition_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// 1x1 transparent PNG
const String _kSamplePngBase64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+a6x8AAAAASUVORK5CYII=';

class _FakeOnlineApiClient extends AgroApiClient {
  String? lastPatchedDisplayName;
  String? lastPatchedLocationName;
  String? lastPostedContent;
  List<String> lastPostedImages = const [];
  String? lastCommentPostId;
  String? lastCommentContent;
  String? lastCommentImageBase64;
  String? lastLikedPostId;

  _FakeOnlineApiClient() : super(baseUrl: 'http://fake.local');

  @override
  Future<bool> checkHealth() async => true;

  @override
  Future<List<CommunityPostModel>?> fetchCommunityPosts() async => null;

  @override
  Future<Map<String, dynamic>?> patchUserProfile({
    String? displayName,
    String? locationName,
    double? latitude,
    double? longitude,
  }) async {
    lastPatchedDisplayName = displayName;
    lastPatchedLocationName = locationName;
    return {'status': 'updated'};
  }

  @override
  Future<Map<String, dynamic>?> postCommunityQuestion({
    required String? cropId,
    required String location,
    required String content,
    List<String> imagesBase64 = const [],
  }) async {
    lastPostedContent = content;
    lastPostedImages = List<String>.of(imagesBase64);
    return {
      'id': 'server-uuid-post-99',
      'content': content,
      'imagesBase64': imagesBase64,
    };
  }

  @override
  Future<Map<String, dynamic>?> postCommunityComment({
    required String postId,
    required String content,
    String? imageBase64,
  }) async {
    lastCommentPostId = postId;
    lastCommentContent = content;
    lastCommentImageBase64 = imageBase64;
    return {
      'id': 'server-uuid-cmt-77',
      'postId': postId,
      'content': content,
      if (imageBase64 != null) 'imageBase64': imageBase64,
    };
  }

  @override
  Future<Map<String, dynamic>?> toggleCommunityLike(String postId) async {
    lastLikedPostId = postId;
    return {'postId': postId, 'liked': true, 'likesCount': 1};
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Đợt 1 — FAO EcoCrop single source of truth', () {
    test(
      'FarmNutritionController syncs FAO crops_library.json and applies FAO stage targets',
      () async {
        const repo = AgriLibraryRepository();
        final local = await repo.loadLocalOpenLibrary();
        expect(local.crops.length, 25);

        final lettuce = local.crops.firstWhere((c) => c.id == 'lettuce');
        final bellPepper = local.crops.firstWhere((c) => c.id == 'bell_pepper');
        expect(lettuce.expertPhHighPenalty, closeTo(0.2, 1e-6));
        expect(bellPepper.emoji, '🌶️');

        final nutrition = FarmNutritionController();
        nutrition.syncFaoCropCatalog(local.crops);
        expect(nutrition.faoCatalog.length, 25);

        // Update initial lettuce bed stage -> pulls exact FAO stage target & penalty
        final lettuceBed = nutrition.beds.firstWhere(
          (b) => b.cropType.toLowerCase().contains('xà lách'),
        );
        nutrition.updateBedGrowthStage(lettuceBed.id, GrowthStage.fruiting);
        final updatedBed = nutrition.beds.firstWhere(
          (b) => b.id == lettuceBed.id,
        );
        final expectedFao = lettuce.targetForStage(GrowthStage.fruiting);
        expect(updatedBed.targetPh, closeTo(expectedFao.$1, 1e-6));
        expect(updatedBed.targetEc, closeTo(expectedFao.$2, 1e-6));
        expect(updatedBed.expertPhHighPenalty, closeTo(0.2, 1e-6));
      },
    );
  });

  group('Đợt 1 — Community sync, local image file store & editable profile', () {
    test(
      'Offloads community images out of SharedPreferences, syncs post UUID and comment imageBase64',
      () async {
        final fakeApi = _FakeOnlineApiClient();
        final controller = AgriLibraryController(
          repository: AgriLibraryRepository(apiClient: fakeApi),
        );
        await Future<void>.delayed(const Duration(milliseconds: 120));
        expect(controller.isBackendOnline, isTrue);

        // 1. Update farmer profile and verify persistence + backend PATCH
        await controller.updateUserProfile(
          displayName: 'Nguyễn Minh Tâm',
          locationName: 'Đơn Dương, Lâm Đồng',
        );
        expect(controller.userDisplayName, 'Nguyễn Minh Tâm');
        expect(controller.userLocationName, 'Đơn Dương, Lâm Đồng');
        expect(fakeApi.lastPatchedDisplayName, 'Nguyễn Minh Tâm');
        expect(fakeApi.lastPatchedLocationName, 'Đơn Dương, Lâm Đồng');

        // 2. Create community post with image -> receives server UUID & offloads image to local file
        await controller.createCommunityPost(
          content: 'Cà chua ra hoa đợt 2 nên giữ EC bao nhiêu?',
          cropId: 'tomato',
          imagesBase64: const [_kSamplePngBase64],
        );

        final createdPost = controller.communityPosts.first;
        expect(createdPost.id, 'server-uuid-post-99');
        expect(createdPost.author, 'Nguyễn Minh Tâm');
        expect(createdPost.location, 'Đơn Dương');
        expect(fakeApi.lastPostedImages, [_kSamplePngBase64]);
        expect(createdPost.imagesBase64, hasLength(1));
        expect(isLocalImageRef(createdPost.imagesBase64.first), isTrue);

        // Decoded bytes from local file ref match original PNG bytes
        final decodedPostBytes =
            readImageRefBytesSync(createdPost.imagesBase64.first);
        expect(decodedPostBytes, equals(base64Decode(_kSamplePngBase64)));

        // 3. Like immediately uses server UUID (no 404 on temporary local ID)
        await controller.toggleLikePost(createdPost.id);
        expect(fakeApi.lastLikedPostId, 'server-uuid-post-99');

        // 4. Add comment with image -> sends imageBase64 to backend & updates server comment ID
        await controller.addCommentToPost(
          postId: createdPost.id,
          content: 'Ảnh thực tế lá sáng nay đây ạ',
          imageBase64: _kSamplePngBase64,
        );
        expect(fakeApi.lastCommentPostId, 'server-uuid-post-99');
        expect(fakeApi.lastCommentImageBase64, _kSamplePngBase64);

        final updatedPost = controller.communityPosts.first;
        expect(updatedPost.comments, hasLength(1));
        expect(updatedPost.comments.first.id, 'server-uuid-cmt-77');
        expect(updatedPost.comments.first.author, 'Nguyễn Minh Tâm');
        expect(
          isLocalImageRef(updatedPost.comments.first.imageBase64!),
          isTrue,
        );

        // 5. SharedPreferences JSON must NOT contain the raw base64 blob
        final prefs = await SharedPreferences.getInstance();
        final storedJson = prefs.getString('agro_community_posts_v1') ?? '';
        expect(storedJson, isNotEmpty);
        expect(storedJson.contains(_kSamplePngBase64), isFalse);
        expect(storedJson.contains(kLocalImageRefPrefix), isTrue);

        // 6. Fresh controller instance reloads persisted farmer profile
        final reloaded = AgriLibraryController(
          repository: const AgriLibraryRepository(),
        );
        await Future<void>.delayed(const Duration(milliseconds: 120));
        expect(reloaded.userDisplayName, 'Nguyễn Minh Tâm');
        expect(reloaded.userLocationName, 'Đơn Dương, Lâm Đồng');
      },
    );

    testWidgets(
      'ProfileTab lets farmer edit display name and location via bottom sheet',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final library = AgriLibraryController();
        final nutrition = FarmNutritionController();
        addTearDown(library.dispose);
        addTearDown(nutrition.dispose);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: PlantixTheme.lightTheme(),
            home: ProfileTab(
              nutritionController: nutrition,
              library: library,
              onOpenLibraryTab: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Người làm vườn'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey<String>('profile_edit_button')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const ValueKey<String>('profile_name_input')),
          'Trần Quốc Việt',
        );
        await tester.enterText(
          find.byKey(const ValueKey<String>('profile_location_input')),
          'Mộc Châu, Sơn La',
        );
        await tester.tap(find.byKey(const ValueKey<String>('profile_save_button')));
        await tester.pumpAndSettle();

        expect(library.userDisplayName, 'Trần Quốc Việt');
        expect(library.userLocationName, 'Mộc Châu, Sơn La');
        expect(find.text('Trần Quốc Việt'), findsOneWidget);
        expect(find.textContaining('Mộc Châu, Sơn La'), findsOneWidget);
      },
    );
  });
}
