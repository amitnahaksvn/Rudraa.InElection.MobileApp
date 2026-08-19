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

  /// Optional per-request timeout. Handy for services on free-tier hosts that
  /// cold-start slowly — a null timeout waits indefinitely.
  final Duration? timeout;

  const ApiClient({this.baseUrl = kBaseUrl, this.timeout});

  Map<String, String> get _headers {
    final headers = <String, String>{'Content-Type': 'application/json'};
    final token = TokenStorage.token;
    if (token != null) headers['Authorization'] = 'Bearer $token';
    return headers;
  }

  Future<dynamic> get(String path) async {
    var future = http.get(
      Uri.parse('$baseUrl$path'),
      headers: _headers,
    );
    if (timeout != null) future = future.timeout(timeout!);
    final res = await future;
    _assertOk(res);
    return jsonDecode(res.body);
  }

  Future<dynamic> post(String path, Map<String, dynamic> body) async {
    var future = http.post(
      Uri.parse('$baseUrl$path'),
      headers: _headers,
      body: jsonEncode(body),
    );
    if (timeout != null) future = future.timeout(timeout!);
    final res = await future;
    _assertOk(res);
    if (res.body.isEmpty) return null;
    return jsonDecode(res.body);
  }

  Future<dynamic> delete(String path) async {
    var future = http.delete(
      Uri.parse('$baseUrl$path'),
      headers: _headers,
    );
    if (timeout != null) future = future.timeout(timeout!);
    final res = await future;
    _assertOk(res);
    if (res.body.isEmpty) return null;
    return jsonDecode(res.body);
  }

  void _assertOk(http.Response res) {
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException(res.statusCode, res.body);
    }
  }
}
