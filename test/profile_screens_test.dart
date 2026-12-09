import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinslady_kedaton/data/models/address_model.dart';
import 'package:twinslady_kedaton/data/models/product_model.dart';
import 'package:twinslady_kedaton/data/models/user_model.dart';
import 'package:twinslady_kedaton/features/auth/auth_provider.dart';
import 'package:twinslady_kedaton/features/customer/address_screen.dart';
import 'package:twinslady_kedaton/features/customer/edit_profile_screen.dart';
import 'package:twinslady_kedaton/features/customer/help_screen.dart';
import 'package:twinslady_kedaton/features/customer/providers/address_provider.dart';
import 'package:twinslady_kedaton/features/customer/providers/wishlist_provider.dart';
import 'package:twinslady_kedaton/features/customer/settings_screen.dart';

void main() {
  group('Customer Profile Feature Screens & Providers Test', () {
    test('AddressNotifier adds, updates, sets primary, and deletes address correctly', () {
      final notifier = AddressNotifier();
      expect(notifier.state.length, 2);
      expect(notifier.state.first.isPrimary, isTrue);

      // Tambah alamat baru sebagai primary
      const newAddr = AddressModel(
        idAddress: 'addr_test',
        label: 'Kost Mahasiswi',
        receiverName: 'Aisyah Putri',
        phoneNumber: '08123456789',
        fullAddress: 'Jl. Gedong Meneng No. 5',
        district: 'Rajabasa',
        city: 'Bandar Lampung',
        postalCode: '35145',
        isPrimary: true,
      );
      notifier.addAddress(newAddr);

      expect(notifier.state.length, 3);
      expect(notifier.state.last.idAddress, 'addr_test');
      expect(notifier.state.last.isPrimary, isTrue);
      // Alamat lama harus otomatis tidak primary lagi
      expect(notifier.state.first.isPrimary, isFalse);

      // Ubah primary kembali ke alamat pertama
      notifier.setPrimary('addr_01');
      expect(notifier.state.firstWhere((a) => a.idAddress == 'addr_01').isPrimary, isTrue);
      expect(notifier.state.firstWhere((a) => a.idAddress == 'addr_test').isPrimary, isFalse);

      // Hapus alamat
      notifier.deleteAddress('addr_test');
      expect(notifier.state.length, 2);
      expect(notifier.state.any((a) => a.idAddress == 'addr_test'), isFalse);
    });

    test('WishlistNotifier toggles, removes, and clears products', () {
      final container = ProviderContainer();
      final notifier = container.read(wishlistProvider.notifier);

      final testProduct = ProductModel(
        idProduct: 'prd_test_99',
        idCategory: 'cat_tas',
        productName: 'Tas Mewah Uji Coba',
        price: 150000,
        stock: 5,
        sizes: 'One Size',
        colors: 'Pink',
        description: 'Deskripsi tes',
        imageUrl: 'assets/images/placeholder_bag.png',
        updatedAt: DateTime.now(),
      );

      notifier.toggleWishlist(testProduct);
      expect(notifier.isInWishlist('prd_test_99'), isTrue);

      notifier.toggleWishlist(testProduct);
      expect(notifier.isInWishlist('prd_test_99'), isFalse);

      notifier.toggleWishlist(testProduct);
      expect(notifier.isInWishlist('prd_test_99'), isTrue);
      notifier.clearWishlist();
      expect(notifier.state.isEmpty, isTrue);
    });

    testWidgets('EditProfileScreen renders fields and updates currentUserProvider on save',
        (tester) async {
      final testUser = const UserModel(
        id: 'usr_test',
        name: 'Customer Test',
        email: 'customer.test@veloura.test',
        role: 'customer',
        phone: '081234567890',
      );

      final container = ProviderContainer(
        overrides: [
          currentUserProvider.overrideWith((ref) => testUser),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: EditProfileScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Edit Profil'), findsOneWidget);
      expect(find.text('Nama Lengkap'), findsOneWidget);
      expect(find.text('Customer Test'), findsOneWidget);
      expect(find.text('customer.test@veloura.test'), findsOneWidget);
      expect(find.text('Email Akun (Terkunci)'), findsOneWidget);
      expect(find.text('Email akun terdaftar dan tidak dapat diubah.'), findsOneWidget);

      // Buka modal pemilih foto/avatar
      final avatarButton = find.text('Ubah Foto / Avatar Profil');
      await tester.tap(avatarButton);
      await tester.pumpAndSettle();

      expect(find.text('Pilih Foto / Avatar Profil'), findsOneWidget);
      expect(find.text('Sakura Pink'), findsOneWidget);

      // Pilih salah satu avatar
      await tester.tap(find.text('Sakura Pink'));
      await tester.pumpAndSettle();

      // Tunggu hingga snackbar menghilang
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      // Ubah nama
      final nameField = find.widgetWithText(TextFormField, 'Customer Test');
      await tester.enterText(nameField, 'Customer Test Updated');

      final saveButton = find.text('Simpan Perubahan');
      await tester.ensureVisible(saveButton);
      await tester.tap(saveButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));

      expect(container.read(currentUserProvider)?.name, 'Customer Test Updated');
      expect(container.read(currentUserProvider)?.avatarUrl, '🌸');
      // Email tetap tidak berubah
      expect(container.read(currentUserProvider)?.email, 'customer.test@veloura.test');
    });

    testWidgets('EditProfileScreen picking from device gallery sets base64 avatar',
        (tester) async {
      final testUser = const UserModel(
        id: 'usr_test_2',
        name: 'Aisyah Cantik',
        email: 'aisyah@twinslady.test',
        role: 'customer',
        phone: '081234567890',
      );

      final container = ProviderContainer(
        overrides: [
          currentUserProvider.overrideWith((ref) => testUser),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: EditProfileScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Tap ubah avatar
      await tester.tap(find.text('Ubah Foto / Avatar Profil'));
      await tester.pumpAndSettle();

      // Scroll bottom sheet agar tile galeri terlihat
      await tester.drag(
        find.byType(SingleChildScrollView).last,
        const Offset(0, -300),
      );
      await tester.pumpAndSettle();

      // Tap 'Pilih dari Galeri Perangkat'
      await tester.tap(find.text('Pilih dari Galeri Perangkat'));
      await tester.pumpAndSettle();

      // Tunggu hingga snackbar selesai
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();

      // Tap Simpan
      final saveBtn = find.text('Simpan Perubahan');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));

      expect(container.read(currentUserProvider)?.avatarUrl, isNotNull);
      expect(
        container.read(currentUserProvider)?.avatarUrl?.startsWith('data:image'),
        isTrue,
      );
    });

    testWidgets('AddressScreen renders Click & Collect store point and address list',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: AddressScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Daftar Alamat'), findsOneWidget);
      expect(find.text('Toko Fisik VELOURA'), findsOneWidget);
      expect(find.text('Titik Utama Pengambilan Barang (Click & Collect)'), findsOneWidget);
      expect(find.text('Rumah (Utama)'), findsOneWidget);
      expect(find.text('Tambah Alamat Baru'), findsOneWidget);
    });

    testWidgets('SettingsScreen renders notification switches and info items',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: SettingsScreen(),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Pengaturan'), findsOneWidget);
      expect(find.text('Pengingat Pickup Barang'), findsOneWidget);
      expect(find.text('Promo & Diskon Baru'), findsOneWidget);
      expect(find.text('Ubah Kata Sandi'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Syarat & Ketentuan Click & Collect'),
        200,
      );
      expect(find.text('Syarat & Ketentuan Click & Collect'), findsOneWidget);
    });

    testWidgets('HelpScreen renders FAQ items and customer service contacts',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: HelpScreen(),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Pusat Bantuan'), findsOneWidget);
      expect(find.text('Butuh Bantuan Langsung?'), findsOneWidget);
      expect(find.text('Chat WhatsApp'), findsOneWidget);
      expect(find.text('Pertanyaan Sering Diajukan (FAQ)'), findsOneWidget);
      expect(
        find.text('Bagaimana cara mengambil pesanan di toko (Click & Collect)?'),
        findsOneWidget,
      );
    });
  });
}
