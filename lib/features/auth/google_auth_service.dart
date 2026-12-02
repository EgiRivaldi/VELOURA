import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:twinslady_kedaton/core/services/firebase_initializer.dart';
import 'package:twinslady_kedaton/data/models/user_model.dart';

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

class GoogleAuthOutcome {
  final UserModel user;
  final bool isNewUser;
  final bool backendSynced;
  final String? syncNotice;

  const GoogleAuthOutcome({
    required this.user,
    required this.isNewUser,
    required this.backendSynced,
    this.syncNotice,
  });
}

class GoogleAuthService {
  const GoogleAuthService();

  bool get isAvailable => kIsWeb && Firebase.apps.isNotEmpty;

  UserModel? restoreCurrentSession() {
    if (Firebase.apps.isEmpty) return null;
    try {
      final fbUser = FirebaseAuth.instance.currentUser;
      if (fbUser == null) return null;
      return _mapFirebaseUser(fbUser, backendSynced: false);
    } catch (_) {
      return null;
    }
  }

  Stream<UserModel?> authStateChanges() {
    if (Firebase.apps.isEmpty) {
      return const Stream<UserModel?>.empty();
    }
    return FirebaseAuth.instance.authStateChanges().map((fbUser) {
      if (fbUser == null) return null;
      return _mapFirebaseUser(fbUser, backendSynced: false);
    });
  }

  Future<GoogleAuthOutcome> signInWithGoogle() async {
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

      // Ambil ID token resmi Firebase (tidak dicetak ke log demi keamanan).
      // Siap dikirim ke endpoint verifikasi kriptografis Laravel saat backend siap.
      final idToken = await fbUser.getIdToken();
      if (idToken == null || idToken.isEmpty) {
        throw const GoogleAuthFailure(
          code: 'missing-id-token',
          message:
              'Sesi Google tidak menghasilkan token verifikasi yang valid. Silakan coba masuk kembali.',
        );
      }

      final isNewUser = credential.additionalUserInfo?.isNewUser ?? false;

      // Backend Laravel belum memiliki endpoint verifikasi kriptografis Firebase ID Token
      // dan layanan MariaDB lokal belum aktif; autentikasi Google tetap sah via Firebase
      // dengan role customer, sementara sinkronisasi database ditandai tertunda.
      final appUser = _mapFirebaseUser(fbUser, backendSynced: false);

      return GoogleAuthOutcome(
        user: appUser,
        isNewUser: isNewUser,
        backendSynced: false,
        syncNotice:
            'Autentikasi Google berhasil. Sinkronisasi ke database Laravel belum aktif.',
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

  UserModel _mapFirebaseUser(User fbUser, {required bool backendSynced}) {
    final email = fbUser.email?.trim() ?? '';
    final fallbackName = email.contains('@') ? email.split('@').first : 'Pelanggan VELOURA';
    final displayName = (fbUser.displayName ?? '').trim().isNotEmpty
        ? fbUser.displayName!.trim()
        : fallbackName;

    return UserModel(
      id: 'fb_${fbUser.uid}',
      name: displayName,
      email: email,
      role: UserRole.customer, // Registrasi/login publik selalu role customer
      phone: fbUser.phoneNumber,
      avatarUrl: fbUser.photoURL,
      authProvider: 'google',
      firebaseUid: fbUser.uid,
      isBackendSynced: backendSynced,
    );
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
