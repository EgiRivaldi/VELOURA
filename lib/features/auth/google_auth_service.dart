import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:twinslady_kedaton/core/services/firebase_initializer.dart';

class GoogleAuthFailure implements Exception {
  final String code;
  final String message;
  final bool isCancelled;

  const GoogleAuthFailure({
    required this.code,
    required this.message,
    this.isCancelled = false,
  });

  @override
  String toString() => message;
}

class GoogleAccountLinkingRequired implements Exception {
  final String idToken;
  final String email;
  final String message;

  const GoogleAccountLinkingRequired({
    required this.idToken,
    required this.email,
    required this.message,
  });

  @override
  String toString() => message;
}

class GoogleIdTokenPayload {
  final String idToken;
  final bool isNewFirebaseUser;

  const GoogleIdTokenPayload({
    required this.idToken,
    required this.isNewFirebaseUser,
  });
}

class GoogleAuthService {
  const GoogleAuthService();

  bool get isAvailable => kIsWeb && Firebase.apps.isNotEmpty;

  /// Menjalankan Firebase Google Sign-In popup pada Web dan mengambil Firebase ID Token resmi
  /// untuk diverifikasi secara kriptografis oleh backend Laravel (`POST /api/v1/auth/firebase`).
  Future<GoogleIdTokenPayload> acquireGoogleIdToken() async {
    if (!kIsWeb) {
      throw const GoogleAuthFailure(
        code: 'unsupported-platform',
        message:
            'Login Google saat ini baru dikonfigurasi untuk versi Web. Gunakan email/password atau jalankan di Web.',
      );
    }

    if (Firebase.apps.isEmpty) {
      final ok = await FirebaseInitState.initializeSafely();
      if (!ok) {
        throw GoogleAuthFailure(
          code: 'firebase-not-initialized',
          message: FirebaseInitState.errorMessage ??
              'Layanan Firebase belum siap. Periksa konfigurasi Firebase proyek.',
        );
      }
    }

    try {
      final provider = GoogleAuthProvider()
        ..addScope('email')
        ..addScope('profile')
        ..setCustomParameters({'prompt': 'select_account'});

      final credential = await FirebaseAuth.instance.signInWithPopup(provider);
      final fbUser = credential.user;

      if (fbUser == null) {
        throw const GoogleAuthFailure(
          code: 'no-user',
          message: 'Gagal mendapatkan informasi akun Google. Silakan coba lagi.',
        );
      }

      // Ambil Firebase ID Token segar (tidak pernah dicetak ke log)
      final idToken = await fbUser.getIdToken(true);
      if (idToken == null || idToken.isEmpty) {
        throw const GoogleAuthFailure(
          code: 'missing-id-token',
          message:
              'Sesi Google tidak menghasilkan token verifikasi yang valid. Silakan coba masuk kembali.',
        );
      }

      return GoogleIdTokenPayload(
        idToken: idToken,
        isNewFirebaseUser: credential.additionalUserInfo?.isNewUser ?? false,
      );
    } on GoogleAuthFailure {
      rethrow;
    } on FirebaseAuthException catch (e) {
      throw _mapFirebaseException(e);
    } catch (_) {
      throw const GoogleAuthFailure(
        code: 'unknown-error',
        message:
            'Terjadi kendala saat masuk dengan Google. Periksa koneksi internet Anda lalu coba lagi.',
      );
    }
  }

  Future<void> signOut() async {
    if (Firebase.apps.isEmpty) return;
    try {
      if (FirebaseAuth.instance.currentUser != null) {
        await FirebaseAuth.instance.signOut();
      }
    } catch (_) {
      // Abaikan error signOut agar sesi lokal tetap dibersihkan
    }
  }

  GoogleAuthFailure _mapFirebaseException(FirebaseAuthException e) {
    switch (e.code) {
      case 'popup-closed-by-user':
      case 'cancelled-popup-request':
      case 'user-cancelled':
        return GoogleAuthFailure(
          code: e.code,
          message: 'Proses masuk dengan Google dibatalkan.',
          isCancelled: true,
        );
      case 'popup-blocked':
        return const GoogleAuthFailure(
          code: 'popup-blocked',
          message:
              'Jendela login Google diblokir oleh browser. Izinkan popup untuk situs ini lalu coba lagi.',
        );
      case 'unauthorized-domain':
        return const GoogleAuthFailure(
          code: 'unauthorized-domain',
          message:
              'Domain ini belum diotorisasi di Firebase Authentication. Pastikan Anda membuka lewat http://localhost:8080.',
        );
      case 'network-request-failed':
        return const GoogleAuthFailure(
          code: 'network-request-failed',
          message:
              'Koneksi internet terputus. Periksa jaringan Anda lalu coba masuk dengan Google kembali.',
        );
      case 'account-exists-with-different-credential':
        return const GoogleAuthFailure(
          code: 'account-exists-with-different-credential',
          message:
              'Email ini sudah terdaftar dengan metode masuk lain. Gunakan metode masuk sebelumnya.',
        );
      case 'operation-not-allowed':
        return const GoogleAuthFailure(
          code: 'operation-not-allowed',
          message:
              'Metode Google Sign-In belum diaktifkan pada proyek Firebase.',
        );
      case 'user-disabled':
        return const GoogleAuthFailure(
          code: 'user-disabled',
          message: 'Akun Google ini telah dinonaktifkan.',
        );
      case 'invalid-api-key':
      case 'app-not-authorized':
      case 'configuration-not-found':
        return GoogleAuthFailure(
          code: e.code,
          message:
              'Konfigurasi Firebase tidak valid (${e.code}). Periksa pengaturan proyek Firebase.',
        );
      case 'too-many-requests':
        return const GoogleAuthFailure(
          code: 'too-many-requests',
          message:
              'Terlalu banyak percobaan masuk. Tunggu beberapa saat sebelum mencoba lagi.',
        );
      default:
        return GoogleAuthFailure(
          code: e.code,
          message:
              'Gagal masuk dengan Google (${e.code}). Silakan coba beberapa saat lagi.',
        );
    }
  }
}
