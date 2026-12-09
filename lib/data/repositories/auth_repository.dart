import 'package:flutter/foundation.dart';
import '../models/user_model.dart';

class AuthFailure implements Exception {
  final String message;
  final String? code;
  final int statusCode;
  final Map<String, List<String>> fieldErrors;
  final Map<String, dynamic>? data;

  const AuthFailure({
    required this.message,
    this.code,
    this.statusCode = 400,
    this.fieldErrors = const {},
    this.data,
  });

  bool get isAccountLinkingRequired =>
      statusCode == 409 && code == 'account_linking_required';

  @override
  String toString() => message;
}

class FirebaseBackendAuthResult {
  final UserModel user;
  final bool isNewUser;

  const FirebaseBackendAuthResult({
    required this.user,
    required this.isNewUser,
  });
}

class ForgotPasswordResult {
  final String message;
  final bool mailConfigured;

  const ForgotPasswordResult({
    required this.message,
    required this.mailConfigured,
  });
}

/// Kontrak autentikasi VELOURA.
/// Implementasi operasional wajib memakai `ApiAuthRepository` yang terhubung ke Laravel API.
abstract class AuthRepository {
  Future<UserModel?> login(
    String email,
    String password, {
    String? portal,
  });

  Future<UserModel?> register({
    required String name,
    required String email,
    required String password,
    String? passwordConfirmation,
    String? phone,
  });

  Future<FirebaseBackendAuthResult> loginWithFirebaseIdToken(String idToken);

  Future<UserModel> linkFirebaseAccount({
    required String idToken,
    required String password,
  });

  Future<UserModel> updateProfile({
    required String fullName,
    String? phoneNumber,
    String? profilePhoto,
  });

  Future<ForgotPasswordResult> requestPasswordReset(String email);

  Future<void> resetPassword({
    required String token,
    required String email,
    required String password,
    required String passwordConfirmation,
  });

  Future<void> logout();

  Future<UserModel?> getCurrentUser();
}

/// Test fixture in-memory KHUSUS untuk automated unit/widget tests.
/// Tidak digunakan pada mode operasional aplikasi dan tidak menjadi fallback backend.
@visibleForTesting
class MockAuthRepository implements AuthRepository {
  UserModel? _currentUser;

  final List<UserModel> _mockUsers = [
    const UserModel(
      id: 'usr_cust_01',
      name: 'Pelanggan Uji',
      email: 'customer@demo.test',
      role: UserRole.customer,
      phone: '08123456789',
      authProvider: 'mock',
      isBackendSynced: false,
    ),
    const UserModel(
      id: 'usr_admin_01',
      name: 'Admin Uji',
      email: 'admin@demo.test',
      role: UserRole.admin,
      phone: '08198765432',
      authProvider: 'mock',
      isBackendSynced: false,
    ),
    const UserModel(
      id: 'usr_sa_01',
      name: 'Super Admin Uji',
      email: 'superadmin@demo.test',
      role: UserRole.superAdmin,
      phone: '08112233445',
      authProvider: 'mock',
      isBackendSynced: false,
    ),
  ];

  @override
  Future<UserModel?> login(
    String email,
    String password, {
    String? portal,
  }) async {
    await Future.delayed(const Duration(milliseconds: 50));
    final normalized = email.trim().toLowerCase();
    for (final user in _mockUsers) {
      if (user.email.toLowerCase() == normalized && password.isNotEmpty) {
        if (portal == 'customer' && !user.isCustomer) {
          throw const AuthFailure(
            message: 'Akun pengelola harus masuk melalui halaman Masuk Admin.',
            code: 'portal_mismatch',
            statusCode: 403,
          );
        }
        if (portal == 'admin' && !user.isAdmin && !user.isSuperAdmin) {
          throw const AuthFailure(
            message:
                'Akun ini adalah akun Pelanggan. Gunakan halaman login utama.',
            code: 'portal_mismatch',
            statusCode: 403,
          );
        }
        _currentUser = user;
        return user;
      }
    }
    return null;
  }

  @override
  Future<UserModel?> register({
    required String name,
    required String email,
    required String password,
    String? passwordConfirmation,
    String? phone,
  }) async {
    await Future.delayed(const Duration(milliseconds: 50));
    final normalized = email.trim().toLowerCase();
    final exists = _mockUsers.any((u) => u.email.toLowerCase() == normalized);
    if (exists) return null;

    final newUser = UserModel(
      id: 'usr_cust_${DateTime.now().millisecondsSinceEpoch}',
      name: name.trim(),
      email: normalized,
      role: UserRole.customer,
      phone: phone,
      authProvider: 'mock',
      isBackendSynced: false,
    );
    _mockUsers.add(newUser);
    _currentUser = newUser;
    return newUser;
  }

  @override
  Future<FirebaseBackendAuthResult> loginWithFirebaseIdToken(
    String idToken,
  ) async {
    throw const AuthFailure(
      message: 'MockAuthRepository tidak mendukung verifikasi Firebase nyata.',
      code: 'mock_unsupported',
      statusCode: 501,
    );
  }

  @override
  Future<UserModel> linkFirebaseAccount({
    required String idToken,
    required String password,
  }) async {
    throw const AuthFailure(
      message: 'MockAuthRepository tidak mendukung penautan akun Firebase.',
      code: 'mock_unsupported',
      statusCode: 501,
    );
  }

  @override
  Future<UserModel> updateProfile({
    required String fullName,
    String? phoneNumber,
    String? profilePhoto,
  }) async {
    final current = _currentUser;
    if (current == null) {
      throw const AuthFailure(
        message: 'Sesi pengguna tidak ditemukan.',
        statusCode: 401,
      );
    }
    final updated = current.copyWith(
      name: fullName,
      phone: phoneNumber,
      avatarUrl: profilePhoto,
    );
    _currentUser = updated;
    return updated;
  }

  @override
  Future<ForgotPasswordResult> requestPasswordReset(String email) async {
    return const ForgotPasswordResult(
      message: 'Permintaan reset password uji diproses (test fixture).',
      mailConfigured: false,
    );
  }

  @override
  Future<void> resetPassword({
    required String token,
    required String email,
    required String password,
    required String passwordConfirmation,
  }) async {}

  @override
  Future<void> logout() async {
    _currentUser = null;
  }

  @override
  Future<UserModel?> getCurrentUser() async {
    return _currentUser;
  }
}
