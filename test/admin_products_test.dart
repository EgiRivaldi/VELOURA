import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinslady_kedaton/data/models/product_model.dart';
import 'package:twinslady_kedaton/features/admin/add_product_screen.dart';
import 'package:twinslady_kedaton/features/admin/admin_products_page.dart';
import 'package:twinslady_kedaton/features/admin/providers/admin_product_provider.dart';

void main() {
  group('Admin Product Management Tests', () {
    test('AdminProductListNotifier handles add, updateStock, and delete', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(adminProductListProvider.notifier);
      await notifier.loadProducts();

      final initialAsync = container.read(adminProductListProvider);
      final initialProducts = initialAsync.value!;
      final initialCount = initialProducts.length;
      expect(initialCount, greaterThan(0));

      // Test Add Product
      final testProduct = ProductModel(
        idProduct: 'prd_test_unique_99',
        idCategory: 'cat_tas',
        categoryName: 'Tas',
        productName: 'Tas Uji Coba Admin',
        price: 150000,
        originalPrice: 200000,
        stock: 15,
        sizes: 'One Size',
        colors: 'Hitam, Pink',
        description: 'Deskripsi uji coba admin',
        imageUrl: 'assets/images/placeholder_bag.png',
        updatedAt: DateTime.now(),
        isPopular: true,
      );

      final added = await notifier.addProduct(testProduct);
      expect(added, isTrue);

      final updatedAsync = container.read(adminProductListProvider);
      final updatedList = updatedAsync.value!;
      expect(updatedList.length, equals(initialCount + 1));
      expect(updatedList.any((p) => p.idProduct == 'prd_test_unique_99'), isTrue);

      // Test Update Stock
      final stockUpdated = await notifier.updateStock('prd_test_unique_99', 25);
      expect(stockUpdated, isTrue);

      final afterStockAsync = container.read(adminProductListProvider);
      final prodWithNewStock = afterStockAsync.value!
          .firstWhere((p) => p.idProduct == 'prd_test_unique_99');
      expect(prodWithNewStock.stock, equals(25));

      // Test Delete Product
      final deleted = await notifier.deleteProduct('prd_test_unique_99');
      expect(deleted, isTrue);

      final afterDeleteAsync = container.read(adminProductListProvider);
      expect(
        afterDeleteAsync.value!.any((p) => p.idProduct == 'prd_test_unique_99'),
        isFalse,
      );
    });

    testWidgets('AdminProductsPage renders products, category chips, and FAB',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: AdminProductsPage(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Kelola Produk'), findsOneWidget);
      expect(find.text('Tambah Produk'), findsOneWidget);
      expect(find.byType(FloatingActionButton), findsOneWidget);
      expect(find.text('✨ Semua'), findsOneWidget);
      expect(find.text('👜 Tas'), findsOneWidget);
      expect(find.text('👠 Sepatu'), findsOneWidget);
      expect(find.text('👡 Sandal'), findsOneWidget);
      expect(find.text('👛 Dompet'), findsOneWidget);

      // Verify at least one product card is rendered
      expect(find.byType(Card), findsWidgets);
    });

    testWidgets('AddProductScreen renders form and validates required fields',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: AddProductScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Tambah Produk Baru'), findsOneWidget);
      expect(find.text('1. Foto Produk'), findsOneWidget);
      expect(find.text('2. Kategori Produk'), findsOneWidget);
      expect(find.text('3. Informasi Dasar'), findsOneWidget);
      expect(find.text('Pilih dari Perangkat'), findsOneWidget);
      expect(find.text('Simpan & Publikasikan Produk'), findsOneWidget);

      // Scroll to button and tap Simpan with empty name should trigger validation
      final saveBtn = find.text('Simpan & Publikasikan Produk');
      await tester.ensureVisible(saveBtn);
      await tester.pumpAndSettle();
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(find.text('Nama produk wajib diisi'), findsOneWidget);
    });
  });
}
