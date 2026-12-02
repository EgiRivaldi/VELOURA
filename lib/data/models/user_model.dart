class UserRole {
  static const String customer = 'customer';
  static const String admin = 'admin';
  static const String superAdmin = 'super_admin';
}

class UserModel {
  final String id;
  final String name;
  final String email;
  final String role;
  final String? phone;
  final String? avatarUrl;
  final String authProvider;
  final String? firebaseUid;
  final bool isBackendSynced;

  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.phone,
    this.avatarUrl,
    this.authProvider = 'mock',
    this.firebaseUid,
    this.isBackendSynced = false,
  });

  bool get isCustomer => role == UserRole.customer;
  bool get isAdmin => role == UserRole.admin;
  bool get isSuperAdmin => role == UserRole.superAdmin;
  bool get isGoogleUser => authProvider == 'google';

  UserModel copyWith({
    String? id,
    String? name,
    String? email,
    String? role,
    String? phone,
    String? avatarUrl,
    String? authProvider,
    String? firebaseUid,
    bool? isBackendSynced,
  }) {
    return UserModel(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      phone: phone ?? this.phone,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      authProvider: authProvider ?? this.authProvider,
      firebaseUid: firebaseUid ?? this.firebaseUid,
      isBackendSynced: isBackendSynced ?? this.isBackendSynced,
    );
  }
}
