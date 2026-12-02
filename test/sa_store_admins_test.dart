import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinslady_kedaton/data/models/user_model.dart';
import 'package:twinslady_kedaton/features/super_admin/providers/sa_store_admins_provider.dart';
import 'package:twinslady_kedaton/features/super_admin/sa_store_admins_page.dart';

void main() {
  group('Super Admin Store Admins Feature Test', () {
    test('StoreAdminsNotifier adds and removes admin correctly', () {
      final notifier = StoreAdminsNotifier();
      expect(notifier.state.isEmpty, isTrue);

      notifier.addAdminByName('Rina Admin');
      expect(notifier.state.length, 1);
      final admin = notifier.state.first;
      expect(admin.name, 'Rina Admin');
      expect(admin.role, UserRole.admin);
      expect(admin.email, 'rinaadmin@veloura.test');

      notifier.removeAdmin(admin.id);
      expect(notifier.state.isEmpty, isTrue);
    });

    testWidgets('SAStoreAdminsPage shows EmptyState when empty, opens dialog, and adds admin',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: SAStoreAdminsPage(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Memastikan EmptyState awal muncul
      expect(find.text('Admin Toko'), findsOneWidget);
      expect(find.text('Belum ada admin toko'), findsOneWidget);
      expect(find.text('Tambahkan admin untuk mengelola toko'), findsOneWidget);
      expect(find.text('Tambah Admin'), findsOneWidget);

      // Tekan tombol Tambah Admin pada EmptyState
      await tester.tap(find.text('Tambah Admin'));
      await tester.pumpAndSettle();

      // Dialog Tambah Admin terbuka dengan 1 input nama admin
      expect(find.text('Tambah Admin Toko'), findsOneWidget);
      expect(find.text('Nama Admin'), findsOneWidget);

      // Masukkan nama admin
      final nameField = find.widgetWithText(TextFormField, '');
      await tester.enterText(nameField, 'Siti Rahma Kasir');

      // Tekan Tambahkan Admin
      await tester.tap(find.text('Tambahkan Admin'));
      await tester.pumpAndSettle();

      // Dialog tertutup dan kartu admin baru tampil
      expect(find.text('Belum ada admin toko'), findsNothing);
      expect(find.text('Siti Rahma Kasir'), findsOneWidget);
      expect(find.text('Aktif'), findsOneWidget);
      expect(find.text('Admin Toko (Kasir / Operasional)'), findsOneWidget);
      expect(find.text('sitirahmakasir@veloura.test'), findsOneWidget);

      // Hapus admin
      final deleteBtn = find.byIcon(Icons.delete_outline);
      await tester.tap(deleteBtn);
      await tester.pumpAndSettle();

      expect(find.text('Hapus Admin Toko?'), findsOneWidget);
      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();

      // Kembali ke EmptyState
      expect(find.text('Belum ada admin toko'), findsOneWidget);
    });
  });
}

