import '../../core/network/api_client.dart';
import '../models/notification_model.dart';
import 'notification_repository.dart';

/// Implementasi repository notifikasi in-app nyata berbasis Laravel REST API + MariaDB.
/// Tidak pernah fallback ke MockNotificationRepository.
class ApiNotificationRepository implements NotificationRepository {
  final ApiClient apiClient;

  ApiNotificationRepository({required this.apiClient});

  @override
  Future<List<NotificationModel>> getNotificationsByUser(String idUser) async {
    final response = await apiClient.get('/notifications?per_page=50');
    final raw = response['data'];
    if (raw is! List) return const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(NotificationModel.fromMap)
        .toList(growable: false);
  }

  @override
  Future<int> getUnreadCount(String idUser) async {
    final response = await apiClient.get('/notifications/unread-count');
    final data = response['data'];
    if (data is Map<String, dynamic>) {
      return (data['unread_count'] as num?)?.toInt() ?? 0;
    }
    return 0;
  }

  @override
  Future<void> markAsRead(String idNotification, String idUser) async {
    await apiClient.patch('/notifications/$idNotification/read');
  }

  @override
  Future<void> markAllAsRead(String idUser) async {
    await apiClient.post('/notifications/read-all');
  }

  @override
  Future<NotificationModel> createNotification(
    NotificationModel notification,
  ) async {
    throw const ApiException(
      statusCode: 403,
      code: 'client_notification_forbidden',
      message: 'Notifikasi hanya diterbitkan oleh server berdasarkan event transaksi nyata.',
    );
  }
}
