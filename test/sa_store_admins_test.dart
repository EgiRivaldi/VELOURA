import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinslady_kedaton/data/repositories/api_store_admin_repository.dart';
import 'package:twinslady_kedaton/features/super_admin/providers/sa_store_admins_provider.dart';
import 'package:twinslady_kedaton/features/super_admin/sa_store_admins_page.dart';

void main() {
  group('Super Admin Store Admins Feature Test (Phase 7 Real API)', () {
    test('StoreAdminAccount.fromMap parses backend payload cleanly', () {
      final acc = StoreAdminAccount.fromMap({
        'id_user': 7,
        'full_name': 'Rina Admin',
        'email': 'rina@veloura.id',
        'phone_number': '08123456789',
        'role': 'admin',
        'is_active': true,
        'must_change_password': true,
      });

      expect(acc.idUser, '7');
      expect(acc.fullName, 'Rina Admin');
      expect(acc.email, 'rina@veloura.id');
      expect(acc.role, 'admin');
      expect(acc.isActive, isTrue);
      expect(acc.mustChangePassword, isTrue);
    });

    testWidgets('SAStoreAdminsPage renders EmptyState and real admin cards',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storeAdminsListProvider.overrideWith((ref) async => const []),
          ],
          child: const MaterialApp(
            home: SAStoreAdminsPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Manajemen Admin Toko'), findsOneWidget);
      expect(find.text('Belum ada Admin Toko'), findsOneWidget);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storeAdminsListProvider.overrideWith(
              (ref) async => const [
                StoreAdminAccount(
                  idUser: '12',
                  fullName: 'Siti Kasir',
                  email: 'siti@veloura.id',
                  isActive: true,
                ),
              ],
            ),
          ],
          child: const MaterialApp(
            home: SAStoreAdminsPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Siti Kasir'), findsOneWidget);
      expect(find.text('siti@veloura.id'), findsOneWidget);
      expect(find.text('Aktif'), findsOneWidget);
    });
  });
}
