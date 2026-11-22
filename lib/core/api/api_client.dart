import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../storage/token_storage.dart';

/// Exception terstruktur — memetakan langsung ke error envelope
/// backend (Phase 6.28, 7.5-7.10): { error: { code, message, ... } }
class ApiException implements Exception {
  final String code;
  final String message;
  final bool retryable;
  final int statusCode;
  ApiException({required this.code, required this.message, this.retryable = false, this.statusCode = 0});

  @override
  String toString() => message;
}

/// Berkas untuk request multipart.
class UploadPart {
  final String field;
  final String fileName;
  final Uint8List bytes;
  const UploadPart({required this.field, required this.fileName, required this.bytes});
}

/// Client HTTP terpusat. SEMUA panggilan API lewat sini — jangan
/// panggil http.get/post langsung dari widget (Phase 6.12).
///
/// Access token berumur 15 menit; saat backend membalas 401 UNAUTHORIZED
/// client menukar refresh token sekali lalu mengulang request. Jika
/// refresh gagal, token dihapus dan [onSessionExpired] dipanggil.
class ApiClient {
  /// Atur saat build: `flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8080/api/v1`
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');

  static String get baseUrl {
    if (_envBaseUrl.isNotEmpty) return _envBaseUrl;
    // Emulator Android menjangkau komputer host lewat 10.0.2.2.
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8080/api/v1';
    }
    return 'http://localhost:8080/api/v1';
  }

  /// Dipasang di main.dart: arahkan pengguna kembali ke layar Masuk.
  static void Function()? onSessionExpired;

  static const Duration _timeout = Duration(seconds: 30);
  static const Duration _uploadTimeout = Duration(seconds: 120);
  static Future<bool>? _refreshing;

  Future<dynamic> get(String path) => _send((h) => http.get(_uri(path), headers: h));

  Future<dynamic> post(String path, {Map<String, dynamic>? body, String? idempotencyKey}) {
    return _send((h) {
      if (idempotencyKey != null) h['Idempotency-Key'] = idempotencyKey;
      return http.post(_uri(path), headers: h, body: jsonEncode(body ?? const <String, dynamic>{}));
    });
  }

  Future<dynamic> patch(String path, {Map<String, dynamic>? body}) {
    return _send((h) => http.patch(_uri(path), headers: h, body: jsonEncode(body ?? const <String, dynamic>{})));
  }

  /// POST multipart/form-data.
  Future<dynamic> multipart(String path, List<UploadPart> parts) {
    return _send((h) async {
      final request = http.MultipartRequest('POST', _uri(path));
      h.remove('Content-Type'); // diisi otomatis beserta boundary
      request.headers.addAll(h);
      for (final p in parts) {
        request.files.add(http.MultipartFile.fromBytes(p.field, p.bytes, filename: p.fileName));
      }
      return http.Response.fromStream(await request.send());
    }, timeout: _uploadTimeout);
  }

  /// Mengunduh isi berkas (mis. PDF) sebagai bytes.
  Future<Uint8List> getBytes(String path) async {
    final res = await _raw((h) => http.get(_uri(path), headers: h), _uploadTimeout);
    if (res.statusCode >= 200 && res.statusCode < 300) return res.bodyBytes;
    throw _errorFrom(res);
  }

  Uri _uri(String path) => Uri.parse('$baseUrl$path');

  Future<Map<String, String>> _headers() async {
    final token = await TokenStorage.getAccessToken();
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  Future<dynamic> _send(
    Future<http.Response> Function(Map<String, String> headers) request, {
    Duration timeout = _timeout,
  }) async {
    final res = await _raw(request, timeout);
    if (res.statusCode >= 200 && res.statusCode < 300) {
      final decoded = _decode(res);
      return decoded == null ? null : decoded['data'];
    }
    throw _errorFrom(res);
  }

  Future<http.Response> _raw(
    Future<http.Response> Function(Map<String, String> headers) request,
    Duration timeout,
  ) async {
    try {
      var res = await request(await _headers()).timeout(timeout);
      if (res.statusCode == 401 && _errorCode(res) == 'UNAUTHORIZED') {
        if (await _refreshSession()) {
          res = await request(await _headers()).timeout(timeout);
        }
      }
      return res;
    } on TimeoutException {
      throw ApiException(code: 'TIMEOUT', message: 'Server tidak merespons. Coba lagi.', retryable: true);
    } on http.ClientException {
      throw ApiException(code: 'NETWORK', message: 'Tidak dapat terhubung ke server. Periksa koneksi Anda.', retryable: true);
    }
  }

  /// Satu proses refresh untuk semua request yang gagal bersamaan
  /// (refresh token sekali pakai — dua refresh paralel akan saling membatalkan).
  Future<bool> _refreshSession() {
    return _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);
  }

  Future<bool> _doRefresh() async {
    final refreshToken = await TokenStorage.getRefreshToken();
    if (refreshToken == null) {
      await _expire();
      return false;
    }
    final http.Response res;
    try {
      res = await http
          .post(_uri('/auth/refresh'),
              headers: const {'Content-Type': 'application/json'}, body: jsonEncode({'refresh_token': refreshToken}))
          .timeout(_timeout);
    } on TimeoutException {
      return false; // jaringan bermasalah: jangan buang sesi
    } on http.ClientException {
      return false;
    }
    if (res.statusCode == 200) {
      final data = _decode(res)?['data'];
      if (data is Map<String, dynamic>) {
        await TokenStorage.saveTokens(
          accessToken: data['access_token'] as String,
          refreshToken: data['refresh_token'] as String,
        );
        return true;
      }
    }
    await _expire();
    return false;
  }

  Future<void> _expire() async {
    await TokenStorage.clear();
    onSessionExpired?.call();
  }

  Map<String, dynamic>? _decode(http.Response res) {
    if (res.bodyBytes.isEmpty) return null;
    try {
      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      return decoded is Map<String, dynamic> ? decoded : null;
    } on FormatException {
      return null;
    }
  }

  String? _errorCode(http.Response res) {
    final err = _decode(res)?['error'];
    return err is Map<String, dynamic> ? err['code'] as String? : null;
  }

  ApiException _errorFrom(http.Response res) {
    final err = _decode(res)?['error'];
    if (err is Map<String, dynamic>) {
      return ApiException(
        code: (err['code'] as String?) ?? 'UNKNOWN_ERROR',
        message: (err['message'] as String?) ?? 'Terjadi kesalahan',
        retryable: (err['retryable'] as bool?) ?? false,
        statusCode: res.statusCode,
      );
    }
    return ApiException(
      code: 'HTTP_${res.statusCode}',
      message: 'Terjadi kesalahan pada server (${res.statusCode})',
      retryable: res.statusCode >= 500,
      statusCode: res.statusCode,
    );
  }
}
