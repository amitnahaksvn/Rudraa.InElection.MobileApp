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

  /// Optional per-request timeout. Handy for services on free-tier hosts that
  /// cold-start slowly — a null timeout waits indefinitely.
  final Duration? timeout;

  const ApiClient({this.baseUrl = kBaseUrl, this.timeout, this.transport});

  Map<String, String> get _headers {
    final headers = <String, String>{'Content-Type': 'application/json'};
    final token = TokenStorage.token;
    if (token != null) headers['Authorization'] = 'Bearer $token';
    return headers;
  }

  Future<dynamic> get(String path) async {
    final requestToken = TokenStorage.token;
    var future = (transport?.get ?? http.get)(Uri.parse('$baseUrl$path'), headers: _headers);
    if (timeout != null) future = future.timeout(timeout!);
    final res = await future;
    await _assertOk(res, requestToken);
    return jsonDecode(res.body);
  }

  Future<dynamic> post(String path, Map<String, dynamic> body) async {
    final requestToken = TokenStorage.token;
    var future = (transport?.post ?? http.post)(
      Uri.parse('$baseUrl$path'),
      headers: _headers,
      body: jsonEncode(body),
    );
    if (timeout != null) future = future.timeout(timeout!);
    final res = await future;
    await _assertOk(res, requestToken);
    if (res.body.isEmpty) return null;
    return jsonDecode(res.body);
  }

  Future<dynamic> delete(String path) async {
    final requestToken = TokenStorage.token;
    var future = (transport?.delete ?? http.delete)(Uri.parse('$baseUrl$path'), headers: _headers);
    if (timeout != null) future = future.timeout(timeout!);
    final res = await future;
    await _assertOk(res, requestToken);
    if (res.body.isEmpty) return null;
    return jsonDecode(res.body);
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
