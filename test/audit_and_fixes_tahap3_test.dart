import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinslady_kedaton/core/theme/app_theme.dart';
import 'package:twinslady_kedaton/data/models/payment_method_model.dart';
import 'package:twinslady_kedaton/data/models/cart_item_model.dart';
import 'package:twinslady_kedaton/data/models/order_model.dart';
import 'package:twinslady_kedaton/data/models/payment_model.dart';
import 'package:twinslady_kedaton/data/models/product_model.dart';
import 'package:twinslady_kedaton/data/models/user_model.dart';
import 'package:twinslady_kedaton/data/repositories/notification_repository.dart';
import 'package:twinslady_kedaton/data/repositories/order_repository.dart';
import 'package:twinslady_kedaton/data/repositories/payment_repository.dart';
import 'package:twinslady_kedaton/data/repositories/product_repository.dart';
import 'package:twinslady_kedaton/features/auth/auth_provider.dart';
import 'package:twinslady_kedaton/features/customer/customer_order_detail_screen.dart';
import 'package:twinslady_kedaton/features/customer/customer_pickup_code_screen.dart';
import 'package:twinslady_kedaton/features/customer/payment_instruction_screen.dart';
import 'package:twinslady_kedaton/features/customer/providers/order_provider.dart';

/// Mock Payment Repository khusus untuk menguji kegagalan parsial (transaksi atomik)
class _FailingPaymentRepository implements PaymentRepository {
  bool shouldFail = false;

  @override
  Future<List<PaymentMethodModel>> getPaymentMethods() async => [];

  @override
  Future<PaymentMethodModel?> getPaymentMethodById(String idPaymentMethod) async => null;

  @override
  Future<PaymentModel?> getPaymentById(String idPayment) async => null;

  @override
  Future<PaymentModel> createPayment({
    required String idOrder,
    required String idPaymentMethod,
    required int amountToPay,
  }) async {
    if (shouldFail) {
      throw Exception('Simulasi kegagalan gateway payment repository.');
    }
    return PaymentModel(
      idPayment: 'pay_test',
      idOrder: idOrder,
      idPaymentMethod: idPaymentMethod,
      amountToPay: amountToPay,
      paymentStatus: 'unpaid',
      paymentCode: 'SIM-999999',
      expiredAt: DateTime.now().add(const Duration(hours: 24)),
    );
  }

  @override
  Future<List<PaymentModel>> getAllPayments() async => [];

  @override
  Future<PaymentModel?> getPaymentByOrderId(String idOrder) async => null;

  @override
  Future<PaymentModel?> updatePaymentStatus(String idPayment, String status, {DateTime? paidAt, String? proofImageUrl}) async => null;
}

void main() {
  group('AUDIT FINAL TAHAP 3 — TWINSLADY KEDATON', () {
    late MockProductRepository productRepo;
    late MockPaymentRepository paymentRepo;
    late MockNotificationRepository notifRepo;
    late MockOrderRepository orderRepo;
    late ProductModel testProduct;

    setUp(() {
      productRepo = MockProductRepository();
      paymentRepo = MockPaymentRepository();
      notifRepo = MockNotificationRepository();
      orderRepo = MockOrderRepository(
        productRepo: productRepo,
        paymentRepo: paymentRepo,
        notificationRepo: notifRepo,
      );

      // Model produk dengan stok fisik 10 unit
      testProduct = ProductModel(
        idProduct: 'prd_audit_01',
        idCategory: 'cat_tas',
        productName: 'Audit Bag Fashion',
        price: 150000,
        stock: 10,
        sizes: 'One Size',
        colors: 'Pink Nude',
        description: 'Produk audit stok',
        imageUrl: '',
        isAvailable: true,
        updatedAt: DateTime.now(),
      );
      productRepo.addProduct(testProduct);
    });

    // =========================================================================
    // 1. AUDIT KONSISTENSI STOK (8 UJI WAJIB)
    // =========================================================================
    test('Audit 1.1: Stok awal 10 unit, checkout 3 unit menghasilkan 7 unit tersedia', () async {
      expect(productRepo.getAvailableStock('prd_audit_01'), 10);
      expect(productRepo.getReservedStock('prd_audit_01'), 0);

      final cartItem = CartItemModel(
        idCart: 'cart_01',
        idUser: 'usr_cust_01',
        idProduct: 'prd_audit_01',
        product: testProduct,
        quantity: 3,
        selectedSize: 'One Size',
        selectedColor: 'Pink Nude',
        addedAt: DateTime.now(),
      );

      final order = await orderRepo.createOrder(
        idUser: 'usr_cust_01',
        customerName: 'Pelanggan 1',
        customerPhone: '0812345678',
        cartItems: [cartItem],
        paymentMethod: 'QRIS',
      );

      expect(order.orderStatus, OrderStatus.menungguPembayaran);
      expect(productRepo.getReservedStock('prd_audit_01'), 3);
      expect(productRepo.getAvailableStock('prd_audit_01'), 7);
    });

    test('Audit 1.2: Setelah pembayaran berhasil, stok fisik 7 dan reservasi 0', () async {
      final cartItem = CartItemModel(
        idCart: 'cart_02',
        idUser: 'usr_cust_01',
        idProduct: 'prd_audit_01',
        product: testProduct,
        quantity: 3,
        selectedSize: 'One Size',
        selectedColor: 'Pink Nude',
        addedAt: DateTime.now(),
      );

      final order = await orderRepo.createOrder(
        idUser: 'usr_cust_01',
        customerName: 'Pelanggan 1',
        customerPhone: '0812345678',
        cartItems: [cartItem],
        paymentMethod: 'QRIS',
      );

      // Verifikasi pembayaran oleh Admin
      await orderRepo.verifyPayment(order.idOrder, approve: true, adminId: 'usr_admin_01');

      final updatedProduct = await productRepo.getProductById('prd_audit_01');
      expect(updatedProduct?.stock, 7, reason: 'Stok fisik harus berkurang menjadi 7');
      expect(productRepo.getReservedStock('prd_audit_01'), 0, reason: 'Reservasi harus kembali 0');
      expect(productRepo.getAvailableStock('prd_audit_01'), 7, reason: 'Stok tersedia harus 7');
    });

    test('Audit 1.3: Verifikasi pembayaran ulang ditolak dan tidak mengurangi stok kembali', () async {
      final cartItem = CartItemModel(
        idCart: 'cart_03',
        idUser: 'usr_cust_01',
        idProduct: 'prd_audit_01',
        product: testProduct,
        quantity: 2,
        selectedSize: 'One Size',
        selectedColor: 'Pink Nude',
        addedAt: DateTime.now(),
      );

      final order = await orderRepo.createOrder(
        idUser: 'usr_cust_01',
        customerName: 'Pelanggan 1',
        customerPhone: '0812345678',
        cartItems: [cartItem],
        paymentMethod: 'BCA VA',
      );

      // Verifikasi pertama
      await orderRepo.verifyPayment(order.idOrder, approve: true, adminId: 'usr_admin_01');
      final stockAfterFirst = (await productRepo.getProductById('prd_audit_01'))?.stock;
      expect(stockAfterFirst, 8);

      // Verifikasi kedua harus DITOLAK
      await expectLater(
        orderRepo.verifyPayment(order.idOrder, approve: true, adminId: 'usr_admin_01'),
        throwsA(isA<Exception>()),
      );

      final stockAfterSecond = (await productRepo.getProductById('prd_audit_01'))?.stock;
      expect(stockAfterSecond, 8, reason: 'Stok fisik tidak boleh berkurang dua kali');
      expect(productRepo.getReservedStock('prd_audit_01'), 0);
    });

    test('Audit 1.4: Pickup berhasil tidak mengurangi stok fisik kembali', () async {
      final cartItem = CartItemModel(
        idCart: 'cart_04',
        idUser: 'usr_cust_01',
        idProduct: 'prd_audit_01',
        product: testProduct,
        quantity: 2,
        selectedSize: 'One Size',
        selectedColor: 'Pink Nude',
        addedAt: DateTime.now(),
      );

      final order = await orderRepo.createOrder(
        idUser: 'usr_cust_01',
        customerName: 'Pelanggan 1',
        customerPhone: '0812345678',
        cartItems: [cartItem],
        paymentMethod: 'QRIS',
      );

      await orderRepo.verifyPayment(order.idOrder, approve: true, adminId: 'usr_admin_01');
      final readyOrder = await orderRepo.markOrderReadyForPickup(order.idOrder, adminId: 'usr_admin_01');
      expect(readyOrder?.pickupCode, isNotNull);

      // Handover barang ke customer
      final finishedOrder = await orderRepo.confirmPickupHandover(order.idOrder, adminId: 'usr_admin_01');
      expect(finishedOrder?.orderStatus, OrderStatus.selesai);

      final finalProduct = await productRepo.getProductById('prd_audit_01');
      expect(finalProduct?.stock, 8, reason: 'Stok tetap 8, tidak berkurang saat penyerahan');
      expect(productRepo.getAvailableStock('prd_audit_01'), 8);
    });

    test('Audit 1.5: Pembatalan order belum dibayar mengembalikan ketersediaan stok', () async {
      final cartItem = CartItemModel(
        idCart: 'cart_05',
        idUser: 'usr_cust_01',
        idProduct: 'prd_audit_01',
        product: testProduct,
        quantity: 4,
        selectedSize: 'One Size',
        selectedColor: 'Pink Nude',
        addedAt: DateTime.now(),
      );

      final order = await orderRepo.createOrder(
        idUser: 'usr_cust_01',
        customerName: 'Pelanggan 1',
        customerPhone: '0812345678',
        cartItems: [cartItem],
        paymentMethod: 'QRIS',
      );

      expect(productRepo.getAvailableStock('prd_audit_01'), 6);
      expect(productRepo.getReservedStock('prd_audit_01'), 4);

      // Pembatalan
      final cancelled = await orderRepo.cancelOrder(order.idOrder, userId: 'usr_cust_01');
      expect(cancelled?.orderStatus, OrderStatus.dibatalkan);

      expect(productRepo.getReservedStock('prd_audit_01'), 0);
      expect(productRepo.getAvailableStock('prd_audit_01'), 10, reason: 'Stok tersedia pulih utuh ke 10');
    });

    test('Audit 1.6: Pembatalan berulang ditolak dan tidak menggandakan stok', () async {
      final cartItem = CartItemModel(
        idCart: 'cart_06',
        idUser: 'usr_cust_01',
        idProduct: 'prd_audit_01',
        product: testProduct,
        quantity: 3,
        selectedSize: 'One Size',
        selectedColor: 'Pink Nude',
        addedAt: DateTime.now(),
      );

      final order = await orderRepo.createOrder(
        idUser: 'usr_cust_01',
        customerName: 'Pelanggan 1',
        customerPhone: '0812345678',
        cartItems: [cartItem],
        paymentMethod: 'QRIS',
      );

      // Pembatalan pertama
      await orderRepo.cancelOrder(order.idOrder, userId: 'usr_cust_01');
      expect(productRepo.getAvailableStock('prd_audit_01'), 10);

      // Pembatalan kedua harus ditolak
      await expectLater(
        orderRepo.cancelOrder(order.idOrder, userId: 'usr_cust_01'),
        throwsA(isA<Exception>()),
      );

      expect(productRepo.getAvailableStock('prd_audit_01'), 10, reason: 'Stok tidak boleh bertambah jadi 13');
    });

    test('Audit 1.7: Dua pesanan yang memesan produk sama tidak boleh membuat total reservasi melebihi stok', () async {
      final cartItem1 = CartItemModel(
        idCart: 'cart_07a',
        idUser: 'usr_cust_01',
        idProduct: 'prd_audit_01',
        product: testProduct,
        quantity: 7,
        selectedSize: 'One Size',
        selectedColor: 'Pink Nude',
        addedAt: DateTime.now(),
      );

      final cartItem2 = CartItemModel(
        idCart: 'cart_07b',
        idUser: 'usr_cust_02',
        idProduct: 'prd_audit_01',
        product: testProduct,
        quantity: 5, // Total 7 + 5 = 12 > 10
        selectedSize: 'One Size',
        selectedColor: 'Pink Nude',
        addedAt: DateTime.now(),
      );

      // Order pertama sukses
      final order1 = await orderRepo.createOrder(
        idUser: 'usr_cust_01',
        customerName: 'Pelanggan 1',
        customerPhone: '0812345678',
        cartItems: [cartItem1],
        paymentMethod: 'QRIS',
      );
      expect(order1.orderStatus, OrderStatus.menungguPembayaran);
      expect(productRepo.getAvailableStock('prd_audit_01'), 3);

      // Order kedua harus DITOLAK karena stok tersisa hanya 3
      await expectLater(
        orderRepo.createOrder(
          idUser: 'usr_cust_02',
          customerName: 'Pelanggan 2',
          customerPhone: '0898765432',
          cartItems: [cartItem2],
          paymentMethod: 'DANA',
        ),
        throwsA(isA<Exception>()),
      );

      expect(productRepo.getReservedStock('prd_audit_01'), 7);
      expect(productRepo.getAvailableStock('prd_audit_01'), 3);
    });

    test('Audit 1.8: Checkout gagal tidak meninggalkan reservasi yatim (Atomic Rollback)', () async {
      final failingPaymentRepo = _FailingPaymentRepository();
      final atomicOrderRepo = MockOrderRepository(
        productRepo: productRepo,
        paymentRepo: failingPaymentRepo,
        notificationRepo: notifRepo,
      );

      final cartItem = CartItemModel(
        idCart: 'cart_08',
        idUser: 'usr_cust_01',
        idProduct: 'prd_audit_01',
        product: testProduct,
        quantity: 4,
        selectedSize: 'One Size',
        selectedColor: 'Pink Nude',
        addedAt: DateTime.now(),
      );

      // Set simulasi kegagalan payment repo
      failingPaymentRepo.shouldFail = true;

      await expectLater(
        atomicOrderRepo.createOrder(
          idUser: 'usr_cust_01',
          customerName: 'Pelanggan 1',
          customerPhone: '0812345678',
          cartItems: [cartItem],
          paymentMethod: 'QRIS',
        ),
        throwsA(isA<Exception>()),
      );

      // Periksa apakah reservasi di-rollback dan tidak ada order yatim
      expect(productRepo.getReservedStock('prd_audit_01'), 0, reason: 'Reservasi harus kembali 0');
      expect(productRepo.getAvailableStock('prd_audit_01'), 10, reason: 'Stok tersedia utuh 10');
      final allOrders = await atomicOrderRepo.getAllOrders();
      expect(allOrders.any((o) => o.customerName == 'Pelanggan 1'), isFalse, reason: 'Order setengah jadi tidak boleh disimpan');
    });

    // =========================================================================
    // 2. AUDIT STATE MACHINE & KEAMANAN TRANSISI
    // =========================================================================
    test('Audit 2.1: Pesanan Paid tidak otomatis kedaluwarsa oleh checkAndExpireOrders', () async {
      final cartItem = CartItemModel(
        idCart: 'cart_sm_01',
        idUser: 'usr_cust_01',
        idProduct: 'prd_audit_01',
        product: testProduct,
        quantity: 1,
        selectedSize: 'One Size',
        selectedColor: 'Pink Nude',
        addedAt: DateTime.now(),
      );

      final order = await orderRepo.createOrder(
        idUser: 'usr_cust_01',
        customerName: 'Pelanggan 1',
        customerPhone: '0812345678',
        cartItems: [cartItem],
        paymentMethod: 'QRIS',
      );

      await orderRepo.verifyPayment(order.idOrder, approve: true, adminId: 'usr_admin_01');

      // Majukan waktu 48 jam ke masa depan
      final future = DateTime.now().add(const Duration(hours: 48));
      await orderRepo.checkAndExpireOrders(currentTime: future);

      final currentOrder = await orderRepo.getOrderById(order.idOrder);
      expect(currentOrder?.orderStatus, OrderStatus.diproses);
      expect(currentOrder?.paymentStatus, 'paid', reason: 'Pesanan yang sudah dibayar tidak boleh kedaluwarsa');
    });

    test('Audit 2.2: Pesanan kedaluwarsa tidak dapat diverifikasi atau dibayar', () async {
      final cartItem = CartItemModel(
        idCart: 'cart_sm_02',
        idUser: 'usr_cust_01',
        idProduct: 'prd_audit_01',
        product: testProduct,
        quantity: 1,
        selectedSize: 'One Size',
        selectedColor: 'Pink Nude',
        addedAt: DateTime.now(),
      );

      final order = await orderRepo.createOrder(
        idUser: 'usr_cust_01',
        customerName: 'Pelanggan 1',
        customerPhone: '0812345678',
        cartItems: [cartItem],
        paymentMethod: 'QRIS',
      );

      // Kedaluwarsakan
      final future = DateTime.now().add(const Duration(hours: 30));
      await orderRepo.checkAndExpireOrders(currentTime: future);

      final expiredOrder = await orderRepo.getOrderById(order.idOrder);
      expect(expiredOrder?.orderStatus, OrderStatus.kedaluwarsa);

      // Customer mencoba submit bukti bayar pada order expired -> harus ditolak
      await expectLater(
        orderRepo.submitPaymentVerification(order.idOrder),
        throwsA(isA<Exception>()),
      );

      // Admin mencoba verifikasi order expired -> harus ditolak
      await expectLater(
        orderRepo.verifyPayment(order.idOrder, approve: true, adminId: 'usr_admin_01'),
        throwsA(isA<Exception>()),
      );
    });

    test('Audit 2.3: Pesanan selesai tidak dapat dikembalikan ke status Diproses', () async {
      final allOrders = await orderRepo.getAllOrders();
      final finishedOrder = allOrders.firstWhere((o) => o.orderStatus == OrderStatus.selesai);

      await expectLater(
        orderRepo.updateOrderStatus(finishedOrder.idOrder, OrderStatus.diproses),
        throwsA(isA<Exception>()),
        reason: 'Status terminal selesai tidak boleh diputar balik ke diproses',
      );
    });

    test('Audit 2.4: Customer tidak dapat memvalidasi kode pickup miliknya sendiri', () async {
      final allOrders = await orderRepo.getAllOrders();
      final readyOrder = allOrders.firstWhere((o) => o.orderStatus == OrderStatus.siapDiambil);

      await expectLater(
        orderRepo.validatePickupCode(readyOrder.pickupCode!, actorRole: 'customer'),
        throwsA(isA<Exception>()),
        reason: 'Validasi pickup wajib dilakukan oleh Admin Toko',
      );

      // Validasi oleh Admin Toko harus berhasil
      final validAdmin = await orderRepo.validatePickupCode(readyOrder.pickupCode!, actorRole: 'admin');
      expect(validAdmin?.idOrder, readyOrder.idOrder);
    });

    // =========================================================================
    // 3. AUDIT DATA & HAK AKSES TIGA ROLE (URL TAMPERING & ACCESS CONTROL)
    // =========================================================================
    testWidgets('Audit 3.1: CustomerOrderDetailScreen menolak akses jika ID order milik customer lain',
        (WidgetTester tester) async {
      // Demo order 01 dimiliki oleh 'usr_cust_01'
      // Mock user yang sedang login adalah 'usr_cust_other'
      const intruderUser = UserModel(
        id: 'usr_cust_intruder',
        name: 'Pengguna Lain',
        email: 'intruder@twinslady.test',
        role: 'customer',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserProvider.overrideWith((ref) => intruderUser),
            orderRepositoryProvider.overrideWithValue(orderRepo),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const CustomerOrderDetailScreen(idOrder: 'ord_demo_01'),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      expect(find.text('Akses Ditolak'), findsWidgets);
      expect(find.text('Anda tidak memiliki izin untuk melihat pesanan pengguna lain.'), findsWidgets);
    });

    testWidgets('Audit 3.2: CustomerPickupCodeScreen menolak akses tiket jika milik customer lain',
        (WidgetTester tester) async {
      const intruderUser = UserModel(
        id: 'usr_cust_intruder',
        name: 'Pengguna Lain',
        email: 'intruder@twinslady.test',
        role: 'customer',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserProvider.overrideWith((ref) => intruderUser),
            orderRepositoryProvider.overrideWithValue(orderRepo),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const CustomerPickupCodeScreen(idOrder: 'ord_demo_01'),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      expect(find.text('Akses Ditolak'), findsWidgets);
      expect(find.text('Tiket pengambilan ini bukan milik akun Anda.'), findsWidgets);
    });

    testWidgets('Audit 3.3: PaymentInstructionScreen menolak akses pembayaran jika milik customer lain',
        (WidgetTester tester) async {
      const intruderUser = UserModel(
        id: 'usr_cust_intruder',
        name: 'Pengguna Lain',
        email: 'intruder@twinslady.test',
        role: 'customer',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserProvider.overrideWith((ref) => intruderUser),
            orderRepositoryProvider.overrideWithValue(orderRepo),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const PaymentInstructionScreen(idOrder: 'ord_demo_01'),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      expect(find.text('Akses Ditolak'), findsWidgets);
      expect(find.text('Instruksi pembayaran ini bukan milik akun Anda.'), findsWidgets);
    });
  });
}
