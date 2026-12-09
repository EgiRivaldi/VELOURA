import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:twinslady_kedaton/core/network/api_client.dart';
import 'package:twinslady_kedaton/data/models/user_model.dart';
import 'package:twinslady_kedaton/data/repositories/api_auth_repository.dart';
import 'package:twinslady_kedaton/data/repositories/auth_repository.dart';
import 'package:twinslady_kedaton/features/auth/google_auth_service.dart';

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient();
});

/// Provider autentikasi operasional menggunakan backend Laravel nyata.
/// Test dapat meng-override provider ini dengan `MockAuthRepository` secara eksplisit.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return ApiAuthRepository(ref.watch(apiClientProvider));
});

final googleAuthServiceProvider = Provider<GoogleAuthService>((ref) {
  return const GoogleAuthService();
});

final currentUserProvider = StateProvider<UserModel?>((ref) => null);

final authLoadingProvider = StateProvider<bool>((ref) => false);

final authSessionCheckedProvider = StateProvider<bool>((ref) => false);

class AuthSessionController {
  final Ref _ref;

  AuthSessionController(this._ref);

  /// Memulihkan sesi dari backend Laravel (`/api/v1/auth/me`).
  /// Tidak pernah menjadikan `FirebaseAuth.currentUser` sebagai bukti sesi valid.
  Future<UserModel?> restoreSession() async {
    final existing = _ref.read(currentUserProvider);
    if (existing != null) {
      _ref.read(authSessionCheckedProvider.notifier).state = true;
      return existing;
    }

    try {
      final restored = await _ref.read(authRepositoryProvider).getCurrentUser();
      _ref.read(currentUserProvider.notifier).state = restored;
      return restored;
    } catch (_) {
      _ref.read(currentUserProvider.notifier).state = null;
      return null;
    } finally {
      _ref.read(authSessionCheckedProvider.notifier).state = true;
    }
  }

  /// Alur Google Login nyata: Firebase ID Token -> Verifikasi Kriptografis Backend Laravel.
  Future<FirebaseBackendAuthResult> signInWithGoogle() async {
    final googleService = _ref.read(googleAuthServiceProvider);
    final payload = await googleService.acquireGoogleIdToken();

    try {
      final result = await _ref
          .read(authRepositoryProvider)
          .loginWithFirebaseIdToken(payload.idToken);
      _ref.read(currentUserProvider.notifier).state = result.user;
      _ref.read(authSessionCheckedProvider.notifier).state = true;
      return result;
    } on AuthFailure catch (e) {
      if (e.isAccountLinkingRequired) {
        final email = (e.data?['email'] ?? '').toString();
        throw GoogleAccountLinkingRequired(
          idToken: payload.idToken,
          email: email,
          message: e.message,
        );
      }
      await googleService.signOut();
      rethrow;
    } catch (_) {
      await googleService.signOut();
      rethrow;
    }
  }

  /// Penautan eksplisit akun Google ke akun Customer lokal menggunakan bukti password lokal.
  Future<UserModel> confirmGoogleAccountLinking({
    required String idToken,
    required String password,
  }) async {
    final user = await _ref.read(authRepositoryProvider).linkFirebaseAccount(
          idToken: idToken,
          password: password,
        );
    _ref.read(currentUserProvider.notifier).state = user;
    _ref.read(authSessionCheckedProvider.notifier).state = true;
    return user;
  }

  /// Logout menyeluruh: cabut sesi Laravel (cookie/token) dan sesi Firebase Google.
  Future<void> logout() async {
    try {
      await _ref.read(authRepositoryProvider).logout();
    } finally {
      await _ref.read(googleAuthServiceProvider).signOut();
      _ref.read(currentUserProvider.notifier).state = null;
    }
  }
}

final authSessionControllerProvider = Provider<AuthSessionController>((ref) {
  return AuthSessionController(ref);
});
