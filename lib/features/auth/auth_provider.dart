import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:twinslady_kedaton/data/models/user_model.dart';
import 'package:twinslady_kedaton/data/repositories/auth_repository.dart';
import 'package:twinslady_kedaton/features/auth/google_auth_service.dart';

final authRepositoryProvider = Provider<MockAuthRepository>((ref) {
  return MockAuthRepository();
});

final googleAuthServiceProvider = Provider<GoogleAuthService>((ref) {
  return const GoogleAuthService();
});

final currentUserProvider = StateProvider<UserModel?>((ref) => null);

final authLoadingProvider = StateProvider<bool>((ref) => false);

final firebaseAuthStateProvider = StreamProvider<UserModel?>((ref) {
  final service = ref.watch(googleAuthServiceProvider);
  return service.authStateChanges();
});

class AuthSessionController {
  final Ref _ref;

  AuthSessionController(this._ref);

  /// Memulihkan sesi Firebase Google aktif (misal setelah halaman web di-refresh).
  UserModel? restoreSessionIfAvailable() {
    final existing = _ref.read(currentUserProvider);
    if (existing != null) return existing;

    final restored = _ref.read(googleAuthServiceProvider).restoreCurrentSession();
    if (restored != null) {
      _ref.read(currentUserProvider.notifier).state = restored;
    }
    return restored;
  }

  /// Logout menyeluruh: cabut sesi Firebase (jika aktif) dan bersihkan sesi lokal/demo.
  Future<void> logout() async {
    await _ref.read(googleAuthServiceProvider).signOut();
    await _ref.read(authRepositoryProvider).logout();
    _ref.read(currentUserProvider.notifier).state = null;
  }
}

final authSessionControllerProvider = Provider<AuthSessionController>((ref) {
  return AuthSessionController(ref);
});
