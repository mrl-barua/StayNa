import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

/// A captured outbound request, so tests can assert on path/method/query/body.
class RecordedRequest {
  RecordedRequest({
    required this.method,
    required this.path,
    required this.queryParameters,
    required this.headers,
    required this.body,
  });

  final String method;
  final String path;
  final Map<String, dynamic> queryParameters;
  final Map<String, dynamic> headers;

  /// The decoded JSON body when the request data was a JSON map/list; the raw
  /// stringified body otherwise (e.g. FormData). Null for bodyless requests.
  final Object? body;
}

/// The canned reply a [FakeAdapter] route returns for a matched request.
class FakeResponse {
  const FakeResponse({
    this.statusCode = 200,
    this.json,
    this.body,
  });

  /// 204-style empty success.
  const FakeResponse.empty({this.statusCode = 204})
      : json = null,
        body = '';

  final int statusCode;

  /// Encoded to a JSON string when provided (takes precedence over [body]).
  final Object? json;

  /// Raw string body when [json] is not used.
  final String? body;

  String get encoded => json != null ? jsonEncode(json) : (body ?? '');
}

/// Matches an incoming request to a [FakeResponse]. Return null to skip.
typedef RouteMatcher = FakeResponse? Function(RequestOptions options);

/// A hand-rolled [HttpClientAdapter] for Dio that serves canned JSON replies
/// keyed by route matchers — no `http_mock_adapter`/`mockito` dependency.
///
/// Register routes via [on] (exact method+path), or [matcher] for custom logic.
/// All requests are recorded in [requests] for assertions.
class FakeAdapter implements HttpClientAdapter {
  final List<RouteMatcher> _matchers = [];
  final List<RecordedRequest> requests = [];

  /// Registers a route. [method] is matched case-insensitively; [path] matches
  /// against `RequestOptions.path` (the path passed to the Dio call, not the
  /// full URL). When multiple routes match, the first registered one wins.
  void on(
    String method,
    String path, {
    int statusCode = 200,
    Object? json,
    String? body,
  }) {
    _matchers.add((options) {
      if (options.method.toUpperCase() != method.toUpperCase()) return null;
      if (options.path != path) return null;
      return FakeResponse(statusCode: statusCode, json: json, body: body);
    });
  }

  /// Registers a custom matcher for routing logic exact [on] can't express
  /// (e.g. responding by query cursor, or only after N calls).
  void matcher(RouteMatcher m) => _matchers.add(m);

  int get callCount => requests.length;

  RecordedRequest get lastRequest => requests.last;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(
      RecordedRequest(
        method: options.method.toUpperCase(),
        path: options.path,
        queryParameters: Map<String, dynamic>.from(options.queryParameters),
        headers: Map<String, dynamic>.from(options.headers),
        body: _decodeBody(options.data),
      ),
    );

    for (final m in _matchers) {
      final reply = m(options);
      if (reply == null) continue;
      return ResponseBody.fromString(
        reply.encoded,
        reply.statusCode,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }

    throw DioException(
      requestOptions: options,
      error: 'FakeAdapter: no route for ${options.method} ${options.path}',
    );
  }

  Object? _decodeBody(dynamic data) {
    if (data == null) return null;
    if (data is Map || data is List) return data;
    if (data is String) {
      try {
        return jsonDecode(data);
      } catch (_) {
        return data;
      }
    }
    return data; // e.g. FormData — returned as-is.
  }

  @override
  void close({bool force = false}) {}
}

/// Builds a real [Dio] wired to a [FakeAdapter]. The base URL mirrors
/// production so relative paths resolve identically, but no network is touched.
Dio dioWithAdapter(FakeAdapter adapter, {String baseUrl = 'http://test'}) {
  final dio = Dio(BaseOptions(baseUrl: baseUrl));
  dio.httpClientAdapter = adapter;
  return dio;
}
