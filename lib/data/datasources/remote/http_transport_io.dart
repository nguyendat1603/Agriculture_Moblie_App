import 'dart:convert';
import 'dart:io';

Future<Map<String, dynamic>?> httpRequestJson({
  required String method,
  required String url,
  Map<String, dynamic>? body,
  Map<String, String>? headers,
  Duration timeout = const Duration(milliseconds: 3500),
}) async {
  final client = HttpClient()..connectionTimeout = timeout;
  try {
    final uri = Uri.parse(url);
    final req = await client.openUrl(method, uri).timeout(timeout);
    req.headers.set(HttpHeaders.contentTypeHeader, 'application/json; charset=utf-8');
    headers?.forEach((k, v) => req.headers.set(k, v));
    if (body != null) {
      req.write(jsonEncode(body));
    }
    final resp = await req.close().timeout(timeout);
    final raw = await resp.transform(utf8.decoder).join().timeout(timeout);
    if (resp.statusCode >= 200 && resp.statusCode < 300 && raw.trim().isNotEmpty) {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    }
    return null;
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
}
