import 'package:flutter_test/flutter_test.dart';
import 'package:twinslady_kedaton/core/router/app_router.dart';
import 'package:twinslady_kedaton/data/models/user_model.dart';
import 'package:twinslady_kedaton/data/repositories/auth_repository.dart';

void main() {
  group('AuthRepository Test Fixture & RBAC Route Guard Tests', () {
    late MockAuthRepository authRepo;

    setUp(() {
      authRepo = MockAuthRepository();
    });

    test('login with valid customer credentials returns customer model',
        () async {
      final user = await authRepo.login(
        'customer@demo.test',
        'demo1234',
        portal: UserRole.customer,
      );
      expect(user, isNotNull);
      expect(user!.role, equals(UserRole.customer));
      expect(user.email, equals('customer@demo.test'));
    });

    test('login with unknown email returns null', () async {
      final user = await authRepo.login('unknown@test.com', 'password');
      expect(user, isNull);
    });

    test('portal separation blocks customer on admin portal and admin on customer portal',
        () async {
      await expectLater(
        authRepo.login('customer@demo.test', 'pass1234', portal: 'admin'),
        throwsA(isA<AuthFailure>()),
      );
      await expectLater(
        authRepo.login('admin@demo.test', 'pass1234', portal: UserRole.customer),
        throwsA(isA<AuthFailure>()),
      );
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
      await authRepo.login('customer@demo.test', 'demo1234');
      expect(await authRepo.getCurrentUser(), isNotNull);

      await authRepo.logout();
      expect(await authRepo.getCurrentUser(), isNull);
    });

    test('GoRouter RBAC guard enforces role separation and guest redirects', () {
      const customer = UserModel(
        id: '10',
        name: 'Customer Nyata',
        email: 'cust@veloura.test',
        role: UserRole.customer,
        isBackendSynced: true,
      );
      const admin = UserModel(
        id: '2',
        name: 'Admin Nyata',
        email: 'admin@veloura.test',
        role: UserRole.admin,
        isBackendSynced: true,
      );
      const superAdmin = UserModel(
        id: '1',
        name: 'Super Admin Nyata',
        email: 'owner@veloura.test',
        role: UserRole.superAdmin,
        isBackendSynced: true,
      );

      // Guest redirected away from protected routes
      expect(
        evaluateRouteRedirect(location: AppRoutes.customer, user: null),
        AppRoutes.login,
      );
      expect(
        evaluateRouteRedirect(location: AppRoutes.admin, user: null),
        AppRoutes.adminLogin,
      );
      expect(
        evaluateRouteRedirect(location: AppRoutes.superAdmin, user: null),
        AppRoutes.adminLogin,
      );

      // Customer blocked from admin & super-admin
      expect(
        evaluateRouteRedirect(location: AppRoutes.admin, user: customer),
        AppRoutes.customer,
      );
      expect(
        evaluateRouteRedirect(location: AppRoutes.superAdmin, user: customer),
        AppRoutes.customer,
      );
      expect(
        evaluateRouteRedirect(location: AppRoutes.customer, user: customer),
        isNull,
      );

      // Admin blocked from super-admin & customer
      expect(
        evaluateRouteRedirect(location: AppRoutes.superAdmin, user: admin),
        AppRoutes.admin,
      );
      expect(
        evaluateRouteRedirect(location: AppRoutes.admin, user: admin),
        isNull,
      );

      // Super Admin allowed on super-admin
      expect(
        evaluateRouteRedirect(location: AppRoutes.superAdmin, user: superAdmin),
        isNull,
      );
    });
  });
}
