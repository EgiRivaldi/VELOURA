import 'package:flutter_test/flutter_test.dart';
import 'package:twinslady_kedaton/data/models/user_model.dart';
import 'package:twinslady_kedaton/data/repositories/auth_repository.dart';

void main() {
  group('MockAuthRepository Tests', () {
    late MockAuthRepository authRepo;

    setUp(() {
      authRepo = MockAuthRepository();
    });

    test('login with correct demo customer credentials returns user', () async {
      final user = await authRepo.login('customer@demo.test', 'demo1234');
      expect(user, isNotNull);
      expect(user!.role, equals(UserRole.customer));
      expect(user.email, equals('customer@demo.test'));
    });

    test('login with unknown email returns null', () async {
      final user = await authRepo.login('unknown@test.com', 'password');
      expect(user, isNull);
    });

    test('loginAsRole customer returns customer model', () async {
      final user = await authRepo.loginAsRole(UserRole.customer);
      expect(user.role, equals(UserRole.customer));
      expect(user.isCustomer, isTrue);
    });

    test('loginAsRole admin returns admin model', () async {
      final user = await authRepo.loginAsRole(UserRole.admin);
      expect(user.role, equals(UserRole.admin));
      expect(user.isAdmin, isTrue);
    });

    test('loginAsRole super_admin returns super admin model', () async {
      final user = await authRepo.loginAsRole(UserRole.superAdmin);
      expect(user.role, equals(UserRole.superAdmin));
      expect(user.isSuperAdmin, isTrue);
    });

    test('register new user succeeds and allows current user fetch', () async {
      final newUser = await authRepo.register(
        name: 'Siti Rahma',
        email: 'siti@test.com',
        password: 'password123',
      );
      expect(newUser, isNotNull);
      expect(newUser!.name, equals('Siti Rahma'));
      expect(newUser.role, equals(UserRole.customer));

      final current = await authRepo.getCurrentUser();
      expect(current?.email, equals('siti@test.com'));
    });

    test('logout clears current user', () async {
      await authRepo.loginAsRole(UserRole.customer);
      expect(await authRepo.getCurrentUser(), isNotNull);

      await authRepo.logout();
      expect(await authRepo.getCurrentUser(), isNull);
    });
  });
}

