import 'package:flutter/foundation.dart';

/// Konfigurasi URL dasar API backend VELOURA berbasis environment compile-time.
///
/// Jangan hardcode alamat IP LAN laptop di source code.
/// Override saat menjalankan Flutter dengan `--dart-define`:
/// - Flutter Web lokal (disarankan host `localhost` agar cookie HttpOnly Sanctum cocok dengan `localhost:8080`):
///   `flutter run -d web-server --web-port=8080 --dart-define=VELOURA_API_BASE_URL=http://localhost:8000/api/v1`
/// - Android Emulator:
///   `flutter run --dart-define=VELOURA_API_BASE_URL=http://10.0.2.2:8000/api/v1`
/// - Perangkat HP pada jaringan Wi-Fi lokal (LAN):
///   `flutter run --dart-define=VELOURA_API_BASE_URL=http://<IP_LAN_LAPTOP>:8000/api/v1`
class ApiConfig {
  ApiConfig._();

  static const String _envBaseUrl = String.fromEnvironment(
    'VELOURA_API_BASE_URL',
    defaultValue: '',
  );

  static String get baseUrl {
    if (_envBaseUrl.trim().isNotEmpty) {
      return _envBaseUrl.trim();
    }
    // Di Web, gunakan host `localhost` agar selaras dengan origin `http://localhost:8080`
    // sehingga HttpOnly session cookie & XSRF-TOKEN Sanctum bekerja sesuai aturan SameSite.
    return kIsWeb
        ? 'http://localhost:8000/api/v1'
        : 'http://127.0.0.1:8000/api/v1';
  }

  static String get serverOrigin {
    final uri = Uri.parse(baseUrl);
    final portSegment = uri.hasPort ? ':${uri.port}' : '';
    return '${uri.scheme}://${uri.host}$portSegment';
  }

  static String get csrfCookieUrl => '$serverOrigin/sanctum/csrf-cookie';

  static String endpoint(String path) {
    final normalizedBase = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return '$normalizedBase$normalizedPath';
  }
}
