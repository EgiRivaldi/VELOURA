import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinslady_kedaton/core/theme/app_theme.dart';
import 'package:twinslady_kedaton/core/widgets/product_image_widget.dart';
import 'package:twinslady_kedaton/data/models/product_model.dart';
import 'package:twinslady_kedaton/data/repositories/cart_repository.dart';
import 'package:twinslady_kedaton/data/repositories/category_repository.dart';
import 'package:twinslady_kedaton/data/repositories/product_repository.dart';
import 'package:twinslady_kedaton/features/customer/cart_screen.dart';
import 'package:twinslady_kedaton/features/customer/customer_home_page.dart';
import 'package:twinslady_kedaton/features/customer/customer_shell.dart';
import 'package:twinslady_kedaton/features/customer/product_detail_screen.dart';
import 'package:twinslady_kedaton/features/customer/providers/cart_provider.dart';
import 'package:twinslady_kedaton/features/customer/providers/product_provider.dart';

void main() {
  group('AUDIT TAHAP 2 — TWINSLADY KEDATON', () {
    late MockCartRepository cartRepo;
    late ProductModel sampleProduct;

    setUp(() {
      cartRepo = MockCartRepository();

      sampleProduct = ProductModel(
        idProduct: 'prd_spt_01',
        idCategory: 'cat_sepatu',
        categoryName: 'Sepatu',
        productName: 'Selena Pointed Heels 5cm',
        price: 300000,
        stock: 5, // Total stok fisik di toko adalah 5
        sizes: '36, 37, 38, 39, 40',
        colors: 'Hitam, Pink Nude',
        description: 'Heels cantik',
        imageUrl: '',
        isAvailable: true,
        updatedAt: DateTime.now(),
        originalPrice: 400000,
        rating: 4.9,
        reviewCount: 150,
        isPopular: true,
      );
    });

    // -------------------------------------------------------------------------
    // 1. AUDIT VALIDASI STOK TOTAL PRODUK LINTAS KOMBINASI VARIAN
    // -------------------------------------------------------------------------
    test(
        'Audit 1: Total kombinasi seluruh varian warna & ukuran tidak boleh melebihi product.stock (5)',
        () async {
      const userId = 'usr_cust_01';

      // 1. Tambah varian A (Hitam, size 37) sebanyak 3 pcs (stok tersisa: 2)
      final itemA = await cartRepo.addToCart(
        userId: userId,
        product: sampleProduct,
        selectedSize: '37',
        selectedColor: 'Hitam',
        quantity: 3,
      );
      expect(itemA.quantity, equals(3));
      expect(cartRepo.getTotalQuantityForProduct(userId, sampleProduct.idProduct), equals(3));

      // 2. Tambah varian B (Pink Nude, size 38) sebanyak 2 pcs (stok tersisa: 0)
      final itemB = await cartRepo.addToCart(
        userId: userId,
        product: sampleProduct,
        selectedSize: '38',
        selectedColor: 'Pink Nude',
        quantity: 2,
      );
      expect(itemB.quantity, equals(2));
      expect(cartRepo.getTotalQuantityForProduct(userId, sampleProduct.idProduct), equals(5));

      // 3. Tambah varian C (Hitam, size 39) sebanyak 1 pcs -> HARUS DITOLAK karena total sudah 5
      expect(
        () async => await cartRepo.addToCart(
          userId: userId,
          product: sampleProduct,
          selectedSize: '39',
          selectedColor: 'Hitam',
          quantity: 1,
        ),
        throwsA(isA<Exception>()),
      );

      // 4. Coba tambah lagi varian A yang sudah ada -> HARUS DITOLAK
      expect(
        () async => await cartRepo.addToCart(
          userId: userId,
          product: sampleProduct,
          selectedSize: '37',
          selectedColor: 'Hitam',
          quantity: 1,
        ),
        throwsA(isA<Exception>()),
      );

      // 5. Verifikasi di keranjang kuantitas tetap tepat 5
      final items = await cartRepo.getCartItems(userId);
      final totalQty = items.fold(0, (sum, i) => sum + i.quantity);
      expect(totalQty, equals(5));
    });

    test(
        'Audit 1b: updateQuantity dibatasi oleh sisa stok dari varian lain produk yang sama',
        () async {
      const userId = 'usr_cust_01';

      final itemA = await cartRepo.addToCart(
        userId: userId,
        product: sampleProduct,
        selectedSize: '37',
        selectedColor: 'Hitam',
        quantity: 3,
      );

      final itemB = await cartRepo.addToCart(
        userId: userId,
        product: sampleProduct,
        selectedSize: '38',
        selectedColor: 'Pink Nude',
        quantity: 2,
      );

      // Coba naikkan itemB dari 2 menjadi 5 (padahal itemA sudah mengambil 3 dari total stok 5)
      await cartRepo.updateQuantity(itemB.idCart, 5, userId: userId);

      final items = await cartRepo.getCartItems(userId);
      final updatedB = items.firstWhere((i) => i.idCart == itemB.idCart);

      // Maksimal untuk itemB hanya boleh 5 - 3 = 2
      expect(updatedB.quantity, equals(2));
      expect(items.firstWhere((i) => i.idCart == itemA.idCart).quantity, equals(3));
    });

    // -------------------------------------------------------------------------
    // 2. AUDIT ISOLASI DATA KERANJANG BERDASARKAN ID_USER & LOGOUT
    // -------------------------------------------------------------------------
    test('Audit 2: Keranjang belanja terisolasi sepenuhnya antar user', () async {
      const userA = 'usr_cust_01';
      const userB = 'usr_cust_02';

      // User A belanja 2 item
      await cartRepo.addToCart(
        userId: userA,
        product: sampleProduct,
        selectedSize: '37',
        selectedColor: 'Hitam',
        quantity: 2,
      );

      // Keranjang User B harus tetap kosong
      var cartB = await cartRepo.getCartItems(userB);
      expect(cartB.isEmpty, isTrue);

      // User B belanja 1 item
      await cartRepo.addToCart(
        userId: userB,
        product: sampleProduct,
        selectedSize: '38',
        selectedColor: 'Pink Nude',
        quantity: 1,
      );

      // Keranjang User A tetap memiliki 2 item miliknya sendiri
      var cartA = await cartRepo.getCartItems(userA);
      expect(cartA.length, equals(1));
      expect(cartA.first.quantity, equals(2));

      // User B mengosongkan keranjang miliknya
      await cartRepo.clearCart(userB);
      cartB = await cartRepo.getCartItems(userB);
      expect(cartB.isEmpty, isTrue);

      // Keranjang User A TIDAK terpengaruh dan tetap utuh
      cartA = await cartRepo.getCartItems(userA);
      expect(cartA.length, equals(1));
      expect(cartA.first.quantity, equals(2));
    });

    // -------------------------------------------------------------------------
    // 3. AUDIT KONSISTENSI DENGAN TABEL MYSQL PRODUCTS
    // -------------------------------------------------------------------------
    test(
        'Audit 3: ProductModel.toMap hanya memuat 11 kolom fisik MySQL db_twinslady',
        () {
      final map = sampleProduct.toMap();

      // Kolom fisik resmi database MySQL db_twinslady
      final expectedColumns = [
        'id_product',
        'id_category',
        'product_name',
        'price',
        'stock',
        'sizes',
        'colors',
        'description',
        'image_url',
        'is_available',
        'updated_at',
      ];

      expect(map.keys.length, equals(expectedColumns.length));
      for (final col in expectedColumns) {
        expect(map.containsKey(col), isTrue, reason: 'Kolom $col harus ada');
      }

      // Pastikan field UI demo TIDAK mencemari skema fisik database
      expect(map.containsKey('originalPrice'), isFalse);
      expect(map.containsKey('original_price'), isFalse);
      expect(map.containsKey('rating'), isFalse);
      expect(map.containsKey('reviewCount'), isFalse);
      expect(map.containsKey('isPopular'), isFalse);
      expect(map.containsKey('categoryName'), isFalse);
    });

    // -------------------------------------------------------------------------
    // 4. AUDIT KETEPATAN SUBTOTAL, KUANTITAS, & PENGHAPUSAN
    // -------------------------------------------------------------------------
    test('Audit 4: Ketepatan perhitungan subtotal secara otomatis', () async {
      final notifier = CartNotifier(cartRepo, 'usr_calc_test');

      expect(notifier.state.subtotal, equals(0));
      expect(notifier.state.formattedSubtotal, equals('Rp 0'));

      // Tambah item 1: harga 300.000 x 2 = 600.000
      await notifier.addToCart(
        product: sampleProduct,
        selectedSize: '37',
        selectedColor: 'Hitam',
        quantity: 2,
      );
      expect(notifier.state.subtotal, equals(600000));
      expect(notifier.state.formattedSubtotal, equals('Rp 600.000'));
      expect(notifier.state.totalQuantity, equals(2));

      // Tambah 1 lagi pada varian yang sama -> subtotal 300.000 x 3 = 900.000
      await notifier.increaseQuantity(notifier.state.items.first.idCart);
      expect(notifier.state.subtotal, equals(900000));
      expect(notifier.state.totalQuantity, equals(3));

      // Kurangi 1 -> subtotal kembali 600.000
      await notifier.decreaseQuantity(notifier.state.items.first.idCart);
      expect(notifier.state.subtotal, equals(600000));

      // Hapus item -> subtotal 0
      await notifier.removeItem(notifier.state.items.first.idCart);
      expect(notifier.state.subtotal, equals(0));
      expect(notifier.state.items.isEmpty, isTrue);
    });

    // -------------------------------------------------------------------------
    // 5. AUDIT NAVIGASI CUSTOMERSHELL & TOMBOL BACK ANDROID
    // -------------------------------------------------------------------------
    testWidgets(
        'Audit 5: CustomerShell PopScope mengembalikan ke Beranda jika di tab selain Beranda',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            productRepositoryProvider.overrideWithValue(MockProductRepository()),
            categoryRepositoryProvider.overrideWithValue(
              MockCategoryRepository(),
            ),
          ],
          child: const MaterialApp(
            home: CustomerShell(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final element = tester.element(find.byType(CustomerShell));
      final container = ProviderScope.containerOf(element);

      // Awal di Tab 0 (Beranda)
      expect(container.read(customerTabProvider), equals(0));

      // Pindah ke Tab 1 (Kategori)
      container.read(customerTabProvider.notifier).state = 1;
      await tester.pumpAndSettle();
      expect(container.read(customerTabProvider), equals(1));

      // Simulasikan Android Back Button via PopScope
      final popScope = tester.widget<PopScope>(find.byWidgetPredicate((w) => w is PopScope));
      expect(popScope.canPop, isFalse); // Tidak langsung keluar app

      popScope.onPopInvokedWithResult?.call(false, null);
      await tester.pumpAndSettle();

      // Harus kembali ke Tab 0 (Beranda)
      expect(container.read(customerTabProvider), equals(0));

      // Sekarang di Tab 0, canPop harus bernilai true
      final popScopeAtHome =
          tester.widget<PopScope>(find.byWidgetPredicate((w) => w is PopScope));
      expect(popScopeAtHome.canPop, isTrue);
    });

    // -------------------------------------------------------------------------
    // 6. AUDIT RESPONSIVITAS LAYAR 320dp, 360dp, 390dp, 430dp
    // -------------------------------------------------------------------------
    final testResolutions = [
      {'name': '320dp (Extra Small)', 'width': 320.0, 'height': 568.0},
      {'name': '360dp (Standard Small)', 'width': 360.0, 'height': 640.0},
      {'name': '390dp (Standard Modern)', 'width': 390.0, 'height': 844.0},
      {'name': '430dp (Large Display)', 'width': 430.0, 'height': 932.0},
    ];

    for (final res in testResolutions) {
      testWidgets(
          'Audit 6: ProductDetailScreen bebas RenderFlex overflow pada ${res['name']}',
          (WidgetTester tester) async {
        final w = res['width'] as double;
        final h = res['height'] as double;

        tester.view.physicalSize = Size(w * 2, h * 2);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              productRepositoryProvider.overrideWithValue(
                MockProductRepository(),
              ),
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

        expect(tester.takeException(), isNull,
            reason: 'Tidak boleh ada overflow pada ${res['name']}');
      });

      testWidgets(
          'Audit 6b: CartScreen bebas RenderFlex overflow pada ${res['name']}',
          (WidgetTester tester) async {
        final w = res['width'] as double;
        final h = res['height'] as double;

        tester.view.physicalSize = Size(w * 2, h * 2);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const CartScreen(),
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull,
            reason: 'CartScreen tidak boleh overflow pada ${res['name']}');
      });

      testWidgets(
          'Audit 6c: CustomerHomePage bebas RenderFlex overflow pada ${res['name']}',
          (WidgetTester tester) async {
        final w = res['width'] as double;
        final h = res['height'] as double;

        tester.view.physicalSize = Size(w * 2, h * 2);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              productRepositoryProvider.overrideWithValue(
                MockProductRepository(),
              ),
              categoryRepositoryProvider.overrideWithValue(
                MockCategoryRepository(),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const CustomerHomePage(),
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull,
            reason: 'CustomerHomePage tidak boleh overflow pada ${res['name']}');
      });
    }

    // -------------------------------------------------------------------------
    // 7. AUDIT PENANGANAN GAMBAR RUSAK / FALLBACK ELEGAN
    // -------------------------------------------------------------------------
    testWidgets('Audit 7: ProductImageWidget fallback ke ikon kategori jika gambar rusak',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ProductImageWidget(
              imageUrl: 'https://invalid-broken-domain-url.test/image.jpg',
              category: 'Tas',
            ),
          ),
        ),
      );

      await tester.pump();

      // Verifikasi widget merender fallback ikon tas tanpa crash
      expect(find.byIcon(Icons.shopping_bag_outlined), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
