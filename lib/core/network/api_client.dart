import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../constants/api_constants.dart';
import '../storage/token_storage.dart';

class ApiException implements Exception {
  final int statusCode;
  final String body;
  const ApiException(this.statusCode, this.body);

  @override
  String toString() => 'ApiException($statusCode): $body';
}

class ApiClient {
  /// Host this client talks to. Defaults to the election WebAPI ([kBaseUrl]);
  /// pass another (e.g. [kNewsBaseUrl]) for a different backend service.
  final String baseUrl;
  final http.Client? transport;

  /// Per-request timeout. Defaults to 25 seconds so stalled cellular networks
  /// never leave a screen spinning indefinitely while still accommodating
  /// backend cold starts. Pass a longer duration explicitly if needed.
  static const Duration defaultTimeout = Duration(seconds: 25);
  final Duration? timeout;

  const ApiClient({
    this.baseUrl = kBaseUrl,
    this.timeout = defaultTimeout,
    this.transport,
  });

  Map<String, String> get _headers {
    final headers = <String, String>{'Content-Type': 'application/json'};
    final token = TokenStorage.token;
    if (token != null) headers['Authorization'] = 'Bearer $token';
    return headers;
  }

  Future<dynamic> get(String path) async {
    final res = await _send(
      (headers) => (transport?.get ?? http.get)(
        Uri.parse('$baseUrl$path'),
        headers: headers,
      ),
    );
    return jsonDecode(res.body);
  }

  /// Upper bound on in-memory cached public responses so long reading sessions
  /// do not grow memory without limit.
  static const int _maxCacheEntries = 100;

  /// Answers read by [getPublic], by address and by which transport asked: a
  /// client with a transport of its own (a test) never shares an entry with
  /// another.
  static final Map<String, ({DateTime at, Future<dynamic> value})> _cache = {};

  /// Reads an endpoint the API answers without a sign-in (the feed, the
  /// summaries, the map).
  ///
  /// Unlike [get] it never waits for the sign-in to be renewed and sends no
  /// token: after hours away the access token has expired, and every first
  /// screen used to sit behind a refresh round trip for an answer that is the
  /// same for everyone. A renewal that is due starts in the background instead,
  /// so the next call that needs the account finds it done.
  ///
  /// With [cacheFor] an answer already read that recently is returned again,
  /// and a read still in flight is shared, so a screen opened a moment after
  /// the app warmed it up does not ask twice.
  Future<dynamic> getPublic(String path, {Duration? cacheFor}) {
    if (TokenStorage.needsRefresh) {
      unawaited(
        _renew(TokenStorage.token).then<void>((_) {}, onError: (Object _) {}),
      );
    }
    Future<dynamic> load() async {
      final res = await _timed(
        (transport?.get ?? http.get)(
          Uri.parse('$baseUrl$path'),
          headers: const {'Content-Type': 'application/json'},
        ),
      );
      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw ApiException(res.statusCode, res.body);
      }
      return jsonDecode(res.body);
    }

    if (cacheFor == null) return load();
    final key = '${identityHashCode(transport)}|$baseUrl$path';
    final now = DateTime.now();
    final hit = _cache[key];
    if (hit != null && now.difference(hit.at) < cacheFor) return hit.value;
    if (_cache.length >= _maxCacheEntries) {
      _cache.remove(_cache.keys.first);
    }
    final value = load();
    _cache[key] = (at: now, value: value);
    // A failed read is dropped, so the next call tries again.
    unawaited(
      value.then<void>(
        (_) {},
        onError: (Object _) {
          if (identical(_cache[key]?.value, value)) _cache.remove(key);
        },
      ),
    );
    return value;
  }

  Future<dynamic> post(String path, Map<String, dynamic> body) async {
    final res = await _send(
      (headers) => (transport?.post ?? http.post)(
        Uri.parse('$baseUrl$path'),
        headers: headers,
        body: jsonEncode(body),
      ),
    );
    if (res.body.isEmpty) return null;
    return jsonDecode(res.body);
  }

  Future<dynamic> put(String path, Map<String, dynamic> body) async {
    final res = await _send(
      (headers) => (transport?.put ?? http.put)(
        Uri.parse('$baseUrl$path'),
        headers: headers,
        body: jsonEncode(body),
      ),
    );
    if (res.body.isEmpty) return null;
    return jsonDecode(res.body);
  }

  Future<dynamic> delete(String path) async {
    final res = await _send(
      (headers) => (transport?.delete ?? http.delete)(
        Uri.parse('$baseUrl$path'),
        headers: headers,
      ),
    );
    if (res.body.isEmpty) return null;
    return jsonDecode(res.body);
  }

  /// Sends with the current access token, renewing it first when it is about
  /// to expire, and once more if the API refuses it anyway.
  Future<http.Response> _send(
    Future<http.Response> Function(Map<String, String> headers) request,
  ) async {
    if (TokenStorage.needsRefresh) await _renew(TokenStorage.token);
    final requestToken = TokenStorage.token;
    final requestAccount = TokenStorage.accountId;
    final res = await _timed(request(_headers));
    // Only ever retried as the account that made it: after a switch of
    // account the 401 is stale, and the request isn't the new account's.
    if (res.statusCode == 401 &&
        requestToken != null &&
        requestAccount == TokenStorage.accountId) {
      final renewal = await _renew(requestToken);
      if (renewal == _Renewal.renewed) {
        final retried = await _timed(request(_headers));
        await _assertOk(retried, TokenStorage.token);
        return retried;
      }
      // Offline, or the API is briefly unwell: the sign-in may well still be
      // good, so this request fails without signing anyone out.
      if (renewal == _Renewal.unavailable) throw ApiException(401, res.body);
    }
    await _assertOk(res, requestToken);
    return res;
  }

  Future<http.Response> _timed(Future<http.Response> future) =>
      timeout == null ? future : future.timeout(timeout!);

  /// The refresh in flight, shared by every request that needs it: each
  /// refresh token works once, so two refreshes at once would look like a
  /// stolen token and end the sign-in.
  static Future<_Renewal>? _renewing;

  Future<_Renewal> _renew(String? staleToken) {
    // Another request has renewed since this one was sent.
    if (staleToken != TokenStorage.token && TokenStorage.isAuthenticated) {
      return Future.value(_Renewal.renewed);
    }
    if (TokenStorage.refreshToken == null) return Future.value(_Renewal.ended);
    return _renewing ??= _refresh().whenComplete(() => _renewing = null);
  }

  Future<_Renewal> _refresh() async {
    final accessToken = TokenStorage.token;
    final refreshToken = TokenStorage.refreshToken!;
    final http.Response res;
    try {
      res = await _timed(
        (transport?.post ?? http.post)(
          Uri.parse('$kBaseUrl/auth/token/refresh'),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({'refreshToken': refreshToken}),
        ),
      );
    } catch (_) {
      return _Renewal.unavailable;
    }
    if (res.statusCode == 401) {
      await TokenStorage.clear(expired: true, expectedToken: accessToken);
      return _Renewal.ended;
    }
    if (res.statusCode != 200) return _Renewal.unavailable;
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    // Signed out, or into another account, while this was in flight.
    if (TokenStorage.token != accessToken) return _Renewal.unavailable;
    await TokenStorage.renew(
      data['token'] as String,
      refreshToken: data['refreshToken'] as String,
      refreshExpiresAt: DateTime.tryParse(
        data['refreshTokenExpiresAt'] as String? ?? '',
      ),
    );
    return _Renewal.renewed;
  }

  Future<void> _assertOk(http.Response res, String? requestToken) async {
    if (res.statusCode == 401 && requestToken != null) {
      await TokenStorage.clear(expired: true, expectedToken: requestToken);
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException(res.statusCode, res.body);
    }
  }
}

enum _Renewal {
  renewed,

  /// The sign-in is over; whoever was signed in must sign in again.
  ended,

  /// Couldn't reach the API to renew.
  unavailable,
}
