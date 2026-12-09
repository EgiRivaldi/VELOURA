import 'package:twinslady_kedaton/core/network/api_client.dart';
import 'package:twinslady_kedaton/data/models/user_model.dart';
import 'auth_repository.dart';

/// Implementasi autentikasi nyata yang terhubung ke Laravel 13 REST API & Sanctum.
class ApiAuthRepository implements AuthRepository {
  final ApiClient _apiClient;

  ApiAuthRepository(this._apiClient);

  @override
  Future<UserModel?> login(
    String email,
    String password, {
    String? portal,
  }) async {
    try {
      final response = await _apiClient.post(
        '/auth/login',
        body: {
          'email': email.trim(),
          'password': password,
          'portal': ?portal,
        },
      );

      return _extractUserAndStoreToken(response);
    } on ApiException catch (e) {
      throw _mapApiException(e);
    }
  }

  @override
  Future<UserModel?> register({
    required String name,
    required String email,
    required String password,
    String? passwordConfirmation,
    String? phone,
  }) async {
    try {
      final response = await _apiClient.post(
        '/auth/register',
        body: {
          'full_name': name.trim(),
          'email': email.trim().toLowerCase(),
          'password': password,
          'password_confirmation': passwordConfirmation ?? password,
          if (phone != null && phone.trim().isNotEmpty)
            'phone_number': phone.trim(),
        },
      );

      return _extractUserAndStoreToken(response);
    } on ApiException catch (e) {
      throw _mapApiException(e);
    }
  }

  @override
  Future<FirebaseBackendAuthResult> loginWithFirebaseIdToken(
    String idToken,
  ) async {
    try {
      final response = await _apiClient.post(
        '/auth/firebase',
        body: {'id_token': idToken},
      );

      final user = _extractUserAndStoreToken(response);
      final data = response['data'] as Map<String, dynamic>? ?? const {};
      final isNewUser = data['is_new_user'] == true;

      return FirebaseBackendAuthResult(
        user: user,
        isNewUser: isNewUser,
      );
    } on ApiException catch (e) {
      throw _mapApiException(e);
    }
  }

  @override
  Future<UserModel> linkFirebaseAccount({
    required String idToken,
    required String password,
  }) async {
    try {
      final response = await _apiClient.post(
        '/auth/firebase/link',
        body: {
          'id_token': idToken,
          'password': password,
        },
      );

      return _extractUserAndStoreToken(response);
    } on ApiException catch (e) {
      throw _mapApiException(e);
    }
  }

  @override
  Future<UserModel> updateProfile({
    required String fullName,
    String? phoneNumber,
    String? profilePhoto,
  }) async {
    try {
      final response = await _apiClient.put(
        '/auth/profile',
        body: {
          'full_name': fullName.trim(),
          'phone_number': phoneNumber?.trim() ?? '',
          'profile_photo': profilePhoto,
        },
      );

      final data = response['data'] as Map<String, dynamic>? ?? const {};
      final userJson = data['user'] as Map<String, dynamic>?;
      if (userJson == null) {
        throw const AuthFailure(
          message: 'Respons profil dari server tidak valid.',
          statusCode: 500,
        );
      }

      return UserModel.fromBackendJson(userJson);
    } on ApiException catch (e) {
      throw _mapApiException(e);
    }
  }

  @override
  Future<ForgotPasswordResult> requestPasswordReset(String email) async {
    try {
      final response = await _apiClient.post(
        '/auth/forgot-password',
        body: {'email': email.trim().toLowerCase()},
      );

      return ForgotPasswordResult(
        message: (response['message'] ??
                'Permintaan reset password berhasil diproses.')
            .toString(),
        mailConfigured: response['mail_configured'] == true,
      );
    } on ApiException catch (e) {
      throw _mapApiException(e);
    }
  }

  @override
  Future<void> resetPassword({
    required String token,
    required String email,
    required String password,
    required String passwordConfirmation,
  }) async {
    try {
      await _apiClient.post(
        '/auth/reset-password',
        body: {
          'token': token.trim(),
          'email': email.trim().toLowerCase(),
          'password': password,
          'password_confirmation': passwordConfirmation,
        },
      );
    } on ApiException catch (e) {
      throw _mapApiException(e);
    }
  }

  @override
  Future<void> logout() async {
    try {
      await _apiClient.post('/auth/logout');
    } catch (_) {
      // Tetap bersihkan kredensial lokal walau sesi server sudah kedaluwarsa
    } finally {
      _apiClient.clearSessionCredentials();
    }
  }

  @override
  Future<UserModel?> getCurrentUser() async {
    try {
      final response = await _apiClient.get('/auth/me');
      final data = response['data'] as Map<String, dynamic>? ?? const {};
      final userJson = data['user'] as Map<String, dynamic>?;
      if (userJson == null) return null;
      return UserModel.fromBackendJson(userJson);
    } on ApiException catch (e) {
      if (e.statusCode == 401 || e.statusCode == 403) {
        _apiClient.clearSessionCredentials();
        return null;
      }
      return null;
    }
  }

  UserModel _extractUserAndStoreToken(Map<String, dynamic> response) {
    final data = response['data'] as Map<String, dynamic>? ?? const {};
    final userJson = data['user'] as Map<String, dynamic>?;
    if (userJson == null) {
      throw const AuthFailure(
        message: 'Respons autentikasi dari server tidak lengkap.',
        statusCode: 500,
      );
    }

    final token = data['token'];
    if (token is String && token.isNotEmpty) {
      _apiClient.setInMemoryBearerToken(token);
    }

    return UserModel.fromBackendJson(userJson);
  }

  AuthFailure _mapApiException(ApiException e) {
    return AuthFailure(
      message: e.displayMessage,
      code: e.code,
      statusCode: e.statusCode,
      fieldErrors: e.fieldErrors,
      data: e.data,
    );
  }
}
