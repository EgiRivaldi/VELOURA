import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:twinslady_kedaton/firebase_options.dart';

class FirebaseInitState {
  FirebaseInitState._();

  static bool _isInitialized = false;
  static String? _errorMessage;

  static bool get isInitialized => _isInitialized && Firebase.apps.isNotEmpty;
  static String? get errorMessage => _errorMessage;

  /// Menginisialisasi Firebase secara aman.
  /// Pada platform yang belum dikonfigurasi (misal Android/Desktop/VM test),
  /// UnsupportedError ditangani agar aplikasi dan mode demo tetap berjalan normal.
  static Future<bool> initializeSafely() async {
    if (Firebase.apps.isNotEmpty) {
      _isInitialized = true;
      _errorMessage = null;
      return true;
    }

    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      _isInitialized = true;
      _errorMessage = null;
      return true;
    } on UnsupportedError {
      _isInitialized = false;
      _errorMessage = kIsWeb
          ? 'Konfigurasi Firebase Web belum tersedia.'
          : 'Firebase belum dikonfigurasi untuk platform ini.';
      return false;
    } catch (_) {
      _isInitialized = false;
      _errorMessage =
          'Gagal menginisialisasi Firebase. Periksa konfigurasi proyek Firebase.';
      return false;
    }
  }
}
