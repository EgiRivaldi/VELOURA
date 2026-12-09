import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinslady_kedaton/data/models/user_model.dart';
import 'package:twinslady_kedaton/data/repositories/auth_repository.dart';
import 'package:twinslady_kedaton/features/auth/admin_login_screen.dart';
import 'package:twinslady_kedaton/features/auth/login_screen.dart';

void main() {
  testWidgets(
      'LoginScreen displays Masuk Admin link and does NOT expose Mode Demo panel',
      (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: LoginScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Masuk Admin'), findsOneWidget);
    expect(find.text('Belum punya akun? '), findsOneWidget);
    expect(find.text('Daftar'), findsOneWidget);
    expect(find.text('Lupa Password?'), findsOneWidget);

    // Operational Mode Demo panel must be completely removed
    expect(find.text('Mode Demo (Development Only)'), findsNothing);
    expect(find.text('Lihat dashboard pelanggan'), findsNothing);
    expect(find.text('Lihat dashboard admin toko'), findsNothing);
    expect(find.text('Lihat dashboard super admin'), findsNothing);
  });

  testWidgets(
      'AdminLoginScreen renders official admin form without quick demo credentials',
      (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: AdminLoginScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Masuk Admin & Super Admin'), findsOneWidget);
    expect(find.text('Email Admin / Super Admin'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);

    // Quick demo credentials must be removed in Phase 2
    expect(find.text('Kredensial Demo Cepat:'), findsNothing);
    expect(find.text('admin@demo.test'), findsNothing);
    expect(find.text('superadmin@demo.test'), findsNothing);
  });

  test('MockAuthRepository fixture supports admin portal credentials for tests',
      () async {
    final repo = MockAuthRepository();

    final admin = await repo.login('admin@demo.test', 'admin123', portal: 'admin');
    expect(admin, isNotNull);
    expect(admin!.role, equals(UserRole.admin));
    expect(admin.isAdmin, isTrue);

    final sa = await repo.login('superadmin@demo.test', 'superadmin123', portal: 'admin');
    expect(sa, isNotNull);
    expect(sa!.role, equals(UserRole.superAdmin));
    expect(sa.isSuperAdmin, isTrue);
  });
}
