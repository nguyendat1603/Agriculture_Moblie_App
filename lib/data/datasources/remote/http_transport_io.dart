import 'dart:async';
import 'dart:convert';
import 'dart:io';

HttpClient? _sharedClient;
HttpOverrides? _sharedClientOverrides;

HttpClient _getSharedClient() {
  final currentOverrides = HttpOverrides.current;
  if (_sharedClient == null ||
      !identical(_sharedClientOverrides, currentOverrides)) {
    _sharedClient?.close();
    _sharedClientOverrides = currentOverrides;
    _sharedClient = HttpClient()
      ..idleTimeout = const Duration(seconds: 15)
      ..maxConnectionsPerHost = 6
      ..connectionTimeout = const Duration(seconds: 10);
  }
  return _sharedClient!;
}

void _abortQuietly(HttpClientRequest req) {
  unawaited(req.done.then<void>((_) {}, onError: (Object _) {}));
  req.abort();
}

Future<String> _readBodyWithTimeout(
  HttpClientResponse resp,
  Duration timeout,
) {
  final buffer = StringBuffer();
  final completer = Completer<String>();
  late final StreamSubscription<String> sub;
  final timer = Timer(timeout, () {
    if (!completer.isCompleted) {
      unawaited(sub.cancel());
      completer.completeError(
        TimeoutException('HTTP response body timed out', timeout),
      );
    }
  });
  sub = resp.transform(utf8.decoder).listen(
    buffer.write,
    onDone: () {
      timer.cancel();
      if (!completer.isCompleted) {
        completer.complete(buffer.toString());
      }
    },
    onError: (Object error, StackTrace stackTrace) {
      timer.cancel();
      if (!completer.isCompleted) {
        completer.completeError(error, stackTrace);
      }
    },
    cancelOnError: true,
  );
  return completer.future;
}

Future<void> _drainWithTimeout(
  HttpClientResponse resp,
  Duration timeout,
) {
  final completer = Completer<void>();
  late final StreamSubscription<List<int>> sub;
  final timer = Timer(timeout, () {
    if (!completer.isCompleted) {
      unawaited(sub.cancel());
      completer.complete();
    }
  });
  sub = resp.listen(
    (_) {},
    onDone: () {
      timer.cancel();
      if (!completer.isCompleted) {
        completer.complete();
      }
    },
    onError: (Object error, StackTrace stackTrace) {
      timer.cancel();
      if (!completer.isCompleted) {
        completer.complete();
      }
    },
    cancelOnError: true,
  );
  return completer.future;
}

Future<Map<String, dynamic>?> httpRequestJson({
  required String method,
  required String url,
  Map<String, dynamic>? body,
  Map<String, String>? headers,
  Duration timeout = const Duration(milliseconds: 3500),
}) async {
  HttpClientRequest? activeReq;
  var requestClosed = false;
  try {
    final uri = Uri.parse(url);
    final encodedBody = body != null ? jsonEncode(body) : null;
    final client = _getSharedClient();
    final openFuture = client.openUrl(method, uri);
    final req = await openFuture.timeout(
      timeout,
      onTimeout: () {
        unawaited(
          openFuture.then<void>(
            _abortQuietly,
            onError: (Object _) {},
          ),
        );
        throw TimeoutException('HTTP openUrl timed out', timeout);
      },
    );
    activeReq = req;
    req.headers.set(
      HttpHeaders.contentTypeHeader,
      'application/json; charset=utf-8',
    );
    headers?.forEach((k, v) => req.headers.set(k, v));
    if (encodedBody != null) {
      req.write(encodedBody);
    }
    final closeFuture = req.close();
    requestClosed = true;
    final resp = await closeFuture.timeout(
      timeout,
      onTimeout: () {
        req.abort();
        unawaited(
          closeFuture.then<void>(
            (lateResp) =>
                lateResp.drain<void>().then<void>((_) {}, onError: (Object _) {}),
            onError: (Object _) {},
          ),
        );
        throw TimeoutException('HTTP request timed out', timeout);
      },
    );
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      await _drainWithTimeout(resp, timeout);
      return null;
    }
    final raw = await _readBodyWithTimeout(resp, timeout);
    if (raw.trim().isNotEmpty) {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    }
    return null;
  } catch (_) {
    if (activeReq != null && !requestClosed) {
      _abortQuietly(activeReq);
    }
    return null;
  }
}
