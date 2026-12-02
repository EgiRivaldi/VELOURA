import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twinslady_kedaton/core/theme/app_theme.dart';
import 'package:twinslady_kedaton/data/models/cart_item_model.dart';
import 'package:twinslady_kedaton/data/models/order_model.dart';
import 'package:twinslady_kedaton/data/models/product_model.dart';
import 'package:twinslady_kedaton/data/repositories/cart_repository.dart';
import 'package:twinslady_kedaton/data/repositories/notification_repository.dart';
import 'package:twinslady_kedaton/data/repositories/order_repository.dart';
import 'package:twinslady_kedaton/data/repositories/payment_repository.dart';
import 'package:twinslady_kedaton/data/repositories/product_repository.dart';
import 'package:twinslady_kedaton/features/customer/checkout_screen.dart';
import 'package:twinslady_kedaton/features/customer/customer_order_detail_screen.dart';
import 'package:twinslady_kedaton/features/customer/customer_pickup_code_screen.dart';
import 'package:twinslady_kedaton/features/customer/providers/cart_provider.dart';
import 'package:twinslady_kedaton/features/customer/providers/order_provider.dart';
import 'package:twinslady_kedaton/features/customer/providers/payment_provider.dart';
import 'package:twinslady_kedaton/features/notifications/providers/notification_provider.dart';

class _TestCartNotifier extends CartNotifier {
  final CartState _testState;
  _TestCartNotifier(this._testState)
      : super(MockCartRepository(), 'usr_cust_01') {
    state = _testState;
  }

  @override
  Future<void> loadCart() async {
    state = _testState;
  }
}

void main() {
  group('TAHAP 3 — CHECKOUT, ORDER, PAYMENT & PICKUP TESTS', () {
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

      testProduct = ProductModel(
        idProduct: 'prd_tas_01',
        idCategory: 'cat_tas',
        productName: 'Claire Shoulder Bag Premium',
        price: 245000,
        stock: 12,
        sizes: 'One Size',
        colors: 'Hitam, Pink Salem',
        description: 'Tas selempang elegan',
        imageUrl: '',
        isAvailable: true,
        updatedAt: DateTime.now(),
      );
    });

    test('1. Product Stock Reservation logic correctly calculates available and reserved stock', () {
      final initialAvailable = productRepo.getAvailableStock('prd_tas_01');
      expect(initialAvailable, 12);
      expect(productRepo.getReservedStock('prd_tas_01'), 0);

      // Reserve 3 items
      final reservedOk = productRepo.reserveStock('prd_tas_01', 3);
      expect(reservedOk, isTrue);
      expect(productRepo.getAvailableStock('prd_tas_01'), 9);
      expect(productRepo.getReservedStock('prd_tas_01'), 3);

      // Over-reservation should fail
      final overReserve = productRepo.reserveStock('prd_tas_01', 10);
      expect(overReserve, isFalse);
      expect(productRepo.getAvailableStock('prd_tas_01'), 9);

      // Release 1 item back to stock
      productRepo.releaseReservedStock('prd_tas_01', 1);
      expect(productRepo.getAvailableStock('prd_tas_01'), 10);
      expect(productRepo.getReservedStock('prd_tas_01'), 2);

      // Confirm sold 2 items
      productRepo.confirmSoldStock('prd_tas_01', 2);
      expect(productRepo.getReservedStock('prd_tas_01'), 0);
      expect(productRepo.getAvailableStock('prd_tas_01'), 10);
    });

    test('2. Checkout validation rejects empty cart and creates valid order with reserved stock', () async {
      // Empty cart should throw Exception
      expect(
        () => orderRepo.createOrder(
          idUser: 'usr_cust_01',
          customerName: 'Siti Rahma',
          customerPhone: '081234567890',
          cartItems: [],
          paymentMethod: 'QRIS',
        ),
        throwsA(isA<Exception>()),
      );

      final cartItem = CartItemModel(
        idCart: 'cart_test_01',
        idUser: 'usr_cust_01',
        idProduct: 'prd_tas_01',
        product: testProduct,
        quantity: 2,
        selectedSize: 'One Size',
        selectedColor: 'Hitam',
        addedAt: DateTime.now(),
      );

      final initialStock = productRepo.getAvailableStock('prd_tas_01');
      final newOrder = await orderRepo.createOrder(
        idUser: 'usr_cust_01',
        customerName: 'Siti Rahma',
        customerPhone: '081234567890',
        cartItems: [cartItem],
        paymentMethod: 'QRIS - ShopeePay / GoPay',
        idPaymentMethod: 'pm_qris',
        adminFee: 1000,
        notes: 'Mohon dibungkus rapi',
      );

      expect(newOrder.orderStatus, OrderStatus.menungguPembayaran);
      expect(newOrder.pickupCode, isNull, reason: 'Kode pickup tidak boleh diterbitkan saat menunggu bayar');
      expect(newOrder.subtotalPrice, 245000 * 2);
      expect(newOrder.adminFee, 1000);
      expect(newOrder.grandTotal, (245000 * 2) + 1000);
      expect(newOrder.customerName, 'Siti Rahma');
      expect(newOrder.notes, 'Mohon dibungkus rapi');

      // Stock should now be reserved
      expect(productRepo.getAvailableStock('prd_tas_01'), initialStock - 2);

      // Payment record should be created
      final payment = await paymentRepo.getPaymentByOrderId(newOrder.idOrder);
      expect(payment, isNotNull);
      expect(payment?.paymentStatus, 'unpaid');
      expect(payment?.amountToPay, newOrder.grandTotal);
    });

    test('3. Payment simulation flow: submit verification -> admin verify -> status diproses & sold stock confirmed', () async {
      final cartItem = CartItemModel(
        idCart: 'cart_test_02',
        idUser: 'usr_cust_01',
        idProduct: 'prd_tas_01',
        product: testProduct,
        quantity: 1,
        selectedSize: 'One Size',
        selectedColor: 'Hitam',
        addedAt: DateTime.now(),
      );

      final order = await orderRepo.createOrder(
        idUser: 'usr_cust_01',
        customerName: 'Siti Rahma',
        customerPhone: '081234567890',
        cartItems: [cartItem],
        paymentMethod: 'QRIS',
        idPaymentMethod: 'pm_qris',
        adminFee: 750,
      );

      // Step 1: Customer submits proof
      final updatedAfterSubmit = await orderRepo.submitPaymentVerification(order.idOrder);
      expect(updatedAfterSubmit?.paymentStatus, 'pending_verification');

      // Step 2: Admin verifies payment
      final processedOrder = await orderRepo.verifyPayment(
        order.idOrder,
        approve: true,
        adminId: 'usr_admin_01',
      );

      expect(processedOrder?.orderStatus, OrderStatus.diproses);
      expect(processedOrder?.paymentStatus, 'paid');
      expect(processedOrder?.pickupCode, isNull, reason: 'Barang masih diproses kasir, belum siap diambil');

      final payment = await paymentRepo.getPaymentByOrderId(order.idOrder);
      expect(payment?.paymentStatus, 'paid');
    });

    test('4. Ready for pickup publishes unique, secure non-sequential pickup code', () async {
      final cartItem = CartItemModel(
        idCart: 'cart_test_03',
        idUser: 'usr_cust_01',
        idProduct: 'prd_tas_01',
        product: testProduct,
        quantity: 1,
        selectedSize: 'One Size',
        selectedColor: 'Pink Salem',
        addedAt: DateTime.now(),
      );

      final order = await orderRepo.createOrder(
        idUser: 'usr_cust_01',
        customerName: 'Dewi Sartika',
        customerPhone: '081987654321',
        cartItems: [cartItem],
        paymentMethod: 'QRIS',
        idPaymentMethod: 'pm_qris',
      );

      // Verify payment first
      await orderRepo.submitPaymentVerification(order.idOrder);
      await orderRepo.verifyPayment(order.idOrder, approve: true, adminId: 'usr_admin_01');

      // Admin marks ready for pickup
      final readyOrder = await orderRepo.markOrderReadyForPickup(
        order.idOrder,
        adminId: 'usr_admin_01',
      );

      expect(readyOrder?.orderStatus, OrderStatus.siapDiambil);
      expect(readyOrder?.pickupCode, isNotNull);
      expect(readyOrder?.pickupCode!.startsWith('TWL-'), isTrue);
      expect(readyOrder?.pickupCode!.length, 10, reason: 'TWL- prefix (4) + 6 alfanumerik = 10 karakter');

      // Pickup code should not contain ambiguous characters 0, O, 1, I
      final codeBody = readyOrder!.pickupCode!.substring(4);
      expect(codeBody.contains('0'), isFalse);
      expect(codeBody.contains('O'), isFalse);
      expect(codeBody.contains('1'), isFalse);
      expect(codeBody.contains('I'), isFalse);
    });

    test('5. Admin Pickup Validation & Handover Confirmation finishes order and prevents duplicate claim', () async {
      // Find the demo order already in siapDiambil state
      final allOrders = await orderRepo.getAllOrders();
      final target = allOrders.firstWhere((o) => o.orderStatus == OrderStatus.siapDiambil);
      expect(target.pickupCode, isNotNull);

      // Admin validates correct pickup code
      final validatedOrder = await orderRepo.validatePickupCode(target.pickupCode!);
      expect(validatedOrder?.idOrder, target.idOrder);

      // Admin tries invalid pickup code -> returns null
      final invalidOrder = await orderRepo.validatePickupCode('TWL-INVALID99');
      expect(invalidOrder, isNull);

      // Admin confirms handover
      final finishedOrder = await orderRepo.confirmPickupHandover(
        target.idOrder,
        adminId: 'usr_admin_01',
      );

      expect(finishedOrder?.orderStatus, OrderStatus.selesai);
      expect(finishedOrder?.completedAt, isNotNull);

      // Second handover attempt on already finished order must fail
      expect(
        orderRepo.confirmPickupHandover(
          target.idOrder,
          adminId: 'usr_admin_01',
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('6. Order Cancellation releases reserved stock back to available inventory', () async {
      final initialStock = productRepo.getAvailableStock('prd_tas_01');
      final cartItem = CartItemModel(
        idCart: 'cart_test_cancel',
        idUser: 'usr_cust_01',
        idProduct: 'prd_tas_01',
        product: testProduct,
        quantity: 3,
        selectedSize: 'One Size',
        selectedColor: 'Hitam',
        addedAt: DateTime.now(),
      );

      final order = await orderRepo.createOrder(
        idUser: 'usr_cust_01',
        customerName: 'Siti Rahma',
        customerPhone: '081234567890',
        cartItems: [cartItem],
        paymentMethod: 'QRIS',
      );

      expect(productRepo.getAvailableStock('prd_tas_01'), initialStock - 3);

      // Customer cancels before payment
      final cancelledOrder = await orderRepo.cancelOrder(
        order.idOrder,
        userId: 'usr_cust_01',
      );

      expect(cancelledOrder?.orderStatus, OrderStatus.dibatalkan);
      // Stock must be restored
      expect(productRepo.getAvailableStock('prd_tas_01'), initialStock);
    });

    test('7. Simulated 24-hour expiration cancels order and releases reserved stock', () async {
      final initialStock = productRepo.getAvailableStock('prd_tas_01');
      final cartItem = CartItemModel(
        idCart: 'cart_test_expire',
        idUser: 'usr_cust_01',
        idProduct: 'prd_tas_01',
        product: testProduct,
        quantity: 2,
        selectedSize: 'One Size',
        selectedColor: 'Hitam',
        addedAt: DateTime.now(),
      );

      final order = await orderRepo.createOrder(
        idUser: 'usr_cust_01',
        customerName: 'Siti Rahma',
        customerPhone: '081234567890',
        cartItems: [cartItem],
        paymentMethod: 'BCA Virtual Account',
      );

      expect(productRepo.getAvailableStock('prd_tas_01'), initialStock - 2);

      // Check with current time (not expired yet)
      final expiredCount0 = await orderRepo.checkAndExpireOrders(
        currentTime: DateTime.now(),
      );
      expect(expiredCount0, 0);

      // Fast forward 25 hours into the future
      final futureTime = DateTime.now().add(const Duration(hours: 25));
      final expiredCount = await orderRepo.checkAndExpireOrders(
        currentTime: futureTime,
      );
      expect(expiredCount, greaterThanOrEqualTo(1));

      final expiredOrder = await orderRepo.getOrderById(order.idOrder);
      expect(expiredOrder?.orderStatus, OrderStatus.kedaluwarsa);
      expect(expiredOrder?.paymentStatus, 'expired');
      // Stock must be restored
      expect(productRepo.getAvailableStock('prd_tas_01'), initialStock);
    });

    test('8. Multi-role dynamic notifications and unread badges are isolated per user', () async {
      // Clear repo notifications first to get clean counts
      final custNotifsBefore = await notifRepo.getNotificationsByUser('usr_cust_01');
      final adminNotifsBefore = await notifRepo.getNotificationsByUser('usr_admin_01');

      final cartItem = CartItemModel(
        idCart: 'cart_test_notif',
        idUser: 'usr_cust_01',
        idProduct: 'prd_tas_01',
        product: testProduct,
        quantity: 1,
        selectedSize: 'One Size',
        selectedColor: 'Hitam',
        addedAt: DateTime.now(),
      );

      // Create order triggers customer and admin notifications
      final order = await orderRepo.createOrder(
        idUser: 'usr_cust_01',
        customerName: 'Siti Rahma',
        customerPhone: '081234567890',
        cartItems: [cartItem],
        paymentMethod: 'QRIS',
      );

      final custNotifsAfter = await notifRepo.getNotificationsByUser('usr_cust_01');
      expect(custNotifsAfter.length, custNotifsBefore.length + 1);
      expect(custNotifsAfter.first.relatedOrderId, order.idOrder);

      final adminNotifsAfter = await notifRepo.getNotificationsByUser('usr_admin_01');
      expect(adminNotifsAfter.length, adminNotifsBefore.length + 1);

      // Mark single notification as read
      final notifId = custNotifsAfter.first.idNotification;
      await notifRepo.markAsRead(notifId, 'usr_cust_01');
      final unreadAdmin = await notifRepo.getUnreadCount('usr_admin_01');

      // Admin unread count is untouched by customer marking as read
      expect(unreadAdmin, greaterThanOrEqualTo(1));

      // Mark all read for admin
      await notifRepo.markAllAsRead('usr_admin_01');
      expect(await notifRepo.getUnreadCount('usr_admin_01'), 0);
    });

    testWidgets('9. CheckoutScreen renders cleanly without RenderFlex overflow across 320dp, 360dp, 430dp',
        (WidgetTester tester) async {
      final sampleCartItem = CartItemModel(
        idCart: 'cart_test_01',
        idUser: 'usr_cust_01',
        idProduct: 'prd_tas_01',
        product: testProduct,
        quantity: 1,
        selectedSize: 'One Size',
        selectedColor: 'Hitam',
        addedAt: DateTime.now(),
      );
      final sampleCartState = CartState(items: [sampleCartItem]);

      final testSizes = [
        const Size(320 * 2, 600 * 2), // Extra Small (320dp)
        const Size(360 * 2, 780 * 2), // Standard Small (360dp)
        const Size(430 * 2, 932 * 2), // Large Display (430dp)
      ];

      for (final size in testSizes) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 2.0;

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              cartProvider.overrideWith((ref) => _TestCartNotifier(sampleCartState)),
              orderRepositoryProvider.overrideWithValue(orderRepo),
              paymentRepositoryProvider.overrideWithValue(paymentRepo),
              notificationRepositoryProvider.overrideWithValue(notifRepo),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const CheckoutScreen(),
            ),
          ),
        );

        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpAndSettle();

        // Verify key Click & Collect UI components
        expect(find.text('Toko VELOURA'), findsWidgets);
        expect(find.text('Lokasi Pengambilan Barang'), findsWidgets);
        expect(find.text('Metode Pembayaran Online'), findsWidgets);
        expect(find.text('Rincian Pembayaran'), findsWidgets);
      }

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    testWidgets('10. CustomerPickupCodeScreen displays secure pickup ticket and instructions',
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

      // Verify ticket elements
      expect(find.text('Tiket Pengambilan Barang'), findsWidgets);
      expect(find.text('TWL-7K4P9Q'), findsWidgets);
      expect(find.text('KODE PENGAMBILAN ANDA'), findsWidgets);
      expect(find.textContaining('VELOURA'), findsWidgets);
    });

    testWidgets('11. CustomerOrderDetailScreen displays status tracker and item list cleanly',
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

      expect(find.text('Detail Pesanan'), findsWidgets);
      expect(find.text('TWL-20261111-001'), findsWidgets);
      expect(find.text('Status Pesanan'), findsWidgets);
      expect(find.text('Lokasi Toko Fisik'), findsWidgets);
      expect(find.text('Daftar Produk'), findsWidgets);
    });
  });
}
