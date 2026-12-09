// ignore_for_file: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
import 'package:http/browser_client.dart';
import 'package:http/http.dart' as http;

http.Client createPlatformHttpClient() {
  final client = BrowserClient()..withCredentials = true;
  return client;
}

String? readXsrfCookieToken() {
  final rawCookie = html.document.cookie;
  if (rawCookie == null || rawCookie.isEmpty) return null;

  for (final pair in rawCookie.split(';')) {
    final trimmed = pair.trim();
    if (trimmed.startsWith('XSRF-TOKEN=')) {
      final value = trimmed.substring('XSRF-TOKEN='.length);
      try {
        return Uri.decodeComponent(value);
      } catch (_) {
        return value;
      }
    }
  }
  return null;
}
