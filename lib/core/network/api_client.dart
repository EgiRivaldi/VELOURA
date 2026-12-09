import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:twinslady_kedaton/core/config/api_config.dart';
import 'http_client_factory.dart';

class ApiException implements Exception {
  final int statusCode;
  final String? code;
  final String message;
  final Map<String, List<String>> fieldErrors;
  final Map<String, dynamic>? data;

  const ApiException({
    required this.statusCode,
    required this.message,
    this.code,
    this.fieldErrors = const {},
    this.data,
  });

  String? firstFieldError(String field) {
    final errors = fieldErrors[field];
    if (errors == null || errors.isEmpty) return null;
    return errors.first;
  }

  String get displayMessage {
    if (fieldErrors.isNotEmpty) {
      final firstList = fieldErrors.values.first;
      if (firstList.isNotEmpty) {
        return firstList.first;
      }
    }
    return message;
  }

  @override
  String toString() => displayMessage;
}

/// Klien HTTP terpusat VELOURA.
///
/// - Pada Flutter Web (SPA first-party): menggunakan Sanctum stateful cookie
///   (`withCredentials = true` + `GET /sanctum/csrf-cookie` + header `X-XSRF-TOKEN`)
///   dan tidak menyimpan token autentikasi jangka panjang di `localStorage`.
/// - Pada klien non-web (native/testing): mendukung Bearer token Sanctum di memori.
class ApiClient {
  final http.Client _client;
  final Duration timeout;
  String? _inMemoryBearerToken;
  bool _csrfInitialized = false;

  ApiClient({
    http.Client? client,
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? createPlatformHttpClient();

  void setInMemoryBearerToken(String? token) {
    // Jangan simpan token di browser; Web memakai HttpOnly session cookie
    if (kIsWeb) {
      _inMemoryBearerToken = null;
      return;
    }
    _inMemoryBearerToken = (token != null && token.isNotEmpty) ? token : null;
  }

  void clearSessionCredentials() {
    _inMemoryBearerToken = null;
    _csrfInitialized = false;
  }

  Future<void> ensureCsrfCookie({bool force = false}) async {
    if (!kIsWeb) return;
    if (_csrfInitialized && !force && readXsrfCookieToken() != null) return;

    try {
      final response = await _client
          .get(
            Uri.parse(ApiConfig.csrfCookieUrl),
            headers: const {
              'Accept': 'application/json',
              'X-Requested-With': 'XMLHttpRequest',
            },
          )
          .timeout(timeout);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        _csrfInitialized = true;
      }
    } on TimeoutException {
      throw const ApiException(
        statusCode: 0,
        code: 'timeout',
        message:
            'Koneksi ke server VELOURA terlalu lama. Pastikan backend Laravel berjalan.',
      );
    } catch (_) {
      throw const ApiException(
        statusCode: 0,
        code: 'network_error',
        message:
            'Tidak dapat terhubung ke server VELOURA. Pastikan backend Laravel aktif di alamat API yang dikonfigurasi.',
      );
    }
  }

  Future<Map<String, dynamic>> get(String path) async {
    return _sendRequest(method: 'GET', path: path);
  }

  /// Mengunduh respons biner terautentikasi (mis. gambar QRIS, ekspor CSV/PDF laporan).
  Future<Uint8List> getBytes(
    String path, {
    String accept = 'image/png,image/jpeg,image/webp,*/*',
  }) async {
    final uri = Uri.parse(ApiConfig.endpoint(path));
    final headers = <String, String>{
      'Accept': accept,
      'X-Requested-With': 'XMLHttpRequest',
    };

    if (!kIsWeb && _inMemoryBearerToken != null) {
      headers['Authorization'] = 'Bearer $_inMemoryBearerToken';
    }

    http.Response response;
    try {
      response = await _client.get(uri, headers: headers).timeout(timeout);
    } on TimeoutException {
      throw const ApiException(
        statusCode: 0,
        code: 'timeout',
        message: 'Waktu mengunduh gambar QRIS habis. Silakan coba lagi.',
      );
    } catch (_) {
      throw const ApiException(
        statusCode: 0,
        code: 'network_error',
        message: 'Gagal mengunduh gambar QRIS dari server VELOURA.',
      );
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return response.bodyBytes;
    }

    final parsed = _parseJsonBody(response.body);
    throw _buildApiException(response.statusCode, parsed);
  }

  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? extraHeaders,
  }) async {
    return _sendRequest(
      method: 'POST',
      path: path,
      body: body,
      extraHeaders: extraHeaders,
    );
  }

  Future<Map<String, dynamic>> put(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    return _sendRequest(method: 'PUT', path: path, body: body);
  }

  Future<Map<String, dynamic>> patch(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    return _sendRequest(method: 'PATCH', path: path, body: body);
  }

  Future<Map<String, dynamic>> delete(String path) async {
    return _sendRequest(method: 'DELETE', path: path);
  }

  Future<Map<String, dynamic>> postMultipart(
    String path, {
    required String fieldName,
    required Uint8List bytes,
    required String filename,
    Map<String, String>? fields,
    bool retriedCsrf = false,
  }) async {
    if (kIsWeb) {
      await ensureCsrfCookie(force: retriedCsrf);
    }

    final uri = Uri.parse(ApiConfig.endpoint(path));
    final request = http.MultipartRequest('POST', uri);
    request.headers['Accept'] = 'application/json';
    request.headers['X-Requested-With'] = 'XMLHttpRequest';

    if (kIsWeb) {
      final xsrf = readXsrfCookieToken();
      if (xsrf != null && xsrf.isNotEmpty) {
        request.headers['X-XSRF-TOKEN'] = xsrf;
      }
    } else if (_inMemoryBearerToken != null) {
      request.headers['Authorization'] = 'Bearer $_inMemoryBearerToken';
    }

    if (fields != null && fields.isNotEmpty) {
      request.fields.addAll(fields);
    }

    request.files.add(
      http.MultipartFile.fromBytes(
        fieldName,
        bytes,
        filename: filename,
      ),
    );

    http.Response response;
    try {
      final streamed = await _client.send(request).timeout(timeout);
      response = await http.Response.fromStream(streamed).timeout(timeout);
    } on TimeoutException {
      throw const ApiException(
        statusCode: 0,
        code: 'timeout',
        message: 'Waktu unggah ke server habis. Periksa koneksi Anda lalu coba lagi.',
      );
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
        statusCode: 0,
        code: 'network_error',
        message:
            'Tidak dapat terhubung ke server VELOURA. Pastikan backend Laravel berjalan.',
      );
    }

    if (response.statusCode == 419 && kIsWeb && !retriedCsrf) {
      _csrfInitialized = false;
      return postMultipart(
        path,
        fieldName: fieldName,
        bytes: bytes,
        filename: filename,
        fields: fields,
        retriedCsrf: true,
      );
    }

    final parsed = _parseJsonBody(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return parsed;
    }

    throw _buildApiException(response.statusCode, parsed);
  }

  Future<Map<String, dynamic>> _sendRequest({
    required String method,
    required String path,
    Map<String, dynamic>? body,
    Map<String, String>? extraHeaders,
    bool retriedCsrf = false,
  }) async {
    final isMutating = method != 'GET' && method != 'HEAD';
    if (kIsWeb && isMutating) {
      await ensureCsrfCookie(force: retriedCsrf);
    }

    final uri = Uri.parse(ApiConfig.endpoint(path));
    final headers = <String, String>{
      'Accept': 'application/json',
      'X-Requested-With': 'XMLHttpRequest',
      ...?extraHeaders,
    };

    if (isMutating) {
      headers['Content-Type'] = 'application/json';
    }

    if (kIsWeb) {
      final xsrf = readXsrfCookieToken();
      if (xsrf != null && xsrf.isNotEmpty) {
        headers['X-XSRF-TOKEN'] = xsrf;
      }
    } else if (_inMemoryBearerToken != null) {
      headers['Authorization'] = 'Bearer $_inMemoryBearerToken';
    }

    http.Response response;
    try {
      switch (method) {
        case 'GET':
          response = await _client.get(uri, headers: headers).timeout(timeout);
          break;
        case 'POST':
          response = await _client
              .post(
                uri,
                headers: headers,
                body: jsonEncode(body ?? const <String, dynamic>{}),
              )
              .timeout(timeout);
          break;
        case 'PUT':
          response = await _client
              .put(
                uri,
                headers: headers,
                body: jsonEncode(body ?? const <String, dynamic>{}),
              )
              .timeout(timeout);
          break;
        case 'PATCH':
          response = await _client
              .patch(
                uri,
                headers: headers,
                body: jsonEncode(body ?? const <String, dynamic>{}),
              )
              .timeout(timeout);
          break;
        case 'DELETE':
          response =
              await _client.delete(uri, headers: headers).timeout(timeout);
          break;
        default:
          throw UnsupportedError('HTTP method $method is not supported');
      }
    } on TimeoutException {
      throw const ApiException(
        statusCode: 0,
        code: 'timeout',
        message: 'Waktu koneksi ke server habis. Periksa koneksi Anda lalu coba lagi.',
      );
    } on ApiException {
      rethrow;
    } catch (_) {
      throw const ApiException(
        statusCode: 0,
        code: 'network_error',
        message:
            'Tidak dapat terhubung ke server VELOURA. Pastikan backend Laravel berjalan.',
      );
    }

    // Retry otomatis sekali jika token CSRF kedaluwarsa (HTTP 419) pada SPA Web
    if (response.statusCode == 419 && kIsWeb && isMutating && !retriedCsrf) {
      _csrfInitialized = false;
      return _sendRequest(
        method: method,
        path: path,
        body: body,
        extraHeaders: extraHeaders,
        retriedCsrf: true,
      );
    }

    final parsed = _parseJsonBody(response.body);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return parsed;
    }

    throw _buildApiException(response.statusCode, parsed);
  }

  Map<String, dynamic> _parseJsonBody(String rawBody) {
    if (rawBody.trim().isEmpty) return <String, dynamic>{};
    try {
      final decoded = jsonDecode(rawBody);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
      return <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  ApiException _buildApiException(int statusCode, Map<String, dynamic> body) {
    final code = body['error_code'] is String
        ? body['error_code'] as String
        : (body['code'] is String ? body['code'] as String : null);
    final rawMessage =
        body['message'] is String ? (body['message'] as String).trim() : '';

    final fieldErrors = <String, List<String>>{};
    final errorsMap = body['errors'];
    if (errorsMap is Map<String, dynamic>) {
      for (final entry in errorsMap.entries) {
        if (entry.value is List) {
          fieldErrors[entry.key] = (entry.value as List)
              .map((e) => e.toString())
              .toList(growable: false);
        }
      }
    }

    final fallbackMessage = switch (statusCode) {
      401 => 'Sesi autentikasi tidak valid atau telah berakhir. Silakan masuk kembali.',
      403 => 'Anda tidak memiliki izin untuk mengakses layanan ini.',
      409 => 'Terjadi konflik data akun. Periksa informasi Anda.',
      419 => 'Sesi keamanan CSRF kedaluwarsa. Muat ulang halaman lalu coba lagi.',
      422 => 'Data yang dimasukkan tidak valid. Periksa kembali formulir Anda.',
      429 => 'Terlalu banyak percobaan. Tunggu beberapa saat sebelum mencoba lagi.',
      _ when statusCode >= 500 =>
        'Terjadi kendala pada server VELOURA. Silakan coba beberapa saat lagi.',
      _ => 'Permintaan gagal diproses (HTTP $statusCode).',
    };

    final isSafeServerMessage = statusCode < 500 ||
        (body['success'] == false && code != null && code.isNotEmpty);

    return ApiException(
      statusCode: statusCode,
      code: code,
      message: (isSafeServerMessage && rawMessage.isNotEmpty)
          ? rawMessage
          : fallbackMessage,
      fieldErrors: fieldErrors,
      data: body['data'] is Map<String, dynamic>
          ? body['data'] as Map<String, dynamic>
          : null,
    );
  }
}
