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
  final bool isActive;
  final bool emailVerified;
  final bool hasPassword;

  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.phone,
    this.avatarUrl,
    this.authProvider = 'manual',
    this.firebaseUid,
    this.isBackendSynced = false,
    this.isActive = true,
    this.emailVerified = false,
    this.hasPassword = true,
  });

  bool get isCustomer => role == UserRole.customer;
  bool get isAdmin => role == UserRole.admin;
  bool get isSuperAdmin => role == UserRole.superAdmin;
  bool get isGoogleUser =>
      authProvider == 'google' || (firebaseUid != null && firebaseUid!.isNotEmpty);

  factory UserModel.fromBackendJson(Map<String, dynamic> json) {
    final rawId = json['id_user'] ?? json['id'] ?? '';
    return UserModel(
      id: rawId.toString(),
      name: (json['full_name'] ?? json['name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      role: (json['role'] ?? UserRole.customer).toString(),
      phone: json['phone_number']?.toString(),
      avatarUrl: json['profile_photo']?.toString(),
      authProvider: (json['auth_provider'] ?? 'manual').toString(),
      firebaseUid: json['firebase_uid']?.toString(),
      isBackendSynced: true,
      isActive: json['is_active'] is bool ? json['is_active'] as bool : true,
      emailVerified: json['email_verified'] is bool
          ? json['email_verified'] as bool
          : false,
      hasPassword:
          json['has_password'] is bool ? json['has_password'] as bool : true,
    );
  }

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
    bool? isActive,
    bool? emailVerified,
    bool? hasPassword,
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
      isActive: isActive ?? this.isActive,
      emailVerified: emailVerified ?? this.emailVerified,
      hasPassword: hasPassword ?? this.hasPassword,
    );
  }
}
