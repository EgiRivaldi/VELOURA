import '../../core/network/api_client.dart';

class StoreAdminAccount {
  final String idUser;
  final String fullName;
  final String email;
  final String phoneNumber;
  final String role;
  final bool isActive;
  final bool mustChangePassword;
  final DateTime? deactivatedAt;
  final DateTime? createdAt;

  const StoreAdminAccount({
    required this.idUser,
    required this.fullName,
    required this.email,
    this.phoneNumber = '',
    this.role = 'admin',
    this.isActive = true,
    this.mustChangePassword = false,
    this.deactivatedAt,
    this.createdAt,
  });

  factory StoreAdminAccount.fromMap(Map<String, dynamic> map) {
    return StoreAdminAccount(
      idUser: map['id_user']?.toString() ?? '',
      fullName: map['full_name']?.toString() ?? '',
      email: map['email']?.toString() ?? '',
      phoneNumber: map['phone_number']?.toString() ?? '',
      role: map['role']?.toString() ?? 'admin',
      isActive: map['is_active'] == true || map['is_active'] == 1,
      mustChangePassword: map['must_change_password'] == true ||
          map['must_change_password'] == 1,
      deactivatedAt: map['deactivated_at'] != null
          ? DateTime.tryParse(map['deactivated_at'].toString())
          : null,
      createdAt: map['created_at'] != null
          ? DateTime.tryParse(map['created_at'].toString())
          : null,
    );
  }
}

/// Repository manajemen Admin Toko nyata berbasis Laravel REST API (Super Admin only).
class ApiStoreAdminRepository {
  final ApiClient apiClient;

  ApiStoreAdminRepository({required this.apiClient});

  Future<List<StoreAdminAccount>> listAdmins({
    String? search,
    String? status,
  }) async {
    final params = <String, String>{};
    if (search != null && search.trim().isNotEmpty) {
      params['search'] = search.trim();
    }
    if (status != null && status.isNotEmpty && status != 'all') {
      params['status'] = status;
    }
    final query = params.isEmpty ? '' : '?${Uri(queryParameters: params).query}';
    final response = await apiClient.get('/super-admin/admins$query');
    final raw = response['data'];
    if (raw is! List) return const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(StoreAdminAccount.fromMap)
        .toList(growable: false);
  }

  Future<StoreAdminAccount> createAdmin({
    required String fullName,
    required String email,
    required String password,
    required String passwordConfirmation,
    String? phoneNumber,
  }) async {
    final response = await apiClient.post(
      '/super-admin/admins',
      body: {
        'full_name': fullName.trim(),
        'email': email.trim().toLowerCase(),
        'phone_number': phoneNumber?.trim() ?? '',
        'password': password,
        'password_confirmation': passwordConfirmation,
      },
    );
    return StoreAdminAccount.fromMap(response['data'] as Map<String, dynamic>);
  }

  Future<StoreAdminAccount> updateAdmin({
    required String idUser,
    required String fullName,
    required String email,
    String? phoneNumber,
  }) async {
    final response = await apiClient.patch(
      '/super-admin/admins/$idUser',
      body: {
        'full_name': fullName.trim(),
        'email': email.trim().toLowerCase(),
        'phone_number': phoneNumber?.trim() ?? '',
      },
    );
    return StoreAdminAccount.fromMap(response['data'] as Map<String, dynamic>);
  }

  Future<StoreAdminAccount> setAdminActiveStatus({
    required String idUser,
    required bool isActive,
  }) async {
    final response = await apiClient.patch(
      '/super-admin/admins/$idUser/status',
      body: {'is_active': isActive},
    );
    return StoreAdminAccount.fromMap(response['data'] as Map<String, dynamic>);
  }

  Future<String> resetAdminPassword({
    required String idUser,
    required String password,
    required String passwordConfirmation,
  }) async {
    final response = await apiClient.post(
      '/super-admin/admins/$idUser/reset-password',
      body: {
        'password': password,
        'password_confirmation': passwordConfirmation,
      },
    );
    return response['message']?.toString() ?? 'Password sementara diperbarui.';
  }
}
