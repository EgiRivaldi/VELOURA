import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinslady_kedaton/core/theme/app_theme.dart';
import 'package:twinslady_kedaton/data/models/product_model.dart';
import 'package:twinslady_kedaton/data/repositories/cart_repository.dart';
import 'package:twinslady_kedaton/data/repositories/category_repository.dart';
import 'package:twinslady_kedaton/data/repositories/product_repository.dart';
import 'package:twinslady_kedaton/features/customer/cart_screen.dart';
import 'package:twinslady_kedaton/features/customer/product_detail_screen.dart';
import 'package:twinslady_kedaton/features/customer/providers/cart_provider.dart';
import 'package:twinslady_kedaton/features/customer/providers/product_provider.dart';

void main() {
  group('Customer Widgets & Mobile UI Tests (Tahap 2)', () {
    testWidgets(
        'ProductDetailScreen renders correctly and shows product information',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360 * 2, 780 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            productRepositoryProvider.overrideWithValue(MockProductRepository()),
            categoryRepositoryProvider.overrideWithValue(
              MockCategoryRepository(),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const ProductDetailScreen(idProduct: 'prd_tas_01'),
          ),
        ),
      );

      // Advance clock past the 100ms future delay
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      expect(find.text('Claire Shoulder Bag Premium'), findsWidgets);
      expect(find.text('Rp 249.000'), findsOneWidget);
      expect(find.text('Pilih Warna:'), findsOneWidget);
      expect(find.text('Pilih Ukuran:'), findsOneWidget);
      expect(find.text('+ Tambah ke Keranjang'), findsOneWidget);
    });

    testWidgets(
        'ProductDetailScreen for out-of-stock product shows disabled button',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            productRepositoryProvider.overrideWithValue(MockProductRepository()),
            categoryRepositoryProvider.overrideWithValue(
              MockCategoryRepository(),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const ProductDetailScreen(idProduct: 'prd_tas_04'),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      expect(find.text('Rosie Crossbody Chic (Edisi Terbatas)'), findsWidgets);
      expect(find.text('STOK HABIS DI TOKO VELOURA'), findsOneWidget);
      expect(find.text('Stok Habis'), findsOneWidget);
    });

    testWidgets(
        'CartScreen shows EmptyState when cart has no items',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            cartRepositoryProvider.overrideWithValue(MockCartRepository()),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const CartScreen(),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      expect(find.text('Keranjang Masih Kosong'), findsOneWidget);
      expect(find.text('Mulai Belanja'), findsOneWidget);
    });

    testWidgets(
        'CartScreen displays items, calculated subtotal, and quantity controls',
        (WidgetTester tester) async {
      final container = ProviderContainer(
        overrides: [
          cartRepositoryProvider.overrideWithValue(MockCartRepository()),
        ],
      );
      addTearDown(container.dispose);

      final sampleProduct = ProductModel(
        idProduct: 'prd_tas_01',
        idCategory: 'cat_tas',
        categoryName: 'Tas',
        productName: 'Claire Shoulder Bag Premium',
        price: 249000,
        stock: 10,
        sizes: 'One Size',
        colors: 'Hitam',
        description: 'Test',
        imageUrl: '',
        isAvailable: true,
        updatedAt: DateTime.now(),
      );

      // Add 2 items to cart
      await container.read(cartProvider.notifier).addToCart(
            product: sampleProduct,
            selectedSize: 'One Size',
            selectedColor: 'Hitam',
            quantity: 2,
          );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const CartScreen(),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      // Verify item rendered
      expect(find.text('Claire Shoulder Bag Premium'), findsOneWidget);
      expect(find.text('Warna: Hitam'), findsOneWidget);
      expect(find.text('Ukuran: One Size'), findsOneWidget);
      expect(find.text('Rp 498.000'), findsWidgets);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('Lanjut Checkout (Click & Collect)'), findsOneWidget);
    });

    testWidgets(
        'Customer screens do not cause RenderFlex overflow on small screen (360dp)',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360 * 2, 640 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            productRepositoryProvider.overrideWithValue(MockProductRepository()),
            categoryRepositoryProvider.overrideWithValue(
              MockCategoryRepository(),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const ProductDetailScreen(idProduct: 'prd_spt_01'),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      // No exception or overflow
      expect(tester.takeException(), isNull);
    });
  });
}
