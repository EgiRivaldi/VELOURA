import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinslady_kedaton/features/auth/admin_login_screen.dart';
import 'package:twinslady_kedaton/features/auth/login_screen.dart';
import 'package:twinslady_kedaton/data/models/user_model.dart';
import 'package:twinslady_kedaton/data/repositories/auth_repository.dart';

void main() {
  testWidgets('LoginScreen displays "Masuk Admin" link below registration prompt', (tester) async {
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
  });

  testWidgets('AdminLoginScreen renders form with email, password, and demo buttons', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: AdminLoginScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Portal Admin & Super Admin'), findsNothing); // Title is 'Masuk Admin & Super Admin'
    expect(find.text('Masuk Admin & Super Admin'), findsOneWidget);
    expect(find.text('Email Admin / Super Admin'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Admin Toko'), findsOneWidget);
    expect(find.text('Super Admin'), findsOneWidget);

    // Scroll and tap quick demo button for Admin Toko
    await tester.ensureVisible(find.text('Admin Toko'));
    await tester.tap(find.text('Admin Toko'));
    await tester.pumpAndSettle();

    expect(find.text('admin@demo.test'), findsOneWidget);
    expect(find.text('admin123'), findsOneWidget);
  });

  test('MockAuthRepository allows admin and super admin login with credentials', () async {
    final repo = MockAuthRepository();

    final admin = await repo.login('admin@demo.test', 'admin123');
    expect(admin, isNotNull);
    expect(admin!.role, equals(UserRole.admin));
    expect(admin.isAdmin, isTrue);

    final sa = await repo.login('superadmin@demo.test', 'superadmin123');
    expect(sa, isNotNull);
    expect(sa!.role, equals(UserRole.superAdmin));
    expect(sa.isSuperAdmin, isTrue);
  });
}
