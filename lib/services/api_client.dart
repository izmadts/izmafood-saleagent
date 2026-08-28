import 'dart:async';
import 'dart:convert';
import 'dart:io' show SocketException;

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

/// Thrown for every non-2xx response. [statusCode] is the HTTP status;
/// [errors] is populated only for 422 validation failures.
class ApiException implements Exception {
  final int statusCode;
  final String message;
  final Map<String, List<String>>? errors;

  ApiException(this.statusCode, this.message, {this.errors});

  String? firstErrorFor(String field) => errors?[field]?.first;

  @override
  String toString() => message;
}

class ApiResult {
  final dynamic data;
  final Map<String, dynamic>? meta;
  final String message;

  ApiResult({required this.data, this.meta, required this.message});

  List<dynamic> get listData => (data as List?) ?? const [];
  Map<String, dynamic> get mapData => (data as Map<String, dynamic>?) ?? const {};
}

/// Thin HTTP wrapper around the WSERP `/api/v1/agent` REST API.
/// Handles the {success,message,data,meta} envelope, Bearer auth, and the
/// two distinct error shapes the backend uses (see API docs "Errors" section).
class ApiClient {
  ApiClient._internal();
  static final ApiClient instance = ApiClient._internal();

  static const _storage = FlutterSecureStorage();
  static const _tokenKey = 'api_token';

  /// Fired on every 401 so the app can drop back to the login screen from
  /// anywhere (expired/revoked token, or account deactivated mid-session).
  void Function()? onUnauthorized;

  static String get baseUrl => 'https://ws.izmafood.com/api/v1/agent';

  // The Android Keystore-backed encryption key flutter_secure_storage
  // relies on can become invalid on its own (device restore to new
  // hardware, certain OS/keystore updates, or just enough install/
  // reinstall cycles) - every read/write then throws a raw
  // PlatformException(BadPaddingException) forever, which without this
  // guard crashed the entire app on launch (before the user ever reaches
  // the login screen) with no recovery path except manually clearing app
  // data in Android settings. Self-heal by wiping the corrupted store and
  // falling back to "not logged in" - the user just sees the login screen
  // and can sign back in normally, which writes a fresh, valid key.
  Future<String?> get token async {
    try {
      return await _storage.read(key: _tokenKey);
    } catch (_) {
      await _clearCorruptedStorage();
      return null;
    }
  }

  Future<void> saveToken(String value) async {
    try {
      await _storage.write(key: _tokenKey, value: value);
    } catch (_) {
      await _clearCorruptedStorage();
      await _storage.write(key: _tokenKey, value: value);
    }
  }

  Future<void> clearToken() async {
    try {
      await _storage.delete(key: _tokenKey);
    } catch (_) {
      await _clearCorruptedStorage();
    }
  }

  Future<void> _clearCorruptedStorage() async {
    try {
      await _storage.deleteAll();
    } catch (_) {
      // Nothing more we can do if even a full wipe fails.
    }
  }

  Future<Map<String, String>> _headers({bool auth = true}) async {
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (auth) {
      final t = await token;
      if (t != null && t.isNotEmpty) headers['Authorization'] = 'Bearer $t';
    }
    return headers;
  }

  Uri _uri(String path, [Map<String, dynamic>? query]) {
    final cleanQuery = <String, String>{};
    query?.forEach((k, v) {
      if (v != null && v.toString().isNotEmpty) cleanQuery[k] = v.toString();
    });
    return Uri.parse('$baseUrl$path').replace(
      queryParameters: cleanQuery.isEmpty ? null : cleanQuery,
    );
  }

  Future<ApiResult> get(String path, {Map<String, dynamic>? query, bool auth = true}) {
    return _send(() async => http.get(_uri(path, query), headers: await _headers(auth: auth)));
  }

  Future<ApiResult> post(String path, {Map<String, dynamic>? body, bool auth = true}) {
    return _send(() async => http.post(
          _uri(path),
          headers: await _headers(auth: auth),
          body: jsonEncode(body ?? {}),
        ));
  }

  Future<ApiResult> put(String path, {Map<String, dynamic>? body, bool auth = true}) {
    return _send(() async => http.put(
          _uri(path),
          headers: await _headers(auth: auth),
          body: jsonEncode(body ?? {}),
        ));
  }

  Future<ApiResult> delete(String path, {bool auth = true}) {
    return _send(() async => http.delete(_uri(path), headers: await _headers(auth: auth)));
  }

  /// Multipart form-data POST (file uploads). Unlike [post], the body is
  /// fields + files rather than JSON, so `Content-Type` must be left for
  /// [http.MultipartRequest] to set its own boundary.
  Future<ApiResult> postMultipart(
    String path, {
    Map<String, String>? fields,
    List<http.MultipartFile> files = const [],
    bool auth = true,
  }) {
    return _send(() async {
      final request = http.MultipartRequest('POST', _uri(path));
      final headers = await _headers(auth: auth);
      headers.remove('Content-Type');
      request.headers.addAll(headers);
      if (fields != null) request.fields.addAll(fields);
      request.files.addAll(files);
      final streamed = await request.send();
      return http.Response.fromStream(streamed);
    });
  }

  Future<ApiResult> _send(Future<http.Response> Function() request) async {
    http.Response res;
    try {
      res = await request().timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw ApiException(0, 'Request timed out. Check your connection and try again.');
    } on SocketException {
      throw ApiException(0, 'Could not reach the server. Is it running and reachable?');
    } catch (e) {
      throw ApiException(0, 'Network error: $e');
    }
    return _handle(res);
  }

  ApiResult _handle(http.Response res) {
    Map<String, dynamic> body = const {};
    if (res.body.isNotEmpty) {
      try {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic>) body = decoded;
      } catch (_) {
        // Non-JSON body (e.g. an HTML error page) - fall through with empty body.
      }
    }

    if (res.statusCode == 401) {
      onUnauthorized?.call();
    }

    if (res.statusCode >= 200 && res.statusCode < 300) {
      return ApiResult(
        data: body['data'],
        meta: body['meta'] as Map<String, dynamic>?,
        message: (body['message'] ?? 'OK').toString(),
      );
    }

    Map<String, List<String>>? errors;
    final rawErrors = body['errors'];
    if (rawErrors is Map) {
      errors = rawErrors.map(
        (k, v) => MapEntry(
          k.toString(),
          (v is List) ? v.map((e) => e.toString()).toList() : [v.toString()],
        ),
      );
    }

    final message = (body['message'] as String?) ?? _defaultMessageFor(res.statusCode);
    throw ApiException(res.statusCode, message, errors: errors);
  }

  String _defaultMessageFor(int statusCode) {
    switch (statusCode) {
      case 401:
        return 'Session expired. Please log in again.';
      case 403:
        return 'You do not have permission to do that.';
      case 404:
        return 'Not found.';
      case 422:
        return 'Please check the form and try again.';
      case 429:
        return 'Too many attempts. Please wait a moment and try again.';
      default:
        return 'Something went wrong (HTTP $statusCode). Please try again.';
    }
  }
}
