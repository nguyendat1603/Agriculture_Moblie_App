import 'package:flutter_test/flutter_test.dart';
import 'package:agro_ot_mobile/data/models/agri_models.dart';

void main() {
  test('post/comment image round trip', () {
    final p = CommunityPostModel(
      id: '1', author: 'a', location: 'l', cropTag: 't', cropEmoji: 'e',
      content: 'c', likesCount: 0, likedByMe: false, hasExpertReply: false,
      comments: [
        CommunityCommentModel(
            id: 'c', author: 'a', content: 'x', isExpertAnswer: false,
            createdAt: DateTime.now(), imageBase64: 'QUJD'),
      ],
      createdAt: DateTime.now(),
      imagesBase64: const ['AA', 'BB'],
    );
    final r = CommunityPostModel.fromJson(p.toJson());
    expect(r.imagesBase64, ['AA', 'BB']);
    expect(r.comments.first.imageBase64, 'QUJD');
  });

  test('old data loads and cap is 3', () {
    final r = CommunityPostModel.fromJson({'id': '1', 'comments': [{'id': 'c'}]});
    expect(r.imagesBase64, isEmpty);
    expect(r.comments.first.imageBase64, isNull);
    final c = CommunityPostModel.fromJson({
      'imagesBase64': ['a', 'b', 'c', 'd']
    });
    expect(c.imagesBase64.length, 3);
  });
}
