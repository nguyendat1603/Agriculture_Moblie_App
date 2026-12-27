import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:agro_ot_mobile/data/datasources/remote/agro_api_client.dart';
import 'package:agro_ot_mobile/data/datasources/remote/http_transport.dart';
import 'package:agro_ot_mobile/data/models/agri_models.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeHttpHeaders implements HttpHeaders {
  final Map<String, String> values = <String, String>{};

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    values[name.toLowerCase()] = value.toString();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientResponse extends Stream<List<int>>
    implements HttpClientResponse {
  @override
  final int statusCode;
  final List<int> _bytes;
  bool fullyConsumed = false;

  _FakeHttpClientResponse({
    required this.statusCode,
    required String body,
  }) : _bytes = utf8.encode(body);

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    final controller = StreamController<List<int>>();
    if (_bytes.isNotEmpty) {
      controller.add(_bytes);
    }
    controller.close();
    return controller.stream.listen(
      onData,
      onError: onError,
      onDone: () {
        fullyConsumed = true;
        onDone?.call();
      },
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientRequest implements HttpClientRequest {
  final _FakeHttpHeaders _headers = _FakeHttpHeaders();
  final _FakeHttpClientResponse _response;

  _FakeHttpClientRequest(this._response);

  @override
  HttpHeaders get headers => _headers;

  @override
  void write(Object? object) {}

  @override
  Future<HttpClientResponse> close() async => _response;

  @override
  Future<HttpClientResponse> get done async => _response;

  @override
  void abort([Object? exception, StackTrace? stackTrace]) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClient implements HttpClient {
  final Future<HttpClientRequest> Function(String method, Uri url) _onOpenUrl;

  @override
  Duration idleTimeout = Duration.zero;

  @override
  int? maxConnectionsPerHost;

  @override
  Duration? connectionTimeout;

  int openUrlCalls = 0;
  int closeCalls = 0;
  final List<Uri> requestedUris = <Uri>[];

  _FakeHttpClient(this._onOpenUrl);

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) {
    openUrlCalls++;
    requestedUris.add(url);
    return _onOpenUrl(method, url);
  }

  @override
  void close({bool force = false}) {
    closeCalls++;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('AgroApiClient opt-in backend & direct Maps', () {
    test(
      'default AgroApiClient has hasBackend == false and gates backend calls without network',
      () async {
        const client = AgroApiClient();
        expect(client.hasBackend, isFalse);
        expect(const AgroApiClient(baseUrl: '   ').hasBackend, isFalse);

        var httpClientCreated = 0;
        await HttpOverrides.runZoned(
          () async {
            final sampleRecipe = SavedNutritionRecipe(
              id: 'rec_1',
              title: 'Công thức mẫu',
              totalPlants: 50,
              timeLabel: '07:00',
              isMultiCluster: false,
              ph: 6.0,
              ec: 1.6,
              summary: 'Ổn định',
              createdAt: DateTime(2026, 6, 1),
            );

            expect(await client.checkHealth(), isFalse);
            expect(await client.fetchLibrarySync(), isNull);
            expect(
              await client.postSymptomDiagnosis(
                cropId: 'tomato',
                affectedPart: 'leaf',
                symptomTags: const ['yellowing'],
              ),
              isNull,
            );
            expect(await client.postSaveRecipe(sampleRecipe), isNull);
            expect(await client.fetchCommunityPosts(), isNull);
            expect(
              await client.postCommunityQuestion(
                cropId: 'tomato',
                location: 'Đà Lạt',
                content: 'Lá hơi vàng',
              ),
              isNull,
            );
            expect(
              await client.postCommunityComment(
                postId: 'post_1',
                content: 'Kiểm tra pH',
              ),
              isNull,
            );
            expect(await client.toggleCommunityLike('post_1'), isNull);
            expect(
              await client.postAiChat(
                message: 'Xin chào',
                history: const [],
                appContext: const {},
              ),
              isNull,
            );
          },
          createHttpClient: (_) {
            httpClientCreated++;
            fail('Must not issue HTTP requests when hasBackend is false');
          },
        );

        expect(httpClientCreated, 0);
      },
    );

    test('explicit baseUrl enables hasBackend', () {
      const client = AgroApiClient(baseUrl: 'http://127.0.0.1:8080');
      expect(client.hasBackend, isTrue);
    });

    test(
      'searchPlaces and reverseGeocode call Photon/Nominatim directly without backend proxy',
      () async {
        const client = AgroApiClient(baseUrl: 'http://127.0.0.1:8080');
        final requestedHosts = <String>[];

        await HttpOverrides.runZoned(
          () async {
            final places = await client.searchPlaces('Đà Lạt');
            expect(places, isNotEmpty);
            expect(places.first.provider, 'photon');

            final address = await client.reverseGeocode(11.9404, 108.4583);
            expect(address, contains('Đà Lạt'));
          },
          createHttpClient: (_) => _FakeHttpClient((method, uri) async {
            requestedHosts.add(uri.host);
            expect(uri.path, isNot(contains('/api/v1/maps/')));
            if (uri.host == 'photon.komoot.io' && uri.path == '/api/') {
              return _FakeHttpClientRequest(
                _FakeHttpClientResponse(
                  statusCode: 200,
                  body: jsonEncode({
                    'features': [
                      {
                        'geometry': {
                          'coordinates': [108.4583, 11.9404],
                        },
                        'properties': {
                          'name': 'Đà Lạt',
                          'city': 'Đà Lạt',
                          'state': 'Lâm Đồng',
                          'countrycode': 'VN',
                        },
                      },
                      {
                        'geometry': {
                          'coordinates': [108.46, 11.95],
                        },
                        'properties': {
                          'name': 'Phường 1',
                          'city': 'Đà Lạt',
                          'countrycode': 'VN',
                        },
                      },
                      {
                        'geometry': {
                          'coordinates': [108.47, 11.96],
                        },
                        'properties': {
                          'name': 'Phường 2',
                          'city': 'Đà Lạt',
                          'countrycode': 'VN',
                        },
                      },
                    ],
                  }),
                ),
              );
            }
            if (uri.host == 'photon.komoot.io' && uri.path == '/reverse') {
              return _FakeHttpClientRequest(
                _FakeHttpClientResponse(
                  statusCode: 200,
                  body: jsonEncode({
                    'features': [
                      {
                        'properties': {
                          'name': 'Trần Phú',
                          'city': 'Đà Lạt',
                          'state': 'Lâm Đồng',
                        },
                      },
                    ],
                  }),
                ),
              );
            }
            return _FakeHttpClientRequest(
              _FakeHttpClientResponse(statusCode: 404, body: '{}'),
            );
          }),
        );

        expect(requestedHosts, isNotEmpty);
        expect(requestedHosts, everyElement('photon.komoot.io'));
      },
    );
  });

  group('Shared HttpClient in http_transport_io', () {
    test(
      'reuses one pooled HttpClient across requests and drains non-2xx responses',
      () async {
        var createdClients = 0;
        _FakeHttpClient? fakeClient;
        final responses = <_FakeHttpClientResponse>[];

        await HttpOverrides.runZoned(
          () async {
            final first = await httpRequestJson(
              method: 'GET',
              url: 'https://example.test/one',
            );
            final second = await httpRequestJson(
              method: 'GET',
              url: 'https://example.test/not-found',
            );
            final third = await httpRequestJson(
              method: 'POST',
              url: 'https://example.test/two',
              body: const {'hello': 'world'},
            );

            expect(first, {'ok': 1});
            expect(second, isNull);
            expect(third, {'ok': 2});
          },
          createHttpClient: (_) {
            createdClients++;
            fakeClient = _FakeHttpClient((method, uri) async {
              late final _FakeHttpClientResponse resp;
              if (uri.path == '/one') {
                resp = _FakeHttpClientResponse(
                  statusCode: 200,
                  body: '{"ok": 1}',
                );
              } else if (uri.path == '/not-found') {
                resp = _FakeHttpClientResponse(
                  statusCode: 404,
                  body: 'Not found error payload',
                );
              } else {
                resp = _FakeHttpClientResponse(
                  statusCode: 200,
                  body: '{"ok": 2}',
                );
              }
              responses.add(resp);
              return _FakeHttpClientRequest(resp);
            });
            return fakeClient!;
          },
        );

        expect(createdClients, 1);
        expect(fakeClient, isNotNull);
        expect(fakeClient!.openUrlCalls, 3);
        expect(fakeClient!.closeCalls, 0);
        expect(fakeClient!.idleTimeout, const Duration(seconds: 15));
        expect(fakeClient!.maxConnectionsPerHost, 6);
        expect(responses, hasLength(3));
        expect(responses.every((r) => r.fullyConsumed), isTrue);
      },
    );
  });
}
