import '../models/user_model.dart';

/// Abstract auth contract.
/// Production implementation will call a REST API.
/// The mock below is for development/demo only — it does NOT provide
/// real authentication or authorization.
abstract class AuthRepository {
  Future<UserModel?> login(String email, String password);
  Future<UserModel?> register({
    required String name,
    required String email,
    required String password,
  });
  Future<void> logout();
  Future<UserModel?> getCurrentUser();
}

/// Mock implementation for development & UI testing.
/// This is NOT a secure authentication mechanism.
class MockAuthRepository implements AuthRepository {
  UserModel? _currentUser;

  final List<UserModel> _mockUsers = [
    const UserModel(
      id: 'usr_cust_01',
      name: 'Aisyah Demo',
      email: 'customer@demo.test',
      role: 'customer',
      phone: '08123456789',
    ),
    const UserModel(
      id: 'usr_admin_01',
      name: 'Rina Admin',
      email: 'admin@demo.test',
      role: 'admin',
      phone: '08198765432',
    ),
    const UserModel(
      id: 'usr_sa_01',
      name: 'Dian Super Admin',
      email: 'superadmin@demo.test',
      role: 'super_admin',
      phone: '08112233445',
    ),
  ];

  @override
  Future<UserModel?> login(String email, String password) async {
    // Simulated network delay
    await Future.delayed(const Duration(milliseconds: 800));

    try {
      final user = _mockUsers.firstWhere((u) => u.email == email);
      // Demo accepts any non-empty password — NOT a real auth check.
      if (password.isNotEmpty) {
        _currentUser = user;
        return user;
      }
    } catch (_) {
      // User not found
    }
    return null;
  }

  @override
  Future<UserModel?> register({
    required String name,
    required String email,
    required String password,
  }) async {
    await Future.delayed(const Duration(milliseconds: 800));

    // Check if email already exists
    final exists = _mockUsers.any((u) => u.email == email);
    if (exists) return null;

    final newUser = UserModel(
      id: 'usr_cust_${DateTime.now().millisecondsSinceEpoch}',
      name: name,
      email: email,
      role: UserRole.customer,
    );
    _mockUsers.add(newUser);
    _currentUser = newUser;
    return newUser;
  }

  @override
  Future<void> logout() async {
    await Future.delayed(const Duration(milliseconds: 300));
    _currentUser = null;
  }

  @override
  Future<UserModel?> getCurrentUser() async {
    return _currentUser;
  }

  /// Demo-only: login directly by role for development testing.
  Future<UserModel> loginAsRole(String role) async {
    await Future.delayed(const Duration(milliseconds: 500));
    final user = _mockUsers.firstWhere((u) => u.role == role);
    _currentUser = user;
    return user;
  }
}
