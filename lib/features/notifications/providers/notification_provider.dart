import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/models/notification_model.dart';
import '../../../data/models/user_model.dart';
import '../../../data/repositories/notification_repository.dart';
import '../../auth/auth_provider.dart';

final notificationRepositoryProvider =
    Provider<NotificationRepository>((ref) {
  return MockNotificationRepository();
});

String resolveEffectiveUserId(UserModel? user, {String defaultRole = 'customer'}) {
  if (user != null) return user.id;
  switch (defaultRole) {
    case 'admin':
      return 'usr_admin_01';
    case 'super_admin':
      return 'usr_sa_01';
    default:
      return 'usr_cust_01';
  }
}

final userNotificationsProvider =
    FutureProvider<List<NotificationModel>>((ref) async {
  final repo = ref.watch(notificationRepositoryProvider);
  final user = ref.watch(currentUserProvider);
  final userId = resolveEffectiveUserId(user);
  return repo.getNotificationsByUser(userId);
});

final unreadNotificationsCountProvider = FutureProvider<int>((ref) async {
  final repo = ref.watch(notificationRepositoryProvider);
  final user = ref.watch(currentUserProvider);
  final userId = resolveEffectiveUserId(user);
  return repo.getUnreadCount(userId);
});

// Provider khusus Admin Notifications
final adminNotificationsProvider =
    FutureProvider<List<NotificationModel>>((ref) async {
  final repo = ref.watch(notificationRepositoryProvider);
  final user = ref.watch(currentUserProvider);
  final userId = user?.role == 'admin' ? user!.id : 'usr_admin_01';
  return repo.getNotificationsByUser(userId);
});

final adminUnreadCountProvider = FutureProvider<int>((ref) async {
  final repo = ref.watch(notificationRepositoryProvider);
  final user = ref.watch(currentUserProvider);
  final userId = user?.role == 'admin' ? user!.id : 'usr_admin_01';
  return repo.getUnreadCount(userId);
});

// Provider khusus Super Admin Notifications
final saNotificationsProvider =
    FutureProvider<List<NotificationModel>>((ref) async {
  final repo = ref.watch(notificationRepositoryProvider);
  final user = ref.watch(currentUserProvider);
  final userId = user?.role == 'super_admin' ? user!.id : 'usr_sa_01';
  return repo.getNotificationsByUser(userId);
});

final saUnreadCountProvider = FutureProvider<int>((ref) async {
  final repo = ref.watch(notificationRepositoryProvider);
  final user = ref.watch(currentUserProvider);
  final userId = user?.role == 'super_admin' ? user!.id : 'usr_sa_01';
  return repo.getUnreadCount(userId);
});

class NotificationController {
  final NotificationRepository _repo;
  final Ref _ref;

  NotificationController(this._repo, this._ref);

  Future<void> markAsRead(String idNotification, String idUser) async {
    await _repo.markAsRead(idNotification, idUser);
    _ref.invalidate(userNotificationsProvider);
    _ref.invalidate(unreadNotificationsCountProvider);
    _ref.invalidate(adminNotificationsProvider);
    _ref.invalidate(adminUnreadCountProvider);
    _ref.invalidate(saNotificationsProvider);
    _ref.invalidate(saUnreadCountProvider);
  }

  Future<void> markAllAsRead(String idUser) async {
    await _repo.markAllAsRead(idUser);
    _ref.invalidate(userNotificationsProvider);
    _ref.invalidate(unreadNotificationsCountProvider);
    _ref.invalidate(adminNotificationsProvider);
    _ref.invalidate(adminUnreadCountProvider);
    _ref.invalidate(saNotificationsProvider);
    _ref.invalidate(saUnreadCountProvider);
  }
}

final notificationControllerProvider = Provider<NotificationController>((ref) {
  final repo = ref.watch(notificationRepositoryProvider);
  return NotificationController(repo, ref);
});

