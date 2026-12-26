import 'dart:convert';

import 'package:agro_ot_mobile/data/datasources/remote/agro_api_client.dart';
import 'package:agro_ot_mobile/data/models/agri_models.dart';
import 'package:agro_ot_mobile/data/repositories/agri_library_repository.dart';
import 'package:agro_ot_mobile/domain/entities/crop_bed.dart';
import 'package:agro_ot_mobile/presentation/state/farm_nutrition_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeCommunityApiClient extends AgroApiClient {
  final List<CommunityPostModel> remotePosts;

  const _FakeCommunityApiClient(this.remotePosts);

  @override
  Future<List<CommunityPostModel>?> fetchCommunityPosts() async => remotePosts;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Must-fix #1: Open-Meteo Vietnam hour parsing', () {
    test('picks current Asia/Bangkok hour instead of midnight probs[0]', () {
      final hourlyProbs = List<int>.filled(24, 5);
      hourlyProbs[0] = 95; // 00:00 nửa đêm
      hourlyProbs[14] = 75; // 14:00 giờ VN = 07:00 UTC

      final advisory = AgroApiClient.parseOpenMeteoAdvisory(
        {
          'current': {
            'temperature_2m': 28.0,
            'relative_humidity_2m': 70,
            'wind_speed_10m': 6.0,
            'weather_code': 1,
          },
          'hourly': {
            'precipitation_probability': hourlyProbs,
          },
        },
        locationName: 'Đà Lạt',
        nowUtc: DateTime.utc(2026, 6, 1, 7, 30),
      );

      expect(advisory, isNotNull);
      expect(advisory!.rainProbabilityPct, 75);
      expect(advisory.sprayLevel, 'bad');
    });
  });

  group('Must-fix #2: updateBedGrowthStage for non-8-preset crops', () {
    test('uses AgriCrop stage targets instead of resetting to Rau xà lách', () {
      final controller = FarmNutritionController();
      const potato = AgriCrop(
        id: 'potato',
        slug: 'potato',
        nameVi: 'Khoai tây',
        nameEn: 'Potato',
        scientificName: 'Solanum tuberosum',
        category: 'Củ & Gia vị',
        emoji: '🥔',
        cycleDaysMin: 80,
        cycleDaysMax: 110,
        phMin: 5.5,
        phMax: 6.2,
        ecMin: 1.6,
        ecMax: 2.5,
        sensitivityFactor: 1.2,
        expertPhHighPenalty: 0.4,
        sunlight: 'Nắng toàn phần',
        watering: 'Đều ẩm',
        shortSummary: 'Cây củ cần Kali cao giai đoạn tạo củ.',
        accentColor: Color(0xFF8D6E63),
        tintColor: Color(0xFFEFEBE9),
        sourceRef: 'FAO EcoCrop',
        stages: [
          AgriCropStage(
            stageCode: 'seedling',
            title: 'Cây con',
            dayStart: 1,
            dayEnd: 20,
            duration: '1-20',
            idealPh: 5.6,
            idealEc: 1.5,
            tips: [],
          ),
          AgriCropStage(
            stageCode: 'fruiting',
            title: 'Tạo củ',
            dayStart: 61,
            dayEnd: 110,
            duration: '61-110',
            idealPh: 5.7,
            idealEc: 2.4,
            tips: [],
          ),
        ],
      );

      controller.addCropBedFromAgriCrop(
        crop: potato,
        stage: GrowthStage.seedling,
        plantCount: 40,
      );
      final addedBed = controller.beds.last;
      expect(addedBed.targetPh, 5.6);
      expect(addedBed.targetEc, 1.5);

      controller.updateBedGrowthStage(addedBed.id, GrowthStage.fruiting);
      final updated = controller.beds.firstWhere((b) => b.id == addedBed.id);
      expect(updated.growthStage, GrowthStage.fruiting);
      expect(updated.targetPh, 5.7);
      expect(updated.targetEc, 2.4);
    });
  });

  group('Must-fix #3: Resilient SharedPreferences & community sync', () {
    test('corrupted JSON in SharedPreferences returns safe defaults', () async {
      SharedPreferences.setMockInitialValues({
        'agro_tracked_crops_v1': '{corrupt-json',
        'agro_diagnosis_history_v1': 'not-a-list',
        'agro_saved_recipes_v1': '[broken',
        'agro_recent_calculations_v1': '12345',
        'agro_community_posts_v1': '{bad',
      });

      const repo = AgriLibraryRepository();
      expect((await repo.loadTrackedCrops()).length, 4);
      expect(await repo.loadDiagnosisHistory(), isEmpty);
      expect(await repo.loadSavedRecipes(), isEmpty);
      expect(await repo.loadRecentCalculations(), isEmpty);
    });

    test('remote community sync preserves local imagesBase64 and offline posts',
        () async {
      final localPosts = [
        CommunityPostModel(
          id: 'post_local_1',
          author: 'Người làm vườn',
          location: 'Đà Lạt',
          cropId: 'tomato',
          cropTag: 'Cà chua',
          cropEmoji: '🍅',
          content: 'Lá cà chua bị đốm nâu',
          likesCount: 0,
          likedByMe: false,
          hasExpertReply: false,
          comments: const [],
          createdAt: DateTime(2026, 6, 1),
          imagesBase64: const ['QUJD'],
        ),
        CommunityPostModel(
          id: 'post_offline_only',
          author: 'Người làm vườn',
          location: 'Đà Lạt',
          cropId: 'lettuce',
          cropTag: 'Xà lách',
          cropEmoji: '🥬',
          content: 'Bài viết lúc mất mạng',
          likesCount: 0,
          likedByMe: false,
          hasExpertReply: false,
          comments: const [],
          createdAt: DateTime(2026, 6, 2),
          imagesBase64: const ['REVG'],
        ),
      ];

      SharedPreferences.setMockInitialValues({
        'agro_community_posts_v1':
            jsonEncode(localPosts.map((e) => e.toJson()).toList()),
      });

      final remotePosts = [
        CommunityPostModel(
          id: 'server_uuid_1',
          author: 'Người làm vườn',
          location: 'Đà Lạt',
          cropId: 'tomato',
          cropTag: 'Cà chua',
          cropEmoji: '🍅',
          content: 'Lá cà chua bị đốm nâu',
          likesCount: 3,
          likedByMe: false,
          hasExpertReply: false,
          comments: const [],
          createdAt: DateTime(2026, 6, 1),
          imagesBase64: const [],
        ),
      ];

      final repo = AgriLibraryRepository(
        apiClient: _FakeCommunityApiClient(remotePosts),
      );
      final merged = await repo.loadCommunityPosts();

      expect(merged.length, 2);
      final synced = merged.firstWhere((p) => p.id == 'server_uuid_1');
      expect(synced.imagesBase64, ['QUJD']);
      final offline = merged.firstWhere((p) => p.id == 'post_offline_only');
      expect(offline.imagesBase64, ['REVG']);
    });
  });
}
