import 'http_transport_stub.dart'
    if (dart.library.io) 'http_transport_io.dart'
    if (dart.library.js_interop) 'http_transport_web.dart' as impl;

/// Giao diện HTTP JSON đa nền tảng (Mobile/Desktop dùng dart:io, Web dùng Fetch API),
/// không cần cài thêm package ngoài.
Future<Map<String, dynamic>?> httpRequestJson({
  required String method,
  required String url,
  Map<String, dynamic>? body,
  Map<String, String>? headers,
  Duration timeout = const Duration(milliseconds: 3500),
}) {
  return impl.httpRequestJson(
    method: method,
    url: url,
    body: body,
    headers: headers,
    timeout: timeout,
  );
}
