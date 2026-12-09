// ignore_for_file: prefer_initializing_formals
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../models/cart_item_model.dart';
import '../models/notification_model.dart';
import '../models/order_model.dart';
import 'notification_repository.dart';
import 'payment_repository.dart';
import 'product_repository.dart';

abstract class OrderRepository {
  Future<OrderModel> createOrder({
    required String idUser,
    required String customerName,
    required String customerPhone,
    required List<CartItemModel> cartItems,
    required String paymentMethod,
    String? idPaymentMethod,
    int adminFee = 0,
    String notes = '',
  });

  Future<List<OrderModel>> getOrdersByUser(String idUser);
  Future<OrderModel?> getOrderById(String idOrder);
  Future<OrderModel?> getOrderByPickupCode(String pickupCode);
  Future<List<OrderModel>> getAllOrders();
  Future<OrderModel?> updateOrderStatus(String idOrder, OrderStatus status);

  // Tahap 3: Metode Terpusat State Machine & Click & Collect
  Future<OrderModel?> submitPaymentVerification(
    String idOrder, {
    String? proofUrl,
  });

  Future<OrderModel?> verifyPayment(
    String idOrder, {
    required bool approve,
    required String adminId,
  });

  Future<OrderModel?> markOrderReadyForPickup(
    String idOrder, {
    required String adminId,
  });

  Future<OrderModel?> validatePickupCode(
    String pickupCode, {
    String? actorRole,
  });

  Future<OrderModel?> confirmPickupHandover(
    String idOrder, {
    required String adminId,
  });

  Future<OrderModel?> cancelOrder(
    String idOrder, {
    required String userId,
  });

  Future<int> checkAndExpireOrders({DateTime? currentTime});
}

/// Fixture pesanan khusus automated tests.
/// Mode operasional menggunakan [ApiOrderRepository].
@visibleForTesting
class MockOrderRepository implements OrderRepository {
  final ProductRepository? _productRepo;
  final PaymentRepository? _paymentRepo;
  final NotificationRepository? _notificationRepo;

  int _invoiceSeq = 100;
  final List<OrderModel> _orders = [];

  MockOrderRepository({
    ProductRepository? productRepo,
    PaymentRepository? paymentRepo,
    NotificationRepository? notificationRepo,
  })  : _productRepo = productRepo,
        _paymentRepo = paymentRepo,
        _notificationRepo = notificationRepo {
    _initDemoOrders();
  }

  void _initDemoOrders() {
    // 1. Pesanan Siap Diambil (Click & Collect)
    _orders.add(
      OrderModel(
        idOrder: 'ord_demo_01',
        invoiceNumber: 'TWL-20261111-001',
        idUser: 'usr_cust_01',
        customerName: 'Aisyah Demo',
        customerPhone: '08123456789',
        subtotalPrice: 249000,
        adminFee: 750,
        grandTotal: 249750,
        pickupCode: 'TWL-7K4P9Q',
        orderStatus: OrderStatus.siapDiambil,
        paymentMethod: 'QRIS',
        paymentStatus: 'paid',
        storeLocation:
            'Toko VELOURA, Jl. Teuku Umar No. 12, Kedaton, Bandar Lampung',
        notes: 'Mohon dicek jahitan tas sebelum dibungkus ya kak',
        orderDate: DateTime.now().subtract(const Duration(hours: 3)),
        paidAt: DateTime.now().subtract(const Duration(hours: 3)),
        readyAt: DateTime.now().subtract(const Duration(hours: 1)),
        items: const [
          OrderItemModel(
            idOrderItem: 'item_01',
            idOrder: 'ord_demo_01',
            idProduct: 'prd_tas_01',
            productName: 'Claire Shoulder Bag Premium',
            selectedSize: 'One Size',
            selectedColor: 'Hitam',
            priceAtPurchase: 249000,
            quantity: 1,
            categoryName: 'Tas',
            imageUrl:
                'https://images.unsplash.com/photo-1584917865442-de89df76afd3?auto=format&fit=crop&w=600&q=80',
          ),
        ],
      ),
    );

    // 2. Pesanan Sedang Diproses Toko
    _orders.add(
      OrderModel(
        idOrder: 'ord_demo_02',
        invoiceNumber: 'TWL-20261111-002',
        idUser: 'usr_cust_01',
        customerName: 'Aisyah Demo',
        customerPhone: '08123456789',
        subtotalPrice: 319000,
        adminFee: 2500,
        grandTotal: 321500,
        pickupCode: null, // Belum terbit karena masih diproses
        orderStatus: OrderStatus.diproses,
        paymentMethod: 'BCA Virtual Account',
        paymentStatus: 'paid',
        storeLocation:
            'Toko VELOURA, Jl. Teuku Umar No. 12, Kedaton, Bandar Lampung',
        orderDate: DateTime.now().subtract(const Duration(hours: 1)),
        paidAt: DateTime.now().subtract(const Duration(minutes: 50)),
        items: const [
          OrderItemModel(
            idOrderItem: 'item_02',
            idOrder: 'ord_demo_02',
            idProduct: 'prd_spt_01',
            productName: 'Selena Pointed Heels 5cm',
            selectedSize: '38',
            selectedColor: 'Pink Nude',
            priceAtPurchase: 319000,
            quantity: 1,
            categoryName: 'Sepatu',
            imageUrl:
                'https://images.unsplash.com/photo-1543163521-1bf539c55dd2?auto=format&fit=crop&w=600&q=80',
          ),
        ],
      ),
    );

    // 3. Pesanan yang Sudah Selesai Diambil
    _orders.add(
      OrderModel(
        idOrder: 'ord_demo_03',
        invoiceNumber: 'TWL-20261110-089',
        idUser: 'usr_cust_01',
        customerName: 'Aisyah Demo',
        customerPhone: '08123456789',
        subtotalPrice: 159000,
        adminFee: 1000,
        grandTotal: 160000,
        pickupCode: 'TWL-3M8N2X',
        orderStatus: OrderStatus.selesai,
        handledByAdmin: 'usr_admin_01',
        paymentMethod: 'DANA E-Wallet',
        paymentStatus: 'paid',
        storeLocation:
            'Toko VELOURA, Jl. Teuku Umar No. 12, Kedaton, Bandar Lampung',
        orderDate: DateTime.now().subtract(const Duration(days: 2)),
        paidAt: DateTime.now().subtract(const Duration(days: 2)),
        readyAt: DateTime.now().subtract(const Duration(days: 1, hours: 22)),
        pickedUpAt: DateTime.now().subtract(const Duration(days: 1)),
        items: const [
          OrderItemModel(
            idOrderItem: 'item_03',
            idOrder: 'ord_demo_03',
            idProduct: 'prd_sdl_01',
            productName: 'Aurelia Strappy Flat Sandals',
            selectedSize: '37',
            selectedColor: 'Pink Pastel',
            priceAtPurchase: 159000,
            quantity: 1,
            categoryName: 'Sandal',
            imageUrl:
                'https://images.unsplash.com/photo-1603808033192-082d6919d3e1?auto=format&fit=crop&w=600&q=80',
          ),
        ],
      ),
    );
  }

  String _generateInvoiceNumber() {
    _invoiceSeq++;
    final now = DateTime.now();
    final year = now.year.toString();
    final month = now.month.toString().padLeft(2, '0');
    final day = now.day.toString().padLeft(2, '0');
    final seq = _invoiceSeq.toString().padLeft(4, '0');
    return 'TWL-$year$month$day-$seq';
  }

  /// Generator pickup code yang aman (Random.secure), unik, dan tidak berurutan
  String _generateSecurePickupCode() {
    const chars = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ'; // Tanpa karakter membingungkan (0, O, 1, I)
    final rand = Random.secure();
    while (true) {
      final codeBuffer = StringBuffer('TWL-');
      for (int i = 0; i < 6; i++) {
        codeBuffer.write(chars[rand.nextInt(chars.length)]);
      }
      final candidate = codeBuffer.toString();
      // Pastikan tidak pernah dipakai pada order manapun
      final exists = _orders.any((o) => o.pickupCode?.toUpperCase() == candidate);
      if (!exists) {
        return candidate;
      }
    }
  }

  @override
  Future<OrderModel> createOrder({
    required String idUser,
    required String customerName,
    required String customerPhone,
    required List<CartItemModel> cartItems,
    required String paymentMethod,
    String? idPaymentMethod,
    int adminFee = 0,
    String notes = '',
  }) async {
    if (cartItems.isEmpty) {
      throw Exception('Keranjang belanja kosong. Tidak dapat membuat pesanan.');
    }

    final now = DateTime.now();
    final orderId = 'ord_${now.millisecondsSinceEpoch}_${++_invoiceSeq}';
    final invoiceNumber = _generateInvoiceNumber();

    final reservedItems = <String, int>{};
    bool orderInserted = false;

    try {
      // 1. Validasi & Reservasi Stok Melalui ProductRepository
      if (_productRepo != null) {
        for (final item in cartItems) {
          final available = _productRepo.getAvailableStock(item.idProduct);
          if (available < item.quantity) {
            throw Exception(
              'Stok produk "${item.product.productName}" tidak mencukupi (Tersisa: $available pcs).',
            );
          }
          final ok = _productRepo.reserveStock(item.idProduct, item.quantity);
          if (!ok) {
            throw Exception('Gagal mereservasi stok untuk ${item.product.productName}.');
          }
          reservedItems[item.idProduct] =
              (reservedItems[item.idProduct] ?? 0) + item.quantity;
        }
      }

      // 2. Buat snapshot order_items
      final orderItems = cartItems.map((cartItem) {
        return OrderItemModel.fromCartItem(
          idOrderItem: 'item_${now.millisecondsSinceEpoch}_${cartItem.idProduct}',
          idOrder: orderId,
          cartItem: cartItem,
        );
      }).toList();

      // 3. Hitung subtotal dan grand total
      final subtotalPrice =
          orderItems.fold<int>(0, (sum, item) => sum + item.subtotal);
      final grandTotal = subtotalPrice + adminFee;

      // 4. Buat OrderModel dengan status AWAL Menunggu Pembayaran
      // PERHATIKAN: Pickup code BELUM diterbitkan (null) sampai barang siap!
      final newOrder = OrderModel(
        idOrder: orderId,
        invoiceNumber: invoiceNumber,
        idUser: idUser,
        customerName: customerName,
        customerPhone: customerPhone,
        subtotalPrice: subtotalPrice,
        adminFee: adminFee,
        grandTotal: grandTotal,
        pickupCode: null,
        orderStatus: OrderStatus.menungguPembayaran,
        paymentMethod: paymentMethod,
        paymentStatus: 'unpaid',
        notes: notes,
        orderDate: now,
        items: orderItems,
      );

      _orders.insert(0, newOrder);
      orderInserted = true;

      // 5. Catat entitas payment jika repository tersedia
      if (_paymentRepo != null) {
        await _paymentRepo.createPayment(
          idOrder: orderId,
          idPaymentMethod: idPaymentMethod ?? 'pm_qris',
          amountToPay: grandTotal,
        );
      }

      // 6. Kirim notifikasi transaksi baru (non-blocking)
      if (_notificationRepo != null) {
        try {
          await _notificationRepo.createNotification(
            NotificationModel(
              idNotification: '',
              idUser: idUser,
              title: 'Pesanan Dibuat ($invoiceNumber) 🧾',
              message:
                  'Pesanan Click & Collect berhasil dibuat. Total $grandTotal. Segera lakukan pembayaran sebelum batas waktu.',
              createdAt: now,
              relatedOrderId: orderId,
              type: 'order_created',
            ),
          );

          await _notificationRepo.createNotification(
            NotificationModel(
              idNotification: '',
              idUser: 'usr_admin_01',
              title: 'Pesanan Baru Masuk ($invoiceNumber) 📦',
              message:
                  'Pelanggan $customerName memesan ${orderItems.length} item. Menunggu verifikasi pembayaran.',
              createdAt: now,
              relatedOrderId: orderId,
              type: 'order_created',
            ),
          );
        } catch (_) {
          // Failure to create notification does not roll back transaction
        }
      }

      return newOrder;
    } catch (e) {
      // Rollback jika terjadi kegagalan parsial
      if (orderInserted) {
        _orders.removeWhere((o) => o.idOrder == orderId);
      }
      if (_productRepo != null) {
        for (final entry in reservedItems.entries) {
          _productRepo.releaseReservedStock(entry.key, entry.value);
        }
      }
      rethrow;
    }
  }

  @override
  Future<OrderModel?> submitPaymentVerification(
    String idOrder, {
    String? proofUrl,
  }) async {
    final index = _orders.indexWhere((o) => o.idOrder == idOrder);
    if (index == -1) return null;

    final existing = _orders[index];
    if (existing.orderStatus != OrderStatus.menungguPembayaran) {
      throw Exception(
        'Hanya pesanan yang Menunggu Pembayaran yang dapat diverifikasi.',
      );
    }

    final updated = existing.copyWith(
      paymentStatus: 'pending_verification',
    );
    _orders[index] = updated;

    // Perbarui di payment repository
    if (_paymentRepo != null) {
      final payment = await _paymentRepo.getPaymentByOrderId(idOrder);
      if (payment != null) {
        await _paymentRepo.updatePaymentStatus(
          payment.idPayment,
          'pending_verification',
          proofImageUrl: proofUrl ?? 'https://demo-proof.test/receipt.jpg',
        );
      }
    }

    // Notifikasi
    if (_notificationRepo != null) {
      final now = DateTime.now();
      await _notificationRepo.createNotification(
        NotificationModel(
          idNotification: '',
          idUser: existing.idUser,
          title: 'Verifikasi Pembayaran Diajukan ⏳',
          message:
              'Bukti pembayaran invoice ${existing.invoiceNumber} sedang diverifikasi oleh admin toko.',
          createdAt: now,
          relatedOrderId: idOrder,
          type: 'payment_pending',
        ),
      );

      await _notificationRepo.createNotification(
        NotificationModel(
          idNotification: '',
          idUser: 'usr_admin_01',
          title: 'Verifikasi Pembayaran Masuk 💳',
          message:
              'Pelanggan ${existing.customerName} mengajukan verifikasi pembayaran invoice ${existing.invoiceNumber}.',
          createdAt: now,
          relatedOrderId: idOrder,
          type: 'payment_pending',
        ),
      );
    }

    return updated;
  }

  @override
  Future<OrderModel?> verifyPayment(
    String idOrder, {
    required bool approve,
    required String adminId,
  }) async {
    final index = _orders.indexWhere((o) => o.idOrder == idOrder);
    if (index == -1) return null;

    final existing = _orders[index];
    if (existing.orderStatus != OrderStatus.menungguPembayaran) {
      throw Exception(
        'Hanya pesanan dalam status Menunggu Pembayaran yang dapat diverifikasi pembayarannya.',
      );
    }
    if (existing.paymentStatus == 'paid') {
      throw Exception('Pembayaran pesanan ini sudah diverifikasi sebelumnya.');
    }

    final now = DateTime.now();

    if (approve) {
      // 1. Konfirmasi stok dari reservasi menjadi stok terjual
      if (_productRepo != null) {
        for (final item in existing.items) {
          _productRepo.confirmSoldStock(item.idProduct, item.quantity);
        }
      }

      // 2. Ubah status pesanan menjadi Diproses
      final updated = existing.copyWith(
        orderStatus: OrderStatus.diproses,
        paymentStatus: 'paid',
        paidAt: now,
        handledByAdmin: adminId,
      );
      _orders[index] = updated;

      // Update payment repo
      if (_paymentRepo != null) {
        final payment = await _paymentRepo.getPaymentByOrderId(idOrder);
        if (payment != null) {
          await _paymentRepo.updatePaymentStatus(
            payment.idPayment,
            'paid',
            paidAt: now,
          );
        }
      }

      // Notifikasi 3 Role
      if (_notificationRepo != null) {
        // Customer
        await _notificationRepo.createNotification(
          NotificationModel(
            idNotification: '',
            idUser: existing.idUser,
            title: 'Pembayaran Dikonfirmasi! ✅',
            message:
                'Pembayaran invoice ${existing.invoiceNumber} telah diverifikasi. Pesanan Anda kini sedang disiapkan toko.',
            createdAt: now,
            relatedOrderId: idOrder,
            type: 'payment_verified',
          ),
        );

        // Admin
        await _notificationRepo.createNotification(
          NotificationModel(
            idNotification: '',
            idUser: adminId,
            title: 'Pembayaran Berhasil Dikonfirmasi 👍',
            message:
                'Invoice ${existing.invoiceNumber} berhasil diverifikasi. Silakan siapkan barang pesanan.',
            createdAt: now,
            relatedOrderId: idOrder,
            type: 'payment_verified',
          ),
        );

        // Super Admin
        await _notificationRepo.createNotification(
          NotificationModel(
            idNotification: '',
            idUser: 'usr_sa_01',
            title: 'Transaksi Sukses (${existing.invoiceNumber}) 💰',
            message:
                'Penerimaan ${existing.formattedTotalAmount} dari ${existing.customerName} telah terkonfirmasi.',
            createdAt: now,
            relatedOrderId: idOrder,
            type: 'payment_verified',
          ),
        );
      }

      return updated;
    } else {
      // Ditolak
      final updated = existing.copyWith(
        paymentStatus: 'rejected',
      );
      _orders[index] = updated;

      if (_paymentRepo != null) {
        final payment = await _paymentRepo.getPaymentByOrderId(idOrder);
        if (payment != null) {
          await _paymentRepo.updatePaymentStatus(
            payment.idPayment,
            'rejected',
          );
        }
      }

      if (_notificationRepo != null) {
        await _notificationRepo.createNotification(
          NotificationModel(
            idNotification: '',
            idUser: existing.idUser,
            title: 'Verifikasi Pembayaran Ditolak ❌',
            message:
                'Pembayaran invoice ${existing.invoiceNumber} belum sesuai. Silakan hubungi kasir atau periksa kembali bukti Anda.',
            createdAt: now,
            relatedOrderId: idOrder,
            type: 'payment_rejected',
          ),
        );
      }

      return updated;
    }
  }

  @override
  Future<OrderModel?> markOrderReadyForPickup(
    String idOrder, {
    required String adminId,
  }) async {
    final index = _orders.indexWhere((o) => o.idOrder == idOrder);
    if (index == -1) return null;

    final existing = _orders[index];
    if (existing.orderStatus != OrderStatus.diproses) {
      throw Exception(
        'Hanya pesanan yang sedang Diproses yang dapat ditandai Siap Diambil.',
      );
    }

    final now = DateTime.now();
    // Terbitkan pickup code UNIK sekarang!
    final pickupCode = _generateSecurePickupCode();

    final updated = existing.copyWith(
      orderStatus: OrderStatus.siapDiambil,
      pickupCode: pickupCode,
      readyAt: now,
      handledByAdmin: adminId,
    );
    _orders[index] = updated;

    // Notifikasi ke Customer & Admin
    if (_notificationRepo != null) {
      await _notificationRepo.createNotification(
        NotificationModel(
          idNotification: '',
          idUser: existing.idUser,
          title: 'Pesanan Siap Diambil di Toko! 🛍️',
          message:
              'Pesanan ${existing.invoiceNumber} sudah siap. Tunjukkan kode pickup $pickupCode kepada kasir VELOURA.',
          createdAt: now,
          relatedOrderId: idOrder,
          type: 'order_ready',
        ),
      );

      await _notificationRepo.createNotification(
        NotificationModel(
          idNotification: '',
          idUser: adminId,
          title: 'Pesanan Siap Diambil ($pickupCode) 🏬',
          message:
              'Barang pesanan ${existing.invoiceNumber} telah diletakkan di etalase pickup.',
          createdAt: now,
          relatedOrderId: idOrder,
          type: 'order_ready',
        ),
      );
    }

    return updated;
  }

  @override
  Future<OrderModel?> validatePickupCode(
    String pickupCode, {
    String? actorRole,
  }) async {
    if (actorRole == 'customer') {
      throw Exception('Pelanggan tidak memiliki akses untuk memvalidasi kode pickup.');
    }
    final clean = pickupCode.trim().toUpperCase();
    if (clean.isEmpty) return null;

    try {
      final order = _orders.firstWhere(
        (o) => (o.pickupCode ?? '').toUpperCase() == clean,
      );

      if (order.orderStatus != OrderStatus.siapDiambil) {
        // Kode cocok tapi status bukan Siap Diambil (misal sudah Selesai atau belum siap)
        return null;
      }
      return order;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<OrderModel?> confirmPickupHandover(
    String idOrder, {
    required String adminId,
  }) async {
    final index = _orders.indexWhere((o) => o.idOrder == idOrder);
    if (index == -1) return null;

    final existing = _orders[index];
    if (existing.orderStatus != OrderStatus.siapDiambil) {
      throw Exception(
        'Hanya pesanan yang Siap Diambil yang dapat diserahkan ke pelanggan.',
      );
    }

    final now = DateTime.now();
    final updated = existing.copyWith(
      orderStatus: OrderStatus.selesai,
      pickedUpAt: now,
      handledByAdmin: adminId,
    );
    _orders[index] = updated;

    // Notifikasi 3 Role
    if (_notificationRepo != null) {
      // Customer
      await _notificationRepo.createNotification(
        NotificationModel(
          idNotification: '',
          idUser: existing.idUser,
          title: 'Pesanan Telah Selesai Diambil 🎉',
          message:
              'Terima kasih telah berbelanja di VELOURA! Semoga Anda puas dengan produk kami.',
          createdAt: now,
          relatedOrderId: idOrder,
          type: 'order_completed',
        ),
      );

      // Admin
      await _notificationRepo.createNotification(
        NotificationModel(
          idNotification: '',
          idUser: adminId,
          title: 'Penyerahan Barang Selesai 🤝',
          message:
              'Pesanan ${existing.invoiceNumber} berhasil diserahkan kepada ${existing.customerName}.',
          createdAt: now,
          relatedOrderId: idOrder,
          type: 'order_completed',
        ),
      );

      // Super Admin
      await _notificationRepo.createNotification(
        NotificationModel(
          idNotification: '',
          idUser: 'usr_sa_01',
          title: 'Pesanan Selesai Diserahkan (${existing.invoiceNumber}) 🎯',
          message:
              'Transaksi ${existing.invoiceNumber} telah selesai diambil oleh pelanggan.',
          createdAt: now,
          relatedOrderId: idOrder,
          type: 'order_completed',
        ),
      );
    }

    return updated;
  }

  @override
  Future<OrderModel?> cancelOrder(
    String idOrder, {
    required String userId,
  }) async {
    final index = _orders.indexWhere((o) => o.idOrder == idOrder);
    if (index == -1) return null;

    final existing = _orders[index];
    if (existing.orderStatus != OrderStatus.menungguPembayaran) {
      throw Exception(
        'Pesanan yang sudah dibayar atau diproses tidak dapat dibatalkan secara otomatis.',
      );
    }

    // Lepas reservasi stok tepat satu kali
    if (_productRepo != null) {
      for (final item in existing.items) {
        _productRepo.releaseReservedStock(item.idProduct, item.quantity);
      }
    }

    final updated = existing.copyWith(
      orderStatus: OrderStatus.dibatalkan,
      paymentStatus: 'rejected',
    );
    _orders[index] = updated;

    if (_paymentRepo != null) {
      final payment = await _paymentRepo.getPaymentByOrderId(idOrder);
      if (payment != null) {
        await _paymentRepo.updatePaymentStatus(payment.idPayment, 'rejected');
      }
    }

    if (_notificationRepo != null) {
      final now = DateTime.now();
      await _notificationRepo.createNotification(
        NotificationModel(
          idNotification: '',
          idUser: existing.idUser,
          title: 'Pesanan Dibatalkan 🚫',
          message:
              'Pesanan invoice ${existing.invoiceNumber} telah dibatalkan.',
          createdAt: now,
          relatedOrderId: idOrder,
          type: 'order_cancelled',
        ),
      );
    }

    return updated;
  }

  @override
  Future<int> checkAndExpireOrders({DateTime? currentTime}) async {
    final now = currentTime ?? DateTime.now();
    int count = 0;

    for (int i = 0; i < _orders.length; i++) {
      final order = _orders[i];
      if (order.orderStatus == OrderStatus.menungguPembayaran) {
        // Ambil payment untuk memeriksa expiredAt
        bool expired = false;
        if (_paymentRepo != null) {
          final payment = await _paymentRepo.getPaymentByOrderId(order.idOrder);
          if (payment != null && now.isAfter(payment.expiredAt)) {
            expired = true;
            await _paymentRepo.updatePaymentStatus(payment.idPayment, 'expired');
          }
        } else {
          // Fallback batas 24 jam dari orderDate
          if (now.difference(order.orderDate).inHours >= 24) {
            expired = true;
          }
        }

        if (expired) {
          // Lepas reservasi stok
          if (_productRepo != null) {
            for (final item in order.items) {
              _productRepo.releaseReservedStock(item.idProduct, item.quantity);
            }
          }

          _orders[i] = order.copyWith(
            orderStatus: OrderStatus.kedaluwarsa,
            paymentStatus: 'expired',
          );
          count++;

          if (_notificationRepo != null) {
            await _notificationRepo.createNotification(
              NotificationModel(
                idNotification: '',
                idUser: order.idUser,
                title: 'Pesanan Kedaluwarsa ⌛',
                message:
                    'Waktu pembayaran invoice ${order.invoiceNumber} telah habis. Pesanan otomatis kedaluwarsa.',
                createdAt: now,
                relatedOrderId: order.idOrder,
                type: 'order_expired',
              ),
            );
          }
        }
      }
    }

    return count;
  }

  @override
  Future<List<OrderModel>> getOrdersByUser(String idUser) async {
    return List<OrderModel>.from(
      _orders.where((o) => o.idUser == idUser || idUser == 'guest_user'),
    );
  }

  @override
  Future<OrderModel?> getOrderById(String idOrder) async {
    try {
      return _orders.firstWhere((o) => o.idOrder == idOrder);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<OrderModel?> getOrderByPickupCode(String pickupCode) async {
    final cleanCode = pickupCode.trim().toUpperCase();
    try {
      return _orders.firstWhere(
        (o) => (o.pickupCode ?? '').toUpperCase() == cleanCode,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<OrderModel>> getAllOrders() async {
    return List<OrderModel>.from(_orders);
  }

  @override
  Future<OrderModel?> updateOrderStatus(
    String idOrder,
    OrderStatus status,
  ) async {
    final index = _orders.indexWhere((o) => o.idOrder == idOrder);
    if (index == -1) return null;

    final existing = _orders[index];
    if (existing.orderStatus == OrderStatus.selesai ||
        existing.orderStatus == OrderStatus.dibatalkan ||
        existing.orderStatus == OrderStatus.kedaluwarsa) {
      throw Exception(
        'Pesanan dalam status akhir (${existing.orderStatus.label}) tidak dapat diubah lagi.',
      );
    }

    final now = DateTime.now();

    DateTime? readyAt = existing.readyAt;
    DateTime? completedAt = existing.pickedUpAt;
    String? pickupCode = existing.pickupCode;

    if (status == OrderStatus.siapDiambil) {
      readyAt ??= now;
      pickupCode ??= _generateSecurePickupCode();
    } else if (status == OrderStatus.selesai) {
      completedAt ??= now;
    }

    final updated = existing.copyWith(
      orderStatus: status,
      readyAt: readyAt,
      pickedUpAt: completedAt,
      pickupCode: pickupCode,
    );

    _orders[index] = updated;
    return updated;
  }
}
