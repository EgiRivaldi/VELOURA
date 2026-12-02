import '../models/notification_model.dart';

abstract class NotificationRepository {
  Future<List<NotificationModel>> getNotificationsByUser(String idUser);
  Future<int> getUnreadCount(String idUser);
  Future<void> markAsRead(String idNotification, String idUser);
  Future<void> markAllAsRead(String idUser);
  Future<NotificationModel> createNotification(NotificationModel notification);
}

class MockNotificationRepository implements NotificationRepository {
  final List<NotificationModel> _notifications = [
    // Initial welcome notification for customer
    NotificationModel(
      idNotification: 'notif_cust_welcome',
      idUser: 'usr_cust_01',
      title: 'Selamat Datang di VELOURA! 🌸',
      message:
          'Nikmati kemudahan belanja Click & Collect fesyen wanita. Pesan online, bayar, dan ambil di toko kami.',
      isRead: false,
      createdAt: DateTime.now().subtract(const Duration(hours: 4)),
      type: 'promo',
    ),
    // Initial notification for admin
    NotificationModel(
      idNotification: 'notif_adm_welcome',
      idUser: 'usr_admin_01',
      title: 'Selamat Bertugas di Toko VELOURA 🏬',
      message:
          'Pantau verifikasi pembayaran dan siapkan pesanan Click & Collect pelanggan tepat waktu.',
      isRead: false,
      createdAt: DateTime.now().subtract(const Duration(hours: 6)),
      type: 'system',
    ),
    // Initial notification for super admin
    NotificationModel(
      idNotification: 'notif_sa_welcome',
      idUser: 'usr_sa_01',
      title: 'Monitoring Toko Aktif 📊',
      message:
          'Dashboard pemantauan transaksi VELOURA siap memantau performa penjualan.',
      isRead: false,
      createdAt: DateTime.now().subtract(const Duration(hours: 8)),
      type: 'system',
    ),
  ];

  int _counter = 0;

  @override
  Future<List<NotificationModel>> getNotificationsByUser(String idUser) async {
    final list = _notifications.where((n) => n.idUser == idUser).toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Future<int> getUnreadCount(String idUser) async {
    return _notifications
        .where((n) => n.idUser == idUser && !n.isRead)
        .length;
  }

  @override
  Future<void> markAsRead(String idNotification, String idUser) async {
    final index = _notifications.indexWhere(
      (n) => n.idNotification == idNotification && n.idUser == idUser,
    );
    if (index != -1) {
      _notifications[index] = _notifications[index].copyWith(isRead: true);
    }
  }

  @override
  Future<void> markAllAsRead(String idUser) async {
    for (int i = 0; i < _notifications.length; i++) {
      if (_notifications[i].idUser == idUser && !_notifications[i].isRead) {
        _notifications[i] = _notifications[i].copyWith(isRead: true);
      }
    }
  }

  @override
  Future<NotificationModel> createNotification(
      NotificationModel notification) async {
    _counter++;
    final id = notification.idNotification.isNotEmpty
        ? notification.idNotification
        : 'notif_${DateTime.now().millisecondsSinceEpoch}_$_counter';

    final created = notification.copyWith(idNotification: id);
    _notifications.insert(0, created);
    return created;
  }
}

