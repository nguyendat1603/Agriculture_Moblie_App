import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

@JS('fetch')
external JSPromise<JSObject> _jsFetch(JSString url, JSAny init);

Future<Map<String, dynamic>?> httpRequestJson({
  required String method,
  required String url,
  Map<String, dynamic>? body,
  Map<String, String>? headers,
  Duration timeout = const Duration(milliseconds: 3500),
}) async {
  try {
    final hdrs = <String, String>{
      'Content-Type': 'application/json; charset=utf-8',
      ...?headers,
    };
    final initMap = <String, Object?>{
      'method': method,
      'headers': hdrs,
      if (body != null) 'body': jsonEncode(body),
    };
    final jsInit = initMap.jsify();
    if (jsInit == null) return null;

    final resp = await _jsFetch(url.toJS, jsInit).toDart.timeout(timeout);
    final okProp = resp.getProperty<JSBoolean?>('ok'.toJS);
    if (okProp == null || !okProp.toDart) return null;

    final textPromise = resp.callMethod<JSPromise<JSString>>('text'.toJS);
    final raw = (await textPromise.toDart.timeout(timeout)).toDart;
    if (raw.trim().isEmpty) return null;

    final decoded = jsonDecode(raw);
    return decoded is Map<String, dynamic> ? decoded : null;
  } catch (_) {
    return null;
  }
}
