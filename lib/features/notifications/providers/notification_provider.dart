import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/models/notification_model.dart';
import '../../../data/models/user_model.dart';
import '../../../data/repositories/api_notification_repository.dart';
import '../../../data/repositories/notification_repository.dart';
import '../../auth/auth_provider.dart';

/// Repository notifikasi operasional berbasis Laravel REST API + MariaDB.
/// Tidak melakukan fallback ke MockNotificationRepository.
final notificationRepositoryProvider =
    Provider<NotificationRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return ApiNotificationRepository(apiClient: apiClient);
});

String resolveEffectiveUserId(UserModel? user, {String defaultRole = 'customer'}) {
  if (user != null) return user.id;
  return '';
}

final userNotificationsProvider =
    FutureProvider<List<NotificationModel>>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const [];
  final repo = ref.watch(notificationRepositoryProvider);
  return repo.getNotificationsByUser(user.id);
});

final unreadNotificationsCountProvider = FutureProvider<int>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return 0;
  final repo = ref.watch(notificationRepositoryProvider);
  return repo.getUnreadCount(user.id);
});

// Provider khusus Admin Notifications (terisolasi per akun Admin yang sedang login)
final adminNotificationsProvider =
    FutureProvider<List<NotificationModel>>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null || (!user.isAdmin && !user.isSuperAdmin)) return const [];
  final repo = ref.watch(notificationRepositoryProvider);
  return repo.getNotificationsByUser(user.id);
});

final adminUnreadCountProvider = FutureProvider<int>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null || (!user.isAdmin && !user.isSuperAdmin)) return 0;
  final repo = ref.watch(notificationRepositoryProvider);
  return repo.getUnreadCount(user.id);
});

// Provider khusus Super Admin Notifications (terisolasi per akun Super Admin yang sedang login)
final saNotificationsProvider =
    FutureProvider<List<NotificationModel>>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null || !user.isSuperAdmin) return const [];
  final repo = ref.watch(notificationRepositoryProvider);
  return repo.getNotificationsByUser(user.id);
});

final saUnreadCountProvider = FutureProvider<int>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null || !user.isSuperAdmin) return 0;
  final repo = ref.watch(notificationRepositoryProvider);
  return repo.getUnreadCount(user.id);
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
